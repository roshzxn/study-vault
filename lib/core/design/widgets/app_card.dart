import 'package:flutter/material.dart';
import '../tokens/tokens.dart';
import 'app_glass_surface.dart';

enum AppCardVariant { standard, interactive, selected, subtle }

/// Liquid Glass card component for Study Vault with 4 semantic variants.
///
/// Defaults to fast faux-glass (`useBlur: false`) so scrolling lists stay at
/// 60 FPS; set [frosted] to `true` only on standalone hero/overlay cards.
class AppCard extends StatelessWidget {
  final Widget child;
  final AppCardVariant variant;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  final double? width;
  final double? height;
  final bool frosted;

  const AppCard({
    super.key,
    required this.child,
    this.variant = AppCardVariant.standard,
    this.padding = AppSpacing.p16,
    this.margin,
    this.onTap,
    this.borderRadius,
    this.width,
    this.height,
    this.frosted = false,
  });

  const AppCard.standard({
    super.key,
    required this.child,
    this.padding = AppSpacing.p16,
    this.margin,
    this.borderRadius,
    this.width,
    this.height,
    this.frosted = false,
  })  : variant = AppCardVariant.standard,
        onTap = null;

  const AppCard.interactive({
    super.key,
    required this.child,
    required this.onTap,
    this.padding = AppSpacing.p16,
    this.margin,
    this.borderRadius,
    this.width,
    this.height,
    this.frosted = false,
  }) : variant = AppCardVariant.interactive;

  const AppCard.selected({
    super.key,
    required this.child,
    this.onTap,
    this.padding = AppSpacing.p16,
    this.margin,
    this.borderRadius,
    this.width,
    this.height,
    this.frosted = false,
  }) : variant = AppCardVariant.selected;

  const AppCard.subtle({
    super.key,
    required this.child,
    this.onTap,
    this.padding = AppSpacing.p16,
    this.margin,
    this.borderRadius,
    this.width,
    this.height,
    this.frosted = false,
  }) : variant = AppCardVariant.subtle;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final effectiveRadius =
        borderRadius ?? BorderRadius.circular(AppRadius.glassCard);

    AppGlassVariant glassVariant;
    Color? borderOverride;
    double borderWidth = 0.85;
    Color? tintOverride;
    List<BoxShadow> shadows = AppElevation.none;

    switch (variant) {
      case AppCardVariant.standard:
        glassVariant = AppGlassVariant.regular;
        shadows = AppElevation.glassCard(isDark);
        break;
      case AppCardVariant.interactive:
        glassVariant = AppGlassVariant.regular;
        shadows = AppElevation.glassCard(isDark);
        break;
      case AppCardVariant.selected:
        glassVariant = AppGlassVariant.elevated;
        tintOverride = AppColors.primary.withValues(alpha: isDark ? 0.20 : 0.12);
        borderOverride = AppColors.adaptivePrimary(context).withValues(alpha: 0.75);
        borderWidth = 1.25;
        shadows = AppElevation.glassCard(isDark);
        break;
      case AppCardVariant.subtle:
        glassVariant = AppGlassVariant.subtle;
        break;
    }

    return AppGlassSurface(
      width: width,
      height: height,
      margin: margin,
      padding: padding,
      borderRadius: effectiveRadius,
      squircle: true,
      variant: glassVariant,
      useBlur: frosted,
      tintColor: tintOverride,
      borderColorOverride: borderOverride,
      borderWidth: borderWidth,
      shadows: shadows,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: child,
      ),
    );
  }
}
