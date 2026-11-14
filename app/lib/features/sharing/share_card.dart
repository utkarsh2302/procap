import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../profile/profile_photo.dart';
import 'share_link.dart';

/// What a share card celebrates; used for the share event and the headline.
enum ShareCardKind { profile, certificate, badge, gameScore }

/// A card to share on WhatsApp Status or Instagram Stories: the person's photo and name, what it celebrates, their
/// rank, and a QR code and link that carry their invite code. Drawn at 360 × 640 and saved at 3× (1080 × 1920).
/// Shared with [showShareCard]. Rashika's certificates, badges and game scores use the named constructors.
class ShareCard extends StatelessWidget {
  const ShareCard.profile({super.key, required this.name, required this.shareCode, this.photoPath, this.rank})
      : kind = ShareCardKind.profile,
        subjectId = null,
        title = null,
        link = null;

  ShareCard.certificate({
    super.key,
    required this.name,
    required this.shareCode,
    required String courseName,
    required String certificateId,
    this.photoPath,
    this.rank,
  })  : kind = ShareCardKind.certificate,
        subjectId = certificateId,
        title = courseName,
        link = certificateLink(certificateId, shareCode);

  const ShareCard.badge({
    super.key,
    required this.name,
    required this.shareCode,
    required String badgeName,
    this.subjectId,
    this.photoPath,
    this.rank,
  })  : kind = ShareCardKind.badge,
        title = badgeName,
        link = null;

  const ShareCard.gameScore({
    super.key,
    required this.name,
    required this.shareCode,
    required String scoreLine,
    this.subjectId,
    this.photoPath,
    this.rank,
  })  : kind = ShareCardKind.gameScore,
        title = scoreLine,
        link = null;

  final ShareCardKind kind;
  final String name;
  final String shareCode;
  final String? photoPath;

  /// The person's rank (from Rashika's ranks), shown under their name when known.
  final String? rank;

  /// The course, badge or score line; null for a profile card.
  final String? title;

  /// What is shared (certificate or badge id), for the share event.
  final String? subjectId;

  final String? link;

  /// Where the QR code and link go: the certificate check page, or the person's public profile.
  String get url => link ?? profileLink(shareCode);

  static const size = Size(360, 640);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Always the light look: the image is seen outside the app, on any phone.
    return Theme(
      data: lightTheme,
      child: Builder(builder: (context) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final headline = switch (kind) {
          ShareCardKind.profile => l10n.shareCardProfile,
          ShareCardKind.certificate => l10n.shareCardCertificate,
          ShareCardKind.badge => l10n.shareCardBadge,
          ShareCardKind.gameScore => l10n.shareCardScore,
        };
        return SizedBox.fromSize(
          size: size,
          child: DecoratedBox(
            decoration: BoxDecoration(color: colors.primaryContainer),
            child: Padding(
              padding: const EdgeInsets.all(Spacing.x6),
              child: Column(
                children: [
                  Text('ProCap', style: theme.textTheme.titleLarge?.copyWith(color: colors.onPrimaryContainer, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  ProfileAvatar(photoPath: photoPath, radius: 56),
                  const SizedBox(height: Spacing.x4),
                  Text(name, textAlign: TextAlign.center, style: theme.textTheme.headlineSmall?.copyWith(color: colors.onPrimaryContainer)),
                  if (rank case final rank?)
                    Padding(
                      padding: const EdgeInsets.only(top: Spacing.x2),
                      child: Chip(label: Text(rank)),
                    ),
                  const SizedBox(height: Spacing.x6),
                  Text(headline, textAlign: TextAlign.center, style: theme.textTheme.titleMedium?.copyWith(color: colors.onPrimaryContainer)),
                  if (title case final title?)
                    Text(title, textAlign: TextAlign.center, style: theme.textTheme.headlineSmall?.copyWith(color: colors.onPrimaryContainer)),
                  const Spacer(),
                  DecoratedBox(
                    decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(Radii.container)),
                    child: Padding(
                      padding: const EdgeInsets.all(Spacing.x3),
                      child: QrImageView(data: url, size: 128, padding: EdgeInsets.zero, semanticsLabel: url),
                    ),
                  ),
                  const SizedBox(height: Spacing.x3),
                  Text(url.replaceFirst(RegExp('^https?://'), ''), style: theme.textTheme.bodyMedium?.copyWith(color: colors.onPrimaryContainer)),
                  Text(l10n.shareCardFooter, textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: colors.onPrimaryContainer)),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}
