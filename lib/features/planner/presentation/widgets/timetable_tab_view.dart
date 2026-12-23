import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/design_system.dart';
import '../../domain/models/timetable_entry.dart';
import '../../domain/models/timetable_schedule_config.dart';
import '../providers/planner_providers.dart';
import '../providers/timetable_schedule_provider.dart';
import 'timetable_entry_editor_sheet.dart';

/// Timetable tab supporting classic Weekdays and custom Day-Order / Cycle modes,
/// Daily Timeline, Weekly/Cycle Overview, Manual Create/Edit, Breaks & AI/OCR Import.
class TimetableTabView extends ConsumerStatefulWidget {
  final bool openCreateImmediately;

  const TimetableTabView({super.key, this.openCreateImmediately = false});

  @override
  ConsumerState<TimetableTabView> createState() => _TimetableTabViewState();
}

class _TimetableTabViewState extends ConsumerState<TimetableTabView> {
  late int _selectedDay;
  bool _weeklyGridMode = false;

  @override
  void initState() {
    super.initState();
    _selectedDay = ref.read(timetableScheduleProvider).effectiveTodaySlot();
    if (widget.openCreateImmediately) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showSlotEditor();
      });
    }
  }

  int _resolveSelectedDay(TimetableScheduleConfig config) =>
      _selectedDay.clamp(1, config.dayCount);

  Future<void> _showSlotEditor({TimetableEntry? existing}) {
    final config = ref.read(timetableScheduleProvider);
    return TimetableEntryEditorSheet.show(
      context,
      existing: existing,
      initialDay: _resolveSelectedDay(config),
    );
  }

  Future<void> _openCustomizeSheet() {
    return CustomizeTimetableSheet.show(context);
  }

  Future<void> _handleModeChanged(ScheduleMode? mode) async {
    if (mode == null) return;
    final notifier = ref.read(timetableScheduleProvider.notifier);
    await notifier.setMode(mode);
    if (!mounted) return;
    final updated = ref.read(timetableScheduleProvider);
    setState(() {
      _selectedDay = updated.effectiveTodaySlot();
    });
  }

  Future<void> _handleQuickAddDay() async {
    HapticFeedback.lightImpact();
    final newIndex =
        await ref.read(timetableScheduleProvider.notifier).addDay();
    if (!mounted) return;
    setState(() => _selectedDay = newIndex);
  }

  Future<void> _handleAdvanceDay() async {
    HapticFeedback.selectionClick();
    final next =
        await ref.read(timetableScheduleProvider.notifier).advanceToNextDay();
    if (!mounted) return;
    setState(() => _selectedDay = next);
  }

  @override
  Widget build(BuildContext context) {
    final entriesAsync = ref.watch(timetableProvider);
    final config = ref.watch(timetableScheduleProvider);
    final accent = PersonalizationScope.of(context).accent.adaptive(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final selectedDay = _resolveSelectedDay(config);
    final todaySlot = config.effectiveTodaySlot();

    return entriesAsync.when(
      loading: () => const AppLoadingState(message: 'Loading timetable...'),
      error: (e, _) => AppErrorState(
        message: '$e',
        onRetry: () => ref.read(timetableProvider.notifier).refresh(),
      ),
      data: (entries) {
        final daySlots =
            entries.where((e) => e.dayOfWeek == selectedDay).toList();
        final overflowEntries = config.isDayOrder
            ? entries.where((e) => e.dayOfWeek > config.dayCount).toList()
            : const <TimetableEntry>[];

        return ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            AppDimensions.bottomNavClearance(context),
          ),
          children: [
            // Row 1: Schedule Mode (Weekdays | Day Order) + Customize button
            Row(
              children: [
                Expanded(
                  child: AppSegmentedControl.fromLabels<ScheduleMode>(
                    groupValue: config.mode,
                    labels: const {
                      ScheduleMode.weekdays: 'Weekdays',
                      ScheduleMode.dayOrder: 'Day Order',
                    },
                    onValueChanged: _handleModeChanged,
                  ),
                ),
                const SizedBox(width: 8),
                AppGlassIconButton(
                  icon: Icons.tune_rounded,
                  tooltip: 'Customize schedule',
                  size: 38,
                  iconSize: 19,
                  iconColor: config.isDayOrder ? accent : textPrimary,
                  tintColor: config.isDayOrder
                      ? accent.withValues(alpha: 0.14)
                      : null,
                  onPressed: _openCustomizeSheet,
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Row 2: Daily | Weekly view toggle + Import + Add slot
            LayoutBuilder(
              builder: (context, constraints) {
                final seg = AppSegmentedControl.fromLabels<bool>(
                  groupValue: _weeklyGridMode,
                  labels: const {
                    false: 'Daily',
                    true: 'Weekly',
                  },
                  onValueChanged: (v) {
                    if (v != null) setState(() => _weeklyGridMode = v);
                  },
                );
                final importBtn = _GlassActionPill(
                  icon: Icons.upload_file_rounded,
                  label: 'Import',
                  onTap: () => context.push('/timetables/import'),
                );
                final addBtn = AppGlassIconButton(
                  tooltip: 'Add class or break',
                  icon: Icons.add_rounded,
                  size: 38,
                  iconSize: 20,
                  iconColor: accent,
                  tintColor: accent.withValues(alpha: 0.14),
                  onPressed: _showSlotEditor,
                );
                if (constraints.maxWidth < 310) {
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
                    const SizedBox(width: 8),
                    importBtn,
                    const SizedBox(width: 6),
                    addBtn,
                  ],
                );
              },
            ),

            if (config.isDayOrder) ...[
              const SizedBox(height: 10),
              _ActiveCycleBanner(
                activeLabel: config.labelForDay(config.clampedActiveDayIndex),
                accent: accent,
                onTapActive: () => setState(
                  () => _selectedDay = config.clampedActiveDayIndex,
                ),
                onAdvance: _handleAdvanceDay,
                onCustomize: _openCustomizeSheet,
              ),
            ],

            const SizedBox(height: 12),

            if (!_weeklyGridMode) ...[
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: config.dayCount + (config.isDayOrder ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    if (config.isDayOrder && idx == config.dayCount) {
                      return _AddDayChip(
                        accent: accent,
                        onTap: _handleQuickAddDay,
                      );
                    }
                    final daySlot = idx + 1;
                    final selected = daySlot == selectedDay;
                    final isToday = daySlot == todaySlot;
                    final count =
                        entries.where((e) => e.dayOfWeek == daySlot).length;
                    final label = config.labelForDay(daySlot, short: true);
                    return _DaySelectorChip(
                      label: count > 0 ? '$label ($count)' : label,
                      selected: selected,
                      isToday: isToday,
                      accent: accent,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedDay = daySlot);
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              if (daySlots.isEmpty)
                AppEmptyState(
                  icon: Icons.calendar_view_day_rounded,
                  title:
                      'No classes for ${config.labelForDay(selectedDay)}',
                  description:
                      'Add a class, lab, break, or import your PDF/photo timetable.',
                  actionText: 'Add Class / Break',
                  onAction: _showSlotEditor,
                )
              else
                ...daySlots.map(
                  (slot) =>
                      _buildSlotTile(context, slot, textPrimary, textSecondary),
                ),
            ] else ...[
              if (entries.isEmpty)
                AppEmptyState(
                  icon: Icons.table_chart_outlined,
                  title: config.isDayOrder
                      ? 'Cycle timetable is empty'
                      : 'Weekly timetable is empty',
                  description:
                      'Create classes or let AI/OCR extract them from your timetable PDF or image.',
                  actionText: 'Import Timetable',
                  onAction: () => context.push('/timetables/import'),
                )
              else ...[
                ...List.generate(config.dayCount, (idx) {
                  final daySlot = idx + 1;
                  final list =
                      entries.where((e) => e.dayOfWeek == daySlot).toList();
                  if (list.isEmpty) return const SizedBox.shrink();
                  final isToday = daySlot == todaySlot;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                config.labelForDay(daySlot).toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.sectionHeader.copyWith(
                                  color: isToday ? accent : textSecondary,
                                ),
                              ),
                            ),
                            if (isToday) ...[
                              const SizedBox(width: 8),
                              AppStatusPill(
                                label: 'Today',
                                color: accent,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        ...list.map(
                          (slot) => _buildSlotTile(
                            context,
                            slot,
                            textPrimary,
                            textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                if (overflowEntries.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'OUTSIDE CURRENT CYCLE',
                          style: AppTypography.sectionHeader
                              .copyWith(color: AppColors.warning),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'These slots sit beyond ${config.labelForDay(config.dayCount)}. Tap one to reassign it or add more days.',
                          style: AppTypography.caption
                              .copyWith(color: textSecondary),
                        ),
                        const SizedBox(height: 6),
                        ...overflowEntries.map(
                          (slot) => _buildSlotTile(
                            context,
                            slot,
                            textPrimary,
                            textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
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
                      const SizedBox(width: 8),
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
                      if (slot.teacherName?.isNotEmpty ?? false)
                        slot.teacherName!,
                    ].join(' • '),
                    style: AppTypography.caption.copyWith(color: textSecondary),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Delete slot',
              icon: const Icon(Icons.delete_outline_rounded, size: 19),
              onPressed: () =>
                  ref.read(timetableProvider.notifier).deleteSlot(slot.id),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _GlassActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    return AppGlassSurface(
      pill: true,
      variant: AppGlassVariant.elevated,
      borderWidth: 0.85,
      pressedScale: 0.94,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: textPrimary),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTypography.caption.copyWith(
              color: textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _DaySelectorChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isToday;
  final Color accent;
  final VoidCallback onTap;

  const _DaySelectorChip({
    required this.label,
    required this.selected,
    required this.isToday,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppGlassSurface(
      pill: true,
      variant: selected ? AppGlassVariant.elevated : AppGlassVariant.subtle,
      tintColor: selected ? accent.withValues(alpha: isDark ? 0.28 : 0.16) : null,
      borderWidth: selected ? 1.0 : 0.75,
      pressedScale: 0.95,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isToday) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: accent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption.copyWith(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? (isDark ? Colors.white : accent) : (isToday ? textPrimary : textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddDayChip extends StatelessWidget {
  final Color accent;
  final VoidCallback onTap;

  const _AddDayChip({required this.accent, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppGlassSurface(
      pill: true,
      variant: AppGlassVariant.subtle,
      tintColor: accent.withValues(alpha: 0.10),
      borderWidth: 0.85,
      pressedScale: 0.94,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.add_rounded, size: 15, color: accent),
          const SizedBox(width: 4),
          Text(
            'Day',
            style: AppTypography.caption.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActiveCycleBanner extends StatelessWidget {
  final String activeLabel;
  final Color accent;
  final VoidCallback onTapActive;
  final VoidCallback onAdvance;
  final VoidCallback onCustomize;

  const _ActiveCycleBanner({
    required this.activeLabel,
    required this.accent,
    required this.onTapActive,
    required this.onAdvance,
    required this.onCustomize,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);

    return AppGlassSurface(
      borderRadius: BorderRadius.circular(14),
      variant: AppGlassVariant.subtle,
      tintColor: accent.withValues(alpha: isDark ? 0.14 : 0.08),
      borderWidth: 0.8,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTapActive,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Today: $activeLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _SmallGlassButton(
            icon: Icons.skip_next_rounded,
            label: 'Next Day',
            color: accent,
            onTap: onAdvance,
          ),
        ],
      ),
    );
  }
}

class _SmallGlassButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _SmallGlassButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: color.withValues(alpha: 0.34),
            width: 0.75,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTypography.caption.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Liquid Glass bottom sheet for configuring Weekdays vs Day-Order cycle schedules,
/// managing custom Day 1..N labels, reordering, and choosing "Today is Day X".
class CustomizeTimetableSheet extends ConsumerStatefulWidget {
  const CustomizeTimetableSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppBottomSheet.show<void>(
      context: context,
      title: 'Customize Timetable',
      isScrollable: true,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: const CustomizeTimetableSheet(),
    );
  }

  @override
  ConsumerState<CustomizeTimetableSheet> createState() =>
      _CustomizeTimetableSheetState();
}

class _CustomizeTimetableSheetState
    extends ConsumerState<CustomizeTimetableSheet> {
  final TextEditingController _newDayCtrl = TextEditingController();

  @override
  void dispose() {
    _newDayCtrl.dispose();
    super.dispose();
  }

  Future<void> _addDay() async {
    final text = _newDayCtrl.text.trim();
    await ref.read(timetableScheduleProvider.notifier).addDay(
          label: text.isEmpty ? null : text,
        );
    _newDayCtrl.clear();
  }

  Future<void> _renameDay(int dayIndex, String currentLabel) async {
    final controller = TextEditingController(text: currentLabel);
    final newName = await AppModal.show<String>(
      context: context,
      title: 'Rename Day $dayIndex',
      content: AppTextField(
        label: 'Day Label',
        hint: 'e.g. Day 1 • Lab, Shift A',
        controller: controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
      ),
      actions: [
        AppButton.tertiary(
          text: 'Cancel',
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton.primary(
          text: 'Save',
          size: AppButtonSize.md,
          onPressed: () {
            final value = controller.text.trim();
            if (value.isNotEmpty) {
              Navigator.of(context).pop(value);
            }
          },
        ),
      ],
    );
    controller.dispose();
    if (newName != null && newName.isNotEmpty) {
      await ref
          .read(timetableScheduleProvider.notifier)
          .renameDay(dayIndex, newName);
    }
  }

  Future<void> _removeDay(
    int dayIndex,
    TimetableScheduleConfig config,
    List<TimetableEntry> entries,
  ) async {
    final labels = config.normalizedLabels;
    if (labels.length <= 1) return;

    final dayLabel = config.labelForDay(dayIndex);
    final affectedCount =
        entries.where((e) => e.dayOfWeek == dayIndex).length;

    if (affectedCount > 0) {
      final fallbackDay = dayIndex == 1 ? 2 : 1;
      final fallbackLabel = config.labelForDay(fallbackDay);
      final choice = await AppModal.show<String>(
        context: context,
        title: 'Remove $dayLabel?',
        message:
            '$dayLabel has $affectedCount scheduled slot(s). Move those slots to $fallbackLabel or delete them? Later days shift down by one.',
        icon: Icons.warning_amber_rounded,
        isDestructive: true,
        actions: [
          AppButton.tertiary(
            text: 'Cancel',
            onPressed: () => Navigator.of(context).pop('cancel'),
          ),
          AppButton.secondary(
            text: 'Move to $fallbackLabel',
            size: AppButtonSize.md,
            onPressed: () => Navigator.of(context).pop('move'),
          ),
          AppButton.destructive(
            text: 'Delete Slots',
            size: AppButtonSize.md,
            onPressed: () => Navigator.of(context).pop('delete'),
          ),
        ],
      );
      if (choice == null || choice == 'cancel') return;
      await ref.read(timetableProvider.notifier).remapDaysAfterRemoval(
            removedDay: dayIndex,
            reassignToDay: choice == 'move' ? fallbackDay : null,
          );
      await ref.read(timetableScheduleProvider.notifier).removeDay(dayIndex);
      return;
    }

    await ref.read(timetableProvider.notifier).remapDaysAfterRemoval(
          removedDay: dayIndex,
        );
    await ref.read(timetableScheduleProvider.notifier).removeDay(dayIndex);
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(timetableScheduleProvider);
    final entries = ref.watch(timetableProvider).valueOrNull ?? const [];
    final accent = PersonalizationScope.of(context).accent.adaptive(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final labels = config.normalizedLabels;
    final activeDay = config.clampedActiveDayIndex;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'SCHEDULE MODE',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        AppSegmentedControl.fromLabels<ScheduleMode>(
          groupValue: config.mode,
          labels: const {
            ScheduleMode.weekdays: 'Weekdays',
            ScheduleMode.dayOrder: 'Day Order',
          },
          onValueChanged: (mode) {
            if (mode != null) {
              ref.read(timetableScheduleProvider.notifier).setMode(mode);
            }
          },
        ),
        const SizedBox(height: 16),

        if (!config.isDayOrder) ...[
          AppCard.standard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Classic Mon–Sun Mode',
                  style: AppTypography.body.copyWith(
                    color: textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Switch to Day Order to define custom cycle days like Day 1, Day 2, Day 3 or rotating shifts without altering saved slots.',
                  style: AppTypography.caption.copyWith(color: textSecondary),
                ),
                const SizedBox(height: 12),
                AppButton.primary(
                  text: 'Switch to Day Order',
                  size: AppButtonSize.md,
                  onPressed: () => ref
                      .read(timetableScheduleProvider.notifier)
                      .setMode(ScheduleMode.dayOrder),
                ),
              ],
            ),
          ),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'TODAY IS',
                  style: AppTypography.sectionHeader
                      .copyWith(color: textSecondary),
                ),
              ),
              _SmallGlassButton(
                icon: Icons.skip_next_rounded,
                label: 'Advance Day',
                color: accent,
                onTap: () => ref
                    .read(timetableScheduleProvider.notifier)
                    .advanceToNextDay(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(labels.length, (idx) {
              final dayIndex = idx + 1;
              final selected = dayIndex == activeDay;
              return _DaySelectorChip(
                label: labels[idx],
                selected: selected,
                isToday: selected,
                accent: accent,
                onTap: () {
                  HapticFeedback.selectionClick();
                  ref
                      .read(timetableScheduleProvider.notifier)
                      .setActiveDay(dayIndex);
                },
              );
            }),
          ),
          const SizedBox(height: 18),

          Text(
            'CYCLE DAYS (${labels.length})',
            style: AppTypography.sectionHeader.copyWith(color: textSecondary),
          ),
          const SizedBox(height: 8),
          AppGlassSurface(
            borderRadius: BorderRadius.circular(18),
            variant: AppGlassVariant.regular,
            borderWidth: 0.85,
            child: ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: labels.length,
              onReorderItem: (oldIndex, newIndex) async {
                if (newIndex == oldIndex) return;
                await ref
                    .read(timetableProvider.notifier)
                    .remapDaysAfterReorder(
                      fromIndex: oldIndex,
                      toIndex: newIndex,
                      dayCount: labels.length,
                    );
                await ref
                    .read(timetableScheduleProvider.notifier)
                    .reorderDay(oldIndex, newIndex);
              },
              itemBuilder: (context, idx) {
                final dayIndex = idx + 1;
                final label = labels[idx];
                final isToday = dayIndex == activeDay;
                final slotCount =
                    entries.where((e) => e.dayOfWeek == dayIndex).length;

                return Container(
                  key: ValueKey('cycle_day_${idx}_$label'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    border: idx < labels.length - 1
                        ? Border(
                            bottom: BorderSide(
                              color: AppColors.adaptiveSeparator(context),
                              width: 0.5,
                            ),
                          )
                        : null,
                  ),
                  child: Row(
                    children: [
                      ReorderableDragStartListener(
                        index: idx,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(
                            Icons.drag_handle_rounded,
                            size: 19,
                            color: textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: isToday
                              ? accent
                              : AppColors.adaptiveSurfaceSecondary(context),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Text(
                            '$dayIndex',
                            style: AppTypography.caption.copyWith(
                              color: isToday ? Colors.white : textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.body.copyWith(
                                      color: textPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                ),
                                if (isToday) ...[
                                  const SizedBox(width: 6),
                                  AppStatusPill(
                                    label: 'Today',
                                    color: accent,
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              slotCount == 0
                                  ? 'No slots yet'
                                  : '$slotCount slot${slotCount == 1 ? '' : 's'}',
                              style: AppTypography.caption.copyWith(
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Rename $label',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _renameDay(dayIndex, label),
                      ),
                      IconButton(
                        tooltip: 'Remove $label',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: labels.length <= 1
                              ? textSecondary.withValues(alpha: 0.4)
                              : AppColors.destructive,
                        ),
                        onPressed: labels.length <= 1
                            ? null
                            : () => _removeDay(dayIndex, config, entries),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),

          Text(
            'ADD DAY',
            style: AppTypography.sectionHeader.copyWith(color: textSecondary),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: AppTextField(
                  hint: 'Optional name (e.g. ${config.suggestNextLabel()})',
                  controller: _newDayCtrl,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addDay(),
                ),
              ),
              const SizedBox(width: 8),
              AppButton.primary(
                text: 'Add Day',
                size: AppButtonSize.md,
                icon: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
                onPressed: _addDay,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: AppButton.tertiary(
              text: 'Reset to Day 1–Day 6',
              onPressed: () => ref
                  .read(timetableScheduleProvider.notifier)
                  .resetToDefaults(),
            ),
          ),
        ],
      ],
    );
  }
}
