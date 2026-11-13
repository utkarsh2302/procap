import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:procap/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app launches on a device and every tab opens', (tester) async {
    app.main();
    await tester.pumpAndSettle();

    for (final label in ['Home', 'Learn', 'Play', 'Chat', 'Profile']) {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(AppBar), matching: find.text(label)), findsOneWidget);
    }
  });
}
