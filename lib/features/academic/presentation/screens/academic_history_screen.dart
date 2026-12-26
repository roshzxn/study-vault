import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/academic/domain/models/models.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';

/// Screen displaying chronological academic history grouped by academic year.
/// Clearly differentiates between CURRENT and PREVIOUS periods.
class AcademicHistoryScreen extends ConsumerWidget {
  const AcademicHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(academicWorkspaceProvider);

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppTopBar(
        title: 'Academic History & Archive',
        leading: Center(
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: AppGlassIconButton(
              icon: AppIcons.back,
              size: 36,
              iconSize: 18,
              tooltip: 'Back',
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/academic');
                }
              },
            ),
          ),
        ),
      ),
      body: state.history.isEmpty
          ? AppEmptyState(
              icon: Icons.history_edu_outlined,
              title: 'No academic history yet',
              description: 'Your previous semesters and classes will appear here as you progress.',
              actionText: 'Return to Workspace',
              onAction: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/academic');
                }
              },
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xxl),
              itemCount: state.history.length,
              itemBuilder: (context, index) {
                final yearWithPeriods = state.history[index];
                return _buildYearSection(context, ref, yearWithPeriods, state);
              },
            ),
      ),
    );
  }

  Widget _buildYearSection(
    BuildContext context,
    WidgetRef ref,
    AcademicYearWithPeriods yearWithPeriods,
    AcademicWorkspaceState state,
  ) {
    final year = yearWithPeriods.year;
    final periods = yearWithPeriods.periods;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Year Header
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.adaptiveSurfaceSecondary(context),
                  borderRadius: AppRadius.brSm,
                ),
                child: const Icon(Icons.calendar_today_outlined, size: 14, color: AppColors.primaryLight),
              ),
              AppSpacing.h8,
              Text(
                year.yearName,
                style: AppTypography.headline.copyWith(fontSize: 18),
              ),
              if (year.isCurrent) ...[
                AppSpacing.h8,
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primarySubtle,
                    borderRadius: AppRadius.brSm,
                  ),
                  child: Text(
                    'ACTIVE YEAR',
                    style: AppTypography.caption.copyWith(
                      fontSize: 10,
                      letterSpacing: 0.8,
                      color: AppColors.primaryLight,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),

          AppSpacing.v12,

          // Periods in this year
          ...periods.map((periodWithCount) {
            final period = periodWithCount.period;
            final count = periodWithCount.subjectCount;
            final isCurrent = period.isCurrent;
            final isViewing = state.selectedPeriod?.id == period.id;

            return Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              decoration: BoxDecoration(
                borderRadius: AppRadius.brMd,
                border: Border.all(
                  color: isCurrent
                      ? AppColors.primaryLight.withValues(alpha: 0.4)
                      : AppColors.adaptiveBorder(context),
                  width: isCurrent ? 1.5 : 1,
                ),
              ),
              child: Material(
                color: isCurrent
                    ? AppColors.adaptiveSurface(context)
                    : AppColors.adaptiveSurfaceSecondary(context).withValues(alpha: 0.6),
                borderRadius: AppRadius.brMd,
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: isCurrent ? AppColors.primarySubtle : AppColors.adaptiveSurface(context),
                          borderRadius: AppRadius.brSm,
                          border: Border.all(
                            color: AppColors.adaptiveBorder(context),
                            width: AppBorders.subtleWidth,
                          ),
                        ),
                        child: Icon(
                          isCurrent ? Icons.star_rounded : Icons.archive_outlined,
                          size: 20,
                          color: isCurrent ? AppColors.primaryLight : AppColors.adaptiveTextMuted(context),
                        ),
                      ),
                      AppSpacing.h12,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    period.name,
                                    style: AppTypography.bodySmall.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: isCurrent
                                          ? AppColors.adaptiveTextPrimary(context)
                                          : AppColors.adaptiveTextSecondary(context),
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                AppSpacing.h8,
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isCurrent
                                        ? AppColors.primarySubtle
                                        : AppColors.adaptiveSurface(context),
                                    borderRadius: AppRadius.brSm,
                                  ),
                                  child: Text(
                                    isCurrent ? 'CURRENT' : 'PREVIOUS',
                                    style: AppTypography.caption.copyWith(
                                      fontSize: 10,
                                      letterSpacing: 0.8,
                                      color: isCurrent ? AppColors.primaryLight : AppColors.adaptiveTextMuted(context),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            AppSpacing.v4,
                            Text(
                              '$count subjects • Created ${period.createdAt.month}/${period.createdAt.year}',
                              style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(context)),
                            ),
                          ],
                        ),
                      ),
                      AppSpacing.h8,
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!isCurrent) ...[
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () => _confirmMakeCurrent(context, ref, period),
                              child: const Text('Make Current', style: TextStyle(fontSize: 12)),
                            ),
                            AppSpacing.h4,
                          ],
                          AppSecondaryButton(
                            text: isViewing ? 'Viewing' : 'Open',
                            size: AppButtonSize.sm,
                            onPressed: () {
                              ref.read(academicWorkspaceProvider.notifier).selectPeriod(period.id);
                              context.pop();
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          );
          }),
        ],
      ),
    );
  }

  void _confirmMakeCurrent(
    BuildContext context,
    WidgetRef ref,
    AcademicPeriodEntity period,
  ) {
    AppModal.show(
      context: context,
      title: 'Make ${period.name} Current?',
      message:
          'This will designate ${period.name} as your primary active period. All other semesters remain fully intact in your academic history. No data will be deleted.',
      confirmText: 'Confirm Switch',
      onConfirm: () {
        ref.read(academicWorkspaceProvider.notifier).switchCurrentPeriod(period.id);
        Navigator.of(context).pop();
      },
    );
  }
}
