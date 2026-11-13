// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'ProCap';

  @override
  String get tabHome => 'Home';

  @override
  String get tabLearn => 'Learn';

  @override
  String get tabPlay => 'Play';

  @override
  String get tabChat => 'Chat';

  @override
  String get tabProfile => 'Profile';

  @override
  String get comingSoon => 'Coming soon';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'Phone setting';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get loginTitle => 'Enter your mobile number';

  @override
  String get loginSubtitle => 'We will send a 6-digit code by SMS.';

  @override
  String get phoneLabel => 'Mobile number';

  @override
  String get getCode => 'Get code';

  @override
  String get codeTitle => 'Enter the code';

  @override
  String codeSentTo(String phone) {
    return 'Sent by SMS to $phone';
  }

  @override
  String get codeLabel => '6-digit code';

  @override
  String get continueButton => 'Continue';

  @override
  String get changeNumber => 'Change number';

  @override
  String get resendCode => 'Send the code again';

  @override
  String resendIn(int seconds) {
    return 'Send again in $seconds seconds';
  }

  @override
  String get codeSentAgain => 'New code sent';

  @override
  String get errorWrongCode =>
      'That code is not right. Check the SMS and try again.';

  @override
  String get errorTooManyTries =>
      'Too many tries. Please wait a few minutes and try again.';

  @override
  String get errorNoInternet =>
      'No internet. Check your connection and try again.';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get signOut => 'Sign out';
}
