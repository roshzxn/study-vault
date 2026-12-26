import 'dart:math' as math;

/// Status of an individual class attendance entry.
enum AttendanceStatus {
  present('present', 'Present'),
  absent('absent', 'Missed'),
  cancelled('cancelled', 'Cancelled');

  final String id;
  final String label;
  const AttendanceStatus(this.id, this.label);

  static AttendanceStatus fromId(String? raw) {
    for (final v in values) {
      if (v.id == raw) return v;
    }
    return AttendanceStatus.present;
  }
}

/// Subject-wise class attendance log record.
class AttendanceRecord {
  final String id;
  final String userId;
  final String? workspaceId;
  final String? academicPeriodId;
  final String subjectId;
  final String? timetableEntryId;
  final DateTime sessionDate;
  final AttendanceStatus status;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AttendanceRecord({
    required this.id,
    required this.userId,
    this.workspaceId,
    this.academicPeriodId,
    required this.subjectId,
    this.timetableEntryId,
    required this.sessionDate,
    this.status = AttendanceStatus.present,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'workspace_id': workspaceId,
        'academic_period_id': academicPeriodId,
        'subject_id': subjectId,
        'timetable_entry_id': timetableEntryId,
        'session_date': sessionDate.toIso8601String().split('T').first,
        'status': status.id,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory AttendanceRecord.fromMap(Map<String, dynamic> map) {
    return AttendanceRecord(
      id: map['id'] as String,
      userId: map['user_id'] as String? ?? 'guest',
      workspaceId: map['workspace_id'] as String?,
      academicPeriodId: map['academic_period_id'] as String?,
      subjectId: map['subject_id'] as String? ?? '',
      timetableEntryId: map['timetable_entry_id'] as String?,
      sessionDate: map['session_date'] != null
          ? DateTime.tryParse(map['session_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      status: AttendanceStatus.fromId(map['status'] as String?),
      notes: map['notes'] as String?,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

/// Aggregated subject attendance analytics + safe-miss / recovery math.
class SubjectAttendanceSummary {
  final String subjectId;
  final String subjectName;
  final String? colorHex;
  final int targetPercent;
  final int attendedClasses;
  final int missedClasses;
  final int cancelledClasses;

  const SubjectAttendanceSummary({
    required this.subjectId,
    required this.subjectName,
    this.colorHex,
    this.targetPercent = 75,
    this.attendedClasses = 0,
    this.missedClasses = 0,
    this.cancelledClasses = 0,
  });

  /// Cancelled classes do not count toward held classes.
  int get totalClasses => attendedClasses + missedClasses;

  double get percentage =>
      totalClasses == 0 ? 100.0 : (attendedClasses / totalClasses) * 100.0;

  bool get isBelowTarget => totalClasses > 0 && percentage < targetPercent;

  /// Number of consecutive classes the student must attend to reach [targetPercent].
  int get classesNeededForTarget {
    if (totalClasses == 0 || !isBelowTarget) return 0;
    final p = targetPercent.clamp(1, 99) / 100.0;
    // (attended + x) / (total + x) >= p  =>  x >= (p * total - attended) / (1 - p)
    final numerator = p * totalClasses - attendedClasses;
    if (numerator <= 0) return 0;
    return math.max(0, (numerator / (1.0 - p)).ceil());
  }

  /// Number of consecutive future classes the student can safely miss while keeping >= [targetPercent].
  int get safeBunksRemaining {
    if (totalClasses == 0 || isBelowTarget) return 0;
    final p = targetPercent.clamp(1, 99) / 100.0;
    // attended / (total + x) >= p  =>  x <= (attended / p) - total
    final maxTotal = (attendedClasses / p).floor();
    return math.max(0, maxTotal - totalClasses);
  }
}
