import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'comment.dart';
import 'comments_repository.dart';

/// The comments of a thread loaded so far, plus the ones the reader just added.
class CommentsState {
  const CommentsState({required this.loaded, required this.hasMore, this.added = const [], this.loadMoreError});

  /// Pages from the server, oldest first. The next page continues after the last of these.
  final List<Comment> loaded;
  final bool hasMore;

  /// The reader's new comments, shown at the end at once, even before the pages reach them.
  final List<Comment> added;

  /// Why the last attempt to load more failed; cleared when the next attempt starts.
  final Object? loadMoreError;

  /// What the screen lists: the loaded pages, then the reader's new comments not already among them.
  List<Comment> get comments {
    final loadedIds = {for (final comment in loaded) comment.id};
    return [...loaded, ...added.where((comment) => !loadedIds.contains(comment.id))];
  }
}

final commentsProvider = AsyncNotifierProvider.autoDispose.family<CommentsController, CommentsState, CommentThread>(
  CommentsController.new,
);

/// One thread of comments (a post's comments, or one comment's replies), [commentsPageSize] at a time.
class CommentsController extends AsyncNotifier<CommentsState> {
  CommentsController(this.thread);

  final CommentThread thread;
  bool _loadingMore = false;

  @override
  Future<CommentsState> build() async {
    final comments = await ref.watch(commentsRepositoryProvider).fetchPage(thread);
    return CommentsState(loaded: comments, hasMore: comments.length == commentsPageSize);
  }

  /// Appends the next page. Does nothing while a page is already loading or when there is no more.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || _loadingMore) return;
    _loadingMore = true;
    state = AsyncData(CommentsState(loaded: current.loaded, hasMore: true, added: current.added));
    try {
      final next = await ref.read(commentsRepositoryProvider).fetchPage(thread, after: current.loaded.last);
      if (!ref.mounted) return; // The screen was closed while the page loaded.
      final latest = state.value ?? current;
      state = AsyncData(CommentsState(
        loaded: [...latest.loaded, ...next],
        hasMore: next.length == commentsPageSize,
        added: latest.added,
      ));
    } catch (error) {
      if (!ref.mounted) return;
      final latest = state.value ?? current;
      state = AsyncData(CommentsState(loaded: latest.loaded, hasMore: true, added: latest.added, loadMoreError: error));
    } finally {
      _loadingMore = false;
    }
  }

  /// Saves the reader's comment and shows it at the end. Throws if it cannot be saved.
  Future<void> add(String body) async {
    final comment = await ref.read(commentsRepositoryProvider).addComment(thread, body);
    // Replies that were not on screen are dropped while saving; they load fresh, with this one, when shown.
    if (!ref.mounted) return;
    final current = state.value;
    if (current == null) return ref.invalidateSelf();
    state = AsyncData(CommentsState(
      loaded: current.loaded,
      hasMore: current.hasMore,
      added: [...current.added, comment],
      loadMoreError: current.loadMoreError,
    ));
  }
}
