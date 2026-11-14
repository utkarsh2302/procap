import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/feed/feed_screen.dart';
import 'package:procap/features/feed/post_card.dart';

import '../../support/fake_comments_repository.dart';
import '../../support/fake_feed_repository.dart';
import '../../support/pump_app.dart';

void main() {
  /// Taps the hashtag [text] inside a post's text, where it is part of a longer sentence.
  Future<void> tapHashtag(WidgetTester tester, String text) async {
    await tester.tapOnText(find.textRange.ofSubstring(text));
    await tester.pumpAndSettle();
  }

  group('hashtagSegments', () {
    test('splits the text into plain parts and the tags the server found', () {
      expect(hashtagSegments('Plots near #Jaipur, call now #2BHK', ['jaipur', '2bhk']), [
        (text: 'Plots near ', tag: null),
        (text: '#Jaipur', tag: 'jaipur'),
        (text: ', call now ', tag: null),
        (text: '#2BHK', tag: '2bhk'),
      ]);
    });

    test('links only the tag part of a word, the way the server reads it', () {
      expect(hashtagSegments("#jaipur's best", ['jaipur']), [
        (text: '#jaipur', tag: 'jaipur'),
        (text: "'s best", tag: null),
      ]);
    });

    test('prefers the longest tag, and leaves words that are not tags alone', () {
      expect(hashtagSegments('#jaipurwala #notatag', ['jaipur', 'jaipurwala']), [
        (text: '#jaipurwala', tag: 'jaipurwala'),
        (text: ' #notatag', tag: null),
      ]);
    });

    test('a tag the server did not save is not linked, even when a saved tag starts the same way', () {
      expect(hashtagSegments('#jaipurplots and #jaipur', ['jaipur']), [
        (text: '#jaipurplots and ', tag: null),
        (text: '#jaipur', tag: 'jaipur'),
      ]);
    });

    test('Hindi tags work', () {
      expect(hashtagSegments('नया #जयपुर', ['जयपुर']), [(text: 'नया ', tag: null), (text: '#जयपुर', tag: 'जयपुर')]);
    });
  });

  testWidgets('tapping a hashtag in a post lists every post with that tag', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(
      tester,
      feeds: FakeFeedRepository(posts: [
        samplePost(id: 'p1', body: 'Plots near Ajmer Road #Plots', tags: ['plots']),
        samplePost(id: 'p2', body: 'Flat for rent #rent', tags: ['rent']),
        samplePost(id: 'p3', body: 'More #plots in Jagatpura', tags: ['plots']),
      ]),
    );

    await tapHashtag(tester, '#Plots');

    expect(find.byType(TagScreen), findsOneWidget);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('#plots')), findsOneWidget);
    expect(find.textContaining('Ajmer Road', findRichText: true), findsOneWidget);
    expect(find.textContaining('Jagatpura', findRichText: true), findsOneWidget);
    expect(find.textContaining('Flat for rent', findRichText: true), findsNothing);
  });

  testWidgets('a tag with no posts says so', (tester) async {
    usePhoneScreen(tester);
    final feeds = FakeFeedRepository(posts: [samplePost(id: 'p1', body: 'Only #rent', tags: ['rent'])])..trending['jaipur'] = ['plots'];
    await pumpProCapApp(tester, feeds: feeds);

    await tester.tap(find.text('#plots'));
    await tester.pumpAndSettle();

    expect(find.text('No posts with this tag yet.'), findsOneWidget);
  });

  testWidgets('Home shows the tags trending in the person\'s city, and tapping one opens it', (tester) async {
    usePhoneScreen(tester);
    final feeds = FakeFeedRepository(posts: [samplePost(id: 'p1', body: 'New #plots', tags: ['plots'])])
      ..trending['jaipur'] = ['plots', 'rent']
      ..trending['kota'] = ['coaching'];
    await pumpProCapApp(tester, feeds: feeds);

    expect(find.text('Trending in Jaipur'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, '#rent'), findsOneWidget);
    expect(find.text('#coaching'), findsNothing, reason: 'another city\'s list');

    await tester.tap(find.widgetWithText(ActionChip, '#plots'));
    await tester.pumpAndSettle();
    expect(find.byType(TagScreen), findsOneWidget);
    expect(find.textContaining('New', findRichText: true), findsOneWidget);
  });

  testWidgets('with nothing trending, Home shows no trending row', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(tester, feeds: FakeFeedRepository(posts: [samplePost(id: 'p1')]));

    expect(find.textContaining('Trending'), findsNothing);
  });

  testWidgets('liking a post on a tag page updates that page', (tester) async {
    usePhoneScreen(tester);
    final feeds = FakeFeedRepository(posts: [samplePost(id: 'p1', body: 'New #plots', tags: ['plots'])]);
    await pumpProCapApp(tester, feeds: feeds);
    await tapHashtag(tester, '#plots');

    await tester.tap(find.widgetWithText(TextButton, 'Like'));
    await tester.pumpAndSettle();

    expect(feeds.likedPostIds, {'p1'});
    expect(find.text('1 like'), findsOneWidget);
  });

  testWidgets('a like on a tag page shows on Home too, when going back', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(tester, feeds: FakeFeedRepository(posts: [samplePost(id: 'p1', body: 'New #plots', tags: ['plots'])]));
    await tapHashtag(tester, '#plots');

    await tester.tap(find.widgetWithText(TextButton, 'Like'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(TagScreen), findsNothing);
    expect(find.text('1 like'), findsOneWidget);
  });

  testWidgets('a comment written from a tag page counts on that page', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(
      tester,
      feeds: FakeFeedRepository(posts: [samplePost(id: 'p1', body: 'New #plots', tags: ['plots'])]),
      comments: FakeCommentsRepository(),
    );
    await tapHashtag(tester, '#plots');

    await tester.tap(find.widgetWithText(TextButton, 'Comment'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Write a comment'), 'Price?');
    await tester.pump();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(TagScreen), findsOneWidget);
    expect(find.text('1 comment'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('hashtags meet the guidelines in ${brightness.name} mode', (tester) async {
      usePhoneScreen(tester);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final feeds = FakeFeedRepository(posts: [samplePost(id: 'p1', body: 'New #plots near #Jaipur', tags: ['plots', 'jaipur'])])
        ..trending['jaipur'] = ['plots', 'rent'];
      await pumpProCapApp(tester, feeds: feeds);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
