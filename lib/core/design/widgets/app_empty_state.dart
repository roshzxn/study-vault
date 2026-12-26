import 'package:flutter/material.dart';
import '../tokens/tokens.dart';
import 'app_button.dart';

/// Clean academic empty state with restrained icon container and optional action.
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final String? actionText;
  final VoidCallback? onAction;
  final String? secondaryActionText;
  final VoidCallback? onSecondaryAction;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionText,
    this.onAction,
    this.secondaryActionText,
    this.onSecondaryAction,
  });

  @override
  Widget build(BuildContext context) {
    final surfaceSecondary = AppColors.adaptiveSurfaceSecondary(context);
    final borderColor = AppColors.adaptiveBorder(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon container with subtle border
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: surfaceSecondary,
                borderRadius: AppRadius.brLg,
                border: Border.all(color: borderColor),
              ),
              child: Center(
                child: Icon(
                  icon,
                  size: 24,
                  color: textMuted,
                ),
              ),
            ),
            AppSpacing.v16,

            // Title
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.title.copyWith(color: textPrimary),
            ),
            AppSpacing.v8,

            // Description
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Text(
                description,
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall.copyWith(color: textSecondary),
              ),
            ),

            // Actions
            if (actionText != null && onAction != null) ...[
              AppSpacing.v16,
              AppButton.primary(
                text: actionText!,
                onPressed: onAction,
                size: AppButtonSize.md,
              ),
            ],
            if (secondaryActionText != null && onSecondaryAction != null) ...[
              AppSpacing.v8,
              AppButton.tertiary(
                text: secondaryActionText!,
                onPressed: onSecondaryAction,
                size: AppButtonSize.md,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
