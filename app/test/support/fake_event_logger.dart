import 'package:procap/core/event_logger.dart';

/// An event logger that sends each event at once into [sent], for tests.
EventLogger recordingEventLogger(List<Map<String, Object?>> sent) =>
    EventLogger(batchSize: 1, isAllowed: () async => true, send: (rows) async => sent.addAll(rows));
