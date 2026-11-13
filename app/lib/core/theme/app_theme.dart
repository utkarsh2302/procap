import 'package:flutter/material.dart';

/// Spacing steps, mirroring the web's Astryx `--spacing-N` tokens (N × 4 px).
abstract final class Spacing {
  static const double x1 = 4;
  static const double x2 = 8;
  static const double x3 = 12;
  static const double x4 = 16;
  static const double x6 = 24;
  static const double x8 = 32;
}

/// Corner radii, mirroring Astryx `--radius-*` tokens.
abstract final class Radii {
  static const double inner = 6;
  static const double element = 10;
  static const double container = 12;
}

final ThemeData lightTheme = _buildTheme(_lightPalette);
final ThemeData darkTheme = _buildTheme(_darkPalette);

/// Astryx neutral colour tokens for one mode.
class _Palette {
  const _Palette({
    required this.brightness,
    required this.body,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.onAccent,
    required this.border,
    required this.borderEmphasized,
    required this.error,
  });

  final Brightness brightness;
  final Color body;
  final Color surface;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color onAccent;
  final Color border;
  final Color borderEmphasized;
  final Color error;
}

const _lightPalette = _Palette(
  brightness: Brightness.light,
  body: Color(0xFFF1F1F1),
  surface: Color(0xFFFFFFFF),
  textPrimary: Color(0xFF000000),
  textSecondary: Color(0xFF474747),
  accent: Color(0xFF1B1B1B),
  onAccent: Color(0xFFFFFFFF),
  border: Color(0x14000000),
  borderEmphasized: Color(0xFFD4D4D4),
  error: Color(0xFFC0262C),
);

const _darkPalette = _Palette(
  brightness: Brightness.dark,
  body: Color(0xFF1B1B1B),
  surface: Color(0xFF262626),
  textPrimary: Color(0xFFFFFFFF),
  textSecondary: Color(0xFF9E9E9E),
  accent: Color(0xFFF1F1F1),
  onAccent: Color(0xFF111111),
  border: Color(0x1AFFFFFF),
  borderEmphasized: Color(0xFF525252),
  error: Color(0xFFFFAEA7),
);

ThemeData _buildTheme(_Palette palette) {
  final colorScheme = ColorScheme(
    brightness: palette.brightness,
    primary: palette.accent,
    onPrimary: palette.onAccent,
    secondary: palette.accent,
    onSecondary: palette.onAccent,
    error: palette.error,
    onError: palette.onAccent,
    surface: palette.surface,
    onSurface: palette.textPrimary,
    onSurfaceVariant: palette.textSecondary,
    surfaceContainerHighest: palette.body,
    outline: palette.borderEmphasized,
    outlineVariant: palette.border,
  );
  final textTheme = _textTheme(palette);

  return ThemeData(
    colorScheme: colorScheme,
    scaffoldBackgroundColor: palette.body,
    fontFamily: 'Figtree',
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: palette.surface,
      foregroundColor: palette.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: textTheme.titleLarge,
      shape: Border(bottom: BorderSide(color: palette.border)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.surface,
      indicatorColor: palette.body,
      // Icon plus a word on every tab, always: users must never guess what an icon means.
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? textTheme.labelMedium!.copyWith(color: palette.textPrimary, fontWeight: FontWeight.w700, fontVariations: _variations(FontWeight.w700))
            : textTheme.labelMedium!.copyWith(color: palette.textSecondary),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 26,
          color: states.contains(WidgetState.selected) ? palette.textPrimary : palette.textSecondary,
        ),
      ),
    ),
  );
}

/// Body text is 16, not Astryx's 14: easier to read on small phones (see docs/adr/0001).
TextTheme _textTheme(_Palette palette) {
  TextStyle style(double size, FontWeight weight, Color color) => TextStyle(
        fontFamily: 'Figtree',
        fontSize: size,
        height: 1.4,
        color: color,
        fontWeight: weight,
        fontVariations: _variations(weight),
      );

  return TextTheme(
    headlineSmall: style(24, FontWeight.w600, palette.textPrimary),
    titleLarge: style(20, FontWeight.w600, palette.textPrimary),
    titleMedium: style(18, FontWeight.w600, palette.textPrimary),
    bodyLarge: style(16, FontWeight.w400, palette.textPrimary),
    bodyMedium: style(16, FontWeight.w400, palette.textPrimary),
    bodySmall: style(14, FontWeight.w400, palette.textSecondary),
    labelLarge: style(16, FontWeight.w600, palette.textPrimary),
    labelMedium: style(14, FontWeight.w500, palette.textPrimary),
  );
}

/// Figtree is a variable font; this sets its weight axis so the requested weight renders exactly.
List<FontVariation> _variations(FontWeight weight) => [FontVariation.weight(weight.value.toDouble())];
