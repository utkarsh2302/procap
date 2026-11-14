/// A group (or a sub-group) people join to discuss in threads.
class CommunityGroup {
  const CommunityGroup({
    required this.id,
    required this.name,
    required this.memberCount,
    this.parentId,
    this.description,
  });

  final String id;
  final String name;
  final int memberCount;
  final String? parentId;
  final String? description;

  static const columns = 'id, parent_id, name, description, member_count';

  factory CommunityGroup.fromRow(Map<String, dynamic> row) => CommunityGroup(
        id: row['id'] as String,
        parentId: row['parent_id'] as String?,
        name: row['name'] as String,
        description: row['description'] as String?,
        memberCount: row['member_count'] as int,
      );
}

/// The reader's place in a group.
enum GroupRole { member, admin, removed }

/// A discussion thread in a group.
class GroupThread {
  const GroupThread({
    required this.id,
    required this.groupId,
    required this.authorId,
    required this.authorName,
    required this.title,
    required this.createdAt,
    this.authorPhotoPath,
    this.body,
    this.upvoteCount = 0,
    this.replyCount = 0,
    this.upvotedByMe = false,
  });

  final String id;
  final String groupId;
  final String authorId;
  final String authorName;
  final String? authorPhotoPath;
  final String title;
  final String? body;
  final int upvoteCount;
  final int replyCount;
  final bool upvotedByMe;
  final DateTime createdAt;

  static const columns = 'id, group_id, title, body, upvote_count, reply_count, created_at, '
      'author:profiles!group_threads_author_id_fkey!inner(id, full_name, avatar_path), my_upvote:group_thread_upvotes(user_id)';

  factory GroupThread.fromRow(Map<String, dynamic> row) {
    final author = row['author'] as Map<String, dynamic>;
    return GroupThread(
      id: row['id'] as String,
      groupId: row['group_id'] as String,
      authorId: author['id'] as String,
      authorName: author['full_name'] as String,
      authorPhotoPath: author['avatar_path'] as String?,
      title: row['title'] as String,
      body: row['body'] as String?,
      upvoteCount: row['upvote_count'] as int,
      replyCount: row['reply_count'] as int,
      upvotedByMe: (row['my_upvote'] as List<dynamic>).isNotEmpty,
      createdAt: DateTime.parse(row['created_at'] as String),
    );
  }

  /// The same thread, upvoted or not by the reader, with the count to match.
  GroupThread withUpvote(bool upvoted) => upvoted == upvotedByMe ? this : _copy(upvoted: upvoted, upvotes: upvoteCount + (upvoted ? 1 : -1));

  GroupThread withReplyAdded() => _copy(replies: replyCount + 1);

  GroupThread _copy({bool? upvoted, int? upvotes, int? replies}) => GroupThread(
        id: id,
        groupId: groupId,
        authorId: authorId,
        authorName: authorName,
        authorPhotoPath: authorPhotoPath,
        title: title,
        body: body,
        upvoteCount: upvotes ?? upvoteCount,
        replyCount: replies ?? replyCount,
        upvotedByMe: upvoted ?? upvotedByMe,
        createdAt: createdAt,
      );
}

/// A reply on a thread.
class ThreadReply {
  const ThreadReply({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.body,
    required this.createdAt,
    this.authorPhotoPath,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String? authorPhotoPath;
  final String body;
  final DateTime createdAt;

  static const columns = 'id, body, created_at, author:profiles!group_thread_replies_author_id_fkey!inner(id, full_name, avatar_path)';

  factory ThreadReply.fromRow(Map<String, dynamic> row) {
    final author = row['author'] as Map<String, dynamic>;
    return ThreadReply(
      id: row['id'] as String,
      authorId: author['id'] as String,
      authorName: author['full_name'] as String,
      authorPhotoPath: author['avatar_path'] as String?,
      body: row['body'] as String,
      createdAt: DateTime.parse(row['created_at'] as String),
    );
  }
}

/// Someone in a group, for the members list.
typedef GroupMember = ({String id, String name, String? photoPath, bool isAdmin});
