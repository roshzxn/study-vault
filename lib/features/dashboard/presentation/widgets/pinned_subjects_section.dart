import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/dashboard/domain/models/dashboard_models.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
import '../providers/dashboard_provider.dart';
import '../providers/home_customization_provider.dart';

/// Customizable Subjects grid/list showing subject code, material count, color accent & live attendance %.
class PinnedSubjectsSection extends ConsumerWidget {
  final bool isCompact;
  final List<SubjectWithCount>? dashboardSubjects;
  final VoidCallback? onAddSubject;

  const PinnedSubjectsSection({
    super.key,
    this.isCompact = false,
    this.dashboardSubjects,
    this.onAddSubject,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashSubjects =
        dashboardSubjects ?? ref.watch(dashboardProvider).subjects;
    final config = ref.watch(homeCustomizationProvider);
    final attendance = ref.watch(subjectAttendanceSummariesProvider);
    final attendanceBySubject = {for (final a in attendance) a.subjectId: a};

    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    final ordered = [
      ...dashSubjects.where((s) => config.pinnedSubjectIds.contains(s.subject.id)),
      ...dashSubjects.where((s) => !config.pinnedSubjectIds.contains(s.subject.id)),
    ];
    final displayed = isCompact ? ordered.take(4).toList() : ordered.toList();

    return AppCard.standard(
      padding: EdgeInsets.all(isCompact ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.menu_book_rounded, size: 18, color: Theme.of(context).colorScheme.secondary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Subjects',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                ),
              ),
              if (config.pinnedSubjectIds.isNotEmpty) ...[
                const SizedBox(width: 8),
                AppStatusPill(
                  label: 'Pinned',
                  color: Theme.of(context).colorScheme.secondary,
                ),
              ],
              const Spacer(),
              TextButton(
                onPressed: onAddSubject ?? () => context.push('/academic/subjects'),
                child: Text(dashSubjects.isEmpty ? '+ Add' : 'Manage (${dashSubjects.length})'),
              ),
            ],
          ),
          if (displayed.isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Add subjects in your workspace to track notes, tasks, classes & attendance.',
              style: AppTypography.bodySmall.copyWith(color: textSecondary),
            ),
          ] else ...[
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 560 ? 2 : 1;
                final width =
                    (constraints.maxWidth - (AppSpacing.sm * (columns - 1))) / columns;
                return Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: displayed.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final item = entry.value;
                    final subj = item.subject;
                    final att = attendanceBySubject[subj.id];
                    final color = AppColors.colorForSubject(
                      hex: subj.colorHex,
                      name: subj.name,
                      fallbackIndex: idx,
                    );
                    final hasClasses = att != null && att.totalClasses > 0;
                    final attLabel =
                        hasClasses ? '${att.percentage.toStringAsFixed(0)}%' : null;
                    final attColor = hasClasses && att.isBelowTarget
                        ? AppColors.destructive
                        : AppColors.success;

                    return SizedBox(
                      width: width,
                      child: AppCard.interactive(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        onTap: () => context.push('/subject/${subj.id}'),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 30,
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          subj.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.body.copyWith(
                                            color: textPrimary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (subj.code != null && subj.code!.isNotEmpty) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          subj.code!,
                                          style: AppTypography.caption.copyWith(
                                            color: color,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      '${item.materialCount} ${item.materialCount == 1 ? 'material' : 'materials'}',
                                      if (!isCompact && (subj.room?.isNotEmpty ?? false))
                                        subj.room!,
                                      if (!isCompact && (subj.teacherName?.isNotEmpty ?? false))
                                        subj.teacherName!,
                                    ].join(' • '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.caption
                                        .copyWith(color: textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            if (attLabel != null) ...[
                              const SizedBox(width: 6),
                              AppStatusPill(label: attLabel, color: attColor),
                            ],
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
