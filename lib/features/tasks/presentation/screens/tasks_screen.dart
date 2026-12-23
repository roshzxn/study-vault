import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
import 'package:study_vault/features/profile/presentation/providers/profile_provider.dart';
import '../../domain/models/academic_task.dart';
import '../providers/tasks_provider.dart';
import '../widgets/task_editor_sheet.dart';

enum _TaskFilterTab { today, upcoming, assignments, all, completed }

/// Apple Reminders & Things 3–inspired Tasks, Assignments & Projects hub.
class TasksScreen extends ConsumerStatefulWidget {
  final bool openCreateOnLoad;
  final String? initialSubjectId;

  const TasksScreen({
    super.key,
    this.openCreateOnLoad = false,
    this.initialSubjectId,
  });

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  _TaskFilterTab _tab = _TaskFilterTab.today;
  String? _subjectFilterId;
  AcademicTaskPriority? _priorityFilter;

  @override
  void initState() {
    super.initState();
    _subjectFilterId = widget.initialSubjectId;
    if (widget.openCreateOnLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showTaskEditor();
      });
    }
  }

  Future<void> _showTaskEditor({AcademicTask? existing}) =>
      TaskEditorSheet.show(
        context,
        existing: existing,
        initialSubjectId: _subjectFilterId,
      );

  @override
  Widget build(BuildContext context) {
    final tasksState = ref.watch(tasksProvider);
    final subjects = ref.watch(academicWorkspaceProvider.select((s) => s.subjects));
    final insights = ref.watch(academicInsightsProvider);
    final unreadReminders = ref.watch(unreadReminderCountProvider);
    final prefs = PersonalizationScope.of(context);
    final accent = prefs.accent;
    final adaptiveAccent = accent.adaptive(context);
    final profile = ref.watch(profileDataProvider).valueOrNull;
    final subjectNames = {for (final s in subjects) s.id: s.name};

    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    final baseList = switch (_tab) {
      _TaskFilterTab.today => tasksState.todayTasks,
      _TaskFilterTab.upcoming =>
        tasksState.pendingTasks.where((t) => t.dueDate != null).toList(),
      _TaskFilterTab.assignments => tasksState.assignmentsAndProjects,
      _TaskFilterTab.all => tasksState.pendingTasks,
      _TaskFilterTab.completed => tasksState.completedTasks,
    };

    final filtered = baseList.where((t) {
      if (_subjectFilterId != null && t.subjectId != _subjectFilterId) return false;
      if (_priorityFilter != null && t.priority != _priorityFilter) return false;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppDimensions.contentMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                AppLargeHeader(
                  title: 'Tasks',
                  subtitle: '${tasksState.pendingTasks.length} active • ${tasksState.completedTasks.length} completed',
                  actions: [
                    AppGlassIconButton(
                      icon: Icons.add_rounded,
                      tooltip: 'New Task or Assignment',
                      onPressed: () => _showTaskEditor(),
                    ),
                    const SizedBox(width: 8),
                    AppGlassIconButton(
                      icon: Icons.notifications_none_rounded,
                      tooltip: 'Reminders',
                      badgeCount: unreadReminders,
                      onPressed: () => context.push('/reminders'),
                    ),
                    const SizedBox(width: 8),
                    AppProfileAvatarButton(
                      fullName: profile?['full_name']?.toString(),
                      onTap: () => context.push('/profile'),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: AppSegmentedControl.scrollable<_TaskFilterTab>(
                    groupValue: _tab,
                    items: const [
                      (value: _TaskFilterTab.today, label: 'Today', icon: null),
                      (value: _TaskFilterTab.upcoming, label: 'Upcoming', icon: null),
                      (value: _TaskFilterTab.assignments, label: 'Assignments', icon: null),
                      (value: _TaskFilterTab.all, label: 'All', icon: null),
                      (value: _TaskFilterTab.completed, label: 'Done', icon: null),
                    ],
                    onValueChanged: (tab) => setState(() => _tab = tab),
                  ),
                ),
                if (subjects.isNotEmpty || AcademicTaskPriority.values.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        if (subjects.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              shape: const StadiumBorder(),
                              selectedColor: accent.primary.withValues(alpha: 0.18),
                              checkmarkColor: adaptiveAccent,
                              side: BorderSide(
                                color: _subjectFilterId == null
                                    ? adaptiveAccent.withValues(alpha: 0.65)
                                    : AppColors.adaptiveBorder(context),
                              ),
                              labelStyle: TextStyle(
                                color: _subjectFilterId == null
                                    ? adaptiveAccent
                                    : AppColors.adaptiveTextSecondary(context),
                                fontWeight: _subjectFilterId == null
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                              label: const Text('All Subjects'),
                              selected: _subjectFilterId == null,
                              onSelected: (_) => setState(() => _subjectFilterId = null),
                            ),
                          ),
                          ...subjects.map(
                            (s) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                shape: const StadiumBorder(),
                                selectedColor: accent.primary.withValues(alpha: 0.18),
                                checkmarkColor: adaptiveAccent,
                                side: BorderSide(
                                  color: _subjectFilterId == s.id
                                      ? adaptiveAccent.withValues(alpha: 0.65)
                                      : AppColors.adaptiveBorder(context),
                                ),
                                labelStyle: TextStyle(
                                  color: _subjectFilterId == s.id
                                      ? adaptiveAccent
                                      : AppColors.adaptiveTextSecondary(context),
                                  fontWeight: _subjectFilterId == s.id
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                                label: Text(s.name),
                                selected: _subjectFilterId == s.id,
                                onSelected: (_) => setState(() =>
                                    _subjectFilterId = _subjectFilterId == s.id ? null : s.id),
                              ),
                            ),
                          ),
                        ],
                        ...AcademicTaskPriority.values.reversed.map(
                          (p) => Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterChip(
                              shape: const StadiumBorder(),
                              selectedColor: accent.primary.withValues(alpha: 0.18),
                              checkmarkColor: adaptiveAccent,
                              side: BorderSide(
                                color: _priorityFilter == p
                                    ? adaptiveAccent.withValues(alpha: 0.65)
                                    : AppColors.adaptiveBorder(context),
                              ),
                              labelStyle: TextStyle(
                                color: _priorityFilter == p
                                    ? adaptiveAccent
                                    : AppColors.adaptiveTextSecondary(context),
                                fontWeight: _priorityFilter == p
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                              label: Text(p.label),
                              selected: _priorityFilter == p,
                              onSelected: (_) => setState(() =>
                                  _priorityFilter = _priorityFilter == p ? null : p),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Expanded(
                  child: tasksState.isLoading && tasksState.tasks.isEmpty
                      ? const AppLoadingState(message: 'Loading tasks...')
                      : RefreshIndicator(
                          onRefresh: () => ref.read(tasksProvider.notifier).loadTasks(),
                          child: ListView(
                            padding: EdgeInsets.fromLTRB(
                              16,
                              4,
                              16,
                              AppDimensions.bottomNavClearance(context),
                            ),
                            children: [
                              if (insights.workloadScore >= 70)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: AppCard.standard(
                                    padding: const EdgeInsets.all(12),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.auto_awesome_rounded,
                                            color: AppColors.warning, size: 20),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            insights.suggestion,
                                            style: AppTypography.caption
                                                .copyWith(color: textPrimary),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              if (filtered.isEmpty)
                                AppEmptyState(
                                  icon: Icons.check_circle_outline_rounded,
                                  title: 'No tasks in this view',
                                  description: 'Create a task, homework assignment, project deadline, or milestone.',
                                  actionText: '+ New Task',
                                  onAction: () => _showTaskEditor(),
                                )
                              else
                                ...filtered.map(
                                  (task) => _buildTaskCard(
                                    context,
                                    task,
                                    subjectNames[task.subjectId],
                                    textPrimary,
                                    textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
          const AppStatusBarScrim(),
        ],
      ),
    );
  }

  Widget _buildTaskCard(
    BuildContext context,
    AcademicTask task,
    String? subjectName,
    Color textPrimary,
    Color textSecondary,
  ) {
    final prioColor = switch (task.priority) {
      AcademicTaskPriority.urgent => AppColors.destructive,
      AcademicTaskPriority.high => AppColors.warning,
      AcademicTaskPriority.medium => AppColors.info,
      AcademicTaskPriority.low => AppColors.success,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard.interactive(
        padding: const EdgeInsets.all(14),
        onTap: () => _showTaskEditor(existing: task),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppGlassCheckCircle(
                  value: task.isCompleted,
                  activeColor: task.isCompleted ? AppColors.success : prioColor,
                  semanticLabel: task.title,
                  onChanged: (_) => ref.read(tasksProvider.notifier).toggleTask(task),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    task.title,
                    style: AppTypography.body.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 15.5,
                      height: 1.25,
                      decoration:
                          task.isCompleted ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      AppStatusPill(label: task.priority.label, color: prioColor),
                      AppStatusPill(
                        label: task.taskType.label,
                        color: PersonalizationScope.of(context).accent.adaptive(context),
                      ),
                      if (subjectName != null)
                        AppStatusPill(
                          label: subjectName,
                          color: AppColors.colorForSubject(name: subjectName),
                        ),
                      if (task.dueDate != null)
                        AppStatusPill(
                          label: task.isOverdue
                              ? 'Overdue (${task.dueDate!.day}/${task.dueDate!.month})'
                              : 'Due ${task.dueDate!.day}/${task.dueDate!.month}',
                          color: task.isOverdue ? AppColors.destructive : AppColors.info,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Focus Timer',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 20),
                  onPressed: () => context.go(
                    '/planner?tab=3${task.subjectId != null ? '&subjectId=${task.subjectId}' : ''}',
                  ),
                ),
                IconButton(
                  tooltip: 'Delete task',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.delete_outline_rounded, size: 19),
                  onPressed: () => ref.read(tasksProvider.notifier).deleteTask(task.id),
                ),
              ],
            ),
            if (task.checklist.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...task.checklist.map(
                (item) => InkWell(
                  onTap: () =>
                      ref.read(tasksProvider.notifier).toggleChecklistItem(task, item.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
                    child: Row(
                      children: [
                        Icon(
                          item.isDone
                              ? Icons.check_box_rounded
                              : Icons.check_box_outline_blank_rounded,
                          size: 17,
                          color: item.isDone ? AppColors.success : textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item.title,
                            style: AppTypography.caption.copyWith(
                              color: textSecondary,
                              decoration:
                                  item.isDone ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
