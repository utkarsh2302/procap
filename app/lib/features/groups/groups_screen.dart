import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../chat/group_avatar.dart';
import '../profile/profile_providers.dart';
import 'community_group.dart';
import 'groups_providers.dart';
import '../../core/widgets/load_more_footer.dart';

/// Groups, like Facebook's: the reader's groups, then the biggest groups in their city. Main action: Create group.
class GroupsScreen extends ConsumerWidget {
  const GroupsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final mine = ref.watch(myGroupsProvider);
    final city = ref.watch(myProfileProvider).value?.city;
    final cityGroups = ref.watch(cityGroupsProvider);
    final myIds = {for (final group in mine.value ?? const <CommunityGroup>[]) group.id};
    final discover = cityGroups.value;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.groups)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/profile/groups/new'),
        icon: const Icon(Icons.group_add),
        label: Text(l10n.createGroup),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myGroupsProvider);
          await ref.refresh(cityGroupsProvider.future).then((_) {}, onError: (_) {});
        },
        child: ListView(
          children: [
            _Heading(l10n.myGroups),
            ...switch (mine) {
              AsyncValue(:final value?) when value.isEmpty => [_Note(l10n.noGroupsYet)],
              AsyncValue(:final value?) => [for (final group in value) GroupRow(group: group)],
              AsyncValue(:final error?) => [_Note(friendlyErrorMessage(error, l10n))],
              _ => [const SkeletonList()],
            },
            if (city != null) _Heading(l10n.groupsInCity(city.label(l10n))),
            ...switch (cityGroups) {
              AsyncValue(:final value?) => [
                  for (final group in value.items.where((group) => !myIds.contains(group.id))) GroupRow(group: group),
                ],
              AsyncValue(:final error?) => [_Note(friendlyErrorMessage(error, l10n))],
              _ => [const SkeletonList()],
            },
            if (discover != null)
              LoadMoreFooter(
                hasMore: discover.hasMore,
                error: discover.loadMoreError,
                onLoadMore: ref.read(cityGroupsProvider.notifier).loadMore,
              ),
            const SizedBox(height: 96),
          ],
        ),
      ),
    );
  }
}

/// A group's picture, name and member count; tap to open it.
class GroupRow extends StatelessWidget {
  const GroupRow({super.key, required this.group});

  final CommunityGroup group;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      leading: const GroupAvatar(),
      title: Text(group.name),
      subtitle: Text(l10n.memberCount(group.memberCount)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push('/profile/groups/${group.id}'),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Spacing.x4, Spacing.x6, Spacing.x4, Spacing.x2),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.x4, vertical: Spacing.x2),
        child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
      );
}
