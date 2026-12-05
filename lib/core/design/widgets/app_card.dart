import 'package:flutter/material.dart';
import '../tokens/tokens.dart';
import 'app_pressable.dart';

enum AppCardVariant { standard, interactive, selected, subtle }

/// Semantic card component for Study Vault with 4 distinct visual variants.
class AppCard extends StatelessWidget {
  final Widget child;
  final AppCardVariant variant;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  final double? width;
  final double? height;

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
  });

  const AppCard.standard({
    super.key,
    required this.child,
    this.padding = AppSpacing.p16,
    this.margin,
    this.borderRadius,
    this.width,
    this.height,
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
  }) : variant = AppCardVariant.subtle;

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = borderRadius ?? AppRadius.card;

    final effectiveBorder = AppColors.adaptiveBorder(context);
    Color backgroundColor;
    Border border;
    List<BoxShadow> shadows = AppElevation.none;

    switch (variant) {
      case AppCardVariant.standard:
        backgroundColor = AppColors.adaptiveSurface(context);
        border = Border.all(color: effectiveBorder, width: AppBorders.subtleWidth);
        break;

      case AppCardVariant.interactive:
        backgroundColor = AppColors.adaptiveSurface(context);
        border = Border.all(color: effectiveBorder, width: AppBorders.subtleWidth);
        shadows = AppElevation.subtle;
        break;

      case AppCardVariant.selected:
        backgroundColor = AppColors.adaptiveSurfaceSecondary(context);
        border = AppBorders.allSelected;
        break;

      case AppCardVariant.subtle:
        backgroundColor = AppColors.adaptiveSurfaceSecondary(context);
        border = Border.all(
          color: AppColors.adaptiveSeparator(context),
          width: AppBorders.subtleWidth,
        );
        break;
    }

    if (onTap != null) {
      return SizedBox(
        width: width,
        height: height,
        child: AppPressable(
          onTap: onTap,
          borderRadius: effectiveRadius,
          backgroundColor: backgroundColor,
          border: border,
          shadows: shadows,
          padding: padding,
          margin: margin,
          child: child,
        ),
      );
    }

    Widget card = Material(
      color: backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: effectiveRadius,
        side: border.top,
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding,
        child: child,
      ),
    );

    if (shadows.isNotEmpty) {
      card = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: effectiveRadius,
          boxShadow: shadows,
        ),
        child: card,
      );
    }

    if (width != null || height != null || margin != null) {
      return Container(
        width: width,
        height: height,
        margin: margin,
        child: card,
      );
    }
    return card;
  }
}
