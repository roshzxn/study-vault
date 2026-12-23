import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/design/theme/app_personalization_provider.dart';
import '../../../../core/design/tokens/app_colors.dart';
import '../../../../core/design/tokens/app_typography.dart';
import '../../../../core/design/widgets/app_card.dart';
import '../../../classroom/presentation/providers/classroom_providers.dart';

class DashboardClassroomsCard extends ConsumerWidget {
  final bool autoHideEmpty;
  final bool isCompact;

  const DashboardClassroomsCard({
    super.key,
    this.autoHideEmpty = false,
    this.isCompact = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classroomsAsync = ref.watch(classroomListProvider);
    final classes = classroomsAsync.valueOrNull;
    if (autoHideEmpty && classes != null && classes.isEmpty) {
      return const SizedBox.shrink();
    }

    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final badgeBg = AppColors.adaptiveSurfaceSecondary(context);
    final accent = PersonalizationScope.of(context).accent.adaptive(context);

    return AppCard.interactive(
      padding: EdgeInsets.all(isCompact ? 12 : 16),
      onTap: () => context.push('/classrooms'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.school_rounded, color: accent, size: 19),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Classrooms',
                        style: AppTypography.titleSmall.copyWith(
                          color: textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'View All',
                    style: AppTypography.labelSmall.copyWith(
                      color: accent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.chevron_right_rounded, size: 16, color: accent),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          classroomsAsync.when(
            loading: () => Text(
              'Loading active courses...',
              style: AppTypography.labelSmall.copyWith(color: textMuted),
            ),
            error: (_, _) => Text(
              'Tap to explore course classrooms',
              style: AppTypography.bodySmall.copyWith(color: textMuted),
            ),
            data: (classes) {
              if (classes.isEmpty) {
                return Text(
                  'No classes enrolled. Tap to create or join a classroom with a class code.',
                  style: AppTypography.bodySmall.copyWith(color: textMuted),
                );
              }

              final firstClass = classes.first;
              return Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          firstClass.name,
                          style: AppTypography.bodyMedium.copyWith(
                            color: textPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${classes.length} active courses • ${firstClass.studentCount} students',
                          style: AppTypography.labelSmall.copyWith(color: textMuted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.adaptiveBorder(context)),
                    ),
                    child: Text(
                      firstClass.code,
                      style: AppTypography.labelSmall.copyWith(
                        color: accent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
