import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'chat_message.dart';
import 'chat_summary.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) => ChatRepository(Supabase.instance.client));

/// Messages per page, and how many of a chat's latest messages are kept on the phone.
const chatPageSize = 50;

/// Chats per page of the chat list; matches my_chats() in the database.
const chatListPageSize = 20;

/// The person a direct chat is with, for the chat screen's title.
typedef ChatPartner = ({String id, String name, String? photoPath});

/// Chats and messages. Messages are saved through the database, which then pushes them live to the chat's private
/// Realtime channel; the app only listens on that channel.
class ChatRepository {
  ChatRepository(this._client);

  final SupabaseClient _client;

  /// The reader's chats with messages, newest first, [chatListPageSize] at a time, continuing after [after].
  Future<List<ChatSummary>> fetchChats({ChatSummary? after}) async {
    final rows = await _client.rpc<List<dynamic>>('my_chats', params: {
      if (after != null) 'before_at': after.lastMessageAt.toUtc().toIso8601String(),
      if (after != null) 'before_id': after.conversationId,
    });
    return [for (final row in rows) ChatSummary.fromRow(row as Map<String, dynamic>)];
  }

  /// Opens the direct chat with [otherPersonId], creating it the first time. Returns its id.
  Future<String> startDirectChat(String otherPersonId) =>
      _client.rpc<String>('start_direct_conversation', params: {'other_person': otherPersonId});

  /// Who else is in the chat, or null if they deleted their account.
  Future<ChatPartner?> fetchPartner(String conversationId, String myId) async {
    final row = await _client
        .from('conversation_members')
        .select('profile:profiles!conversation_members_user_id_fkey!inner(id, full_name, avatar_path)')
        .eq('conversation_id', conversationId)
        .neq('user_id', myId)
        .maybeSingle();
    final profile = row?['profile'] as Map<String, dynamic>?;
    if (profile == null) return null;
    return (id: profile['id'] as String, name: profile['full_name'] as String, photoPath: profile['avatar_path'] as String?);
  }

  /// The chat's messages, newest first, [chatPageSize] at a time, older than [before].
  Future<List<ChatMessage>> fetchMessages(String conversationId, {ChatMessage? before}) async {
    var query = _client.from('messages').select(ChatMessage.columns).eq('conversation_id', conversationId);
    if (before != null) {
      // Cursor on (created_at, id); the extra lte lets the index scan start at the cursor.
      final createdAt = before.createdAt.toUtc().toIso8601String();
      query = query.lte('created_at', createdAt).or('created_at.lt.$createdAt,and(created_at.eq.$createdAt,id.lt.${before.id})');
    }
    final rows = await query.order('created_at', ascending: false).order('id', ascending: false).limit(chatPageSize);
    return rows.map(ChatMessage.fromRow).toList();
  }

  /// Saves the message and returns the server's time for it. Sending the same message again (a retry) is safe:
  /// the server keeps one copy and returns null for the repeat.
  Future<DateTime?> send(ChatMessage message) async {
    final rows = await _client
        .from('messages')
        .insert({'id': message.id, 'conversation_id': message.conversationId, 'body': message.body})
        .select('created_at');
    return rows.isEmpty ? null : DateTime.parse(rows.single['created_at'] as String);
  }

  /// Listens to the chat live: [onMessage] for each new message, [onConnected] each time the connection starts or
  /// comes back (fetch what was missed then). Returns a function that stops listening.
  VoidCallback openLiveChat(
    String conversationId, {
    required void Function(ChatMessage message) onMessage,
    required VoidCallback onConnected,
  }) {
    final channel = _client.channel('conversation:$conversationId', opts: const RealtimeChannelConfig(private: true));
    channel
        .onBroadcast(
          event: 'message',
          callback: (broadcast) => onMessage(ChatMessage.fromRow(broadcast['payload'] as Map<String, dynamic>)),
        )
        .subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.subscribed) onConnected();
    });
    return () => _client.removeChannel(channel);
  }
}
