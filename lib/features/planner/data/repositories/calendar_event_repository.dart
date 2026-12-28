import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/features/sync/data/repositories/outbox_repository.dart';
import 'package:study_vault/features/sync/domain/models/outbox_operation.dart';
import '../../domain/models/academic_event.dart';

/// Offline-first repository for calendar events, holidays, and curriculum milestones.
class CalendarEventRepository {
  final LocalDbService _localDb;
  final OutboxRepository _outboxRepo;
  final Uuid _uuid = const Uuid();

  CalendarEventRepository({
    LocalDbService? localDb,
    OutboxRepository? outboxRepo,
  })  : _localDb = localDb ?? LocalDbService.instance,
        _outboxRepo = outboxRepo ?? OutboxRepository(localDb: localDb ?? LocalDbService.instance);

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
    final map = record.toMap()..['sync_status'] = 'pending';
    await db.insert(
      'academic_events',
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _outboxRepo.enqueue(
      userId: record.userId,
      entityType: 'academic_event',
      entityId: record.id,
      operation: event.id.isEmpty ? OutboxOperationType.create : OutboxOperationType.update,
      payload: Map<String, dynamic>.from(map)..remove('sync_status'),
    );
    return record;
  }

  Future<void> deleteEvent(String eventId) async {
    final db = await _localDb.database;
    final now = DateTime.now().toIso8601String();
    final rows = await db.query('academic_events', where: 'id = ?', whereArgs: [eventId], limit: 1);
    await db.update(
      'academic_events',
      {'deleted_at': now, 'updated_at': now, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [eventId],
    );
    if (rows.isNotEmpty) {
      final userId = rows.first['user_id'] as String? ?? 'guest';
      await _outboxRepo.enqueue(
        userId: userId,
        entityType: 'academic_event',
        entityId: eventId,
        operation: OutboxOperationType.delete,
        payload: {'id': eventId, 'user_id': userId, 'deleted_at': now},
      );
    }
  }
}
