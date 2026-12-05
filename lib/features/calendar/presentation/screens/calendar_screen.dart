import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/planner/domain/models/academic_event.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
import '../../domain/models/calendar_item.dart';
import '../providers/calendar_provider.dart';

enum CalendarViewMode { month, week, day }

/// Unified Apple Calendar–inspired view combining Monthly Grid, Weekly Strip, and Daily Agenda.
class CalendarScreen extends ConsumerStatefulWidget {
  final bool openCreateOnLoad;

  const CalendarScreen({super.key, this.openCreateOnLoad = false});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  CalendarViewMode _mode = CalendarViewMode.month;
  late DateTime _selectedDate;
  late DateTime _focusedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _focusedMonth = DateTime(now.year, now.month, 1);
    if (widget.openCreateOnLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showAddEventSheet();
      });
    }
  }

  Future<void> _showAddEventSheet() async {
    final subjects = ref.read(academicWorkspaceProvider).subjects;
    final titleCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var type = AcademicEventType.event;
    var date = _selectedDate;
    var isAllDay = true;
    var addReminder = true;
    String? subjectId;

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
                  'New Calendar Event',
                  style: AppTypography.title.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    AcademicEventType.event,
                    AcademicEventType.holiday,
                    AcademicEventType.milestone,
                  ].map((t) {
                    return ChoiceChip(
                      label: Text(t.label),
                      selected: type == t,
                      onSelected: (_) => setSheetState(() => type = t),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  label: 'Title *',
                  hint: type == AcademicEventType.holiday
                      ? 'e.g. Spring Break'
                      : 'e.g. Science Symposium',
                  controller: titleCtrl,
                ),
                const SizedBox(height: 12),
                if (subjects.isNotEmpty) ...[
                  DropdownButtonFormField<String?>(
                    initialValue: subjectId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Subject (optional)'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('None / Campus-wide')),
                      ...subjects.map(
                        (s) => DropdownMenuItem(value: s.id, child: Text(s.name)),
                      ),
                    ],
                    onChanged: (v) => setSheetState(() => subjectId = v),
                  ),
                  const SizedBox(height: 10),
                ],
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Date'),
                  subtitle: Text('${date.day}/${date.month}/${date.year}'),
                  trailing: const Icon(Icons.calendar_today_rounded, size: 18),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: date,
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) setSheetState(() => date = picked);
                  },
                ),
                Row(
                  children: [
                    Checkbox(
                      value: isAllDay,
                      onChanged: (v) => setSheetState(() => isAllDay = v ?? true),
                    ),
                    const Text('All-day event'),
                    const Spacer(),
                    Checkbox(
                      value: addReminder,
                      onChanged: (v) => setSheetState(() => addReminder = v ?? true),
                    ),
                    const Text('Remind me'),
                  ],
                ),
                AppTextField(
                  label: 'Notes (optional)',
                  hint: 'Location or details',
                  controller: notesCtrl,
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                AppButton.primary(
                  text: 'Save to Calendar',
                  onPressed: () async {
                    final title = titleCtrl.text.trim();
                    if (title.isEmpty) return;
                    await ref.read(academicEventsProvider.notifier).addEvent(
                          title: title,
                          eventType: type,
                          startDate: date,
                          isAllDay: isAllDay,
                          subjectId: subjectId,
                          reminderAt: addReminder
                              ? date.subtract(const Duration(hours: 2))
                              : null,
                          notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                        );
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
    final dayItems = ref.watch(calendarItemsForDayProvider(_selectedDate));
    final unreadReminders = ref.watch(unreadReminderCountProvider);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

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
                  title: _monthName(_focusedMonth.month, _focusedMonth.year),
                  subtitle: 'Classes, exams, deadlines & holidays',
                  actions: [
                    IconButton(
                      tooltip: 'Add Event or Holiday',
                      onPressed: _showAddEventSheet,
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
                  child: SegmentedButton<CalendarViewMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: CalendarViewMode.month, label: Text('Month')),
                      ButtonSegment(value: CalendarViewMode.week, label: Text('Week')),
                      ButtonSegment(value: CalendarViewMode.day, label: Text('Day')),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (s) {
                      if (s.isNotEmpty) setState(() => _mode = s.first);
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                    children: [
                      if (_mode == CalendarViewMode.month) _buildMonthGrid(context),
                      if (_mode == CalendarViewMode.week) _buildWeekStrip(context),
                      if (_mode != CalendarViewMode.day) const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _selectedDateLabel(_selectedDate).toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sectionHeader.copyWith(color: textSecondary),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () {
                              final now = DateTime.now();
                              setState(() {
                                _selectedDate = DateTime(now.year, now.month, now.day);
                                _focusedMonth = DateTime(now.year, now.month, 1);
                              });
                            },
                            child: const Text('Today'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (dayItems.isEmpty)
                        AppEmptyState(
                          icon: Icons.event_available_rounded,
                          title: 'Nothing scheduled on this day',
                          description: 'Add a class, task, exam, or holiday to keep everything organized.',
                          actionText: 'Add Event / Holiday',
                          onAction: _showAddEventSheet,
                        )
                      else
                        ...dayItems.map(
                          (item) => _CalendarAgendaTile(
                            item: item,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMonthGrid(BuildContext context) {
    final firstOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final leadingBlanks = firstOfMonth.weekday - 1; // Mon = 0 .. Sun = 6
    final totalCells = leadingBlanks + daysInMonth;
    final rows = (totalCells / 7).ceil();
    final today = DateTime.now();
    final colorScheme = Theme.of(context).colorScheme;
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppCard.standard(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: () => setState(() {
                  _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1, 1);
                }),
              ),
              Expanded(
                child: Text(
                  _monthName(_focusedMonth.month, _focusedMonth.year),
                  textAlign: TextAlign.center,
                  style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: () => setState(() {
                  _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1);
                }),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                .map(
                  (d) => Expanded(
                    child: Text(
                      d,
                      textAlign: TextAlign.center,
                      style: AppTypography.caption.copyWith(
                        color: textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 6),
          ...List.generate(rows, (row) {
            return Row(
              children: List.generate(7, (col) {
                final cellIndex = row * 7 + col;
                final dayNumber = cellIndex - leadingBlanks + 1;
                if (dayNumber < 1 || dayNumber > daysInMonth) {
                  return const Expanded(child: SizedBox(height: 44));
                }
                final date = DateTime(_focusedMonth.year, _focusedMonth.month, dayNumber);
                final isSelected = date.year == _selectedDate.year &&
                    date.month == _selectedDate.month &&
                    date.day == _selectedDate.day;
                final isToday = date.year == today.year &&
                    date.month == today.month &&
                    date.day == today.day;
                final items = ref.watch(calendarItemsForDayProvider(date));

                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedDate = date),
                    child: Container(
                      height: 44,
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary
                            : (isToday
                                ? AppColors.primary.withValues(alpha: 0.14)
                                : Colors.transparent),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$dayNumber',
                            style: AppTypography.caption.copyWith(
                              color: isSelected ? Colors.white : textPrimary,
                              fontWeight: isToday || isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          if (items.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: items.take(3).map((item) {
                                return Container(
                                  width: 5,
                                  height: 5,
                                  margin: const EdgeInsets.symmetric(horizontal: 1),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? Colors.white
                                        : item.accentColor(colorScheme),
                                    shape: BoxShape.circle,
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildWeekStrip(BuildContext context) {
    final monday =
        _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1));
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppCard.standard(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: List.generate(7, (idx) {
          final day = monday.add(Duration(days: idx));
          final isSelected = day.year == _selectedDate.year &&
              day.month == _selectedDate.month &&
              day.day == _selectedDate.day;
          final count = ref.watch(calendarItemsForDayProvider(day)).length;
          const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedDate = day),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Text(
                      labels[idx],
                      style: AppTypography.caption.copyWith(
                        color: isSelected ? Colors.white70 : textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${day.day}',
                      style: AppTypography.body.copyWith(
                        color: isSelected ? Colors.white : textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      count > 0 ? '•$count' : '',
                      style: TextStyle(
                        fontSize: 10,
                        color: isSelected ? Colors.white : AppColors.primaryLight,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  String _monthName(int month, int year) {
    const names = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${names[month - 1]} $year';
  }

  String _selectedDateLabel(DateTime d) {
    final now = DateTime.now();
    if (d.year == now.year && d.month == now.month && d.day == now.day) {
      return 'Today • ${d.day}/${d.month}/${d.year}';
    }
    return '${d.day}/${d.month}/${d.year}';
  }
}

class _CalendarAgendaTile extends StatelessWidget {
  final CalendarItem item;
  final Color textPrimary;
  final Color textSecondary;

  const _CalendarAgendaTile({
    required this.item,
    required this.textPrimary,
    required this.textSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final accent = item.accentColor(Theme.of(context).colorScheme);
    final timeStr = item.isAllDay
        ? 'All Day'
        : '${item.dateTime.hour.toString().padLeft(2, '0')}:${item.dateTime.minute.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard.standard(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 5,
              height: 42,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 58,
              child: Text(
                timeStr,
                style: AppTypography.caption.copyWith(
                  color: textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: AppTypography.body.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.w600,
                      decoration:
                          item.isCompleted ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  if (item.subtitle != null && item.subtitle!.isNotEmpty)
                    Text(
                      item.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(color: textSecondary),
                    ),
                ],
              ),
            ),
            AppStatusPill(label: item.kindLabel, color: accent),
          ],
        ),
      ),
    );
  }
}
