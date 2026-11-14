import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/event_logger.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late List<List<Map<String, Object?>>> sent;
  late bool allowed;
  Object? sendError;

  EventLogger logger({int batchSize = 20}) => EventLogger(
        batchSize: batchSize,
        isAllowed: () async => allowed,
        send: (rows) async {
          if (sendError case final error?) throw error;
          sent.add(rows);
        },
      );

  setUp(() {
    sent = [];
    allowed = true;
    sendError = null;
  });

  test('events are sent together in one batch', () async {
    final events = logger()
      ..log('view', subjectType: 'post', subjectId: 'p1', properties: {'dwell_ms': 1500})
      ..log('like', subjectType: 'post', subjectId: 'p2');

    await events.flush();

    expect(sent, [
      [
        {'name': 'view', 'subject_type': 'post', 'subject_id': 'p1', 'properties': {'dwell_ms': 1500}},
        {'name': 'like', 'subject_type': 'post', 'subject_id': 'p2', 'properties': <String, Object>{}},
      ],
    ]);
  });

  test('a full batch is sent without waiting for the timer', () async {
    final events = logger(batchSize: 2);
    events.log('view', subjectType: 'post', subjectId: 'p1');
    expect(sent, isEmpty);

    events.log('view', subjectType: 'post', subjectId: 'p2');
    await pumpEventQueue();

    expect(sent.single, hasLength(2));
  });

  test('nothing leaves the phone for a person who has not allowed a personalised feed', () async {
    allowed = false;
    final events = logger()..log('view', subjectType: 'post', subjectId: 'p1');

    await events.flush();
    allowed = true;
    await events.flush();

    expect(sent, isEmpty, reason: 'events from before the person allowed it are dropped, not sent later');
  });

  test('events that fail to send for lack of internet are sent next time', () async {
    final events = logger()..log('view', subjectType: 'post', subjectId: 'p1');
    sendError = AuthRetryableFetchException(message: 'offline');
    await events.flush();

    sendError = null;
    events.log('like', subjectType: 'post', subjectId: 'p1');
    await events.flush();

    expect(sent.single.map((row) => row['name']), ['view', 'like']);
  });

  test('events the server refuses because consent was turned off are dropped', () async {
    final events = logger()..log('view', subjectType: 'post', subjectId: 'p1');
    sendError = const PostgrestException(message: 'row-level security', code: '42501');
    await events.flush();

    sendError = null;
    await events.flush();

    expect(sent, isEmpty);
  });

  test('while offline, only the newest events are kept', () async {
    final events = logger(batchSize: 1000);
    for (var i = 0; i < maxQueuedEvents + 5; i++) {
      events.log('view', subjectType: 'post', subjectId: 'p$i');
    }

    await events.flush();

    expect(sent.single, hasLength(maxQueuedEvents));
    expect(sent.single.first['subject_id'], 'p5');
  });

  test('after the person signs out, nothing waiting or logged later is sent', () async {
    final events = logger()..log('view', subjectType: 'post', subjectId: 'p1');

    events.close();
    events.log('like', subjectType: 'post', subjectId: 'p1');
    await events.flush();

    expect(sent, isEmpty);
  });
}
