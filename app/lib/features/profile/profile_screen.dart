import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_mode.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';

/// The Profile tab. For now it holds only the light/dark setting; the profile itself arrives in Task 1.4.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabProfile)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: Spacing.x4),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
            child: Text(l10n.appearance, style: Theme.of(context).textTheme.titleMedium),
          ),
          // A radio list, like WhatsApp's theme setting: familiar, and long labels never wrap awkwardly.
          RadioGroup<ThemeMode>(
            groupValue: ref.watch(themeModeProvider),
            onChanged: (mode) => ref.read(themeModeProvider.notifier).select(mode ?? ThemeMode.system),
            child: Column(
              children: [
                RadioListTile(value: ThemeMode.system, title: Text(l10n.themeSystem)),
                RadioListTile(value: ThemeMode.light, title: Text(l10n.themeLight)),
                RadioListTile(value: ThemeMode.dark, title: Text(l10n.themeDark)),
              ],
            ),
          ),
          const Divider(height: Spacing.x8),
          ListTile(
            leading: const Icon(Icons.shield_outlined),
            title: Text(l10n.privacyChoices),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/profile/privacy'),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(l10n.signOut),
            onTap: () => ref.read(authServiceProvider).signOut(),
          ),
        ],
      ),
    );
  }
}
