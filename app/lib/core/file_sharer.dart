import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

final fileSharerProvider = Provider<FileSharer>((ref) => FileSharer());

/// Hands a file to the phone's share sheet (WhatsApp, Instagram, Files, email…), with an optional message.
class FileSharer {
  Future<void> share({required Uint8List bytes, required String fileName, required String mimeType, String? text}) async {
    final folder = await getTemporaryDirectory();
    final file = File('${folder.path}/$fileName');
    await file.writeAsBytes(bytes);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: mimeType)], text: text));
  }
}
