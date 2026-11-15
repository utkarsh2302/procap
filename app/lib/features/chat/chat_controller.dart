import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;

import '../../core/random_uuid.dart';
import '../auth/auth_service.dart';
import 'chat_cache.dart';
import 'chat_message.dart';
import 'chat_repository.dart';

/// A chat's messages so far, newest first, whether older ones can be loaded, and tick changes received live.
class ChatState {
  const ChatState({required this.messages, required this.hasOlder, this.loadOlderError, this.liveReceipts = const {}});

  final List<ChatMessage> messages;
  final bool hasOlder;
  final Object? loadOlderError;

  /// Tick changes since the chat opened, by member id; newer than what [chatInfoProvider] loaded.
  final Map<String, ChatReceipt> liveReceipts;

  ChatState copyWith({List<ChatMessage>? messages, bool? hasOlder, Object? loadOlderError, Map<String, ChatReceipt>? liveReceipts}) =>
      ChatState(
        messages: messages ?? this.messages,
        hasOlder: hasOlder ?? this.hasOlder,
        loadOlderError: loadOlderError,
        liveReceipts: liveReceipts ?? this.liveReceipts,
      );
}

/// The ticks on the reader's own message, like WhatsApp: one grey tick when saved, two when every other member's
/// phone has it, two blue when everyone has seen it.
enum MessageTick { sending, failed, sent, delivered, read }

/// [message]'s tick, from the members' receipts ([info], updated by [live]).
MessageTick tickFor(ChatMessage message, String myId, ChatInfo? info, Map<String, ChatReceipt> live) {
  if (message.status == MessageStatus.sending) return MessageTick.sending;
  if (message.status == MessageStatus.failed) return MessageTick.failed;
  final others = info?.members.where((member) => member.id != myId).toList() ?? const [];
  if (others.isEmpty) return MessageTick.sent;
  bool reached(DateTime? upTo) => upTo != null && !upTo.isBefore(message.createdAt);
  DateTime? latest(DateTime? loaded, DateTime? live) => live == null || (loaded != null && loaded.isAfter(live)) ? loaded : live;
  final receipts = [for (final member in others) (member, live[member.id])];
  if (receipts.every((pair) => reached(latest(pair.$1.readUpTo, pair.$2?.readUpTo)))) return MessageTick.read;
  if (receipts.every((pair) => reached(latest(pair.$1.deliveredUpTo, pair.$2?.deliveredUpTo)))) return MessageTick.delivered;
  return MessageTick.sent;
}

final chatInfoProvider = FutureProvider.autoDispose.family<ChatInfo, String>(
  (ref, conversationId) => ref.watch(chatRepositoryProvider).fetchInfo(conversationId),
);

final chatProvider = AsyncNotifierProvider.autoDispose.family<ChatController, ChatState, String>(ChatController.new);

/// One open chat: saved messages first, then live ones; whatever was missed while offline is fetched each time the
/// live connection (re)starts, like WhatsApp catching up.
class ChatController extends AsyncNotifier<ChatState> {
  ChatController(this.conversationId);

  final String conversationId;
  bool _loadingOlder = false;

  /// What the server last accepted from [_markRead], so catch-ups and repeats do not send it again.
  ({DateTime upTo, bool shown})? _marked;

  @override
  Future<ChatState> build() async {
    final repository = ref.watch(chatRepositoryProvider);
    final closeLive = repository.openLiveChat(conversationId, onMessage: _received, onReceipt: _receiptChanged, onConnected: _catchUp);
    ref.onDispose(closeLive);
    final saved = ref.watch(chatCacheProvider).messages(conversationId);
    if (saved.isNotEmpty) {
      Future.microtask(_catchUp);
      return ChatState(messages: saved, hasOlder: true);
    }
    final messages = await repository.fetchMessages(conversationId);
    _save(messages);
    // Messages that arrived while this first page loaded were not shown live: fetch them now.
    Future.microtask(_catchUp);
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

  /// Sends a photo: it shows at once from the phone while it uploads.
  Future<void> sendPhoto(Uint8List photo) async {
    final me = ref.read(authServiceProvider).currentUserId;
    if (me == null) return;
    final message = await ref.read(chatRepositoryProvider).preparePhoto(conversationId: conversationId, senderId: me, photo: photo);
    if (!ref.mounted) return;
    _put(message);
    await _deliver(message);
  }

  /// Sends the voice note recorded at [filePath].
  Future<void> sendVoice(String filePath, Duration length) async {
    final me = ref.read(authServiceProvider).currentUserId;
    if (me == null) return;
    final message = await ref
        .read(chatRepositoryProvider)
        .prepareVoice(conversationId: conversationId, senderId: me, filePath: filePath, length: length);
    if (!ref.mounted) return;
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
      state = AsyncData(latest.copyWith(messages: _merged(latest.messages, older), hasOlder: older.length == chatPageSize));
    } catch (error) {
      if (!ref.mounted) return;
      final latest = state.value ?? current;
      state = AsyncData(latest.copyWith(hasOlder: true, loadOlderError: error));
    } finally {
      _loadingOlder = false;
    }
  }

  Future<void> _deliver(ChatMessage message) async {
    try {
      final repository = ref.read(chatRepositoryProvider);
      final savedAt = await repository.send(message);
      if (!ref.mounted || _find(message.id)?.status != MessageStatus.sending) return; // The live copy came first.
      if (savedAt != null) return _put(message.copyWith(status: MessageStatus.sent, createdAt: savedAt));
      // A retry of a message the server already had: take its saved copy.
      final saved = await repository.fetchMessage(conversationId, message.id);
      if (ref.mounted && saved != null) _put(saved);
    } catch (_) {
      // Shown on the message itself ("Not sent. Tap to try again."), so nothing is lost. Unless the server copy
      // arrived meanwhile (the save got through and only the answer was lost): then it is sent, not failed.
      if (ref.mounted && _find(message.id)?.status == MessageStatus.sending) _put(message.withStatus(MessageStatus.failed));
    }
  }

  void _received(ChatMessage message) {
    if (!ref.mounted || !state.hasValue) return; // Before the first page, the catch-up after it brings this message.
    _put(message);
    _markRead();
  }

  void _receiptChanged(ChatReceipt receipt) {
    if (!ref.mounted) return; // Broadcasts can still arrive just after the chat closed.
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(loadOlderError: current.loadOlderError, liveReceipts: {...current.liveReceipts, receipt.userId: receipt}));
  }

  /// The chat is open, so everything in it has been seen, if the app is on screen; in the background it has only
  /// arrived. Best effort: the next open marks it again.
  Future<void> _markRead() async {
    final newest = state.value?.messages.where((message) => message.status == MessageStatus.sent).firstOrNull;
    if (!ref.mounted || newest == null) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final onScreen = lifecycle == null || lifecycle == AppLifecycleState.resumed; // null: no lifecycle news yet
    final marked = _marked;
    if (marked != null && !marked.upTo.isBefore(newest.createdAt) && (marked.shown || !onScreen)) return;
    // ponytail: one call per new message; wait a second and mark once if busy group chats send too many receipts.
    try {
      await ref.read(chatRepositoryProvider).markSeen(conversationId, newest.createdAt, shown: onScreen);
      _marked = (upTo: newest.createdAt, shown: onScreen);
    } catch (_) {
      // Best effort, as above.
    }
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
      final messages = replace ? _merged(unsent, newest) : _merged(current.messages, newest);
      state = AsyncData(current.copyWith(messages: messages, hasOlder: replace || current.hasOlder));
      _save(messages);
      await _markRead();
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
    state = AsyncData(current.copyWith(messages: messages, loadOlderError: current.loadOlderError));
    _save(messages);
    _keepWhileUnsent(messages);
  }

  KeepAliveLink? _keepAlive;

  /// While a message is sending or failed, the chat stays in memory after the screen closes, so "Not sent. Tap to try
  /// again." (with its text, photo or voice note) is still there on return. ponytail: kept for this app session only;
  /// save unsent messages on the phone if people lose them to app restarts.
  void _keepWhileUnsent(List<ChatMessage> messages) {
    final unsent = messages.any((message) => message.status != MessageStatus.sent);
    if (unsent) {
      _keepAlive ??= ref.keepAlive();
    } else {
      _keepAlive?.close();
      _keepAlive = null;
    }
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
