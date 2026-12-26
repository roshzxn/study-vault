/// Represents a course or subject belonging to a specific academic period.
class AcademicSubjectEntity {
  final String id;
  final String? academicPeriodId;
  final String? academicStructureId;
  final String userId;
  final String name;
  final String? code;
  final String? description;
  final String? teacherName;
  final String? room;
  final String? colorHex;
  final int targetAttendancePercent;
  final int credits;
  final int orderIndex;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AcademicSubjectEntity({
    required this.id,
    this.academicPeriodId,
    this.academicStructureId,
    required this.userId,
    required this.name,
    this.code,
    this.description,
    this.teacherName,
    this.room,
    this.colorHex,
    this.targetAttendancePercent = 75,
    this.credits = 0,
    this.orderIndex = 0,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
  });

  AcademicSubjectEntity copyWith({
    String? id,
    String? academicPeriodId,
    String? academicStructureId,
    String? userId,
    String? name,
    String? code,
    String? description,
    String? teacherName,
    String? room,
    String? colorHex,
    int? targetAttendancePercent,
    int? credits,
    int? orderIndex,
    bool? isArchived,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AcademicSubjectEntity(
      id: id ?? this.id,
      academicPeriodId: academicPeriodId ?? this.academicPeriodId,
      academicStructureId: academicStructureId ?? this.academicStructureId,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      code: code ?? this.code,
      description: description ?? this.description,
      teacherName: teacherName ?? this.teacherName,
      room: room ?? this.room,
      colorHex: colorHex ?? this.colorHex,
      targetAttendancePercent: targetAttendancePercent ?? this.targetAttendancePercent,
      credits: credits ?? this.credits,
      orderIndex: orderIndex ?? this.orderIndex,
      isArchived: isArchived ?? this.isArchived,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'academic_period_id': academicPeriodId,
        'academic_structure_id': academicStructureId,
        'user_id': userId,
        'name': name,
        'code': code,
        'description': description,
        'teacher_name': teacherName,
        'room': room,
        'color_hex': colorHex,
        'target_attendance_percent': targetAttendancePercent,
        'credits': credits,
        'order_index': orderIndex,
        'is_archived': isArchived ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory AcademicSubjectEntity.fromJson(Map<String, dynamic> json) {
    return AcademicSubjectEntity(
      id: json['id'] as String,
      academicPeriodId: json['academic_period_id'] as String?,
      academicStructureId: json['academic_structure_id'] as String?,
      userId: json['user_id'] as String? ?? 'guest',
      name: json['name'] as String,
      code: json['code'] as String?,
      description: json['description'] as String?,
      teacherName: json['teacher_name'] as String?,
      room: json['room'] as String?,
      colorHex: json['color_hex'] as String?,
      targetAttendancePercent: (json['target_attendance_percent'] as num?)?.toInt() ?? 75,
      credits: (json['credits'] as num?)?.toInt() ?? 0,
      orderIndex: (json['order_index'] as num?)?.toInt() ?? 0,
      isArchived: json['is_archived'] == 1 || json['is_archived'] == true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
