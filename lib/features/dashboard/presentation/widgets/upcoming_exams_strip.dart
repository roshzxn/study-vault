import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';

/// Displays upcoming exam countdowns with days remaining & syllabus readiness bar.
class UpcomingExamsStrip extends ConsumerWidget {
  final bool isCompact;
  final bool autoHideEmpty;

  const UpcomingExamsStrip({
    super.key,
    this.isCompact = false,
    this.autoHideEmpty = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exams = (ref.watch(examsProvider).valueOrNull ?? const [])
        .where((e) => !e.isCompleted)
        .toList();
    if (autoHideEmpty && exams.isEmpty) {
      return const SizedBox.shrink();
    }
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppCard.standard(
      padding: EdgeInsets.all(isCompact ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.timer_outlined, size: 18, color: AppColors.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Exam Countdowns',
                  style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/exam/setup'),
                child: const Text('+ Add'),
              ),
              TextButton(
                onPressed: () => context.go('/planner?tab=2'),
                child: const Text('All'),
              ),
            ],
          ),
          if (exams.isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'No upcoming exams yet. Add an exam date for live countdowns & prep plans.',
              style: AppTypography.bodySmall.copyWith(color: textSecondary),
            ),
          ] else ...[
            const SizedBox(height: 8),
            SizedBox(
              height: isCompact ? 86 : 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: exams.take(6).length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final exam = exams[idx];
                  final days = exam.daysRemaining;
                  final urgentColor = days <= 3
                      ? AppColors.destructive
                      : (days <= 10 ? AppColors.warning : AppColors.primaryLight);
                  return SizedBox(
                    width: isCompact ? 168 : 196,
                    child: AppCard.interactive(
                      padding: const EdgeInsets.all(12),
                      onTap: () => context.push('/exam/plan', extra: exam),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  exam.subject,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption.copyWith(
                                    color: urgentColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              AppStatusPill(
                                label: days <= 0 ? 'Today' : '${days}d',
                                color: urgentColor,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            exam.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body.copyWith(
                              color: textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (!isCompact) ...[
                            const Spacer(),
                            Row(
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: (exam.syllabusPercent / 100.0).clamp(0.0, 1.0),
                                      minHeight: 5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${exam.syllabusPercent}%',
                                  style: AppTypography.caption.copyWith(color: textSecondary),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
