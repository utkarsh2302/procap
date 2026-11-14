import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

/// A real 1×1 PNG, so it passes the app's type check and can be drawn on screen.
final samplePhoto = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// Replaces the phone's camera and gallery in widget tests: "picks" [photo] and records what was asked for.
class FakeImagePicker extends ImagePickerPlatform {
  FakeImagePicker({required this.photo});

  Uint8List photo;
  ImageSource? lastSource;
  ImagePickerOptions? lastOptions;

  /// How many photos choosing from the gallery returns, when several may be chosen.
  int galleryCount = 1;
  MultiImagePickerOptions? lastMultiOptions;

  @override
  Future<List<XFile>> getMultiImageWithOptions({MultiImagePickerOptions options = const MultiImagePickerOptions()}) async {
    lastSource = ImageSource.gallery;
    lastMultiOptions = options;
    return [for (var i = 0; i < galleryCount; i++) XFile.fromData(photo)];
  }

  @override
  Future<XFile?> getImageFromSource({required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async {
    lastSource = source;
    lastOptions = options;
    return XFile.fromData(photo);
  }
}
