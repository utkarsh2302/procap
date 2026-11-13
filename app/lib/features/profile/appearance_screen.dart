import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/theme_mode.dart';
import '../../l10n/app_localizations.dart';

/// Light, dark, or follow the phone. A radio list, like WhatsApp's theme setting.
class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appearance)),
      body: RadioGroup<ThemeMode>(
        groupValue: ref.watch(themeModeProvider),
        onChanged: (mode) => ref.read(themeModeProvider.notifier).select(mode ?? ThemeMode.system),
        child: ListView(
          children: [
            RadioListTile(value: ThemeMode.system, title: Text(l10n.themeSystem)),
            RadioListTile(value: ThemeMode.light, title: Text(l10n.themeLight)),
            RadioListTile(value: ThemeMode.dark, title: Text(l10n.themeDark)),
          ],
        ),
      ),
    );
  }
}
