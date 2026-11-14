import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/auth/auth_service.dart';
import '../features/consent/consent_kind.dart';
import '../features/consent/consent_repository.dart';

/// Events waiting while offline; older ones are dropped beyond this, so the queue cannot grow without end.
const maxQueuedEvents = 200;

/// Logs what people do (view, like, share, skip) to `events`, the raw material for feed ranking.
/// Rebuilt when the signed-in person changes, so one person's events are never sent as another's.
final eventLoggerProvider = Provider<EventLogger>((ref) {
  ref.watch(authChangesProvider);
  final client = Supabase.instance.client;
  final logger = EventLogger(
    send: (rows) => client.from('events').insert(rows),
    // Asked before every batch so turning the switch off stops logging at once. The server checks it too.
    isAllowed: () async =>
        (await ref.read(consentRepositoryProvider).currentChoices())[ConsentKind.personalisedFeed] ?? false,
  );
  final timer = Timer.periodic(const Duration(seconds: 30), (_) => logger.flush());
  final lifecycle = AppLifecycleListener(onPause: logger.flush);
  ref.onDispose(() {
    timer.cancel();
    lifecycle.dispose();
    logger.close();
  });
  return logger;
});

/// Collects events and sends them in batches: when [batchSize] are waiting, and whenever [flush] is called
/// (every 30 seconds and when the app goes to the background).
class EventLogger {
  EventLogger({required this.send, required this.isAllowed, this.batchSize = 20});

  final Future<void> Function(List<Map<String, Object?>> rows) send;

  /// Whether the person currently allows a personalised feed (PRD consent table).
  final Future<bool> Function() isAllowed;
  final int batchSize;

  final List<Map<String, Object?>> _queue = [];
  bool _sending = false;
  bool _closed = false;

  void log(String name, {required String subjectType, required String subjectId, Map<String, Object> properties = const {}}) {
    if (_closed) return;
    _queue.add({'name': name, 'subject_type': subjectType, 'subject_id': subjectId, 'properties': properties});
    if (_queue.length > maxQueuedEvents) _queue.removeRange(0, _queue.length - maxQueuedEvents);
    if (_queue.length >= batchSize) flush();
  }

  /// Sends everything waiting. Logging is best effort and never bothers the person: a batch that fails for lack of
  /// internet waits for the next flush, and a batch the server refuses is dropped.
  Future<void> flush() async {
    if (_closed || _sending || _queue.isEmpty) return;
    _sending = true;
    try {
      if (!await isAllowed()) {
        _queue.clear();
        return;
      }
      final batch = [..._queue];
      if (_closed) return;
      await send(batch);
      if (!_closed) _queue.removeRange(0, batch.length); // Closed while sending: the queue is already empty.
    } on PostgrestException {
      // Refused by the server (consent turned off on another phone, or a bad row): retrying would fail again.
      _queue.clear();
    } catch (_) {
      // Offline or timed out: keep the events for the next flush.
    } finally {
      _sending = false;
    }
  }

  /// Drops what is waiting and ignores anything logged later. Called when the person signs out, so their events can
  /// never be sent with the next person's sign-in.
  void close() {
    _closed = true;
    _queue.clear();
  }
}
