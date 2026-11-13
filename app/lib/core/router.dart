import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_service.dart';
import '../features/auth/code_screen.dart';
import '../features/auth/phone_screen.dart';
import '../features/consent/consent_screen.dart';
import '../features/consent/privacy_choices_screen.dart';
import '../features/onboarding/language_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/onboarding/starting_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/onboarding/setup_status.dart';
import 'app_tab.dart';
import 'coming_soon_screen.dart';
import 'home_shell.dart';
import 'language.dart';

/// First-run steps, in order. The router keeps a person on the first step they have not finished.
abstract final class SetupPath {
  static const language = '/language';
  static const login = '/login';
  static const starting = '/starting';
  static const consent = '/consent';
  static const onboarding = '/onboarding';

  static const all = [language, login, starting, consent, onboarding];
}

final routerProvider = Provider<GoRouter>((ref) {
  // Re-check the redirect whenever anything it depends on changes.
  final refresh = ValueNotifier<int>(0);
  ref.listen(languageProvider, (_, _) => refresh.value++);
  ref.listen(authChangesProvider, (_, _) => refresh.value++);
  ref.listen(setupStatusProvider, (_, _) => refresh.value++);

  final router = GoRouter(
    initialLocation: AppTab.home.path,
    refreshListenable: refresh,
    redirect: (context, state) => _redirect(ref, state.matchedLocation),
    routes: [
      GoRoute(path: SetupPath.language, builder: (context, state) => const LanguageScreen()),
      GoRoute(
        path: SetupPath.login,
        builder: (context, state) => const PhoneScreen(),
        routes: [
          GoRoute(
            path: 'code',
            // Without a phone number (e.g. an old link) there is nothing to verify: back to step 1.
            redirect: (context, state) => state.extra is String ? null : SetupPath.login,
            builder: (context, state) => CodeScreen(phoneE164: state.extra! as String),
          ),
        ],
      ),
      GoRoute(path: SetupPath.starting, builder: (context, state) => const StartingScreen()),
      GoRoute(path: SetupPath.consent, builder: (context, state) => const ConsentScreen()),
      GoRoute(path: SetupPath.onboarding, builder: (context, state) => const OnboardingScreen()),
      // Each tab keeps its own navigation stack, like Instagram and WhatsApp.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          for (final tab in AppTab.values)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: tab.path,
                  builder: (context, state) => _screenFor(tab),
                  routes: [
                    if (tab == AppTab.profile)
                      GoRoute(path: 'privacy', builder: (context, state) => const PrivacyChoicesScreen()),
                  ],
                ),
              ],
            ),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

String? _redirect(Ref ref, String location) {
  String? stayOn(String path) => location == path || location.startsWith('$path/') ? null : path;

  if (ref.read(languageProvider) == null) return stayOn(SetupPath.language);
  if (!ref.read(authServiceProvider).isSignedIn) return stayOn(SetupPath.login);

  final setupStatus = ref.read(setupStatusProvider);
  if (setupStatus.isLoading || setupStatus.hasError) return stayOn(SetupPath.starting);
  if (setupStatus.value == SetupStatus.needsConsent) return stayOn(SetupPath.consent);
  if (setupStatus.value == SetupStatus.needsProfile) return stayOn(SetupPath.onboarding);

  // Setup finished: setup screens are no longer reachable.
  final onSetupScreen = SetupPath.all.any((path) => location == path || location.startsWith('$path/'));
  return onSetupScreen ? AppTab.home.path : null;
}

Widget _screenFor(AppTab tab) => switch (tab) {
      AppTab.profile => const ProfileScreen(),
      _ => ComingSoonScreen(tab: tab),
    };
