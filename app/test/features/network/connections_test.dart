import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/profile/profile_screen.dart';
import 'package:procap/features/network/connections_repository.dart';
import 'package:procap/features/profile/city.dart';
import 'package:procap/features/profile/profile.dart';

import '../../support/fake_connections_repository.dart';
import '../../support/fake_feed_repository.dart';
import '../../support/fake_profile_repository.dart';
import '../../support/pump_app.dart';

void main() {
  const ravi = 'b0000000-0000-0000-0000-000000000002';

  FakeProfileRepository profilesWithRavi() => FakeProfileRepository(profileExists: true)
    ..profiles[ravi] = const Profile(id: ravi, fullName: 'Ravi Meena', city: City.jaipur);

  Future<void> openRavisProfile(WidgetTester tester, FakeConnectionsRepository connections) async {
    usePhoneScreen(tester);
    await pumpProCapApp(
      tester,
      profiles: profilesWithRavi(),
      connections: connections,
      feeds: FakeFeedRepository(posts: [samplePost(id: 'p1')]),
    );
    await tester.tap(find.text('Ravi Meena'));
    await tester.pumpAndSettle();
  }

  Future<void> openMyNetwork(WidgetTester tester, FakeConnectionsRepository connections) async {
    usePhoneScreen(tester);
    await pumpProCapApp(tester, connections: connections);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('My network'), 200, scrollable: find.descendant(of: find.byType(ProfileScreen), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(find.text('My network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My network'));
    await tester.pumpAndSettle();
  }

  testWidgets('Connect on a profile sends a request; tapping Requested cancels it, with Undo', (tester) async {
    final connections = FakeConnectionsRepository();
    await openRavisProfile(tester, connections);

    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(connections.statuses[ravi], ConnectionStatus.requested);
    expect(find.text('Requested'), findsOneWidget);

    await tester.tap(find.text('Requested'));
    await tester.pumpAndSettle();
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('Request cancelled'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Requested'), findsOneWidget);
  });

  testWidgets('a request from them shows Accept, and accepting connects you', (tester) async {
    final connections = FakeConnectionsRepository()..statuses[ravi] = ConnectionStatus.requestReceived;
    await openRavisProfile(tester, connections);

    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();

    expect(connections.statuses[ravi], ConnectionStatus.connected);
    expect(find.text('Connected'), findsOneWidget);
  });

  testWidgets('Follow and Following', (tester) async {
    final connections = FakeConnectionsRepository();
    await openRavisProfile(tester, connections);

    await tester.tap(find.text('Follow'));
    await tester.pumpAndSettle();
    expect(connections.following, {ravi});
    await tester.tap(find.text('Following'));
    await tester.pumpAndSettle();
    expect(connections.following, isEmpty);
  });

  testWidgets('My network: accepting a request moves the person into My connections', (tester) async {
    final connections = FakeConnectionsRepository(requests: [samplePerson(ravi, 'Ravi Meena', company: 'Shree Homes')]);
    await openMyNetwork(tester, connections);

    expect(find.text('Requests'), findsOneWidget);
    expect(find.text('Jaipur · Shree Homes'), findsOneWidget);
    expect(find.text('No connections yet. Connect with people you may know.'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Accept'));
    await tester.pumpAndSettle();

    expect(find.text('Requests'), findsNothing);
    expect(find.text('Ravi Meena'), findsOneWidget);
    expect(find.text('No connections yet. Connect with people you may know.'), findsNothing);
  });

  testWidgets('My network: connecting with a suggestion takes them off the list', (tester) async {
    final connections = FakeConnectionsRepository(suggestions: [samplePerson('n1', 'Neha Jain')]);
    await openMyNetwork(tester, connections);

    await tester.tap(find.widgetWithText(FilledButton, 'Connect'));
    await tester.pumpAndSettle();

    expect(connections.statuses['n1'], ConnectionStatus.requested);
    expect(find.text('Neha Jain'), findsNothing);
    expect(find.text('No suggestions right now.'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('network screens meet the guidelines in ${brightness.name} mode', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final connections = FakeConnectionsRepository(
        requests: [samplePerson(ravi, 'Ravi Meena')],
        suggestions: [samplePerson('n1', 'Neha Jain')],
        connections: [samplePerson('v1', 'Vikram Singh')],
      );
      await openMyNetwork(tester, connections);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      // My connections come after the city's companies.
      await tester.scrollUntilVisible(find.text('Vikram Singh'), 200, scrollable: find.byType(Scrollable).last);
      await tester.tap(find.text('Vikram Singh'));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
