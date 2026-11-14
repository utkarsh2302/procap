import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/code_point_limit_formatter.dart';
import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import '../moderation/report_repository.dart';
import '../moderation/report_sheet.dart';
import '../profile/profile_photo.dart';
import 'chat_controller.dart';
import 'chat_message.dart';
import 'chat_repository.dart';
import 'group_avatar.dart';
import 'message_bubble.dart';

/// Same limit as the database.
const _maxMessageLength = 4000;

/// One chat, like WhatsApp: the other person on top, messages with the newest at the bottom, a box to type in.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _bodyController = TextEditingController();

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  void _send() {
    final body = _bodyController.text.trim();
    if (body.isEmpty) return;
    _bodyController.clear();
    setState(() {});
    ref.read(chatProvider(widget.conversationId).notifier).send(body);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final chat = ref.watch(chatProvider(widget.conversationId));
    final info = ref.watch(chatInfoProvider(widget.conversationId)).value;
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: info == null ? null : _title(info)),
      bottomNavigationBar: _composer(l10n),
      body: switch (chat) {
        AsyncValue(:final value?) when value.messages.isEmpty => Center(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.x6),
              child: Text(l10n.chatEmpty, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
            ),
          ),
        AsyncValue(:final value?) => _messages(value, l10n),
        AsyncValue(:final error?) => ListView(
            padding: const EdgeInsets.all(Spacing.x6),
            children: [
              Text(friendlyErrorMessage(error, l10n), style: theme.textTheme.bodyLarge),
              TextButton(onPressed: () => ref.invalidate(chatProvider(widget.conversationId)), child: Text(l10n.tryAgain)),
            ],
          ),
        _ => const SkeletonList(),
      },
    );
  }

  /// The other person (tap: their profile), or the group's name (tap: members), like WhatsApp's chat header.
  Widget _title(ChatInfo info) {
    final me = ref.read(authServiceProvider).currentUserId;
    final other = info.members.where((member) => member.id != me).firstOrNull;
    final groupTitle = info.groupTitle;
    if (groupTitle == null && other == null) return const SizedBox.shrink();
    return InkWell(
      onTap: () => groupTitle != null
          ? context.push('/chats/${widget.conversationId}/info')
          : context.push('/home/people/${other?.id}'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            if (groupTitle != null) const GroupAvatar(radius: 18) else ProfileAvatar(photoPath: other?.photoPath, radius: 18),
            const SizedBox(width: Spacing.x3),
            Expanded(child: Text(groupTitle ?? other?.name ?? '', overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }

  /// Newest at the bottom: the list is reversed, so index 0 is the newest and the last row loads older messages.
  Widget _messages(ChatState state, AppLocalizations l10n) {
    final me = ref.watch(authServiceProvider).currentUserId ?? '';
    final info = ref.watch(chatInfoProvider(widget.conversationId)).value;
    final names = {for (final member in info?.members ?? const <ChatMember>[]) member.id: member.name};
    final controller = ref.read(chatProvider(widget.conversationId).notifier);
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: Spacing.x3, vertical: Spacing.x2),
      itemCount: state.messages.length + 1,
      itemBuilder: (context, index) {
        if (index < state.messages.length) {
          final message = state.messages[index];
          final mine = message.senderId == me;
          return MessageBubble(
            message: message,
            mine: mine,
            tick: mine ? tickFor(message, me, info, state.liveReceipts) : null,
            // In a group, others' messages say who wrote them.
            senderName: info?.isGroup == true && !mine ? names[message.senderId] : null,
            onRetry: message.status == MessageStatus.failed ? () => controller.retry(message.id) : null,
            onLongPress: message.senderId == me ? null : () => showReportSheet(context, ref, ReportSubject.message, message.id),
          );
        }
        if (state.loadOlderError case final error?) {
          return TextButton(onPressed: controller.loadOlder, child: Text('${friendlyErrorMessage(error, l10n)} ${l10n.tryAgain}'));
        }
        if (state.hasOlder) WidgetsBinding.instance.addPostFrameCallback((_) => controller.loadOlder());
        return const SizedBox(height: Spacing.x4);
      },
    );
  }

  Widget _composer(AppLocalizations l10n) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            Spacing.x3,
            Spacing.x2,
            Spacing.x3,
            Spacing.x2 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _bodyController,
                  minLines: 1,
                  maxLines: 5,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: const [CodePointLimitFormatter(_maxMessageLength)],
                  decoration: InputDecoration(hintText: l10n.chatHint),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: Spacing.x2),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed: _bodyController.text.trim().isEmpty ? null : _send,
                icon: const Icon(Icons.send),
                label: Text(l10n.sendButton),
              ),
            ],
          ),
        ),
      );
}
