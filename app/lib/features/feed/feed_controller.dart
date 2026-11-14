import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/event_logger.dart';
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

/// A list of posts: the Home feed (tag null), or one hashtag's posts.
final feedProvider = AsyncNotifierProvider.autoDispose.family<FeedController, FeedState, String?>(FeedController.new);

/// A feed: newest posts first, [feedPageSize] at a time. Refreshing reloads from the top.
class FeedController extends AsyncNotifier<FeedState> {
  FeedController(this.tag);

  /// Only posts with this hashtag; null for the Home feed.
  final String? tag;

  bool _loadingMore = false;
  final Set<String> _likesInFlight = {};

  /// Goes up on every (re)load, so a page or like that finishes after a refresh knows it is out of date.
  int _generation = 0;

  @override
  Future<FeedState> build() async {
    _generation++;
    ref.watch(authChangesProvider);
    final posts = await ref.watch(feedRepositoryProvider).fetchPage(tag: tag);
    return FeedState(posts: posts, hasMore: posts.length == feedPageSize);
  }

  /// Appends the next page. Does nothing while a page is already loading or when there is no more.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || _loadingMore || state.isLoading) return;
    final generation = _generation;
    _loadingMore = true;
    state = AsyncData(FeedState(posts: current.posts, hasMore: true));
    try {
      final next = await ref.read(feedRepositoryProvider).fetchPage(after: current.posts.last, tag: tag);
      final latest = state.value;
      if (generation != _generation || latest == null) return;
      state = AsyncData(FeedState(posts: [...latest.posts, ...next], hasMore: next.length == feedPageSize));
    } catch (error) {
      final latest = state.value;
      if (generation != _generation || latest == null) return;
      state = AsyncData(FeedState(posts: latest.posts, hasMore: true, loadMoreError: error));
    } finally {
      _loadingMore = false;
    }
  }

  /// Likes or unlikes the post. The screen changes at once; if saving fails, it changes back and the error is
  /// rethrown for the screen to show. Taps while a change is being saved are ignored.
  Future<void> toggleLike(String postId) async {
    final post = state.value?.posts.where((post) => post.id == postId).firstOrNull;
    if (post == null || !_likesInFlight.add(postId)) return;
    final liked = !post.likedByMe;
    final generation = _generation;
    _updatePost(postId, (post) => post.withLike(liked));
    try {
      final repository = ref.read(feedRepositoryProvider);
      await (liked ? repository.like(postId) : repository.unlike(postId));
      if (liked && ref.mounted) ref.read(eventLoggerProvider).log('like', subjectType: 'post', subjectId: postId);
    } catch (_) {
      if (generation == _generation) _updatePost(postId, (post) => post.withLike(!liked));
      rethrow;
    } finally {
      _likesInFlight.remove(postId);
    }
  }

  /// Called after the reader commented on the post, so its count is right without reloading the feed.
  void commentAdded(String postId) => _updatePost(postId, (post) => post.withCommentAdded());

  void _updatePost(String postId, Post Function(Post post) update) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(FeedState(
      posts: [for (final post in current.posts) post.id == postId ? update(post) : post],
      hasMore: current.hasMore,
      loadMoreError: current.loadMoreError,
    ));
  }
}
