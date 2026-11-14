import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../profile/city.dart';

final connectionsRepositoryProvider = Provider<ConnectionsRepository>((ref) => ConnectionsRepository(Supabase.instance.client));

/// Connections per page of "My connections"; matches my_connections() in the database.
const connectionsPageSize = 20;

/// The reader's link to someone. A request they declined looks like [requested] to the sender, on purpose.
enum ConnectionStatus {
  none('none'),
  requested('requested'),
  requestReceived('request_received'),
  connected('connected');

  const ConnectionStatus(this.code);

  final String code;

  static ConnectionStatus fromCode(String code) => values.firstWhere((status) => status.code == code);
}

/// Someone in a network list: a request, a suggestion or a connection.
class NetworkPerson {
  const NetworkPerson({required this.id, required this.fullName, this.photoPath, required this.city, this.companyName, this.since});

  final String id;
  final String fullName;
  final String? photoPath;
  final City city;
  final String? companyName;

  /// When they connected (my connections) or asked (requests); the cursor for the next page.
  final DateTime? since;

  factory NetworkPerson.fromRow(Map<String, dynamic> row, {String? sinceColumn}) => NetworkPerson(
        id: row['person_id'] as String,
        fullName: row['full_name'] as String,
        photoPath: row['avatar_path'] as String?,
        city: City.values.byName(row['city'] as String),
        companyName: row['company_name'] as String?,
        since: sinceColumn == null ? null : DateTime.parse(row[sinceColumn] as String),
      );
}

/// Connections (request, accept, remove), follows and suggestions. Every change goes through a server function.
class ConnectionsRepository {
  ConnectionsRepository(this._client);

  final SupabaseClient _client;

  Future<ConnectionStatus> status(String personId) async =>
      ConnectionStatus.fromCode(await _client.rpc<String>('connection_status', params: {'person': personId}));

  /// Asks to connect, or accepts if they already asked. Returns the new status.
  Future<ConnectionStatus> request(String personId) async =>
      ConnectionStatus.fromCode(await _client.rpc<String>('request_connection', params: {'person': personId}));

  Future<void> accept(String personId) => _client.rpc<void>('accept_connection', params: {'person': personId});

  /// Cancels my request, declines theirs, or ends our connection.
  Future<void> remove(String personId) => _client.rpc<void>('remove_connection', params: {'person': personId});

  /// Requests waiting for my answer, newest first (up to 50).
  Future<List<NetworkPerson>> requests() async {
    final rows = await _client.rpc<List<dynamic>>('connection_requests');
    return [for (final row in rows) NetworkPerson.fromRow(row as Map<String, dynamic>, sinceColumn: 'requested_at')];
  }

  /// Up to 20 people from my company, then my city, I am not linked to yet.
  Future<List<NetworkPerson>> suggestions() async {
    final rows = await _client.rpc<List<dynamic>>('connection_suggestions');
    return [for (final row in rows) NetworkPerson.fromRow(row as Map<String, dynamic>)];
  }

  /// My connections, newest first, [connectionsPageSize] at a time, after [after].
  Future<List<NetworkPerson>> connections({NetworkPerson? after}) async {
    final rows = await _client.rpc<List<dynamic>>('my_connections', params: {
      if (after?.since case final since?) 'before_at': since.toUtc().toIso8601String(),
      if (after != null) 'before_id': after.id,
    });
    return [for (final row in rows) NetworkPerson.fromRow(row as Map<String, dynamic>, sinceColumn: 'connected_at')];
  }

  Future<bool> isFollowing(String personId, String myId) async =>
      (await _client.from('follows').select('followee_id').eq('follower_id', myId).eq('followee_id', personId).maybeSingle()) != null;

  /// Follows the person. Following twice (a retry) is not an error.
  Future<void> follow(String personId) async {
    try {
      await _client.from('follows').insert({'followee_id': personId});
    } on PostgrestException catch (error) {
      if (error.code != '23505') rethrow; // Already following.
    }
  }

  Future<void> unfollow(String personId) => _client.from('follows').delete().eq('followee_id', personId);
}
