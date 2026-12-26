import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:uuid/uuid.dart';
import '../../data/services/timetable_import_service.dart';
import '../../domain/models/timetable_entry.dart';
import '../providers/planner_providers.dart';
import '../providers/timetable_schedule_provider.dart';

/// Mandatory review & editing screen before saving imported timetable drafts.
class TimetableReviewScreen extends ConsumerStatefulWidget {
  final TimetableImportResult importResult;

  const TimetableReviewScreen({
    super.key,
    required this.importResult,
  });

  @override
  ConsumerState<TimetableReviewScreen> createState() =>
      _TimetableReviewScreenState();
}

class _TimetableReviewScreenState extends ConsumerState<TimetableReviewScreen> {
  late List<TimetableEntry> _drafts;
  bool _replaceExisting = false;
  bool _isSaving = false;
  bool _showRawText = false;

  @override
  void initState() {
    super.initState();
    _drafts = List<TimetableEntry>.from(widget.importResult.entries);
  }

  Future<void> _editDraft(int? index) async {
    final userId = ref.read(authControllerProvider).userId ?? 'guest';
    final subjects = ref.read(academicWorkspaceProvider).subjects;
    final scheduleConfig = ref.read(timetableScheduleProvider);
    final existing = index != null ? _drafts[index] : null;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final teacherCtrl = TextEditingController(text: existing?.teacherName ?? '');
    final roomCtrl = TextEditingController(text: existing?.room ?? '');
    var entryType = existing?.entryType ?? TimetableEntryType.classSession;
    var dayOfWeek = existing?.dayOfWeek ?? scheduleConfig.effectiveTodaySlot();
    var startMins = existing?.startMinutes ?? 540;
    var endMins = existing?.endMinutes ?? 600;
    String? subjectId = existing?.subjectId;
    final dayOptions = List<int>.generate(scheduleConfig.dayCount, (i) => i + 1);
    if (!dayOptions.contains(dayOfWeek)) {
      dayOptions.add(dayOfWeek);
    }

    final updated = await showDialog<TimetableEntry>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> pickTime(bool isStart) async {
              final base = isStart ? startMins : endMins;
              final picked = await showTimePicker(
                context: ctx,
                initialTime: TimeOfDay(hour: base ~/ 60, minute: base % 60),
              );
              if (picked == null) return;
              final total = picked.hour * 60 + picked.minute;
              setModalState(() {
                if (isStart) {
                  startMins = total;
                  if (endMins <= startMins) endMins = (startMins + 60).clamp(0, 1435);
                } else {
                  endMins = total;
                }
              });
            }

            return AppModal(
              title: existing == null ? 'Add Draft Slot' : 'Edit Draft Slot',
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(labelText: 'Class / Slot Title *'),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<TimetableEntryType>(
                      initialValue: entryType,
                      decoration: const InputDecoration(labelText: 'Type'),
                      items: TimetableEntryType.values
                          .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => entryType = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      initialValue: dayOfWeek,
                      decoration: InputDecoration(
                        labelText: scheduleConfig.isDayOrder
                            ? 'Cycle Day'
                            : 'Day of Week',
                      ),
                      items: dayOptions
                          .map(
                            (slot) => DropdownMenuItem(
                              value: slot,
                              child: Text(
                                TimetableEntry.dayLabel(
                                  slot,
                                  config: scheduleConfig,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => dayOfWeek = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => pickTime(true),
                            child: Text('Start: ${TimetableEntry.formatMinutesOfDay(startMins)}'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => pickTime(false),
                            child: Text('End: ${TimetableEntry.formatMinutesOfDay(endMins)}'),
                          ),
                        ),
                      ],
                    ),
                    if (subjects.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String?>(
                        initialValue: subjectId,
                        decoration: const InputDecoration(labelText: 'Link Subject (optional)'),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('None'),
                          ),
                          ...subjects.map(
                            (s) => DropdownMenuItem<String?>(
                              value: s.id,
                              child: Text(s.name),
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          setModalState(() {
                            subjectId = v;
                            if (v != null && titleCtrl.text.trim().isEmpty) {
                              titleCtrl.text =
                                  subjects.firstWhere((s) => s.id == v).name;
                            }
                          });
                        },
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: teacherCtrl,
                      decoration: const InputDecoration(labelText: 'Teacher / Faculty'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: roomCtrl,
                      decoration: const InputDecoration(labelText: 'Room / Lab'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final title = titleCtrl.text.trim();
                    if (title.isEmpty || endMins <= startMins) return;
                    final now = DateTime.now();
                    Navigator.pop(
                      ctx,
                      (existing ??
                              TimetableEntry(
                                id: const Uuid().v4(),
                                userId: userId,
                                title: title,
                                dayOfWeek: dayOfWeek,
                                startMinutes: startMins,
                                endMinutes: endMins,
                                createdAt: now,
                                updatedAt: now,
                              ))
                          .copyWith(
                        title: title,
                        entryType: entryType,
                        dayOfWeek: dayOfWeek,
                        startMinutes: startMins,
                        endMinutes: endMins,
                        subjectId: subjectId,
                        teacherName: teacherCtrl.text.trim().isEmpty
                            ? null
                            : teacherCtrl.text.trim(),
                        room: roomCtrl.text.trim().isEmpty ? null : roomCtrl.text.trim(),
                        updatedAt: now,
                      ),
                    );
                  },
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );

    if (updated == null) return;
    setState(() {
      if (index != null) {
        _drafts[index] = updated;
      } else {
        _drafts.add(updated);
      }
      _drafts.sort((a, b) {
        final dayCmp = a.dayOfWeek.compareTo(b.dayOfWeek);
        return dayCmp != 0 ? dayCmp : a.startMinutes.compareTo(b.startMinutes);
      });
    });
  }

  Future<void> _saveAll() async {
    if (_drafts.isEmpty) return;
    setState(() => _isSaving = true);
    try {
      await ref.read(timetableProvider.notifier).saveImportedEntries(
            _drafts,
            replaceExisting: _replaceExisting,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved ${_drafts.length} timetable slot(s).')),
        );
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final repo = ref.read(timetableRepositoryProvider);
    final scheduleConfig = ref.watch(timetableScheduleProvider);

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppTopBar(
        title: 'Review Extracted Timetable',
        actions: [
          IconButton(
            tooltip: 'Add slot',
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _editDraft(null),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppDimensions.contentMaxWidth),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    AppCard.standard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              AppStatusPill(
                                label: widget.importResult.usedAi
                                    ? 'AI Extracted'
                                    : 'OCR / Pattern Parsed',
                                color: widget.importResult.usedAi
                                    ? AppColors.primaryLight
                                    : AppColors.info,
                              ),
                              Text(
                                '${_drafts.length} slot(s) ready to review',
                                style: AppTypography.body.copyWith(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          if (widget.importResult.warningMessage != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              widget.importResult.warningMessage!,
                              style: AppTypography.caption.copyWith(color: AppColors.warning),
                            ),
                          ],
                          if (widget.importResult.rawExtractedText.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            TextButton(
                              onPressed: () =>
                                  setState(() => _showRawText = !_showRawText),
                              child: Text(_showRawText
                                  ? 'Hide Raw Extracted Text'
                                  : 'Show Raw Extracted Text'),
                            ),
                            if (_showRawText)
                              Text(
                                widget.importResult.rawExtractedText,
                                style: AppTypography.caption.copyWith(color: textSecondary),
                              ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    if (_drafts.isEmpty)
                      AppEmptyState(
                        icon: Icons.schedule_rounded,
                        title: 'No slots parsed yet',
                        description: 'Tap + in the top bar to add classes manually before saving.',
                        actionText: 'Add Class Slot',
                        onAction: () => _editDraft(null),
                      )
                    else
                      ..._drafts.asMap().entries.map((item) {
                        final idx = item.key;
                        final slot = item.value;
                        final conflicts = repo.findConflicts(slot, _drafts);
                        final accent = AppColors.colorForSubject(name: slot.title);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard.standard(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Container(
                                  width: 6,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: conflicts.isNotEmpty
                                        ? AppColors.destructive
                                        : accent,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        slot.title,
                                        style: AppTypography.body.copyWith(
                                          color: textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '${TimetableEntry.dayLabel(slot.dayOfWeek, config: scheduleConfig, short: true)} • ${slot.timeRangeFormatted} • ${slot.entryType.label}',
                                        style: AppTypography.caption
                                            .copyWith(color: textSecondary),
                                      ),
                                      if ((slot.room?.isNotEmpty ?? false) ||
                                          (slot.teacherName?.isNotEmpty ?? false))
                                        Text(
                                          [
                                            if (slot.room?.isNotEmpty ?? false)
                                              'Room ${slot.room!}',
                                            if (slot.teacherName?.isNotEmpty ?? false)
                                              slot.teacherName!,
                                          ].join(' • '),
                                          style: AppTypography.caption
                                              .copyWith(color: textSecondary),
                                        ),
                                      if (conflicts.isNotEmpty)
                                        Text(
                                          'Time overlap with ${conflicts.first.title}',
                                          style: AppTypography.caption
                                              .copyWith(color: AppColors.destructiveLight),
                                        ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Edit slot',
                                  icon: const Icon(Icons.edit_outlined, size: 19),
                                  onPressed: () => _editDraft(idx),
                                ),
                                IconButton(
                                  tooltip: 'Remove slot',
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 19,
                                    color: AppColors.destructive,
                                  ),
                                  onPressed: () =>
                                      setState(() => _drafts.removeAt(idx)),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.adaptiveSurface(context),
                  border: Border(
                    top: BorderSide(color: AppColors.adaptiveSeparator(context)),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          AppGlassCheckCircle(
                            value: _replaceExisting,
                            activeColor: AppColors.primary,
                            semanticLabel: 'Replace existing timetable with this import',
                            onChanged: (v) => setState(() => _replaceExisting = v),
                          ),
                          Expanded(
                            child: Text(
                              'Replace existing timetable with this import',
                              style: AppTypography.bodySmall.copyWith(color: textPrimary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      AppButton.primary(
                        text: 'Save ${_drafts.length} Timetable Slot(s)',
                        isLoading: _isSaving,
                        onPressed: _drafts.isEmpty ? null : _saveAll,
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
}
