import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'chat_controller.dart';
import 'chat_media.dart';
import 'chat_message.dart';

/// One message as a bubble: the reader's own on the right, the other person's on the left, like WhatsApp.
/// The reader's own show [tick] (a clock while sending, then one or two ticks); a failed one says so and retries on
/// tap. In a group, others' messages show [senderName] on top.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.mine,
    this.tick,
    this.senderName,
    this.onRetry,
    this.onLongPress,
  });

  final ChatMessage message;
  final bool mine;
  final MessageTick? tick;
  final String? senderName;
  final VoidCallback? onRetry;

  /// Long press on someone else's message reports it, like WhatsApp.
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final colors = theme.colorScheme;
    final foreground = mine ? colors.onPrimaryContainer : colors.onSurface;
    final time = DateFormat.jm(Localizations.localeOf(context).toLanguageTag()).format(message.createdAt.toLocal());
    final failed = message.status == MessageStatus.failed;
    final bubble = DecoratedBox(
      decoration: BoxDecoration(
        // The other person's bubbles are white on the grey page, like WhatsApp; mine use the accent.
        color: failed ? colors.errorContainer : (mine ? colors.primaryContainer : colors.surface),
        borderRadius: BorderRadius.circular(Radii.container),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.x3, vertical: Spacing.x2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (senderName case final name?)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(name, style: theme.textTheme.labelLarge?.copyWith(color: colors.primary)),
              ),
            switch (message.kind) {
              MessageKind.photo => ChatPhoto(message: message),
              MessageKind.voice => VoiceNotePlayer(message: message, color: failed ? colors.onErrorContainer : foreground),
              MessageKind.text => const SizedBox.shrink(),
            },
            if (message.body case final body?)
              Text(body, style: theme.textTheme.bodyLarge?.copyWith(color: failed ? colors.onErrorContainer : foreground)),
            const SizedBox(height: Spacing.x1),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(time, style: theme.textTheme.bodySmall?.copyWith(color: failed ? colors.onErrorContainer : foreground)),
                if (tick case final tick?) ...[
                  const SizedBox(width: Spacing.x1),
                  switch (tick) {
                    // The palette has no blue, so read ticks stand out by being full strength; the others are faded.
                    MessageTick.sending =>
                      Icon(Icons.schedule, size: 16, color: foreground.withValues(alpha: 0.7), semanticLabel: l10n.messageSending),
                    MessageTick.sent =>
                      Icon(Icons.done, size: 16, color: foreground.withValues(alpha: 0.7), semanticLabel: l10n.messageSentLabel),
                    MessageTick.delivered =>
                      Icon(Icons.done_all, size: 16, color: foreground.withValues(alpha: 0.7), semanticLabel: l10n.messageDelivered),
                    MessageTick.read => Icon(Icons.done_all, size: 18, color: foreground, semanticLabel: l10n.messageRead),
                    MessageTick.failed => Icon(Icons.error_outline, size: 16, color: colors.onErrorContainer),
                  },
                ],
              ],
            ),
            if (failed)
              Text(l10n.messageNotSent, style: theme.textTheme.bodySmall?.copyWith(color: colors.onErrorContainer)),
          ],
        ),
      ),
    );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.x1),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
          child: onRetry == null && onLongPress == null
              ? bubble
              : Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(Radii.container),
                    onTap: onRetry,
                    onLongPress: onLongPress,
                    child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: bubble),
                  ),
                ),
        ),
      ),
    );
  }
}
