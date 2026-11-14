import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/random_uuid.dart';
import 'package:procap/features/consent/consent_kind.dart';
import 'package:procap/features/consent/consent_repository.dart';
import 'package:procap/features/profile/city.dart';
import 'package:procap/features/profile/profile_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A signed-in test person with a profile, and their own client.
typedef TestPerson = ({String id, SupabaseClient client});

final _environment = Platform.environment;
final _apiUrl = _environment['API_URL'] ?? 'http://127.0.0.1:57321';

/// The service-role client, for checking what the database holds and for creating and deleting test people.
final admin = SupabaseClient(_apiUrl, _environment['SERVICE_ROLE_KEY'] ?? '');

final _run = Random.secure().nextInt(1 << 32).toRadixString(16);
/// Creates a person who has finished setup (device, consent, profile) and signs them in. Deleted after the test.
Future<TestPerson> signUp(String name) async {
  final email = 'api-${name.toLowerCase()}-$_run@example.test';
  const password = 'api-test-password';
  final user = (await admin.auth.admin.createUser(AdminUserAttributes(email: email, password: password, emailConfirm: true))).user!;
  final client = SupabaseClient(
    _apiUrl,
    _environment['ANON_KEY'] ?? '',
    authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
  );
  await client.auth.signInWithPassword(email: email, password: password);
  // DeviceRepository.register keeps its id in secure storage, which plain Dart tests do not have.
  await client.rpc<void>('register_device', params: {'device_id': randomUuid(), 'platform': 'android'});
  await ConsentRepository(client).record({ConsentKind.core: true, ConsentKind.personalisedFeed: true});
  await ProfileRepository(client).createProfile(
    user.id,
    NewProfile(fullName: name, city: City.jaipur, preferredLanguage: 'en', confirmedAdult: true),
  );
  addTearDown(() async {
    await client.dispose();
    await admin.auth.admin.deleteUser(user.id);
  });
  return (id: user.id, client: client);
}
