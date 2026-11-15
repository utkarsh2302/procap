import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/groups/community_group.dart';
import 'package:procap/features/groups/groups_repository.dart';
import 'package:procap/features/groups/thread_screen.dart';
import 'package:procap/features/profile/profile_screen.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_groups_repository.dart';
import '../../support/pump_app.dart';

void main() {
  const group = CommunityGroup(id: 'g1', name: 'Jaipur brokers', memberCount: 12, description: 'Deals and doubts');

  Future<void> openGroups(WidgetTester tester, FakeGroupsRepository groups) async {
    usePhoneScreen(tester);
    await pumpProCapApp(tester, groups: groups);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Groups'), 200, scrollable: find.descendant(of: find.byType(ProfileScreen), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(find.text('Groups'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groups'));
    await tester.pumpAndSettle();
  }

  testWidgets('joining a group from the city list shows its threads, most upvoted first', (tester) async {
    final groups = FakeGroupsRepository()
      ..addGroup(group)
      ..threadsByGroup['g1'] = [
        sampleThread('t1', 'g1', 'Best area for plots?', upvotes: 2),
        sampleThread('t2', 'g1', 'Is Jagatpura good for rentals?', upvotes: 9),
      ];
    await openGroups(tester, groups);
    expect(find.text('Groups in Jaipur'), findsOneWidget);

    await tester.tap(find.text('Jaipur brokers'));
    await tester.pumpAndSettle();
    expect(find.text('Join the group to read and start threads.'), findsOneWidget);
    await tester.tap(find.text('Join group'));
    await tester.pumpAndSettle();

    expect(groups.roles['g1']?[FakeAuthService.userId], GroupRole.member);
    expect(
      tester.getTopLeft(find.text('Is Jagatpura good for rentals?')).dy,
      lessThan(tester.getTopLeft(find.text('Best area for plots?')).dy),
      reason: 'most upvoted first',
    );
  });

  testWidgets('upvoting a thread counts at once', (tester) async {
    final groups = FakeGroupsRepository()
      ..addGroup(group, role: GroupRole.member)
      ..threadsByGroup['g1'] = [sampleThread('t1', 'g1', 'Best area for plots?', upvotes: 2)];
    await openGroups(tester, groups);
    await tester.tap(find.text('Jaipur brokers'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2 upvotes'));
    await tester.pumpAndSettle();

    expect(groups.upvoted, {'t1'});
    expect(find.text('3 upvotes'), findsOneWidget);
  });

  testWidgets('a member starts a thread and replies in it', (tester) async {
    final groups = FakeGroupsRepository()..addGroup(group, role: GroupRole.member);
    await openGroups(tester, groups);
    await tester.tap(find.text('Jaipur brokers'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('New thread'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Your question or topic'), 'Any site visits this Sunday?');
    await tester.pump();
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();
    expect(find.text('Any site visits this Sunday?'), findsOneWidget);

    await tester.tap(find.text('Any site visits this Sunday?'));
    await tester.pumpAndSettle();
    expect(find.byType(ThreadScreen), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Write a reply'), 'Yes, Ajmer Road at 11');
    await tester.pump();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();

    expect(find.text('Yes, Ajmer Road at 11'), findsOneWidget);
  });

  testWidgets('a reply posted while earlier replies are still to load says where it went', (tester) async {
    final groups = FakeGroupsRepository()
      ..addGroup(group, role: GroupRole.member)
      ..threadsByGroup['g1'] = [sampleThread('t1', 'g1', 'Best area for plots?', replies: groupsPageSize)]
      ..repliesByThread['t1'] = [
        for (var n = 0; n < groupsPageSize; n++)
          ThreadReply(id: 'r$n', authorId: 'b0000000-0000-0000-0000-000000000002', authorName: 'Ravi Meena', body: 'Reply $n', createdAt: DateTime.utc(2026, 11, 1, 0, n)),
      ];
    await openGroups(tester, groups);
    await tester.tap(find.text('Jaipur brokers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Best area for plots?'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Write a reply'), 'Vaishali Nagar');
    await tester.pump();
    await tester.tap(find.text('Send'));
    await tester.pump();

    expect(find.text('Reply posted. Scroll down to see it.'), findsOneWidget);
  });

  testWidgets('an admin removes a thread and a member', (tester) async {
    final groups = FakeGroupsRepository()
      ..addGroup(group, role: GroupRole.admin)
      ..threadsByGroup['g1'] = [sampleThread('t1', 'g1', 'Buy followers cheap!!!')];
    groups.roles['g1']!['b0000000-0000-0000-0000-000000000002'] = GroupRole.member;
    await openGroups(tester, groups);
    await tester.tap(find.text('Jaipur brokers'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Buy followers cheap!!!'), findsNothing);

    await tester.tap(find.text('12 members'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(groups.roles['g1']!['b0000000-0000-0000-0000-000000000002'], GroupRole.removed);
    expect(find.text('Ravi Meena'), findsNothing);
  });

  testWidgets('Create group makes a group and opens it', (tester) async {
    final groups = FakeGroupsRepository();
    await openGroups(tester, groups);

    await tester.tap(find.widgetWithText(FloatingActionButton, 'Create group'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Group name'), 'Vaishali Nagar resale');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Create group'));
    await tester.pumpAndSettle();

    expect(groups.groups.values.single.name, 'Vaishali Nagar resale');
    expect(find.text('New thread'), findsOneWidget, reason: 'the creator is a member and can start threads');
  });

  for (final brightness in Brightness.values) {
    testWidgets('groups meet the guidelines in ${brightness.name} mode', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final groups = FakeGroupsRepository()
        ..addGroup(group, role: GroupRole.admin)
        ..threadsByGroup['g1'] = [sampleThread('t1', 'g1', 'Best area for plots?', upvotes: 2, replies: 3)];
      await openGroups(tester, groups);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await tester.tap(find.text('Jaipur brokers').first);
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
