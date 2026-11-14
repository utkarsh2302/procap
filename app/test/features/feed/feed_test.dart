import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/feed/feed_controller.dart';
import 'package:procap/features/feed/feed_screen.dart';
import 'package:procap/features/feed/post_card.dart';
import 'package:procap/features/profile/city.dart';
import 'package:procap/features/profile/profile.dart';
import 'package:procap/l10n/app_localizations_en.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/fake_feed_repository.dart';
import '../../support/fake_profile_repository.dart';
import '../../support/pump_app.dart';

void main() {
  Finder postBodies() => find.descendant(of: find.byType(PostCard), matching: find.textContaining('Post p', findRichText: true));
  // Post text is rich text (hashtags are links).
  String textOf(RichText text) => text.text.toPlainText();

  testWidgets('Home shows other people\'s posts, newest first, with the author and when it was posted', (tester) async {
    await pumpProCapApp(
      tester,
      feeds: FakeFeedRepository(posts: [
        samplePost(id: 'p1', body: 'New 2 BHK project in Vaishali Nagar', minutesAgo: 5),
        samplePost(id: 'p2', body: 'Site visit on Sunday', minutesAgo: 120, authorName: 'Neha Jain'),
      ]),
    );

    expect(find.text('Ravi Meena'), findsOneWidget);
    expect(find.text('5 min ago'), findsOneWidget);
    expect(find.text('2 hours ago'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('New 2 BHK project in Vaishali Nagar')).dy,
      lessThan(tester.getTopLeft(find.text('Site visit on Sunday')).dy),
      reason: 'newest first',
    );
  });

  testWidgets('an empty feed invites the person to write the first post', (tester) async {
    await pumpProCapApp(tester);

    expect(find.text('No posts yet. Be the first to post!'), findsOneWidget);
    expect(find.text('Write a post'), findsOneWidget);
  });

  testWidgets('writing a post puts it on top of the feed', (tester) async {
    final feeds = FakeFeedRepository(posts: [samplePost(id: 'p1')]);
    await pumpProCapApp(tester, feeds: feeds);

    await tester.tap(find.text('Write a post'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Plots available in Jagatpura  ');
    await tester.pump();
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();

    expect(feeds.posts.first.body, 'Plots available in Jagatpura', reason: 'spaces around the text are removed');
    expect(find.text('Posted'), findsOneWidget);
    expect(find.text('Asha Sharma'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Plots available in Jagatpura')).dy,
      lessThan(tester.getTopLeft(find.text('Post p1')).dy),
    );
  });

  testWidgets('Post stays disabled until there is something to post', (tester) async {
    await pumpProCapApp(tester);
    await tester.tap(find.text('Write a post'));
    await tester.pumpAndSettle();
    FilledButton postButton() => tester.widget<FilledButton>(find.byWidgetPredicate((widget) => widget is FilledButton));

    expect(postButton().onPressed, isNull);
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(postButton().onPressed, isNull, reason: 'only spaces');
    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.pump();
    expect(postButton().onPressed, isNotNull);
  });

  testWidgets('a post that fails to send keeps the text and says what to do', (tester) async {
    final feeds = FakeFeedRepository()..createError = AuthRetryableFetchException(message: 'offline');
    await pumpProCapApp(tester, feeds: feeds);
    await tester.tap(find.text('Write a post'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Plots available');
    await tester.pump();
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();

    expect(find.text('No internet. Check your connection and try again.'), findsOneWidget);
    expect(find.text('Plots available'), findsOneWidget);
    expect(feeds.posts, isEmpty);
  });

  testWidgets('scrolling down loads more posts, 10 at a time, without repeats', (tester) async {
    final feeds = FakeFeedRepository(posts: [for (var i = 0; i < 25; i++) samplePost(id: 'p$i', minutesAgo: i)]);
    await pumpProCapApp(tester, feeds: feeds);
    expect(feeds.fetchCalls, 1);

    final seen = <String>{};
    for (var scroll = 0; scroll < 30 && !seen.contains('Post p24'); scroll++) {
      for (final text in tester.widgetList<RichText>(postBodies())) {
        seen.add(textOf(text));
      }
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    for (final text in tester.widgetList<RichText>(postBodies())) {
      seen.add(textOf(text));
    }

    expect(seen, {for (var i = 0; i < 25; i++) 'Post p$i'});
    expect(feeds.fetchCalls, 3, reason: 'pages of 10, 10 and 5, and no request after the last page');
  });

  testWidgets('a post that comes again on the next page (its rank moved) shows once', (tester) async {
    final feeds = FakeFeedRepository(posts: [for (var i = 0; i < 15; i++) samplePost(id: 'p$i', minutesAgo: i)])
      ..repeatLastPostOnNextPage = true;
    await pumpProCapApp(tester, feeds: feeds);

    await tester.scrollUntilVisible(find.text('Post p14'), 400, scrollable: find.byType(Scrollable).first);

    final container = ProviderScope.containerOf(tester.element(find.byType(FeedList)));
    final ids = container.read(feedProvider(null)).value!.posts.map((post) => post.id).toList();
    expect(ids.toSet().length, ids.length);
    expect(ids, hasLength(15));
  });

  testWidgets('if more posts cannot load, the person can try again and carry on', (tester) async {
    final feeds = FakeFeedRepository(posts: [for (var i = 0; i < 15; i++) samplePost(id: 'p$i', minutesAgo: i)]);
    await pumpProCapApp(tester, feeds: feeds);
    feeds.fetchError = AuthRetryableFetchException(message: 'offline');

    await tester.scrollUntilVisible(find.text('Try again'), 400, scrollable: find.byType(Scrollable).first);
    expect(find.text('No internet. Check your connection and try again.'), findsOneWidget);

    feeds.fetchError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Post p14'), 400, scrollable: find.byType(Scrollable).first);
    expect(find.text('Post p14'), findsOneWidget);
  });

  testWidgets('if the feed cannot load, the person sees why and can try again', (tester) async {
    final feeds = FakeFeedRepository(posts: [samplePost(id: 'p1')])
      ..fetchError = AuthRetryableFetchException(message: 'offline');
    await pumpProCapApp(tester, feeds: feeds);

    expect(find.text('No internet. Check your connection and try again.'), findsOneWidget);

    feeds.fetchError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Post p1'), findsOneWidget);
  });

  testWidgets('pulling down shows posts made since the feed opened', (tester) async {
    final feeds = FakeFeedRepository(posts: [samplePost(id: 'p1')]);
    await pumpProCapApp(tester, feeds: feeds);
    feeds.posts.insert(0, samplePost(id: 'p2', minutesAgo: 0));

    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(find.text('Post p2'), findsOneWidget);
    expect(find.text('Just now'), findsOneWidget);
  });

  testWidgets('tapping the author opens their profile', (tester) async {
    final profiles = FakeProfileRepository(profileExists: true);
    profiles.profiles['b0000000-0000-0000-0000-000000000002'] =
        const Profile(id: 'b0000000-0000-0000-0000-000000000002', fullName: 'Ravi Meena', city: City.jaipur, companyName: 'Shree Homes');
    await pumpProCapApp(tester, profiles: profiles, feeds: FakeFeedRepository(posts: [samplePost(id: 'p1')]));

    await tester.tap(find.text('Ravi Meena'));
    await tester.pumpAndSettle();

    expect(find.text('Jaipur · Shree Homes'), findsOneWidget);
  });

  group('postTimeLabel', () {
    final l10n = AppLocalizationsEn();
    final now = DateTime(2026, 11, 14, 12);
    String label(Duration age) => postTimeLabel(now.subtract(age), now, l10n, 'en');

    test('says how long ago, in the largest whole unit, for the first week', () {
      expect(label(const Duration(seconds: 30)), 'Just now');
      expect(label(const Duration(minutes: 1)), '1 min ago');
      expect(label(const Duration(minutes: 59)), '59 min ago');
      expect(label(const Duration(hours: 1)), '1 hour ago');
      expect(label(const Duration(hours: 23, minutes: 59)), '23 hours ago');
      expect(label(const Duration(days: 1)), '1 day ago');
      expect(label(const Duration(days: 6)), '6 days ago');
    });

    test('shows the date after a week, with the year only when it is not this year', () {
      expect(label(const Duration(days: 7)), 'Nov 7');
      expect(postTimeLabel(DateTime(2025, 12, 31), now, l10n, 'en'), 'Dec 31, 2025');
    });
  });

  for (final brightness in Brightness.values) {
    testWidgets('the feed and the new post screen meet the guidelines in ${brightness.name} mode', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpProCapApp(tester, feeds: FakeFeedRepository(posts: [samplePost(id: 'p1'), samplePost(id: 'p2')]));

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await tester.tap(find.text('Write a post'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
