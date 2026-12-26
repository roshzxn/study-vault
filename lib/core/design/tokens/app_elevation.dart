import 'package:flutter/material.dart';

/// Centralized elevation and shadow tokens for Study Vault.
/// Prioritizes surface contrast, borders, and subtle diffuse shadows.
class AppElevation {
  AppElevation._();

  // No shadow (default for most flat cards relying on borders)
  static const List<BoxShadow> none = [];

  // Subtle elevation for hover cards and interactive elements
  static const List<BoxShadow> subtle = [
    BoxShadow(
      color: Color(0x2E000000),
      blurRadius: 6,
      offset: Offset(0, 2),
      spreadRadius: 0,
    ),
  ];

  // Medium elevation for menus, popovers, and floating toolbars
  static const List<BoxShadow> flyout = [
    BoxShadow(
      color: Color(0x52000000),
      blurRadius: 14,
      offset: Offset(0, 6),
      spreadRadius: -2,
    ),
  ];

  // Elevated modal/dialog shadow
  static const List<BoxShadow> modal = [
    BoxShadow(
      color: Color(0x73000000),
      blurRadius: 28,
      offset: Offset(0, 12),
      spreadRadius: -4,
    ),
  ];

  // Bottom sheet upward shadow
  static const List<BoxShadow> bottomSheet = [
    BoxShadow(
      color: Color(0x66000000),
      blurRadius: 20,
      offset: Offset(0, -4),
      spreadRadius: 0,
    ),
  ];

  // Floating Liquid Glass capsule multi-layer diffuse shadow
  static List<BoxShadow> floatingCapsule(bool isDark) => isDark
      ? const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 28,
            offset: Offset(0, 12),
            spreadRadius: -4,
          ),
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 10,
            offset: Offset(0, 4),
            spreadRadius: -2,
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x1F1E2942),
            blurRadius: 26,
            offset: Offset(0, 10),
            spreadRadius: -4,
          ),
          BoxShadow(
            color: Color(0x121E2942),
            blurRadius: 8,
            offset: Offset(0, 2),
            spreadRadius: -1,
          ),
        ];

  // Soft depth shadow for glass cards
  static List<BoxShadow> glassCard(bool isDark) => isDark
      ? const [
          BoxShadow(
            color: Color(0x2E000000),
            blurRadius: 14,
            offset: Offset(0, 6),
            spreadRadius: -4,
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x121E2942),
            blurRadius: 14,
            offset: Offset(0, 5),
            spreadRadius: -3,
          ),
        ];

  // Tinted luminous drop shadow for circular glass action orbs
  static List<BoxShadow> glassOrb(Color tint, bool isDark) => [
        BoxShadow(
          color: tint.withValues(alpha: isDark ? 0.44 : 0.30),
          blurRadius: 16,
          offset: const Offset(0, 5),
          spreadRadius: -2,
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: isDark ? 0.32 : 0.12),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ];
}
