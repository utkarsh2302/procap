import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/friendly_error_message.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import '../profile/profile_photo.dart';
import 'community_group.dart';
import 'groups_providers.dart';
import 'groups_repository.dart';

/// A group's members; admins can remove someone (they cannot join again).
class GroupMembersScreen extends ConsumerWidget {
  const GroupMembersScreen({super.key, required this.groupId});

  final String groupId;

  Future<void> _remove(BuildContext context, WidgetRef ref, String personId) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(groupsRepositoryProvider).removeMember(groupId, personId);
      ref
        ..invalidate(groupMembersProvider(groupId))
        ..invalidate(communityGroupProvider(groupId));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final me = ref.watch(authServiceProvider).currentUserId;
    final isAdmin = ref.watch(myGroupRoleProvider(groupId)).value == GroupRole.admin;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.groupMembers)),
      body: switch (ref.watch(groupMembersProvider(groupId))) {
        AsyncValue(:final value?) => ListView(
            children: [
              for (final member in value)
                ListTile(
                  leading: ProfileAvatar(photoPath: member.photoPath, radius: 20),
                  title: Text(member.name),
                  subtitle: member.isAdmin ? Text(l10n.groupAdmin) : null,
                  trailing: isAdmin && member.id != me
                      ? TextButton(
                          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                          onPressed: () => _remove(context, ref, member.id),
                          child: Text(l10n.removeFromGroup),
                        )
                      : null,
                ),
            ],
          ),
        AsyncValue(:final error?) => Center(child: Text(friendlyErrorMessage(error, l10n))),
        _ => const SkeletonList(),
      },
    );
  }
}
