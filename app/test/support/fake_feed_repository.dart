import 'dart:typed_data';

import 'package:procap/features/feed/feed_repository.dart';
import 'package:procap/features/feed/post.dart';

import 'fake_profile_repository.dart';

/// Stands in for the posts table in widget tests. Pages the same way the database does: newest first, by cursor.
class FakeFeedRepository implements FeedRepository {
  FakeFeedRepository({List<Post> posts = const []}) : posts = [...posts];

  /// Every post, newest first.
  final List<Post> posts;

  /// While set, every fetchPage call fails with this error.
  Object? fetchError;

  /// When set, each next page repeats the post it continues after (as a ranked feed can when scores move).
  bool repeatLastPostOnNextPage = false;

  /// While set, every createPost call fails with this error.
  Object? createError;

  /// How many pages the app asked for.
  int fetchCalls = 0;

  /// The photos of every post created, in order.
  final List<List<Uint8List>> createdPhotos = [];

  /// While set, every like and unlike fails with this error.
  Object? likeError;

  /// Ids of the posts the test person likes, as the database would hold them.
  final Set<String> likedPostIds = {};

  @override
  Future<void> like(String postId) async {
    final error = likeError;
    if (error != null) throw error;
    likedPostIds.add(postId);
  }

  @override
  Future<void> unlike(String postId) async {
    final error = likeError;
    if (error != null) throw error;
    likedPostIds.remove(postId);
  }

  /// Trending hashtags by city name.
  final Map<String, List<String>> trending = {};

  @override
  Future<List<Post>> fetchPage({Post? after, String? tag}) async {
    fetchCalls++;
    final error = fetchError;
    if (error != null) throw error;
    final matching = tag == null ? posts : posts.where((post) => post.tags.contains(tag)).toList();
    final start = after == null ? 0 : matching.indexWhere((post) => post.id == after.id) + 1;
    // Plays a ranked post moving across the cursor: the next page starts with the last post again.
    if (after != null && repeatLastPostOnNextPage) return [after, ...matching.skip(start).take(feedPageSize - 1)];
    return matching.skip(start).take(feedPageSize).toList();
  }

  @override
  Future<List<String>> trendingTags(String city) async => trending[city] ?? const [];

  @override
  Future<void> createPost({required String userId, String? body, List<Uint8List> photos = const []}) async {
    final error = createError;
    if (error != null) throw error;
    createdPhotos.add(photos);
    posts.insert(
      0,
      samplePost(
        id: 'new-${posts.length}',
        body: body,
        withText: body != null,
        photoCount: photos.length,
        authorId: userId,
        authorName: FakeProfileRepository.defaultProfile.fullName,
      ),
    );
  }
}

/// A post by Ravi, made [minutesAgo] minutes ago, with [photoCount] photos.
/// Its text is [body], or "Post [id]" without it; [withText] false makes a photo-only post.
Post samplePost({
  required String id,
  String? body,
  bool withText = true,
  int photoCount = 0,
  int minutesAgo = 5,
  String authorId = 'b0000000-0000-0000-0000-000000000002',
  String authorName = 'Ravi Meena',
  int likeCount = 0,
  int commentCount = 0,
  bool likedByMe = false,
  List<String> tags = const [],
}) =>
    Post(
      id: id,
      body: withText ? body ?? 'Post $id' : null,
      photos: [
        for (var i = 0; i < photoCount; i++)
          PostPhoto(previewUrl: 'https://photos.test/$id-$i-preview', fullUrl: 'https://photos.test/$id-$i', width: 540, height: 720),
      ],
      createdAt: DateTime.now().subtract(Duration(minutes: minutesAgo)),
      authorId: authorId,
      authorName: authorName,
      likeCount: likeCount,
      commentCount: commentCount,
      likedByMe: likedByMe,
      tags: tags,
    );
