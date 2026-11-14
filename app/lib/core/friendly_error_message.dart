import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_localizations.dart';

/// A short, friendly message for a failed network or sign-in step, telling the person what to do next.
String friendlyErrorMessage(Object error, AppLocalizations l10n) {
  if (error is SocketException || error is AuthRetryableFetchException) return l10n.errorNoInternet;
  if (error is AuthException) {
    return switch (error.code) {
      'otp_expired' || 'invalid_credentials' => l10n.errorWrongCode,
      'over_sms_send_rate_limit' || 'over_request_rate_limit' => l10n.errorTooManyTries,
      _ => l10n.errorGeneric,
    };
  }
  // Raised by the database's posting limits (private.enforce_rate_limit).
  if (error is PostgrestException && error.message == 'rate_limited') return l10n.errorPostingTooFast;
  return l10n.errorGeneric;
}
