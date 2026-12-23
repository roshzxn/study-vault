import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/tasks/domain/models/academic_task.dart';
import 'package:study_vault/features/tasks/presentation/providers/tasks_provider.dart';
import '../../domain/models/academic_event.dart';
import '../providers/planner_providers.dart';

enum _RoadmapScope { year, semester, month, week, day, subject }

/// Academic Year -> Semester -> Month -> Week -> Day -> Subject planning & Milestones view.
class RoadmapTabView extends ConsumerStatefulWidget {
  const RoadmapTabView({super.key});

  @override
  ConsumerState<RoadmapTabView> createState() => _RoadmapTabViewState();
}

class _RoadmapTabViewState extends ConsumerState<RoadmapTabView> {
  _RoadmapScope _scope = _RoadmapScope.semester;
  String? _selectedSubjectId;

  Future<void> _addMilestoneDialog() async {
    final titleCtrl = TextEditingController();
    final subjects = ref.read(academicWorkspaceProvider).subjects;
    String? subjectId = _selectedSubjectId;
    var selectedDate = DateTime.now().add(const Duration(days: 7));

    await AppModal.show<void>(
      context: context,
      title: 'Add Academic Milestone',
      content: StatefulBuilder(
        builder: (ctx, setDialogState) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Milestone Title *',
                hintText: 'e.g. Complete Syllabus Unit 3',
              ),
            ),
            const SizedBox(height: 12),
            if (subjects.isNotEmpty)
              DropdownButtonFormField<String?>(
                initialValue: subjectId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Subject'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('All / Semester')),
                  ...subjects.map(
                    (s) => DropdownMenuItem(value: s.id, child: Text(s.name)),
                  ),
                ],
                onChanged: (v) => setDialogState(() => subjectId = v),
              ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Target Date'),
              subtitle: Text(
                '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
              ),
              trailing: const Icon(Icons.calendar_today_rounded, size: 18),
              onTap: () async {
                final picked = await showDatePicker(
                  context: ctx,
                  initialDate: selectedDate,
                  firstDate: DateTime(2024),
                  lastDate: DateTime(2035),
                );
                if (picked != null) {
                  setDialogState(() => selectedDate = picked);
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            final title = titleCtrl.text.trim();
            if (title.isEmpty) return;
            await ref.read(tasksProvider.notifier).addTask(
                  title: title,
                  subjectId: subjectId,
                  taskType: AcademicTaskType.milestone,
                  priority: AcademicTaskPriority.high,
                  dueDate: selectedDate,
                );
            await ref.read(academicEventsProvider.notifier).addEvent(
                  title: title,
                  eventType: AcademicEventType.milestone,
                  startDate: selectedDate,
                  subjectId: subjectId,
                );
            if (mounted) Navigator.pop(context);
          },
          child: const Text('Save Milestone'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final wsState = ref.watch(academicWorkspaceProvider);
    final tasks = ref.watch(tasksProvider).tasks;
    final exams = ref.watch(examsProvider).valueOrNull ?? const [];
    final events = ref.watch(academicEventsProvider).valueOrNull ?? const [];
    final now = DateTime.now();

    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    bool inWindow(DateTime? d) {
      if (d == null) return _scope == _RoadmapScope.year || _scope == _RoadmapScope.semester;
      final diff = d.difference(DateTime(now.year, now.month, now.day)).inDays;
      switch (_scope) {
        case _RoadmapScope.day:
          return d.year == now.year && d.month == now.month && d.day == now.day;
        case _RoadmapScope.week:
          return diff >= -1 && diff <= 7;
        case _RoadmapScope.month:
          return d.year == now.year && d.month == now.month;
        case _RoadmapScope.semester:
        case _RoadmapScope.year:
        case _RoadmapScope.subject:
          return true;
      }
    }

    final filteredTasks = tasks.where((t) {
      if (_scope == _RoadmapScope.subject &&
          _selectedSubjectId != null &&
          t.subjectId != _selectedSubjectId) {
        return false;
      }
      return inWindow(t.dueDate);
    }).toList();

    final milestones = filteredTasks
        .where((t) => t.taskType == AcademicTaskType.milestone)
        .toList();
    final assignments = filteredTasks
        .where((t) => t.taskType != AcademicTaskType.milestone)
        .toList();
    final filteredExams = exams.where((e) {
      if (_scope == _RoadmapScope.subject &&
          _selectedSubjectId != null &&
          e.subjectId != _selectedSubjectId) {
        return false;
      }
      return inWindow(e.targetDate);
    }).toList();
    final filteredEvents = events.where((ev) => inWindow(ev.startDate)).toList();

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        AppDimensions.bottomNavClearance(context),
      ),
      children: [
        AppCard.standard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.account_tree_outlined, color: AppColors.primaryLight),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      wsState.degreeOrClassTitle.isNotEmpty
                          ? wsState.degreeOrClassTitle
                          : 'Academic Roadmap',
                      style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                    ),
                    Text(
                      '${wsState.selectedPeriod?.name ?? 'Current Term'} • ${wsState.subjects.length} subjects',
                      style: AppTypography.caption.copyWith(color: textSecondary),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(shape: const StadiumBorder()),
                onPressed: _addMilestoneDialog,
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Milestone'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final scope in _RoadmapScope.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    shape: const StadiumBorder(),
                    label: Text(_scopeLabel(scope)),
                    selected: _scope == scope,
                    onSelected: (_) => setState(() => _scope = scope),
                  ),
                ),
            ],
          ),
        ),

        if (_scope == _RoadmapScope.subject && wsState.subjects.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All Subjects'),
                    selected: _selectedSubjectId == null,
                    onSelected: (_) => setState(() => _selectedSubjectId = null),
                  ),
                ),
                ...wsState.subjects.map(
                  (s) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(s.name),
                      selected: _selectedSubjectId == s.id,
                      onSelected: (_) => setState(() => _selectedSubjectId = s.id),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        if (_scope == _RoadmapScope.year && wsState.history.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'ACADEMIC YEARS & TERMS',
            style: AppTypography.sectionHeader.copyWith(color: textSecondary),
          ),
          const SizedBox(height: 8),
          ...wsState.history.map(
            (yr) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard.standard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      yr.year.yearName,
                      style: AppTypography.body.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: yr.periods
                          .map((p) => AppStatusPill(
                                label: p.period.name,
                                color: p.period.id == wsState.selectedPeriod?.id
                                    ? AppColors.primaryLight
                                    : AppColors.info,
                              ))
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],

        const SizedBox(height: 14),
        Text(
          'ACADEMIC MILESTONES (${milestones.length})',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        if (milestones.isEmpty)
          AppCard.standard(
            padding: const EdgeInsets.all(14),
            child: Text(
              'No milestones for ${_scopeLabel(_scope).toLowerCase()} yet. Tap + Milestone above to add one.',
              style: AppTypography.bodySmall.copyWith(color: textSecondary),
            ),
          )
        else
          ...milestones.map(
            (m) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard.standard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    AppGlassCheckCircle(
                      value: m.isCompleted,
                      activeColor: AppColors.success,
                      semanticLabel: m.title,
                      onChanged: (_) => ref.read(tasksProvider.notifier).toggleTask(m),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.title,
                            style: AppTypography.body.copyWith(
                              color: textPrimary,
                              fontWeight: FontWeight.w600,
                              decoration:
                                  m.isCompleted ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          if (m.dueDate != null)
                            Text(
                              'Target ${m.dueDate!.day}/${m.dueDate!.month}/${m.dueDate!.year}',
                              style: AppTypography.caption.copyWith(color: textSecondary),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      onPressed: () => ref.read(tasksProvider.notifier).deleteTask(m.id),
                    ),
                  ],
                ),
              ),
            ),
          ),

        const SizedBox(height: 14),
        Text(
          'ASSIGNMENTS & DEADLINES (${assignments.length})',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        if (assignments.isEmpty)
          AppCard.standard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'No assignment deadlines in this ${_scopeLabel(_scope).toLowerCase()} view.',
                    style: AppTypography.bodySmall.copyWith(color: textSecondary),
                  ),
                ),
                TextButton(
                  onPressed: () => context.go('/tasks?action=add'),
                  child: const Text('+ Task'),
                ),
              ],
            ),
          )
        else
          ...assignments.take(8).map(
                (t) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard.standard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        AppGlassCheckCircle(
                          value: t.isCompleted,
                          size: 22,
                          activeColor: AppColors.success,
                          semanticLabel: t.title,
                          onChanged: (_) =>
                              ref.read(tasksProvider.notifier).toggleTask(t),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.title,
                                  style: AppTypography.body.copyWith(
                                    color: textPrimary,
                                    fontWeight: FontWeight.w600,
                                    decoration: t.isCompleted
                                        ? TextDecoration.lineThrough
                                        : null,
                                  )),
                              Text(
                                [
                                  t.taskType.label,
                                  if (t.dueDate != null)
                                    'Due ${t.dueDate!.day}/${t.dueDate!.month}',
                                ].join(' • '),
                                style: AppTypography.caption.copyWith(color: textSecondary),
                              ),
                            ],
                          ),
                        ),
                        AppStatusPill(
                          label: t.isCompleted ? 'Done' : t.priority.label,
                          color: t.isCompleted ? AppColors.success : AppColors.warning,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

        if (filteredExams.isNotEmpty || filteredEvents.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'EXAMS & IMPORTANT EVENTS',
            style: AppTypography.sectionHeader.copyWith(color: textSecondary),
          ),
          const SizedBox(height: 8),
          ...filteredExams.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard.interactive(
                padding: const EdgeInsets.all(12),
                onTap: () => context.push('/exam/plan', extra: e),
                child: Row(
                  children: [
                    const Icon(Icons.quiz_outlined, color: AppColors.destructiveLight, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${e.title} (${e.subject})',
                        style: AppTypography.body.copyWith(color: textPrimary),
                      ),
                    ),
                    AppStatusPill(
                      label: '${e.daysRemaining}d left',
                      color: AppColors.warning,
                    ),
                  ],
                ),
              ),
            ),
          ),
          ...filteredEvents.map(
            (ev) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard.standard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.event_rounded, color: AppColors.info, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        ev.title,
                        style: AppTypography.body.copyWith(color: textPrimary),
                      ),
                    ),
                    AppStatusPill(label: ev.eventType.label, color: AppColors.info),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  String _scopeLabel(_RoadmapScope scope) {
    switch (scope) {
      case _RoadmapScope.year:
        return 'Year';
      case _RoadmapScope.semester:
        return 'Semester';
      case _RoadmapScope.month:
        return 'Month';
      case _RoadmapScope.week:
        return 'Week';
      case _RoadmapScope.day:
        return 'Day';
      case _RoadmapScope.subject:
        return 'By Subject';
    }
  }
}
