import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'consent_kind.dart';

/// One optional consent choice: icon, plain-words title and what it means, with an on/off switch.
class ConsentSwitchTile extends StatelessWidget {
  const ConsentSwitchTile({super.key, required this.kind, required this.value, required this.onChanged});

  final ConsentKind kind;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      secondary: Icon(kind.icon),
      title: Text(kind.title(l10n)),
      subtitle: Text(kind.detail(l10n)),
      isThreeLine: true,
    );
  }
}
