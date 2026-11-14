import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'post.dart';

/// How many posts the feed loads at a time (architecture: 10 items per load).
const feedPageSize = 10;

/// Most photos one post can have (same limit as the database).
const maxPhotosPerPost = 10;

/// Longer side of a full photo; the picker shrinks photos to this before anything else.
const fullPhotoSize = 1600.0;

final feedRepositoryProvider = Provider<FeedRepository>((ref) => FeedRepository(Supabase.instance.client));

/// Reads the feed and writes posts. Who can see and write what is decided by the database (row-level security).
class FeedRepository {
  FeedRepository(this._client);

  final SupabaseClient _client;
  final _random = Random.secure();

  /// The next [feedPageSize] posts after [after] (or the first page, without it): the ranked Home feed, or with a
  /// [tag], that hashtag's posts newest first.
  Future<List<Post>> fetchPage({Post? after, String? tag}) async {
    final photoUrl = _client.storage.from('post-photos').getPublicUrl;
    if (tag == null) return _rankedPage(after, photoUrl);
    // Read from the tag's index (newest first) rather than scanning every post for the tag.
    var query = _client.from('post_hashtags').select('post:posts!inner(${Post.columns})').eq('tag', tag);
    if (after != null) query = _olderThan(query, after, 'post_created_at', 'post_id');
    final rows = await query.order('post_created_at', ascending: false).order('post_id', ascending: false).limit(feedPageSize);
    return [for (final row in rows) Post.fromRow(row['post'] as Map<String, dynamic>, photoUrl: photoUrl)];
  }

  /// The Home feed as ranked by the server (ranked_feed(): network, city, freshness, popularity; plain newest first
  /// for people who turned personalisation off), then those posts' details.
  Future<List<Post>> _rankedPage(Post? after, String Function(String path) photoUrl) async {
    final cursor = after?.feedCursor;
    final ranked = await _client.rpc<List<dynamic>>('ranked_feed', params: {
      if (cursor != null) 'as_of': cursor.scoredAsOf.toUtc().toIso8601String(),
      if (cursor != null) 'after_score': cursor.score,
      if (cursor != null) 'after_id': after?.id,
    });
    if (ranked.isEmpty) return const [];
    final cursors = <String, FeedCursor>{
      for (final row in ranked.cast<Map<String, dynamic>>())
        row['post_id'] as String: (score: (row['score'] as num).toDouble(), scoredAsOf: DateTime.parse(row['scored_as_of'] as String)),
    };
    final rows = await _client.from('posts').select(Post.columns).inFilter('id', cursors.keys.toList());
    final posts = {for (final row in rows) row['id'] as String: Post.fromRow(row, photoUrl: photoUrl)};
    return [
      for (final MapEntry(key: id, value: cursor) in cursors.entries)
        if (posts[id] case final post?) post.inRankedFeed(cursor),
    ];
  }

  /// Up to 10 hashtags trending in [city] this week, most popular first. Rebuilt by the server every hour.
  Future<List<String>> trendingTags(String city) async {
    final rows = await _client.from('trending_hashtags').select('tag').eq('city', city).order('rank');
    return [for (final row in rows) row['tag'] as String];
  }

  /// Only posts older than [after]. Cursor on (time, id), so posts made at the same instant are neither skipped nor
  /// repeated. The extra `lte` changes no result; it lets Postgres start the index scan at the cursor instead of at
  /// the newest post, which an `or` alone does not.
  PostgrestFilterBuilder<PostgrestList> _olderThan(
    PostgrestFilterBuilder<PostgrestList> query,
    Post after,
    String timeColumn,
    String idColumn,
  ) {
    final createdAt = after.createdAt.toUtc().toIso8601String();
    return query
        .lte(timeColumn, createdAt)
        .or('$timeColumn.lt.$createdAt,and($timeColumn.eq.$createdAt,$idColumn.lt.${after.id})');
  }

  /// Likes the post. Liking it twice (for example, a retry after a dropped connection) is not an error.
  Future<void> like(String postId) async {
    try {
      await _client.from('post_likes').insert({'post_id': postId});
    } on PostgrestException catch (error) {
      if (error.code != '23505') rethrow; // 23505: unique violation, so the like is already there.
    }
  }

  /// Takes back the reader's like. Row-level security limits the delete to their own like.
  Future<void> unlike(String postId) => _client.from('post_likes').delete().eq('post_id', postId);

  /// Uploads [photos] (already shrunk by the picker) into the person's folder, then saves the post.
  Future<void> createPost({required String userId, String? body, List<Uint8List> photos = const []}) async {
    final savedPhotos = await Future.wait([for (final photo in photos) _uploadPhoto(userId, photo)]);
    await _client.from('posts').insert({'body': body, 'photos': savedPhotos});
  }

  /// Saves a full JPEG and a small preview of [photo] and returns the post's entry for it.
  Future<Map<String, Object>> _uploadPhoto(String userId, Uint8List photo) async {
    // Re-encoding also removes the photo's hidden details (EXIF), such as where it was taken: the bucket is public.
    // The size limits act on the shorter side; the full photo is already small enough, so only the preview shrinks.
    final full = await FlutterImageCompress.compressWithList(
      photo,
      minWidth: fullPhotoSize.toInt(),
      minHeight: fullPhotoSize.toInt(),
      quality: 80,
    );
    final preview = await FlutterImageCompress.compressWithList(photo, minWidth: 540, minHeight: 540, quality: 70);
    final (:width, :height) = await _imageSize(preview);
    final id = _newPhotoId();
    // A photo never changes once uploaded, so phones and the CDN may keep it for a year.
    const options = FileOptions(contentType: 'image/jpeg', cacheControl: '31536000');
    final bucket = _client.storage.from('post-photos');
    await Future.wait([
      bucket.uploadBinary('$userId/$id', full, fileOptions: options),
      bucket.uploadBinary('$userId/$id-preview', preview, fileOptions: options),
    ]);
    return {'id': id, 'width': width, 'height': height};
  }

  /// 32 random hex characters, the form the database expects for a photo id.
  String _newPhotoId() => [for (var i = 0; i < 16; i++) _random.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
}

/// Width and height of an encoded image, read without drawing it.
Future<({int width, int height})> _imageSize(Uint8List bytes) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final descriptor = await ui.ImageDescriptor.encoded(buffer);
  final size = (width: descriptor.width, height: descriptor.height);
  descriptor.dispose();
  buffer.dispose();
  return size;
}
