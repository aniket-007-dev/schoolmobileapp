import 'package:flutter/material.dart';
import 'package:school_erp_app/core/theme/school_theme.dart';

/// Unified design tokens combining the warm cream + pastel card aesthetic with each school's
/// configured 3-color theme (`primaryColor`, `secondaryColor`, `surfaceColor`).
abstract final class AppTheme {
  static const _warmCream = Color(0xFFFAF7F2);
  static const _softBeige = Color(0xFFF3EEE5);
  static const _hairline = Color(0xFFE7E0D3);
  static const _charcoal = Color(0xFF181A1F);

  static ThemeData get light => lightFor(null);
  static ThemeData get dark => darkFor(null);

  static ThemeData lightFor(SchoolThemeColors? schoolTheme) =>
      _build(Brightness.light, schoolTheme: schoolTheme);

  static ThemeData darkFor(SchoolThemeColors? schoolTheme) =>
      _build(Brightness.dark, schoolTheme: schoolTheme);

  static ThemeData _build(Brightness brightness, {SchoolThemeColors? schoolTheme}) {
    final isLight = brightness == Brightness.light;
    final effectiveSchool = schoolTheme ?? SchoolThemeColors.defaults;
    final palette = SchoolThemePalette.fromSchool(effectiveSchool, brightness: brightness);
    final isCustom = !effectiveSchool.isDefault;

    final seedColor = effectiveSchool.primaryColor;
    final base = ColorScheme.fromSeed(seedColor: seedColor, brightness: brightness);

    final lightCanvas = isCustom
        ? Color.lerp(_warmCream, effectiveSchool.surfaceColor, 0.045)!
        : _warmCream;
    final lightFieldFill = isCustom
        ? Color.lerp(_softBeige, effectiveSchool.surfaceColor, 0.05)!
        : _softBeige;
    final lightOutline = isCustom
        ? Color.lerp(_hairline, effectiveSchool.surfaceColor, 0.14)!
        : _hairline;

    final scheme = isLight
        ? base.copyWith(
            primary: palette.primary,
            onPrimary: _onColor(palette.primary),
            primaryContainer: palette.softPrimaryBg,
            onPrimaryContainer: palette.softPrimaryFg,
            secondary: palette.secondary,
            onSecondary: _onColor(palette.secondary),
            secondaryContainer: palette.softSecondaryBg,
            onSecondaryContainer: palette.softSecondaryFg,
            tertiary: palette.surfaceAccent,
            tertiaryContainer: palette.softSurfaceBg,
            onTertiaryContainer: palette.softSurfaceFg,
            surface: Colors.white,
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFFDFBF7),
            surfaceContainer: lightCanvas,
            surfaceContainerHigh: lightFieldFill,
            outlineVariant: lightOutline,
          )
        : base.copyWith(
            primary: palette.primary,
            primaryContainer: palette.softPrimaryBg,
            onPrimaryContainer: palette.softPrimaryFg,
            secondary: palette.secondary,
            secondaryContainer: palette.softSecondaryBg,
            onSecondaryContainer: palette.softSecondaryFg,
            tertiaryContainer: palette.softSurfaceBg,
            onTertiaryContainer: palette.softSurfaceFg,
          );

    final cardBorderColor =
        isLight ? lightOutline : scheme.outlineVariant.withValues(alpha: 0.45);
    final buttonBg = isCustom
        ? palette.primary
        : (isLight ? _charcoal : Colors.white);
    final buttonFg = _onColor(buttonBg);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: [palette],
      scaffoldBackgroundColor: isLight ? lightCanvas : Color.lerp(base.surface, effectiveSchool.surfaceColor, 0.06),
      appBarTheme: AppBarTheme(
        backgroundColor: isLight ? lightCanvas : Color.lerp(base.surface, effectiveSchool.surfaceColor, 0.06),
        foregroundColor: isLight ? _charcoal : scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: TextStyle(
          color: isLight ? _charcoal : scheme.onSurface,
          fontSize: 19,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: isLight ? Colors.white : scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: cardBorderColor),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight ? lightFieldFill : scheme.surfaceContainerHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isLight ? Colors.white : scheme.surfaceContainerLow,
        selectedColor: palette.softPrimaryBg,
        secondarySelectedColor: palette.softPrimaryBg,
        side: BorderSide(color: cardBorderColor),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: TextStyle(
          color: isLight ? _charcoal : scheme.onSurface,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: TextStyle(
          color: palette.softPrimaryFg,
          fontWeight: FontWeight.w700,
        ),
        checkmarkColor: palette.softPrimaryFg,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: buttonBg,
          foregroundColor: buttonFg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: isCustom ? palette.primary : (isLight ? _charcoal : scheme.onSurface),
          side: BorderSide(color: cardBorderColor),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: buttonBg,
        foregroundColor: buttonFg,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isLight ? lightCanvas : scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isLight ? Colors.white : scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      dividerTheme: DividerThemeData(color: cardBorderColor, thickness: 1),
    );
  }

  static Color _onColor(Color bg) =>
      ThemeData.estimateBrightnessForColor(bg) == Brightness.dark ? Colors.white : _charcoal;
}
