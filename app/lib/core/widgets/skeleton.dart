import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

/// Grey placeholders in the shape of content that is still loading (CLAUDE.md: skeletons, not spinners).
/// Screen readers hear "Loading" once instead of the shapes.
class Skeleton extends StatelessWidget {
  const Skeleton({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(label: AppLocalizations.of(context).loading, child: ExcludeSemantics(child: child));
}

/// One grey block inside a [Skeleton].
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, required this.height, this.circle = false});

  final double? width;
  final double height;
  final bool circle;

  @override
  Widget build(BuildContext context) => Container(
        width: circle ? height : width,
        height: height,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.outlineVariant,
          borderRadius: circle ? null : BorderRadius.circular(Radii.inner),
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
        ),
      );
}

/// A loading list: [rows] rows with an icon and two lines, like the settings and choice lists.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.rows = 5});

  final int rows;

  @override
  Widget build(BuildContext context) => Skeleton(
        child: Column(
          children: [
            for (var row = 0; row < rows; row++)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: Spacing.x4, vertical: Spacing.x3),
                child: Row(
                  children: [
                    SkeletonBox(height: 24, circle: true),
                    SizedBox(width: Spacing.x4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonBox(width: 200, height: 16),
                          SizedBox(height: Spacing.x2),
                          SkeletonBox(width: 260, height: 12),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
}
