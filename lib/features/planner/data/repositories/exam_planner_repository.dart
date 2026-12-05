import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import '../../domain/models/exam_goal_item.dart';

/// Offline-first repository unifying `exam_goals` countdowns and persisted `ai_study_plans`.
class ExamPlannerRepository {
  final LocalDbService _localDb;
  final Uuid _uuid = const Uuid();

  ExamPlannerRepository({LocalDbService? localDb})
      : _localDb = localDb ?? LocalDbService.instance;

  Future<List<ExamGoalItem>> fetchExams({
    required String userId,
    String? workspaceId,
  }) async {
    final db = await _localDb.database;
    final whereParts = <String>['(user_id = ? OR user_id = ? OR user_id IS NULL)'];
    final args = <dynamic>[userId, 'guest'];

    if (workspaceId != null && workspaceId.isNotEmpty) {
      whereParts.add('(workspace_id = ? OR workspace_id IS NULL)');
      args.add(workspaceId);
    }

    final rows = await db.query(
      'exam_goals',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'is_completed ASC, target_date ASC',
    );
    return rows.map(ExamGoalItem.fromMap).toList();
  }

  Future<ExamGoalItem> saveExam(ExamGoalItem exam) async {
    final db = await _localDb.database;
    final record = exam.copyWith(
      id: exam.id.isEmpty ? _uuid.v4() : exam.id,
    );
    await db.insert(
      'exam_goals',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return record;
  }

  Future<void> markExamCompleted(String examId, bool completed) async {
    final db = await _localDb.database;
    await db.update(
      'exam_goals',
      {
        'is_completed': completed ? 1 : 0,
        'completed_at': completed ? DateTime.now().toIso8601String() : null,
        if (completed) 'syllabus_percent': 100,
      },
      where: 'id = ?',
      whereArgs: [examId],
    );
  }

  Future<void> deleteExam(String examId) async {
    final db = await _localDb.database;
    await db.delete('exam_goals', where: 'id = ?', whereArgs: [examId]);
    await db.delete('ai_study_plans', where: 'id = ?', whereArgs: ['exam_plan_$examId']);
  }

  /// Loads an exam and any persisted prep plan in a single DB roundtrip when [exam] is null.
  Future<({ExamGoalItem? exam, StudyPlan? plan})> loadExamAndPlan({
    ExamGoalItem? exam,
  }) async {
    final db = await _localDb.database;
    if (exam != null) {
      final rows = await db.query(
        'ai_study_plans',
        where: 'id = ?',
        whereArgs: ['exam_plan_${exam.id}'],
        limit: 1,
      );
      return (exam: exam, plan: _decodePlanRow(rows.firstOrNull));
    }

    final rows = await db.rawQuery('''
      SELECT e.*, p.plan_data AS _saved_plan_data
      FROM exam_goals e
      LEFT JOIN ai_study_plans p ON p.id = ('exam_plan_' || e.id)
      ORDER BY e.is_completed ASC, e.target_date ASC
      LIMIT 1
    ''');
    if (rows.isEmpty) {
      return (exam: null, plan: null);
    }
    final first = rows.first;
    final loadedExam = ExamGoalItem.fromMap(first);
    final rawPlan = first['_saved_plan_data'] as String?;
    return (exam: loadedExam, plan: _decodePlanJson(rawPlan));
  }

  StudyPlan? _decodePlanRow(Map<String, dynamic>? row) {
    if (row == null) return null;
    return _decodePlanJson(row['plan_data'] as String?);
  }

  StudyPlan? _decodePlanJson(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return StudyPlan.fromMap(decoded);
      }
    } catch (_) {}
    return null;
  }

  /// Loads persisted preparation checklist/plan for an exam, if generated.
  Future<StudyPlan?> fetchPrepPlan(String examId) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'ai_study_plans',
      where: 'id = ?',
      whereArgs: ['exam_plan_$examId'],
      limit: 1,
    );
    return _decodePlanRow(rows.firstOrNull);
  }

  /// Persists the generated/edited preparation plan and syncs syllabus % on `exam_goals`.
  Future<void> savePrepPlan({
    required ExamGoalItem exam,
    required StudyPlan plan,
  }) async {
    final db = await _localDb.database;
    final now = DateTime.now().toIso8601String();
    await db.insert(
      'ai_study_plans',
      {
        'id': 'exam_plan_${exam.id}',
        'user_id': exam.userId,
        'workspace_id': exam.workspaceId,
        'subject_id': exam.subjectId,
        'title': plan.title,
        'plan_data': jsonEncode(plan.toMap()),
        'created_at': plan.createdAt.toIso8601String(),
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    final progress = exam.effectiveProgress(plan);
    await db.update(
      'exam_goals',
      {'syllabus_percent': progress},
      where: 'id = ?',
      whereArgs: [exam.id],
    );
  }

  /// Deterministic offline study plan generator when AI is unconfigured/offline.
  StudyPlan buildDeterministicPrepPlan(ExamGoalItem exam) {
    final days = exam.daysRemaining.clamp(1, 30);
    final topics = exam.topics.isNotEmpty
        ? exam.topics
        : ['Core Foundations', 'Key Formulas & Concepts', 'Practice Problems', 'Past Paper Review'];
    final items = <StudyPlanItem>[];
    for (int i = 0; i < days; i++) {
      final isFinalDay = i == days - 1;
      final rawTopic = topics[i % topics.length];
      final topic = isFinalDay
          ? '${exam.subject}: Full Syllabus Revision & Mock Check'
          : '${exam.subject}: $rawTopic';
      items.add(
        StudyPlanItem(
          day: i + 1,
          topic: topic,
          goal: isFinalDay
              ? 'Synthesize key notes and complete a timed self-test.'
              : 'Review $rawTopic (${exam.dailyStudyTime ?? '2 hrs'}) with active recall.',
          suggestedActivity: isFinalDay
              ? 'Timed mock quiz & summary review'
              : 'Read notes -> Summarize key points -> Solve 10 practice questions',
          revisionCheckpoint: isFinalDay
              ? 'Confidence check across all chapters'
              : 'Flashcards & 5-minute recap of $topic',
        ),
      );
    }
    return StudyPlan(
      id: 'exam_plan_${exam.id}',
      title: '$days-Day Prep: ${exam.title}',
      subject: exam.subject,
      items: items,
      totalDays: days,
    );
  }
}
