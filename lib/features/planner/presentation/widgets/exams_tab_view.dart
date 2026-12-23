import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import '../providers/planner_providers.dart';

/// Exam Countdown tab with Upcoming vs Completed filters, subject filter, and persisted prep plans.
class ExamsTabView extends ConsumerStatefulWidget {
  const ExamsTabView({super.key});

  @override
  ConsumerState<ExamsTabView> createState() => _ExamsTabViewState();
}

class _ExamsTabViewState extends ConsumerState<ExamsTabView> {
  bool _showCompleted = false;
  String? _subjectFilter;

  @override
  Widget build(BuildContext context) {
    final examsAsync = ref.watch(examsProvider);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return examsAsync.when(
      loading: () => const AppLoadingState(message: 'Loading exams...'),
      error: (e, _) => AppErrorState(
        message: '$e',
        onRetry: () => ref.read(examsProvider.notifier).refresh(),
      ),
      data: (allExams) {
        final subjectNames = allExams.map((e) => e.subject).toSet().toList();
        final filtered = allExams.where((e) {
          if (e.isCompleted != _showCompleted) return false;
          if (_subjectFilter != null && e.subject != _subjectFilter) return false;
          return true;
        }).toList();

        return ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            AppDimensions.bottomNavClearance(context),
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: AppSegmentedControl.fromLabels<bool>(
                    groupValue: _showCompleted,
                    labels: {
                      false: 'Upcoming (${allExams.where((e) => !e.isCompleted).length})',
                      true: 'Done (${allExams.where((e) => e.isCompleted).length})',
                    },
                    onValueChanged: (v) {
                      if (v != null) setState(() => _showCompleted = v);
                    },
                  ),
                ),
                if (filtered.isNotEmpty || _showCompleted) ...[
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(shape: const StadiumBorder()),
                    onPressed: () => context.push('/exam/setup'),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Exam'),
                  ),
                ],
              ],
            ),
            if (subjectNames.length > 1) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('All Subjects'),
                        selected: _subjectFilter == null,
                        onSelected: (_) => setState(() => _subjectFilter = null),
                      ),
                    ),
                    ...subjectNames.map(
                      (sub) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(sub),
                          selected: _subjectFilter == sub,
                          onSelected: (_) => setState(() => _subjectFilter = sub),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (filtered.isEmpty)
              AppEmptyState(
                icon: Icons.event_available_rounded,
                title: _showCompleted ? 'No completed exams yet' : 'No upcoming exams',
                description: _showCompleted
                    ? 'Mark finished exams as completed to archive them here.'
                    : 'Schedule an exam date to start a countdown and daily revision plan.',
                actionText: _showCompleted ? null : 'Schedule Exam',
                onAction: _showCompleted ? null : () => context.push('/exam/setup'),
              )
            else
              ...filtered.map((exam) {
                final days = exam.daysRemaining;
                final urgencyColor = exam.isCompleted
                    ? AppColors.success
                    : (days <= 3
                        ? AppColors.destructive
                        : (days <= 10 ? AppColors.warning : AppColors.primaryLight));
                final countdownText = exam.isCompleted
                    ? 'Completed'
                    : (days < 0
                        ? 'Past due'
                        : (days == 0 ? 'Exam Today' : '$days day${days == 1 ? '' : 's'} left'));

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard.interactive(
                    padding: const EdgeInsets.all(14),
                    onTap: () => context.push('/exam/plan', extra: exam),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    exam.subject,
                                    style: AppTypography.caption.copyWith(
                                      color: urgencyColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    exam.title,
                                    style: AppTypography.title.copyWith(
                                      color: textPrimary,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            AppStatusPill(label: countdownText, color: urgencyColor),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          [
                            '${exam.targetDate.day}/${exam.targetDate.month}/${exam.targetDate.year}',
                            if (exam.examTime?.isNotEmpty ?? false) exam.examTime!,
                            if (exam.room?.isNotEmpty ?? false) 'Room ${exam.room!}',
                            if (!exam.isCompleted)
                              'Remind ${exam.reminderDaysBefore}d before',
                          ].join(' • '),
                          style: AppTypography.caption.copyWith(color: textSecondary),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(5),
                                child: LinearProgressIndicator(
                                  value: (exam.syllabusPercent / 100.0).clamp(0.0, 1.0),
                                  minHeight: 7,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${exam.syllabusPercent}% prep',
                              style: AppTypography.caption.copyWith(color: textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            TextButton.icon(
                              onPressed: () =>
                                  ref.read(examsProvider.notifier).toggleCompleted(exam),
                              icon: Icon(
                                exam.isCompleted
                                    ? Icons.undo_rounded
                                    : Icons.check_circle_outline_rounded,
                                size: 17,
                              ),
                              label: Text(exam.isCompleted ? 'Reopen' : 'Mark Completed'),
                            ),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () => context.push('/exam/plan', extra: exam),
                              icon: const Icon(Icons.route_outlined, size: 17),
                              label: const Text('Prep Plan'),
                            ),
                            IconButton(
                              tooltip: 'Delete exam',
                              icon: const Icon(Icons.delete_outline_rounded, size: 18),
                              onPressed: () =>
                                  ref.read(examsProvider.notifier).deleteExam(exam.id),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}
