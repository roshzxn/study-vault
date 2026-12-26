import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
import 'package:study_vault/features/planner/presentation/providers/timetable_schedule_provider.dart';
import 'package:study_vault/features/tasks/presentation/providers/tasks_provider.dart';
import '../../../planner/domain/models/academic_event.dart';
import '../../domain/models/calendar_item.dart';
import '../../../planner/domain/models/timetable_entry.dart';
import '../../../tasks/domain/models/academic_task.dart';

/// Aggregates recurring timetable slots for a date with Exams, Tasks, Holidays & Events.
List<CalendarItem> buildCalendarItemsForDate({
  required DateTime date,
  required List<TimetableEntry> timetable,
  required List<ExamGoalItemRef> exams,
  required List<AcademicTask> tasks,
  required List<AcademicEvent> events,
  Map<String, String> subjectNamesById = const {},
  int? overrideDaySlot,
  bool includeTimetable = true,
}) {
  final items = <CalendarItem>[];
  final targetSlot = overrideDaySlot ?? date.weekday;
  final targetDay = DateTime(date.year, date.month, date.day);

  // 1. Holidays & Custom Events (check holidays first so user sees breaks clearly)
  for (final ev in events) {
    if (!ev.occursOnDate(date)) continue;
    final kind = ev.eventType == AcademicEventType.holiday
        ? CalendarItemKind.holiday
        : (ev.eventType == AcademicEventType.milestone
            ? CalendarItemKind.milestone
            : CalendarItemKind.event);
    items.add(
      CalendarItem(
        id: 'ev_${ev.id}_${date.toIso8601String().split('T').first}',
        sourceId: ev.id,
        title: ev.title,
        subtitle: ev.notes ?? ev.eventType.label,
        kind: kind,
        dateTime: DateTime(date.year, date.month, date.day, ev.startDate.hour, ev.startDate.minute),
        endTime: ev.endDate,
        isAllDay: ev.isAllDay,
        subjectId: ev.subjectId,
        subjectName: ev.subjectId != null ? subjectNamesById[ev.subjectId!] : null,
        colorHex: ev.colorHex,
      ),
    );
  }

  // 2. Classes from Timetable for matching weekday or active Day-Order slot
  if (includeTimetable) {
    for (final cls in timetable) {
      if (cls.dayOfWeek != targetSlot) continue;
      if (cls.entryType == TimetableEntryType.breakTime) continue;
      if (!cls.isRecurring && cls.specificDate != null) {
        final spec = DateTime.tryParse(cls.specificDate!);
        if (spec != null &&
            (spec.year != date.year || spec.month != date.month || spec.day != date.day)) {
          continue;
        }
      }
      final start = targetDay.add(Duration(minutes: cls.startMinutes));
      final end = targetDay.add(Duration(minutes: cls.endMinutes));
      items.add(
        CalendarItem(
          id: 'tt_${cls.id}_${targetDay.toIso8601String().split('T').first}',
          sourceId: cls.id,
          title: cls.title,
          subtitle: [
            if (cls.room != null && cls.room!.isNotEmpty) 'Room ${cls.room}',
            if (cls.teacherName != null && cls.teacherName!.isNotEmpty) cls.teacherName!,
          ].join(' • '),
          kind: CalendarItemKind.classSession,
          dateTime: start,
          endTime: end,
          subjectId: cls.subjectId,
          subjectName: cls.subjectId != null ? subjectNamesById[cls.subjectId!] : null,
          room: cls.room,
          colorHex: cls.colorHex,
        ),
      );
    }
  }

  // 3. Exams on this date
  for (final exam in exams) {
    if (exam.year == date.year && exam.month == date.month && exam.day == date.day) {
      items.add(
        CalendarItem(
          id: 'ex_${exam.id}',
          sourceId: exam.id,
          title: exam.title,
          subtitle: [
            exam.subject,
            if (exam.room != null && exam.room!.isNotEmpty) 'Room ${exam.room}',
            if (exam.examTime != null && exam.examTime!.isNotEmpty) exam.examTime!,
          ].join(' • '),
          kind: CalendarItemKind.exam,
          dateTime: DateTime(date.year, date.month, date.day, 9, 0),
          isAllDay: exam.examTime == null || exam.examTime!.isEmpty,
          isCompleted: exam.isCompleted,
          subjectId: exam.subjectId,
          subjectName: exam.subject,
          room: exam.room,
        ),
      );
    }
  }

  // 4. Tasks & Assignments due on this date
  for (final task in tasks) {
    final due = task.dueDate;
    if (due == null) continue;
    if (due.year == date.year && due.month == date.month && due.day == date.day) {
      final kind = (task.taskType == AcademicTaskType.assignment ||
              task.taskType == AcademicTaskType.project)
          ? CalendarItemKind.assignment
          : (task.taskType == AcademicTaskType.milestone
              ? CalendarItemKind.milestone
              : CalendarItemKind.task);
      items.add(
        CalendarItem(
          id: 'tk_${task.id}',
          sourceId: task.id,
          title: task.title,
          subtitle: '${task.taskType.label} • ${task.priority.label}',
          kind: kind,
          dateTime: due,
          isAllDay: due.hour == 0 && due.minute == 0,
          isCompleted: task.isCompleted,
          subjectId: task.subjectId,
          subjectName: task.subjectId != null ? subjectNamesById[task.subjectId!] : null,
        ),
      );
    }
  }

  items.sort((a, b) {
    if (a.isAllDay != b.isAllDay) return a.isAllDay ? -1 : 1;
    return a.dateTime.compareTo(b.dateTime);
  });
  return items;
}

/// Lightweight adapter separating ExamGoalItem coupling in helper test calls.
class ExamGoalItemRef {
  final String id;
  final String title;
  final String subject;
  final String? subjectId;
  final int year;
  final int month;
  final int day;
  final String? room;
  final String? examTime;
  final bool isCompleted;

  const ExamGoalItemRef({
    required this.id,
    required this.title,
    required this.subject,
    this.subjectId,
    required this.year,
    required this.month,
    required this.day,
    this.room,
    this.examTime,
    this.isCompleted = false,
  });
}

final calendarItemsForDayProvider = Provider.family<List<CalendarItem>, DateTime>((ref, date) {
  final timetable = ref.watch(timetableProvider).valueOrNull ?? const [];
  final scheduleConfig = ref.watch(timetableScheduleProvider);
  final exams = ref.watch(examsProvider).valueOrNull ?? const [];
  final tasks = ref.watch(tasksProvider).tasks;
  final events = ref.watch(academicEventsProvider).valueOrNull ?? const [];
  final subjects = ref.watch(academicWorkspaceProvider.select((s) => s.subjects));
  final subjectMap = {for (final s in subjects) s.id: s.name};

  final now = DateTime.now();
  final isToday =
      date.year == now.year && date.month == now.month && date.day == now.day;

  return buildCalendarItemsForDate(
    date: date,
    timetable: timetable,
    exams: exams
        .map((e) => ExamGoalItemRef(
              id: e.id,
              title: e.title,
              subject: e.subject,
              subjectId: e.subjectId,
              year: e.targetDate.year,
              month: e.targetDate.month,
              day: e.targetDate.day,
              room: e.room,
              examTime: e.examTime,
              isCompleted: e.isCompleted,
            ))
        .toList(),
    tasks: tasks,
    events: events,
    subjectNamesById: subjectMap,
    overrideDaySlot:
        scheduleConfig.isDayOrder && isToday ? scheduleConfig.clampedActiveDayIndex : null,
    includeTimetable: !scheduleConfig.isDayOrder || isToday,
  );
});
