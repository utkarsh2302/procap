import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../profile/profile_status.dart';

/// Shown briefly after sign-in while the app checks whether the person has a profile, or if that check failed.
class StartingScreen extends ConsumerWidget {
  const StartingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final failed = ref.watch(profileStatusProvider).hasError;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(Spacing.x6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (failed) ...[
                Text(l10n.profileUnavailable, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: Spacing.x6),
                FilledButton(onPressed: () => ref.invalidate(profileStatusProvider), child: Text(l10n.tryAgain)),
              ] else ...[
                const CircularProgressIndicator(),
                const SizedBox(height: Spacing.x4),
                Text(l10n.starting, style: Theme.of(context).textTheme.bodyLarge),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
