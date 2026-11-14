import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart';

/// [photo] re-encoded as JPEG with its shorter side at most [maxSide] (never enlarged), and its size. Re-encoding also
/// drops the photo's hidden details (EXIF), such as where it was taken.
Future<({Uint8List bytes, int width, int height})> compressPhoto(Uint8List photo, {required int maxSide, required int quality}) async {
  final bytes = await FlutterImageCompress.compressWithList(photo, minWidth: maxSide, minHeight: maxSide, quality: quality);
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final descriptor = await ui.ImageDescriptor.encoded(buffer);
  final size = (bytes: bytes, width: descriptor.width, height: descriptor.height);
  descriptor.dispose();
  buffer.dispose();
  return size;
}
