import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// The five bottom tabs. Never more than five (PRD UI rule 1).
enum AppTab {
  home('/home', Icons.home_outlined, Icons.home),
  learn('/learn', Icons.school_outlined, Icons.school),
  play('/play', Icons.sports_esports_outlined, Icons.sports_esports),
  chat('/chat', Icons.chat_bubble_outline, Icons.chat_bubble),
  profile('/profile', Icons.person_outline, Icons.person);

  const AppTab(this.path, this.icon, this.selectedIcon);

  final String path;
  final IconData icon;
  final IconData selectedIcon;

  String label(AppLocalizations l10n) => switch (this) {
        AppTab.home => l10n.tabHome,
        AppTab.learn => l10n.tabLearn,
        AppTab.play => l10n.tabPlay,
        AppTab.chat => l10n.tabChat,
        AppTab.profile => l10n.tabProfile,
      };
}
