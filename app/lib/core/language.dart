import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'preferences.dart';

/// The languages ProCap is offered in. The code is also what profiles.preferred_language stores.
enum AppLanguage {
  english('en', 'English'),
  hindi('hi', 'हिन्दी');

  const AppLanguage(this.code, this.nativeName);

  final String code;

  /// The language's name written in that language, so people can find their own.
  final String nativeName;

  Locale get locale => Locale(code);
}

final languageProvider = NotifierProvider<LanguageController, AppLanguage?>(LanguageController.new);

/// The language chosen on the first screen; null until the person chooses. Kept on the device.
class LanguageController extends Notifier<AppLanguage?> {
  static const _storageKey = 'language';

  @override
  AppLanguage? build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_storageKey);
    return AppLanguage.values.where((language) => language.code == saved).firstOrNull;
  }

  /// Applies the choice at once; throws if it could not be saved for next time.
  Future<void> choose(AppLanguage language) async {
    state = language;
    final saved = await ref.read(sharedPreferencesProvider).setString(_storageKey, language.code);
    if (!saved) throw StateError('Could not save the language choice "${language.code}" on this device');
  }
}
