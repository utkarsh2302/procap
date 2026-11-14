import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/code_point_limit_formatter.dart';
import '../../core/photo_picker.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'chat_controller.dart';
import 'voice_recorder.dart';

/// Same limit as the database.
const _maxMessageLength = 4000;

/// The bottom of a chat, like WhatsApp: a photo button, the text box, and Send, or, while the box is empty,
/// a Voice button to hold while speaking (release to send).
class ChatComposer extends ConsumerStatefulWidget {
  const ChatComposer({super.key, required this.conversationId});

  final String conversationId;

  @override
  ConsumerState<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends ConsumerState<ChatComposer> {
  final _bodyController = TextEditingController();
  Timer? _recordingTimer;
  Duration? _recorded;

  ChatController get _chat => ref.read(chatProvider(widget.conversationId).notifier);

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _bodyController.dispose();
    super.dispose();
  }

  void _send() {
    final body = _bodyController.text.trim();
    if (body.isEmpty) return;
    _bodyController.clear();
    setState(() {});
    _chat.send(body);
  }

  Future<void> _sendPhoto() async {
    final photo = await pickPhoto(context, maxDimension: 1600);
    if (photo != null) await _chat.sendPhoto(photo);
  }

  void _hint(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _startRecording() async {
    final l10n = AppLocalizations.of(context);
    if (!await ref.read(voiceRecorderProvider).start()) {
      _hint(l10n.microphoneNeeded);
      return;
    }
    if (!mounted) return;
    setState(() => _recorded = Duration.zero);
    _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _recorded = Duration(seconds: timer.tick));
      if (Duration(seconds: timer.tick) >= maxVoiceNoteLength) _stopRecording();
    });
  }

  Future<void> _stopRecording() async {
    if (_recorded == null) return;
    final l10n = AppLocalizations.of(context);
    _recordingTimer?.cancel();
    setState(() => _recorded = null);
    final recording = await ref.read(voiceRecorderProvider).stop();
    if (recording == null) return;
    // A tap or a slip is not a message.
    if (recording.length < const Duration(seconds: 1)) {
      _hint(l10n.holdToRecord);
      return;
    }
    final length = recording.length > maxVoiceNoteLength ? maxVoiceNoteLength : recording.length;
    await _chat.sendVoice(recording.path, length);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final recorded = _recorded;
    final typing = _bodyController.text.trim().isNotEmpty;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(Spacing.x2, Spacing.x2, Spacing.x3, Spacing.x2 + MediaQuery.viewInsetsOf(context).bottom),
        child: Row(
          children: [
            IconButton(tooltip: l10n.sendPhoto, onPressed: recorded == null ? _sendPhoto : null, icon: const Icon(Icons.photo_camera_outlined)),
            Expanded(
              child: recorded != null
                  ? Row(
                      children: [
                        Icon(Icons.fiber_manual_record, color: theme.colorScheme.error, size: 16),
                        const SizedBox(width: Spacing.x2),
                        Text(_clock(recorded), style: theme.textTheme.titleMedium),
                        const SizedBox(width: Spacing.x2),
                        Expanded(child: Text(l10n.releaseToSend, style: theme.textTheme.bodyMedium, overflow: TextOverflow.ellipsis)),
                      ],
                    )
                  : TextField(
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
            if (typing)
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed: _send,
                icon: const Icon(Icons.send),
                label: Text(l10n.sendButton),
              )
            else
              // Hold to record, like WhatsApp's microphone; a tap explains how.
              Semantics(
                button: true,
                label: l10n.voiceButton,
                hint: l10n.holdToRecord,
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: () => _hint(l10n.holdToRecord),
                  onLongPressStart: (_) => _startRecording(),
                  onLongPressEnd: (_) => _stopRecording(),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 56, minWidth: 56),
                    padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
                    decoration: BoxDecoration(
                      color: recorded != null ? theme.colorScheme.error : theme.colorScheme.primary,
                      borderRadius: BorderRadius.circular(Radii.container),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.mic, color: theme.colorScheme.onPrimary),
                        const SizedBox(width: Spacing.x2),
                        Text(l10n.voiceButton, style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onPrimary)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 0:05, 1:30.
String _clock(Duration length) => '${length.inMinutes}:${(length.inSeconds % 60).toString().padLeft(2, '0')}';

/// A voice note's length as shown on its bubble.
String voiceNoteClock(Duration length) => _clock(length);
