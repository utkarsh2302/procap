import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';

/// Shown when someone signs in on a phone already bound to another ProCap account.
class DeviceInUseScreen extends ConsumerWidget {
  const DeviceInUseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Spacing.x6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.phone_android, size: 48, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(height: Spacing.x4),
              Text(l10n.deviceInUseTitle, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
              const SizedBox(height: Spacing.x2),
              Text(
                l10n.deviceInUseBody,
                style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Spacing.x8),
              FilledButton(onPressed: () => ref.read(authServiceProvider).signOut(), child: Text(l10n.signOut)),
            ],
          ),
        ),
      ),
    );
  }
}
