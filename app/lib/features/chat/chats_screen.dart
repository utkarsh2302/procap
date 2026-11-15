import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import '../companies/companies_providers.dart';
import '../companies/contact_requests_screen.dart';
import '../feed/post_card.dart';
import '../profile/profile_photo.dart';
import 'chat_message.dart';
import 'chat_summary.dart';
import 'group_avatar.dart';
import 'chats_controller.dart';

/// The Chat tab: every chat, newest message first, like WhatsApp's Chats screen.
class ChatsScreen extends ConsumerWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final chats = ref.watch(chatsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabChat)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/chats/new-group'),
        icon: const Icon(Icons.group_add),
        label: Text(l10n.newGroup),
      ),
      body: RefreshIndicator(
        onRefresh: () {
          ref.invalidate(contactRequestsProvider);
          return ref.read(chatsProvider.notifier).refresh().catchError((Object error) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
            }
          });
        },
        child: switch (chats) {
          AsyncValue(:final value?) when value.chats.isEmpty => ListView(
              padding: const EdgeInsets.all(Spacing.x6),
              children: [
                const ContactRequestsRow(),
                Text(l10n.chatsEmpty, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
              ],
            ),
          AsyncValue(:final value?) => ListView.builder(
              itemCount: value.chats.length + 2,
              itemBuilder: (context, index) {
                if (index == 0) return const ContactRequestsRow();
                if (index <= value.chats.length) return _ChatRow(chat: value.chats[index - 1]);
                if (value.loadMoreError case final error?) {
                  return TextButton(
                    onPressed: ref.read(chatsProvider.notifier).loadMore,
                    child: Text('${friendlyErrorMessage(error, l10n)} ${l10n.tryAgain}'),
                  );
                }
                if (value.hasMore) WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(chatsProvider.notifier).loadMore());
                return const SizedBox(height: Spacing.x8);
              },
            ),
          AsyncValue(:final error?) => ListView(
              padding: const EdgeInsets.all(Spacing.x6),
              children: [
                Text(friendlyErrorMessage(error, l10n), style: theme.textTheme.bodyLarge),
                TextButton(onPressed: () => ref.invalidate(chatsProvider), child: Text(l10n.tryAgain)),
              ],
            ),
          _ => const SkeletonList(),
        },
      ),
    );
  }
}

class _ChatRow extends ConsumerWidget {
  const _ChatRow({required this.chat});

  final ChatSummary chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final mine = chat.lastSenderId == ref.watch(authServiceProvider).currentUserId;
    return ListTile(
      minVerticalPadding: Spacing.x3,
      leading: chat.isGroup ? const GroupAvatar() : ProfileAvatar(photoPath: chat.otherPhotoPath, radius: 24),
      title: Text(chat.name, style: theme.textTheme.titleMedium),
      subtitle: Text(
        mine ? l10n.chatPreviewMine(_preview(chat, l10n)) : _preview(chat, l10n),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(
        postTimeLabel(chat.lastMessageAt, DateTime.now(), l10n, Localizations.localeOf(context).toLanguageTag()),
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
      onTap: () async {
        final chats = ref.read(chatsProvider.notifier);
        await context.push('/chats/${chat.conversationId}');
        // Back from the chat: its last message may have changed.
        await chats.refresh().catchError((Object _) {});
      },
    );
  }
}

/// The last message as the chat list shows it: its text, or what it was (photo with its caption, voice message).
String _preview(ChatSummary chat, AppLocalizations l10n) => switch (chat.lastMessageKind) {
      MessageKind.text => chat.lastMessagePreview,
      MessageKind.photo => chat.lastMessagePreview.isEmpty ? '📷 ${l10n.chatPhoto}' : '📷 ${chat.lastMessagePreview}',
      MessageKind.voice => '🎤 ${l10n.chatVoiceMessage}',
    };
