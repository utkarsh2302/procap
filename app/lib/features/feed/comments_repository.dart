import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'comment.dart';

/// How many comments (or replies) load at a time.
const commentsPageSize = 20;

final commentsRepositoryProvider = Provider<CommentsRepository>((ref) => CommentsRepository(Supabase.instance.client));

/// Reads and writes comments. Who can see and write what is decided by the database (row-level security).
class CommentsRepository {
  CommentsRepository(this._client);

  final SupabaseClient _client;

  /// The next [commentsPageSize] comments of [thread], oldest first, that come after [after].
  Future<List<Comment>> fetchPage(CommentThread thread, {Comment? after}) async {
    var query = _client.from('post_comments').select(Comment.columns).eq('post_id', thread.postId);
    final parentId = thread.parentId;
    query = parentId == null ? query.isFilter('parent_id', null) : query.eq('parent_id', parentId);
    if (after != null) {
      // Cursor on (created_at, id), so comments made at the same instant are neither skipped nor repeated.
      // The extra gte changes no result; it lets the index scan start at the cursor.
      final createdAt = after.createdAt.toUtc().toIso8601String();
      query = query.gte('created_at', createdAt).or('created_at.gt.$createdAt,and(created_at.eq.$createdAt,id.gt.${after.id})');
    }
    // supabase-dart sorts descending unless told otherwise.
    final rows = await query.order('created_at', ascending: true).order('id', ascending: true).limit(commentsPageSize);
    return rows.map(Comment.fromRow).toList();
  }

  /// Saves a comment (or, with a parent, a reply) and returns it as others will see it.
  Future<Comment> addComment(CommentThread thread, String body) async {
    final row = await _client
        .from('post_comments')
        .insert({'post_id': thread.postId, 'parent_id': thread.parentId, 'body': body})
        .select(Comment.columns)
        .single();
    return Comment.fromRow(row);
  }
}
