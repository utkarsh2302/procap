import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../verification/verified_name.dart';
import 'profile.dart';
import 'profile_photo.dart';

/// The profile header's shape while it loads.
class ProfileViewSkeleton extends StatelessWidget {
  const ProfileViewSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const Skeleton(
        child: Column(
          children: [
            SkeletonBox(height: 96, circle: true),
            SizedBox(height: Spacing.x3),
            SkeletonBox(width: 180, height: 28),
            SizedBox(height: Spacing.x2),
            SkeletonBox(width: 140, height: 18),
          ],
        ),
      );
}

/// The public part of a profile, shown the same way on your own Profile tab and on someone else's profile.
class ProfileView extends StatelessWidget {
  const ProfileView({super.key, required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final place = [profile.city.label(l10n), ?profile.companyName].join(' · ');
    final experienceYears = profile.experienceYears;
    final education = profile.education;
    return Column(
      children: [
        ProfileAvatar(photoPath: profile.photoPath),
        const SizedBox(height: Spacing.x3),
        VerifiedName(profile.fullName, verified: profile.verified, style: theme.textTheme.headlineSmall),
        const SizedBox(height: Spacing.x1),
        Text(place, style: secondary, textAlign: TextAlign.center),
        if (experienceYears != null) ...[
          const SizedBox(height: Spacing.x1),
          Text(l10n.experienceYears(experienceYears), style: secondary, textAlign: TextAlign.center),
        ],
        if (education != null) ...[
          const SizedBox(height: Spacing.x1),
          Text(l10n.educationValue(education), style: secondary, textAlign: TextAlign.center),
        ],
        if (profile.skills.isNotEmpty) ...[
          const SizedBox(height: Spacing.x4),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: Spacing.x2,
            runSpacing: Spacing.x2,
            children: [for (final skill in profile.skills) Chip(label: Text(skill))],
          ),
        ],
      ],
    );
  }
}
