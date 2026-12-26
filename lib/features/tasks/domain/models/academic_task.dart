import 'dart:convert';

/// Classification for student tasks and academic milestones.
enum AcademicTaskType {
  task('task', 'Task'),
  assignment('assignment', 'Assignment'),
  project('project', 'Project'),
  examPrep('exam_prep', 'Exam Prep'),
  milestone('milestone', 'Milestone');

  final String id;
  final String label;
  const AcademicTaskType(this.id, this.label);

  static AcademicTaskType fromId(String? raw) {
    for (final v in values) {
      if (v.id == raw) return v;
    }
    return AcademicTaskType.task;
  }
}

/// Priority levels stored as integers 0..3.
enum AcademicTaskPriority {
  low(0, 'Low'),
  medium(1, 'Medium'),
  high(2, 'High'),
  urgent(3, 'Urgent');

  final int value;
  final String label;
  const AcademicTaskPriority(this.value, this.label);

  static AcademicTaskPriority fromValue(int? raw) {
    for (final v in values) {
      if (v.value == raw) return v;
    }
    return AcademicTaskPriority.medium;
  }
}

/// Single checklist item inside a task or project.
class TaskChecklistItem {
  final String id;
  final String title;
  final bool isDone;

  const TaskChecklistItem({
    required this.id,
    required this.title,
    this.isDone = false,
  });

  TaskChecklistItem copyWith({
    String? id,
    String? title,
    bool? isDone,
  }) {
    return TaskChecklistItem(
      id: id ?? this.id,
      title: title ?? this.title,
      isDone: isDone ?? this.isDone,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'isDone': isDone,
      };

  factory TaskChecklistItem.fromMap(Map<String, dynamic> map) {
    return TaskChecklistItem(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      isDone: map['isDone'] == true || map['is_done'] == 1,
    );
  }
}

/// Persistent task, assignment, project, or milestone entity.
class AcademicTask {
  final String id;
  final String userId;
  final String? workspaceId;
  final String? academicPeriodId;
  final String? subjectId;
  final String? classroomItemId;
  final String title;
  final String? description;
  final AcademicTaskType taskType;
  final AcademicTaskPriority priority;
  final DateTime? dueDate;
  final DateTime? reminderAt;
  final bool isCompleted;
  final DateTime? completedAt;
  final List<TaskChecklistItem> checklist;
  final int estimatedMinutes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const AcademicTask({
    required this.id,
    required this.userId,
    this.workspaceId,
    this.academicPeriodId,
    this.subjectId,
    this.classroomItemId,
    required this.title,
    this.description,
    this.taskType = AcademicTaskType.task,
    this.priority = AcademicTaskPriority.medium,
    this.dueDate,
    this.reminderAt,
    this.isCompleted = false,
    this.completedAt,
    this.checklist = const [],
    this.estimatedMinutes = 30,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isOverdue {
    if (isCompleted || dueDate == null) return false;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    return dueDate!.isBefore(todayStart);
  }

  bool get isDueToday {
    if (dueDate == null) return false;
    final now = DateTime.now();
    return dueDate!.year == now.year &&
        dueDate!.month == now.month &&
        dueDate!.day == now.day;
  }

  double get checklistProgress {
    if (checklist.isEmpty) return isCompleted ? 1.0 : 0.0;
    final doneCount = checklist.where((c) => c.isDone).length;
    return doneCount / checklist.length;
  }

  AcademicTask copyWith({
    String? id,
    String? userId,
    String? workspaceId,
    String? academicPeriodId,
    String? subjectId,
    bool clearSubjectId = false,
    String? classroomItemId,
    String? title,
    String? description,
    AcademicTaskType? taskType,
    AcademicTaskPriority? priority,
    DateTime? dueDate,
    bool clearDueDate = false,
    DateTime? reminderAt,
    bool clearReminderAt = false,
    bool? isCompleted,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    List<TaskChecklistItem>? checklist,
    int? estimatedMinutes,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return AcademicTask(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      workspaceId: workspaceId ?? this.workspaceId,
      academicPeriodId: academicPeriodId ?? this.academicPeriodId,
      subjectId: clearSubjectId ? null : (subjectId ?? this.subjectId),
      classroomItemId: classroomItemId ?? this.classroomItemId,
      title: title ?? this.title,
      description: description ?? this.description,
      taskType: taskType ?? this.taskType,
      priority: priority ?? this.priority,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      reminderAt: clearReminderAt ? null : (reminderAt ?? this.reminderAt),
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      checklist: checklist ?? this.checklist,
      estimatedMinutes: estimatedMinutes ?? this.estimatedMinutes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'workspace_id': workspaceId,
        'academic_period_id': academicPeriodId,
        'subject_id': subjectId,
        'classroom_item_id': classroomItemId,
        'title': title,
        'description': description,
        'task_type': taskType.id,
        'priority': priority.value,
        'due_date': dueDate?.toIso8601String(),
        'reminder_at': reminderAt?.toIso8601String(),
        'is_completed': isCompleted ? 1 : 0,
        'completed_at': completedAt?.toIso8601String(),
        'checklist_json':
            checklist.isEmpty ? null : jsonEncode(checklist.map((e) => e.toMap()).toList()),
        'estimated_minutes': estimatedMinutes,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
      };

  factory AcademicTask.fromMap(Map<String, dynamic> map) {
    List<TaskChecklistItem> parsedChecklist = [];
    final rawChecklist = map['checklist_json'] as String?;
    if (rawChecklist != null && rawChecklist.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawChecklist);
        if (decoded is List) {
          parsedChecklist = decoded
              .whereType<Map<String, dynamic>>()
              .map(TaskChecklistItem.fromMap)
              .toList();
        }
      } catch (_) {}
    }
    return AcademicTask(
      id: map['id'] as String,
      userId: map['user_id'] as String? ?? 'guest',
      workspaceId: map['workspace_id'] as String?,
      academicPeriodId: map['academic_period_id'] as String?,
      subjectId: map['subject_id'] as String?,
      classroomItemId: map['classroom_item_id'] as String?,
      title: map['title'] as String? ?? '',
      description: map['description'] as String?,
      taskType: AcademicTaskType.fromId(map['task_type'] as String?),
      priority: AcademicTaskPriority.fromValue((map['priority'] as num?)?.toInt()),
      dueDate: map['due_date'] != null ? DateTime.tryParse(map['due_date'].toString()) : null,
      reminderAt:
          map['reminder_at'] != null ? DateTime.tryParse(map['reminder_at'].toString()) : null,
      isCompleted: map['is_completed'] == 1 || map['is_completed'] == true,
      completedAt:
          map['completed_at'] != null ? DateTime.tryParse(map['completed_at'].toString()) : null,
      checklist: parsedChecklist,
      estimatedMinutes: (map['estimated_minutes'] as num?)?.toInt() ?? 30,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      deletedAt:
          map['deleted_at'] != null ? DateTime.tryParse(map['deleted_at'].toString()) : null,
    );
  }
}
