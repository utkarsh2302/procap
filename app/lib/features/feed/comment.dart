/// A comment on a post, or a reply to one.
class Comment {
  const Comment({
    required this.id,
    required this.body,
    required this.createdAt,
    required this.authorId,
    required this.authorName,
    this.authorPhotoPath,
    this.replyCount = 0,
  });

  /// The columns to select for a [Comment]; `!inner` drops comments of deleted accounts inside the query.
  static const columns = 'id, body, created_at, reply_count, author:profiles!post_comments_author_id_fkey!inner(id, full_name, avatar_path)';

  factory Comment.fromRow(Map<String, dynamic> row) {
    final author = row['author'] as Map<String, dynamic>;
    return Comment(
      id: row['id'] as String,
      body: row['body'] as String,
      createdAt: DateTime.parse(row['created_at'] as String),
      authorId: author['id'] as String,
      authorName: author['full_name'] as String,
      authorPhotoPath: author['avatar_path'] as String?,
      replyCount: row['reply_count'] as int,
    );
  }

  final String id;
  final String body;
  final DateTime createdAt;
  final String authorId;
  final String authorName;
  final String? authorPhotoPath;
  final int replyCount;
}

/// Which comments to list: a post's top-level comments ([parentId] null), or the replies to one comment.
typedef CommentThread = ({String postId, String? parentId});
