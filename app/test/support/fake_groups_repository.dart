import 'package:procap/features/groups/community_group.dart';
import 'package:procap/features/groups/groups_repository.dart';

import 'fake_auth_service.dart';

/// Groups in memory, for tests, following the server's rules (members only, removed members stay out).
class FakeGroupsRepository implements GroupsRepository {
  final Map<String, CommunityGroup> groups = {};
  final Map<String, Map<String, GroupRole>> roles = {};
  final Map<String, List<GroupThread>> threadsByGroup = {};
  final Map<String, List<ThreadReply>> repliesByThread = {};

  /// Adds a group the reader is in with [role] (or not in, when null).
  void addGroup(CommunityGroup group, {GroupRole? role}) {
    groups[group.id] = group;
    if (role != null) roles[group.id] = {FakeAuthService.userId: role};
  }

  @override
  Future<List<CommunityGroup>> myGroups(String myId) async => [
        for (final MapEntry(key: id, value: members) in roles.entries)
          if (members[myId] case final role? when role != GroupRole.removed) groups[id]!,
      ];

  @override
  Future<List<CommunityGroup>> cityGroups(String city, {CommunityGroup? after}) async =>
      after == null ? groups.values.where((group) => group.parentId == null).toList() : const [];

  @override
  Future<CommunityGroup> group(String groupId) async => groups[groupId]!;

  @override
  Future<GroupRole?> myRole(String groupId, String myId) async => roles[groupId]?[myId];

  @override
  Future<List<CommunityGroup>> subGroups(String groupId) async => groups.values.where((group) => group.parentId == groupId).toList();

  @override
  Future<List<GroupMember>> members(String groupId) async => [
        for (final MapEntry(key: id, value: role) in (roles[groupId] ?? const <String, GroupRole>{}).entries)
          if (role != GroupRole.removed) (id: id, name: id == FakeAuthService.userId ? 'Asha Sharma' : 'Ravi Meena', photoPath: null, isAdmin: role == GroupRole.admin),
      ];

  @override
  Future<String> create(String name, {String? description, String? parentId}) async {
    final id = 'g${groups.length + 1}';
    addGroup(CommunityGroup(id: id, name: name, description: description, parentId: parentId, memberCount: 1), role: GroupRole.admin);
    return id;
  }

  @override
  Future<void> join(String groupId) async => (roles[groupId] ??= {})[FakeAuthService.userId] = GroupRole.member;

  @override
  Future<void> leave(String groupId) async => roles[groupId]?.remove(FakeAuthService.userId);

  @override
  Future<void> removeMember(String groupId, String personId) async => roles[groupId]![personId] = GroupRole.removed;

  @override
  Future<void> removeThread(String threadId) async {
    for (final threads in threadsByGroup.values) {
      threads.removeWhere((thread) => thread.id == threadId);
    }
  }

  @override
  Future<List<GroupThread>> threads(String groupId, {GroupThread? after}) async {
    final sorted = [...threadsByGroup[groupId] ?? const <GroupThread>[]]..sort((a, b) => b.upvoteCount.compareTo(a.upvoteCount));
    return after == null ? sorted : const [];
  }

  @override
  Future<GroupThread> thread(String threadId) async => threadsByGroup.values.expand((threads) => threads).firstWhere((thread) => thread.id == threadId);

  @override
  Future<void> startThread(String groupId, String title, String? body) async => (threadsByGroup[groupId] ??= []).add(
        GroupThread(id: 't${title.hashCode}', groupId: groupId, authorId: FakeAuthService.userId, authorName: 'Asha Sharma', title: title, body: body, createdAt: DateTime.now()),
      );

  final Set<String> upvoted = {};

  @override
  Future<void> upvote(String threadId) async => upvoted.add(threadId);

  @override
  Future<void> removeUpvote(String threadId) async => upvoted.remove(threadId);

  @override
  Future<List<ThreadReply>> replies(String threadId, {ThreadReply? after}) async =>
      after == null ? [...repliesByThread[threadId] ?? const <ThreadReply>[]] : const [];

  @override
  Future<ThreadReply> reply(String threadId, String body) async {
    final reply = ThreadReply(id: 'r${body.hashCode}', authorId: FakeAuthService.userId, authorName: 'Asha Sharma', body: body, createdAt: DateTime.now());
    (repliesByThread[threadId] ??= []).add(reply);
    return reply;
  }
}

GroupThread sampleThread(String id, String groupId, String title, {int upvotes = 0, int replies = 0}) => GroupThread(
      id: id,
      groupId: groupId,
      authorId: 'b0000000-0000-0000-0000-000000000002',
      authorName: 'Ravi Meena',
      title: title,
      upvoteCount: upvotes,
      replyCount: replies,
      createdAt: DateTime.now().toUtc(),
    );
