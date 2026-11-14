import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../profile/profile_photo.dart';
import 'post.dart';
import 'post_photos.dart';

/// One post in the feed: author photo and name (tap to open their profile), when it was posted, the text and photos.
class PostCard extends StatelessWidget {
  const PostCard({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.x3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => context.push('/home/people/${post.authorId}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.x4, vertical: Spacing.x1),
              child: Row(
                children: [
                  ProfileAvatar(photoPath: post.authorPhotoPath, radius: 20),
                  const SizedBox(width: Spacing.x3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(post.authorName, style: theme.textTheme.titleMedium),
                        Text(
                          postTimeLabel(post.createdAt, DateTime.now(), l10n, locale),
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (post.body case final body?) ...[
            const SizedBox(height: Spacing.x2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
              child: Text(body, style: theme.textTheme.bodyLarge),
            ),
          ],
          // Edge to edge, like Facebook.
          if (post.photos.isNotEmpty) ...[
            const SizedBox(height: Spacing.x2),
            PostPhotoGrid(photos: post.photos),
          ],
        ],
      ),
    );
  }
}

/// A post's shape while the feed loads.
class PostCardSkeleton extends StatelessWidget {
  const PostCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const Skeleton(
        child: Padding(
          padding: EdgeInsets.all(Spacing.x4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SkeletonBox(height: 40, circle: true),
                  SizedBox(width: Spacing.x3),
                  SkeletonBox(width: 140, height: 16),
                ],
              ),
              SizedBox(height: Spacing.x3),
              SkeletonBox(height: 16),
              SizedBox(height: Spacing.x2),
              SkeletonBox(width: 220, height: 16),
            ],
          ),
        ),
      );
}

/// When a post was made, the way Facebook shows it: "Just now", "5 min ago", "3 hours ago", "2 days ago",
/// then the date once it is a week old (with the year only if it is not this year).
String postTimeLabel(DateTime createdAt, DateTime now, AppLocalizations l10n, String locale) {
  final age = now.difference(createdAt);
  if (age.inMinutes < 1) return l10n.postedJustNow;
  if (age.inHours < 1) return l10n.postedMinutesAgo(age.inMinutes);
  if (age.inDays < 1) return l10n.postedHoursAgo(age.inHours);
  if (age.inDays < 7) return l10n.postedDaysAgo(age.inDays);
  final local = createdAt.toLocal();
  final format = local.year == now.toLocal().year ? DateFormat.MMMd(locale) : DateFormat.yMMMd(locale);
  return format.format(local);
}
