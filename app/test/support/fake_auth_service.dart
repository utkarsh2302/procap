import 'dart:async';

import 'package:procap/features/auth/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Stands in for Supabase Auth in widget tests. [correctCode] signs in; anything else is a wrong code.
class FakeAuthService implements AuthService {
  FakeAuthService({this.isSignedIn = false});

  static const correctCode = '123456';
  static const userId = 'a0000000-0000-0000-0000-000000000001';

  final _changes = StreamController<String?>.broadcast();

  /// Numbers a code was sent to, in order.
  final List<String> codesSentTo = [];

  /// When set, the next sendCode call fails with this error.
  Object? sendCodeError;

  @override
  bool isSignedIn;

  @override
  String? get currentUserId => isSignedIn ? userId : null;

  @override
  Stream<String?> get changes => _changes.stream;

  @override
  Future<void> sendCode(String phoneE164) async {
    final error = sendCodeError;
    if (error != null) {
      sendCodeError = null;
      throw error;
    }
    codesSentTo.add(phoneE164);
  }

  @override
  Future<void> verifyCode({required String phoneE164, required String code}) async {
    if (code != correctCode) throw const AuthApiException('Token has expired or is invalid', code: 'otp_expired');
    isSignedIn = true;
    _changes.add(userId);
  }

  @override
  Future<void> signOut() async {
    isSignedIn = false;
    _changes.add(null);
  }
}
