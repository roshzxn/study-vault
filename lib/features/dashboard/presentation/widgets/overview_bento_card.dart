import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';

/// Today Overview Bento grid: Classes Today, Pending Tasks, Next Exam, Focus Progress.
class OverviewBentoCard extends StatelessWidget {
  final int todayClassesCount;
  final int pendingTasksCount;
  final int overdueTasksCount;
  final int? nearestExamDays;
  final String? nearestExamTitle;
  final int todayFocusMinutes;
  final int dailyGoalMinutes;
  final int streakDays;
  final bool isCompact;

  const OverviewBentoCard({
    super.key,
    required this.todayClassesCount,
    required this.pendingTasksCount,
    this.overdueTasksCount = 0,
    this.nearestExamDays,
    this.nearestExamTitle,
    required this.todayFocusMinutes,
    required this.dailyGoalMinutes,
    this.streakDays = 0,
    this.isCompact = false,
  });

  @override
  Widget build(BuildContext context) {
    final tiles = [
      _MetricTileData(
        label: 'Classes Today',
        value: '$todayClassesCount',
        sublabel: todayClassesCount == 0 ? 'No classes' : 'Scheduled',
        icon: Icons.schedule_rounded,
        color: AppColors.info,
        onTap: () => context.go('/planner?tab=0'),
      ),
      _MetricTileData(
        label: 'Tasks Active',
        value: '$pendingTasksCount',
        sublabel: overdueTasksCount > 0 ? '$overdueTasksCount overdue' : 'On track',
        icon: Icons.check_circle_outline_rounded,
        color: overdueTasksCount > 0 ? AppColors.destructive : AppColors.success,
        onTap: () => context.go('/tasks'),
      ),
      _MetricTileData(
        label: 'Next Exam',
        value: nearestExamDays != null ? '${nearestExamDays}d' : '—',
        sublabel: nearestExamTitle ?? 'None scheduled',
        icon: Icons.event_note_rounded,
        color: nearestExamDays != null && nearestExamDays! <= 7
            ? AppColors.warning
            : AppColors.primaryLight,
        onTap: () => context.go('/planner?tab=2'),
      ),
      _MetricTileData(
        label: 'Daily Goal',
        value: '${todayFocusMinutes}m',
        sublabel: '$dailyGoalMinutes m target • ${streakDays}d streak',
        icon: Icons.local_fire_department_rounded,
        color: AppColors.amber,
        onTap: () => context.go('/planner?tab=3'),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 620 ? 4 : 2;
        final tileWidth =
            (constraints.maxWidth - (AppSpacing.sm * (columns - 1))) / columns;

        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: tiles.map((tile) {
            return SizedBox(
              width: tileWidth,
              child: _BentoMetricTile(data: tile, isCompact: isCompact),
            );
          }).toList(),
        );
      },
    );
  }
}

class _MetricTileData {
  final String label;
  final String value;
  final String sublabel;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _MetricTileData({
    required this.label,
    required this.value,
    required this.sublabel,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

class _BentoMetricTile extends StatelessWidget {
  final _MetricTileData data;
  final bool isCompact;

  const _BentoMetricTile({required this.data, required this.isCompact});

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppCard.interactive(
      padding: EdgeInsets.all(isCompact ? 12 : 14),
      onTap: data.onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: data.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(data.icon, size: 16, color: data.color),
              ),
              const Spacer(),
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: textSecondary.withValues(alpha: 0.7),
              ),
            ],
          ),
          SizedBox(height: isCompact ? 8 : 10),
          Text(
            data.value,
            style: AppTypography.tabularMetric.copyWith(
              color: textPrimary,
              fontSize: isCompact ? 22 : 26,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            data.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption.copyWith(
              color: textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (!isCompact) ...[
            const SizedBox(height: 2),
            Text(
              data.sublabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(
                color: textSecondary.withValues(alpha: 0.8),
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
