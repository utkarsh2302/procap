import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'post.dart';

/// How many posts the feed loads at a time (architecture: 10 items per load).
const feedPageSize = 10;

final feedRepositoryProvider = Provider<FeedRepository>((ref) => FeedRepository(Supabase.instance.client));

/// Reads the feed and writes posts. Who can see and write what is decided by the database (row-level security).
class FeedRepository {
  FeedRepository(this._client);

  final SupabaseClient _client;

  /// The next [feedPageSize] posts, newest first, that come after [after] (or the newest, without it).
  Future<List<Post>> fetchPage({Post? after}) async {
    var query = _client.from('posts').select(Post.columns);
    if (after != null) {
      // Cursor on (created_at, id), so posts made at the same instant are neither skipped nor repeated.
      final createdAt = after.createdAt.toUtc().toIso8601String();
      query = query.or('created_at.lt.$createdAt,and(created_at.eq.$createdAt,id.lt.${after.id})');
    }
    final rows = await query.order('created_at', ascending: false).order('id', ascending: false).limit(feedPageSize);
    return rows.map(Post.fromRow).toList();
  }

  Future<void> createPost(String body) => _client.from('posts').insert({'body': body});
}
