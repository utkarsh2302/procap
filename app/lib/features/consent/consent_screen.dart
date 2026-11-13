import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/button_spinner.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/setup_status.dart';
import 'consent_kind.dart';
import 'consent_repository.dart';
import 'consent_switch_tile.dart';

/// First-run privacy step, shown before any profile data is stored. The core agreement is required;
/// every other choice starts off and needs the person's own tap (no pre-ticked consent).
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _agreedToCore = false;
  final Map<ConsentKind, bool> _optionalChoices = {for (final kind in ConsentKind.optional) kind: false};
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (!_agreedToCore || _saving) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(consentRepositoryProvider).record({ConsentKind.core: true, ..._optionalChoices});
      ref.read(setupStatusProvider.notifier).markConsentGiven();
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error, l10n));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      // Continue stays pinned in view, so the one main action is never hidden below the choices.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Spacing.x6, Spacing.x2, Spacing.x6, Spacing.x4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error case final error?) ...[
                Text(error, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
                const SizedBox(height: Spacing.x2),
              ],
              FilledButton(
                onPressed: _agreedToCore && !_saving ? _save : null,
                child: _saving ? const ButtonSpinner() : Text(l10n.continueButton),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: Spacing.x6),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.x6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.privacyTitle, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: Spacing.x2),
                  Text(l10n.privacyIntro, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
            const SizedBox(height: Spacing.x4),
            CheckboxListTile(
              value: _agreedToCore,
              onChanged: (agreed) => setState(() => _agreedToCore = agreed ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(ConsentKind.core.title(l10n)),
              subtitle: Text(ConsentKind.core.detail(l10n)),
              isThreeLine: true,
            ),
            const SizedBox(height: Spacing.x4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.x6),
              child: Text(l10n.privacyChoicesHeading, style: theme.textTheme.titleMedium),
            ),
            for (final kind in ConsentKind.optional)
              ConsentSwitchTile(
                kind: kind,
                value: _optionalChoices[kind]!,
                onChanged: (granted) => setState(() => _optionalChoices[kind] = granted),
              ),
          ],
        ),
      ),
    );
  }
}
