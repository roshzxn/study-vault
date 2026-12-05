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
    final overallPct = totalHeld == 0 ? 100.0 : (totalAttended / totalHeld) * 100.0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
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
                      value: (overallPct / 100.0).clamp(0.0, 1.0),
                      strokeWidth: 7,
                      color: overallPct >= 75 ? AppColors.success : AppColors.destructive,
                      backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                    ),
                    Center(
                      child: Text(
                        '${overallPct.toStringAsFixed(0)}%',
                        style: AppTypography.body.copyWith(
                          color: textPrimary,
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
                      '$totalAttended / $totalHeld held classes attended across ${summaries.length} subject(s)',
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
            final statusColor =
                summary.isBelowTarget ? AppColors.destructive : AppColors.success;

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
                        AppStatusPill(
                          label: '${summary.percentage.toStringAsFixed(1)}%',
                          color: statusColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Attended: ${summary.attendedClasses} • Missed: ${summary.missedClasses} • Cancelled: ${summary.cancelledClasses} • Goal: ${summary.targetPercent}%',
                      style: AppTypography.caption.copyWith(color: textSecondary),
                    ),
                    if (summary.totalClasses > 0) ...[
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
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: () => ref.read(attendanceProvider.notifier).mark(
                                subjectId: summary.subjectId,
                                status: AttendanceStatus.present,
                              ),
                          icon: const Icon(Icons.check_rounded, size: 17),
                          label: const Text('Present'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => ref.read(attendanceProvider.notifier).mark(
                                subjectId: summary.subjectId,
                                status: AttendanceStatus.absent,
                              ),
                          icon: const Icon(Icons.close_rounded, size: 17),
                          label: const Text('Missed'),
                        ),
                        OutlinedButton(
                          onPressed: () => ref.read(attendanceProvider.notifier).mark(
                                subjectId: summary.subjectId,
                                status: AttendanceStatus.cancelled,
                              ),
                          child: const Text('Cancelled'),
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
