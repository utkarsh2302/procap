import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/preferences.dart';
import '../auth/auth_service.dart';
import 'profile_repository.dart';

enum ProfileStatus { signedOut, missing, complete }

final profileStatusProvider = AsyncNotifierProvider<ProfileStatusController, ProfileStatus>(ProfileStatusController.new);

/// Whether the signed-in person has finished onboarding. The router uses it to choose the first screen.
/// Once a profile is known to exist, that is remembered on the device, so later starts open instantly.
class ProfileStatusController extends AsyncNotifier<ProfileStatus> {
  static const _completeForUserKey = 'profile_complete_for_user';

  @override
  FutureOr<ProfileStatus> build() {
    ref.watch(authChangesProvider);
    final userId = ref.watch(authServiceProvider).currentUserId;
    if (userId == null) return ProfileStatus.signedOut;
    if (ref.read(sharedPreferencesProvider).getString(_completeForUserKey) == userId) return ProfileStatus.complete;
    return _fetch(userId);
  }

  Future<ProfileStatus> _fetch(String userId) async {
    final exists = await ref.read(profileRepositoryProvider).hasProfile(userId);
    if (!exists) return ProfileStatus.missing;
    await _remember(userId);
    return ProfileStatus.complete;
  }

  /// Called once onboarding has saved the profile.
  Future<void> markComplete() async {
    final userId = ref.read(authServiceProvider).currentUserId;
    if (userId == null) return;
    await _remember(userId);
    state = const AsyncData(ProfileStatus.complete);
  }

  Future<void> _remember(String userId) => ref.read(sharedPreferencesProvider).setString(_completeForUserKey, userId);
}
