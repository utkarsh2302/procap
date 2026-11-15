import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/paged_list.dart';
import '../auth/auth_service.dart';
import '../profile/profile_providers.dart';
import 'community_group.dart';
import 'groups_repository.dart';

final myGroupsProvider = FutureProvider.autoDispose<List<CommunityGroup>>((ref) async {
  final me = ref.watch(authServiceProvider).currentUserId;
  return me == null ? const [] : ref.watch(groupsRepositoryProvider).myGroups(me);
});

final communityGroupProvider =
    FutureProvider.autoDispose.family<CommunityGroup, String>((ref, groupId) => ref.watch(groupsRepositoryProvider).group(groupId));

final myGroupRoleProvider = FutureProvider.autoDispose.family<GroupRole?, String>((ref, groupId) async {
  final me = ref.watch(authServiceProvider).currentUserId;
  return me == null ? null : ref.watch(groupsRepositoryProvider).myRole(groupId, me);
});

final subGroupsProvider =
    FutureProvider.autoDispose.family<List<CommunityGroup>, String>((ref, groupId) => ref.watch(groupsRepositoryProvider).subGroups(groupId));

final groupMembersProvider =
    FutureProvider.autoDispose.family<List<GroupMember>, String>((ref, groupId) => ref.watch(groupsRepositoryProvider).members(groupId));

final groupThreadProvider =
    FutureProvider.autoDispose.family<GroupThread, String>((ref, threadId) => ref.watch(groupsRepositoryProvider).thread(threadId));

/// The biggest groups in the reader's city.
final cityGroupsProvider = AsyncNotifierProvider.autoDispose<CityGroupsController, PagedList<CommunityGroup>>(CityGroupsController.new);

class CityGroupsController extends PagedListController<CommunityGroup> {
  @override
  int get pageSize => groupsPageSize;

  @override
  Future<List<CommunityGroup>> fetchPage(CommunityGroup? after) async {
    // Only the city: other profile changes (a new photo) must not reload the list and lose its pages.
    final city = await ref.watch(myProfileProvider.selectAsync((profile) => profile?.city));
    return city == null ? const [] : ref.read(groupsRepositoryProvider).cityGroups(city.name, after: after);
  }
}

/// A group's threads, most upvoted first.
final groupThreadsProvider =
    AsyncNotifierProvider.autoDispose.family<GroupThreadsController, PagedList<GroupThread>, String>(GroupThreadsController.new);

class GroupThreadsController extends PagedListController<GroupThread> {
  GroupThreadsController(this.groupId);

  final String groupId;
  final Set<String> _upvotesInFlight = {};

  @override
  int get pageSize => groupsPageSize;

  @override
  Future<List<GroupThread>> fetchPage(GroupThread? after) => ref.read(groupsRepositoryProvider).threads(groupId, after: after);

  /// Upvotes or takes back the upvote: shown at once, put back if saving fails (the error is rethrown).
  Future<void> toggleUpvote(GroupThread thread) async {
    if (!_upvotesInFlight.add(thread.id)) return;
    final upvoted = !thread.upvotedByMe;
    updateWhere((item) => item.id == thread.id, (item) => item.withUpvote(upvoted));
    try {
      final repository = ref.read(groupsRepositoryProvider);
      await (upvoted ? repository.upvote(thread.id) : repository.removeUpvote(thread.id));
    } catch (_) {
      updateWhere((item) => item.id == thread.id, (item) => item.withUpvote(!upvoted));
      rethrow;
    } finally {
      _upvotesInFlight.remove(thread.id);
    }
  }
}

/// A thread's replies, oldest first, with the reader's new ones added at the end.
final threadRepliesProvider =
    AsyncNotifierProvider.autoDispose.family<ThreadRepliesController, PagedList<ThreadReply>, String>(ThreadRepliesController.new);

class ThreadRepliesController extends PagedListController<ThreadReply> {
  ThreadRepliesController(this.threadId);

  final String threadId;

  @override
  int get pageSize => groupsPageSize;

  @override
  Future<List<ThreadReply>> fetchPage(ThreadReply? after) => ref.read(groupsRepositoryProvider).replies(threadId, after: after);

  /// Saves the reply and shows it at the end. Throws if it cannot be saved.
  Future<void> add(String body) async {
    final reply = await ref.read(groupsRepositoryProvider).reply(threadId, body);
    append(reply, isSame: (existing) => existing.id == reply.id);
  }
}
