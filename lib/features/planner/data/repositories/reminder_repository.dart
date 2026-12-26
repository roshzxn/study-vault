import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/features/tasks/domain/models/academic_task.dart';
import '../../domain/models/academic_event.dart';
import '../../domain/models/attendance_record.dart';
import '../../domain/models/exam_goal_item.dart';
import '../../domain/models/reminder_item.dart';

/// SQLite-backed in-app notification & reminder engine (zero native notification dependencies).
class ReminderRepository {
  final LocalDbService _localDb;
  final Uuid _uuid = const Uuid();

  ReminderRepository({LocalDbService? localDb})
      : _localDb = localDb ?? LocalDbService.instance;

  Future<List<ReminderItem>> fetchReminders({
    required String userId,
    bool includeDismissed = false,
  }) async {
    final db = await _localDb.database;
    final where = includeDismissed
        ? 'user_id = ?'
        : 'user_id = ? AND is_dismissed = 0';
    final rows = await db.query(
      'in_app_reminders',
      where: where,
      whereArgs: [userId],
      orderBy: 'is_read ASC, trigger_at DESC',
    );
    return rows.map(ReminderItem.fromMap).toList();
  }

  Future<ReminderItem> createReminder(ReminderItem item) async {
    final db = await _localDb.database;
    final record = item.copyWith(
      id: item.id.isEmpty ? _uuid.v4() : item.id,
    );
    await db.insert(
      'in_app_reminders',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return record;
  }

  Future<void> markRead(String id) async {
    final db = await _localDb.database;
    await db.update(
      'in_app_reminders',
      {'is_read': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> markAllRead(String userId) async {
    final db = await _localDb.database;
    await db.update(
      'in_app_reminders',
      {'is_read': 1},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  Future<void> dismissReminder(String id) async {
    final db = await _localDb.database;
    await db.update(
      'in_app_reminders',
      {'is_dismissed': 1, 'is_read': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Synchronizes automatic student reminders from upcoming tasks, exams, events, and low attendance.
  Future<List<ReminderItem>> syncAutomaticReminders({
    required String userId,
    required List<AcademicTask> tasks,
    required List<ExamGoalItem> exams,
    required List<AcademicEvent> events,
    required List<SubjectAttendanceSummary> attendanceSummaries,
  }) async {
    final db = await _localDb.database;
    final now = DateTime.now();

    Future<void> ensureReminder({
      required String entityType,
      required String entityId,
      required String title,
      required String body,
      required DateTime triggerAt,
    }) async {
      final deterministicId = 'rem_${entityType}_$entityId';
      final existing = await db.query(
        'in_app_reminders',
        where: 'id = ?',
        whereArgs: [deterministicId],
        limit: 1,
      );
      if (existing.isNotEmpty) return;
      await db.insert(
        'in_app_reminders',
        ReminderItem(
          id: deterministicId,
          userId: userId,
          entityType: entityType,
          entityId: entityId,
          title: title,
          body: body,
          triggerAt: triggerAt,
          createdAt: now,
        ).toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    // 1. Overdue or due-within-24h tasks (or explicit reminder_at due)
    for (final t in tasks) {
      if (t.isCompleted) continue;
      if (t.isOverdue) {
        await ensureReminder(
          entityType: 'task_overdue',
          entityId: t.id,
          title: 'Overdue: ${t.title}',
          body: '${t.taskType.label} is past its due date.',
          triggerAt: t.dueDate ?? now,
        );
      } else if (t.reminderAt != null && !t.reminderAt!.isAfter(now)) {
        await ensureReminder(
          entityType: 'task_reminder',
          entityId: t.id,
          title: 'Reminder: ${t.title}',
          body: '${t.taskType.label} scheduled for review now.',
          triggerAt: t.reminderAt!,
        );
      } else if (t.dueDate != null &&
          t.dueDate!.difference(now).inHours <= 24 &&
          !t.dueDate!.isBefore(now.subtract(const Duration(hours: 2)))) {
        await ensureReminder(
          entityType: 'task_due_soon',
          entityId: t.id,
          title: 'Due Soon: ${t.title}',
          body: '${t.taskType.label} is due within 24 hours.',
          triggerAt: now,
        );
      }
    }

    // 2. Exam countdown reminders inside reminder window
    for (final exam in exams) {
      if (exam.isCompleted) continue;
      final remaining = exam.daysRemaining;
      if (remaining >= 0 && remaining <= exam.reminderDaysBefore) {
        final dayLabel = remaining == 0
            ? 'today'
            : (remaining == 1 ? 'tomorrow' : 'in $remaining days');
        await ensureReminder(
          entityType: 'exam_countdown',
          entityId: exam.id,
          title: 'Exam $dayLabel: ${exam.title}',
          body: '${exam.subject} • Syllabus ${exam.syllabusPercent}% ready.',
          triggerAt: now,
        );
      }
    }

    // 3. Calendar events with reminderAt due or occurring tomorrow/today
    for (final ev in events) {
      if (ev.reminderAt != null && !ev.reminderAt!.isAfter(now)) {
        await ensureReminder(
          entityType: 'event_reminder',
          entityId: ev.id,
          title: 'Event: ${ev.title}',
          body: '${ev.eventType.label} reminder triggered.',
          triggerAt: ev.reminderAt!,
        );
      }
    }

    // 4. Low attendance alerts
    for (final summary in attendanceSummaries) {
      if (summary.isBelowTarget && summary.totalClasses >= 3) {
        await ensureReminder(
          entityType: 'attendance_low',
          entityId: summary.subjectId,
          title: 'Attendance Alert: ${summary.subjectName}',
          body:
              '${summary.percentage.toStringAsFixed(0)}% (target ${summary.targetPercent}%). Attend next ${summary.classesNeededForTarget} class(es).',
          triggerAt: now,
        );
      }
    }

    return fetchReminders(userId: userId);
  }
}
