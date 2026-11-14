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
import 'message_bubble.dart';

/// Same limit as the database.
const _maxMessageLength = 4000;

final chatPartnerProvider = FutureProvider.autoDispose.family<ChatPartner?, String>((ref, conversationId) {
  final me = ref.watch(authServiceProvider).currentUserId;
  return me == null ? null : ref.watch(chatRepositoryProvider).fetchPartner(conversationId, me);
});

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
    final partner = ref.watch(chatPartnerProvider(widget.conversationId)).value;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: partner == null
            ? null
            : InkWell(
                onTap: () => context.push('/home/people/${partner.id}'),
                child: Row(
                  children: [
                    ProfileAvatar(photoPath: partner.photoPath, radius: 18),
                    const SizedBox(width: Spacing.x3),
                    Expanded(child: Text(partner.name, overflow: TextOverflow.ellipsis)),
                  ],
                ),
              ),
      ),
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

  /// Newest at the bottom: the list is reversed, so index 0 is the newest and the last row loads older messages.
  Widget _messages(ChatState state, AppLocalizations l10n) {
    final me = ref.watch(authServiceProvider).currentUserId;
    final controller = ref.read(chatProvider(widget.conversationId).notifier);
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: Spacing.x3, vertical: Spacing.x2),
      itemCount: state.messages.length + 1,
      itemBuilder: (context, index) {
        if (index < state.messages.length) {
          final message = state.messages[index];
          return MessageBubble(
            message: message,
            mine: message.senderId == me,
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
