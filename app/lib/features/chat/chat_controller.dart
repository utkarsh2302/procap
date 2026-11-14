import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/random_uuid.dart';
import '../auth/auth_service.dart';
import 'chat_cache.dart';
import 'chat_message.dart';
import 'chat_repository.dart';

/// A chat's messages so far, newest first, and whether older ones can be loaded.
class ChatState {
  const ChatState({required this.messages, required this.hasOlder, this.loadOlderError});

  final List<ChatMessage> messages;
  final bool hasOlder;
  final Object? loadOlderError;
}

final chatProvider = AsyncNotifierProvider.autoDispose.family<ChatController, ChatState, String>(ChatController.new);

/// One open chat: saved messages first, then live ones; whatever was missed while offline is fetched each time the
/// live connection (re)starts, like WhatsApp catching up.
class ChatController extends AsyncNotifier<ChatState> {
  ChatController(this.conversationId);

  final String conversationId;
  bool _loadingOlder = false;

  @override
  Future<ChatState> build() async {
    final repository = ref.watch(chatRepositoryProvider);
    final closeLive = repository.openLiveChat(conversationId, onMessage: _received, onConnected: _catchUp);
    ref.onDispose(closeLive);
    final saved = ref.watch(chatCacheProvider).messages(conversationId);
    if (saved.isNotEmpty) {
      Future.microtask(_catchUp);
      return ChatState(messages: saved, hasOlder: true);
    }
    final messages = await repository.fetchMessages(conversationId);
    _save(messages);
    return ChatState(messages: messages, hasOlder: messages.length == chatPageSize);
  }

  /// Sends a message: it shows at once as sending, then as sent, or as failed with a way to retry.
  Future<void> send(String body) async {
    final me = ref.read(authServiceProvider).currentUserId;
    if (me == null) return;
    final message = ChatMessage(
      id: randomUuid(),
      conversationId: conversationId,
      senderId: me,
      body: body,
      createdAt: DateTime.now().toUtc(),
      status: MessageStatus.sending,
    );
    _put(message);
    await _deliver(message);
  }

  /// Sends a failed message again, with the same id, so it is never saved twice.
  Future<void> retry(String messageId) async {
    final failed = state.value?.messages.where((message) => message.id == messageId && message.status == MessageStatus.failed).firstOrNull;
    if (failed == null) return;
    final sending = failed.withStatus(MessageStatus.sending);
    _put(sending);
    await _deliver(sending);
  }

  /// Appends the next older page. Does nothing while one is loading or when there is nothing older.
  Future<void> loadOlder() async {
    final current = state.value;
    final oldest = current?.messages.where((message) => message.status == MessageStatus.sent).lastOrNull;
    if (current == null || oldest == null || !current.hasOlder || _loadingOlder) return;
    _loadingOlder = true;
    try {
      final older = await ref.read(chatRepositoryProvider).fetchMessages(conversationId, before: oldest);
      if (!ref.mounted) return;
      final latest = state.value ?? current;
      state = AsyncData(ChatState(messages: _merged(latest.messages, older), hasOlder: older.length == chatPageSize));
    } catch (error) {
      if (!ref.mounted) return;
      final latest = state.value ?? current;
      state = AsyncData(ChatState(messages: latest.messages, hasOlder: true, loadOlderError: error));
    } finally {
      _loadingOlder = false;
    }
  }

  Future<void> _deliver(ChatMessage message) async {
    try {
      final savedAt = await ref.read(chatRepositoryProvider).send(message);
      if (!ref.mounted || _find(message.id)?.status != MessageStatus.sending) return; // The live copy came first.
      if (savedAt == null) {
        // A retry of a message the server already had: fetch its saved copy.
        await _catchUp();
        return;
      }
      _put(ChatMessage(id: message.id, conversationId: conversationId, senderId: message.senderId, body: message.body, createdAt: savedAt));
    } catch (_) {
      // Shown on the message itself ("Not sent. Tap to try again."), so nothing is lost.
      if (ref.mounted) _put(message.withStatus(MessageStatus.failed));
    }
  }

  void _received(ChatMessage message) {
    if (ref.mounted && state.hasValue) _put(message);
  }

  /// Fetches the newest page and merges it in. If more came in than one page holds, the newest page replaces the
  /// list, so there is never a silent gap; older ones load on scrolling up.
  Future<void> _catchUp() async {
    try {
      final newest = await ref.read(chatRepositoryProvider).fetchMessages(conversationId);
      final current = state.value;
      if (!ref.mounted || current == null) return;
      final known = {for (final message in current.messages) message.id};
      final overlaps = newest.any((message) => known.contains(message.id));
      final replace = !overlaps && newest.length == chatPageSize;
      final unsent = current.messages.where((message) => message.status != MessageStatus.sent);
      final messages = replace ? _merged(newest, unsent) : _merged(current.messages, newest);
      state = AsyncData(ChatState(messages: messages, hasOlder: replace || current.hasOlder));
      _save(messages);
    } catch (_) {
      // Offline: the saved messages stay on screen, and the next reconnect tries again.
    }
  }

  ChatMessage? _find(String id) => state.value?.messages.where((message) => message.id == id).firstOrNull;

  /// Adds the message, or replaces the copy with the same id.
  void _put(ChatMessage message) {
    final current = state.value;
    if (current == null) return;
    final messages = _merged(current.messages, [message]);
    state = AsyncData(ChatState(messages: messages, hasOlder: current.hasOlder, loadOlderError: current.loadOlderError));
    _save(messages);
  }

  void _save(List<ChatMessage> messages) => ref.read(chatCacheProvider).saveMessages(conversationId, messages);
}

/// [existing] and [incoming] together, newest first. A message the server confirmed is identified by its id and
/// time, as in the database, so a later message reusing an old id (the server allows that after a day) cannot replace
/// it. Only the phone's own unconfirmed copy is replaced by id alone, by its server copy or a retry.
List<ChatMessage> _merged(Iterable<ChatMessage> existing, Iterable<ChatMessage> incoming) {
  String key(ChatMessage message) => '${message.id}/${message.createdAt.microsecondsSinceEpoch}';
  final byKey = {for (final message in existing) key(message): message};
  final unconfirmed = {
    for (final message in existing)
      if (message.status != MessageStatus.sent) message.id: key(message),
  };
  for (final message in incoming) {
    if (unconfirmed.remove(message.id) case final oldKey?) byKey.remove(oldKey);
    if (message.status != MessageStatus.sent) unconfirmed[message.id] = key(message);
    byKey[key(message)] = message;
  }
  return byKey.values.toList()
    ..sort((a, b) {
      final byTime = b.createdAt.compareTo(a.createdAt);
      return byTime != 0 ? byTime : b.id.compareTo(a.id);
    });
}
