import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/auth/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The real Supabase auth client, with its event stream replaced by one the test drives.
class _ScriptedAuthClient extends GoTrueClient {
  _ScriptedAuthClient() : super(url: 'http://localhost', autoRefreshToken: false);

  final events = StreamController<AuthState>();

  @override
  Stream<AuthState> get onAuthStateChange => events.stream;
}

Session _sessionFor(String userId) => Session(
      accessToken: 'token',
      tokenType: 'bearer',
      user: User(id: userId, appMetadata: const {}, userMetadata: const {}, aud: 'authenticated', createdAt: '2026-11-14T00:00:00Z'),
    );

void main() {
  test('changes fires on sign-in and sign-out, not on hourly token refreshes', () async {
    final client = _ScriptedAuthClient();
    final changes = <void>[];
    final subscription = AuthService(client).changes.listen(changes.add);

    client.events
      ..add(AuthState(AuthChangeEvent.signedIn, _sessionFor('asha')))
      ..add(AuthState(AuthChangeEvent.tokenRefreshed, _sessionFor('asha')))
      ..add(AuthState(AuthChangeEvent.userUpdated, _sessionFor('asha')))
      ..add(AuthState(AuthChangeEvent.tokenRefreshed, _sessionFor('asha')))
      ..add(const AuthState(AuthChangeEvent.signedOut, null))
      ..add(AuthState(AuthChangeEvent.signedIn, _sessionFor('bilal')));
    await pumpEventQueue();

    expect(changes, hasLength(3), reason: 'Asha signs in, signs out, Bilal signs in');
    await subscription.cancel();
  });
}
