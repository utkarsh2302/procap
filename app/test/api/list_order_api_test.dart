@Tags(['api'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/feed/comments_repository.dart';
import 'package:procap/features/feed/feed_repository.dart';
import 'package:procap/features/groups/groups_repository.dart';

import 'test_people.dart';

// supabase-dart sorts descending unless told otherwise, so each list's order is proved against the real database.
void main() {
  test('comments and thread replies read oldest first, and trending tags most popular first', () async {
    final asha = await signUp('AshaOrder');
    await FeedRepository(asha.client).createPost(userId: asha.id, body: 'Order check');
    final post = (await FeedRepository(asha.client).fetchPage()).firstWhere((post) => post.authorId == asha.id);
    final comments = CommentsRepository(asha.client);
    await comments.addComment((postId: post.id, parentId: null), 'first');
    await comments.addComment((postId: post.id, parentId: null), 'second');
    expect((await comments.fetchPage((postId: post.id, parentId: null))).map((comment) => comment.body), ['first', 'second']);

    final groups = GroupsRepository(asha.client);
    final groupId = await groups.create('Order check ${asha.id.substring(0, 8)}');
    await groups.startThread(groupId, 'Question', null);
    final thread = (await groups.threads(groupId)).single;
    await groups.reply(thread.id, 'first');
    await groups.reply(thread.id, 'second');
    expect((await groups.replies(thread.id)).map((reply) => reply.body), ['first', 'second']);

    await admin.from('trending_hashtags').insert([
      {'city': 'udaipur', 'rank': 2, 'tag': 'ordertwo', 'author_count': 3},
      {'city': 'udaipur', 'rank': 1, 'tag': 'orderone', 'author_count': 5},
    ]);
    addTearDown(() => admin.from('trending_hashtags').delete().inFilter('tag', ['orderone', 'ordertwo']));
    expect(await FeedRepository(asha.client).trendingTags('udaipur'), ['orderone', 'ordertwo']);
  });

  test('comments made at the same instant page oldest first without repeats or gaps', () async {
    final asha = await signUp('AshaCommentPages');
    await FeedRepository(asha.client).createPost(userId: asha.id, body: 'Paging check');
    final post = (await FeedRepository(asha.client).fetchPage()).firstWhere((post) => post.authorId == asha.id);
    final sameInstant = DateTime.now().toUtc().toIso8601String();
    await admin.from('post_comments').insert([
      for (var n = 0; n < commentsPageSize + 5; n++)
        {'post_id': post.id, 'author_id': asha.id, 'body': 'Tie $n', 'created_at': sameInstant},
    ]);
    final comments = CommentsRepository(asha.client);
    final thread = (postId: post.id, parentId: null);
    final first = await comments.fetchPage(thread);
    final second = await comments.fetchPage(thread, after: first.last);
    final ids = [...first, ...second].map((comment) => comment.id).toList();
    expect(ids, hasLength(commentsPageSize + 5));
    expect(ids.toSet(), hasLength(ids.length), reason: 'no comment repeats across the pages');
    expect(ids, [...ids]..sort(), reason: 'equal times are ordered by id, ascending, on both pages');
  });

  test('group members read earliest first, and city groups with equal sizes page without repeats', () async {
    final asha = await signUp('AshaGroupsOrder');
    final ravi = await signUp('RaviGroupsOrder');
    final groups = GroupsRepository(asha.client);
    final groupId = await groups.create('Members order ${asha.id.substring(0, 8)}');
    await GroupsRepository(ravi.client).join(groupId);
    expect((await groups.members(groupId)).map((member) => member.name), ['AshaGroupsOrder', 'RaviGroupsOrder']);

    // 25 groups of the same size in a city of their own, so the second page continues through equal sizes. No creator,
    // so the five-new-groups-a-day limit does not apply.
    final made = await admin.from('community_groups').insert([
      for (var n = 0; n < 25; n++) {'name': 'Tie $n', 'city': 'order_city'},
    ]).select('id');
    addTearDown(() => admin.from('community_groups').delete().eq('city', 'order_city'));
    final first = await groups.cityGroups('order_city');
    final second = await groups.cityGroups('order_city', after: first.last);
    final seen = [...first, ...second].map((group) => group.id).toList();
    expect(seen.toSet(), hasLength(25), reason: 'every group once: ${made.length} made');
    expect(seen, hasLength(25));
  });
}
