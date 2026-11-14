/// One row of the chat list: who the chat is with and its last message.
class ChatSummary {
  const ChatSummary({
    required this.conversationId,
    required this.otherPersonId,
    required this.otherName,
    required this.otherPhotoPath,
    required this.lastMessageAt,
    required this.lastMessagePreview,
    required this.lastSenderId,
  });

  final String conversationId;
  final String otherPersonId;
  final String otherName;
  final String? otherPhotoPath;
  final DateTime lastMessageAt;

  /// The first 100 characters of the last message.
  final String lastMessagePreview;
  final String? lastSenderId;

  /// From a my_chats() row, or the copy saved on the phone (same shape).
  factory ChatSummary.fromRow(Map<String, dynamic> row) => ChatSummary(
        conversationId: row['conversation_id'] as String,
        otherPersonId: row['other_person_id'] as String,
        otherName: row['other_name'] as String,
        otherPhotoPath: row['other_photo_path'] as String?,
        lastMessageAt: DateTime.parse(row['last_message_at'] as String),
        lastMessagePreview: row['last_message_preview'] as String,
        lastSenderId: row['last_sender_id'] as String?,
      );

  Map<String, Object?> toRow() => {
        'conversation_id': conversationId,
        'other_person_id': otherPersonId,
        'other_name': otherName,
        'other_photo_path': otherPhotoPath,
        'last_message_at': lastMessageAt.toUtc().toIso8601String(),
        'last_message_preview': lastMessagePreview,
        'last_sender_id': lastSenderId,
      };
}
