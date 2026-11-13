import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/preferences.dart';
import 'package:procap/features/auth/auth_service.dart';
import 'package:procap/features/profile/profile_repository.dart';
import 'package:procap/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_auth_service.dart';
import 'fake_profile_repository.dart';

/// Device settings of someone who has finished setup: language chosen.
const finishedSetupSettings = <String, Object>{'language': 'en'};

/// Starts the whole app the way main() does. By default the person has finished setup:
/// language chosen, signed in, profile created. Pass [savedSettings], [auth] or [profiles] to start earlier.
Future<({FakeAuthService auth, FakeProfileRepository profiles})> pumpProCapApp(
  WidgetTester tester, {
  Map<String, Object> savedSettings = finishedSetupSettings,
  FakeAuthService? auth,
  FakeProfileRepository? profiles,
}) async {
  SharedPreferences.setMockInitialValues(savedSettings);
  final preferences = await SharedPreferences.getInstance();
  final authService = auth ?? FakeAuthService(isSignedIn: true);
  final profileRepository = profiles ?? FakeProfileRepository(profileExists: true);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        authServiceProvider.overrideWithValue(authService),
        profileRepositoryProvider.overrideWithValue(profileRepository),
      ],
      child: const ProCapApp(),
    ),
  );
  await tester.pumpAndSettle();
  return (auth: authService, profiles: profileRepository);
}
