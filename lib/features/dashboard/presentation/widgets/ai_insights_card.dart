import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';

/// Displays workload intelligence, priority suggestion, and quick jump to AI Tutor.
class AiInsightsCard extends ConsumerWidget {
  final bool isCompact;

  const AiInsightsCard({super.key, this.isCompact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insights = ref.watch(academicInsightsProvider);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final workloadColor = insights.workloadScore >= 70
        ? AppColors.warning
        : (insights.workloadScore >= 35 ? AppColors.info : AppColors.success);

    return AppCard.standard(
      padding: EdgeInsets.all(isCompact ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, size: 18, color: AppColors.primaryLight),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Academic Insights',
                  style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                ),
              ),
              AppStatusPill(
                label: '${insights.workloadLevel} (${insights.workloadScore}%)',
                color: workloadColor,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            insights.headline,
            style: AppTypography.body.copyWith(
              color: textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (!isCompact) ...[
            const SizedBox(height: 4),
            Text(
              insights.suggestion,
              style: AppTypography.bodySmall.copyWith(color: textSecondary),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  onPressed: () => context.push('/ai'),
                  icon: const Icon(Icons.smart_toy_outlined, size: 17),
                  label: const Text('Ask AI Tutor'),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  onPressed: () => context.go('/planner?tab=3'),
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 17),
                  label: Text('Focus ${insights.recommendedDailyFocusMinutes}m goal'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
