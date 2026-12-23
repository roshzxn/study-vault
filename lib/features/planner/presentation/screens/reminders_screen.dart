import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import '../providers/planner_providers.dart';

/// In-app Academic Reminders & Notifications Center backed by SQLite `in_app_reminders`.
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remindersAsync = ref.watch(remindersProvider);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppTopBar(
        title: 'Reminders & Alerts',
        actions: [
          TextButton(
            onPressed: () => ref.read(remindersProvider.notifier).markAllRead(),
            child: const Text('Read All'),
          ),
          IconButton(
            tooltip: 'Shared Activity',
            icon: const Icon(Icons.people_outline_rounded),
            onPressed: () => context.push('/shared'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppDimensions.contentMaxWidth),
          child: remindersAsync.when(
            loading: () => const AppLoadingState(message: 'Syncing reminders...'),
            error: (e, _) => AppErrorState(
              message: '$e',
              onRetry: () => ref.read(remindersProvider.notifier).refresh(),
            ),
            data: (items) {
              if (items.isEmpty) {
                return LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight),
                      child: const Center(
                        child: AppEmptyState(
                          icon: Icons.notifications_none_rounded,
                          title: 'No active reminders',
                          description:
                              'Automatic alerts for upcoming tasks, exam countdowns, events, and low attendance appear here.',
                        ),
                      ),
                    ),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, idx) {
                  final item = items[idx];
                  final accent = switch (item.entityType) {
                    'task_overdue' || 'attendance_low' => AppColors.destructive,
                    'exam_countdown' => AppColors.warning,
                    _ => AppColors.primaryLight,
                  };
                  return AppCard.interactive(
                    padding: const EdgeInsets.all(14),
                    onTap: () => ref.read(remindersProvider.notifier).markRead(item.id),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: item.isRead ? Colors.transparent : accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: AppTypography.body.copyWith(
                                  color: textPrimary,
                                  fontWeight:
                                      item.isRead ? FontWeight.w500 : FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.body,
                                style: AppTypography.caption.copyWith(color: textSecondary),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Dismiss',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () =>
                              ref.read(remindersProvider.notifier).dismiss(item.id),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}
