/// A post's place in the ranked Home feed: its score, and the time the feed was scored as of (the same for every
/// page, so pages do not shift while scrolling).
typedef FeedCursor = ({double score, DateTime scoredAsOf});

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
    this.authorVerified = false,
    this.likeCount = 0,
    this.commentCount = 0,
    this.likedByMe = false,
    this.tags = const [],
    this.feedCursor,
  });

  /// The columns to select for a [Post]. `!inner` drops posts whose author the reader cannot see
  /// (a deleted account) inside the query, so a page still holds a full 10 posts. The author link is named because
  /// post_likes is a second path from posts to profiles. `my_like` holds the reader's own like, if any: people can
  /// read only their own likes. `tags` are the hashtags the server found in the text.
  static const columns = 'id, body, photos, created_at, like_count, comment_count, '
      'author:profiles!posts_author_id_fkey!inner(id, full_name, avatar_path, verified), my_like:post_likes(user_id), '
      'tags:post_hashtags(tag)';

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
      authorVerified: author['verified'] as bool,
      likeCount: row['like_count'] as int,
      commentCount: row['comment_count'] as int,
      likedByMe: (row['my_like'] as List<dynamic>).isNotEmpty,
      tags: [for (final tag in (row['tags'] as List<dynamic>).cast<Map<String, dynamic>>()) tag['tag'] as String],
    );
  }

  /// The same post, liked or not by the reader, with the count to match.
  Post withLike(bool liked) => liked == likedByMe ? this : _copy(likedByMe: liked, likeCount: likeCount + (liked ? 1 : -1));

  /// The same post as ranked in the Home feed, so the next page can continue after it.
  Post inRankedFeed(FeedCursor cursor) => _copy(feedCursor: cursor);

  /// The same post after the reader added a comment.
  Post withCommentAdded() => _copy(commentCount: commentCount + 1);

  Post _copy({bool? likedByMe, int? likeCount, int? commentCount, FeedCursor? feedCursor}) => Post(
        id: id,
        createdAt: createdAt,
        authorId: authorId,
        authorName: authorName,
        body: body,
        photos: photos,
        authorPhotoPath: authorPhotoPath,
        authorVerified: authorVerified,
        likeCount: likeCount ?? this.likeCount,
        commentCount: commentCount ?? this.commentCount,
        likedByMe: likedByMe ?? this.likedByMe,
        tags: tags,
        feedCursor: feedCursor ?? this.feedCursor,
      );

  final String id;
  final String? body;
  final List<PostPhoto> photos;
  final DateTime createdAt;
  final String authorId;
  final String authorName;
  final String? authorPhotoPath;

  /// The author's RERA registration was checked by our team (the verified tick).
  final bool authorVerified;
  final int likeCount;
  final int commentCount;

  /// Where this post sits in the ranked Home feed; null in other lists (tag pages).
  final FeedCursor? feedCursor;
  final bool likedByMe;

  /// Hashtags in the text, in lower case, without the #.
  final List<String> tags;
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
