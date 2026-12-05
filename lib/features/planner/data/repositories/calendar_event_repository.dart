import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import '../../domain/models/academic_event.dart';

/// Offline-first repository for calendar events, holidays, and curriculum milestones.
class CalendarEventRepository {
  final LocalDbService _localDb;
  final Uuid _uuid = const Uuid();

  CalendarEventRepository({LocalDbService? localDb})
      : _localDb = localDb ?? LocalDbService.instance;

  Future<List<AcademicEvent>> fetchEvents({
    required String userId,
    String? workspaceId,
    String? academicPeriodId,
  }) async {
    final db = await _localDb.database;
    final whereParts = <String>['user_id = ?', 'deleted_at IS NULL'];
    final args = <dynamic>[userId];

    if (workspaceId != null && workspaceId.isNotEmpty) {
      whereParts.add('(workspace_id = ? OR workspace_id IS NULL)');
      args.add(workspaceId);
    }
    if (academicPeriodId != null && academicPeriodId.isNotEmpty) {
      whereParts.add('(academic_period_id = ? OR academic_period_id IS NULL)');
      args.add(academicPeriodId);
    }

    final rows = await db.query(
      'academic_events',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'start_date ASC',
    );
    return rows.map(AcademicEvent.fromMap).toList();
  }

  Future<AcademicEvent> saveEvent(AcademicEvent event) async {
    final db = await _localDb.database;
    final now = DateTime.now();
    final record = event.copyWith(
      id: event.id.isEmpty ? _uuid.v4() : event.id,
      updatedAt: now,
    );
    await db.insert(
      'academic_events',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return record;
  }

  Future<void> deleteEvent(String eventId) async {
    final db = await _localDb.database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'academic_events',
      {'deleted_at': now, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [eventId],
    );
  }
}
