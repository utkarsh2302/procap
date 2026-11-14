import 'package:procap/features/feed/feed_repository.dart';
import 'package:procap/features/feed/post.dart';

import 'fake_auth_service.dart';
import 'fake_profile_repository.dart';

/// Stands in for the posts table in widget tests. Pages the same way the database does: newest first, by cursor.
class FakeFeedRepository implements FeedRepository {
  FakeFeedRepository({List<Post> posts = const []}) : posts = [...posts];

  /// Every post, newest first.
  final List<Post> posts;

  /// While set, every fetchPage call fails with this error.
  Object? fetchError;

  /// While set, every createPost call fails with this error.
  Object? createError;

  /// How many pages the app asked for.
  int fetchCalls = 0;

  @override
  Future<List<Post>> fetchPage({Post? after}) async {
    fetchCalls++;
    final error = fetchError;
    if (error != null) throw error;
    final start = after == null ? 0 : posts.indexWhere((post) => post.id == after.id) + 1;
    return posts.skip(start).take(feedPageSize).toList();
  }

  @override
  Future<void> createPost(String body) async {
    final error = createError;
    if (error != null) throw error;
    posts.insert(0, samplePost(id: 'new-${posts.length}', body: body, authorId: FakeAuthService.userId,
        authorName: FakeProfileRepository.defaultProfile.fullName));
  }
}

/// A post by Ravi, made [minutesAgo] minutes ago.
Post samplePost({
  required String id,
  String? body,
  int minutesAgo = 5,
  String authorId = 'b0000000-0000-0000-0000-000000000002',
  String authorName = 'Ravi Meena',
}) =>
    Post(
      id: id,
      body: body ?? 'Post $id',
      createdAt: DateTime.now().subtract(Duration(minutes: minutesAgo)),
      authorId: authorId,
      authorName: authorName,
    );
