import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:procap/main.dart' as app;

/// Runs on a real phone against the laptop's local Supabase (see README, "Test on a real phone").
/// Uses a test number from supabase/config.toml, so no SMS is sent. Works on a fresh install
/// (language, consent and profile steps) and on reruns (those steps already done).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(find.text(text), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('first run to Home, every tab, sign out', (tester) async {
    await app.main();
    await tester.pumpAndSettle();

    if (find.text('English').evaluate().isNotEmpty) {
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byType(TextField), '9999900001');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get code'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle(const Duration(seconds: 2));

    if (find.text('Your privacy').evaluate().isNotEmpty) {
      await tapText(tester, 'I agree to ProCap keeping my profile and activity to run the app');
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
    }

    if (find.text('Tell us about you').evaluate().isNotEmpty) {
      await tester.enterText(find.widgetWithText(TextField, 'Your name'), 'Device Test');
      await tester.tap(find.text('Your city'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jaipur').last);
      await tester.pumpAndSettle();
      await tapText(tester, 'I am 18 years or older');
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
    }

    for (final label in ['Home', 'Learn', 'Play', 'Chat', 'Profile']) {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(AppBar), matching: find.text(label)), findsOneWidget);
    }

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Enter your mobile number'), findsOneWidget);
  });
}
