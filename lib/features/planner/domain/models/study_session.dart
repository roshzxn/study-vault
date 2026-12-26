/// Type of focus or study block.
enum StudySessionType {
  pomodoro('pomodoro', 'Pomodoro'),
  focus('focus', 'Deep Focus'),
  revision('revision', 'Revision');

  final String id;
  final String label;
  const StudySessionType(this.id, this.label);

  static StudySessionType fromId(String? raw) {
    for (final v in values) {
      if (v.id == raw) return v;
    }
    return StudySessionType.pomodoro;
  }
}

/// Persisted timed study / focus session record.
class StudySession {
  final String id;
  final String userId;
  final String? workspaceId;
  final String? academicPeriodId;
  final String? subjectId;
  final String? taskId;
  final String title;
  final StudySessionType sessionType;
  final int plannedMinutes;
  final int actualMinutes;
  final DateTime startedAt;
  final DateTime? endedAt;
  final bool isCompleted;
  final String? notes;
  final DateTime createdAt;

  const StudySession({
    required this.id,
    required this.userId,
    this.workspaceId,
    this.academicPeriodId,
    this.subjectId,
    this.taskId,
    required this.title,
    this.sessionType = StudySessionType.pomodoro,
    this.plannedMinutes = 25,
    this.actualMinutes = 0,
    required this.startedAt,
    this.endedAt,
    this.isCompleted = false,
    this.notes,
    required this.createdAt,
  });

  StudySession copyWith({
    String? id,
    String? userId,
    String? workspaceId,
    String? academicPeriodId,
    String? subjectId,
    String? taskId,
    String? title,
    StudySessionType? sessionType,
    int? plannedMinutes,
    int? actualMinutes,
    DateTime? startedAt,
    DateTime? endedAt,
    bool? isCompleted,
    String? notes,
    DateTime? createdAt,
  }) {
    return StudySession(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      workspaceId: workspaceId ?? this.workspaceId,
      academicPeriodId: academicPeriodId ?? this.academicPeriodId,
      subjectId: subjectId ?? this.subjectId,
      taskId: taskId ?? this.taskId,
      title: title ?? this.title,
      sessionType: sessionType ?? this.sessionType,
      plannedMinutes: plannedMinutes ?? this.plannedMinutes,
      actualMinutes: actualMinutes ?? this.actualMinutes,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      isCompleted: isCompleted ?? this.isCompleted,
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
        'task_id': taskId,
        'title': title,
        'session_type': sessionType.id,
        'planned_minutes': plannedMinutes,
        'actual_minutes': actualMinutes,
        'started_at': startedAt.toIso8601String(),
        'ended_at': endedAt?.toIso8601String(),
        'is_completed': isCompleted ? 1 : 0,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory StudySession.fromMap(Map<String, dynamic> map) {
    return StudySession(
      id: map['id'] as String,
      userId: map['user_id'] as String? ?? 'guest',
      workspaceId: map['workspace_id'] as String?,
      academicPeriodId: map['academic_period_id'] as String?,
      subjectId: map['subject_id'] as String?,
      taskId: map['task_id'] as String?,
      title: map['title'] as String? ?? 'Focus Session',
      sessionType: StudySessionType.fromId(map['session_type'] as String?),
      plannedMinutes: (map['planned_minutes'] as num?)?.toInt() ?? 25,
      actualMinutes: (map['actual_minutes'] as num?)?.toInt() ?? 0,
      startedAt: map['started_at'] != null
          ? DateTime.tryParse(map['started_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      endedAt: map['ended_at'] != null ? DateTime.tryParse(map['ended_at'].toString()) : null,
      isCompleted: map['is_completed'] == 1 || map['is_completed'] == true,
      notes: map['notes'] as String?,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
