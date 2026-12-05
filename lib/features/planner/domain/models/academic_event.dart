/// Type of calendar event or academic milestone.
enum AcademicEventType {
  event('event', 'Event'),
  holiday('holiday', 'Holiday'),
  milestone('milestone', 'Milestone'),
  exam('exam', 'Exam'),
  assignment('assignment', 'Assignment');

  final String id;
  final String label;
  const AcademicEventType(this.id, this.label);

  static AcademicEventType fromId(String? raw) {
    for (final v in values) {
      if (v.id == raw) return v;
    }
    return AcademicEventType.event;
  }
}

/// Custom calendar event, academic holiday, or curriculum milestone.
class AcademicEvent {
  final String id;
  final String userId;
  final String? workspaceId;
  final String? academicPeriodId;
  final String? subjectId;
  final String title;
  final AcademicEventType eventType;
  final DateTime startDate;
  final DateTime? endDate;
  final bool isAllDay;
  final DateTime? reminderAt;
  final String? colorHex;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const AcademicEvent({
    required this.id,
    required this.userId,
    this.workspaceId,
    this.academicPeriodId,
    this.subjectId,
    required this.title,
    this.eventType = AcademicEventType.event,
    required this.startDate,
    this.endDate,
    this.isAllDay = true,
    this.reminderAt,
    this.colorHex,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool occursOnDate(DateTime day) {
    final target = DateTime(day.year, day.month, day.day);
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = endDate != null
        ? DateTime(endDate!.year, endDate!.month, endDate!.day)
        : start;
    return !target.isBefore(start) && !target.isAfter(end);
  }

  AcademicEvent copyWith({
    String? id,
    String? userId,
    String? workspaceId,
    String? academicPeriodId,
    String? subjectId,
    String? title,
    AcademicEventType? eventType,
    DateTime? startDate,
    DateTime? endDate,
    bool? isAllDay,
    DateTime? reminderAt,
    String? colorHex,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return AcademicEvent(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      workspaceId: workspaceId ?? this.workspaceId,
      academicPeriodId: academicPeriodId ?? this.academicPeriodId,
      subjectId: subjectId ?? this.subjectId,
      title: title ?? this.title,
      eventType: eventType ?? this.eventType,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isAllDay: isAllDay ?? this.isAllDay,
      reminderAt: reminderAt ?? this.reminderAt,
      colorHex: colorHex ?? this.colorHex,
      notes: notes ?? this.notes,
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
        'title': title,
        'event_type': eventType.id,
        'start_date': startDate.toIso8601String(),
        'end_date': endDate?.toIso8601String(),
        'is_all_day': isAllDay ? 1 : 0,
        'reminder_at': reminderAt?.toIso8601String(),
        'color_hex': colorHex,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
      };

  factory AcademicEvent.fromMap(Map<String, dynamic> map) {
    return AcademicEvent(
      id: map['id'] as String,
      userId: map['user_id'] as String? ?? 'guest',
      workspaceId: map['workspace_id'] as String?,
      academicPeriodId: map['academic_period_id'] as String?,
      subjectId: map['subject_id'] as String?,
      title: map['title'] as String? ?? '',
      eventType: AcademicEventType.fromId(map['event_type'] as String?),
      startDate: map['start_date'] != null
          ? DateTime.tryParse(map['start_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      endDate: map['end_date'] != null ? DateTime.tryParse(map['end_date'].toString()) : null,
      isAllDay: map['is_all_day'] == null
          ? true
          : (map['is_all_day'] == 1 || map['is_all_day'] == true),
      reminderAt:
          map['reminder_at'] != null ? DateTime.tryParse(map['reminder_at'].toString()) : null,
      colorHex: map['color_hex'] as String?,
      notes: map['notes'] as String?,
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
