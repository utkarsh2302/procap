import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../core/event_logger.dart';
import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import '../moderation/report_repository.dart';
import '../moderation/report_sheet.dart';
import '../profile/profile_photo.dart';
import '../verification/verified_name.dart';
import 'feed_controller.dart';
import 'post.dart';
import 'post_photos.dart';

/// One post in the feed: author photo and name (tap to open their profile), when it was posted, the text and photos,
/// then the like and comment counts and the Like and Comment buttons.
class PostCard extends StatelessWidget {
  const PostCard({super.key, required this.post, required this.feedTag});

  final Post post;

  /// Which list the post is in (see [feedProvider]), so a like updates that list.
  final String? feedTag;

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
                        VerifiedName(post.authorName, verified: post.authorVerified, style: theme.textTheme.titleMedium),
                        Text(
                          postTimeLabel(post.createdAt, DateTime.now(), l10n, locale),
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  _ReportPostButton(post: post),
                ],
              ),
            ),
          ),
          if (post.body case final body?) ...[
            const SizedBox(height: Spacing.x2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
              child: _PostText(body: body, tags: post.tags),
            ),
          ],
          // Edge to edge, like Facebook.
          if (post.photos.isNotEmpty) ...[
            const SizedBox(height: Spacing.x2),
            PostPhotoGrid(photos: post.photos),
          ],
          _PostActions(post: post, feedTag: feedTag),
        ],
      ),
    );
  }
}

/// The "⋯" button at the top right of someone else's post, like Facebook: report the post.
class _ReportPostButton extends ConsumerWidget {
  const _ReportPostButton({required this.post});

  final Post post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (post.authorId == ref.watch(authServiceProvider).currentUserId) return const SizedBox.shrink();
    return IconButton(
      tooltip: AppLocalizations.of(context).moreOptions,
      icon: const Icon(Icons.more_horiz),
      onPressed: () => showReportSheet(context, ref, ReportSubject.post, post.id),
    );
  }
}

/// How long a post must stay on screen to count as viewed rather than skipped.
const viewDwell = Duration(seconds: 1);

/// Logs a "view" when at least half of the post stayed on screen for [viewDwell] or longer, and a "skip" when it
/// was scrolled past sooner. Feed ranking (Task 3.4) learns from both.
class PostViewTracker extends ConsumerStatefulWidget {
  const PostViewTracker({super.key, required this.post, required this.feedTag, required this.child});

  final Post post;
  final String? feedTag;
  final Widget child;

  @override
  ConsumerState<PostViewTracker> createState() => _PostViewTrackerState();
}

class _PostViewTrackerState extends ConsumerState<PostViewTracker> {
  // Read up front: visibility is also reported after the card leaves the screen, when ref can no longer be used.
  late final EventLogger _events;

  /// When at least half of the post came on screen, on the frame clock (real time on a phone, the test clock in tests).
  Duration? _visibleSince;

  @override
  void initState() {
    super.initState();
    _events = ref.read(eventLoggerProvider);
  }

  void _visibilityChanged(VisibilityInfo info) {
    final visible = info.visibleFraction >= 0.5;
    final now = SchedulerBinding.instance.currentSystemFrameTimeStamp;
    final since = _visibleSince;
    if (visible) {
      _visibleSince ??= now;
      return;
    }
    if (since == null) return;
    _visibleSince = null;
    final dwell = now - since;
    _events.log(
      dwell >= viewDwell ? 'view' : 'skip',
      subjectType: 'post',
      subjectId: widget.post.id,
      properties: {'dwell_ms': dwell.inMilliseconds},
    );
  }

  @override
  Widget build(BuildContext context) => VisibilityDetector(
        key: ValueKey('post-view-${widget.feedTag}-${widget.post.id}'),
        onVisibilityChanged: _visibilityChanged,
        child: widget.child,
      );
}

/// The post's text, with its hashtags tappable, like Facebook and Instagram.
class _PostText extends StatefulWidget {
  const _PostText({required this.body, required this.tags});

  final String body;
  final List<String> tags;

  @override
  State<_PostText> createState() => _PostTextState();
}

class _PostTextState extends State<_PostText> {
  List<({String text, String? tag})> _segments = [];
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void initState() {
    super.initState();
    _split();
  }

  @override
  void didUpdateWidget(_PostText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.body != widget.body || oldWidget.tags != widget.tags) _split();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _split() {
    _disposeRecognizers();
    _segments = hashtagSegments(widget.body, widget.tags);
    for (final segment in _segments) {
      final tag = segment.tag;
      if (tag != null) _recognizers.add(TapGestureRecognizer()..onTap = () => openTag(context, tag));
    }
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tagStyle = TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w600);
    final recognizers = _recognizers.iterator;
    return Text.rich(
      TextSpan(
        children: [
          for (final segment in _segments)
            segment.tag == null
                ? TextSpan(text: segment.text)
                : TextSpan(text: segment.text, style: tagStyle, recognizer: (recognizers..moveNext()).current),
        ],
      ),
      style: theme.textTheme.bodyLarge,
    );
  }
}

/// [body] split into plain text and the hashtags the server found in it ([tags]: lower case, without #).
/// Only the tag itself is a link: in "#jaipur's", "'s" stays plain, as the server stops the tag there.
List<({String text, String? tag})> hashtagSegments(String body, List<String> tags) {
  if (tags.isEmpty) return [(text: body, tag: null)];
  final segments = <({String text, String? tag})>[];
  var plainStart = 0;
  for (final match in _hashtag.allMatches(body)) {
    final tag = match[1]!.toLowerCase();
    if (!tags.contains(tag)) continue;
    if (match.start > plainStart) segments.add((text: body.substring(plainStart, match.start), tag: null));
    segments.add((text: match[0]!, tag: tag));
    plainStart = match.end;
  }
  if (plainStart < body.length) segments.add((text: body.substring(plainStart), tag: null));
  return segments;
}

/// '#' and the letters, digits, marks and underscores after it: the same rule as private.extract_hashtags on the
/// server (no spaces, no punctuation or symbols except _), so the app links exactly the tags the server saved.
final _hashtag = RegExp(r'#((?:[^\s\p{P}\p{S}]|_)+)', unicode: true);

/// Opens the page of posts with [tag].
void openTag(BuildContext context, String tag) => context.push('/home/tags/${Uri.encodeComponent(tag)}');

/// "12 likes · 3 comments", then Like and Comment buttons, like Facebook.
class _PostActions extends ConsumerWidget {
  const _PostActions({required this.post, required this.feedTag});

  final Post post;
  final String? feedTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    void openComments() {
      final path = '/home/posts/${post.id}/comments';
      final tag = feedTag;
      context.push(tag == null ? path : '$path?tag=${Uri.encodeQueryComponent(tag)}');
    }
    Future<void> toggleLike() async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await ref.read(feedProvider(feedTag).notifier).toggleLike(post.id);
      } catch (error) {
        messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
      }
    }

    final counts = [
      if (post.likeCount > 0) l10n.likeCount(post.likeCount),
      if (post.commentCount > 0) l10n.commentCount(post.commentCount),
    ];
    final buttonStyle = TextButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      foregroundColor: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (counts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Spacing.x4, Spacing.x2, Spacing.x4, 0),
            child: Text(
              counts.join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Semantics(
                selected: post.likedByMe,
                child: TextButton.icon(
                  style: post.likedByMe ? buttonStyle.copyWith(foregroundColor: WidgetStatePropertyAll(theme.colorScheme.primary)) : buttonStyle,
                  onPressed: toggleLike,
                  icon: Icon(post.likedByMe ? Icons.thumb_up : Icons.thumb_up_outlined),
                  label: Text(l10n.like),
                ),
              ),
            ),
            Expanded(
              child: TextButton.icon(
                style: buttonStyle,
                onPressed: openComments,
                icon: const Icon(Icons.chat_bubble_outline),
                label: Text(l10n.comment),
              ),
            ),
          ],
        ),
      ],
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
