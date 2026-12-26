import 'dart:convert';
import 'package:study_vault/core/ai/ai_models.dart';

/// Full Exam Countdown + Preparation Plan model backed by SQLite `exam_goals`.
class ExamGoalItem {
  final String id;
  final String userId;
  final String? workspaceId;
  final String? academicPeriodId;
  final String? subjectId;
  final String title;
  final String subject;
  final DateTime targetDate;
  final String? examTime;
  final String? room;
  final String? difficulty;
  final String? dailyStudyTime;
  final List<String> topics;
  final int syllabusPercent;
  final bool isCompleted;
  final DateTime? completedAt;
  final int reminderDaysBefore;
  final String? notes;
  final DateTime createdAt;

  const ExamGoalItem({
    required this.id,
    this.userId = 'guest',
    this.workspaceId,
    this.academicPeriodId,
    this.subjectId,
    required this.title,
    required this.subject,
    required this.targetDate,
    this.examTime,
    this.room,
    this.difficulty,
    this.dailyStudyTime,
    this.topics = const [],
    this.syllabusPercent = 0,
    this.isCompleted = false,
    this.completedAt,
    this.reminderDaysBefore = 3,
    this.notes,
    required this.createdAt,
  });

  int get daysRemaining {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final examDay = DateTime(targetDate.year, targetDate.month, targetDate.day);
    return examDay.difference(today).inDays;
  }

  int effectiveProgress(StudyPlan? plan) {
    if (isCompleted) return 100;
    if (plan != null && plan.items.isNotEmpty) {
      final done = plan.items.where((i) => i.isCompleted).length;
      return ((done / plan.items.length) * 100).round().clamp(0, 100);
    }
    return syllabusPercent.clamp(0, 100);
  }

  ExamGoalItem copyWith({
    String? id,
    String? userId,
    String? workspaceId,
    String? academicPeriodId,
    String? subjectId,
    String? title,
    String? subject,
    DateTime? targetDate,
    String? examTime,
    String? room,
    String? difficulty,
    String? dailyStudyTime,
    List<String>? topics,
    int? syllabusPercent,
    bool? isCompleted,
    DateTime? completedAt,
    int? reminderDaysBefore,
    String? notes,
    DateTime? createdAt,
  }) {
    return ExamGoalItem(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      workspaceId: workspaceId ?? this.workspaceId,
      academicPeriodId: academicPeriodId ?? this.academicPeriodId,
      subjectId: subjectId ?? this.subjectId,
      title: title ?? this.title,
      subject: subject ?? this.subject,
      targetDate: targetDate ?? this.targetDate,
      examTime: examTime ?? this.examTime,
      room: room ?? this.room,
      difficulty: difficulty ?? this.difficulty,
      dailyStudyTime: dailyStudyTime ?? this.dailyStudyTime,
      topics: topics ?? this.topics,
      syllabusPercent: syllabusPercent ?? this.syllabusPercent,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: completedAt ?? this.completedAt,
      reminderDaysBefore: reminderDaysBefore ?? this.reminderDaysBefore,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'workspace_id': workspaceId,
        'academic_period_id': academicPeriodId,
        'subject_id': subjectId,
        'title': title,
        'subject': subject,
        'target_date': targetDate.toIso8601String(),
        'exam_time': examTime,
        'room': room,
        'difficulty': difficulty,
        'daily_study_time': dailyStudyTime,
        'topics_json': jsonEncode(topics),
        'syllabus_percent': syllabusPercent,
        'is_completed': isCompleted ? 1 : 0,
        'completed_at': completedAt?.toIso8601String(),
        'reminder_days_before': reminderDaysBefore,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory ExamGoalItem.fromMap(Map<String, dynamic> map) {
    List<String> parsedTopics = [];
    final rawTopics = map['topics_json'] as String?;
    if (rawTopics != null && rawTopics.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawTopics);
        if (decoded is List) {
          parsedTopics = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
    }
    return ExamGoalItem(
      id: map['id'] as String,
      userId: map['user_id'] as String? ?? 'guest',
      workspaceId: map['workspace_id'] as String?,
      academicPeriodId: map['academic_period_id'] as String?,
      subjectId: map['subject_id'] as String?,
      title: map['title'] as String? ?? '',
      subject: map['subject'] as String? ?? '',
      targetDate: map['target_date'] != null
          ? DateTime.tryParse(map['target_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      examTime: map['exam_time'] as String?,
      room: map['room'] as String?,
      difficulty: map['difficulty'] as String?,
      dailyStudyTime: map['daily_study_time'] as String?,
      topics: parsedTopics,
      syllabusPercent: (map['syllabus_percent'] as num?)?.toInt() ?? 0,
      isCompleted: map['is_completed'] == 1 || map['is_completed'] == true,
      completedAt:
          map['completed_at'] != null ? DateTime.tryParse(map['completed_at'].toString()) : null,
      reminderDaysBefore: (map['reminder_days_before'] as num?)?.toInt() ?? 3,
      notes: map['notes'] as String?,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
