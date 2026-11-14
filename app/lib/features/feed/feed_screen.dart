import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../profile/profile_photo.dart';
import '../profile/profile_providers.dart';
import 'feed_controller.dart';
import 'post_card.dart';

/// The Home tab: a "Write a post" bar on top, then everyone's posts, newest first, like the Facebook feed.
/// Pull down to refresh; more posts load as the person scrolls.
class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final feed = ref.watch(feedProvider);
    // A failed refresh keeps the posts already on screen and says why.
    ref.listen(feedProvider, (previous, next) {
      if (next case AsyncError(:final error, hasValue: true)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
      }
    });
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabHome)),
      body: RefreshIndicator(
        // Errors reach the person through the listener above, so the refresh spinner just stops.
        onRefresh: () => ref.refresh(feedProvider.future).then((_) {}, onError: (_) {}),
        child: switch (feed) {
          AsyncValue(:final value?) => _FeedList(state: value),
          // Also while Riverpod retries the failed load on its own, which counts as loading.
          AsyncValue(:final error?) => ListView(
              padding: const EdgeInsets.all(Spacing.x6),
              children: [
                Text(friendlyErrorMessage(error, l10n), style: Theme.of(context).textTheme.bodyLarge),
                TextButton(onPressed: () => ref.invalidate(feedProvider), child: Text(l10n.tryAgain)),
              ],
            ),
          _ => ListView(children: const [_WritePostBar(), PostCardSkeleton(), PostCardSkeleton(), PostCardSkeleton()]),
        },
      ),
    );
  }
}

class _FeedList extends ConsumerWidget {
  const _FeedList({required this.state});

  final FeedState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final posts = state.posts;
    // Item 0 is the write bar, then the posts, then one footer row.
    return ListView.separated(
      itemCount: posts.length + 2,
      separatorBuilder: (context, index) => index == 0 ? const SizedBox.shrink() : const Divider(height: 1),
      itemBuilder: (context, index) {
        if (index == 0) return const _WritePostBar();
        if (index <= posts.length) return PostCard(post: posts[index - 1]);
        if (posts.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(Spacing.x6),
            child: Text(l10n.feedEmpty, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
          );
        }
        final loadMoreError = state.loadMoreError;
        if (loadMoreError != null) {
          return Padding(
            padding: const EdgeInsets.all(Spacing.x4),
            child: Column(
              children: [
                Text(friendlyErrorMessage(loadMoreError, l10n), style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
                TextButton(onPressed: () => ref.read(feedProvider.notifier).loadMore(), child: Text(l10n.tryAgain)),
              ],
            ),
          );
        }
        if (!state.hasMore) return const SizedBox(height: Spacing.x8);
        // The footer is built only when it scrolls near the screen: that is the moment to load the next page.
        WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(feedProvider.notifier).loadMore());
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
