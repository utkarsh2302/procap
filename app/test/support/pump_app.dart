import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/preferences.dart';
import 'package:procap/features/auth/auth_service.dart';
import 'package:procap/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_auth_service.dart';

/// Starts the whole app the way main() does, with device settings preset to [savedSettings].
/// Signed in by default; pass a signed-out [auth] to test the sign-in flow.
Future<FakeAuthService> pumpProCapApp(
  WidgetTester tester, {
  Map<String, Object> savedSettings = const {},
  FakeAuthService? auth,
}) async {
  SharedPreferences.setMockInitialValues(savedSettings);
  final preferences = await SharedPreferences.getInstance();
  final authService = auth ?? FakeAuthService(isSignedIn: true);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        authServiceProvider.overrideWithValue(authService),
      ],
      child: const ProCapApp(),
    ),
  );
  await tester.pumpAndSettle();
  return authService;
}
