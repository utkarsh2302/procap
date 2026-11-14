import 'dart:typed_data';

import 'package:procap/core/file_sharer.dart';

/// Keeps what would go to the share sheet, for tests.
class FakeFileSharer implements FileSharer {
  final List<({Uint8List bytes, String fileName, String mimeType, String? text})> shared = [];

  @override
  Future<void> share({required Uint8List bytes, required String fileName, required String mimeType, String? text}) async =>
      shared.add((bytes: bytes, fileName: fileName, mimeType: mimeType, text: text));
}
