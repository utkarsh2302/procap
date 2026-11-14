// The app's real feed queries against the local Supabase, so a query string the database rejects fails here
// instead of on a phone. Widget tests use fakes and cannot catch that.
@Tags(['api'])
library;

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/event_logger.dart';
import 'package:procap/features/auth/device_repository.dart';
import 'package:procap/features/consent/consent_kind.dart';
import 'package:procap/features/consent/consent_repository.dart';
import 'package:procap/features/feed/comments_repository.dart';
import 'package:procap/features/feed/feed_repository.dart';
import 'package:procap/features/moderation/report_reason.dart';
import 'package:procap/features/moderation/report_repository.dart';
import 'package:procap/features/profile/city.dart';
import 'package:procap/features/profile/profile_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A signed-in test person with a profile, and their own client.
typedef TestPerson = ({String id, SupabaseClient client});

void main() {
  final environment = Platform.environment;
  final apiUrl = environment['API_URL'] ?? 'http://127.0.0.1:57321';
  final admin = SupabaseClient(apiUrl, environment['SERVICE_ROLE_KEY'] ?? '');
  final run = Random.secure().nextInt(1 << 32).toRadixString(16);
  final people = <TestPerson>[];

  Future<TestPerson> signUp(String name) async {
    final email = 'api-$name-$run@example.test';
    const password = 'api-test-password';
    final user = (await admin.auth.admin.createUser(AdminUserAttributes(email: email, password: password, emailConfirm: true))).user!;
    final client = SupabaseClient(
      apiUrl,
      environment['ANON_KEY'] ?? '',
      authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
    );
    await client.auth.signInWithPassword(email: email, password: password);
    // DeviceRepository.register keeps its id in secure storage, which plain Dart tests do not have.
    await client.rpc<void>('register_device', params: {'device_id': newDeviceId(), 'platform': 'android'});
    await ConsentRepository(client).record({ConsentKind.core: true, ConsentKind.personalisedFeed: true});
    await ProfileRepository(client).createProfile(
      user.id,
      NewProfile(fullName: name, city: City.jaipur, preferredLanguage: 'en', confirmedAdult: true),
    );
    final person = (id: user.id, client: client);
    people.add(person);
    return person;
  }

  tearDownAll(() async {
    for (final person in people) {
      await admin.auth.admin.deleteUser(person.id);
    }
  });

  test('posts, tags, likes and comments work end to end', () async {
    final asha = await signUp('Asha');
    final ravi = await signUp('Ravi');
    final tag = 'apicheck$run';

    await FeedRepository(asha.client).createPost(userId: asha.id, body: 'Plots near Ajmer Road #$tag');

    final raviFeed = FeedRepository(ravi.client);
    final post = (await raviFeed.fetchPage()).firstWhere((post) => post.authorId == asha.id);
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
}
