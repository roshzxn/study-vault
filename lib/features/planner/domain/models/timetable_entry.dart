/// Kind of scheduled timetable block.
enum TimetableEntryType {
  classSession('class', 'Class'),
  lab('lab', 'Lab'),
  breakTime('break', 'Break'),
  studyBlock('study', 'Study Block');

  final String id;
  final String label;
  const TimetableEntryType(this.id, this.label);

  static TimetableEntryType fromId(String? raw) {
    final lower = raw?.toLowerCase().trim();
    for (final v in values) {
      if (v.id == lower) return v;
    }
    return TimetableEntryType.classSession;
  }
}

/// Recurring weekly class, lab, break, or study slot in the timetable.
class TimetableEntry {
  final String id;
  final String userId;
  final String? workspaceId;
  final String? academicPeriodId;
  final String? subjectId;
  final String title;
  final TimetableEntryType entryType;
  final int dayOfWeek; // 1 = Monday .. 7 = Sunday
  final int startMinutes; // Minutes since 00:00
  final int endMinutes; // Minutes since 00:00
  final String? teacherName;
  final String? room;
  final bool isRecurring;
  final String? specificDate;
  final String? colorHex;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const TimetableEntry({
    required this.id,
    required this.userId,
    this.workspaceId,
    this.academicPeriodId,
    this.subjectId,
    required this.title,
    this.entryType = TimetableEntryType.classSession,
    required this.dayOfWeek,
    required this.startMinutes,
    required this.endMinutes,
    this.teacherName,
    this.room,
    this.isRecurring = true,
    this.specificDate,
    this.colorHex,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  int get durationMinutes => (endMinutes - startMinutes).clamp(0, 1440);

  String get startTimeFormatted => formatMinutesOfDay(startMinutes);
  String get endTimeFormatted => formatMinutesOfDay(endMinutes);
  String get timeRangeFormatted => '$startTimeFormatted – $endTimeFormatted';

  String get dayShortName => dayNameShort(dayOfWeek);
  String get dayFullName => dayNameFull(dayOfWeek);

  bool conflictsWith(TimetableEntry other) {
    if (other.id == id || other.dayOfWeek != dayOfWeek) return false;
    return startMinutes < other.endMinutes && endMinutes > other.startMinutes;
  }

  static String formatMinutesOfDay(int minutes) {
    final safe = minutes.clamp(0, 1439);
    final h24 = safe ~/ 60;
    final m = safe % 60;
    final period = h24 >= 12 ? 'PM' : 'AM';
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    return '${h12.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')} $period';
  }

  static String dayNameShort(int dayOfWeek) {
    switch (dayOfWeek) {
      case 1:
        return 'Mon';
      case 2:
        return 'Tue';
      case 3:
        return 'Wed';
      case 4:
        return 'Thu';
      case 5:
        return 'Fri';
      case 6:
        return 'Sat';
      case 7:
        return 'Sun';
      default:
        return 'Day';
    }
  }

  static String dayNameFull(int dayOfWeek) {
    switch (dayOfWeek) {
      case 1:
        return 'Monday';
      case 2:
        return 'Tuesday';
      case 3:
        return 'Wednesday';
      case 4:
        return 'Thursday';
      case 5:
        return 'Friday';
      case 6:
        return 'Saturday';
      case 7:
        return 'Sunday';
      default:
        return 'Monday';
    }
  }

  TimetableEntry copyWith({
    String? id,
    String? userId,
    String? workspaceId,
    String? academicPeriodId,
    String? subjectId,
    bool clearSubjectId = false,
    String? title,
    TimetableEntryType? entryType,
    int? dayOfWeek,
    int? startMinutes,
    int? endMinutes,
    String? teacherName,
    String? room,
    bool? isRecurring,
    String? specificDate,
    String? colorHex,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return TimetableEntry(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      workspaceId: workspaceId ?? this.workspaceId,
      academicPeriodId: academicPeriodId ?? this.academicPeriodId,
      subjectId: clearSubjectId ? null : (subjectId ?? this.subjectId),
      title: title ?? this.title,
      entryType: entryType ?? this.entryType,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      teacherName: teacherName ?? this.teacherName,
      room: room ?? this.room,
      isRecurring: isRecurring ?? this.isRecurring,
      specificDate: specificDate ?? this.specificDate,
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
        'entry_type': entryType.id,
        'day_of_week': dayOfWeek,
        'start_minutes': startMinutes,
        'end_minutes': endMinutes,
        'teacher_name': teacherName,
        'room': room,
        'is_recurring': isRecurring ? 1 : 0,
        'specific_date': specificDate,
        'color_hex': colorHex,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
      };

  factory TimetableEntry.fromMap(Map<String, dynamic> map) {
    return TimetableEntry(
      id: map['id'] as String,
      userId: map['user_id'] as String? ?? 'guest',
      workspaceId: map['workspace_id'] as String?,
      academicPeriodId: map['academic_period_id'] as String?,
      subjectId: map['subject_id'] as String?,
      title: map['title'] as String? ?? '',
      entryType: TimetableEntryType.fromId(map['entry_type'] as String?),
      dayOfWeek: (map['day_of_week'] as num?)?.toInt() ?? 1,
      startMinutes: (map['start_minutes'] as num?)?.toInt() ?? 540,
      endMinutes: (map['end_minutes'] as num?)?.toInt() ?? 600,
      teacherName: map['teacher_name'] as String?,
      room: map['room'] as String?,
      isRecurring: map['is_recurring'] == null
          ? true
          : (map['is_recurring'] == 1 || map['is_recurring'] == true),
      specificDate: map['specific_date'] as String?,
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
