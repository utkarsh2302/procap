import 'package:procap/features/invites/invite_repository.dart';

/// Counts how often onboarding asked to record the invite, for tests.
class FakeInviteRepository implements InviteRepository {
  int recordCalls = 0;

  @override
  Future<void> recordFromInstall() async => recordCalls++;
}
