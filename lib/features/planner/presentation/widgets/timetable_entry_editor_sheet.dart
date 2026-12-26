import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import '../../domain/models/timetable_entry.dart';
import '../providers/planner_providers.dart';
import '../providers/timetable_schedule_provider.dart';

/// Reusable Liquid Glass modal sheet for adding/editing timetable slots.
class TimetableEntryEditorSheet extends ConsumerStatefulWidget {
  final TimetableEntry? existing;
  final int? initialDay;

  const TimetableEntryEditorSheet({
    super.key,
    this.existing,
    this.initialDay,
  });

  static Future<void> show(
    BuildContext context, {
    TimetableEntry? existing,
    int? initialDay,
  }) {
    return AppBottomSheet.show<void>(
      context: context,
      title: existing == null ? 'Add Timetable Slot' : 'Edit Timetable Slot',
      isScrollable: true,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: TimetableEntryEditorSheet(
        existing: existing,
        initialDay: initialDay,
      ),
    );
  }

  @override
  ConsumerState<TimetableEntryEditorSheet> createState() =>
      _TimetableEntryEditorSheetState();
}

class _TimetableEntryEditorSheetState
    extends ConsumerState<TimetableEntryEditorSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _teacherCtrl;
  late final TextEditingController _roomCtrl;
  late TimetableEntryType _entryType;
  late int _dayOfWeek;
  late int _startMins;
  late int _endMins;
  late bool _isRecurring;
  String? _subjectId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _teacherCtrl = TextEditingController(text: e?.teacherName ?? '');
    _roomCtrl = TextEditingController(text: e?.room ?? '');
    _entryType = e?.entryType ?? TimetableEntryType.classSession;
    final scheduleConfig = ref.read(timetableScheduleProvider);
    _dayOfWeek = e?.dayOfWeek ??
        widget.initialDay ??
        scheduleConfig.effectiveTodaySlot(DateTime.now());
    _startMins = e?.startMinutes ?? 540;
    _endMins = e?.endMinutes ?? 600;
    _isRecurring = e?.isRecurring ?? true;
    _subjectId = e?.subjectId;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _teacherCtrl.dispose();
    _roomCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTime(bool isStart) async {
    final base = isStart ? _startMins : _endMins;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: base ~/ 60, minute: base % 60),
    );
    if (!mounted || picked == null) return;
    final total = picked.hour * 60 + picked.minute;
    setState(() {
      if (isStart) {
        _startMins = total;
        if (_endMins <= _startMins) {
          _endMins = (_startMins + 55).clamp(0, 1435);
        }
      } else {
        _endMins = total;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Please enter a title for this slot.')),
        );
      return;
    }
    if (_endMins <= _startMins) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('End time must be after start time.')),
        );
      return;
    }
    final subjects = ref.read(academicWorkspaceProvider).subjects;
    final safeSubjectId =
        subjects.any((s) => s.id == _subjectId) ? _subjectId : null;
    setState(() => _saving = true);

    await ref.read(timetableProvider.notifier).saveSlot(
          id: widget.existing?.id,
          subjectId: safeSubjectId,
          title: title,
          entryType: _entryType,
          dayOfWeek: _dayOfWeek,
          startMinutes: _startMins,
          endMinutes: _endMins,
          teacherName: _teacherCtrl.text,
          room: _roomCtrl.text,
          isRecurring: _isRecurring,
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final subjects =
        ref.watch(academicWorkspaceProvider.select((s) => s.subjects));
    final scheduleConfig = ref.watch(timetableScheduleProvider);
    final daySlots = List<int>.generate(scheduleConfig.dayCount, (i) => i + 1);
    if (!daySlots.contains(_dayOfWeek)) {
      daySlots.add(_dayOfWeek);
    }
    final textPrimary = AppColors.adaptiveTextPrimary(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSegmentedControl.scrollable<TimetableEntryType>(
          groupValue: _entryType,
          items: TimetableEntryType.values
              .map((t) => (value: t, label: t.label, icon: null))
              .toList(),
          onValueChanged: (type) {
            setState(() {
              _entryType = type;
              if (_entryType == TimetableEntryType.breakTime &&
                  _titleCtrl.text.trim().isEmpty) {
                _titleCtrl.text = 'Break';
              }
            });
          },
        ),
        const SizedBox(height: 12),
        if (subjects.isNotEmpty &&
            _entryType != TimetableEntryType.breakTime) ...[
          DropdownButtonFormField<String?>(
            initialValue: subjects.any((s) => s.id == _subjectId)
                ? _subjectId
                : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Subject (optional)'),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Custom / General'),
              ),
              ...subjects.map(
                (s) => DropdownMenuItem<String?>(
                  value: s.id,
                  child: Text(s.name),
                ),
              ),
            ],
            onChanged: (v) {
              setState(() {
                _subjectId = v;
                if (v != null) {
                  final sub = subjects.firstWhere((s) => s.id == v);
                  if (_titleCtrl.text.trim().isEmpty) {
                    _titleCtrl.text = sub.name;
                  }
                  if ((sub.teacherName?.isNotEmpty ?? false) &&
                      _teacherCtrl.text.trim().isEmpty) {
                    _teacherCtrl.text = sub.teacherName!;
                  }
                  if ((sub.room?.isNotEmpty ?? false) &&
                      _roomCtrl.text.trim().isEmpty) {
                    _roomCtrl.text = sub.room!;
                  }
                }
              });
            },
          ),
          const SizedBox(height: 12),
        ],
        AppTextField(
          label: 'Title *',
          hint: 'e.g. Data Structures, Lunch Break',
          controller: _titleCtrl,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          key: ValueKey('day_dd_${scheduleConfig.mode.name}_${scheduleConfig.dayCount}'),
          initialValue: _dayOfWeek,
          decoration: InputDecoration(
            labelText: scheduleConfig.isDayOrder ? 'Cycle Day' : 'Day of Week',
          ),
          items: daySlots
              .map(
                (slot) => DropdownMenuItem(
                  value: slot,
                  child: Text(
                    TimetableEntry.dayLabel(slot, config: scheduleConfig),
                  ),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => _dayOfWeek = v);
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickTime(true),
                icon: const Icon(CupertinoIcons.clock, size: 17),
                label: Text(TimetableEntry.formatMinutesOfDay(_startMins)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickTime(false),
                icon: const Icon(CupertinoIcons.clock_fill, size: 17),
                label: Text(TimetableEntry.formatMinutesOfDay(_endMins)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: AppTextField(
                label: 'Teacher',
                hint: 'Optional',
                controller: _teacherCtrl,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppTextField(
                label: 'Classroom',
                hint: 'e.g. B204',
                controller: _roomCtrl,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        AppGroupedCard(
          dividerIndent: 16,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      scheduleConfig.isDayOrder
                          ? 'Repeats every cycle'
                          : 'Repeats every week',
                      style: AppTypography.body.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  CupertinoSwitch(
                    value: _isRecurring,
                    onChanged: (v) => setState(() => _isRecurring = v),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AppButton.primary(
          text: widget.existing == null ? 'Save Slot' : 'Update Slot',
          isLoading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}
