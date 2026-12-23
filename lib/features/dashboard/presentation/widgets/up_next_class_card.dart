import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/planner/domain/models/attendance_record.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
import 'package:study_vault/features/planner/presentation/providers/timetable_schedule_provider.dart';

/// Displays the live or next scheduled class with 1-tap attendance logging.
class UpNextClassCard extends ConsumerWidget {
  final bool isCompact;

  const UpNextClassCard({super.key, this.isCompact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nextClass = ref.watch(nextUpcomingClassProvider);
    final entries = ref.watch(timetableProvider).valueOrNull ?? const [];
    final scheduleConfig = ref.watch(timetableScheduleProvider);
    final activeDayLabel = scheduleConfig.isDayOrder
        ? scheduleConfig.labelForDay(
            scheduleConfig.clampedActiveDayIndex,
            short: true,
          )
        : null;
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    if (nextClass == null) {
      return AppCard.standard(
        padding: EdgeInsets.all(isCompact ? 12 : 16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.infoSubtle,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.schedule_rounded, color: AppColors.info, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (activeDayLabel != null) ...[
                    AppStatusPill(
                      label: activeDayLabel,
                      color: AppColors.adaptivePrimary(context),
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    entries.isEmpty ? 'Set Up Your Timetable' : 'Done for Today',
                    style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entries.isEmpty
                        ? 'Add classes manually or import PDF/photo'
                        : activeDayLabel != null
                            ? 'All scheduled classes for $activeDayLabel have finished.'
                            : 'All scheduled classes for today have finished.',
                    style: AppTypography.caption.copyWith(color: textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => context.go('/planner?tab=0'),
              child: Text(entries.isEmpty ? 'Import' : 'Timetable'),
            ),
          ],
        ),
      );
    }

    final entry = nextClass.entry;
    final accent = AppColors.colorForSubject(hex: entry.colorHex, name: entry.title);
    final badgeText = nextClass.isLiveNow
        ? 'LIVE • ${nextClass.minutesRemaining}m left'
        : 'IN ${nextClass.minutesUntilStart}m';

    return AppCard.standard(
      padding: EdgeInsets.all(isCompact ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (activeDayLabel != null) ...[
            AppStatusPill(
              label: activeDayLabel,
              color: accent,
              icon: Icons.repeat_rounded,
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Container(
                width: 4,
                height: 36,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.title.copyWith(color: textPrimary, fontSize: 16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        entry.timeRangeFormatted,
                        if (entry.room != null && entry.room!.isNotEmpty) 'Room ${entry.room}',
                        if (entry.teacherName != null && entry.teacherName!.isNotEmpty)
                          entry.teacherName!,
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(color: textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AppStatusPill(
                label: badgeText,
                color: nextClass.isLiveNow ? AppColors.success : AppColors.info,
                icon: nextClass.isLiveNow ? Icons.circle : Icons.schedule_rounded,
              ),
            ],
          ),
          if (!isCompact && entry.subjectId != null && entry.subjectId!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Quick Attendance:',
                  style: AppTypography.caption.copyWith(color: textSecondary),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: AppColors.success,
                      ),
                      icon: const Icon(Icons.check_rounded, size: 16),
                      label: const Text('Present'),
                      onPressed: () async {
                        await ref.read(attendanceProvider.notifier).mark(
                              subjectId: entry.subjectId!,
                              timetableEntryId: entry.id,
                              status: AttendanceStatus.present,
                            );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Marked Present for ${entry.title}')),
                          );
                        }
                      },
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: AppColors.destructive,
                      ),
                      icon: const Icon(Icons.close_rounded, size: 16),
                      label: const Text('Missed'),
                      onPressed: () async {
                        await ref.read(attendanceProvider.notifier).mark(
                              subjectId: entry.subjectId!,
                              timetableEntryId: entry.id,
                              status: AttendanceStatus.absent,
                            );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Marked Missed for ${entry.title}')),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
