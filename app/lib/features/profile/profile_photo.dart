import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'profile_providers.dart';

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
