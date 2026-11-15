import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';

/// A person's name, followed by the RERA verified tick once our team has checked their registration. Used on posts,
/// profiles and chats, so the tick looks the same everywhere.
class VerifiedName extends StatelessWidget {
  const VerifiedName(this.name, {super.key, required this.verified, this.style});

  final String name;
  final bool verified;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(name, style: style, overflow: TextOverflow.ellipsis),
        ),
        if (verified) ...[
          const SizedBox(width: Spacing.x1),
          Icon(
            Icons.verified,
            size: (style?.fontSize ?? 16) * 1.1,
            color: colorScheme.primary,
            semanticLabel: AppLocalizations.of(context).reraVerified,
          ),
        ],
      ],
    );
  }
}
