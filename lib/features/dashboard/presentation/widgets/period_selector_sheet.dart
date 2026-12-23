import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/app_bottom_sheet.dart';
import 'package:study_vault/features/academic/domain/models/models.dart';

/// Modal bottom sheet for browsing and selecting an academic period to view on the dashboard.
class PeriodSelectorSheet extends StatelessWidget {
  final List<AcademicYearWithPeriods> history;
  final String selectedPeriodId;
  final ValueChanged<String> onPeriodSelected;

  const PeriodSelectorSheet({
    super.key,
    required this.history,
    required this.selectedPeriodId,
    required this.onPeriodSelected,
  });

  static Future<void> show({
    required BuildContext context,
    required List<AcademicYearWithPeriods> history,
    required String selectedPeriodId,
    required ValueChanged<String> onPeriodSelected,
  }) {
    return AppBottomSheet.show<void>(
      context: context,
      title: 'Select Academic Period',
      trailing: TextButton(
        onPressed: () {
          Navigator.pop(context);
          context.push('/academic/history');
        },
        child: Text(
          'Full History',
          style: AppTypography.caption.copyWith(
            color: AppColors.adaptivePrimary(context),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      isScrollable: true,
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.lg),
      child: PeriodSelectorSheet(
        history: history,
        selectedPeriodId: selectedPeriodId,
        onPeriodSelected: onPeriodSelected,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final surfaceColor = AppColors.adaptiveSurface(context);
    final surfaceSecondary = AppColors.adaptiveSurfaceSecondary(context);
    final borderColor = AppColors.adaptiveBorder(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final accentColor = isDark ? AppColors.primaryLight : AppColors.primary;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Header Title
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Select Academic Period',
                  style: AppTypography.title.copyWith(color: textPrimary),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    context.push('/academic/history');
                  },
                  child: Text(
                    'Full History',
                    style: AppTypography.caption.copyWith(
                      color: accentColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              'Switch between current and previous academic terms to browse materials.',
              style: AppTypography.caption.copyWith(color: textMuted),
            ),
            const SizedBox(height: AppSpacing.md),

            // List of Periods grouped by Year
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: history.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, yearIndex) {
                  final group = history[yearIndex];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xs,
                        ),
                        child: Text(
                          group.year.yearName,
                          style: AppTypography.caption.copyWith(
                            color: textSecondary,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      ...group.periods.map((item) {
                        final period = item.period;
                        final isSelected = period.id == selectedPeriodId;
                        final isCurrent = period.isCurrent;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            borderRadius: AppRadius.button,
                            border: Border.all(
                              color: isSelected ? AppColors.primary : borderColor,
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Material(
                            color: isSelected ? surfaceSecondary : surfaceColor,
                            borderRadius: AppRadius.button,
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              dense: true,
                              onTap: () {
                                Navigator.pop(context);
                                onPeriodSelected(period.id);
                              },
                              title: Row(
                                children: [
                                  Text(
                                    period.name,
                                    style: AppTypography.body.copyWith(
                                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                      color: isSelected ? textPrimary : textSecondary,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isCurrent
                                          ? AppColors.emerald.withValues(alpha: 0.15)
                                          : surfaceSecondary,
                                      borderRadius: AppRadius.chip,
                                    ),
                                    child: Text(
                                      isCurrent ? 'CURRENT' : 'PREVIOUS',
                                      style: AppTypography.caption.copyWith(
                                        color: isCurrent ? AppColors.emerald : textMuted,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              trailing: isSelected
                                  ? Icon(
                                      Icons.check_circle_rounded,
                                      color: accentColor,
                                      size: 20,
                                    )
                                  : null,
                            ),
                          ),
                        );
                      }),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
