import 'package:flutter/foundation.dart';
import 'package:procap/features/chat/chat_message.dart';
import 'package:procap/features/chat/chat_repository.dart';
import 'package:procap/features/chat/chat_summary.dart';

import 'fake_auth_service.dart';

/// Chats in memory, for tests. [deliverLive] and [reconnect] play the server's live connection.
class FakeChatRepository implements ChatRepository {
  FakeChatRepository({List<ChatSummary>? chats}) : chats = chats ?? [];

  final List<ChatSummary> chats;

  /// Per conversation, newest first.
  final Map<String, List<ChatMessage>> messages = {};
  final Map<String, ChatPartner> partners = {};
  final List<ChatMessage> sent = [];
  final Map<String, ({void Function(ChatMessage) onMessage, VoidCallback onConnected})> _live = {};
  Object? sendError;
  Object? startError;
  Object? fetchError;

  @override
  Future<List<ChatSummary>> fetchChats({ChatSummary? after}) async {
    if (fetchError case final error?) throw error;
    final start = after == null ? 0 : chats.indexOf(after) + 1;
    return chats.skip(start).take(chatListPageSize).toList();
  }

  @override
  Future<String> startDirectChat(String otherPersonId) async {
    if (startError case final error?) throw error;
    final conversationId = 'chat-with-$otherPersonId';
    partners[conversationId] ??= (id: otherPersonId, name: 'Ravi Meena', photoPath: null);
    return conversationId;
  }

  @override
  Future<ChatPartner?> fetchPartner(String conversationId, String myId) async => partners[conversationId];

  @override
  Future<List<ChatMessage>> fetchMessages(String conversationId, {ChatMessage? before}) async {
    if (fetchError case final error?) throw error;
    final all = messages[conversationId] ?? const [];
    final start = before == null ? 0 : all.indexWhere((message) => message.id == before.id) + 1;
    return all.skip(start).take(chatPageSize).toList();
  }

  @override
  Future<DateTime?> send(ChatMessage message) async {
    if (sendError case final error?) throw error;
    if (sent.any((saved) => saved.id == message.id)) return null; // A retry: the server keeps one copy.
    final savedAt = DateTime.now().toUtc();
    sent.add(message);
    (messages[message.conversationId] ??= []).insert(
      0,
      ChatMessage(id: message.id, conversationId: message.conversationId, senderId: message.senderId, body: message.body, createdAt: savedAt),
    );
    return savedAt;
  }

  @override
  VoidCallback openLiveChat(
    String conversationId, {
    required void Function(ChatMessage message) onMessage,
    required VoidCallback onConnected,
  }) {
    _live[conversationId] = (onMessage: onMessage, onConnected: onConnected);
    return () => _live.remove(conversationId);
  }

  bool isListening(String conversationId) => _live.containsKey(conversationId);

  /// A message arriving live; it is also saved, as the server saves before it broadcasts.
  void deliverLive(ChatMessage message) {
    (messages[message.conversationId] ??= []).insert(0, message);
    _live[message.conversationId]?.onMessage(message);
  }

  /// The live connection coming back after being offline.
  void reconnect(String conversationId) => _live[conversationId]?.onConnected();
}

/// A message from [senderId] (the other person by default), [minutesAgo] minutes old.
ChatMessage sampleMessage({
  required String id,
  String conversationId = 'chat-with-b0000000-0000-0000-0000-000000000002',
  String body = 'Hello',
  String senderId = 'b0000000-0000-0000-0000-000000000002',
  int minutesAgo = 0,
}) =>
    ChatMessage(
      id: id,
      conversationId: conversationId,
      senderId: senderId,
      body: body,
      createdAt: DateTime.now().toUtc().subtract(Duration(minutes: minutesAgo)),
    );

/// A chat-list row with Ravi, whose last message was [preview].
ChatSummary sampleChat({
  String conversationId = 'chat-with-b0000000-0000-0000-0000-000000000002',
  String otherName = 'Ravi Meena',
  String preview = 'Hello',
  bool mine = false,
  int minutesAgo = 0,
}) =>
    ChatSummary(
      conversationId: conversationId,
      otherPersonId: 'b0000000-0000-0000-0000-000000000002',
      otherName: otherName,
      otherPhotoPath: null,
      lastMessageAt: DateTime.now().toUtc().subtract(Duration(minutes: minutesAgo)),
      lastMessagePreview: preview,
      lastSenderId: mine ? FakeAuthService.userId : 'b0000000-0000-0000-0000-000000000002',
    );
