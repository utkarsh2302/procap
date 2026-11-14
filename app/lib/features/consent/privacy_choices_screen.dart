import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import 'consent_kind.dart';
import 'consent_repository.dart';
import 'consent_switch_tile.dart';

final _currentChoicesProvider = FutureProvider.autoDispose<Map<ConsentKind, bool>>(
  (ref) => ref.watch(consentRepositoryProvider).currentChoices(),
);

/// Opened from Profile: change any optional consent at any time. Each change is saved at once.
class PrivacyChoicesScreen extends ConsumerStatefulWidget {
  const PrivacyChoicesScreen({super.key});

  @override
  ConsumerState<PrivacyChoicesScreen> createState() => _PrivacyChoicesScreenState();
}

class _PrivacyChoicesScreenState extends ConsumerState<PrivacyChoicesScreen> {
  /// Choices changed on this screen, shown at once while they save.
  final Map<ConsentKind, bool> _changed = {};

  Future<void> _change(ConsentKind kind, bool granted) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final previous = _changed[kind];
    setState(() => _changed[kind] = granted);
    try {
      await ref.read(consentRepositoryProvider).record({kind: granted});
    } catch (error) {
      if (!mounted) return;
      setState(() => previous == null ? _changed.remove(kind) : _changed[kind] = previous);
      messenger.showSnackBar(SnackBar(content: Text('${l10n.choiceNotSaved} ${friendlyErrorMessage(error, l10n)}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final saved = ref.watch(_currentChoicesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.privacyChoices)),
      body: switch (saved) {
        AsyncData(:final value) => ListView(
            padding: const EdgeInsets.symmetric(vertical: Spacing.x2),
            children: [
              for (final kind in ConsentKind.optional)
                ConsentSwitchTile(
                  kind: kind,
                  value: _changed[kind] ?? value[kind] ?? false,
                  onChanged: (granted) => _change(kind, granted),
                ),
              Padding(
                padding: const EdgeInsets.all(Spacing.x4),
                child: Text(l10n.privacyCoreNote, style: Theme.of(context).textTheme.bodySmall),
              ),
            ],
          ),
        AsyncError(:final error) => Center(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.x6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(friendlyErrorMessage(error, l10n), textAlign: TextAlign.center),
                  const SizedBox(height: Spacing.x4),
                  FilledButton(onPressed: () => ref.invalidate(_currentChoicesProvider), child: Text(l10n.tryAgain)),
                ],
              ),
            ),
          ),
        _ => const SingleChildScrollView(child: SkeletonList()),
      },
    );
  }
}
