import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

final voiceRecorderProvider = Provider<VoiceRecorder>((ref) {
  final recorder = VoiceRecorder();
  ref.onDispose(recorder.dispose);
  return recorder;
});

/// Longest voice note; the database refuses longer ones.
const maxVoiceNoteLength = Duration(minutes: 5);

/// Records voice notes: AAC in an .m4a file, mono at 32 kbps (about 240 KB a minute), fine for speech on slow networks.
class VoiceRecorder {
  final _recorder = AudioRecorder();
  DateTime? _startedAt;

  /// Starts recording. Returns false if the person did not allow the microphone.
  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    final folder = await getTemporaryDirectory();
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 32000, sampleRate: 22050, numChannels: 1),
      path: '${folder.path}/voice-${DateTime.now().microsecondsSinceEpoch}.m4a',
    );
    _startedAt = DateTime.now();
    return true;
  }

  /// Stops and returns the recording and its length, or null if nothing was recorded.
  Future<({String path, Duration length})?> stop() async {
    final path = await _recorder.stop();
    final startedAt = _startedAt;
    _startedAt = null;
    if (path == null || startedAt == null) return null;
    return (path: path, length: DateTime.now().difference(startedAt));
  }

  /// Stops and throws the recording away.
  Future<void> cancel() async {
    _startedAt = null;
    await _recorder.cancel();
  }

  Future<void> dispose() => _recorder.dispose();
}
