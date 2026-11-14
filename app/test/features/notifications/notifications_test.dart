import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/profile/profile_screen.dart';
import 'package:procap/features/feed/comments_screen.dart';

import '../../support/fake_feed_repository.dart';
import '../../support/fake_notifications_repository.dart';
import '../../support/pump_app.dart';

void main() {
  Finder bell() => find.byTooltip('Notifications');

  testWidgets('the bell shows how many are unread; opening the list clears it', (tester) async {
    usePhoneScreen(tester);
    final notifications = FakeNotificationsRepository(notifications: [
      sampleNotification(2, 'post_commented', subjectId: 'p1'),
      sampleNotification(1, 'connection_requested', actorName: 'Neha Jain', minutesAgo: 30),
    ]);
    await pumpProCapApp(tester, notifications: notifications);

    expect(find.descendant(of: bell(), matching: find.text('2')), findsOneWidget);
    await tester.tap(bell());
    await tester.pumpAndSettle();

    expect(find.text('Ravi Meena commented on your post'), findsOneWidget);
    expect(find.text('Neha Jain wants to connect with you'), findsOneWidget);
    expect(await notifications.unreadCount(), 0);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.descendant(of: bell(), matching: find.text('2')), findsNothing);
  });

  testWidgets('tapping a comment notification opens the post\'s comments', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(
      tester,
      feeds: FakeFeedRepository(posts: [samplePost(id: 'p1')]),
      notifications: FakeNotificationsRepository(notifications: [sampleNotification(1, 'post_commented', subjectId: 'p1')]),
    );
    await tester.tap(bell());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ravi Meena commented on your post'));
    await tester.pumpAndSettle();

    expect(find.byType(CommentsScreen), findsOneWidget);
  });

  testWidgets('with nothing new, the list says so', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(tester);
    await tester.tap(bell());
    await tester.pumpAndSettle();

    expect(find.text('No notifications yet.'), findsOneWidget);
  });

  testWidgets('a kind can be turned off in Profile → Notifications', (tester) async {
    usePhoneScreen(tester);
    final notifications = FakeNotificationsRepository();
    await pumpProCapApp(tester, notifications: notifications);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Notifications'), 200, scrollable: find.descendant(of: find.byType(ProfileScreen), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(find.text('Notifications'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notifications'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Likes on my posts'));
    await tester.pumpAndSettle();

    expect(notifications.savedSettings, {'post_liked': false});
    expect(tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Likes on my posts')).value, isFalse);
  });

  for (final brightness in Brightness.values) {
    testWidgets('notifications meet the guidelines in ${brightness.name} mode', (tester) async {
      usePhoneScreen(tester);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpProCapApp(
        tester,
        notifications: FakeNotificationsRepository(notifications: [sampleNotification(1, 'post_liked', subjectId: 'p1')]),
      );
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await tester.tap(bell());
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
