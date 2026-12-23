import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/planner/domain/models/exam_goal_item.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';

/// Persisted Exam Countdown & Day-by-Day Study Plan screen.
class ExamPlanScreen extends ConsumerStatefulWidget {
  final ExamGoalItem? exam;
  final List<Map<String, dynamic>>? initialDays;
  final String? initialExamTitle;
  final String? initialSubject;

  const ExamPlanScreen({
    super.key,
    this.exam,
    this.initialDays,
    this.initialExamTitle,
    this.initialSubject,
  });

  @override
  ConsumerState<ExamPlanScreen> createState() => _ExamPlanScreenState();
}

class _ExamPlanScreenState extends ConsumerState<ExamPlanScreen> {
  ExamGoalItem? _exam;
  StudyPlan? _plan;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_isLoading && mounted) {
      setState(() => _isLoading = true);
    }
    try {
      // Support direct initialDays callers while using shared StudyPlan UI.
      if (widget.exam == null &&
          widget.initialDays != null &&
          widget.initialDays!.isNotEmpty) {
        final subj = widget.initialSubject ?? 'Exam Prep';
        final title = widget.initialExamTitle ?? '$subj Exam';
        final now = DateTime.now();
        final items = widget.initialDays!
            .asMap()
            .entries
            .map((entry) {
              final d = entry.value;
              return StudyPlanItem(
                day: (d['day'] as num?)?.toInt() ?? (entry.key + 1),
                topic: d['topic']?.toString() ?? 'Topic ${entry.key + 1}',
                goal: d['subtopics']?.toString() ?? d['goal']?.toString() ?? '',
                suggestedActivity:
                    d['duration'] != null ? 'Target: ${d['duration']}' : '',
                revisionCheckpoint: d['priority']?.toString() ?? '',
                isCompleted: d['completed'] == true || d['isCompleted'] == true,
              );
            })
            .toList();
        if (mounted) {
          setState(() {
            _exam = ExamGoalItem(
              id: 'adhoc_${now.millisecondsSinceEpoch}',
              title: title,
              subject: subj,
              targetDate: now.add(Duration(days: items.length)),
              createdAt: now,
            );
            _plan = StudyPlan(
              id: 'adhoc_plan',
              title: title,
              subject: subj,
              items: items,
              totalDays: items.length,
            );
            _isLoading = false;
          });
        }
        return;
      }

      final repo = ref.read(examPlannerRepositoryProvider);
      var loaded = await repo.loadExamAndPlan(exam: widget.exam);
      var exam = loaded.exam;
      if (exam == null) {
        final all = ref.read(examsProvider).valueOrNull ?? const <ExamGoalItem>[];
        if (all.isNotEmpty) {
          exam = all.first;
        }
      }

      if (exam == null) {
        if (mounted) {
          setState(() {
            _exam = null;
            _plan = null;
            _isLoading = false;
          });
        }
        return;
      }

      var plan = loaded.plan;
      final generatedNow = plan == null;
      plan ??= repo.buildDeterministicPrepPlan(exam);

      if (mounted) {
        setState(() {
          _exam = exam;
          _plan = plan;
          _isLoading = false;
        });
      }

      if (generatedNow) {
        final targetExam = exam;
        final generatedPlan = plan;
        unawaited(
          repo.savePrepPlan(exam: targetExam, plan: generatedPlan).catchError((_) {}),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleDayCompleted(int idx) async {
    final exam = _exam;
    final plan = _plan;
    if (exam == null || plan == null || idx < 0 || idx >= plan.items.length) {
      return;
    }

    final updatedItems = List<StudyPlanItem>.from(plan.items);
    final old = updatedItems[idx];
    final nextDone = !old.isCompleted;
    updatedItems[idx] = StudyPlanItem(
      day: old.day,
      topic: old.topic,
      goal: old.goal,
      suggestedActivity: old.suggestedActivity,
      revisionCheckpoint: old.revisionCheckpoint,
      isCompleted: nextDone,
    );
    final nextPlan = StudyPlan(
      id: plan.id,
      title: plan.title,
      subject: plan.subject,
      items: updatedItems,
      totalDays: plan.totalDays,
      createdAt: plan.createdAt,
    );

    setState(() => _plan = nextPlan);
    if (nextDone) {
      await LocalDbService.instance.recordStudyAction('exam_milestone');
    }
    if (!exam.id.startsWith('adhoc_')) {
      await ref.read(examsProvider.notifier).savePrepPlan(exam, nextPlan);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    if (_isLoading) {
      return const AppGlassBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppTopBar(title: 'Exam Prep Plan'),
          body: AppLoadingState(message: 'Loading study roadmap...'),
        ),
      );
    }

    if (_exam == null || _plan == null) {
      return AppGlassBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: const AppTopBar(title: 'Exam Prep Plan'),
          body: AppEmptyState(
            icon: Icons.event_note_rounded,
            title: 'No exam selected yet',
            description: 'Schedule an exam to track countdowns and your daily revision milestones.',
            actionText: 'Schedule Exam',
            onAction: () => context.pushReplacement('/exam/setup'),
          ),
        ),
      );
    }

    final exam = _exam!;
    final plan = _plan!;
    final completed = plan.items.where((i) => i.isCompleted).length;
    final total = plan.items.length;
    final progress = total == 0 ? 0.0 : completed / total;
    final pct = (progress * 100).round();
    final daysLeft = exam.daysRemaining;

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppTopBar(
        title: exam.subject,
        actions: [
          IconButton(
            tooltip: 'Schedule another exam',
            icon: const Icon(Icons.add_rounded),
            onPressed: () => context.push('/exam/setup'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppDimensions.contentMaxWidth),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              AppCard.standard(
                padding: const EdgeInsets.all(16),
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
                                exam.title,
                                style: AppTypography.title.copyWith(
                                  color: textPrimary,
                                  fontSize: 18,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                [
                                  '${exam.targetDate.day}/${exam.targetDate.month}/${exam.targetDate.year}',
                                  if (exam.examTime?.isNotEmpty ?? false) exam.examTime!,
                                  if (exam.room?.isNotEmpty ?? false) 'Room ${exam.room!}',
                                ].join(' • '),
                                style: AppTypography.caption.copyWith(color: textSecondary),
                              ),
                            ],
                          ),
                        ),
                        AppStatusPill(
                          label: exam.isCompleted
                              ? 'Completed'
                              : (daysLeft <= 0 ? 'Today' : '${daysLeft}d left'),
                          color: exam.isCompleted ? AppColors.success : AppColors.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 8,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '$pct% Done',
                          style: AppTypography.caption.copyWith(
                            color: textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    if (!exam.id.startsWith('adhoc_')) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () async {
                              await ref
                                  .read(examsProvider.notifier)
                                  .toggleCompleted(exam);
                              await _load();
                            },
                            icon: Icon(
                              exam.isCompleted
                                  ? Icons.undo_rounded
                                  : Icons.check_circle_outline_rounded,
                              size: 17,
                            ),
                            label: Text(exam.isCompleted ? 'Reopen Exam' : 'Mark Completed'),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () => context.go(
                              '/planner?tab=3${exam.subjectId != null ? '&subjectId=${exam.subjectId}' : ''}',
                            ),
                            icon: const Icon(Icons.timer_outlined, size: 17),
                            label: const Text('Start Focus'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'DAILY REVISION ROADMAP',
                style: AppTypography.sectionHeader.copyWith(color: textSecondary),
              ),
              const SizedBox(height: 8),
              ...List.generate(plan.items.length, (idx) {
                final day = plan.items[idx];
                final encodedTopic = Uri.encodeComponent(day.topic);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard.standard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => _toggleDayCompleted(idx),
                              child: CircleAvatar(
                                radius: 14,
                                backgroundColor: day.isCompleted
                                    ? AppColors.success
                                    : AppColors.primary.withValues(alpha: 0.16),
                                child: day.isCompleted
                                    ? const Icon(Icons.check, size: 16, color: Colors.white)
                                    : Text(
                                        '${day.day}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primaryLight,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    day.topic,
                                    style: AppTypography.body.copyWith(
                                      color: textPrimary,
                                      fontWeight: FontWeight.w600,
                                      decoration: day.isCompleted
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  if (day.goal.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      day.goal,
                                      style: AppTypography.caption.copyWith(color: textSecondary),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () => context.push('/study/learn/$encodedTopic'),
                              icon: const Icon(Icons.auto_awesome_outlined, size: 15),
                              label: const Text('AI Tutor'),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () => context.push('/study/flashcards/$encodedTopic'),
                              icon: const Icon(Icons.style_outlined, size: 15),
                              label: const Text('Flashcards'),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () => context.push('/study/quiz/$encodedTopic'),
                              icon: const Icon(Icons.quiz_outlined, size: 15),
                              label: const Text('Quiz'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
