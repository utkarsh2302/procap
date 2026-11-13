import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'app_tab.dart';
import 'theme/app_theme.dart';

/// Stands in for a tab whose screens are not built yet.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.tab});

  final AppTab tab;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tab.label(l10n))),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(tab.icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: Spacing.x3),
            Text(l10n.comingSoon, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
