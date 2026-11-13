import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/pump_app.dart';

void main() {
  ThemeMode currentThemeMode(WidgetTester tester) =>
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;

  Future<void> openAppearance(WidgetTester tester) async {
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Profile')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Appearance'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
  }

  testWidgets('follows the phone setting by default', (tester) async {
    await pumpProCapApp(tester);

    expect(currentThemeMode(tester), ThemeMode.system);
  });

  testWidgets('choosing Dark switches the app and is saved on the device', (tester) async {
    await pumpProCapApp(tester);
    await openAppearance(tester);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(currentThemeMode(tester), ThemeMode.dark);
    expect(Theme.of(tester.element(find.text('Appearance'))).brightness, Brightness.dark);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('theme_mode'), 'dark');
  });

  testWidgets('a saved choice is restored when the app starts again', (tester) async {
    await pumpProCapApp(tester, savedSettings: {...finishedSetupSettings, 'theme_mode': 'light'});

    expect(currentThemeMode(tester), ThemeMode.light);
  });

  testWidgets('an unknown saved value falls back to the phone setting', (tester) async {
    await pumpProCapApp(tester, savedSettings: {...finishedSetupSettings, 'theme_mode': 'purple'});

    expect(currentThemeMode(tester), ThemeMode.system);
  });
}
