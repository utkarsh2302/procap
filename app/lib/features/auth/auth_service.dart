import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService(Supabase.instance.client.auth));

/// Emits on every sign-in and sign-out; watch it to react to either.
final authChangesProvider = StreamProvider<String?>((ref) => ref.watch(authServiceProvider).changes);

/// Phone and OTP sign-in. Screens and tests use this, never the Supabase SDK directly.
class AuthService {
  AuthService(this._auth);

  final GoTrueClient _auth;

  bool get isSignedIn => _auth.currentSession != null;

  /// The signed-in person's id, or null when signed out.
  String? get currentUserId => _auth.currentUser?.id;

  /// The signed-in person's id (null when signed out) each time it changes, not on hourly token refreshes, which would
  /// otherwise restart setup checks and reload screens. It carries the id, not just "something changed": Riverpod
  /// drops an update equal to the last one, so the empty signed-out start and a sign-in must differ.
  Stream<String?> get changes => _auth.onAuthStateChange.map((state) => state.session?.user.id).distinct();

  /// Sends a 6-digit code by SMS to [phoneE164], for example +919876543210.
  Future<void> sendCode(String phoneE164) => _auth.signInWithOtp(phone: phoneE164);

  Future<void> verifyCode({required String phoneE164, required String code}) =>
      _auth.verifyOTP(phone: phoneE164, token: code, type: OtpType.sms);

  Future<void> signOut() => _auth.signOut();
}
