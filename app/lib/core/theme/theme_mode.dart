import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../preferences.dart';

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

/// Light, dark, or the phone's setting (the default). The choice is kept on the device.
class ThemeModeController extends Notifier<ThemeMode> {
  static const _storageKey = 'theme_mode';

  @override
  ThemeMode build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_storageKey);
    return ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system;
  }

  /// Applies the choice at once; throws if it could not be saved for next time.
  Future<void> select(ThemeMode mode) async {
    state = mode;
    final saved = await ref.read(sharedPreferencesProvider).setString(_storageKey, mode.name);
    if (!saved) throw StateError('Could not save the theme choice "${mode.name}" on this device');
  }
}
