import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import '../../domain/models/study_session.dart';

/// Offline-first repository for Pomodoro, Deep Focus, and Revision study sessions.
class StudySessionRepository {
  final LocalDbService _localDb;
  final Uuid _uuid = const Uuid();

  StudySessionRepository({LocalDbService? localDb})
      : _localDb = localDb ?? LocalDbService.instance;

  Future<List<StudySession>> fetchSessions({
    required String userId,
    String? workspaceId,
    int? lastDays,
  }) async {
    final db = await _localDb.database;
    final whereParts = <String>['user_id = ?'];
    final args = <dynamic>[userId];

    if (workspaceId != null && workspaceId.isNotEmpty) {
      whereParts.add('(workspace_id = ? OR workspace_id IS NULL)');
      args.add(workspaceId);
    }
    if (lastDays != null && lastDays > 0) {
      final since = DateTime.now().subtract(Duration(days: lastDays));
      whereParts.add('started_at >= ?');
      args.add(since.toIso8601String());
    }

    final rows = await db.query(
      'study_sessions',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'started_at DESC',
    );
    return rows.map(StudySession.fromMap).toList();
  }

  Future<StudySession> saveSession(StudySession session) async {
    final db = await _localDb.database;
    final record = session.copyWith(
      id: session.id.isEmpty ? _uuid.v4() : session.id,
    );
    await db.insert(
      'study_sessions',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    if (record.isCompleted && record.actualMinutes > 0) {
      await _localDb.recordStudyAction('focus_session');
    }
    return record;
  }

  Future<StudySession> logCompletedSession({
    required String userId,
    String? workspaceId,
    String? academicPeriodId,
    String? subjectId,
    String? taskId,
    required String title,
    StudySessionType sessionType = StudySessionType.pomodoro,
    required int plannedMinutes,
    required int actualMinutes,
    String? notes,
  }) async {
    final now = DateTime.now();
    final session = StudySession(
      id: _uuid.v4(),
      userId: userId,
      workspaceId: workspaceId,
      academicPeriodId: academicPeriodId,
      subjectId: subjectId,
      taskId: taskId,
      title: title.trim().isEmpty ? 'Focus Session' : title.trim(),
      sessionType: sessionType,
      plannedMinutes: plannedMinutes,
      actualMinutes: actualMinutes,
      startedAt: now.subtract(Duration(minutes: actualMinutes)),
      endedAt: now,
      isCompleted: true,
      notes: notes,
      createdAt: now,
    );
    return saveSession(session);
  }

  Future<void> deleteSession(String id) async {
    final db = await _localDb.database;
    await db.delete('study_sessions', where: 'id = ?', whereArgs: [id]);
  }

  /// Total minutes focused today.
  int calculateTodayMinutes(List<StudySession> sessions, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    return sessions
        .where((s) =>
            s.startedAt.year == ref.year &&
            s.startedAt.month == ref.month &&
            s.startedAt.day == ref.day)
        .fold<int>(0, (sum, s) => sum + s.actualMinutes);
  }

  /// Returns a map from weekday index (0 = 6 days ago .. 6 = today) to studied minutes.
  List<int> calculateLast7DaysMinutes(List<StudySession> sessions, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final todayStart = DateTime(ref.year, ref.month, ref.day);
    final result = List<int>.filled(7, 0);
    for (final s in sessions) {
      final day = DateTime(s.startedAt.year, s.startedAt.month, s.startedAt.day);
      final diff = todayStart.difference(day).inDays;
      if (diff >= 0 && diff < 7) {
        result[6 - diff] += s.actualMinutes;
      }
    }
    return result;
  }

  /// Minutes broken down by subjectId (null -> 'general').
  Map<String, int> calculateMinutesBySubject(List<StudySession> sessions) {
    final map = <String, int>{};
    for (final s in sessions) {
      final key = (s.subjectId != null && s.subjectId!.isNotEmpty)
          ? s.subjectId!
          : 'general';
      map[key] = (map[key] ?? 0) + s.actualMinutes;
    }
    return map;
  }
}
