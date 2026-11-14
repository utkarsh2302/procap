import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/button_spinner.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import 'community_group.dart';
import 'groups_providers.dart';
import 'groups_repository.dart';
import 'thread_tile.dart';

/// One group: its name and members, Join or Leave, its sub-groups, and its threads, most upvoted first.
/// Members start threads (the main action); admins can remove threads.
class GroupScreen extends ConsumerWidget {
  const GroupScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final group = ref.watch(communityGroupProvider(groupId));
    final role = ref.watch(myGroupRoleProvider(groupId));
    final isMember = role.value == GroupRole.member || role.value == GroupRole.admin;
    return Scaffold(
      appBar: AppBar(title: Text(group.value?.name ?? '')),
      floatingActionButton: isMember
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/profile/groups/$groupId/new-thread'),
              icon: const Icon(Icons.edit_outlined),
              label: Text(l10n.newThread),
            )
          : null,
      body: switch (group) {
        AsyncValue(:final value?) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(communityGroupProvider(groupId));
              ref.invalidate(subGroupsProvider(groupId));
              await ref.refresh(groupThreadsProvider(groupId).future).then((_) {}, onError: (_) {});
            },
            child: _body(context, ref, value, role.value, isMember),
          ),
        AsyncValue(:final error?) => Center(child: Text(friendlyErrorMessage(error, l10n))),
        _ => const SkeletonList(),
      },
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, CommunityGroup group, GroupRole? role, bool isMember) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final threads = ref.watch(groupThreadsProvider(groupId));
    final subGroups = ref.watch(subGroupsProvider(groupId)).value ?? const [];
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        Padding(
          padding: const EdgeInsets.all(Spacing.x4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (group.description case final description?) Text(description, style: theme.textTheme.bodyLarge),
              TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: isMember ? () => context.push('/profile/groups/$groupId/members') : null,
                icon: const Icon(Icons.people_alt_outlined),
                label: Text(l10n.memberCount(group.memberCount)),
              ),
              if (role != GroupRole.removed) _JoinButton(groupId: groupId, isMember: isMember),
            ],
          ),
        ),
        if (subGroups.isNotEmpty || isMember && group.parentId == null)
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
              children: [
                for (final sub in subGroups)
                  Padding(
                    padding: const EdgeInsets.only(right: Spacing.x2),
                    child: Center(
                      child: ActionChip(
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        label: Text(sub.name),
                        onPressed: () => context.push('/profile/groups/${sub.id}'),
                      ),
                    ),
                  ),
                if (isMember && group.parentId == null)
                  Center(
                    child: ActionChip(
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      avatar: const Icon(Icons.add),
                      label: Text(l10n.addSubGroup),
                      onPressed: () => context.push('/profile/groups/new?parent=$groupId'),
                    ),
                  ),
              ],
            ),
          ),
        const Divider(),
        if (!isMember)
          Padding(padding: const EdgeInsets.all(Spacing.x4), child: Text(l10n.joinToRead, style: theme.textTheme.bodyLarge))
        else
          ...switch (threads) {
            AsyncValue(:final value?) when value.items.isEmpty =>
              [Padding(padding: const EdgeInsets.all(Spacing.x4), child: Text(l10n.noThreadsYet, style: theme.textTheme.bodyLarge))],
            AsyncValue(:final value?) => [
                for (final thread in value.items) ThreadTile(thread: thread, isAdmin: role == GroupRole.admin),
                if (value.loadMoreError case final error?)
                  TextButton(
                    onPressed: ref.read(groupThreadsProvider(groupId).notifier).loadMore,
                    child: Text('${friendlyErrorMessage(error, l10n)} ${l10n.tryAgain}'),
                  )
                else if (value.hasMore)
                  Builder(builder: (context) {
                    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(groupThreadsProvider(groupId).notifier).loadMore());
                    return const SkeletonList();
                  }),
              ],
            AsyncValue(:final error?) => [Padding(padding: const EdgeInsets.all(Spacing.x4), child: Text(friendlyErrorMessage(error, l10n)))],
            _ => [const SkeletonList()],
          },
      ],
    );
  }
}

class _JoinButton extends ConsumerStatefulWidget {
  const _JoinButton({required this.groupId, required this.isMember});

  final String groupId;
  final bool isMember;

  @override
  ConsumerState<_JoinButton> createState() => _JoinButtonState();
}

class _JoinButtonState extends ConsumerState<_JoinButton> {
  bool _busy = false;

  Future<void> _toggle() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final repository = ref.read(groupsRepositoryProvider);
      await (widget.isMember ? repository.leave(widget.groupId) : repository.join(widget.groupId));
      ref
        ..invalidate(myGroupRoleProvider(widget.groupId))
        ..invalidate(communityGroupProvider(widget.groupId))
        ..invalidate(groupThreadsProvider(widget.groupId))
        ..invalidate(myGroupsProvider);
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final icon = _busy ? const ButtonSpinner() : null;
    return widget.isMember
        ? OutlinedButton.icon(onPressed: _busy ? null : _toggle, icon: icon ?? const Icon(Icons.logout), label: Text(l10n.leaveGroup))
        : FilledButton.icon(onPressed: _busy ? null : _toggle, icon: icon ?? const Icon(Icons.group_add), label: Text(l10n.joinGroup));
  }
}
