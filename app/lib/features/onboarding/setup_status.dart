import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/preferences.dart';
import '../auth/auth_service.dart';
import '../consent/consent_kind.dart';
import '../consent/consent_repository.dart';
import '../profile/profile_repository.dart';

/// Which first-run step a signed-in person is on. Consent comes before the profile:
/// no profile data is stored until the person agrees to the core notice (DPDP).
enum SetupStatus { signedOut, needsConsent, needsProfile, complete }

final setupStatusProvider = AsyncNotifierProvider<SetupStatusController, SetupStatus>(SetupStatusController.new);

/// Works out [SetupStatus] for the router. Once setup is known to be complete, that is remembered on the device,
/// so later starts open Home at once without waiting for the network.
class SetupStatusController extends AsyncNotifier<SetupStatus> {
  static const _completeForUserKey = 'setup_complete_for_user';

  @override
  FutureOr<SetupStatus> build() {
    ref.watch(authChangesProvider);
    final userId = ref.watch(authServiceProvider).currentUserId;
    if (userId == null) return SetupStatus.signedOut;
    if (ref.read(sharedPreferencesProvider).getString(_completeForUserKey) == userId) return SetupStatus.complete;
    return _fetch(userId);
  }

  Future<SetupStatus> _fetch(String userId) async {
    final choices = await ref.read(consentRepositoryProvider).currentChoices();
    if (choices[ConsentKind.core] != true) return SetupStatus.needsConsent;
    if (!await ref.read(profileRepositoryProvider).hasProfile(userId)) return SetupStatus.needsProfile;
    await _remember(userId);
    return SetupStatus.complete;
  }

  /// Called once the consent screen has saved the person's choices.
  void markConsentGiven() => state = const AsyncData(SetupStatus.needsProfile);

  /// Called once onboarding has saved the profile.
  Future<void> markComplete() async {
    final userId = ref.read(authServiceProvider).currentUserId;
    if (userId == null) return;
    await _remember(userId);
    state = const AsyncData(SetupStatus.complete);
  }

  Future<void> _remember(String userId) => ref.read(sharedPreferencesProvider).setString(_completeForUserKey, userId);
}
