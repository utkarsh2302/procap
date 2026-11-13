import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

void main() {
  const tabLabels = ['Home', 'Learn', 'Play', 'Chat', 'Profile'];

  Finder appBarTitle(String text) => find.descendant(of: find.byType(AppBar), matching: find.text(text));

  testWidgets('opens on Home with five labelled tabs', (tester) async {
    await pumpProCapApp(tester);

    expect(appBarTitle('Home'), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    for (final label in tabLabels) {
      expect(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)), findsOneWidget);
    }
  });

  testWidgets('tapping each tab opens its screen', (tester) async {
    await pumpProCapApp(tester);

    for (final label in tabLabels) {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
      await tester.pumpAndSettle();
      expect(appBarTitle(label), findsOneWidget, reason: '$label tab should show its own screen');
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('meets touch-target, label and contrast guidelines in ${brightness.name} mode', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpProCapApp(tester);

      for (final label in tabLabels) {
        await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }
    });
  }

  testWidgets('a phone set to Hindi still works, falling back to English text', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('hi')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await pumpProCapApp(tester);

    expect(tester.takeException(), isNull);
    expect(appBarTitle('Home'), findsOneWidget);
  });
}
