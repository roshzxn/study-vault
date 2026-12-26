import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/features/academic/domain/models/models.dart';
import 'package:study_vault/features/onboarding/domain/models/onboarding_models.dart';
import 'package:study_vault/features/sync/data/repositories/outbox_repository.dart';
import 'package:study_vault/features/sync/domain/models/outbox_operation.dart';

/// Repository managing academic workspaces, academic years, semesters/classes,
/// subject lifecycle, long-term academic history, and personal learning topics.
class AcademicWorkspaceRepository {
  final LocalDbService _localDb;
  final OutboxRepository _outboxRepo;
  final Uuid _uuid = const Uuid();

  AcademicWorkspaceRepository({
    LocalDbService? localDb,
    OutboxRepository? outboxRepo,
  })  : _localDb = localDb ?? LocalDbService.instance,
        _outboxRepo = outboxRepo ?? OutboxRepository(localDb: localDb ?? LocalDbService.instance);

  // ===========================================================================
  // 1. WORKSPACE INITIALIZATION & MIGRATION
  // ===========================================================================

  static const String defaultWorkspaceName = 'My Study Vault';
  static const Set<String> _defaultWorkspaceNames = {
    'my study vault',
    'my academic vault',
  };

  /// In-flight guard preventing concurrent `ensureInitialized` calls from
  /// creating duplicate workspaces, years, or periods on startup/sync races.
  static final Map<String, Future<void>> _inFlightInit = {};

  /// Ensures user workspaces exist and bootstraps Phase 3 onboarding data
  /// into full Phase 4 academic years and periods.
  Future<void> ensureInitialized({required String userId}) {
    final existing = _inFlightInit[userId];
    if (existing != null) return existing;

    final future = _ensureInitializedImpl(userId: userId).whenComplete(() {
      _inFlightInit.remove(userId);
    });
    _inFlightInit[userId] = future;
    return future;
  }

  Future<void> _ensureInitializedImpl({required String userId}) async {
    try {
      final db = await _localDb.database;
      final now = DateTime.now().toIso8601String();

      // First collapse any pre-existing duplicate default workspaces, years, or periods
      await deduplicateHierarchy(userId: userId);

      // Check existing active workspaces
      final existingWorkspaces = await db.query(
        'workspaces',
        where: 'user_id = ? AND deleted_at IS NULL',
        whereArgs: [userId],
        orderBy: 'created_at ASC',
      );

      String workspaceId;
      if (existingWorkspaces.isEmpty) {
        workspaceId = _uuid.v4();
        await db.insert('workspaces', {
          'id': workspaceId,
          'user_id': userId,
          'name': defaultWorkspaceName,
          'purpose': 'college',
          'created_at': now,
          'updated_at': now,
        });
      } else {
        workspaceId = existingWorkspaces.first['id'] as String;
      }

      // Check academic structures from Phase 3 onboarding
      final structures = await db.query(
        'academic_structures',
        where: 'user_id = ?',
        whereArgs: [userId],
      );

      for (final struct in structures) {
        final structId = struct['id'] as String;
        final structWorkspaceId = struct['workspace_id'] as String? ?? workspaceId;
        final purpose = struct['purpose'] as String? ?? 'college';
        final yearName = (struct['academic_year'] as String?)?.trim() ?? '2026–27';
        final periodName = (struct['semester_or_class'] as String?)?.trim() ??
            (purpose == 'school' ? 'Class 12' : 'Semester 1');

        if (purpose == 'personal' || purpose == 'personal_learning') {
          // Sync any personal learning topics if needed
          continue;
        }

        // 1. Ensure Academic Year exists (case-insensitive, non-deleted)
        final existingYears = await db.query(
          'academic_years',
          where: 'workspace_id = ? AND LOWER(TRIM(year_name)) = ? AND deleted_at IS NULL',
          whereArgs: [structWorkspaceId, yearName.toLowerCase()],
          orderBy: 'created_at ASC',
        );

        String yearId;
        if (existingYears.isEmpty) {
          yearId = _uuid.v4();
          await db.insert('academic_years', {
            'id': yearId,
            'workspace_id': structWorkspaceId,
            'user_id': userId,
            'year_name': yearName,
            'is_current': 1,
            'created_at': now,
          });
        } else {
          yearId = existingYears.first['id'] as String;
        }

        // 2. Ensure Academic Period exists (workspace-scoped, case-insensitive, non-deleted)
        final existingPeriods = await db.query(
          'academic_periods',
          where: 'workspace_id = ? AND LOWER(TRIM(name)) = ? AND deleted_at IS NULL',
          whereArgs: [structWorkspaceId, periodName.toLowerCase()],
          orderBy: 'is_current DESC, created_at ASC',
        );

        String periodId;
        if (existingPeriods.isEmpty) {
          periodId = _uuid.v4();
          await db.insert('academic_periods', {
            'id': periodId,
            'workspace_id': structWorkspaceId,
            'academic_year_id': yearId,
            'user_id': userId,
            'name': periodName,
            'period_type': purpose == 'school' ? 'class' : 'semester',
            'is_current': 1,
            'created_at': now,
            'updated_at': now,
          });
        } else {
          periodId = existingPeriods.first['id'] as String;
        }

        // 3. Migrate subjects referencing old academic_structure_id to periodId
        await db.update(
          'academic_subjects',
          {
            'academic_period_id': periodId,
            'updated_at': now,
          },
          where: "academic_structure_id = ? AND (academic_period_id IS NULL OR academic_period_id = '')",
          whereArgs: [structId],
        );
      }
    } catch (e) {
      debugPrint('Error bootstrapping academic workspace: $e');
    }
  }

  /// Safely merges duplicate default workspaces, duplicate academic years, and
  /// duplicate academic periods for [userId]. Zero subjects, folders, or materials
  /// are ever deleted — all child foreign keys are re-pointed to the canonical row.
  Future<({int workspacesMerged, int yearsMerged, int periodsMerged})>
      deduplicateHierarchy({required String userId}) async {
    final db = await _localDb.database;
    final now = DateTime.now().toIso8601String();
    var workspacesMerged = 0;
    var yearsMerged = 0;
    var periodsMerged = 0;

    await db.transaction((txn) async {
      // 1. Deduplicate default workspaces sharing the same purpose
      final workspaces = await txn.query(
        'workspaces',
        where: 'user_id = ? AND deleted_at IS NULL',
        whereArgs: [userId],
        orderBy: 'created_at ASC',
      );

      final wsGroups = <String, List<Map<String, dynamic>>>{};
      for (final ws in workspaces) {
        final name = (ws['name']?.toString() ?? '').trim().toLowerCase();
        final purpose = (ws['purpose']?.toString() ?? 'college').trim().toLowerCase();
        final key = _defaultWorkspaceNames.contains(name)
            ? 'default::$purpose'
            : 'custom::$purpose::$name';
        wsGroups.putIfAbsent(key, () => []).add(ws);
      }

      for (final entry in wsGroups.entries) {
        final group = entry.value;
        if (group.length <= 1) continue;

        final scored = <({Map<String, dynamic> row, int count})>[];
        for (final ws in group) {
          final id = ws['id'] as String;
          final cPeriods = Sqflite.firstIntValue(await txn.rawQuery(
                'SELECT COUNT(*) FROM academic_periods WHERE workspace_id = ? AND deleted_at IS NULL',
                [id],
              )) ??
              0;
          final cMats = Sqflite.firstIntValue(await txn.rawQuery(
                'SELECT COUNT(*) FROM materials WHERE workspace_id = ? AND deleted_at IS NULL',
                [id],
              )) ??
              0;
          final cFolders = Sqflite.firstIntValue(await txn.rawQuery(
                'SELECT COUNT(*) FROM folders WHERE workspace_id = ? AND deleted_at IS NULL',
                [id],
              )) ??
              0;
          scored.add((row: ws, count: cPeriods * 10 + cMats * 5 + cFolders));
        }
        scored.sort((a, b) {
          final cmp = b.count.compareTo(a.count);
          if (cmp != 0) return cmp;
          return (a.row['created_at']?.toString() ?? '')
              .compareTo(b.row['created_at']?.toString() ?? '');
        });

        final survivorId = scored.first.row['id'] as String;
        if (entry.key.startsWith('default::') &&
            (scored.first.row['name']?.toString() ?? '').trim().toLowerCase() !=
                defaultWorkspaceName.toLowerCase()) {
          await txn.update(
            'workspaces',
            {'name': defaultWorkspaceName, 'updated_at': now},
            where: 'id = ?',
            whereArgs: [survivorId],
          );
        }

        for (final dup in scored.skip(1)) {
          final dupId = dup.row['id'] as String;
          for (final childTable in const [
            'academic_structures',
            'academic_years',
            'academic_periods',
            'folders',
            'materials',
            'personal_topics',
          ]) {
            await txn.update(
              childTable,
              {'workspace_id': survivorId},
              where: 'workspace_id = ?',
              whereArgs: [dupId],
            );
          }
          await txn.update(
            'workspaces',
            {'deleted_at': now, 'updated_at': now},
            where: 'id = ?',
            whereArgs: [dupId],
          );
          workspacesMerged++;
        }
      }

      // 2. Deduplicate academic_years within each active workspace
      final activeWorkspaces = await txn.query(
        'workspaces',
        where: 'user_id = ? AND deleted_at IS NULL',
        whereArgs: [userId],
      );

      for (final ws in activeWorkspaces) {
        final wsId = ws['id'] as String;
        final years = await txn.query(
          'academic_years',
          where: 'workspace_id = ? AND deleted_at IS NULL',
          whereArgs: [wsId],
          orderBy: 'created_at ASC',
        );

        final yearGroups = <String, List<Map<String, dynamic>>>{};
        for (final yr in years) {
          final key = (yr['year_name']?.toString() ?? '').trim().toLowerCase();
          yearGroups.putIfAbsent(key, () => []).add(yr);
        }

        for (final group in yearGroups.values) {
          if (group.length <= 1) continue;
          final scored = <({Map<String, dynamic> row, int count})>[];
          for (final yr in group) {
            final id = yr['id'] as String;
            final cPeriods = Sqflite.firstIntValue(await txn.rawQuery(
                  'SELECT COUNT(*) FROM academic_periods WHERE academic_year_id = ? AND deleted_at IS NULL',
                  [id],
                )) ??
                0;
            final isCurr = (yr['is_current'] as int? ?? 0) == 1 ? 1 : 0;
            scored.add((row: yr, count: cPeriods * 10 + isCurr));
          }
          scored.sort((a, b) {
            final cmp = b.count.compareTo(a.count);
            if (cmp != 0) return cmp;
            return (a.row['created_at']?.toString() ?? '')
                .compareTo(b.row['created_at']?.toString() ?? '');
          });

          final survivorId = scored.first.row['id'] as String;
          for (final dup in scored.skip(1)) {
            final dupId = dup.row['id'] as String;
            await txn.update(
              'academic_periods',
              {'academic_year_id': survivorId, 'updated_at': now},
              where: 'academic_year_id = ?',
              whereArgs: [dupId],
            );
            await txn.update(
              'academic_years',
              {'deleted_at': now, 'is_current': 0},
              where: 'id = ?',
              whereArgs: [dupId],
            );
            yearsMerged++;
          }
        }

        // 3. Deduplicate academic_periods with identical LOWER(TRIM(name)) inside the same workspace
        final periods = await txn.query(
          'academic_periods',
          where: 'workspace_id = ? AND deleted_at IS NULL',
          whereArgs: [wsId],
          orderBy: 'is_current DESC, created_at ASC',
        );

        final periodGroups = <String, List<Map<String, dynamic>>>{};
        for (final p in periods) {
          final nameKey = (p['name']?.toString() ?? '').trim().toLowerCase();
          periodGroups.putIfAbsent(nameKey, () => []).add(p);
        }

        for (final group in periodGroups.values) {
          if (group.length <= 1) continue;
          final scored = <({Map<String, dynamic> row, int count})>[];
          for (final p in group) {
            final id = p['id'] as String;
            final cSubj = Sqflite.firstIntValue(await txn.rawQuery(
                  'SELECT COUNT(*) FROM academic_subjects WHERE academic_period_id = ? AND deleted_at IS NULL',
                  [id],
                )) ??
                0;
            final cMats = Sqflite.firstIntValue(await txn.rawQuery(
                  'SELECT COUNT(*) FROM materials WHERE academic_period_id = ? AND deleted_at IS NULL',
                  [id],
                )) ??
                0;
            final isCurr = (p['is_current'] as int? ?? 0) == 1 ? 1 : 0;
            scored.add((row: p, count: cSubj * 10 + cMats * 5 + isCurr));
          }
          scored.sort((a, b) {
            final cmp = b.count.compareTo(a.count);
            if (cmp != 0) return cmp;
            return (a.row['created_at']?.toString() ?? '')
                .compareTo(b.row['created_at']?.toString() ?? '');
          });

          final survivorId = scored.first.row['id'] as String;
          final anyWasCurrent =
              scored.any((s) => (s.row['is_current'] as int? ?? 0) == 1);
          if (anyWasCurrent) {
            await txn.update(
              'academic_periods',
              {'is_current': 1, 'updated_at': now},
              where: 'id = ?',
              whereArgs: [survivorId],
            );
          }

          for (final dup in scored.skip(1)) {
            final dupId = dup.row['id'] as String;
            await txn.update(
              'academic_subjects',
              {'academic_period_id': survivorId, 'updated_at': now},
              where: 'academic_period_id = ?',
              whereArgs: [dupId],
            );
            await txn.update(
              'folders',
              {'academic_period_id': survivorId, 'updated_at': now},
              where: 'academic_period_id = ?',
              whereArgs: [dupId],
            );
            await txn.update(
              'materials',
              {'academic_period_id': survivorId, 'updated_at': now},
              where: 'academic_period_id = ?',
              whereArgs: [dupId],
            );
            await txn.update(
              'academic_periods',
              {'deleted_at': now, 'is_current': 0, 'updated_at': now},
              where: 'id = ?',
              whereArgs: [dupId],
            );
            periodsMerged++;
          }
        }

        // Ensure at most one is_current = 1 period per workspace.
        // Prefer the period with actual subjects/materials/folders so merging
        // duplicate workspaces never hides a populated semester behind an empty default.
        final currentRows = await txn.query(
          'academic_periods',
          where: 'workspace_id = ? AND is_current = 1 AND deleted_at IS NULL',
          whereArgs: [wsId],
          orderBy: 'updated_at DESC, created_at DESC',
        );
        if (currentRows.length > 1) {
          final scoredCurrent = <({Map<String, dynamic> row, int count})>[];
          for (final row in currentRows) {
            final id = row['id'] as String;
            final cSubj = Sqflite.firstIntValue(await txn.rawQuery(
                  'SELECT COUNT(*) FROM academic_subjects WHERE academic_period_id = ? AND deleted_at IS NULL',
                  [id],
                )) ??
                0;
            final cMats = Sqflite.firstIntValue(await txn.rawQuery(
                  'SELECT COUNT(*) FROM materials WHERE academic_period_id = ? AND deleted_at IS NULL',
                  [id],
                )) ??
                0;
            final cFolders = Sqflite.firstIntValue(await txn.rawQuery(
                  'SELECT COUNT(*) FROM folders WHERE academic_period_id = ? AND deleted_at IS NULL',
                  [id],
                )) ??
                0;
            scoredCurrent.add((row: row, count: cSubj * 10 + cMats * 5 + cFolders * 2));
          }
          scoredCurrent.sort((a, b) {
            final cmp = b.count.compareTo(a.count);
            if (cmp != 0) return cmp;
            final updCmp = (b.row['updated_at']?.toString() ?? '')
                .compareTo(a.row['updated_at']?.toString() ?? '');
            if (updCmp != 0) return updCmp;
            return (b.row['created_at']?.toString() ?? '')
                .compareTo(a.row['created_at']?.toString() ?? '');
          });
          for (final extra in scoredCurrent.skip(1)) {
            await txn.update(
              'academic_periods',
              {'is_current': 0, 'updated_at': now},
              where: 'id = ?',
              whereArgs: [extra.row['id']],
            );
          }
        }
      }
    });

    if (workspacesMerged > 0 || yearsMerged > 0 || periodsMerged > 0) {
      debugPrint(
        '[AcademicWorkspaceRepository] Deduplicated hierarchy for $userId: '
        'workspaces=$workspacesMerged, years=$yearsMerged, periods=$periodsMerged',
      );
    }
    return (
      workspacesMerged: workspacesMerged,
      yearsMerged: yearsMerged,
      periodsMerged: periodsMerged,
    );
  }

  // ===========================================================================
  // 2. WORKSPACES
  // ===========================================================================

  /// Fetches all workspaces for the authenticated user.
  Future<List<AcademicWorkspace>> getWorkspaces(String userId) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'workspaces',
      where: 'user_id = ? AND deleted_at IS NULL',
      whereArgs: [userId],
      orderBy: 'created_at ASC',
    );
    return rows.map((r) => AcademicWorkspace.fromJson(r)).toList();
  }

  /// Creates a new workspace (e.g. for multiple purposes).
  Future<AcademicWorkspace> createWorkspace({
    required String userId,
    required String name,
    required OnboardingPurpose purpose,
  }) async {
    final db = await _localDb.database;
    final now = DateTime.now();
    final workspace = AcademicWorkspace(
      id: _uuid.v4(),
      userId: userId,
      name: name,
      purpose: purpose,
      createdAt: now,
      updatedAt: now,
    );
    await db.insert('workspaces', workspace.toJson());

    await _outboxRepo.enqueue(
      userId: userId,
      entityType: 'workspace',
      entityId: workspace.id,
      operation: OutboxOperationType.create,
      payload: workspace.toJson(),
    );

    return workspace;
  }

  // ===========================================================================
  // 3. ACADEMIC STRUCTURE (PROFILES)
  // ===========================================================================

  /// Fetches academic structure metadata (institution, degree, branch, etc.).
  Future<Map<String, dynamic>?> getAcademicStructure(String workspaceId) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'academic_structures',
      where: 'workspace_id = ?',
      whereArgs: [workspaceId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first;
  }

  /// Updates profile metadata (Degree, Branch, Institution, etc.).
  Future<void> updateAcademicProfile({
    required String structureId,
    String? institutionName,
    String? degree,
    String? branch,
    String? stream,
  }) async {
    final db = await _localDb.database;
    final updates = <String, dynamic>{};
    if (institutionName != null) updates['institution_name'] = institutionName.trim();
    if (degree != null) updates['degree'] = degree.trim();
    if (branch != null) updates['branch'] = branch.trim();
    if (stream != null) updates['stream'] = stream.trim();

    if (updates.isNotEmpty) {
      await db.update(
        'academic_structures',
        updates,
        where: 'id = ?',
        whereArgs: [structureId],
      );
    }
  }

  // ===========================================================================
  // 4. ACADEMIC YEARS & PERIODS
  // ===========================================================================

  /// Fetches all academic years for a workspace.
  Future<List<AcademicYearEntity>> getAcademicYears(String workspaceId) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'academic_years',
      where: 'workspace_id = ? AND deleted_at IS NULL',
      whereArgs: [workspaceId],
      orderBy: 'created_at DESC',
    );
    return rows.map((r) => AcademicYearEntity.fromJson(r)).toList();
  }

  /// Creates a new academic year.
  Future<AcademicYearEntity> createAcademicYear({
    required String workspaceId,
    required String userId,
    required String yearName,
    bool isCurrent = false,
  }) async {
    final db = await _localDb.database;
    final trimmed = yearName.trim();

    // Check duplicate year name (case-insensitive)
    final existing = await db.query(
      'academic_years',
      where: 'workspace_id = ? AND LOWER(TRIM(year_name)) = ? AND deleted_at IS NULL',
      whereArgs: [workspaceId, trimmed.toLowerCase()],
      orderBy: 'created_at ASC',
    );
    if (existing.isNotEmpty) {
      return AcademicYearEntity.fromJson(existing.first);
    }

    final entity = AcademicYearEntity(
      id: _uuid.v4(),
      workspaceId: workspaceId,
      userId: userId,
      yearName: trimmed,
      isCurrent: isCurrent,
      createdAt: DateTime.now(),
    );

    await db.insert('academic_years', entity.toJson());

    await _outboxRepo.enqueue(
      userId: userId,
      entityType: 'academic_year',
      entityId: entity.id,
      operation: OutboxOperationType.create,
      payload: entity.toJson(),
    );

    return entity;
  }

  /// Fetches all academic periods for a given year.
  Future<List<AcademicPeriodEntity>> getPeriodsForYear(String academicYearId) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'academic_periods',
      where: 'academic_year_id = ? AND deleted_at IS NULL',
      whereArgs: [academicYearId],
      orderBy: 'created_at ASC',
    );
    return rows.map((r) => AcademicPeriodEntity.fromJson(r)).toList();
  }

  /// Gets the designated CURRENT academic period for a workspace.
  ///
  /// When exactly one period is marked `is_current = 1`, that period is returned
  /// untouched (so a freshly started empty semester stays active). If multiple
  /// or zero rows are marked current, prefers the period with the most subjects,
  /// materials, and folders before breaking ties by recency.
  Future<AcademicPeriodEntity?> getCurrentPeriod(String workspaceId) async {
    final db = await _localDb.database;
    final currentRows = await db.query(
      'academic_periods',
      where: 'workspace_id = ? AND is_current = 1 AND deleted_at IS NULL',
      whereArgs: [workspaceId],
      orderBy: 'updated_at DESC, created_at DESC',
    );
    if (currentRows.length == 1) {
      return AcademicPeriodEntity.fromJson(currentRows.first);
    }

    final candidates = currentRows.isNotEmpty
        ? currentRows
        : await db.query(
            'academic_periods',
            where: 'workspace_id = ? AND deleted_at IS NULL',
            whereArgs: [workspaceId],
            orderBy: 'updated_at DESC, created_at DESC',
          );
    if (candidates.isEmpty) return null;
    if (candidates.length == 1) {
      return AcademicPeriodEntity.fromJson(candidates.first);
    }

    final scored = <({Map<String, dynamic> row, int count})>[];
    for (final row in candidates) {
      final id = row['id'] as String;
      final cSubj = Sqflite.firstIntValue(await db.rawQuery(
            'SELECT COUNT(*) FROM academic_subjects WHERE academic_period_id = ? AND deleted_at IS NULL',
            [id],
          )) ??
          0;
      final cMats = Sqflite.firstIntValue(await db.rawQuery(
            'SELECT COUNT(*) FROM materials WHERE academic_period_id = ? AND deleted_at IS NULL',
            [id],
          )) ??
          0;
      final cFolders = Sqflite.firstIntValue(await db.rawQuery(
            'SELECT COUNT(*) FROM folders WHERE academic_period_id = ? AND deleted_at IS NULL',
            [id],
          )) ??
          0;
      scored.add((row: row, count: cSubj * 10 + cMats * 5 + cFolders * 2));
    }
    scored.sort((a, b) {
      final cmp = b.count.compareTo(a.count);
      if (cmp != 0) return cmp;
      final updCmp = (b.row['updated_at']?.toString() ?? '')
          .compareTo(a.row['updated_at']?.toString() ?? '');
      if (updCmp != 0) return updCmp;
      return (b.row['created_at']?.toString() ?? '')
          .compareTo(a.row['created_at']?.toString() ?? '');
    });
    return AcademicPeriodEntity.fromJson(scored.first.row);
  }

  /// Fetches an academic period by ID.
  Future<AcademicPeriodEntity?> getPeriodById(String periodId) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'academic_periods',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [periodId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return AcademicPeriodEntity.fromJson(rows.first);
  }

  /// Builds the full academic history tree: years grouped with periods and subject counts.
  Future<List<AcademicYearWithPeriods>> getAcademicHistory(String workspaceId) async {
    final db = await _localDb.database;
    final years = await getAcademicYears(workspaceId);
    final history = <AcademicYearWithPeriods>[];

    for (final year in years) {
      final periods = await getPeriodsForYear(year.id);
      final periodsWithCount = <AcademicPeriodWithCount>[];

      for (final period in periods) {
        final countResult = await db.rawQuery(
          'SELECT COUNT(*) as count FROM academic_subjects WHERE academic_period_id = ? AND is_archived = 0 AND deleted_at IS NULL',
          [period.id],
        );
        final count = Sqflite.firstIntValue(countResult) ?? 0;
        periodsWithCount.add(AcademicPeriodWithCount(
          period: period,
          subjectCount: count,
        ));
      }

      history.add(AcademicYearWithPeriods(
        year: year,
        periods: periodsWithCount,
      ));
    }

    return history;
  }

  // ===========================================================================
  // 5. SAFE SEMESTER / CLASS PROGRESSION
  // ===========================================================================

  /// Starts a new academic period (e.g. Semester 4).
  ///
  /// CRITICAL RULES:
  /// - Old period becomes PREVIOUS (is_current = 0).
  /// - New period becomes CURRENT (is_current = 1).
  /// - NEVER moves, renames, merges, or deletes previous subjects.
  /// - Optional copy creates BRAND NEW subject records in the new period.
  Future<AcademicPeriodEntity> startNewPeriod({
    required String workspaceId,
    required String userId,
    required String academicYearId,
    required String newPeriodName,
    AcademicPeriodType periodType = AcademicPeriodType.semester,
    List<String>? subjectsToCopy,
  }) async {
    final db = await _localDb.database;
    final now = DateTime.now();
    final trimmedName = newPeriodName.trim();

    // Check duplicate period name across this workspace (case-insensitive)
    final existing = await db.query(
      'academic_periods',
      where: 'workspace_id = ? AND LOWER(TRIM(name)) = ? AND deleted_at IS NULL',
      whereArgs: [workspaceId, trimmedName.toLowerCase()],
    );
    if (existing.isNotEmpty) {
      throw ArgumentError('Academic period "$trimmedName" already exists in this workspace.');
    }

    final newPeriodId = _uuid.v4();
    final newPeriod = AcademicPeriodEntity(
      id: newPeriodId,
      workspaceId: workspaceId,
      academicYearId: academicYearId,
      userId: userId,
      name: trimmedName,
      periodType: periodType,
      isCurrent: true,
      createdAt: now,
      updatedAt: now,
    );

    final pendingSubjects = <AcademicSubjectEntity>[];

    await db.transaction((txn) async {
      // 1. Mark all previous periods in workspace as not current
      await txn.update(
        'academic_periods',
        {'is_current': 0, 'updated_at': now.toIso8601String()},
        where: 'workspace_id = ? AND deleted_at IS NULL',
        whereArgs: [workspaceId],
      );

      // 2. Create the new current period
      await txn.insert('academic_periods', newPeriod.toJson());

      // 3. Keep academic_structures in sync for header widgets
      await txn.update(
        'academic_structures',
        {'semester_or_class': trimmedName},
        where: 'workspace_id = ?',
        whereArgs: [workspaceId],
      );

      // 4. Optionally copy subjects: creates BRAND NEW subject records
      if (subjectsToCopy != null && subjectsToCopy.isNotEmpty) {
        for (int i = 0; i < subjectsToCopy.length; i++) {
          final subName = subjectsToCopy[i].trim();
          if (subName.isEmpty) continue;

          final prevInstances = await txn.query(
            'academic_subjects',
            where: 'user_id = ? AND LOWER(name) = ? AND deleted_at IS NULL',
            whereArgs: [userId, subName.toLowerCase()],
            limit: 1,
          );

          String? code;
          String? desc;
          if (prevInstances.isNotEmpty) {
            code = prevInstances.first['code'] as String?;
            desc = prevInstances.first['description'] as String?;
          }

          final subId = _uuid.v4();
          final subjectEntity = AcademicSubjectEntity(
            id: subId,
            academicPeriodId: newPeriodId,
            userId: userId,
            name: subName,
            code: code,
            description: desc,
            orderIndex: i,
            isArchived: false,
            createdAt: now,
            updatedAt: now,
          );

          await txn.insert('academic_subjects', subjectEntity.toJson());
          pendingSubjects.add(subjectEntity);
        }
      }
    });

    await _outboxRepo.enqueue(
      userId: userId,
      entityType: 'academic_period',
      entityId: newPeriodId,
      operation: OutboxOperationType.create,
      payload: newPeriod.toJson(),
    );

    for (final subjectEntity in pendingSubjects) {
      await _outboxRepo.enqueue(
        userId: userId,
        entityType: 'subject',
        entityId: subjectEntity.id,
        operation: OutboxOperationType.create,
        payload: subjectEntity.toJson(),
      );
    }

    return newPeriod;
  }

  /// Switches which period is designated as the active CURRENT period.
  Future<void> switchCurrentPeriod({
    required String workspaceId,
    required String targetPeriodId,
  }) async {
    final db = await _localDb.database;
    final now = DateTime.now().toIso8601String();

    // Verify target exists
    final target = await getPeriodById(targetPeriodId);
    if (target == null) throw ArgumentError('Target academic period not found.');

    // Reset current flag
    await db.update(
      'academic_periods',
      {'is_current': 0, 'updated_at': now},
      where: 'workspace_id = ?',
      whereArgs: [workspaceId],
    );

    // Set new current
    await db.update(
      'academic_periods',
      {'is_current': 1, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [targetPeriodId],
    );

    // Update academic structure semester_or_class
    await db.update(
      'academic_structures',
      {'semester_or_class': target.name},
      where: 'workspace_id = ?',
      whereArgs: [workspaceId],
    );
  }

  // ===========================================================================
  // 6. SUBJECT MANAGEMENT
  // ===========================================================================

  /// Fetches active subjects for a specific academic period.
  Future<List<AcademicSubjectEntity>> getSubjectsForPeriod(String periodId) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'academic_subjects',
      where: 'academic_period_id = ? AND is_archived = 0 AND deleted_at IS NULL',
      whereArgs: [periodId],
      orderBy: 'order_index ASC',
    );
    return rows.map((r) => AcademicSubjectEntity.fromJson(r)).toList();
  }

  /// Adds a new subject to an academic period.
  ///
  /// DUPLICATE RULE:
  /// - Duplicate subject in the SAME academic period is PREVENTED.
  /// - Same subject in a DIFFERENT academic period is ALLOWED.
  Future<AcademicSubjectEntity> addSubject({
    required String periodId,
    required String userId,
    required String name,
    String? code,
    String? description,
  }) async {
    final db = await _localDb.database;
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Subject name cannot be empty.');
    }

    // Duplicate check in this period only
    final existing = await db.query(
      'academic_subjects',
      where: 'academic_period_id = ? AND LOWER(name) = ? AND is_archived = 0 AND deleted_at IS NULL',
      whereArgs: [periodId, trimmedName.toLowerCase()],
    );
    if (existing.isNotEmpty) {
      throw ArgumentError('Subject "$trimmedName" already exists in this semester.');
    }

    // Determine next order_index
    final maxOrderQuery = await db.rawQuery(
      'SELECT MAX(order_index) as max_order FROM academic_subjects WHERE academic_period_id = ? AND is_archived = 0 AND deleted_at IS NULL',
      [periodId],
    );
    final maxOrder = Sqflite.firstIntValue(maxOrderQuery) ?? -1;
    final now = DateTime.now();

    final subject = AcademicSubjectEntity(
      id: _uuid.v4(),
      academicPeriodId: periodId,
      userId: userId,
      name: trimmedName,
      code: code?.trim().isEmpty == true ? null : code?.trim(),
      description: description?.trim().isEmpty == true ? null : description?.trim(),
      orderIndex: maxOrder + 1,
      isArchived: false,
      createdAt: now,
      updatedAt: now,
    );

    await db.insert('academic_subjects', subject.toJson());

    await _outboxRepo.enqueue(
      userId: userId,
      entityType: 'subject',
      entityId: subject.id,
      operation: OutboxOperationType.create,
      payload: subject.toJson(),
    );

    // Mirror to folders for backwards compatibility
    final existingFolder = await db.query(
      'folders',
      where: 'user_id = ? AND LOWER(name) = ? AND deleted_at IS NULL',
      whereArgs: [userId, trimmedName.toLowerCase()],
    );
    if (existingFolder.isEmpty) {
      final folderId = _uuid.v4();
      final folderData = {
        'id': folderId,
        'user_id': userId,
        'name': trimmedName,
        'parent_id': null,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'sync_status': 'synced',
      };
      await db.insert('folders', folderData);

      await _outboxRepo.enqueue(
        userId: userId,
        entityType: 'folder',
        entityId: folderId,
        operation: OutboxOperationType.create,
        payload: folderData,
      );
    }

    return subject;
  }

  /// Renames or updates metadata for an existing subject.
  Future<void> renameSubject({
    required String subjectId,
    required String newName,
    String? code,
    String? description,
  }) async {
    final db = await _localDb.database;
    final trimmedName = newName.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Subject name cannot be empty.');
    }

    // Get current subject
    final rows = await db.query('academic_subjects', where: 'id = ? AND deleted_at IS NULL', whereArgs: [subjectId]);
    if (rows.isEmpty) throw ArgumentError('Subject not found.');
    final current = AcademicSubjectEntity.fromJson(rows.first);

    // Duplicate check excluding self
    if (current.academicPeriodId != null) {
      final duplicate = await db.query(
        'academic_subjects',
        where: 'academic_period_id = ? AND LOWER(name) = ? AND id != ? AND is_archived = 0 AND deleted_at IS NULL',
        whereArgs: [current.academicPeriodId, trimmedName.toLowerCase(), subjectId],
      );
      if (duplicate.isNotEmpty) {
        throw ArgumentError('Subject "$trimmedName" already exists in this semester.');
      }
    }

    final nowIso = DateTime.now().toIso8601String();
    final updates = <String, dynamic>{
      'name': trimmedName,
      'code': code?.trim().isEmpty == true ? null : code?.trim(),
      'description': description?.trim().isEmpty == true ? null : description?.trim(),
      'updated_at': nowIso,
    };

    await db.update('academic_subjects', updates, where: 'id = ?', whereArgs: [subjectId]);

    await _outboxRepo.enqueue(
      userId: current.userId,
      entityType: 'subject',
      entityId: subjectId,
      operation: OutboxOperationType.update,
      payload: {
        'id': subjectId,
        ...updates,
      },
    );
  }

  /// Safely archives a subject without deleting associated future materials.
  Future<void> removeSubject(String subjectId) async {
    final db = await _localDb.database;
    final rows = await db.query('academic_subjects', where: 'id = ?', whereArgs: [subjectId]);
    final nowIso = DateTime.now().toIso8601String();

    await db.update(
      'academic_subjects',
      {
        'is_archived': 1,
        'deleted_at': nowIso,
        'updated_at': nowIso,
      },
      where: 'id = ?',
      whereArgs: [subjectId],
    );

    if (rows.isNotEmpty) {
      final userId = rows.first['user_id'] as String;
      await _outboxRepo.enqueue(
        userId: userId,
        entityType: 'subject',
        entityId: subjectId,
        operation: OutboxOperationType.delete,
      );
    }
  }

  /// Reorders subjects for clean presentation.
  Future<void> reorderSubjects({
    required String periodId,
    required List<String> orderedSubjectIds,
  }) async {
    final db = await _localDb.database;
    final batch = db.batch();
    for (int i = 0; i < orderedSubjectIds.length; i++) {
      batch.update(
        'academic_subjects',
        {'order_index': i},
        where: 'id = ?',
        whereArgs: [orderedSubjectIds[i]],
      );
    }
    await batch.commit(noResult: true);
  }

  // ===========================================================================
  // 7. PERSONAL LEARNING TOPICS
  // ===========================================================================

  /// Fetches topics for a Personal Learning workspace.
  Future<List<PersonalTopicEntity>> getPersonalTopics(String workspaceId) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'personal_topics',
      where: 'workspace_id = ? AND deleted_at IS NULL',
      whereArgs: [workspaceId],
      orderBy: 'order_index ASC',
    );
    return rows.map((r) => PersonalTopicEntity.fromJson(r)).toList();
  }

  /// Adds a learning topic with duplicate check.
  Future<PersonalTopicEntity> addPersonalTopic({
    required String workspaceId,
    required String userId,
    required String name,
    String? description,
  }) async {
    final db = await _localDb.database;
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError('Topic name cannot be empty.');

    final existing = await db.query(
      'personal_topics',
      where: 'workspace_id = ? AND LOWER(name) = ? AND deleted_at IS NULL',
      whereArgs: [workspaceId, trimmed.toLowerCase()],
    );
    if (existing.isNotEmpty) {
      throw ArgumentError('Topic "$trimmed" already added.');
    }

    final maxOrderQuery = await db.rawQuery(
      'SELECT MAX(order_index) as max_order FROM personal_topics WHERE workspace_id = ? AND deleted_at IS NULL',
      [workspaceId],
    );
    final maxOrder = Sqflite.firstIntValue(maxOrderQuery) ?? -1;
    final now = DateTime.now();

    final topic = PersonalTopicEntity(
      id: _uuid.v4(),
      workspaceId: workspaceId,
      userId: userId,
      name: trimmed,
      description: description?.trim(),
      orderIndex: maxOrder + 1,
      createdAt: now,
      updatedAt: now,
    );

    await db.insert('personal_topics', topic.toJson());

    await _outboxRepo.enqueue(
      userId: userId,
      entityType: 'personal_topic',
      entityId: topic.id,
      operation: OutboxOperationType.create,
      payload: topic.toJson(),
    );

    return topic;
  }

  /// Renames a personal topic.
  Future<void> renamePersonalTopic({
    required String topicId,
    required String newName,
  }) async {
    final db = await _localDb.database;
    final trimmed = newName.trim();
    if (trimmed.isEmpty) throw ArgumentError('Topic name cannot be empty.');

    final current = await db.query('personal_topics', where: 'id = ? AND deleted_at IS NULL', whereArgs: [topicId]);
    if (current.isEmpty) throw ArgumentError('Topic not found.');
    final workspaceId = current.first['workspace_id'] as String;
    final userId = current.first['user_id'] as String;

    final duplicate = await db.query(
      'personal_topics',
      where: 'workspace_id = ? AND LOWER(name) = ? AND id != ? AND deleted_at IS NULL',
      whereArgs: [workspaceId, trimmed.toLowerCase(), topicId],
    );
    if (duplicate.isNotEmpty) {
      throw ArgumentError('Topic "$trimmed" already exists.');
    }

    final nowIso = DateTime.now().toIso8601String();
    await db.update(
      'personal_topics',
      {'name': trimmed, 'updated_at': nowIso},
      where: 'id = ?',
      whereArgs: [topicId],
    );

    await _outboxRepo.enqueue(
      userId: userId,
      entityType: 'personal_topic',
      entityId: topicId,
      operation: OutboxOperationType.update,
      payload: {
        'id': topicId,
        'name': trimmed,
        'updated_at': nowIso,
      },
    );
  }

  /// Removes a personal topic.
  Future<void> removePersonalTopic(String topicId) async {
    final db = await _localDb.database;
    final current = await db.query('personal_topics', where: 'id = ?', whereArgs: [topicId]);
    final nowIso = DateTime.now().toIso8601String();

    await db.update(
      'personal_topics',
      {
        'deleted_at': nowIso,
        'updated_at': nowIso,
      },
      where: 'id = ?',
      whereArgs: [topicId],
    );

    if (current.isNotEmpty) {
      final userId = current.first['user_id'] as String;
      await _outboxRepo.enqueue(
        userId: userId,
        entityType: 'personal_topic',
        entityId: topicId,
        operation: OutboxOperationType.delete,
      );
    }
  }

  /// Reorders personal topics.
  Future<void> reorderPersonalTopics({
    required String workspaceId,
    required List<String> orderedTopicIds,
  }) async {
    final db = await _localDb.database;
    final batch = db.batch();
    for (int i = 0; i < orderedTopicIds.length; i++) {
      batch.update(
        'personal_topics',
        {'order_index': i},
        where: 'id = ?',
        whereArgs: [orderedTopicIds[i]],
      );
    }
    await batch.commit(noResult: true);
  }
}
