import 'package:flutter/widgets.dart';

/// Centralized control heights and dimensions for Study Vault.
class AppDimensions {
  AppDimensions._();

  // Button Heights
  static const double buttonSm = 36.0;
  static const double buttonMd = 44.0;
  static const double buttonLg = 50.0;

  // Form Field Dimensions
  static const double inputHeight = 48.0;
  static const double minTouchTarget = 44.0;

  // Component Heights
  static const double topBarHeight = 56.0;
  static const double bottomNavHeight = 64.0;
  static const double sidebarWidth = 240.0;
  static const double navRailWidth = 72.0;

  // Dynamic Clearance Helper for bottom scroll content behind frosted iOS bar
  static double bottomNavClearance(BuildContext context) {
    final safeBottom = MediaQuery.maybePaddingOf(context)?.bottom ?? 0.0;
    return bottomNavHeight + safeBottom + 24.0;
  }

  // Max Readable Widths
  static const double authContainerMaxWidth = 440.0;
  static const double dialogMaxWidth = 460.0;
  static const double sheetMaxWidth = 600.0;
  static const double contentMaxWidth = 1120.0;
}
