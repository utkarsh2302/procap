import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_service.dart';
import 'feed_repository.dart';
import 'post.dart';

/// The posts loaded so far, and whether more can be loaded.
class FeedState {
  const FeedState({required this.posts, required this.hasMore, this.loadMoreError});

  final List<Post> posts;
  final bool hasMore;

  /// Why the last attempt to load more failed; cleared when the next attempt starts.
  final Object? loadMoreError;
}

final feedProvider = AsyncNotifierProvider<FeedController, FeedState>(FeedController.new);

/// The Home feed: newest posts first, [feedPageSize] at a time. Refreshing reloads from the top.
class FeedController extends AsyncNotifier<FeedState> {
  bool _loadingMore = false;

  @override
  Future<FeedState> build() async {
    ref.watch(authChangesProvider);
    final posts = await ref.watch(feedRepositoryProvider).fetchPage();
    return FeedState(posts: posts, hasMore: posts.length == feedPageSize);
  }

  /// Appends the next page. Does nothing while a page is already loading or when there is no more.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || _loadingMore || state.isLoading) return;
    _loadingMore = true;
    state = AsyncData(FeedState(posts: current.posts, hasMore: true));
    try {
      final next = await ref.read(feedRepositoryProvider).fetchPage(after: current.posts.last);
      // A refresh may have replaced the list meanwhile; this page belongs to the old one.
      if (state.value?.posts != current.posts) return;
      state = AsyncData(FeedState(posts: [...current.posts, ...next], hasMore: next.length == feedPageSize));
    } catch (error) {
      if (state.value?.posts != current.posts) return;
      state = AsyncData(FeedState(posts: current.posts, hasMore: true, loadMoreError: error));
    } finally {
      _loadingMore = false;
    }
  }
}
