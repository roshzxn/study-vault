import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
import 'package:uuid/uuid.dart';
import '../../domain/models/academic_task.dart';
import '../providers/tasks_provider.dart';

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

  Future<void> _showTaskEditor({AcademicTask? existing}) async {
    final subjects = ref.read(academicWorkspaceProvider).subjects;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final checklistCtrl = TextEditingController();
    var taskType = existing?.taskType ?? AcademicTaskType.task;
    var priority = existing?.priority ?? AcademicTaskPriority.medium;
    var dueDate = existing?.dueDate ?? DateTime.now().add(const Duration(days: 1));
    var hasDueDate = existing == null || existing.dueDate != null;
    var remindBefore = existing?.reminderAt != null;
    var estimatedMins = existing?.estimatedMinutes ?? 30;
    String? subjectId = existing?.subjectId ?? _subjectFilterId;
    final checklist = List<TaskChecklistItem>.from(existing?.checklist ?? const []);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? 'New Task or Assignment' : 'Edit Task',
                  style: AppTypography.title.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  label: 'Title *',
                  hint: 'e.g. Submit Operating Systems Lab 3',
                  controller: titleCtrl,
                ),
                const SizedBox(height: 10),
                AppTextField(
                  label: 'Notes / Instructions',
                  hint: 'Optional details or chapter pages',
                  controller: descCtrl,
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AcademicTaskType.values.map((type) {
                    return ChoiceChip(
                      label: Text(type.label),
                      selected: taskType == type,
                      onSelected: (_) => setSheetState(() => taskType = type),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AcademicTaskPriority.values.map((p) {
                    return ChoiceChip(
                      label: Text('${p.label} Priority'),
                      selected: priority == p,
                      onSelected: (_) => setSheetState(() => priority = p),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                if (subjects.isNotEmpty) ...[
                  DropdownButtonFormField<String?>(
                    initialValue: subjectId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Subject'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('General')),
                      ...subjects.map(
                        (s) => DropdownMenuItem(value: s.id, child: Text(s.name)),
                      ),
                    ],
                    onChanged: (v) => setSheetState(() => subjectId = v),
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Checkbox(
                      value: hasDueDate,
                      onChanged: (v) => setSheetState(() => hasDueDate = v ?? true),
                    ),
                    const Expanded(
                      child: Text(
                        'Due Date',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (hasDueDate)
                      TextButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: dueDate,
                            firstDate: DateTime(2024),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) setSheetState(() => dueDate = picked);
                        },
                        icon: const Icon(Icons.calendar_today_rounded, size: 16),
                        label: Text('${dueDate.day}/${dueDate.month}/${dueDate.year}'),
                      ),
                  ],
                ),
                Row(
                  children: [
                    Checkbox(
                      value: remindBefore,
                      onChanged: (v) => setSheetState(() => remindBefore = v ?? false),
                    ),
                    const Expanded(
                      child: Text(
                        'Notify before due',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    DropdownButton<int>(
                      value: estimatedMins,
                      items: const [15, 30, 45, 60, 90, 120]
                          .map((m) => DropdownMenuItem(value: m, child: Text('~${m}m')))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setSheetState(() => estimatedMins = v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        label: 'Add sub-task checklist item',
                        hint: 'Optional step',
                        controller: checklistCtrl,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_rounded),
                      onPressed: () {
                        final text = checklistCtrl.text.trim();
                        if (text.isEmpty) return;
                        setSheetState(() {
                          checklist.add(
                            TaskChecklistItem(id: const Uuid().v4(), title: text),
                          );
                          checklistCtrl.clear();
                        });
                      },
                    ),
                  ],
                ),
                ...checklist.asMap().entries.map(
                      (c) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(c.value.title),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, size: 17),
                          onPressed: () =>
                              setSheetState(() => checklist.removeAt(c.key)),
                        ),
                      ),
                    ),
                const SizedBox(height: 16),
                AppButton.primary(
                  text: existing == null ? 'Save Task' : 'Update Task',
                  onPressed: () async {
                    final title = titleCtrl.text.trim();
                    if (title.isEmpty) return;
                    final effectiveDue = hasDueDate ? dueDate : null;
                    final reminderAt = (remindBefore && effectiveDue != null)
                        ? effectiveDue.subtract(const Duration(hours: 6))
                        : null;
                    if (existing == null) {
                      await ref.read(tasksProvider.notifier).addTask(
                            title: title,
                            description: descCtrl.text,
                            subjectId: subjectId,
                            taskType: taskType,
                            priority: priority,
                            dueDate: effectiveDue,
                            reminderAt: reminderAt,
                            checklist: checklist,
                            estimatedMinutes: estimatedMins,
                          );
                    } else {
                      await ref.read(tasksProvider.notifier).updateTask(
                            existing.copyWith(
                              title: title,
                              description: descCtrl.text.trim(),
                              subjectId: subjectId,
                              taskType: taskType,
                              priority: priority,
                              dueDate: effectiveDue,
                              clearDueDate: !hasDueDate,
                              reminderAt: reminderAt,
                              clearReminderAt: !remindBefore,
                              checklist: checklist,
                              estimatedMinutes: estimatedMins,
                            ),
                          );
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasksState = ref.watch(tasksProvider);
    final subjects = ref.watch(academicWorkspaceProvider.select((s) => s.subjects));
    final insights = ref.watch(academicInsightsProvider);
    final unreadReminders = ref.watch(unreadReminderCountProvider);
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
      backgroundColor: AppColors.adaptiveBackground(context),
      body: SafeArea(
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
                    IconButton(
                      tooltip: 'New Task or Assignment',
                      onPressed: () => _showTaskEditor(),
                      icon: const Icon(Icons.add_rounded),
                    ),
                    IconButton(
                      tooltip: 'Reminders',
                      onPressed: () => context.push('/reminders'),
                      icon: Badge(
                        isLabelVisible: unreadReminders > 0,
                        label: Text('$unreadReminders'),
                        child: const Icon(Icons.notifications_none_rounded),
                      ),
                    ),
                    Tooltip(
                      message: 'Profile & Study Spaces',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => context.push('/profile'),
                        child: const CircleAvatar(
                          radius: 17,
                          backgroundColor: AppColors.primary,
                          child: Icon(Icons.person_rounded, size: 19, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SegmentedButton<_TaskFilterTab>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: _TaskFilterTab.today, label: Text('Today')),
                        ButtonSegment(value: _TaskFilterTab.upcoming, label: Text('Upcoming')),
                        ButtonSegment(value: _TaskFilterTab.assignments, label: Text('Assignments')),
                        ButtonSegment(value: _TaskFilterTab.all, label: Text('All')),
                        ButtonSegment(value: _TaskFilterTab.completed, label: Text('Done')),
                      ],
                      selected: {_tab},
                      onSelectionChanged: (sel) {
                        if (sel.isNotEmpty) setState(() => _tab = sel.first);
                      },
                    ),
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
                              label: const Text('All Subjects'),
                              selected: _subjectFilterId == null,
                              onSelected: (_) => setState(() => _subjectFilterId = null),
                            ),
                          ),
                          ...subjects.map(
                            (s) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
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
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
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
                GestureDetector(
                  onTap: () => ref.read(tasksProvider.notifier).toggleTask(task),
                  child: Container(
                    width: 24,
                    height: 24,
                    margin: const EdgeInsets.only(top: 2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: task.isCompleted ? AppColors.success : Colors.transparent,
                      border: Border.all(
                        color: task.isCompleted ? AppColors.success : prioColor,
                        width: 2,
                      ),
                    ),
                    child: task.isCompleted
                        ? const Icon(Icons.check, size: 15, color: Colors.white)
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: AppTypography.body.copyWith(
                          color: textPrimary,
                          fontWeight: FontWeight.w600,
                          decoration:
                              task.isCompleted ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          AppStatusPill(label: task.priority.label, color: prioColor),
                          AppStatusPill(label: task.taskType.label, color: AppColors.primaryLight),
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
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Focus Timer',
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 20),
                  onPressed: () => context.go(
                    '/planner?tab=3${task.subjectId != null ? '&subjectId=${task.subjectId}' : ''}',
                  ),
                ),
                IconButton(
                  tooltip: 'Delete task',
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
