import 'dart:async';

import 'package:procap/features/chat/voice_recorder.dart';

/// A recorder for tests: [allowed] plays the microphone permission ([askedNow]: the phone asks during this press),
/// [length] how long the person spoke, and [starting] can hold the start back to play a slow phone.
class FakeVoiceRecorder implements VoiceRecorder {
  FakeVoiceRecorder({this.allowed = true, this.askedNow = false, this.length = const Duration(seconds: 4)});

  bool allowed;
  bool askedNow;
  Duration length;
  Completer<void>? starting;
  bool recording = false;
  int cancels = 0;

  @override
  Future<VoiceStart> start() async {
    if (!allowed) return VoiceStart.notAllowed;
    if (askedNow) {
      askedNow = false;
      return VoiceStart.justAllowed;
    }
    await starting?.future;
    recording = true;
    return VoiceStart.started;
  }

  @override
  Future<({String path, Duration length})?> stop() async {
    if (!recording) return null;
    recording = false;
    return (path: '/tmp/voice.m4a', length: length);
  }

  @override
  Future<void> cancel() async {
    recording = false;
    cancels++;
  }

  @override
  Future<void> dispose() async {}
}
