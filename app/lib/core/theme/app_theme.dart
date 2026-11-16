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

/// Astryx neutral colour tokens for one mode, with ProCap's saffron as the accent.
class _Palette {
  const _Palette({
    required this.brightness,
    required this.body,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.border,
    required this.borderEmphasized,
    required this.controlBorder,
    required this.error,
  });

  final Brightness brightness;
  final Color body;
  final Color surface;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color onAccent;

  /// A light wash of the accent behind the selected tab.
  final Color accentSoft;
  final Color border;
  final Color borderEmphasized;

  /// Edges of controls people must find (text fields, switches): at least 3:1 against the page (WCAG 1.4.11).
  final Color controlBorder;
  final Color error;
}

const _lightPalette = _Palette(
  brightness: Brightness.light,
  body: Color(0xFFF1F1F1),
  surface: Color(0xFFFFFFFF),
  textPrimary: Color(0xFF000000),
  textSecondary: Color(0xFF474747),
  // Deep saffron: white text on it, and it on the page, both stay above 4.5:1.
  accent: Color(0xFFA84E05),
  onAccent: Color(0xFFFFFFFF),
  accentSoft: Color(0xFFFDEBD3),
  border: Color(0x14000000),
  borderEmphasized: Color(0xFFD4D4D4),
  controlBorder: Color(0xFF6A6A6A),
  error: Color(0xFFC0262C),
);

const _darkPalette = _Palette(
  brightness: Brightness.dark,
  body: Color(0xFF1B1B1B),
  surface: Color(0xFF262626),
  textPrimary: Color(0xFFFFFFFF),
  textSecondary: Color(0xFF9E9E9E),
  accent: Color(0xFFF5B342),
  onAccent: Color(0xFF111111),
  accentSoft: Color(0xFF4A3510),
  border: Color(0x1AFFFFFF),
  borderEmphasized: Color(0xFF525252),
  controlBorder: Color(0xFF9E9E9E),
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
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.x4, vertical: Spacing.x4),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.element), borderSide: BorderSide(color: palette.controlBorder)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.element), borderSide: BorderSide(color: palette.controlBorder)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.element), borderSide: BorderSide(color: palette.accent, width: 2)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.element), borderSide: BorderSide(color: palette.error)),
      labelStyle: textTheme.bodyLarge?.copyWith(color: palette.textSecondary),
      errorStyle: textTheme.bodySmall?.copyWith(color: palette.error),
    ),
    // The one main action on a screen: large and full width (PRD UI rule 5).
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        textStyle: textTheme.labelLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.element)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: palette.textPrimary,
        textStyle: textTheme.labelLarge,
      ),
    ),
    // An off switch must be as easy to see as an on one.
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? palette.onAccent : palette.controlBorder,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? palette.accent : palette.surface,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? palette.accent : palette.controlBorder,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.surface,
      indicatorColor: palette.accentSoft,
      // Icon plus a word on every tab, always: users must never guess what an icon means.
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? textTheme.labelMedium!.copyWith(color: palette.accent, fontWeight: FontWeight.w700, fontVariations: _variations(FontWeight.w700))
            : textTheme.labelMedium!.copyWith(color: palette.textSecondary),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 26,
          color: states.contains(WidgetState.selected) ? palette.accent : palette.textSecondary,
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
