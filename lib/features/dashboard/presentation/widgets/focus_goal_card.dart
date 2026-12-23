import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/gamification/presentation/providers/gamification_provider.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';

/// Daily study progress bar, streak count, and 1-tap Pomodoro launcher.
class FocusGoalCard extends ConsumerWidget {
  final bool isCompact;

  const FocusGoalCard({super.key, this.isCompact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todayMinutes = ref.watch(todayStudyMinutesProvider);
    final goalMinutes =
        ref.watch(academicWorkspaceProvider.select((s) => s.dailyStudyGoalMinutes));
    final streak = ref.watch(gamificationProvider.select((s) => s.currentStreak));
    final progress = goalMinutes > 0 ? (todayMinutes / goalMinutes).clamp(0.0, 1.0) : 0.0;
    final textPrimary = AppColors.adaptiveTextPrimary(context);

    return AppCard.standard(
      padding: EdgeInsets.all(isCompact ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded, size: 18, color: AppColors.amber),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Daily Study Goal',
                  style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                ),
              ),
              AppStatusPill(
                label: '${streak}d streak',
                color: AppColors.amber,
                icon: Icons.local_fire_department_rounded,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$todayMinutes / $goalMinutes min focused today',
                      style: AppTypography.body.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                onPressed: () => context.go('/planner?tab=3'),
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: Text(isCompact ? 'Focus' : 'Start 25m'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
