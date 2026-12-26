import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/domain/models/academic_subject_entity.dart';
import 'package:study_vault/features/planner/domain/models/attendance_record.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
import 'package:study_vault/features/tasks/presentation/providers/tasks_provider.dart';

/// Overview & Attendance tab inside [SubjectDetailScreen].
class SubjectOverviewTab extends ConsumerWidget {
  final AcademicSubjectEntity subject;

  const SubjectOverviewTab({super.key, required this.subject});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final color = AppColors.colorForSubject(hex: subject.colorHex, name: subject.name);

    final tasks = ref
        .watch(tasksProvider)
        .tasks
        .where((t) => t.subjectId == subject.id)
        .toList();
    final pendingTasks = tasks.where((t) => !t.isCompleted).toList();

    final exams = (ref.watch(examsProvider).valueOrNull ?? const [])
        .where((e) =>
            e.subjectId == subject.id ||
            e.subject.toLowerCase() == subject.name.toLowerCase())
        .toList();

    final timetable = (ref.watch(timetableProvider).valueOrNull ?? const [])
        .where((t) =>
            t.subjectId == subject.id ||
            t.title.toLowerCase() == subject.name.toLowerCase())
        .toList();

    final sessions = (ref.watch(studySessionsProvider).valueOrNull ?? const [])
        .where((s) => s.subjectId == subject.id)
        .toList();
    final totalFocusMins =
        sessions.fold<int>(0, (sum, s) => sum + s.actualMinutes);

    final summaries = ref.watch(subjectAttendanceSummariesProvider);
    final summary = summaries.cast<SubjectAttendanceSummary?>().firstWhere(
          (a) => a?.subjectId == subject.id,
          orElse: () => SubjectAttendanceSummary(
            subjectId: subject.id,
            subjectName: subject.name,
            targetPercent: subject.targetAttendancePercent,
          ),
        )!;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        // Subject Metadata Card
        AppCard.standard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 12,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject.name,
                          style: AppTypography.title.copyWith(color: textPrimary),
                        ),
                        Text(
                          [
                            if (subject.code?.isNotEmpty ?? false) subject.code!,
                            if (subject.credits > 0) '${subject.credits} credits',
                            'Target ${subject.targetAttendancePercent}% att.',
                          ].join(' • '),
                          style: AppTypography.caption.copyWith(color: textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if ((subject.teacherName?.isNotEmpty ?? false) ||
                  (subject.room?.isNotEmpty ?? false)) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    if (subject.teacherName?.isNotEmpty ?? false)
                      AppStatusPill(
                        label: subject.teacherName!,
                        color: color,
                        icon: Icons.person_outline_rounded,
                      ),
                    if (subject.room?.isNotEmpty ?? false)
                      AppStatusPill(
                        label: 'Room ${subject.room!}',
                        color: AppColors.info,
                        icon: Icons.meeting_room_outlined,
                      ),
                    AppStatusPill(
                      label: '${totalFocusMins}m studied',
                      color: AppColors.amber,
                      icon: Icons.timer_outlined,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Attendance Card
        AppCard.standard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.fact_check_outlined, size: 18, color: AppColors.success),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Attendance Tracker',
                      style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                    ),
                  ),
                  AppStatusPill(
                    label: '${summary.percentage.toStringAsFixed(0)}%',
                    color: summary.isBelowTarget ? AppColors.destructive : AppColors.success,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Attended ${summary.attendedClasses} • Missed ${summary.missedClasses} • Target ${summary.targetPercent}%',
                style: AppTypography.caption.copyWith(color: textSecondary),
              ),
              if (summary.totalClasses > 0) ...[
                const SizedBox(height: 4),
                Text(
                  summary.isBelowTarget
                      ? 'Attend next ${summary.classesNeededForTarget} class(es) consecutively to hit ${summary.targetPercent}%.'
                      : 'Safe cushion: ${summary.safeBunksRemaining} class(es) can be skipped above target.',
                  style: AppTypography.caption.copyWith(
                    color: summary.isBelowTarget
                        ? AppColors.destructiveLight
                        : AppColors.success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => ref.read(attendanceProvider.notifier).mark(
                          subjectId: subject.id,
                          status: AttendanceStatus.present,
                        ),
                    icon: const Icon(Icons.check_rounded, size: 17),
                    label: const Text('Present'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => ref.read(attendanceProvider.notifier).mark(
                          subjectId: subject.id,
                          status: AttendanceStatus.absent,
                        ),
                    icon: const Icon(Icons.close_rounded, size: 17),
                    label: const Text('Missed'),
                  ),
                  OutlinedButton(
                    onPressed: () => ref.read(attendanceProvider.notifier).mark(
                          subjectId: subject.id,
                          status: AttendanceStatus.cancelled,
                        ),
                    child: const Text('Cancelled'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Subject Tasks
        AppCard.standard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.check_circle_outline_rounded, size: 18, color: AppColors.primaryLight),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tasks & Assignments (${pendingTasks.length})',
                      style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.go('/tasks?action=add&subjectId=${subject.id}'),
                    child: const Text('+ Add'),
                  ),
                ],
              ),
              if (pendingTasks.isEmpty)
                Text(
                  'No pending tasks linked to ${subject.name}.',
                  style: AppTypography.bodySmall.copyWith(color: textSecondary),
                )
              else
                ...pendingTasks.map(
                  (t) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: IconButton(
                      icon: const Icon(Icons.radio_button_unchecked_rounded),
                      onPressed: () => ref.read(tasksProvider.notifier).toggleTask(t),
                    ),
                    title: Text(t.title, style: AppTypography.body),
                    subtitle: t.dueDate != null
                        ? Text(
                            'Due ${t.dueDate!.day}/${t.dueDate!.month}',
                            style: AppTypography.caption.copyWith(color: textSecondary),
                          )
                        : null,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Schedule & Exams
        AppCard.standard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.event_note_rounded, size: 18, color: AppColors.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Classes (${timetable.length}) & Exams (${exams.length})',
                      style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.go('/planner?tab=0'),
                    child: const Text('Planner'),
                  ),
                ],
              ),
              if (timetable.isEmpty && exams.isEmpty)
                Text(
                  'No classes or exams linked yet.',
                  style: AppTypography.bodySmall.copyWith(color: textSecondary),
                )
              else ...[
                ...timetable.map(
                  (slot) => Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${slot.dayShortName} • ${slot.timeRangeFormatted}${slot.room != null ? ' • Room ${slot.room}' : ''}',
                      style: AppTypography.bodySmall.copyWith(color: textPrimary),
                    ),
                  ),
                ),
                ...exams.map(
                  (ex) => Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Exam: ${ex.title}',
                            style: AppTypography.bodySmall.copyWith(color: textPrimary),
                          ),
                        ),
                        AppStatusPill(
                          label: ex.isCompleted ? 'Done' : '${ex.daysRemaining}d left',
                          color: ex.isCompleted ? AppColors.success : AppColors.warning,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Study & AI tab inside [SubjectDetailScreen].
class SubjectStudyAiTab extends StatelessWidget {
  final AcademicSubjectEntity subject;

  const SubjectStudyAiTab({super.key, required this.subject});

  @override
  Widget build(BuildContext context) {
    final topic = Uri.encodeComponent(subject.name);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        AppCard.interactive(
          padding: const EdgeInsets.all(AppSpacing.md),
          onTap: () => context.go('/planner?tab=3&subjectId=${subject.id}'),
          child: Row(
            children: [
              const Icon(Icons.timer_outlined, color: AppColors.success, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Start Pomodoro Focus', style: AppTypography.title.copyWith(color: textPrimary)),
                    Text('Run a 25m or 50m study session for ${subject.name}',
                        style: AppTypography.caption.copyWith(color: textSecondary)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard.interactive(
          padding: const EdgeInsets.all(AppSpacing.md),
          onTap: () => context.push('/study/learn/$topic'),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: AppColors.primaryLight, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Ask Subject AI Tutor', style: AppTypography.title.copyWith(color: textPrimary)),
                    Text('Ask grounded questions over your ${subject.name} notes & PDFs',
                        style: AppTypography.caption.copyWith(color: textSecondary)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard.interactive(
          padding: const EdgeInsets.all(AppSpacing.md),
          onTap: () => context.push('/study/flashcards/$topic'),
          child: Row(
            children: [
              const Icon(Icons.style_outlined, color: AppColors.amber, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Practice Flashcards (SM-2)', style: AppTypography.title.copyWith(color: textPrimary)),
                    Text('Spaced repetition review deck for ${subject.name}',
                        style: AppTypography.caption.copyWith(color: textSecondary)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard.interactive(
          padding: const EdgeInsets.all(AppSpacing.md),
          onTap: () => context.push('/study/quiz/$topic'),
          child: Row(
            children: [
              const Icon(Icons.quiz_outlined, color: AppColors.info, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Generate Practice Quiz', style: AppTypography.title.copyWith(color: textPrimary)),
                    Text('Test mastery on ${subject.name}',
                        style: AppTypography.caption.copyWith(color: textSecondary)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ],
    );
  }
}
