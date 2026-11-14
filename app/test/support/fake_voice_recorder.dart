import 'package:procap/features/chat/voice_recorder.dart';

/// A recorder for tests: [allowed] plays the microphone permission, [length] how long the person spoke.
class FakeVoiceRecorder implements VoiceRecorder {
  FakeVoiceRecorder({this.allowed = true, this.length = const Duration(seconds: 4)});

  bool allowed;
  Duration length;
  bool recording = false;

  @override
  Future<bool> start() async => recording = allowed;

  @override
  Future<({String path, Duration length})?> stop() async {
    if (!recording) return null;
    recording = false;
    return (path: '/tmp/voice.m4a', length: length);
  }

  @override
  Future<void> cancel() async => recording = false;

  @override
  Future<void> dispose() async {}
}
