import 'dart:math' as math;
import 'package:flutter/material.dart';

enum ChronoThemeId { aurora, glass, neon, minimal, nature, pastel, darkPro, classic }

class ChronoThemeSpec {
  const ChronoThemeSpec({
    required this.id,
    required this.name,
    required this.tagline,
    required this.brightness,
    required this.canvas,
    required this.surface,
    required this.backgroundGradient,
    required this.accent,
    required this.secondaryAccent,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    this.useGlassBlur = false,
    this.blurSigma = 0.0,
    this.surfaceOpacity = 0.96,
    this.cardRadius = 14.0,
  });

  final ChronoThemeId id;
  final String name;
  final String tagline;
  final Brightness brightness;
  final Color canvas;
  final Color surface;
  final List<Color> backgroundGradient;
  final Color accent;
  final Color secondaryAccent;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;
  final bool useGlassBlur;
  final double blurSigma;
  final double surfaceOpacity;
  final double cardRadius;

  bool get isDark => brightness == Brightness.dark;

  Color get onAccent =>
      ChronoThemes.contrastRatio(Colors.white, accent) >=
              ChronoThemes.contrastRatio(const Color(0xFF090D16), accent)
          ? Colors.white
          : const Color(0xFF090D16);

  ThemeData toThemeData({double fontScale = 1.0}) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
      surface: surface,
      primary: accent,
      onPrimary: onAccent,
      secondary: secondaryAccent,
      onSurface: textPrimary,
      outline: border,
    );

    final basePalette = brightness == Brightness.dark
        ? Typography.material2021().white
        : Typography.material2021().black;
    final localizedBase = Typography.material2021().englishLike.merge(basePalette);
    final baseText = localizedBase.apply(
      bodyColor: textPrimary,
      displayColor: textPrimary,
      fontSizeFactor: fontScale,
    );

    final tabularText = baseText.copyWith(
      bodyMedium: baseText.bodyMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      bodySmall: baseText.bodySmall?.copyWith(
        color: textSecondary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      titleMedium: baseText.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      labelLarge: baseText.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: canvas,
      cardColor: surface.withValues(alpha: surfaceOpacity),
      dividerColor: border.withValues(alpha: 0.7),
      textTheme: tabularText,
      cardTheme: CardThemeData(
        color: surface.withValues(alpha: surfaceOpacity),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: border.withValues(alpha: isDark ? 0.75 : 0.9), width: 1),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface.withValues(alpha: isDark ? 0.85 : 0.95),
        selectedColor: accent.withValues(alpha: isDark ? 0.28 : 0.16),
        side: BorderSide(color: border.withValues(alpha: 0.8)),
        labelStyle: TextStyle(color: textPrimary, fontSize: 12.5 * fontScale),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface.withValues(alpha: isDark ? 0.65 : 0.88),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: border.withValues(alpha: 0.8)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: accent, width: 1.6),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surface.withValues(alpha: isDark ? 0.76 : 0.86),
        foregroundColor: textPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: Border(bottom: BorderSide(color: border.withValues(alpha: 0.65))),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface.withValues(alpha: isDark ? 0.84 : 0.94),
        indicatorColor: accent.withValues(alpha: isDark ? 0.28 : 0.18),
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 12 * fontScale),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }
}

class ChronoThemes {
  static double _linearizeChannel(double c) {
    return c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  /// Computes exact WCAG 2.1 contrast ratio (`1.0..21.0`).
  static double contrastRatio(Color fg, Color bg) {
    final l1 = 0.2126 * _linearizeChannel(fg.r) +
        0.7152 * _linearizeChannel(fg.g) +
        0.0722 * _linearizeChannel(fg.b);
    final l2 = 0.2126 * _linearizeChannel(bg.r) +
        0.7152 * _linearizeChannel(bg.g) +
        0.0722 * _linearizeChannel(bg.b);
    final hi = math.max(l1, l2);
    final lo = math.min(l1, l2);
    return (hi + 0.05) / (lo + 0.05);
  }

  static const List<ChronoThemeSpec> catalog = [
    ChronoThemeSpec(
      id: ChronoThemeId.aurora,
      name: 'Aurora',
      tagline: 'Northern lights mesh & frosted obsidian',
      brightness: Brightness.dark,
      canvas: Color(0xFF070B19),
      surface: Color(0xFF10192E),
      backgroundGradient: [Color(0xFF070B19), Color(0xFF0D2338), Color(0xFF151238)],
      accent: Color(0xFF2DD4BF),
      secondaryAccent: Color(0xFF818CF8),
      textPrimary: Color(0xFFF1F5F9),
      textSecondary: Color(0xFFCBD5E1),
      border: Color(0xFF283A5E),
      useGlassBlur: true,
      blurSigma: 12.0,
      surfaceOpacity: 0.84,
      cardRadius: 16.0,
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.glass,
      name: 'Glass',
      tagline: 'Frosted translucent sapphire panes',
      brightness: Brightness.dark,
      canvas: Color(0xFF0C152B),
      surface: Color(0xFF172542),
      backgroundGradient: [Color(0xFF0B1429), Color(0xFF162A4C), Color(0xFF10203B)],
      accent: Color(0xFF38BDF8),
      secondaryAccent: Color(0xFF60A5FA),
      textPrimary: Color(0xFFF8FAFC),
      textSecondary: Color(0xFFCBD5E1),
      border: Color(0xFF3A527A),
      useGlassBlur: true,
      blurSigma: 16.0,
      surfaceOpacity: 0.78,
      cardRadius: 18.0,
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.neon,
      name: 'Neon',
      tagline: 'Deep synthwave ultraviolet & magenta',
      brightness: Brightness.dark,
      canvas: Color(0xFF08031E),
      surface: Color(0xFF160B3B),
      backgroundGradient: [Color(0xFF07021A), Color(0xFF210847), Color(0xFF2B0A3E)],
      accent: Color(0xFFF43F98),
      secondaryAccent: Color(0xFF22D3EE),
      textPrimary: Color(0xFFF8FAFC),
      textSecondary: Color(0xFFE2D9F3),
      border: Color(0xFF4C2299),
      useGlassBlur: true,
      blurSigma: 10.0,
      surfaceOpacity: 0.86,
      cardRadius: 14.0,
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.minimal,
      name: 'Minimal',
      tagline: 'Crisp monochrome gallery paper',
      brightness: Brightness.light,
      canvas: Color(0xFFF8FAFC),
      surface: Color(0xFFFFFFFF),
      backgroundGradient: [Color(0xFFFAFAFC), Color(0xFFF1F5F9), Color(0xFFFFFFFF)],
      accent: Color(0xFF0F172A),
      secondaryAccent: Color(0xFF475569),
      textPrimary: Color(0xFF0F172A),
      textSecondary: Color(0xFF475569),
      border: Color(0xFFCBD5E1),
      useGlassBlur: false,
      surfaceOpacity: 0.98,
      cardRadius: 12.0,
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.nature,
      name: 'Nature',
      tagline: 'Botanical linen & forest emerald',
      brightness: Brightness.light,
      canvas: Color(0xFFF4F7F0),
      surface: Color(0xFFFFFFFF),
      backgroundGradient: [Color(0xFFF3F7EE), Color(0xFFE5EFE0), Color(0xFFFAFBF7)],
      accent: Color(0xFF15803D),
      secondaryAccent: Color(0xFF0D9488),
      textPrimary: Color(0xFF14281D),
      textSecondary: Color(0xFF335240),
      border: Color(0xFFC5DAC3),
      useGlassBlur: false,
      surfaceOpacity: 0.96,
      cardRadius: 16.0,
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.pastel,
      name: 'Pastel',
      tagline: 'Soft lavender silk & rosewater mist',
      brightness: Brightness.light,
      canvas: Color(0xFFF7F4FF),
      surface: Color(0xFFFFFFFF),
      backgroundGradient: [Color(0xFFF6F2FF), Color(0xFFFDF0F7), Color(0xFFEDF2FF)],
      accent: Color(0xFF6D28D9),
      secondaryAccent: Color(0xFFDB2777),
      textPrimary: Color(0xFF1E1B4B),
      textSecondary: Color(0xFF433878),
      border: Color(0xFFDCD2FC),
      useGlassBlur: false,
      surfaceOpacity: 0.95,
      cardRadius: 18.0,
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.darkPro,
      name: 'Dark Pro',
      tagline: 'Precision OLED carbon & cobalt',
      brightness: Brightness.dark,
      canvas: Color(0xFF0D0F12),
      surface: Color(0xFF171A21),
      backgroundGradient: [Color(0xFF0B0D10), Color(0xFF141820), Color(0xFF1A202B)],
      accent: Color(0xFF3B82F6),
      secondaryAccent: Color(0xFF38BDF8),
      textPrimary: Color(0xFFF3F4F6),
      textSecondary: Color(0xFFD1D5DB),
      border: Color(0xFF2D333F),
      useGlassBlur: true,
      blurSigma: 8.0,
      surfaceOpacity: 0.92,
      cardRadius: 12.0,
    ),
    ChronoThemeSpec(
      id: ChronoThemeId.classic,
      name: 'Classic',
      tagline: 'Editorial daylight paper & crimson',
      brightness: Brightness.light,
      canvas: Color(0xFFF8FAFC),
      surface: Color(0xFFFFFFFF),
      backgroundGradient: [Color(0xFFFFFFFF), Color(0xFFF3F6FA), Color(0xFFEDF2F7)],
      accent: Color(0xFFB91C1C),
      secondaryAccent: Color(0xFF1D4ED8),
      textPrimary: Color(0xFF1E293B),
      textSecondary: Color(0xFF475569),
      border: Color(0xFFCBD5E1),
      useGlassBlur: false,
      surfaceOpacity: 0.98,
      cardRadius: 10.0,
    ),
  ];

  static ChronoThemeSpec byId(ChronoThemeId id) =>
      catalog.firstWhere((t) => t.id == id, orElse: () => catalog.first);
}
