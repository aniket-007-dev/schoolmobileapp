import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

/// Three school-wide custom brand colors configured by the School Admin and returned by
/// `POST /auth/login` and `GET /auth/me` under `school.theme` for every school user
/// (School Admin, Teachers/Employees, and Students).
class SchoolThemeColors extends Equatable {
  const SchoolThemeColors({
    this.primaryHex = defaultPrimaryHex,
    this.secondaryHex = defaultSecondaryHex,
    this.surfaceHex = defaultSurfaceHex,
  });

  static const defaultPrimaryHex = '#0d9488';
  static const defaultSecondaryHex = '#0284c7';
  static const defaultSurfaceHex = '#0f766e';

  static const defaults = SchoolThemeColors();

  factory SchoolThemeColors.fromJson(Map<String, Object?>? json) {
    if (json == null || json.isEmpty) return defaults;
    return SchoolThemeColors(
      primaryHex: _validOrDefault(json['primaryColor'], defaultPrimaryHex),
      secondaryHex: _validOrDefault(json['secondaryColor'], defaultSecondaryHex),
      surfaceHex: _validOrDefault(json['surfaceColor'], defaultSurfaceHex),
    );
  }

  final String primaryHex;
  final String secondaryHex;
  final String surfaceHex;

  bool get isDefault =>
      primaryHex.toLowerCase() == defaultPrimaryHex &&
      secondaryHex.toLowerCase() == defaultSecondaryHex &&
      surfaceHex.toLowerCase() == defaultSurfaceHex;

  Color get primaryColor => _parseHex(primaryHex, const Color(0xFF0D9488));
  Color get secondaryColor => _parseHex(secondaryHex, const Color(0xFF0284C7));
  Color get surfaceColor => _parseHex(surfaceHex, const Color(0xFF0F766E));

  Map<String, Object?> toJson() => {
        'primaryColor': primaryHex.toLowerCase(),
        'secondaryColor': secondaryHex.toLowerCase(),
        'surfaceColor': surfaceHex.toLowerCase(),
      };

  static final RegExp _hexPattern = RegExp(r'^#[0-9a-fA-F]{6}$');

  static String _validOrDefault(Object? raw, String fallback) {
    final text = raw?.toString().trim() ?? '';
    return _hexPattern.hasMatch(text) ? text.toLowerCase() : fallback;
  }

  static Color _parseHex(String hex, Color fallback) {
    if (!_hexPattern.hasMatch(hex)) return fallback;
    final value = int.tryParse(hex.substring(1), radix: 16);
    if (value == null) return fallback;
    return Color(0xFF000000 | value);
  }

  @override
  List<Object?> get props => [primaryHex, secondaryHex, surfaceHex];
}

/// Resolved pastel & high-contrast theme extension derived from a school's 3 colors.
class SchoolThemePalette extends ThemeExtension<SchoolThemePalette> {
  const SchoolThemePalette({
    required this.primary,
    required this.secondary,
    required this.surfaceAccent,
    required this.softPrimaryBg,
    required this.softPrimaryFg,
    required this.softSecondaryBg,
    required this.softSecondaryFg,
    required this.softSurfaceBg,
    required this.softSurfaceFg,
  });

  factory SchoolThemePalette.fromSchool(
    SchoolThemeColors? schoolTheme, {
    required Brightness brightness,
  }) {
    final effective = schoolTheme ?? SchoolThemeColors.defaults;
    final isDark = brightness == Brightness.dark;
    final p = effective.primaryColor;
    final s = effective.secondaryColor;
    final sf = effective.surfaceColor;

    if (isDark) {
      return SchoolThemePalette(
        primary: Color.lerp(p, Colors.white, 0.28)!,
        secondary: Color.lerp(s, Colors.white, 0.28)!,
        surfaceAccent: Color.lerp(sf, Colors.white, 0.22)!,
        softPrimaryBg: Color.lerp(const Color(0xFF171A1F), p, 0.28)!,
        softPrimaryFg: Color.lerp(p, Colors.white, 0.72)!,
        softSecondaryBg: Color.lerp(const Color(0xFF171A1F), s, 0.28)!,
        softSecondaryFg: Color.lerp(s, Colors.white, 0.72)!,
        softSurfaceBg: Color.lerp(const Color(0xFF171A1F), sf, 0.26)!,
        softSurfaceFg: Color.lerp(sf, Colors.white, 0.70)!,
      );
    }

    return SchoolThemePalette(
      primary: Color.lerp(p, Colors.black, 0.14)!,
      secondary: Color.lerp(s, Colors.black, 0.14)!,
      surfaceAccent: Color.lerp(sf, Colors.black, 0.14)!,
      softPrimaryBg: Color.lerp(Colors.white, p, 0.14)!,
      softPrimaryFg: _readableInk(p),
      softSecondaryBg: Color.lerp(Colors.white, s, 0.14)!,
      softSecondaryFg: _readableInk(s),
      softSurfaceBg: Color.lerp(Colors.white, sf, 0.14)!,
      softSurfaceFg: _readableInk(sf),
    );
  }

  final Color primary;
  final Color secondary;
  final Color surfaceAccent;
  final Color softPrimaryBg;
  final Color softPrimaryFg;
  final Color softSecondaryBg;
  final Color softSecondaryFg;
  final Color softSurfaceBg;
  final Color softSurfaceFg;

  static Color _readableInk(Color color) {
    final darkened = Color.lerp(color, Colors.black, 0.36)!;
    return darkened.computeLuminance() < 0.26 ? darkened : Color.lerp(color, Colors.black, 0.55)!;
  }

  @override
  SchoolThemePalette copyWith({
    Color? primary,
    Color? secondary,
    Color? surfaceAccent,
    Color? softPrimaryBg,
    Color? softPrimaryFg,
    Color? softSecondaryBg,
    Color? softSecondaryFg,
    Color? softSurfaceBg,
    Color? softSurfaceFg,
  }) {
    return SchoolThemePalette(
      primary: primary ?? this.primary,
      secondary: secondary ?? this.secondary,
      surfaceAccent: surfaceAccent ?? this.surfaceAccent,
      softPrimaryBg: softPrimaryBg ?? this.softPrimaryBg,
      softPrimaryFg: softPrimaryFg ?? this.softPrimaryFg,
      softSecondaryBg: softSecondaryBg ?? this.softSecondaryBg,
      softSecondaryFg: softSecondaryFg ?? this.softSecondaryFg,
      softSurfaceBg: softSurfaceBg ?? this.softSurfaceBg,
      softSurfaceFg: softSurfaceFg ?? this.softSurfaceFg,
    );
  }

  @override
  SchoolThemePalette lerp(covariant ThemeExtension<SchoolThemePalette>? other, double t) {
    if (other is! SchoolThemePalette) return this;
    return SchoolThemePalette(
      primary: Color.lerp(primary, other.primary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      surfaceAccent: Color.lerp(surfaceAccent, other.surfaceAccent, t)!,
      softPrimaryBg: Color.lerp(softPrimaryBg, other.softPrimaryBg, t)!,
      softPrimaryFg: Color.lerp(softPrimaryFg, other.softPrimaryFg, t)!,
      softSecondaryBg: Color.lerp(softSecondaryBg, other.softSecondaryBg, t)!,
      softSecondaryFg: Color.lerp(softSecondaryFg, other.softSecondaryFg, t)!,
      softSurfaceBg: Color.lerp(softSurfaceBg, other.softSurfaceBg, t)!,
      softSurfaceFg: Color.lerp(softSurfaceFg, other.softSurfaceFg, t)!,
    );
  }
}
