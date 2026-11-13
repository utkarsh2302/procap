import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../l10n/app_localizations.dart';
import 'profile_providers.dart';
import 'profile_repository.dart';

/// A round profile photo: a newly picked [localPhoto], else the saved [photoPath], else a person icon.
class ProfileAvatar extends ConsumerWidget {
  const ProfileAvatar({super.key, this.photoPath, this.localPhoto, this.radius = 48});

  final String? photoPath;
  final Uint8List? localPhoto;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final local = localPhoto;
    final path = photoPath;
    final url = path == null ? null : ref.watch(photoUrlProvider(path)).value;
    final ImageProvider? image = local != null ? MemoryImage(local) : (url != null ? NetworkImage(url) : null);
    return DecoratedBox(
      decoration: ShapeDecoration(shape: CircleBorder(side: BorderSide(color: colorScheme.outline))),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: colorScheme.surface,
        foregroundImage: image,
        child: Icon(Icons.person, size: radius, color: colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// Lets the person take or choose a photo. Returns null if they cancel.
/// Throws [UnsupportedPhotoException] if the photo is not JPEG, PNG or WebP.
Future<Uint8List?> pickProfilePhoto(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(l10n.takePhoto),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(l10n.choosePhoto),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  // 512 px is plenty for a profile photo and keeps uploads small on slow networks.
  final picked = await ImagePicker().pickImage(source: source, maxWidth: 512, maxHeight: 512, imageQuality: 80);
  if (picked == null) return null;
  final bytes = await picked.readAsBytes();
  if (photoContentType(bytes) == null) throw const UnsupportedPhotoException();
  return bytes;
}
