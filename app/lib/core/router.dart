import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_service.dart';
import '../features/auth/code_screen.dart';
import '../features/auth/phone_screen.dart';
import '../features/profile/profile_screen.dart';
import 'app_tab.dart';
import 'coming_soon_screen.dart';
import 'home_shell.dart';

const _loginPath = '/login';

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authServiceProvider);
  final authChanges = _StreamListenable(auth.changes);

  final router = GoRouter(
    initialLocation: AppTab.home.path,
    refreshListenable: authChanges,
    // Signed-out people only ever see the sign-in screens; signed-in people never do.
    redirect: (context, state) {
      final onLogin = state.matchedLocation.startsWith(_loginPath);
      if (!auth.isSignedIn) return onLogin ? null : _loginPath;
      return onLogin ? AppTab.home.path : null;
    },
    routes: [
      GoRoute(
        path: _loginPath,
        builder: (context, state) => const PhoneScreen(),
        routes: [
          GoRoute(
            path: 'code',
            // Without a phone number (e.g. an old link) there is nothing to verify: back to step 1.
            redirect: (context, state) => state.extra is String ? null : _loginPath,
            builder: (context, state) => CodeScreen(phoneE164: state.extra! as String),
          ),
        ],
      ),
      // Each tab keeps its own navigation stack, like Instagram and WhatsApp.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          for (final tab in AppTab.values)
            StatefulShellBranch(
              routes: [GoRoute(path: tab.path, builder: (context, state) => _screenFor(tab))],
            ),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    authChanges.dispose();
  });
  return router;
});

Widget _screenFor(AppTab tab) => switch (tab) {
      AppTab.profile => const ProfileScreen(),
      _ => ComingSoonScreen(tab: tab),
    };

/// Lets the router re-check its redirect whenever [stream] emits (here: sign-in and sign-out).
class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<void> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<void> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
