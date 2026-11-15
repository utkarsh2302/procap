import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/companies/companies_repository.dart';
import 'package:procap/features/profile/city.dart';
import 'package:procap/features/profile/profile_screen.dart';

import '../../support/fake_companies_repository.dart';
import '../../support/pump_app.dart';

void main() {
  FakeCompaniesRepository directory() => FakeCompaniesRepository(
        companies: [
          // 25 in Jaipur, so the list needs a second page.
          for (var n = 1; n <= 25; n++)
            Company(id: 'c$n', name: 'Jaipur Builders ${n.toString().padLeft(2, '0')}', city: City.jaipur),
          const Company(id: 'k1', name: 'Kota Homes', city: City.kota),
        ],
      )..cityProjectList.add(
          CityProject(
            id: 'p1',
            name: 'Shree Enclave',
            locality: 'Ajmer Road',
            companyId: 'c1',
            companyName: 'Jaipur Builders 01',
            createdAt: DateTime.utc(2026, 11, 1),
          ),
        );

  Future<void> openExplore(WidgetTester tester, FakeCompaniesRepository companies) async {
    usePhoneScreen(tester);
    await pumpProCapApp(tester, companies: companies);
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Profile')));
    await tester.pumpAndSettle();
    final profileList = find.descendant(of: find.byType(ProfileScreen), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('My network'), 200, scrollable: profileList);
    await tester.ensureVisible(find.text('My network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My network'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Explore cities'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Explore cities'));
    await tester.pumpAndSettle();
  }

  testWidgets('explore cities lists the city\'s companies page by page, and another city on a tap', (tester) async {
    await openExplore(tester, directory());

    expect(find.text('Jaipur Builders 01'), findsOneWidget);
    final companyList = find
        .descendant(
          of: find.byType(TabBarView),
          matching: find.byWidgetPredicate((widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down),
        )
        .first;
    await tester.scrollUntilVisible(find.text('Jaipur Builders 25'), 300, scrollable: companyList);
    expect(find.text('Jaipur Builders 25'), findsOneWidget, reason: 'the second page loads at the end of the first');

    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Kota'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Kota'));
    await tester.pumpAndSettle();
    expect(find.text('Kota Homes'), findsOneWidget);
    expect(find.text('Jaipur Builders 01'), findsNothing);
  });

  testWidgets('the Projects tab lists projects with the company building them, which opens on a tap', (tester) async {
    await openExplore(tester, directory());

    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    expect(find.text('Shree Enclave'), findsOneWidget);
    expect(find.text('Jaipur Builders 01 · Ajmer Road'), findsOneWidget);

    await tester.tap(find.text('Shree Enclave'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Jaipur Builders 01'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('explore cities meets the guidelines in ${brightness.name} mode', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await openExplore(tester, directory());

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
