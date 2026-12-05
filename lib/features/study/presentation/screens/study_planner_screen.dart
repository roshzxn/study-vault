import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';

/// Focused Exam Countdown & Spaced Repetition Study Planner view.
/// Supports [embedded] mode inside [StudyToolsScreen] and standalone rendering,
/// while `/planner` hosts the full 5-tab [PlannerHubScreen].
class StudyPlannerScreen extends ConsumerStatefulWidget {
  final bool embedded;
  final int initialTab;
  final bool openCreate;
  final String? initialSubjectId;

  const StudyPlannerScreen({
    super.key,
    this.embedded = false,
    this.initialTab = 0,
    this.openCreate = false,
    this.initialSubjectId,
  });

  @override
  ConsumerState<StudyPlannerScreen> createState() => _StudyPlannerScreenState();
}

class _StudyPlannerScreenState extends ConsumerState<StudyPlannerScreen> {
  int _dueFlashcards = 0;

  @override
  void initState() {
    super.initState();
    _loadDueCount();
  }

  Future<void> _loadDueCount() async {
    try {
      final due = await LocalDbService.instance.getDueFlashcards();
      if (mounted) {
        setState(() => _dueFlashcards = due.length);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final exams = ref.watch(examsProvider).valueOrNull ?? const [];
    final upcoming = exams.where((e) => !e.isCompleted).toList();
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.embedded) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Study Planner',
                  style: AppTypography.title.copyWith(
                    color: textPrimary,
                    fontSize: 18,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => context.go('/planner'),
                icon: const Icon(Icons.calendar_view_week_rounded, size: 17),
                label: const Text('Full Planner'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
        ],

        // Spaced Repetition Due Card
        AppCard.interactive(
          padding: const EdgeInsets.all(14),
          onTap: () => context.push('/study/flashcards/Review'),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.style_rounded, color: AppColors.primaryLight),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Spaced Repetition Due',
                      style: AppTypography.body.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _dueFlashcards == 0
                          ? 'All due flashcards reviewed today'
                          : '$_dueFlashcards flashcards ready for SM-2 recall',
                      style: AppTypography.caption.copyWith(color: textSecondary),
                    ),
                  ],
                ),
              ),
              AppStatusPill(
                label: '$_dueFlashcards due',
                color: _dueFlashcards > 0 ? AppColors.warning : AppColors.success,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        Row(
          children: [
            Expanded(
              child: Text(
                'UPCOMING EXAMS & PREP PLANS',
                style: AppTypography.sectionHeader.copyWith(color: textSecondary),
              ),
            ),
            TextButton.icon(
              onPressed: () => context.push('/exam/setup'),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('New Exam'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),

        if (upcoming.isEmpty)
          AppCard.standard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No active exams scheduled',
                  style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  'Create an exam countdown to generate day-by-day revision milestones and AI prep sessions.',
                  style: AppTypography.caption.copyWith(color: textSecondary),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    FilledButton.icon(
                      onPressed: () => context.push('/exam/setup'),
                      icon: const Icon(Icons.event_note_rounded, size: 17),
                      label: const Text('Schedule Exam'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/planner?tab=3'),
                      icon: const Icon(Icons.timer_outlined, size: 17),
                      label: const Text('Focus Timer'),
                    ),
                  ],
                ),
              ],
            ),
          )
        else
          ...upcoming.map((exam) {
            final days = exam.daysRemaining;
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
                                exam.title,
                                style: AppTypography.body.copyWith(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                exam.subject,
                                style: AppTypography.caption.copyWith(color: textSecondary),
                              ),
                            ],
                          ),
                        ),
                        AppStatusPill(
                          label: days <= 0 ? 'Today' : '${days}d left',
                          color: days <= 3 ? AppColors.destructive : AppColors.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: (exam.syllabusPercent / 100.0).clamp(0.0, 1.0),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );

    if (widget.embedded) {
      return content;
    }

    return Scaffold(
      backgroundColor: AppColors.adaptiveBackground(context),
      appBar: const AppTopBar(title: 'Study Planner'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppDimensions.contentMaxWidth),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
