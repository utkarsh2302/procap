// Groups through the app's repository against the local Supabase.
@Tags(['api'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/groups/community_group.dart';
import 'package:procap/features/groups/groups_repository.dart';

import 'test_people.dart';

void main() {
  test('a group is created, joined, discussed with upvotes and replies, and an admin removes a thread', () async {
    final asha = await signUp('AshaGroups');
    final ravi = await signUp('RaviGroups');
    final ashaGroups = GroupsRepository(asha.client);
    final raviGroups = GroupsRepository(ravi.client);

    final groupId = await ashaGroups.create('Jaipur brokers', description: 'Deals and doubts');
    expect((await raviGroups.cityGroups('jaipur')).map((group) => group.id), contains(groupId));
    await raviGroups.join(groupId);
    expect(await raviGroups.myRole(groupId, ravi.id), GroupRole.member);
    expect((await raviGroups.myGroups(ravi.id)).single.memberCount, 2);

    await raviGroups.startThread(groupId, 'Best area for plots?', null);
    await raviGroups.startThread(groupId, 'Is Jagatpura good for rentals?', 'Near the college');
    final jagatpura = (await ashaGroups.threads(groupId)).firstWhere((thread) => thread.title.startsWith('Is Jagatpura'));
    await ashaGroups.upvote(jagatpura.id);
    await ashaGroups.upvote(jagatpura.id);
    final top = await raviGroups.threads(groupId);
    expect(top.first.title, 'Is Jagatpura good for rentals?');
    expect(top.first.upvoteCount, 1);
    expect((await ashaGroups.threads(groupId)).first.upvotedByMe, isTrue);

    final reply = await ashaGroups.reply(jagatpura.id, 'Yes, good demand');
    expect(reply.authorName, 'AshaGroups');
    expect((await raviGroups.replies(jagatpura.id)).single.body, 'Yes, good demand');
    expect((await raviGroups.members(groupId)).map((member) => member.isAdmin), unorderedEquals([true, false]));

    await ashaGroups.removeThread(jagatpura.id);
    expect((await raviGroups.threads(groupId)).map((thread) => thread.title), ['Best area for plots?']);
  });
}
