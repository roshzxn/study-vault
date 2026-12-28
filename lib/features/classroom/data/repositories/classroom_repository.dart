import 'dart:math';
import 'package:uuid/uuid.dart';
import '../../../../core/database/local_db_service.dart';
import '../../../sync/data/repositories/outbox_repository.dart';
import '../../../sync/domain/models/outbox_operation.dart';
import '../../domain/models/models.dart';

class ClassroomRepository {
  final LocalDbService _db;
  final OutboxRepository _outboxRepo;
  final Uuid _uuid = const Uuid();

  ClassroomRepository({
    LocalDbService? db,
    OutboxRepository? outboxRepo,
  })  : _db = db ?? LocalDbService.instance,
        _outboxRepo = outboxRepo ?? OutboxRepository(localDb: db ?? LocalDbService.instance);

  String generateClassCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random();
    final buffer = StringBuffer('SV-');
    for (int i = 0; i < 4; i++) {
      buffer.write(chars[random.nextInt(chars.length)]);
    }
    return buffer.toString();
  }

  Future<List<Classroom>> fetchClassrooms({String? userId}) async {
    final rows = await _db.getClassrooms(userId: userId);
    return rows.map((r) => Classroom.fromMap(r)).toList();
  }

  Future<Classroom?> getClassroomById(String id) async {
    final row = await _db.getClassroomById(id);
    return row != null ? Classroom.fromMap(row) : null;
  }

  Future<void> linkAcademicSubject({
    required String classroomId,
    required String? academicSubjectId,
  }) async {
    final now = DateTime.now().toIso8601String();
    await _db.updateClassroom(classroomId, {
      'academic_subject_id': academicSubjectId,
      'updated_at': now,
      'sync_status': 'pending',
    });
    final row = await _db.getClassroomById(classroomId);
    if (row != null) {
      final userId = row['user_id'] as String? ?? 'guest';
      await _outboxRepo.enqueue(
        userId: userId,
        entityType: 'classroom',
        entityId: classroomId,
        operation: OutboxOperationType.update,
        payload: Map<String, dynamic>.from(row)..remove('sync_status'),
      );
    }
  }

  Future<Classroom> createClassroom({
    required String name,
    String? section,
    String? subject,
    String? room,
    String? description,
    String bannerTheme = 'indigo',
    required String creatorId,
    required String creatorName,
    String? creatorAvatar,
  }) async {
    final now = DateTime.now();
    final classroom = Classroom(
      id: _uuid.v4(),
      name: name,
      section: section,
      subject: subject,
      room: room,
      code: generateClassCode(),
      description: description,
      bannerTheme: bannerTheme,
      creatorId: creatorId,
      creatorName: creatorName,
      creatorAvatar: creatorAvatar,
      studentCount: 1,
      createdAt: now,
      updatedAt: now,
    );

    final map = classroom.toMap()
      ..['user_id'] = creatorId
      ..['sync_status'] = 'pending';
    await _db.insertClassroom(map);
    await _outboxRepo.enqueue(
      userId: creatorId,
      entityType: 'classroom',
      entityId: classroom.id,
      operation: OutboxOperationType.create,
      payload: Map<String, dynamic>.from(map)..remove('sync_status'),
    );

    // Automatically add creator as teacher in members
    final member = ClassroomMember(
      id: _uuid.v4(),
      classroomId: classroom.id,
      userId: creatorId,
      role: 'teacher',
      name: creatorName,
      joinedAt: now,
    );
    await _db.insertClassroomMember(member.toMap());

    return classroom;
  }

  Future<Classroom?> joinClassroomWithCode({
    required String code,
    required String studentId,
    required String studentName,
    String? email,
  }) async {
    final row = await _db.getClassroomByCode(code);
    if (row == null) return null;

    final classroom = Classroom.fromMap(row);

    // Insert student into members
    final member = ClassroomMember(
      id: _uuid.v4(),
      classroomId: classroom.id,
      userId: studentId,
      role: 'student',
      name: studentName,
      email: email,
      joinedAt: DateTime.now(),
    );
    await _db.insertClassroomMember(member.toMap());

    // Increment student count
    final updatedClass = classroom.copyWith(
      studentCount: classroom.studentCount + 1,
      updatedAt: DateTime.now(),
    );
    await _db.updateClassroom(updatedClass.id, updatedClass.toMap());

    return updatedClass;
  }

  Future<List<ClassroomTopic>> fetchClassroomTopics(String classroomId) async {
    final rows = await _db.getClassroomTopics(classroomId);
    return rows.map((r) => ClassroomTopic.fromMap(r)).toList();
  }

  Future<ClassroomTopic> createClassroomTopic(String classroomId, String title) async {
    final now = DateTime.now();
    final topic = ClassroomTopic(
      id: _uuid.v4(),
      classroomId: classroomId,
      title: title,
      createdAt: now,
    );
    final clsRow = await _db.getClassroomById(classroomId);
    final userId = clsRow?['user_id'] as String? ?? 'guest';
    final map = topic.toMap()
      ..['user_id'] = userId
      ..['updated_at'] = now.toIso8601String()
      ..['sync_status'] = 'pending';
    await _db.insertClassroomTopic(map);
    await _outboxRepo.enqueue(
      userId: userId,
      entityType: 'classroom_topic',
      entityId: topic.id,
      operation: OutboxOperationType.create,
      payload: Map<String, dynamic>.from(map)..remove('sync_status'),
    );
    return topic;
  }

  Future<List<ClassroomItem>> fetchClassroomItems(
    String classroomId, {
    String? topicId,
    String? type,
  }) async {
    final rows = await _db.getClassroomItems(
      classroomId,
      topicId: topicId,
      type: type,
    );
    return rows.map((r) => ClassroomItem.fromMap(r)).toList();
  }

  Future<ClassroomItem?> getClassroomItemById(String id) async {
    final row = await _db.getClassroomItemById(id);
    return row != null ? ClassroomItem.fromMap(row) : null;
  }

  Future<ClassroomItem> createClassroomItem(ClassroomItem item) async {
    final map = item.toMap()
      ..['user_id'] = item.creatorId
      ..['sync_status'] = 'pending';
    await _db.insertClassroomItem(map);
    await _outboxRepo.enqueue(
      userId: item.creatorId,
      entityType: 'classroom_item',
      entityId: item.id,
      operation: OutboxOperationType.create,
      payload: Map<String, dynamic>.from(map)..remove('sync_status'),
    );
    return item;
  }

  Future<List<ClassroomSubmission>> fetchClassroomSubmissions(
    String classroomId, {
    String? itemId,
    String? studentId,
  }) async {
    final rows = await _db.getClassroomSubmissions(
      classroomId,
      itemId: itemId,
      studentId: studentId,
    );
    return rows.map((r) => ClassroomSubmission.fromMap(r)).toList();
  }

  Future<ClassroomSubmission?> getSubmissionById(String id) async {
    final row = await _db.getSubmissionById(id);
    return row != null ? ClassroomSubmission.fromMap(row) : null;
  }

  Future<void> submitAssignment(ClassroomSubmission submission) async {
    final map = submission.toMap()
      ..['user_id'] = submission.studentId
      ..['updated_at'] = DateTime.now().toIso8601String()
      ..['sync_status'] = 'pending';
    await _db.insertOrUpdateSubmission(map);
    await _outboxRepo.enqueue(
      userId: submission.studentId,
      entityType: 'classroom_submission',
      entityId: submission.id,
      operation: OutboxOperationType.create,
      payload: Map<String, dynamic>.from(map)..remove('sync_status'),
    );
  }

  Future<void> gradeSubmission({
    required String submissionId,
    required double grade,
    required String feedback,
    Map<String, double>? rubricScores,
  }) async {
    final row = await _db.getSubmissionById(submissionId);
    if (row != null) {
      final existing = ClassroomSubmission.fromMap(row);
      final updated = ClassroomSubmission(
        id: existing.id,
        classroomId: existing.classroomId,
        itemId: existing.itemId,
        studentId: existing.studentId,
        studentName: existing.studentName,
        studentEmail: existing.studentEmail,
        status: SubmissionStatus.graded,
        submittedAt: existing.submittedAt,
        content: existing.content,
        attachedMaterialIds: existing.attachedMaterialIds,
        grade: grade,
        teacherFeedback: feedback,
        aiSuggestedScore: existing.aiSuggestedScore,
        aiFeedbackDraft: existing.aiFeedbackDraft,
        rubricScores: rubricScores ?? existing.rubricScores,
        gradedAt: DateTime.now(),
      );
      await _db.insertOrUpdateSubmission(updated.toMap());
    }
  }

  Future<List<ClassroomAnnouncement>> fetchClassroomAnnouncements(String classroomId) async {
    final rows = await _db.getClassroomAnnouncements(classroomId);
    return rows.map((r) => ClassroomAnnouncement.fromMap(r)).toList();
  }

  Future<ClassroomAnnouncement> postAnnouncement(ClassroomAnnouncement announcement) async {
    final map = announcement.toMap()
      ..['user_id'] = announcement.authorId
      ..['updated_at'] = announcement.createdAt.toIso8601String()
      ..['sync_status'] = 'pending';
    await _db.insertClassroomAnnouncement(map);
    await _outboxRepo.enqueue(
      userId: announcement.authorId,
      entityType: 'classroom_announcement',
      entityId: announcement.id,
      operation: OutboxOperationType.create,
      payload: Map<String, dynamic>.from(map)..remove('sync_status'),
    );
    return announcement;
  }

  Future<List<ClassroomMember>> fetchClassroomMembers(String classroomId) async {
    final rows = await _db.getClassroomMembers(classroomId);
    return rows.map((r) => ClassroomMember.fromMap(r)).toList();
  }
}
