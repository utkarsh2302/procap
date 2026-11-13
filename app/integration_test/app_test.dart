import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:procap/main.dart' as app;

/// Runs on a real phone against the laptop's local Supabase (see README, "Test on a real phone").
/// Uses a test number from supabase/config.toml, so no SMS is sent.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('signs in with a test number, opens every tab, signs out', (tester) async {
    await app.main();
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '9999900001');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get code'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle(const Duration(seconds: 1));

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
