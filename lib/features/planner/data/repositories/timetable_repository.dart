import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import '../../domain/models/timetable_entry.dart';

/// Upcoming class lookup result used on the Student Dashboard and Planner.
class NextClassInfo {
  final TimetableEntry entry;
  final bool isLiveNow;
  final int minutesUntilStart;
  final int minutesRemaining;

  const NextClassInfo({
    required this.entry,
    required this.isLiveNow,
    required this.minutesUntilStart,
    required this.minutesRemaining,
  });
}

/// Offline-first repository for weekly timetables, custom classes, breaks, and study blocks.
class TimetableRepository {
  final LocalDbService _localDb;
  final Uuid _uuid = const Uuid();

  TimetableRepository({LocalDbService? localDb})
      : _localDb = localDb ?? LocalDbService.instance;

  Future<List<TimetableEntry>> fetchEntries({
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
      'timetable_entries',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'day_of_week ASC, start_minutes ASC',
    );
    return rows.map(TimetableEntry.fromMap).toList();
  }

  Future<TimetableEntry> saveEntry(TimetableEntry entry) async {
    final db = await _localDb.database;
    final now = DateTime.now();
    final record = entry.copyWith(
      id: entry.id.isEmpty ? _uuid.v4() : entry.id,
      updatedAt: now,
    );
    await db.insert(
      'timetable_entries',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return record;
  }

  Future<List<TimetableEntry>> saveBatch(List<TimetableEntry> entries) async {
    final db = await _localDb.database;
    final now = DateTime.now();
    final saved = <TimetableEntry>[];
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final item in entries) {
        final record = item.copyWith(
          id: item.id.isEmpty ? _uuid.v4() : item.id,
          createdAt: item.createdAt,
          updatedAt: now,
        );
        saved.add(record);
        batch.insert(
          'timetable_entries',
          record.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
    return saved;
  }

  Future<void> deleteEntry(String entryId) async {
    final db = await _localDb.database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'timetable_entries',
      {'deleted_at': now, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [entryId],
    );
  }

  Future<void> clearWorkspaceTimetable({
    required String userId,
    String? workspaceId,
  }) async {
    final db = await _localDb.database;
    final now = DateTime.now().toIso8601String();
    if (workspaceId != null && workspaceId.isNotEmpty) {
      await db.update(
        'timetable_entries',
        {'deleted_at': now, 'updated_at': now},
        where: 'user_id = ? AND workspace_id = ? AND deleted_at IS NULL',
        whereArgs: [userId, workspaceId],
      );
    } else {
      await db.update(
        'timetable_entries',
        {'deleted_at': now, 'updated_at': now},
        where: 'user_id = ? AND deleted_at IS NULL',
        whereArgs: [userId],
      );
    }
  }

  /// Detects overlapping slots on the same day.
  List<TimetableEntry> findConflicts(
    TimetableEntry candidate,
    List<TimetableEntry> existing,
  ) {
    return existing.where((e) => e.conflictsWith(candidate)).toList();
  }

  /// Finds the currently live class or next upcoming class for today.
  NextClassInfo? getNextUpcomingClass(
    List<TimetableEntry> entries, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final todayDow = ref.weekday; // 1 = Mon .. 7 = Sun
    final currentMinutes = ref.hour * 60 + ref.minute;

    final todayClasses = entries
        .where((e) =>
            e.dayOfWeek == todayDow && e.entryType != TimetableEntryType.breakTime)
        .toList()
      ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

    for (final cls in todayClasses) {
      if (currentMinutes >= cls.startMinutes && currentMinutes < cls.endMinutes) {
        return NextClassInfo(
          entry: cls,
          isLiveNow: true,
          minutesUntilStart: 0,
          minutesRemaining: cls.endMinutes - currentMinutes,
        );
      }
      if (cls.startMinutes > currentMinutes) {
        return NextClassInfo(
          entry: cls,
          isLiveNow: false,
          minutesUntilStart: cls.startMinutes - currentMinutes,
          minutesRemaining: cls.durationMinutes,
        );
      }
    }
    return null;
  }
}
