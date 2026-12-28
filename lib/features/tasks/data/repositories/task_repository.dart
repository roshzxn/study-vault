import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/features/sync/data/repositories/outbox_repository.dart';
import 'package:study_vault/features/sync/domain/models/outbox_operation.dart';
import '../../domain/models/academic_task.dart';

/// Offline-first repository for tasks, assignments, projects, and milestones.
class TaskRepository {
  final LocalDbService _localDb;
  final OutboxRepository _outboxRepo;
  final Uuid _uuid = const Uuid();

  TaskRepository({
    LocalDbService? localDb,
    OutboxRepository? outboxRepo,
  })  : _localDb = localDb ?? LocalDbService.instance,
        _outboxRepo = outboxRepo ?? OutboxRepository(localDb: localDb ?? LocalDbService.instance);

  Future<List<AcademicTask>> fetchTasks({
    required String userId,
    String? workspaceId,
    String? subjectId,
  }) async {
    final db = await _localDb.database;
    final whereParts = <String>['user_id = ?', 'deleted_at IS NULL'];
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
      'academic_tasks',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'is_completed ASC, COALESCE(due_date, created_at) ASC, priority DESC',
    );
    return rows.map(AcademicTask.fromMap).toList();
  }

  Future<AcademicTask> saveTask(AcademicTask task) async {
    final db = await _localDb.database;
    final now = DateTime.now();
    final record = task.copyWith(
      id: task.id.isEmpty ? _uuid.v4() : task.id,
      updatedAt: now,
    );
    final map = record.toMap()..['sync_status'] = 'pending';
    await db.insert(
      'academic_tasks',
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _outboxRepo.enqueue(
      userId: record.userId,
      entityType: 'academic_task',
      entityId: record.id,
      operation: task.id.isEmpty ? OutboxOperationType.create : OutboxOperationType.update,
      payload: Map<String, dynamic>.from(map)..remove('sync_status'),
    );
    return record;
  }

  Future<AcademicTask> toggleCompletion(AcademicTask task) async {
    final now = DateTime.now();
    final nextDone = !task.isCompleted;
    final updated = task.copyWith(
      isCompleted: nextDone,
      completedAt: nextDone ? now : null,
      clearCompletedAt: !nextDone,
      updatedAt: now,
    );
    await saveTask(updated);
    if (nextDone) {
      await _localDb.recordStudyAction('task_completed');
    }
    return updated;
  }

  Future<AcademicTask> toggleChecklistItem(
    AcademicTask task,
    String itemId,
  ) async {
    final updatedChecklist = task.checklist
        .map((c) => c.id == itemId ? c.copyWith(isDone: !c.isDone) : c)
        .toList();
    final db = await _localDb.database;
    final now = DateTime.now();
    await db.update(
      'academic_tasks',
      {
        'checklist_json': jsonEncode(updatedChecklist.map((e) => e.toMap()).toList()),
        'updated_at': now.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [task.id],
    );
    return task.copyWith(checklist: updatedChecklist, updatedAt: now);
  }

  Future<void> deleteTask(String taskId) async {
    final db = await _localDb.database;
    final now = DateTime.now().toIso8601String();
    final rows = await db.query('academic_tasks', where: 'id = ?', whereArgs: [taskId], limit: 1);
    await db.update(
      'academic_tasks',
      {'deleted_at': now, 'updated_at': now, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [taskId],
    );
    if (rows.isNotEmpty) {
      final userId = rows.first['user_id'] as String? ?? 'guest';
      await _outboxRepo.enqueue(
        userId: userId,
        entityType: 'academic_task',
        entityId: taskId,
        operation: OutboxOperationType.delete,
        payload: {'id': taskId, 'user_id': userId, 'deleted_at': now},
      );
    }
  }

  /// Imports pending Classroom assignments into `academic_tasks` without duplicating links.
  Future<int> syncClassroomAssignments({
    required String userId,
    String? workspaceId,
    String? academicPeriodId,
  }) async {
    final db = await _localDb.database;
    final assignmentRows = await db.query(
      'classroom_items',
      where: "type IN ('assignment', 'question')",
    );
    if (assignmentRows.isEmpty) return 0;

    final classroomRows = await db.query(
      'classrooms',
      columns: ['id', 'academic_subject_id'],
    );
    final subjectByClassroomId = <String, String?>{
      for (final r in classroomRows)
        r['id'] as String: r['academic_subject_id'] as String?,
    };

    final existingRows = await db.query(
      'academic_tasks',
      columns: ['id', 'classroom_item_id', 'is_completed', 'title', 'due_date', 'subject_id'],
      where: 'user_id = ? AND classroom_item_id IS NOT NULL AND deleted_at IS NULL',
      whereArgs: [userId],
    );
    final existingByItemId = {
      for (final r in existingRows) r['classroom_item_id'] as String: r,
    };

    int inserted = 0;
    final now = DateTime.now();

    for (final item in assignmentRows) {
      final itemId = item['id'] as String?;
      if (itemId == null) continue;
      final classroomId = item['classroom_id'] as String?;
      final mappedSubjectId = classroomId != null ? subjectByClassroomId[classroomId] : null;

      final submissionRows = await db.query(
        'classroom_submissions',
        where: 'item_id = ? AND (student_id = ? OR external_id IS NOT NULL)',
        whereArgs: [itemId, userId, userId],
        orderBy: 'CASE WHEN student_id = ? THEN 0 ELSE 1 END',
        limit: 1,
      );
      final status = submissionRows.isNotEmpty
          ? (submissionRows.first['status'] as String? ?? 'assigned')
          : 'assigned';
      final isDone = status == 'turnedIn' || status == 'turned_in' || status == 'graded';

      final dueRaw = item['due_date'] as String?;
      final title = item['title'] as String? ?? 'Classroom Assignment';

      final existing = existingByItemId[itemId];
      if (existing != null) {
        final currentlyDone = (existing['is_completed'] as num?) == 1;
        final currentTitle = existing['title'] as String?;
        final currentDue = existing['due_date'] as String?;
        final currentSubj = existing['subject_id'] as String?;
        if (currentlyDone != isDone ||
            currentTitle != title ||
            currentDue != dueRaw ||
            (mappedSubjectId != null && currentSubj != mappedSubjectId)) {
          await db.update(
            'academic_tasks',
            {
              'title': title,
              'due_date': dueRaw,
              'subject_id': ?mappedSubjectId,
              'is_completed': isDone ? 1 : 0,
              'completed_at': isDone ? now.toIso8601String() : null,
              'updated_at': now.toIso8601String(),
            },
            where: 'id = ?',
            whereArgs: [existing['id']],
          );
        }
        continue;
      }

      final task = AcademicTask(
        id: _uuid.v5(Namespace.url.value, 'studyvault:academic_task:$userId:$itemId'),
        userId: userId,
        workspaceId: workspaceId,
        academicPeriodId: academicPeriodId,
        subjectId: mappedSubjectId,
        classroomItemId: itemId,
        title: title,
        description: item['description'] as String?,
        taskType: AcademicTaskType.assignment,
        priority: AcademicTaskPriority.high,
        dueDate: dueRaw != null ? DateTime.tryParse(dueRaw) : null,
        isCompleted: isDone,
        completedAt: isDone ? now : null,
        estimatedMinutes: 45,
        createdAt: now,
        updatedAt: now,
      );
      final map = task.toMap()..['sync_status'] = 'pending';
      await db.insert(
        'academic_tasks',
        map,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      inserted++;
    }

    return inserted;
  }
}
