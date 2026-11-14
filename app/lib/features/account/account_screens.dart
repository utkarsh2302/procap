import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/button_spinner.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import '../onboarding/setup_status.dart';
import '../profile/profile_repository.dart';

/// Explains what deleting means, in plain words, with one button. The 30 days to restore are the undo.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  bool _deleting = false;

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _deleting = true);
    try {
      await ref.read(profileRepositoryProvider).deleteMyAccount();
      await ref.read(setupStatusProvider.notifier).forgetCompletion();
      await ref.read(authServiceProvider).signOut();
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.deleteAccount)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Spacing.x6, Spacing.x2, Spacing.x6, Spacing.x4),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: theme.colorScheme.error, foregroundColor: theme.colorScheme.onError),
            onPressed: _deleting ? null : _delete,
            icon: _deleting ? const ButtonSpinner() : const Icon(Icons.delete_outline),
            label: Text(l10n.deleteAccount),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.x6),
        children: [
          Text(l10n.deleteAccountWhat, style: theme.textTheme.bodyLarge),
          const SizedBox(height: Spacing.x4),
          Text(l10n.deleteAccountUndo, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }
}

/// Shown when someone signs in to an account they deleted less than 30 days ago: restore it, or sign out.
class RestoreAccountScreen extends ConsumerStatefulWidget {
  const RestoreAccountScreen({super.key});

  @override
  ConsumerState<RestoreAccountScreen> createState() => _RestoreAccountScreenState();
}

final _deletedAtProvider = FutureProvider.autoDispose<DateTime?>((ref) => ref.watch(profileRepositoryProvider).myAccountDeletedAt());

class _RestoreAccountScreenState extends ConsumerState<RestoreAccountScreen> {
  bool _restoring = false;

  Future<void> _restore() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _restoring = true);
    try {
      await ref.read(profileRepositoryProvider).restoreMyAccount();
      ref.read(setupStatusProvider.notifier).markRestored();
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
      if (mounted) setState(() => _restoring = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final deletedAt = ref.watch(_deletedAtProvider).value;
    final removalDay = deletedAt == null
        ? null
        : DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag()).format(deletedAt.add(const Duration(days: 30)).toLocal());
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Spacing.x6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Text(l10n.accountDeletedTitle, style: theme.textTheme.headlineSmall),
              const SizedBox(height: Spacing.x3),
              if (removalDay != null) Text(l10n.accountDeletedDetail(removalDay), style: theme.textTheme.bodyLarge),
              const Spacer(),
              FilledButton.icon(
                onPressed: _restoring ? null : _restore,
                icon: _restoring ? const ButtonSpinner() : const Icon(Icons.restore),
                label: Text(l10n.restoreAccount),
              ),
              const SizedBox(height: Spacing.x3),
              OutlinedButton.icon(
                onPressed: () => ref.read(authServiceProvider).signOut(),
                icon: const Icon(Icons.logout),
                label: Text(l10n.signOut),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
