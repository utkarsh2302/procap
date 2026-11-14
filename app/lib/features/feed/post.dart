/// One post in the feed, with what the feed shows about its author. It has text, photos, or both.
class Post {
  const Post({
    required this.id,
    required this.createdAt,
    required this.authorId,
    required this.authorName,
    this.body,
    this.photos = const [],
    this.authorPhotoPath,
  });

  /// The columns to select for a [Post]. `!inner` drops posts whose author the reader cannot see
  /// (a deleted account) inside the query, so a page still holds a full 10 posts.
  static const columns = 'id, body, photos, created_at, author:profiles!inner(id, full_name, avatar_path)';

  /// [photoUrl] turns a storage path in the post-photos bucket into a link.
  factory Post.fromRow(Map<String, dynamic> row, {required String Function(String path) photoUrl}) {
    final author = row['author'] as Map<String, dynamic>;
    final authorId = author['id'] as String;
    return Post(
      id: row['id'] as String,
      body: row['body'] as String?,
      photos: [
        for (final photo in (row['photos'] as List<dynamic>).cast<Map<String, dynamic>>())
          PostPhoto(
            previewUrl: photoUrl('$authorId/${photo['id']}-preview'),
            fullUrl: photoUrl('$authorId/${photo['id']}'),
            width: photo['width'] as int,
            height: photo['height'] as int,
          ),
      ],
      createdAt: DateTime.parse(row['created_at'] as String),
      authorId: authorId,
      authorName: author['full_name'] as String,
      authorPhotoPath: author['avatar_path'] as String?,
    );
  }

  final String id;
  final String? body;
  final List<PostPhoto> photos;
  final DateTime createdAt;
  final String authorId;
  final String authorName;
  final String? authorPhotoPath;
}

/// One photo of a post: a small preview for the feed, the full photo for when it is tapped.
class PostPhoto {
  const PostPhoto({required this.previewUrl, required this.fullUrl, required this.width, required this.height});

  final String previewUrl;
  final String fullUrl;

  /// Size of the preview in pixels; only the shape matters, so the feed can make room before it loads.
  final int width;
  final int height;
}
