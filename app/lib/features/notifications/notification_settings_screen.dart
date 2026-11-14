import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/friendly_error_message.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import 'app_notification.dart';
import 'notifications_providers.dart';
import 'notifications_repository.dart';

/// One switch per kind of notification; each change is saved at once.
class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends ConsumerState<NotificationSettingsScreen> {
  /// Switches changed on this screen, shown at once while they save.
  final Map<NotificationKind, bool> _changed = {};

  Future<void> _change(NotificationKind kind, bool enabled) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final previous = _changed[kind];
    setState(() => _changed[kind] = enabled);
    try {
      await ref.read(notificationsRepositoryProvider).setEnabled(kind, enabled);
    } catch (error) {
      if (!mounted) return;
      setState(() => previous == null ? _changed.remove(kind) : _changed[kind] = previous);
      messenger.showSnackBar(SnackBar(content: Text('${l10n.choiceNotSaved} ${friendlyErrorMessage(error, l10n)}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.notifications)),
      body: switch (ref.watch(notificationSettingsProvider)) {
        AsyncValue(:final value?) => ListView(
            children: [
              for (final kind in NotificationKind.values)
                SwitchListTile(
                  secondary: Icon(kind.icon),
                  title: Text(kind.settingLabel(l10n)),
                  value: _changed[kind] ?? value[kind.code] ?? true,
                  onChanged: (enabled) => _change(kind, enabled),
                ),
            ],
          ),
        AsyncValue(:final error?) => Center(child: Text(friendlyErrorMessage(error, l10n))),
        _ => const SkeletonList(),
      },
    );
  }
}
