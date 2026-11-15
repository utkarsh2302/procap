import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/friendly_error_message.dart';
import 'package:procap/l10n/app_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  test('a person whose account was closed for breaking the rules is told so when they try to sign in', () {
    final error = AuthApiException('User is banned', statusCode: '403', code: 'user_banned');
    expect(friendlyErrorMessage(error, l10n), l10n.errorAccountClosed);
    expect(l10n.errorAccountClosed, contains('broke the ProCap rules'));
  });

  test('sign-in errors say what to do next', () {
    expect(friendlyErrorMessage(AuthApiException('expired', code: 'otp_expired'), l10n), l10n.errorWrongCode);
    expect(friendlyErrorMessage(AuthApiException('slow down', code: 'over_sms_send_rate_limit'), l10n), l10n.errorTooManyTries);
  });
}
