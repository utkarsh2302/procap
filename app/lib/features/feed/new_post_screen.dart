import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/button_spinner.dart';
import '../../l10n/app_localizations.dart';
import 'feed_controller.dart';
import 'feed_repository.dart';

/// Same limit as the database.
const _maxPostLength = 2000;

/// Write a text post. One big Post button; after posting, the feed shows the new post on top.
class NewPostScreen extends ConsumerStatefulWidget {
  const NewPostScreen({super.key});

  @override
  ConsumerState<NewPostScreen> createState() => _NewPostScreenState();
}

class _NewPostScreenState extends ConsumerState<NewPostScreen> {
  final _bodyController = TextEditingController();
  bool _sending = false;
  String? _error;

  bool get _canSend => _bodyController.text.trim().isNotEmpty && !_sending;

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_canSend) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(feedRepositoryProvider).createPost(_bodyController.text.trim());
      ref.invalidate(feedProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.posted)));
      if (mounted) context.pop();
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error, l10n));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.writePost)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            Spacing.x6,
            Spacing.x2,
            Spacing.x6,
            Spacing.x4 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error case final error?) ...[
                Text(error, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
                const SizedBox(height: Spacing.x2),
              ],
              FilledButton.icon(
                onPressed: _canSend ? _send : null,
                icon: _sending ? const ButtonSpinner() : const Icon(Icons.send),
                label: Text(l10n.postButton),
              ),
            ],
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(Spacing.x6),
        child: TextField(
          controller: _bodyController,
          autofocus: true,
          maxLines: null,
          minLines: 5,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: [LengthLimitingTextInputFormatter(_maxPostLength)],
          decoration: InputDecoration(hintText: l10n.newPostHint),
          onChanged: (_) => setState(() => _error = null),
        ),
      ),
    );
  }
}
