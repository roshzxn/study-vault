import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/features/academic/domain/models/academic_subject_entity.dart';
import '../../domain/models/attendance_record.dart';

/// Offline-first repository for subject-wise class attendance logs & analytics.
class AttendanceRepository {
  final LocalDbService _localDb;
  final Uuid _uuid = const Uuid();

  AttendanceRepository({LocalDbService? localDb})
      : _localDb = localDb ?? LocalDbService.instance;

  Future<List<AttendanceRecord>> fetchRecords({
    required String userId,
    String? workspaceId,
    String? subjectId,
  }) async {
    final db = await _localDb.database;
    final whereParts = <String>['user_id = ?'];
    final args = <dynamic>[userId];

    if (workspaceId != null && workspaceId.isNotEmpty) {
      whereParts.add('(workspace_id = ? OR workspace_id IS NULL)');
      args.add(workspaceId);
    }
    if (subjectId != null && subjectId.isNotEmpty) {
      whereParts.add('subject_id = ?');
      args.add(subjectId);
    }

    final rows = await db.query(
      'attendance_records',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'session_date DESC, created_at DESC',
    );
    return rows.map(AttendanceRecord.fromMap).toList();
  }

  Future<AttendanceRecord> markAttendance({
    required String userId,
    String? workspaceId,
    String? academicPeriodId,
    required String subjectId,
    String? timetableEntryId,
    required DateTime sessionDate,
    required AttendanceStatus status,
    String? notes,
  }) async {
    final db = await _localDb.database;
    final now = DateTime.now();
    final record = AttendanceRecord(
      id: _uuid.v4(),
      userId: userId,
      workspaceId: workspaceId,
      academicPeriodId: academicPeriodId,
      subjectId: subjectId,
      timetableEntryId: timetableEntryId,
      sessionDate: sessionDate,
      status: status,
      notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
      createdAt: now,
      updatedAt: now,
    );
    await db.insert(
      'attendance_records',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return record;
  }

  Future<void> updateRecordStatus(String id, AttendanceStatus status) async {
    final db = await _localDb.database;
    await db.update(
      'attendance_records',
      {
        'status': status.id,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteRecord(String id) async {
    final db = await _localDb.database;
    await db.delete('attendance_records', where: 'id = ?', whereArgs: [id]);
  }

  List<SubjectAttendanceSummary> computeSummaries({
    required List<AcademicSubjectEntity> subjects,
    required List<AttendanceRecord> records,
  }) {
    final bySubject = <String, List<AttendanceRecord>>{};
    for (final r in records) {
      bySubject.putIfAbsent(r.subjectId, () => []).add(r);
    }

    return subjects.map((subject) {
      final list = bySubject[subject.id] ?? const [];
      int attended = 0;
      int missed = 0;
      int cancelled = 0;
      for (final r in list) {
        switch (r.status) {
          case AttendanceStatus.present:
            attended++;
            break;
          case AttendanceStatus.absent:
            missed++;
            break;
          case AttendanceStatus.cancelled:
            cancelled++;
            break;
        }
      }
      return SubjectAttendanceSummary(
        subjectId: subject.id,
        subjectName: subject.name,
        colorHex: subject.colorHex,
        targetPercent: subject.targetAttendancePercent,
        attendedClasses: attended,
        missedClasses: missed,
        cancelledClasses: cancelled,
      );
    }).toList();
  }
}
