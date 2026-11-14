/// Where the reader's own message is: on its way, failed to send (tap to retry), or saved on the server.
/// Messages from others are always [sent].
enum MessageStatus { sending, failed, sent }

/// One chat message.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdAt,
    this.status = MessageStatus.sent,
  });

  /// Made on the phone, so a retried send is saved once and the live copy replaces the one being sent.
  final String id;
  final String conversationId;
  final String senderId;
  final String body;
  final DateTime createdAt;
  final MessageStatus status;

  static const columns = 'id, conversation_id, sender_id, body, created_at';

  /// From a database row, a live broadcast, or the copy saved on the phone (all the same shape).
  factory ChatMessage.fromRow(Map<String, dynamic> row) => ChatMessage(
        id: row['id'] as String,
        conversationId: row['conversation_id'] as String,
        senderId: row['sender_id'] as String,
        body: row['body'] as String,
        createdAt: DateTime.parse(row['created_at'] as String),
      );

  Map<String, Object> toRow() => {
        'id': id,
        'conversation_id': conversationId,
        'sender_id': senderId,
        'body': body,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  ChatMessage withStatus(MessageStatus status) =>
      ChatMessage(id: id, conversationId: conversationId, senderId: senderId, body: body, createdAt: createdAt, status: status);
}
