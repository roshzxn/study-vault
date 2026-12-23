import 'package:flutter/material.dart';

/// Centralized color system for Study Vault.
/// Defines a calm, academic, obsidian/zinc palette with restrained accents.
class AppColors {
  // Prevent instantiation
  AppColors._();

  // Dark Theme Base Surfaces (Layered Charcoal — never flat OLED pitch black)
  static const Color background = Color(0xFF0E1015);
  static const Color surface = Color(0xFF161922);
  static const Color surfaceSecondary = Color(0xFF1C202B);
  static const Color surfaceElevated = Color(0xFF212633);
  static const Color surfaceVariant = Color(0xFF292F3E);

  // Dark Theme Borders (Low-contrast structural hairline separators)
  static const Color border = Color(0xFF2A303F);
  static const Color borderSubtle = Color(0xFF202533);
  static const Color borderHover = Color(0xFF3A4154);
  static const Color borderFocus = Color(0xFF6366F1);
  static const Color cardOutline = Color(0xFF2A303F);

  // Dark Theme Typography Colors
  static const Color textPrimary = Color(0xFFF4F6FB);
  static const Color textSecondary = Color(0xFFB0B7C8);
  static const Color textMuted = Color(0xFF7B8396);

  // Primary Indigo / Violet Accent System
  static const Color primary = Color(0xFF5B5BD6);
  static const Color primaryLight = Color(0xFF818CF8);
  static const Color primaryDark = Color(0xFF4338CA);
  static const Color primarySubtle = Color(0x265B5BD6);

  // Semantic Status Colors
  static const Color destructive = Color(0xFFEF4444);
  static const Color destructiveLight = Color(0xFFF87171);
  static const Color destructiveSubtle = Color(0x1FEF4444);

  static const Color success = Color(0xFF10B981);
  static const Color successLight = Color(0xFF34D399);
  static const Color successSubtle = Color(0x1F10B981);
  static const Color emerald = success;

  static const Color warning = Color(0xFFF59E0B);
  static const Color warningLight = Color(0xFFFBBF24);
  static const Color warningSubtle = Color(0x1FF59E0B);

  static const Color info = Color(0xFF3B82F6);
  static const Color infoSubtle = Color(0x1F3B82F6);

  // Vibrant Academic File Type Indicators (High-Vibrancy for Instant Recognition)
  static const Color filePdf = Color(0xFFF87171);
  static const Color fileNote = Color(0xFF818CF8);
  static const Color fileFolder = Color(0xFFFBBF24);
  static const Color fileImage = Color(0xFF22D3EE);
  static const Color fileAudio = Color(0xFFA78BFA);
  static const Color fileGeneric = Color(0xFFA1A1AA);

  // Light Theme (Soft Off-White & Subtle Neutral Surfaces — avoid harsh pure white)
  static const Color lightBackground = Color(0xFFF5F6FA);
  static const Color lightSurface = Color(0xFFFBFBFD);
  static const Color lightSurfaceSecondary = Color(0xFFECEEF5);
  static const Color lightSurfaceElevated = Color(0xFFFDFDFE);
  static const Color lightBorder = Color(0xFFE0E3EE);
  static const Color lightTextPrimary = Color(0xFF141721);
  static const Color lightTextSecondary = Color(0xFF4D5566);
  static const Color lightTextMuted = Color(0xFF767E92);

  // Aliases for legacy backwards compatibility
  static const Color accent = primary;
  static const Color cardBorder = border;
  static const Color error = destructive;
  static const Color textTertiary = textMuted;
  static const Color divider = border;
  static const Color rose = destructive;
  static const Color amber = warning;
  static const Color cyan = fileImage;
  static const Color glassBackground = Color(0x1AFFFFFF);
  static const Color secondary = Color(0xFF8B5CF6);
  static const Color secondaryAccent = Color(0xFF8B5CF6);

  // Legacy Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient cyanGradient = LinearGradient(
    colors: [Color(0xFF06B6D4), Color(0xFF3B82F6)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient amberGradient = LinearGradient(
    colors: [Color(0xFFF59E0B), Color(0xFFEF4444)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient emeraldGradient = LinearGradient(
    colors: [Color(0xFF10B981), Color(0xFF059669)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ChatGPT-Inspired Study Workspace Semantic Tokens
  static const Color studyModeAccent = Color(0xFF22C55E);
  static const Color studyModeSubtle = Color(0x1F22C55E);
  static const Color chatComposerDark = Color(0xFF181C26);
  static const Color chatComposerLight = Color(0xFFF0F2F8);
  static const Color chatUserBubbleDark = Color(0xFF232838);
  static const Color chatUserBubbleLight = Color(0xFFECEDF9);
  static const Color codeBlockDark = Color(0xFF12151D);
  static const Color codeBlockLight = Color(0xFFEFF1F7);

  // Theme-Aware Surface Helpers
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color adaptivePrimary(BuildContext context) =>
      isDark(context) ? primaryLight : primary;

  static Color adaptiveBackground(BuildContext context) =>
      isDark(context) ? background : lightBackground;

  static Color adaptiveSurface(BuildContext context) =>
      isDark(context) ? surface : lightSurface;

  static Color adaptiveSurfaceSecondary(BuildContext context) =>
      isDark(context) ? surfaceSecondary : lightSurfaceSecondary;

  static Color adaptiveSurfaceElevated(BuildContext context) =>
      isDark(context) ? surfaceElevated : lightSurfaceElevated;

  static Color adaptiveBorder(BuildContext context) =>
      isDark(context) ? border : lightBorder;

  static Color adaptiveSeparator(BuildContext context) =>
      isDark(context) ? const Color(0xFF2A303F) : const Color(0xFFE0E3EE);

  static Color adaptiveTextPrimary(BuildContext context) =>
      isDark(context) ? textPrimary : lightTextPrimary;

  static Color adaptiveTextSecondary(BuildContext context) =>
      isDark(context) ? textSecondary : lightTextSecondary;

  static Color adaptiveTextMuted(BuildContext context) =>
      isDark(context) ? textMuted : lightTextMuted;

  // --- Liquid Glass (iOS 26-inspired) Token Family ---
  // Existing solid tokens above (including AppColors.surface == 0xFF161922) are
  // preserved untouched for backward compatibility & design_system_test invariants.

  // Ambient Mesh Stops (Dark)
  static const Color ambientDarkBase = Color(0xFF090B12);
  static const Color ambientDarkIndigo = Color(0x385B5BD6);
  static const Color ambientDarkSky = Color(0x260A84FF);
  static const Color ambientDarkViolet = Color(0x248B5CF6);
  static const Color ambientDarkEmerald = Color(0x1410B981);

  // Ambient Mesh Stops (Light)
  static const Color ambientLightBase = Color(0xFFEEF2FA);
  static const Color ambientLightPeriwinkle = Color(0x2E818CF8);
  static const Color ambientLightSky = Color(0x2660A5FA);
  static const Color ambientLightLavender = Color(0x29C4B5FD);
  static const Color ambientLightMint = Color(0x1434D399);

  // Glass Surface Fills (Dark — smoked obsidian glass)
  static const Color glassDarkSubtle = Color(0x09FFFFFF);
  static const Color glassDarkRegular = Color(0x0EFFFFFF);
  static const Color glassDarkElevated = Color(0x1CFFFFFF);
  static const Color glassDarkChrome = Color(0xB4121622);
  static const Color glassDarkLens = Color(0x22FFFFFF);

  // Glass Surface Fills (Light)
  static const Color glassLightSubtle = Color(0x8FFFFFFF);
  static const Color glassLightRegular = Color(0xB8FFFFFF);
  static const Color glassLightElevated = Color(0xD9FFFFFF);
  static const Color glassLightChrome = Color(0xB8F8FAFF);
  static const Color glassLightLens = Color(0xE8FFFFFF);

  // Specular Diagonal Rim Hairlines
  static const Color glassRimTopDark = Color(0x47FFFFFF);
  static const Color glassRimBottomDark = Color(0x0EFFFFFF);
  static const Color glassRimTopLight = Color(0xD4FFFFFF);
  static const Color glassRimBottomLight = Color(0x386E7B9C);

  static Color adaptiveGlassSubtle(BuildContext context) =>
      isDark(context) ? glassDarkSubtle : glassLightSubtle;

  static Color adaptiveGlassRegular(BuildContext context) =>
      isDark(context) ? glassDarkRegular : glassLightRegular;

  static Color adaptiveGlassElevated(BuildContext context) =>
      isDark(context) ? glassDarkElevated : glassLightElevated;

  static Color adaptiveGlassChrome(BuildContext context) =>
      isDark(context) ? glassDarkChrome : glassLightChrome;

  static Color adaptiveGlassLens(BuildContext context) =>
      isDark(context) ? glassDarkLens : glassLightLens;

  static Color adaptiveGlassRimTop(BuildContext context) =>
      isDark(context) ? glassRimTopDark : glassRimTopLight;

  static Color adaptiveGlassRimBottom(BuildContext context) =>
      isDark(context) ? glassRimBottomDark : glassRimBottomLight;

  /// Apple HIG subject accent palette for timetables, tasks, notes, and attendance cards.
  static const List<Color> subjectPalette = [
    Color(0xFF0A84FF), // Blue
    Color(0xFF30D158), // Green
    Color(0xFFFF9F0A), // Orange
    Color(0xFFBF5AF2), // Purple
    Color(0xFFFF375F), // Pink
    Color(0xFF64D2FF), // Cyan
    Color(0xFF5E5CE6), // Indigo
    Color(0xFFFFD60A), // Yellow
  ];

  static const List<String> subjectPaletteHex = [
    '#0A84FF',
    '#30D158',
    '#FF9F0A',
    '#BF5AF2',
    '#FF375F',
    '#64D2FF',
    '#5E5CE6',
    '#FFD60A',
  ];

  /// Deterministically resolves a subject color from optional hex or fallback name hash.
  static Color colorForSubject({
    String? hex,
    String? name,
    int? fallbackIndex,
  }) {
    if (hex != null && hex.trim().isNotEmpty) {
      final clean = hex.trim().replaceFirst('#', '');
      if (clean.length == 6) {
        final v = int.tryParse('FF$clean', radix: 16);
        if (v != null) return Color(v);
      } else if (clean.length == 8) {
        final v = int.tryParse(clean, radix: 16);
        if (v != null) return Color(v);
      }
    }
    if (fallbackIndex != null) {
      return subjectPalette[fallbackIndex.abs() % subjectPalette.length];
    }
    if (name != null && name.isNotEmpty) {
      final idx = name.codeUnits.fold<int>(0, (a, b) => a + b) % subjectPalette.length;
      return subjectPalette[idx];
    }
    return primary;
  }
}
