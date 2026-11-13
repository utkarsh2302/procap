import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/preferences.dart';
import 'package:procap/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Starts the whole app the way main() does, with device settings preset to [savedSettings].
Future<void> pumpProCapApp(WidgetTester tester, {Map<String, Object> savedSettings = const {}}) async {
  SharedPreferences.setMockInitialValues(savedSettings);
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: const ProCapApp(),
    ),
  );
  await tester.pumpAndSettle();
}
