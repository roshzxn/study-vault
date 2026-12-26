import 'package:flutter/material.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';

/// Shared Apple HIG card for configuring daily study goal, focus timer style, study window, and attendance tracking.
class StudyPreferencesCard extends StatelessWidget {
  final int dailyStudyGoalMinutes;
  final String preferredStudyWindow;
  final int preferredFocusMinutes;
  final bool trackAttendance;
  final ValueChanged<int> onDailyGoalChanged;
  final ValueChanged<String> onStudyWindowChanged;
  final ValueChanged<int> onFocusMinutesChanged;
  final ValueChanged<bool> onTrackAttendanceChanged;

  const StudyPreferencesCard({
    super.key,
    required this.dailyStudyGoalMinutes,
    required this.preferredStudyWindow,
    required this.preferredFocusMinutes,
    required this.trackAttendance,
    required this.onDailyGoalChanged,
    required this.onStudyWindowChanged,
    required this.onFocusMinutesChanged,
    required this.onTrackAttendanceChanged,
  });

  static const _goalOptions = [60, 90, 120, 180, 240];
  static const _focusOptions = [25, 45, 50];
  static const _windowOptions = ['Morning', 'Afternoon', 'Evening', 'Night'];

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppCard.standard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune_rounded, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Schedule & Study Preferences',
                  style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Daily Study Goal',
            style: AppTypography.caption.copyWith(
              color: textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _goalOptions.map((mins) {
              final selected = dailyStudyGoalMinutes == mins;
              final label = mins >= 60 && mins % 60 == 0
                  ? '${mins ~/ 60}h'
                  : '${(mins / 60).toStringAsFixed(1)}h';
              return ChoiceChip(
                label: Text('$label ($mins min)'),
                selected: selected,
                onSelected: (_) => onDailyGoalChanged(mins),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text(
            'Focus Session Length',
            style: AppTypography.caption.copyWith(
              color: textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _focusOptions.map((mins) {
              return ChoiceChip(
                label: Text('${mins}m block'),
                selected: preferredFocusMinutes == mins,
                onSelected: (_) => onFocusMinutesChanged(mins),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text(
            'Preferred Study Window',
            style: AppTypography.caption.copyWith(
              color: textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _windowOptions.map((win) {
              return ChoiceChip(
                label: Text(win),
                selected: preferredStudyWindow == win,
                onSelected: (_) => onStudyWindowChanged(win),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Track Subject Attendance',
                      style: AppTypography.body.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Show attendance % alerts and safe-bunk insights',
                      style: AppTypography.caption.copyWith(color: textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Switch.adaptive(
                value: trackAttendance,
                onChanged: onTrackAttendanceChanged,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
