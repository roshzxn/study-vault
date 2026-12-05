import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/design/tokens/app_colors.dart';
import '../../../../core/design/tokens/app_typography.dart';
import '../../../classroom/presentation/providers/classroom_providers.dart';

class DashboardClassroomsCard extends ConsumerWidget {
  const DashboardClassroomsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classroomsAsync = ref.watch(classroomListProvider);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final borderColor = AppColors.adaptiveBorder(context);
    final badgeBg = AppColors.adaptiveSurfaceSecondary(context);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.push('/classrooms'),
        child: Padding(
          padding: const EdgeInsets.all(16),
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
                            color: AppColors.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.school, color: AppColors.primary, size: 20),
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
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right, size: 16, color: AppColors.primary),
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
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.adaptiveBorder(context)),
                        ),
                        child: Text(
                          firstClass.code,
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.primary,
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
        ),
      ),
    );
  }
}
