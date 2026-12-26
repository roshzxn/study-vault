import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:uuid/uuid.dart';
import '../../domain/models/academic_task.dart';
import '../providers/tasks_provider.dart';

/// Reusable Liquid Glass modal editor for creating or updating tasks & assignments.
/// Extracted from TasksScreen so AddMaterialSheet can open it directly without
/// reloading the active tab.
class TaskEditorSheet extends ConsumerStatefulWidget {
  final AcademicTask? existing;
  final String? initialSubjectId;

  const TaskEditorSheet({
    super.key,
    this.existing,
    this.initialSubjectId,
  });

  static Future<void> show(
    BuildContext context, {
    AcademicTask? existing,
    String? initialSubjectId,
  }) {
    return AppBottomSheet.show<void>(
      context: context,
      title: existing == null ? 'New Task or Assignment' : 'Edit Task',
      isScrollable: true,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: TaskEditorSheet(
        existing: existing,
        initialSubjectId: initialSubjectId,
      ),
    );
  }

  @override
  ConsumerState<TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends ConsumerState<TaskEditorSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  final TextEditingController _checklistCtrl = TextEditingController();

  late AcademicTaskType _taskType;
  late AcademicTaskPriority _priority;
  late DateTime _dueDate;
  late bool _hasDueDate;
  late bool _remindBefore;
  late int _estimatedMins;
  String? _subjectId;
  late List<TaskChecklistItem> _checklist;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _taskType = e?.taskType ?? AcademicTaskType.task;
    _priority = e?.priority ?? AcademicTaskPriority.medium;
    _dueDate = e?.dueDate ?? DateTime.now().add(const Duration(days: 1));
    _hasDueDate = e == null || e.dueDate != null;
    _remindBefore = e?.reminderAt != null;
    _estimatedMins = e?.estimatedMinutes ?? 30;
    _subjectId = e?.subjectId ?? widget.initialSubjectId;
    _checklist = List<TaskChecklistItem>.from(e?.checklist ?? const []);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _checklistCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty || _saving) return;
    setState(() => _saving = true);

    final effectiveDue = _hasDueDate ? _dueDate : null;
    final reminderAt = (_remindBefore && effectiveDue != null)
        ? effectiveDue.subtract(const Duration(hours: 6))
        : null;

    if (widget.existing == null) {
      await ref.read(tasksProvider.notifier).addTask(
            title: title,
            description: _descCtrl.text,
            subjectId: _subjectId,
            taskType: _taskType,
            priority: _priority,
            dueDate: effectiveDue,
            reminderAt: reminderAt,
            checklist: _checklist,
            estimatedMinutes: _estimatedMins,
          );
    } else {
      await ref.read(tasksProvider.notifier).updateTask(
            widget.existing!.copyWith(
              title: title,
              description: _descCtrl.text.trim(),
              subjectId: _subjectId,
              taskType: _taskType,
              priority: _priority,
              dueDate: effectiveDue,
              clearDueDate: !_hasDueDate,
              reminderAt: reminderAt,
              clearReminderAt: !_remindBefore,
              checklist: _checklist,
              estimatedMinutes: _estimatedMins,
            ),
          );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(academicWorkspaceProvider.select((s) => s.subjects));
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: 'Title *',
          hint: 'e.g. Submit Operating Systems Lab 3',
          controller: _titleCtrl,
        ),
        const SizedBox(height: 10),
        AppTextField(
          label: 'Notes / Instructions',
          hint: 'Optional details or chapter pages',
          controller: _descCtrl,
          maxLines: 2,
        ),
        const SizedBox(height: 12),
        AppSegmentedControl.scrollable<AcademicTaskType>(
          groupValue: _taskType,
          items: AcademicTaskType.values
              .map((t) => (value: t, label: t.label, icon: null))
              .toList(),
          onValueChanged: (type) => setState(() => _taskType = type),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: AppSegmentedControl.fromLabels<AcademicTaskPriority>(
            groupValue: _priority,
            labels: {
              for (final p in AcademicTaskPriority.values) p: p.label,
            },
            onValueChanged: (p) {
              if (p != null) setState(() => _priority = p);
            },
          ),
        ),
        const SizedBox(height: 12),
        if (subjects.isNotEmpty) ...[
          DropdownButtonFormField<String?>(
            initialValue: _subjectId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Subject'),
            items: [
              const DropdownMenuItem(value: null, child: Text('General')),
              ...subjects.map(
                (s) => DropdownMenuItem(value: s.id, child: Text(s.name)),
              ),
            ],
            onChanged: (v) => setState(() => _subjectId = v),
          ),
          const SizedBox(height: 10),
        ],
        AppGroupedCard(
          dividerIndent: 16,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Due Date',
                          style: AppTypography.body.copyWith(
                            color: textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (_hasDueDate)
                          Text(
                            '${_dueDate.day}/${_dueDate.month}/${_dueDate.year}',
                            style: AppTypography.caption.copyWith(color: textSecondary),
                          ),
                      ],
                    ),
                  ),
                  if (_hasDueDate)
                    TextButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _dueDate,
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) setState(() => _dueDate = picked);
                      },
                      icon: const Icon(CupertinoIcons.calendar, size: 16),
                      label: const Text('Pick'),
                    ),
                  CupertinoSwitch(
                    value: _hasDueDate,
                    onChanged: (v) => setState(() => _hasDueDate = v),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Notify before due',
                      style: AppTypography.body.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  DropdownButton<int>(
                    value: _estimatedMins,
                    underline: const SizedBox.shrink(),
                    items: const [15, 30, 45, 60, 90, 120]
                        .map((m) => DropdownMenuItem(value: m, child: Text('~${m}m')))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _estimatedMins = v);
                    },
                  ),
                  const SizedBox(width: 8),
                  CupertinoSwitch(
                    value: _remindBefore,
                    onChanged: (v) => setState(() => _remindBefore = v),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: AppTextField(
                label: 'Add sub-task checklist item',
                hint: 'Optional step',
                controller: _checklistCtrl,
              ),
            ),
            const SizedBox(width: 8),
            AppGlassIconButton(
              icon: CupertinoIcons.add,
              tooltip: 'Add step',
              onPressed: () {
                final text = _checklistCtrl.text.trim();
                if (text.isEmpty) return;
                setState(() {
                  _checklist.add(
                    TaskChecklistItem(id: const Uuid().v4(), title: text),
                  );
                  _checklistCtrl.clear();
                });
              },
            ),
          ],
        ),
        if (_checklist.isNotEmpty) ...[
          const SizedBox(height: 8),
          ..._checklist.asMap().entries.map(
                (c) => ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: Icon(
                    CupertinoIcons.circle,
                    size: 16,
                    color: textSecondary,
                  ),
                  title: Text(
                    c.value.title,
                    style: AppTypography.bodySmall.copyWith(color: textPrimary),
                  ),
                  trailing: IconButton(
                    icon: const Icon(CupertinoIcons.xmark, size: 15),
                    onPressed: () => setState(() => _checklist.removeAt(c.key)),
                  ),
                ),
              ),
        ],
        const SizedBox(height: 16),
        AppButton.primary(
          text: widget.existing == null ? 'Save Task' : 'Update Task',
          isLoading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}
