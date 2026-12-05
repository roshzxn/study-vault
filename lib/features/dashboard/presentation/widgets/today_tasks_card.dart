import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/tasks/domain/models/academic_task.dart';
import 'package:study_vault/features/tasks/presentation/providers/tasks_provider.dart';

/// Today's & urgent tasks card with 1-tap completion and deep-link to Tasks.
class TodayTasksCard extends ConsumerWidget {
  final bool isCompact;

  const TodayTasksCard({super.key, this.isCompact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(tasksProvider);
    final pending = state.pendingTasks;
    final visibleCount = isCompact ? 3 : 5;
    final slice = pending.take(visibleCount).toList();
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppCard.standard(
      padding: EdgeInsets.all(isCompact ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle_outline_rounded, size: 18, color: AppColors.primaryLight),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "Today's Tasks & Assignments",
                  style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                ),
              ),
              TextButton(
                onPressed: () => context.go('/tasks'),
                child: Text(pending.isEmpty ? 'Open Tasks' : 'All (${pending.length})'),
              ),
            ],
          ),
          if (slice.isEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'All caught up! Add homework, assignments, or revision goals.',
                    style: AppTypography.bodySmall.copyWith(color: textSecondary),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => context.go('/tasks?action=add'),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 6),
            for (final task in slice) _TaskRowTile(task: task, isCompact: isCompact),
          ],
        ],
      ),
    );
  }
}

class _TaskRowTile extends ConsumerWidget {
  final AcademicTask task;
  final bool isCompact;

  const _TaskRowTile({required this.task, required this.isCompact});

  Color _priorityColor(AcademicTaskPriority p) {
    switch (p) {
      case AcademicTaskPriority.urgent:
        return AppColors.destructive;
      case AcademicTaskPriority.high:
        return AppColors.warning;
      case AcademicTaskPriority.medium:
        return AppColors.info;
      case AcademicTaskPriority.low:
        return AppColors.success;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final prioColor = _priorityColor(task.priority);

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => ref.read(tasksProvider.notifier).toggleTask(task),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: isCompact ? 5 : 7, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: task.isCompleted ? AppColors.success : prioColor,
                  width: 1.8,
                ),
                color: task.isCompleted ? AppColors.success : Colors.transparent,
              ),
              child: task.isCompleted
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.w500,
                      decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  if (!isCompact)
                    Text(
                      [
                        task.taskType.label,
                        if (task.dueDate != null)
                          task.isOverdue
                              ? 'Overdue'
                              : (task.isDueToday
                                  ? 'Due today'
                                  : '${task.dueDate!.day}/${task.dueDate!.month}'),
                        if (task.checklist.isNotEmpty)
                          '${task.checklist.where((c) => c.isDone).length}/${task.checklist.length} steps',
                      ].join(' • '),
                      style: AppTypography.caption.copyWith(
                        color: task.isOverdue ? AppColors.destructiveLight : textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AppStatusPill(
              label: task.priority.label,
              color: prioColor,
            ),
          ],
        ),
      ),
    );
  }
}
