import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
import 'package:study_vault/features/profile/presentation/providers/profile_provider.dart';
import '../../domain/models/calendar_item.dart';
import '../providers/calendar_provider.dart';
import '../widgets/calendar_event_editor_sheet.dart';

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

  Future<void> _showAddEventSheet() => CalendarEventEditorSheet.show(
        context,
        initialDate: _selectedDate,
      );

  @override
  Widget build(BuildContext context) {
    final dayItems = ref.watch(calendarItemsForDayProvider(_selectedDate));
    final unreadReminders = ref.watch(unreadReminderCountProvider);
    final prefs = PersonalizationScope.of(context);
    final accent = prefs.accent;
    final adaptiveAccent = accent.adaptive(context);
    final profile = ref.watch(profileDataProvider).valueOrNull;
    final fullName = profile?['full_name']?.toString().trim();
    final initial = (fullName != null && fullName.isNotEmpty)
        ? fullName[0].toUpperCase()
        : 'S';
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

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
                  title: _monthName(_focusedMonth.month, _focusedMonth.year),
                  subtitle: 'Classes, exams & deadlines',
                  actions: [
                    AppGlassIconButton(
                      icon: Icons.add_rounded,
                      tooltip: 'Add Event or Holiday',
                      onPressed: _showAddEventSheet,
                    ),
                    const SizedBox(width: 8),
                    AppGlassIconButton(
                      icon: Icons.notifications_none_rounded,
                      tooltip: 'Reminders',
                      badgeCount: unreadReminders,
                      onPressed: () => context.push('/reminders'),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Profile & Study Spaces',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => context.push('/profile'),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: accent.gradient,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.42),
                              width: 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: accent.primary.withValues(alpha: 0.28),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              initial,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: AppSegmentedControl.fromLabels<CalendarViewMode>(
                      groupValue: _mode,
                      labels: const {
                        CalendarViewMode.month: 'Month',
                        CalendarViewMode.week: 'Week',
                        CalendarViewMode.day: 'Day',
                      },
                      onValueChanged: (m) {
                        if (m != null) setState(() => _mode = m);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      4,
                      16,
                      AppDimensions.bottomNavClearance(context),
                    ),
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
                            style: TextButton.styleFrom(foregroundColor: adaptiveAccent),
                            child: const Text('Today'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (dayItems.isEmpty)
                        AppCard.standard(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.event_available_rounded,
                                size: 28,
                                color: adaptiveAccent,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Nothing scheduled on this day',
                                style: AppTypography.body.copyWith(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Add a class, task, exam, or holiday to keep organized.',
                                textAlign: TextAlign.center,
                                style: AppTypography.caption.copyWith(color: textSecondary),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: _showAddEventSheet,
                                icon: const Icon(Icons.add_rounded, size: 17),
                                label: const Text('Add Event / Holiday'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: accent.primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ],
                          ),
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
          const AppStatusBarScrim(),
        ],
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
    final accent = PersonalizationScope.of(context).accent;
    final adaptiveAccent = accent.adaptive(context);
    final isDark = AppColors.isDark(context);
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
                  return const Expanded(child: SizedBox(height: 39));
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
                    child: AnimatedContainer(
                      duration: AppAnimations.fast,
                      curve: AppAnimations.appleEaseOut,
                      height: 39,
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: isSelected ? accent.gradient : null,
                        color: isSelected
                            ? null
                            : (isToday
                                ? accent.primary.withValues(alpha: 0.16)
                                : Colors.transparent),
                        border: isToday && !isSelected
                            ? Border.all(
                                color: adaptiveAccent.withValues(alpha: 0.55),
                                width: 1.0,
                              )
                            : null,
                        boxShadow: isSelected
                            ? AppElevation.glassOrb(accent.primary, isDark)
                            : null,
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
    final accent = PersonalizationScope.of(context).accent;
    final adaptiveAccent = accent.adaptive(context);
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
              child: AnimatedContainer(
                duration: AppAnimations.fast,
                curve: AppAnimations.appleEaseOut,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  gradient: isSelected ? accent.gradient : null,
                  color: isSelected ? null : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: isSelected
                      ? AppElevation.glassOrb(accent.primary, AppColors.isDark(context))
                      : null,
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
                        color: isSelected ? Colors.white : adaptiveAccent,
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
