import 'chat_message.dart';

/// One row of the chat list: a direct chat (who it is with) or a group (its name), and the last message.
class ChatSummary {
  const ChatSummary({
    required this.conversationId,
    this.groupTitle,
    this.otherPersonId,
    this.otherName,
    this.otherPhotoPath,
    required this.lastMessageAt,
    required this.lastMessagePreview,
    this.lastMessageKind = MessageKind.text,
    required this.lastSenderId,
    this.unreadCount = 0,
  });

  final String conversationId;

  /// Set for groups; direct chats have the other person instead.
  final String? groupTitle;
  final String? otherPersonId;
  final String? otherName;
  final String? otherPhotoPath;
  final DateTime lastMessageAt;

  /// The first 100 characters of the last message.
  final String lastMessagePreview;
  final MessageKind lastMessageKind;
  final String? lastSenderId;

  /// Messages from others the reader has not seen yet, counted up to 100.
  final int unreadCount;

  bool get isGroup => groupTitle != null;

  /// The group's name, or the other person's.
  String get name => groupTitle ?? otherName ?? '';

  /// From a my_chats() row, or the copy saved on the phone (same shape).
  factory ChatSummary.fromRow(Map<String, dynamic> row) => ChatSummary(
        conversationId: row['conversation_id'] as String,
        groupTitle: row['kind'] == 'group' ? row['title'] as String? : null,
        otherPersonId: row['other_person_id'] as String?,
        otherName: row['other_name'] as String?,
        otherPhotoPath: row['other_photo_path'] as String?,
        lastMessageAt: DateTime.parse(row['last_message_at'] as String),
        lastMessagePreview: row['last_message_preview'] as String,
        lastMessageKind: MessageKind.values.byName(row['last_message_kind'] as String? ?? 'text'),
        lastSenderId: row['last_sender_id'] as String?,
        // A copy saved before unread counts existed has none.
        unreadCount: row['unread_count'] as int? ?? 0,
      );

  Map<String, Object?> toRow() => {
        'conversation_id': conversationId,
        'kind': isGroup ? 'group' : 'direct',
        'title': groupTitle,
        'other_person_id': otherPersonId,
        'other_name': otherName,
        'other_photo_path': otherPhotoPath,
        'last_message_at': lastMessageAt.toUtc().toIso8601String(),
        'last_message_preview': lastMessagePreview,
        'last_message_kind': lastMessageKind.name,
        'last_sender_id': lastSenderId,
        'unread_count': unreadCount,
      };
}
