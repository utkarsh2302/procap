import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/code_point_limit_formatter.dart';
import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/button_spinner.dart';
import '../../l10n/app_localizations.dart';
import 'groups_providers.dart';
import 'groups_repository.dart';

/// A title field, an optional longer field, and one button: for a new group (or sub-group) and a new thread.
class _TwoFieldForm extends StatefulWidget {
  const _TwoFieldForm({
    required this.title,
    required this.firstLabel,
    required this.firstLimit,
    required this.secondLabel,
    required this.secondLimit,
    required this.buttonLabel,
    required this.buttonIcon,
    required this.onSubmit,
  });

  final String title;
  final String firstLabel;
  final int firstLimit;
  final String secondLabel;
  final int secondLimit;
  final String buttonLabel;
  final IconData buttonIcon;

  /// Saves the form; returns normally on success, throws on failure.
  final Future<void> Function(String first, String? second) onSubmit;

  @override
  State<_TwoFieldForm> createState() => _TwoFieldFormState();
}

class _TwoFieldFormState extends State<_TwoFieldForm> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final second = _second.text.trim();
      await widget.onSubmit(_first.text.trim(), second.isEmpty ? null : second);
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error, l10n));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(Spacing.x6, Spacing.x2, Spacing.x6, Spacing.x4 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error case final error?) ...[
                Text(error, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
                const SizedBox(height: Spacing.x2),
              ],
              FilledButton.icon(
                onPressed: _first.text.trim().isEmpty || _saving ? null : _submit,
                icon: _saving ? const ButtonSpinner() : Icon(widget.buttonIcon),
                label: Text(widget.buttonLabel),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.x6),
        children: [
          TextField(
            controller: _first,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [CodePointLimitFormatter(widget.firstLimit)],
            decoration: InputDecoration(labelText: widget.firstLabel),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: Spacing.x4),
          TextField(
            controller: _second,
            minLines: 3,
            maxLines: null,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [CodePointLimitFormatter(widget.secondLimit)],
            decoration: InputDecoration(labelText: widget.secondLabel),
          ),
        ],
      ),
    );
  }
}

/// A new group in the reader's city, or with [parentId], a sub-group. Opens it once made.
class NewCommunityGroupScreen extends ConsumerWidget {
  const NewCommunityGroupScreen({super.key, this.parentId});

  final String? parentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _TwoFieldForm(
      title: parentId == null ? l10n.createGroup : l10n.addSubGroup,
      firstLabel: l10n.groupName,
      firstLimit: 80,
      secondLabel: l10n.groupDescription,
      secondLimit: 500,
      buttonLabel: l10n.createGroup,
      buttonIcon: Icons.group_add,
      onSubmit: (name, description) async {
        final groupId = await ref.read(groupsRepositoryProvider).create(name, description: description, parentId: parentId);
        ref.invalidate(myGroupsProvider);
        if (parentId case final parent?) ref.invalidate(subGroupsProvider(parent));
        if (context.mounted) context.pushReplacement('/profile/groups/$groupId');
      },
    );
  }
}

/// A new thread: a question or topic, and optional details.
class NewThreadScreen extends ConsumerWidget {
  const NewThreadScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _TwoFieldForm(
      title: l10n.newThread,
      firstLabel: l10n.threadTitle,
      firstLimit: 150,
      secondLabel: l10n.threadDetails,
      secondLimit: 4000,
      buttonLabel: l10n.postButton,
      buttonIcon: Icons.send,
      onSubmit: (title, body) async {
        await ref.read(groupsRepositoryProvider).startThread(groupId, title, body);
        ref.invalidate(groupThreadsProvider(groupId));
        if (context.mounted) context.pop();
      },
    );
  }
}
