import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';

/// Section on Home dashboard displaying upcoming exams, assignments, or study targets.
class UpcomingAcademicSection extends StatelessWidget {
  const UpcomingAcademicSection({super.key});

  @override
  Widget build(BuildContext context) {
    final surfaceColor = AppColors.adaptiveSurface(context);
    final surfaceSecondary = AppColors.adaptiveSurfaceSecondary(context);
    final borderColor = AppColors.adaptiveBorder(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final accentColor = AppColors.isDark(context) ? AppColors.primaryLight : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: AppRadius.card,
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.event_note_rounded,
                      size: 18,
                      color: accentColor,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        'Upcoming',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.subtitle.copyWith(
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              TextButton(
                onPressed: () => context.push('/exam/setup'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                ),
                child: Text(
                  '+ Add Target',
                  style: AppTypography.caption.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            decoration: BoxDecoration(
              borderRadius: AppRadius.button,
              border: Border.all(color: borderColor),
            ),
            child: Material(
              color: surfaceSecondary,
              borderRadius: AppRadius.button,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.push('/exam/plan'),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.15),
                          borderRadius: AppRadius.button,
                        ),
                        child: Icon(
                          Icons.school_rounded,
                          size: 20,
                          color: accentColor,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Exam Study Plan & Review',
                              style: AppTypography.body.copyWith(
                                fontWeight: FontWeight.w600,
                                color: textPrimary,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              'Track unit milestones and flashcard decks',
                              style: AppTypography.caption.copyWith(
                                color: textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: textMuted,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
