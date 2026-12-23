import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import '../../domain/models/attendance_record.dart';
import '../providers/planner_providers.dart';

/// Subject-wise Attendance Tracker tab with %, safe-bunk / recovery math & history logs.
class AttendanceTabView extends ConsumerWidget {
  const AttendanceTabView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaries = ref.watch(subjectAttendanceSummariesProvider);
    final records = ref.watch(attendanceProvider).valueOrNull ?? const <AttendanceRecord>[];
    final bySubjectName = {for (final s in summaries) s.subjectId: s.subjectName};

    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    final totalAttended = summaries.fold<int>(0, (s, e) => s + e.attendedClasses);
    final totalHeld = summaries.fold<int>(0, (s, e) => s + e.totalClasses);
    final hasAnyHeld = totalHeld > 0;
    final overallPct = hasAnyHeld ? (totalAttended / totalHeld) * 100.0 : 0.0;
    final ringColor = !hasAnyHeld
        ? AppColors.adaptiveTextMuted(context)
        : (overallPct >= 75 ? AppColors.success : AppColors.destructive);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        AppDimensions.bottomNavClearance(context),
      ),
      children: [
        AppCard.standard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: hasAnyHeld ? (overallPct / 100.0).clamp(0.0, 1.0) : 0.0,
                      strokeWidth: 7,
                      strokeCap: StrokeCap.round,
                      color: ringColor,
                      backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                    ),
                    Center(
                      child: Text(
                        hasAnyHeld ? '${overallPct.toStringAsFixed(0)}%' : '—',
                        style: AppTypography.body.copyWith(
                          color: hasAnyHeld ? textPrimary : textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Overall Attendance',
                      style: AppTypography.title.copyWith(color: textPrimary, fontSize: 16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasAnyHeld
                          ? '$totalAttended / $totalHeld held classes attended across ${summaries.length} subject(s)'
                          : 'No classes logged yet across ${summaries.length} subject(s)',
                      style: AppTypography.caption.copyWith(color: textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (summaries.isEmpty)
          AppEmptyState(
            icon: Icons.fact_check_outlined,
            title: 'No subjects added yet',
            description: 'Add subjects in your workspace to log classes attended and missed.',
            actionText: 'Manage Subjects',
            onAction: () => context.push('/academic/subjects'),
          )
        else
          ...summaries.map((summary) {
            final color = AppColors.colorForSubject(
              hex: summary.colorHex,
              name: summary.subjectName,
            );
            final hasClasses = summary.totalClasses > 0;
            final statusColor = !hasClasses
                ? AppColors.adaptiveTextMuted(context)
                : (summary.isBelowTarget ? AppColors.destructive : AppColors.success);

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard.standard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 28,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            summary.subjectName,
                            style: AppTypography.title.copyWith(
                              color: textPrimary,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AppStatusPill(
                          label: hasClasses
                              ? '${summary.percentage.toStringAsFixed(1)}%'
                              : '—',
                          color: statusColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      [
                        'Attended ${summary.attendedClasses}',
                        'Missed ${summary.missedClasses}',
                        if (summary.cancelledClasses > 0)
                          'Cancelled ${summary.cancelledClasses}',
                        'Goal ${summary.targetPercent}%',
                      ].join(' • '),
                      style: AppTypography.caption.copyWith(color: textSecondary),
                    ),
                    if (hasClasses) ...[
                      const SizedBox(height: 4),
                      Text(
                        summary.isBelowTarget
                            ? 'Attend next ${summary.classesNeededForTarget} class(es) to reach ${summary.targetPercent}%'
                            : 'Can skip ${summary.safeBunksRemaining} class(es) and stay >= ${summary.targetPercent}%',
                        style: AppTypography.caption.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                            ),
                            onPressed: () =>
                                ref.read(attendanceProvider.notifier).mark(
                                      subjectId: summary.subjectId,
                                      status: AttendanceStatus.present,
                                    ),
                            icon: const Icon(Icons.check_rounded, size: 16),
                            label: const Text(
                              'Present',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                            ),
                            onPressed: () =>
                                ref.read(attendanceProvider.notifier).mark(
                                      subjectId: summary.subjectId,
                                      status: AttendanceStatus.absent,
                                    ),
                            icon: const Icon(Icons.close_rounded, size: 16),
                            label: const Text(
                              'Missed',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                            ),
                            onPressed: () =>
                                ref.read(attendanceProvider.notifier).mark(
                                      subjectId: summary.subjectId,
                                      status: AttendanceStatus.cancelled,
                                    ),
                            child: const Text(
                              'Cancelled',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),

        if (records.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'RECENT ATTENDANCE LOG',
            style: AppTypography.sectionHeader.copyWith(color: textSecondary),
          ),
          const SizedBox(height: 8),
          ...records.take(15).map((r) {
            final color = r.status == AttendanceStatus.present
                ? AppColors.success
                : (r.status == AttendanceStatus.absent
                    ? AppColors.destructive
                    : textSecondary);
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: AppCard.standard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bySubjectName[r.subjectId] ?? 'Subject',
                            style: AppTypography.body.copyWith(
                              color: textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${r.sessionDate.day}/${r.sessionDate.month}/${r.sessionDate.year}',
                            style: AppTypography.caption.copyWith(color: textSecondary),
                          ),
                        ],
                      ),
                    ),
                    AppStatusPill(label: r.status.label, color: color),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      onPressed: () =>
                          ref.read(attendanceProvider.notifier).deleteRecord(r.id),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}
