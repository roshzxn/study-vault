import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/planner/domain/models/academic_event.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';

/// Reusable Liquid Glass modal sheet for adding calendar events, holidays & milestones.
class CalendarEventEditorSheet extends ConsumerStatefulWidget {
  final DateTime? initialDate;

  const CalendarEventEditorSheet({super.key, this.initialDate});

  static Future<void> show(
    BuildContext context, {
    DateTime? initialDate,
  }) {
    return AppBottomSheet.show<void>(
      context: context,
      title: 'New Calendar Event',
      isScrollable: true,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: CalendarEventEditorSheet(initialDate: initialDate),
    );
  }

  @override
  ConsumerState<CalendarEventEditorSheet> createState() =>
      _CalendarEventEditorSheetState();
}

class _CalendarEventEditorSheetState
    extends ConsumerState<CalendarEventEditorSheet> {
  final _titleCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  AcademicEventType _type = AcademicEventType.event;
  late DateTime _date;
  bool _isAllDay = true;
  bool _addReminder = true;
  String? _subjectId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = widget.initialDate ?? DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty || _saving) return;
    setState(() => _saving = true);

    await ref.read(academicEventsProvider.notifier).addEvent(
          title: title,
          eventType: _type,
          startDate: _date,
          isAllDay: _isAllDay,
          subjectId: _subjectId,
          reminderAt:
              _addReminder ? _date.subtract(const Duration(hours: 2)) : null,
          notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final subjects =
        ref.watch(academicWorkspaceProvider.select((s) => s.subjects));
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: double.infinity,
          child: AppSegmentedControl.fromLabels<AcademicEventType>(
            groupValue: _type,
            labels: const {
              AcademicEventType.event: 'Event',
              AcademicEventType.holiday: 'Holiday',
              AcademicEventType.milestone: 'Milestone',
            },
            onValueChanged: (t) {
              if (t != null) setState(() => _type = t);
            },
          ),
        ),
        const SizedBox(height: 12),
        AppTextField(
          label: 'Title *',
          hint: _type == AcademicEventType.holiday
              ? 'e.g. Spring Break'
              : 'e.g. Science Symposium',
          controller: _titleCtrl,
        ),
        const SizedBox(height: 12),
        if (subjects.isNotEmpty) ...[
          DropdownButtonFormField<String?>(
            initialValue: _subjectId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Subject (optional)'),
            items: [
              const DropdownMenuItem(
                value: null,
                child: Text('None / Campus-wide'),
              ),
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
            AppGroupedTile(
              title: 'Date',
              subtitle: '${_date.day}/${_date.month}/${_date.year}',
              trailing: Icon(
                CupertinoIcons.calendar,
                size: 18,
                color: AppColors.adaptivePrimary(context),
              ),
              showChevron: false,
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2024),
                  lastDate: DateTime(2035),
                );
                if (picked != null) setState(() => _date = picked);
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'All-day event',
                      style: AppTypography.body.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  CupertinoSwitch(
                    value: _isAllDay,
                    onChanged: (v) => setState(() => _isAllDay = v),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Remind me (2h before)',
                      style: AppTypography.body.copyWith(
                        color: textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  CupertinoSwitch(
                    value: _addReminder,
                    onChanged: (v) => setState(() => _addReminder = v),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        AppTextField(
          label: 'Notes (optional)',
          hint: 'Location or details',
          controller: _notesCtrl,
          maxLines: 2,
        ),
        const SizedBox(height: 16),
        AppButton.primary(
          text: 'Save to Calendar',
          isLoading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}
