import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/chat/chat_screen.dart';
import 'package:procap/features/companies/companies_repository.dart';

import '../../support/fake_companies_repository.dart';
import '../../support/pump_app.dart';

void main() {
  FakeCompaniesRepository withOneRequest() => FakeCompaniesRepository(
        contactRequests: const [ContactRequest(id: 'r1', companyName: 'Shree Homes', message: 'Join our sales team: 2% on every plot')],
      );

  Future<void> openCompanyRequests(WidgetTester tester, FakeCompaniesRepository companies) async {
    usePhoneScreen(tester);
    await pumpProCapApp(tester, companies: companies);
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Chat')));
    await tester.pumpAndSettle();
    expect(find.text('Requests from companies'), findsOneWidget);
    await tester.tap(find.text('Requests from companies'));
    await tester.pumpAndSettle();
  }

  testWidgets('a company\'s request shows in Chat; Accept opens the chat with them', (tester) async {
    final companies = withOneRequest();
    await openCompanyRequests(tester, companies);

    expect(find.text('Shree Homes'), findsOneWidget);
    expect(find.text('Join our sales team: 2% on every plot'), findsOneWidget);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();

    expect(companies.accepted, ['r1']);
    expect(find.byType(ChatScreen), findsOneWidget);
  });

  testWidgets('Delete answers no only after Undo is no longer offered', (tester) async {
    final companies = withOneRequest();
    await openCompanyRequests(tester, companies);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Shree Homes'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Shree Homes'), findsOneWidget);
    expect(companies.declined, isEmpty);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(companies.declined, ['r1']);
    expect(find.text('No requests from companies.'), findsOneWidget);
  });

  testWidgets('with no requests, the Chat tab shows no requests row', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(tester);
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Chat')));
    await tester.pumpAndSettle();

    expect(find.text('Requests from companies'), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets('requests from companies meet the guidelines in ${brightness.name} mode', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await openCompanyRequests(tester, withOneRequest());

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
