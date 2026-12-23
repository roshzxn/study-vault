import 'package:flutter/material.dart';
import '../theme/app_personalization_provider.dart';
import '../tokens/tokens.dart';

/// Interactive filter chip component for categories and tags.
class AppChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback? onTap;
  final Widget? icon;

  const AppChip({
    super.key,
    required this.label,
    this.isSelected = false,
    this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final accent = PersonalizationScope.of(context).accent;
    final adaptiveAccent = accent.adaptive(context);
    final backgroundColor = isSelected
        ? accent.primary.withValues(alpha: isDark ? 0.24 : 0.14)
        : AppColors.adaptiveGlassRegular(context);
    final borderColor = isSelected
        ? adaptiveAccent.withValues(alpha: 0.72)
        : AppColors.adaptiveGlassRimTop(context).withValues(alpha: 0.55);
    final textColor = isSelected
        ? adaptiveAccent
        : AppColors.adaptiveTextSecondary(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            color: backgroundColor,
            border: Border.all(
              color: borderColor,
              width: isSelected ? 1.1 : 0.75,
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                icon!,
                const SizedBox(width: AppSpacing.xxs),
              ],
              Text(
                label,
                style: AppTypography.caption.copyWith(
                  color: textColor,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact metadata badge/label chip for status, subject, or type indicators.
class AppLabelChip extends StatelessWidget {
  final String label;
  final Color? color;
  final Widget? icon;

  const AppLabelChip({
    super.key,
    required this.label,
    this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? AppColors.primaryLight;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: effectiveColor.withValues(alpha: 0.12),
        borderRadius: AppRadius.brSm,
        border: Border.all(
          color: effectiveColor.withValues(alpha: 0.28),
          width: AppBorders.subtleWidth,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            icon!,
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppTypography.caption.copyWith(
              color: effectiveColor,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
