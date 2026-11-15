// The app's real feed queries against the local Supabase, so a query string the database rejects fails here
// instead of on a phone. Widget tests use fakes and cannot catch that.
@Tags(['api'])
library;


import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/event_logger.dart';
import 'package:procap/core/random_uuid.dart';
import 'package:procap/features/consent/consent_kind.dart';
import 'package:procap/features/consent/consent_repository.dart';
import 'package:procap/features/feed/comments_repository.dart';
import 'package:procap/features/feed/feed_repository.dart';
import 'package:procap/features/moderation/report_reason.dart';
import 'package:procap/features/moderation/report_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'test_people.dart';

void main() {
  test('posts, tags, likes and comments work end to end', () async {
    final asha = await signUp('Asha');
    final ravi = await signUp('Ravi');
    final tag = 'apicheck${randomUuid().substring(0, 8)}';

    await FeedRepository(asha.client).createPost(userId: asha.id, body: 'Plots near Ajmer Road #$tag');

    final raviFeed = FeedRepository(ravi.client);
    final post = (await raviFeed.fetchPage()).firstWhere((post) => post.authorId == asha.id);
    expect(post.authorVerified, isFalse);
    // Approving Asha's RERA check (the admin panel's review_verification) shows her tick on her posts.
    await admin.from('profiles').update({'verified': true}).eq('id', asha.id);
    expect((await raviFeed.fetchPage(tag: tag)).single.authorVerified, isTrue);
    expect(post.authorName, 'Asha');
    expect(post.tags, [tag]);
    expect((await raviFeed.fetchPage(tag: tag)).single.id, post.id);
    expect(await raviFeed.fetchPage(after: post, tag: tag), isEmpty);
    await raviFeed.trendingTags('jaipur');

    await raviFeed.like(post.id);
    await raviFeed.like(post.id);
    var seen = (await raviFeed.fetchPage(tag: tag)).single;
    expect((seen.likedByMe, seen.likeCount), (true, 1));
    await raviFeed.unlike(post.id);
    seen = (await raviFeed.fetchPage(tag: tag)).single;
    expect((seen.likedByMe, seen.likeCount), (false, 0));

    final comments = CommentsRepository(ravi.client);
    final comment = await comments.addComment((postId: post.id, parentId: null), 'Price?');
    expect(comment.authorName, 'Ravi');
    await CommentsRepository(asha.client).addComment((postId: post.id, parentId: comment.id), '40 lakh');
    expect((await comments.fetchPage((postId: post.id, parentId: null))).single.replyCount, 1);
    expect((await comments.fetchPage((postId: post.id, parentId: comment.id))).single.body, '40 lakh');
    expect((await raviFeed.fetchPage(tag: tag)).single.commentCount, 2);
  });

  test('events are saved for a person who allowed a personalised feed and refused once they turn it off', () async {
    final neha = await signUp('Neha');
    final events = EventLogger(send: (rows) => neha.client.from('events').insert(rows), isAllowed: () async => true);
    final postId = '00000000-0000-0000-0000-000000000001';

    events.log('view', subjectType: 'post', subjectId: postId, properties: {'dwell_ms': 1200});
    await events.flush();
    final saved = await admin.from('events').select('name, subject_id, properties').eq('user_id', neha.id);
    expect(saved, [
      {'name': 'view', 'subject_id': postId, 'properties': {'dwell_ms': 1200}},
    ]);

    await ConsentRepository(neha.client).record({ConsentKind.personalisedFeed: false});
    await expectLater(
      neha.client.from('events').insert({'name': 'view', 'subject_type': 'post', 'subject_id': postId}),
      throwsA(isA<PostgrestException>().having((error) => error.code, 'code', '42501')),
    );
  });

  test('reports are saved once, and the eleventh post in an hour is refused with the message the app explains', () async {
    final asha = await signUp('AshaLimits');
    final ravi = await signUp('RaviReports');
    final feed = FeedRepository(asha.client);
    for (var i = 1; i <= 10; i++) {
      await feed.createPost(userId: asha.id, body: 'Listing $i');
    }
    await expectLater(
      feed.createPost(userId: asha.id, body: 'Listing 11'),
      throwsA(isA<PostgrestException>().having((error) => error.message, 'message', 'rate_limited')),
    );

    final postId = (await FeedRepository(ravi.client).fetchPage()).firstWhere((post) => post.authorId == asha.id).id;
    final reports = ReportRepository(ravi.client);
    await reports.report(ReportSubject.post, postId, ReportReason.spam);
    await reports.report(ReportSubject.post, postId, ReportReason.scam);
    final saved = await admin.from('reports').select('subject_type, reason').eq('reporter_id', ravi.id);
    expect(saved, [
      {'subject_type': 'post', 'reason': 'spam'},
    ]);
  });

  test('the ranked Home feed pages without repeats, and keeps the time it was scored as of', () async {
    final asha = await signUp('AshaRanked');
    final ravi = await signUp('RaviRanked');
    for (var i = 0; i < 6; i++) {
      await FeedRepository(asha.client).createPost(userId: asha.id, body: 'Asha listing $i');
      await FeedRepository(ravi.client).createPost(userId: ravi.id, body: 'Ravi listing $i');
    }

    final feed = FeedRepository(asha.client);
    final first = await feed.fetchPage();
    final second = await feed.fetchPage(after: first.last);

    expect(first, hasLength(feedPageSize));
    expect(first.map((post) => post.feedCursor?.scoredAsOf).toSet(), hasLength(1));
    expect(second.map((post) => post.feedCursor?.scoredAsOf).toSet(), first.map((post) => post.feedCursor?.scoredAsOf).toSet());
    final ids = [...first, ...second].map((post) => post.id).toList();
    expect(ids.length, greaterThanOrEqualTo(12));
    // Only this test's posts: scores use live like and comment counts, and other test files like and unlike their
    // posts in parallel, which can move those across the cursor (the app drops such a repeat when it adds a page).
    final ours = [...first, ...second].where((post) => {asha.id, ravi.id}.contains(post.authorId)).map((post) => post.id).toList();
    expect(ours.toSet(), hasLength(ours.length), reason: 'no post shows twice');
  });
}
