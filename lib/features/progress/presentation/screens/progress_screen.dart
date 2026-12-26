import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
import '../providers/progress_provider.dart';

class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(topicProgressProvider);
    final generalStats = ref.watch(studyStatsProvider);

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppTopBar(
        title: 'Study Analytics & Mastery',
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
                  context.go('/profile');
                }
              },
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSummaryCard(context, generalStats),
            const SizedBox(height: AppSpacing.md),
            _buildPlannerMetricsCard(context, ref),
            const SizedBox(height: AppSpacing.xl),

            Text(
              'Topic Mastery',
              style: AppTypography.headline.copyWith(fontSize: 18),
            ),
            const SizedBox(height: AppSpacing.sm),

            statsAsync.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (err, stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Error loading progress: $err', style: const TextStyle(color: AppColors.error)),
                ),
              ),
              data: (stats) => stats.isEmpty
                  ? Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: AppColors.adaptiveSurface(context),
                        borderRadius: AppRadius.card,
                        border: Border.all(color: AppColors.adaptiveBorder(context), width: AppBorders.subtleWidth),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.psychology_outlined, size: 40, color: AppColors.adaptiveTextMuted(context)),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'No topic progress recorded yet.',
                            style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Practice flashcards or take quizzes to track topic mastery and accuracy!',
                            textAlign: TextAlign.center,
                            style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextSecondary(context)),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      children: stats.map((stat) => _buildTopicRow(context, stat)).toList(),
                    ),
            ),

            const SizedBox(height: AppSpacing.xl),

            Row(
              children: [
                const Icon(Icons.warning_amber_rounded, size: 20, color: AppColors.amber),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'Weak Areas & Focus Topics',
                  style: AppTypography.headline.copyWith(fontSize: 18),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            ...((generalStats['weakTopics'] as List<String>?)?.isEmpty ?? true)
                ? [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.adaptiveSurface(context),
                        borderRadius: AppRadius.card,
                        border: Border.all(color: AppColors.adaptiveBorder(context), width: AppBorders.subtleWidth),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline_rounded, color: AppColors.emerald, size: 22),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'No weak areas identified! Outstanding mastery across topics.',
                              style: AppTypography.bodySmall.copyWith(color: AppColors.adaptiveTextSecondary(context)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ]
                : (generalStats['weakTopics'] as List<String>).map(
                    (topic) => Container(
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.card,
                        border: Border.all(color: AppColors.amber.withValues(alpha: 0.3)),
                      ),
                      child: Material(
                        color: AppColors.adaptiveSurface(context),
                        borderRadius: AppRadius.card,
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          leading: const Icon(Icons.priority_high_rounded, color: AppColors.amber),
                          title: Text(topic, style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            'Recommended for practice review',
                            style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(context)),
                          ),
                          trailing: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.amber.withValues(alpha: 0.15),
                              foregroundColor: AppColors.amber,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                            icon: const Icon(Icons.auto_stories_rounded, size: 14),
                            label: const Text('Review', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            onPressed: () => context.push('/study/${Uri.encodeComponent(topic)}'),
                          ),
                        ),
                      ),
                    ),
                  ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildPlannerMetricsCard(BuildContext context, WidgetRef ref) {
    final todayMinutes = ref.watch(todayStudyMinutesProvider);
    final sessions = ref.watch(studySessionsProvider).valueOrNull ?? const [];
    final monthMinutes = sessions.fold<int>(0, (s, e) => s + e.actualMinutes);
    final attendance = ref.watch(subjectAttendanceSummariesProvider);
    final held = attendance.fold<int>(0, (s, e) => s + e.totalClasses);
    final attended = attendance.fold<int>(0, (s, e) => s + e.attendedClasses);
    final attPct = held == 0 ? 100.0 : (attended / held) * 100.0;
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppCard.standard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${todayMinutes}m', style: AppTypography.title.copyWith(color: textPrimary)),
                Text('Focused Today', style: AppTypography.caption.copyWith(color: textSecondary)),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${(monthMinutes / 60).toStringAsFixed(1)}h',
                    style: AppTypography.title.copyWith(color: textPrimary)),
                Text('30-Day Study', style: AppTypography.caption.copyWith(color: textSecondary)),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${attPct.toStringAsFixed(0)}%',
                    style: AppTypography.title.copyWith(
                      color: attPct < 75 ? AppColors.destructive : AppColors.success,
                    )),
                Text('Attendance Avg', style: AppTypography.caption.copyWith(color: textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(BuildContext context, Map<String, dynamic> stats) {
    final double accuracy = (stats['avgAccuracy'] as num?)?.toDouble() ?? 0.0;
    final int totalQuestions = stats['totalQuestions'] as int? ?? 0;
    final int streak = stats['streak'] as int? ?? 1;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurface(context),
        borderRadius: AppRadius.card,
        border: Border.all(color: AppColors.adaptiveBorder(context)),
        boxShadow: AppElevation.subtle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Overall Accuracy',
                style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextSecondary(context), fontWeight: FontWeight.w600),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.adaptiveSurfaceSecondary(context),
                  borderRadius: AppRadius.chip,
                  border: Border.all(color: AppColors.adaptiveBorder(context)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.local_fire_department_rounded, size: 14, color: AppColors.amber),
                    const SizedBox(width: 4),
                    Text(
                      '$streak day streak',
                      style: AppTypography.caption.tabular.copyWith(color: AppColors.adaptiveTextPrimary(context), fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${(accuracy * 100).toStringAsFixed(1)}%',
            style: AppTypography.display.tabular.copyWith(
              color: AppColors.adaptiveTextPrimary(context),
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Across $totalQuestions practice questions answered',
            style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildTopicRow(BuildContext context, TopicStat stat) {
    final percent = (stat.accuracy * 100).toInt();
    final Color barColor = percent >= 80
        ? AppColors.emerald
        : (percent >= 50 ? AppColors.primaryLight : AppColors.amber);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: AppPressable(
        backgroundColor: AppColors.adaptiveSurface(context),
        border: Border.all(color: AppColors.adaptiveBorder(context)),
        borderRadius: AppRadius.card,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        onTap: () => context.push('/study/${Uri.encodeComponent(stat.topic)}'),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stat.topic,
                    style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: stat.accuracy.clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                      valueColor: AlwaysStoppedAnimation<Color>(barColor),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: barColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$percent%',
                style: AppTypography.caption.tabular.copyWith(
                  color: barColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
