import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_service.dart';
import 'profile.dart';
import 'profile_repository.dart';

/// The signed-in person's own profile.
final myProfileProvider = FutureProvider<Profile?>((ref) {
  ref.watch(authChangesProvider);
  final userId = ref.watch(authServiceProvider).currentUserId;
  return userId == null ? null : ref.watch(profileRepositoryProvider).fetchProfile(userId);
});

/// Someone else's profile, by id.
final personProfileProvider = FutureProvider.autoDispose.family<Profile?, String>(
  (ref, userId) => ref.watch(profileRepositoryProvider).fetchProfile(userId),
);

/// A link to show a profile photo, shared by every screen so the photo is downloaded once.
/// Links expire, so a fresh one is fetched shortly before that.
final photoUrlProvider = FutureProvider.family<String, String>((ref, photoPath) async {
  final url = await ref.watch(profileRepositoryProvider).photoUrl(photoPath);
  final refresh = Timer(photoLinkLifetime - const Duration(minutes: 5), ref.invalidateSelf);
  ref.onDispose(refresh.cancel);
  return url;
});
