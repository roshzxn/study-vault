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
  static const double bottomNavHeight = 58.0;
  static const double bottomNavCompactHeight = 52.0;
  static const double bottomNavLabeledHeight = 58.0;
  static const double bottomNavFloatingMarginH = 22.0;
  static const double bottomNavFloatingMarginBottom = 10.0;
  static const double bottomNavRadius = 29.0;
  static const double sidebarWidth = 240.0;
  static const double navRailWidth = 72.0;

  // Dynamic Clearance Helper for bottom scroll content behind floating Liquid Glass capsule
  static double bottomNavClearance(BuildContext context) {
    final safeBottom = MediaQuery.maybePaddingOf(context)?.bottom ?? 0.0;
    return bottomNavLabeledHeight + bottomNavFloatingMarginBottom + safeBottom + 20.0;
  }

  // Clearance for secondary routes where the mobile floating capsule is hidden
  static double safeBottomClearance(BuildContext context, {double extra = 24.0}) {
    final safeBottom = MediaQuery.maybePaddingOf(context)?.bottom ?? 0.0;
    return safeBottom + extra;
  }

  // Max Readable Widths
  static const double authContainerMaxWidth = 440.0;
  static const double dialogMaxWidth = 460.0;
  static const double sheetMaxWidth = 600.0;
  static const double contentMaxWidth = 1120.0;
}
