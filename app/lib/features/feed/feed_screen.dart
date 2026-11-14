import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../notifications/notifications_providers.dart';
import '../notifications/notifications_screen.dart';
import '../profile/profile_photo.dart';
import '../profile/profile_providers.dart';
import 'feed_controller.dart';
import 'feed_repository.dart';
import 'post_card.dart';

/// The Home tab: a "Write a post" bar and the city's trending tags on top, then everyone's posts, newest first,
/// like the Facebook feed.
class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: Text(AppLocalizations.of(context).tabHome), actions: const [NotificationsBell()]),
        body: FeedList(
          tag: null,
          header: const [_WritePostBar(), _TrendingTags()],
          onRefresh: () {
            ref.invalidate(trendingTagsProvider);
            ref.invalidate(unreadNotificationsProvider);
          },
        ),
      );
}

/// Every post with one hashtag, newest first. Opened by tapping a tag.
class TagScreen extends StatelessWidget {
  const TagScreen({super.key, required this.tag});

  final String tag;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('#$tag')),
        body: FeedList(tag: tag),
      );
}

/// Posts newest first, [feedPageSize] at a time: pull down to refresh, more load while scrolling.
/// [header] widgets scroll above the posts.
class FeedList extends ConsumerWidget {
  const FeedList({super.key, required this.tag, this.header = const [], this.onRefresh});

  /// Only posts with this hashtag; null for the Home feed.
  final String? tag;
  final List<Widget> header;

  /// Called on pull-to-refresh, to refresh anything in [header] too.
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = feedProvider(tag);
    final feed = ref.watch(provider);
    // A failed refresh keeps the posts already on screen and says why.
    ref.listen(provider, (previous, next) {
      if (next case AsyncError(:final error, hasValue: true)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
      }
    });
    return RefreshIndicator(
      onRefresh: () {
        onRefresh?.call();
        // Errors reach the person through the listener above, so the refresh spinner just stops.
        return ref.refresh(provider.future).then((_) {}, onError: (_) {});
      },
      child: switch (feed) {
        AsyncValue(:final value?) => _posts(context, ref, value),
        // Also while Riverpod retries the failed load on its own, which counts as loading.
        AsyncValue(:final error?) => ListView(
            padding: const EdgeInsets.all(Spacing.x6),
            children: [
              Text(friendlyErrorMessage(error, l10n), style: Theme.of(context).textTheme.bodyLarge),
              TextButton(onPressed: () => ref.invalidate(provider), child: Text(l10n.tryAgain)),
            ],
          ),
        _ => ListView(children: [...header, const PostCardSkeleton(), const PostCardSkeleton(), const PostCardSkeleton()]),
      },
    );
  }

  Widget _posts(BuildContext context, WidgetRef ref, FeedState state) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final posts = state.posts;
    final notifier = ref.read(feedProvider(tag).notifier);
    // The header rows, then the posts, then one footer row.
    return ListView.separated(
      itemCount: header.length + posts.length + 1,
      separatorBuilder: (context, index) => index < header.length ? const SizedBox.shrink() : const Divider(height: 1),
      itemBuilder: (context, index) {
        if (index < header.length) return header[index];
        final postIndex = index - header.length;
        if (postIndex < posts.length) {
          final post = posts[postIndex];
          return PostViewTracker(post: post, feedTag: tag, child: PostCard(post: post, feedTag: tag));
        }
        if (posts.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(Spacing.x6),
            child: Text(tag == null ? l10n.feedEmpty : l10n.tagEmpty, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
          );
        }
        final loadMoreError = state.loadMoreError;
        if (loadMoreError != null) {
          return Padding(
            padding: const EdgeInsets.all(Spacing.x4),
            child: Column(
              children: [
                Text(friendlyErrorMessage(loadMoreError, l10n), style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
                TextButton(onPressed: notifier.loadMore, child: Text(l10n.tryAgain)),
              ],
            ),
          );
        }
        if (!state.hasMore) return const SizedBox(height: Spacing.x8);
        // The footer is built only when it scrolls near the screen: that is the moment to load the next page.
        WidgetsBinding.instance.addPostFrameCallback((_) => notifier.loadMore());
        return const PostCardSkeleton();
      },
    );
  }
}

/// The feed's main action, on top like Facebook's "What's on your mind?".
class _WritePostBar extends ConsumerWidget {
  const _WritePostBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photoPath = ref.watch(myProfileProvider).value?.photoPath;
    return Padding(
      padding: const EdgeInsets.all(Spacing.x4),
      child: Row(
        children: [
          ProfileAvatar(photoPath: photoPath, radius: 20),
          const SizedBox(width: Spacing.x3),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), alignment: Alignment.centerLeft),
              onPressed: () => context.push('/home/new-post'),
              icon: const Icon(Icons.edit_outlined),
              label: Text(AppLocalizations.of(context).writePost),
            ),
          ),
        ],
      ),
    );
  }
}

/// The hashtags trending in the reader's city this week, as a row of chips. Hidden when there are none.
final trendingTagsProvider = FutureProvider.autoDispose<List<String>>((ref) async {
  final city = (await ref.watch(myProfileProvider.future))?.city;
  return city == null ? const [] : ref.watch(feedRepositoryProvider).trendingTags(city.name);
});

class _TrendingTags extends ConsumerWidget {
  const _TrendingTags();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tags = ref.watch(trendingTagsProvider).value ?? const [];
    final city = ref.watch(myProfileProvider).value?.city;
    if (tags.isEmpty || city == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.x2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
            child: Text(l10n.trendingIn(city.label(l10n)), style: Theme.of(context).textTheme.titleSmall),
          ),
          SizedBox(
            height: 56,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
              itemCount: tags.length,
              separatorBuilder: (context, index) => const SizedBox(width: Spacing.x2),
              itemBuilder: (context, index) => Center(
                child: ActionChip(
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  label: Text('#${tags[index]}'),
                  onPressed: () => openTag(context, tags[index]),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
