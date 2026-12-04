import 'package:flutter/material.dart';

enum ChronoThemeId { aurora, glass, neon, minimal, nature, pastel, darkPro, classic }

class ChronoThemeSpec {
  const ChronoThemeSpec({
    required this.id,
    required this.name,
    required this.brightness,
    required this.canvas,
    required this.surface,
    required this.accent,
    required this.textPrimary,
    required this.border,
  });

  final ChronoThemeId id;
  final String name;
  final Brightness brightness;
  final Color canvas;
  final Color surface;
  final Color accent;
  final Color textPrimary;
  final Color border;

  ThemeData toThemeData({double fontScale = 1.0}) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
      surface: surface,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      cardColor: surface,
      textTheme: ThemeData(brightness: brightness).textTheme.apply(
            bodyColor: textPrimary,
            displayColor: textPrimary,
            fontSizeFactor: fontScale,
          ),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: textPrimary,
        elevation: 0,
      ),
    );
  }
}

class ChronoThemes {
  static const List<ChronoThemeSpec> catalog = [
    ChronoThemeSpec(
      id: ChronoThemeId.aurora,
      name: 'Aurora',
      brightness: Brightness.dark,
      canvas: Color(0xFF0B1120),
      surface: Color(0xFF131C31),
      accent: Color(0xFF2DD4BF),
      textPrimary: Color(0xFFF1F5F9),
      border: Color(0xFF233252),
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.glass,
      name: 'Glass',
      brightness: Brightness.dark,
      canvas: Color(0xFF0F172A),
      surface: Color(0xFF1E293B),
      accent: Color(0xFF38BDF8),
      textPrimary: Color(0xFFF8FAFC),
      border: Color(0xFF334155),
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.neon,
      name: 'Neon',
      brightness: Brightness.dark,
      canvas: Color(0xFF090428),
      surface: Color(0xFF150B3B),
      accent: Color(0xFFE11D8F),
      textPrimary: Color(0xFFF8FAFC),
      border: Color(0xFF3B1A7A),
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.minimal,
      name: 'Minimal',
      brightness: Brightness.light,
      canvas: Color(0xFFFAFAFA),
      surface: Color(0xFFFFFFFF),
      accent: Color(0xFF0F172A),
      textPrimary: Color(0xFF0F172A),
      border: Color(0xFFE2E8F0),
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.nature,
      name: 'Nature',
      brightness: Brightness.light,
      canvas: Color(0xFFF6F7F2),
      surface: Color(0xFFFFFFFF),
      accent: Color(0xFF15803D),
      textPrimary: Color(0xFF14281D),
      border: Color(0xFFD6E2D5),
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.pastel,
      name: 'Pastel',
      brightness: Brightness.light,
      canvas: Color(0xFFF8F7FF),
      surface: Color(0xFFFFFFFF),
      accent: Color(0xFF7C3AED),
      textPrimary: Color(0xFF1E1B4B),
      border: Color(0xFFE4DDFC),
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.darkPro,
      name: 'Dark Pro',
      brightness: Brightness.dark,
      canvas: Color(0xFF121212),
      surface: Color(0xFF1E1E1E),
      accent: Color(0xFF3B82F6),
      textPrimary: Color(0xFFF3F4F6),
      border: Color(0xFF2E2E2E),
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.classic,
      name: 'Classic',
      brightness: Brightness.light,
      canvas: Color(0xFFFFFFFF),
      surface: Color(0xFFF8FAFC),
      accent: Color(0xFFDC2626),
      textPrimary: Color(0xFF1E293B),
      border: Color(0xFFCBD5E1),
    ),
  ];

  static ChronoThemeSpec byId(ChronoThemeId id) =>
      catalog.firstWhere((t) => t.id == id, orElse: () => catalog.first);
}
