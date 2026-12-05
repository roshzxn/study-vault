import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import '../../domain/models/timetable_entry.dart';
import '../providers/planner_providers.dart';
import '../screens/timetable_import_screen.dart';

/// Timetable tab supporting Daily Timeline, Weekly Grid, Manual Create/Edit, Breaks & AI/OCR Import.
class TimetableTabView extends ConsumerStatefulWidget {
  final bool openCreateImmediately;

  const TimetableTabView({super.key, this.openCreateImmediately = false});

  @override
  ConsumerState<TimetableTabView> createState() => _TimetableTabViewState();
}

class _TimetableTabViewState extends ConsumerState<TimetableTabView> {
  int _selectedDay = DateTime.now().weekday; // 1..7
  bool _weeklyGridMode = false;

  @override
  void initState() {
    super.initState();
    if (widget.openCreateImmediately) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showSlotEditor();
      });
    }
  }

  Future<void> _showSlotEditor({TimetableEntry? existing}) async {
    final subjects = ref.read(academicWorkspaceProvider).subjects;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final teacherCtrl = TextEditingController(text: existing?.teacherName ?? '');
    final roomCtrl = TextEditingController(text: existing?.room ?? '');
    var entryType = existing?.entryType ?? TimetableEntryType.classSession;
    var dayOfWeek = existing?.dayOfWeek ?? _selectedDay;
    var startMins = existing?.startMinutes ?? 540;
    var endMins = existing?.endMinutes ?? 600;
    var isRecurring = existing?.isRecurring ?? true;
    String? subjectId = existing?.subjectId;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            Future<void> pickTime(bool isStart) async {
              final base = isStart ? startMins : endMins;
              final picked = await showTimePicker(
                context: ctx,
                initialTime: TimeOfDay(hour: base ~/ 60, minute: base % 60),
              );
              if (picked == null) return;
              final total = picked.hour * 60 + picked.minute;
              setSheetState(() {
                if (isStart) {
                  startMins = total;
                  if (endMins <= startMins) {
                    endMins = (startMins + 55).clamp(0, 1435);
                  }
                } else {
                  endMins = total;
                }
              });
            }

            return Padding(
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
                      existing == null ? 'Add Timetable Slot' : 'Edit Timetable Slot',
                      style: AppTypography.title.copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<TimetableEntryType>(
                      showSelectedIcon: false,
                      segments: TimetableEntryType.values
                          .map((t) => ButtonSegment(value: t, label: Text(t.label)))
                          .toList(),
                      selected: {entryType},
                      onSelectionChanged: (s) {
                        if (s.isNotEmpty) {
                          setSheetState(() {
                            entryType = s.first;
                            if (entryType == TimetableEntryType.breakTime &&
                                titleCtrl.text.trim().isEmpty) {
                              titleCtrl.text = 'Break';
                            }
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    if (subjects.isNotEmpty &&
                        entryType != TimetableEntryType.breakTime) ...[
                      DropdownButtonFormField<String?>(
                        initialValue: subjectId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Subject (optional)',
                        ),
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
                          setSheetState(() {
                            subjectId = v;
                            if (v != null) {
                              final sub = subjects.firstWhere((s) => s.id == v);
                              if (titleCtrl.text.trim().isEmpty) {
                                titleCtrl.text = sub.name;
                              }
                              if ((sub.teacherName?.isNotEmpty ?? false) &&
                                  teacherCtrl.text.trim().isEmpty) {
                                teacherCtrl.text = sub.teacherName!;
                              }
                              if ((sub.room?.isNotEmpty ?? false) &&
                                  roomCtrl.text.trim().isEmpty) {
                                roomCtrl.text = sub.room!;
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
                      controller: titleCtrl,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: dayOfWeek,
                      decoration: const InputDecoration(labelText: 'Day of Week'),
                      items: List.generate(
                        7,
                        (i) => DropdownMenuItem(
                          value: i + 1,
                          child: Text(TimetableEntry.dayNameFull(i + 1)),
                        ),
                      ),
                      onChanged: (v) {
                        if (v != null) setSheetState(() => dayOfWeek = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => pickTime(true),
                            icon: const Icon(Icons.access_time_rounded, size: 17),
                            label: Text(TimetableEntry.formatMinutesOfDay(startMins)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => pickTime(false),
                            icon: const Icon(Icons.access_time_filled_rounded, size: 17),
                            label: Text(TimetableEntry.formatMinutesOfDay(endMins)),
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
                            controller: teacherCtrl,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppTextField(
                            label: 'Classroom',
                            hint: 'e.g. B204',
                            controller: roomCtrl,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Checkbox(
                          value: isRecurring,
                          onChanged: (v) =>
                              setSheetState(() => isRecurring = v ?? true),
                        ),
                        const Text('Repeats every week'),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AppButton.primary(
                      text: existing == null ? 'Save Slot' : 'Update Slot',
                      onPressed: () async {
                        final title = titleCtrl.text.trim();
                        if (title.isEmpty || endMins <= startMins) return;
                        await ref.read(timetableProvider.notifier).saveSlot(
                              id: existing?.id,
                              subjectId: subjectId,
                              title: title,
                              entryType: entryType,
                              dayOfWeek: dayOfWeek,
                              startMinutes: startMins,
                              endMinutes: endMins,
                              teacherName: teacherCtrl.text,
                              room: roomCtrl.text,
                              isRecurring: isRecurring,
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final entriesAsync = ref.watch(timetableProvider);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return entriesAsync.when(
      loading: () => const AppLoadingState(message: 'Loading timetable...'),
      error: (e, _) => AppErrorState(
        message: '$e',
        onRetry: () => ref.read(timetableProvider.notifier).refresh(),
      ),
      data: (entries) {
        final daySlots = entries.where((e) => e.dayOfWeek == _selectedDay).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final seg = SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment(value: false, label: Text('Daily')),
                    ButtonSegment(value: true, label: Text('Weekly')),
                  ],
                  selected: {_weeklyGridMode},
                  onSelectionChanged: (s) {
                    if (s.isNotEmpty) setState(() => _weeklyGridMode = s.first);
                  },
                );
                final importBtn = OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const TimetableImportScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.upload_file_rounded, size: 16),
                  label: const Text('Import'),
                );
                final addBtn = IconButton.filledTonal(
                  tooltip: 'Add class or break',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _showSlotEditor(),
                  icon: const Icon(Icons.add_rounded, size: 20),
                );
                if (constraints.maxWidth < 340) {
                  return Wrap(
                    spacing: 6,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [seg, importBtn, addBtn],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: seg),
                    const SizedBox(width: 6),
                    importBtn,
                    const SizedBox(width: 4),
                    addBtn,
                  ],
                );
              },
            ),
            const SizedBox(height: 12),

            if (!_weeklyGridMode) ...[
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 7,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final dow = idx + 1;
                    final selected = dow == _selectedDay;
                    final count = entries.where((e) => e.dayOfWeek == dow).length;
                    return ChoiceChip(
                      label: Text('${TimetableEntry.dayNameShort(dow)}${count > 0 ? ' ($count)' : ''}'),
                      selected: selected,
                      onSelected: (_) => setState(() => _selectedDay = dow),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              if (daySlots.isEmpty)
                AppEmptyState(
                  icon: Icons.calendar_view_day_rounded,
                  title: 'No classes on ${TimetableEntry.dayNameFull(_selectedDay)}',
                  description: 'Add a class, lab, break, or import your PDF/photo timetable.',
                  actionText: 'Add Class / Break',
                  onAction: () => _showSlotEditor(),
                )
              else
                ...daySlots.map((slot) => _buildSlotTile(context, slot, textPrimary, textSecondary)),
            ] else ...[
              if (entries.isEmpty)
                AppEmptyState(
                  icon: Icons.table_chart_outlined,
                  title: 'Weekly timetable is empty',
                  description: 'Create classes or let AI/OCR extract them from your timetable PDF or image.',
                  actionText: 'Import Timetable',
                  onAction: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const TimetableImportScreen(),
                    ),
                  ),
                )
              else
                ...List.generate(7, (idx) {
                  final dow = idx + 1;
                  final list = entries.where((e) => e.dayOfWeek == dow).toList();
                  if (list.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          TimetableEntry.dayNameFull(dow).toUpperCase(),
                          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
                        ),
                        const SizedBox(height: 6),
                        ...list.map((slot) => _buildSlotTile(context, slot, textPrimary, textSecondary)),
                      ],
                    ),
                  );
                }),
            ],
          ],
        );
      },
    );
  }

  Widget _buildSlotTile(
    BuildContext context,
    TimetableEntry slot,
    Color textPrimary,
    Color textSecondary,
  ) {
    final isBreak = slot.entryType == TimetableEntryType.breakTime;
    final accent = isBreak
        ? textSecondary
        : AppColors.colorForSubject(hex: slot.colorHex, name: slot.title);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard.interactive(
        padding: const EdgeInsets.all(14),
        onTap: () => _showSlotEditor(existing: slot),
        child: Row(
          children: [
            Container(
              width: 5,
              height: 44,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          slot.title,
                          style: AppTypography.body.copyWith(
                            color: textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      AppStatusPill(
                        label: slot.entryType.label,
                        color: accent,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      slot.timeRangeFormatted,
                      if (slot.room?.isNotEmpty ?? false) 'Room ${slot.room!}',
                      if (slot.teacherName?.isNotEmpty ?? false) slot.teacherName!,
                    ].join(' • '),
                    style: AppTypography.caption.copyWith(color: textSecondary),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Delete slot',
              icon: const Icon(Icons.delete_outline_rounded, size: 19),
              onPressed: () => ref.read(timetableProvider.notifier).deleteSlot(slot.id),
            ),
          ],
        ),
      ),
    );
  }
}
