import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Why something is reported; [name] matches reports.reason in the database.
enum ReportReason {
  spam(Icons.block),
  scam(Icons.money_off),
  abuse(Icons.sentiment_very_dissatisfied_outlined),
  adult(Icons.no_adult_content),
  other(Icons.more_horiz);

  const ReportReason(this.icon);

  final IconData icon;

  String label(AppLocalizations l10n) => switch (this) {
        ReportReason.spam => l10n.reportReasonSpam,
        ReportReason.scam => l10n.reportReasonScam,
        ReportReason.abuse => l10n.reportReasonAbuse,
        ReportReason.adult => l10n.reportReasonAdult,
        ReportReason.other => l10n.reportReasonOther,
      };
}
