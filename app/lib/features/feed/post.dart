/// One post in the feed, with what the feed shows about its author.
class Post {
  const Post({
    required this.id,
    required this.body,
    required this.createdAt,
    required this.authorId,
    required this.authorName,
    this.authorPhotoPath,
  });

  /// The columns to select for a [Post]. `!inner` drops posts whose author the reader cannot see
  /// (a deleted account) inside the query, so a page still holds a full 10 posts.
  static const columns = 'id, body, created_at, author:profiles!inner(id, full_name, avatar_path)';

  factory Post.fromRow(Map<String, dynamic> row) {
    final author = row['author'] as Map<String, dynamic>;
    return Post(
      id: row['id'] as String,
      body: row['body'] as String,
      createdAt: DateTime.parse(row['created_at'] as String),
      authorId: author['id'] as String,
      authorName: author['full_name'] as String,
      authorPhotoPath: author['avatar_path'] as String?,
    );
  }

  final String id;
  final String body;
  final DateTime createdAt;
  final String authorId;
  final String authorName;
  final String? authorPhotoPath;
}
