import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:study_vault/core/config/google_classroom_config.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/features/classroom/domain/models/models.dart';
import 'package:study_vault/features/tasks/data/repositories/task_repository.dart';
import 'package:study_vault/features/vault/domain/models/material_item.dart';
import 'google_classroom_api_client.dart';
import 'google_classroom_auth_service.dart';

/// Summary returned after syncing Google Classroom into Study Vault.
class GoogleClassroomSyncResult {
  final int coursesSynced;
  final int topicsSynced;
  final int assignmentsSynced;
  final int materialsSynced;
  final int announcementsSynced;
  final int submissionsSynced;
  final int tasksSynced;
  final int eventsSynced;
  final int vaultLinksSynced;
  final int subjectsCreated;
  final List<String> warnings;
  final DateTime syncedAt;

  const GoogleClassroomSyncResult({
    this.coursesSynced = 0,
    this.topicsSynced = 0,
    this.assignmentsSynced = 0,
    this.materialsSynced = 0,
    this.announcementsSynced = 0,
    this.submissionsSynced = 0,
    this.tasksSynced = 0,
    this.eventsSynced = 0,
    this.vaultLinksSynced = 0,
    this.subjectsCreated = 0,
    this.warnings = const [],
    required this.syncedAt,
  });

  String toSummaryText() {
    final parts = <String>[
      '$coursesSynced ${coursesSynced == 1 ? "course" : "courses"}',
      '$assignmentsSynced ${assignmentsSynced == 1 ? "assignment" : "assignments"}',
      '$materialsSynced ${materialsSynced == 1 ? "material" : "materials"}',
    ];
    if (announcementsSynced > 0) {
      parts.add('$announcementsSynced updates');
    }
    if (warnings.isNotEmpty) {
      return 'Synced ${parts.join(", ")} (${warnings.length} partial ${warnings.length == 1 ? "note" : "notes"}).';
    }
    return 'Synced ${parts.join(", ")}.';
  }
}

/// Synchronizes real Google Classroom courses, topics, assignments, course materials,
/// announcements, and student submissions into Study Vault's existing tables:
/// - `classrooms`, `classroom_topics`, `classroom_items`, `classroom_announcements`, `classroom_submissions`
/// - `academic_subjects` (matched by name or optionally auto-created)
/// - `academic_tasks` (via [TaskRepository.syncClassroomAssignments])
/// - `academic_events` (due dates on Calendar)
/// - `materials` (linked by default; downloadable offline into Vault for PDF viewing & AI indexing)
class GoogleClassroomSyncService {
  GoogleClassroomSyncService({
    LocalDbService? localDb,
    TaskRepository? taskRepository,
    required this.authService,
    GoogleClassroomApiClient? apiClient,
    this.onMaterialDownloaded,
  })  : _localDb = localDb ?? LocalDbService.instance,
        _taskRepo = taskRepository ?? TaskRepository(localDb: localDb ?? LocalDbService.instance),
        _api = apiClient ?? GoogleClassroomApiClient();

  final LocalDbService _localDb;
  final TaskRepository _taskRepo;
  final GoogleClassroomAuthService authService;
  final GoogleClassroomApiClient _api;

  /// Optional callback invoked after a Drive file is downloaded locally into Vault
  /// so the RAG [DocumentProcessor] can index it for Gemini AI Study Mode.
  final Future<void> Function(String materialId)? onMaterialDownloaded;

  static const List<String> _bannerThemes = ['emerald', 'indigo', 'amber', 'rose'];
  static const Uuid _uuid = Uuid();

  static String _deterministicUuid(String key) =>
      _uuid.v5(Namespace.url.value, 'studyvault:google_classroom:$key');

  Future<GoogleClassroomSyncResult> syncAll({
    required String userId,
    String? workspaceId,
    String? academicPeriodId,
    bool promptIfNeeded = false,
  }) async {
    final accessToken = await authService.getClassroomAccessToken(
      promptIfNeeded: promptIfNeeded,
    );
    final googleEmail = await authService.getConnectedEmail() ?? 'google_classroom';
    final includeArchived = await GoogleClassroomConfig.getIncludeArchived();
    final autoCreateSubjects = await GoogleClassroomConfig.getAutoCreateSubjects();

    Future<String> refreshToken(String expired) async {
      await authService.clearAccessToken(expired);
      return authService.getClassroomAccessToken(promptIfNeeded: promptIfNeeded);
    }

    final courses = await _api.listCourses(
      accessToken: accessToken,
      includeArchived: includeArchived,
      onUnauthorizedRetry: refreshToken,
    );

    final db = await _localDb.database;
    final now = DateTime.now();
    final warnings = <String>[];

    int topicsCount = 0;
    int assignmentsCount = 0;
    int materialsCount = 0;
    int announcementsCount = 0;
    int submissionsCount = 0;
    int eventsCount = 0;
    int vaultLinksCount = 0;
    int subjectsCreated = 0;

    for (final rawCourse in courses) {
      final courseId = rawCourse['id']?.toString();
      if (courseId == null || courseId.isEmpty) continue;

      final courseName = rawCourse['name']?.toString().trim().isNotEmpty == true
          ? rawCourse['name'].toString().trim()
          : 'Google Classroom Course';
      final section = _nonEmptyOrNull(rawCourse['section']);
      final description = _nonEmptyOrNull(rawCourse['descriptionHeading']) ??
          _nonEmptyOrNull(rawCourse['description']);
      final room = _nonEmptyOrNull(rawCourse['room']);
      final enrollmentCode = _nonEmptyOrNull(rawCourse['enrollmentCode']) ??
          'GC-${courseId.hashCode.abs().toString().padLeft(4, '0').substring(0, 4)}';
      final alternateLink = _nonEmptyOrNull(rawCourse['alternateLink']);
      final localClassroomId = _deterministicUuid('course:$userId:$courseId');

      // Match or create linked Vault subject (preserves existing manual mapping if set).
      final existingClass = await db.query(
        'classrooms',
        columns: ['academic_subject_id', 'student_count', 'creator_name'],
        where: 'id = ?',
        whereArgs: [localClassroomId],
        limit: 1,
      );
      String? subjectId = existingClass.isNotEmpty
          ? _nonEmptyOrNull(existingClass.first['academic_subject_id'])
          : null;

      if (subjectId == null) {
        final match = await _findOrCreateSubject(
          db: db,
          userId: userId,
          workspaceId: workspaceId,
          academicPeriodId: academicPeriodId,
          courseId: courseId,
          courseName: courseName,
          section: section,
          room: room,
          autoCreate: autoCreateSubjects,
        );
        subjectId = match.subjectId;
        if (match.created) subjectsCreated++;
      }

      final createdAt = _parseIso(rawCourse['creationTime']) ?? now;
      final updatedAt = _parseIso(rawCourse['updateTime']) ?? now;
      final bannerTheme = _bannerThemes[courseId.hashCode.abs() % _bannerThemes.length];

      final classroom = Classroom(
        id: localClassroomId,
        name: courseName,
        section: section,
        subject: courseName,
        room: room,
        code: enrollmentCode,
        description: description,
        bannerTheme: bannerTheme,
        creatorId: 'google_classroom',
        creatorName: 'Google Classroom',
        academicSubjectId: subjectId,
        studentCount: existingClass.isNotEmpty
            ? ((existingClass.first['student_count'] as num?)?.toInt() ?? 0)
            : 0,
        source: 'google_classroom',
        externalId: courseId,
        externalUrl: alternateLink,
        googleAccountEmail: googleEmail,
        lastSyncedAt: now,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
      final classroomMap = classroom.toMap()
        ..['user_id'] = userId
        ..['sync_status'] = 'pending';
      await db.insert(
        'classrooms',
        classroomMap,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      // 1. Topics
      final topics = await _safeFetch(
        label: '$courseName topics',
        warnings: warnings,
        call: () => _api.listTopics(
          courseId: courseId,
          accessToken: accessToken,
          onUnauthorizedRetry: refreshToken,
        ),
      );
      final topicIdMap = <String, String>{};
      for (var i = 0; i < topics.length; i++) {
        final t = topics[i];
        final extTopicId = t['topicId']?.toString();
        if (extTopicId == null || extTopicId.isEmpty) continue;
        final localTopicId = _deterministicUuid('topic:$userId:$courseId:$extTopicId');
        topicIdMap[extTopicId] = localTopicId;
        final topicUpdatedAt = _parseIso(t['updateTime']) ?? now;
        final topic = ClassroomTopic(
          id: localTopicId,
          classroomId: localClassroomId,
          title: t['name']?.toString() ?? 'Topic',
          orderIndex: i,
          externalId: extTopicId,
          createdAt: topicUpdatedAt,
        );
        final topicMap = topic.toMap()
          ..['user_id'] = userId
          ..['updated_at'] = topicUpdatedAt.toIso8601String()
          ..['sync_status'] = 'pending';
        await db.insert(
          'classroom_topics',
          topicMap,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        topicsCount++;
      }

      // 2. CourseWork (assignments & questions)
      final courseWorkList = await _safeFetch(
        label: '$courseName assignments',
        warnings: warnings,
        call: () => _api.listCourseWork(
          courseId: courseId,
          accessToken: accessToken,
          onUnauthorizedRetry: refreshToken,
        ),
      );
      final itemIdByExternalCwId = <String, String>{};

      for (final cw in courseWorkList) {
        final extId = cw['id']?.toString();
        if (extId == null || extId.isEmpty) continue;
        final localItemId = _deterministicUuid('cw:$userId:$courseId:$extId');
        itemIdByExternalCwId[extId] = localItemId;

        final workType = cw['workType']?.toString() ?? 'ASSIGNMENT';
        final itemType = switch (workType) {
          'SHORT_ANSWER_QUESTION' || 'MULTIPLE_CHOICE_QUESTION' =>
            ClassroomItemType.question,
          _ => ClassroomItemType.assignment,
        };
        final title = cw['title']?.toString().trim().isNotEmpty == true
            ? cw['title'].toString().trim()
            : 'Untitled Assignment';
        final desc = cw['description']?.toString() ?? '';
        final dueDate = GoogleClassroomApiClient.parseDueDate(cw['dueDate'], cw['dueTime']);
        final maxPoints = (cw['maxPoints'] as num?)?.round() ?? 100;
        final extTopicId = cw['topicId']?.toString();
        final localTopicId = extTopicId != null ? topicIdMap[extTopicId] : null;
        final cwUrl = _nonEmptyOrNull(cw['alternateLink']);
        final state = cw['state']?.toString() ?? 'PUBLISHED';

        final rawAttachments = ClassroomAttachment.parseApiMaterials(cw['materials']);
        final linkedAttachments = await _syncAttachmentsToVault(
          db: db,
          userId: userId,
          workspaceId: workspaceId,
          academicPeriodId: academicPeriodId,
          subjectId: subjectId,
          courseId: courseId,
          courseName: courseName,
          sourceTitle: title,
          attachments: rawAttachments,
          now: now,
        );
        vaultLinksCount += linkedAttachments.newLinks;

        final item = ClassroomItem(
          id: localItemId,
          classroomId: localClassroomId,
          topicId: localTopicId,
          type: itemType,
          title: title,
          description: desc,
          dueDate: dueDate,
          maxPoints: maxPoints,
          attachments: linkedAttachments.attachments,
          externalId: extId,
          externalUrl: cwUrl,
          state: state,
          creatorId: cw['creatorUserId']?.toString() ?? 'google_classroom',
          createdAt: _parseIso(cw['creationTime']) ?? now,
          updatedAt: _parseIso(cw['updateTime']) ?? now,
        );
        final itemMap = item.toMap()
          ..['user_id'] = userId
          ..['sync_status'] = 'pending';
        await db.insert(
          'classroom_items',
          itemMap,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        assignmentsCount++;

        // Push due date into Calendar (`academic_events`) idempotently using UUID v5.
        if (dueDate != null) {
          final eventId = _deterministicUuid('event:$localItemId');
          await db.insert(
            'academic_events',
            {
              'id': eventId,
              'user_id': userId,
              'workspace_id': workspaceId,
              'academic_period_id': academicPeriodId,
              'subject_id': subjectId,
              'title': '$title ($courseName)',
              'event_type': 'assignment',
              'start_date': dueDate.toIso8601String(),
              'end_date': dueDate.toIso8601String(),
              'is_all_day': 0,
              'color_hex': '#10B981',
              'notes': cwUrl ?? (desc.isNotEmpty ? desc : null),
              'external_id': localItemId,
              'created_at': now.toIso8601String(),
              'updated_at': now.toIso8601String(),
              'sync_status': 'pending',
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          eventsCount++;
        }
      }

      // 3. CourseWorkMaterials (lecture notes, slides, PDFs posted in Classwork)
      final cwMaterials = await _safeFetch(
        label: '$courseName materials',
        warnings: warnings,
        call: () => _api.listCourseWorkMaterials(
          courseId: courseId,
          accessToken: accessToken,
          onUnauthorizedRetry: refreshToken,
        ),
      );
      for (final m in cwMaterials) {
        final extId = m['id']?.toString();
        if (extId == null || extId.isEmpty) continue;
        final localItemId = _deterministicUuid('mat:$userId:$courseId:$extId');
        final title = m['title']?.toString().trim().isNotEmpty == true
            ? m['title'].toString().trim()
            : 'Course Material';
        final desc = m['description']?.toString() ?? '';
        final extTopicId = m['topicId']?.toString();
        final localTopicId = extTopicId != null ? topicIdMap[extTopicId] : null;
        final matUrl = _nonEmptyOrNull(m['alternateLink']);

        final rawAttachments = ClassroomAttachment.parseApiMaterials(m['materials']);
        final linkedAttachments = await _syncAttachmentsToVault(
          db: db,
          userId: userId,
          workspaceId: workspaceId,
          academicPeriodId: academicPeriodId,
          subjectId: subjectId,
          courseId: courseId,
          courseName: courseName,
          sourceTitle: title,
          attachments: rawAttachments,
          now: now,
        );
        vaultLinksCount += linkedAttachments.newLinks;

        final item = ClassroomItem(
          id: localItemId,
          classroomId: localClassroomId,
          topicId: localTopicId,
          type: ClassroomItemType.material,
          title: title,
          description: desc,
          maxPoints: 0,
          attachments: linkedAttachments.attachments,
          externalId: extId,
          externalUrl: matUrl,
          state: m['state']?.toString() ?? 'PUBLISHED',
          creatorId: m['creatorUserId']?.toString() ?? 'google_classroom',
          createdAt: _parseIso(m['creationTime']) ?? now,
          updatedAt: _parseIso(m['updateTime']) ?? now,
        );
        final matItemMap = item.toMap()
          ..['user_id'] = userId
          ..['sync_status'] = 'pending';
        await db.insert(
          'classroom_items',
          matItemMap,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        materialsCount++;
      }

      // 4. Announcements (Stream)
      final announcements = await _safeFetch(
        label: '$courseName announcements',
        warnings: warnings,
        call: () => _api.listAnnouncements(
          courseId: courseId,
          accessToken: accessToken,
          onUnauthorizedRetry: refreshToken,
        ),
      );
      for (final a in announcements) {
        final extId = a['id']?.toString();
        if (extId == null || extId.isEmpty) continue;
        final localAnnId = _deterministicUuid('ann:$userId:$courseId:$extId');
        final text = a['text']?.toString() ?? '';
        final annUrl = _nonEmptyOrNull(a['alternateLink']);
        final rawAttachments = ClassroomAttachment.parseApiMaterials(a['materials']);
        final linkedAttachments = await _syncAttachmentsToVault(
          db: db,
          userId: userId,
          workspaceId: workspaceId,
          academicPeriodId: academicPeriodId,
          subjectId: subjectId,
          courseId: courseId,
          courseName: courseName,
          sourceTitle: text.length > 60 ? '${text.substring(0, 60)}...' : (text.isEmpty ? 'Announcement' : text),
          attachments: rawAttachments,
          now: now,
        );
        vaultLinksCount += linkedAttachments.newLinks;

        final ann = ClassroomAnnouncement(
          id: localAnnId,
          classroomId: localClassroomId,
          authorId: a['creatorUserId']?.toString() ?? 'google_classroom',
          authorName: 'Instructor',
          authorRole: 'teacher',
          content: text,
          externalId: extId,
          externalUrl: annUrl,
          attachments: linkedAttachments.attachments,
          createdAt: _parseIso(a['creationTime']) ?? now,
        );
        final annMap = ann.toMap()
          ..['user_id'] = userId
          ..['updated_at'] = ann.createdAt.toIso8601String()
          ..['sync_status'] = 'pending';
        await db.insert(
          'classroom_announcements',
          annMap,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        announcementsCount++;
      }

      // 5. My Student Submissions (status + grade + late flag)
      final submissions = await _safeFetch(
        label: '$courseName submissions',
        warnings: warnings,
        call: () => _api.listMySubmissions(
          courseId: courseId,
          accessToken: accessToken,
          onUnauthorizedRetry: refreshToken,
        ),
      );
      for (final s in submissions) {
        final extSubId = s['id']?.toString();
        final extCwId = s['courseWorkId']?.toString();
        if (extSubId == null || extCwId == null) continue;
        final localItemId = itemIdByExternalCwId[extCwId] ??
            _deterministicUuid('cw:$userId:$courseId:$extCwId');

        final rawState = s['state']?.toString() ?? 'NEW';
        final isLate = s['late'] == true;
        final assignedGrade = (s['assignedGrade'] as num?)?.toDouble();
        final status = _mapSubmissionStatus(rawState, assignedGrade, isLate);

        final submission = ClassroomSubmission(
          id: _deterministicUuid('sub:$userId:$courseId:$extSubId'),
          classroomId: localClassroomId,
          itemId: localItemId,
          studentId: userId,
          studentName: await authService.getConnectedDisplayName() ?? googleEmail,
          studentEmail: googleEmail,
          status: status,
          submittedAt: _parseIso(s['updateTime']),
          grade: assignedGrade,
          gradedAt: status == SubmissionStatus.graded ? _parseIso(s['updateTime']) : null,
          externalId: extSubId,
          externalState: rawState,
          late: isLate,
          alternateLink: _nonEmptyOrNull(s['alternateLink']),
        );
        final subMap = submission.toMap()
          ..['user_id'] = userId
          ..['updated_at'] = (_parseIso(s['updateTime']) ?? now).toIso8601String()
          ..['sync_status'] = 'pending';
        await db.insert(
          'classroom_submissions',
          subMap,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        submissionsCount++;
      }
    }

    // 6. Sync all imported Classroom assignments into Study Vault Tasks
    final tasksSynced = await _taskRepo.syncClassroomAssignments(
      userId: userId,
      workspaceId: workspaceId,
      academicPeriodId: academicPeriodId,
    );

    await authService.setLastSyncedAt(now);

    return GoogleClassroomSyncResult(
      coursesSynced: courses.length,
      topicsSynced: topicsCount,
      assignmentsSynced: assignmentsCount,
      materialsSynced: materialsCount,
      announcementsSynced: announcementsCount,
      submissionsSynced: submissionsCount,
      tasksSynced: tasksSynced,
      eventsSynced: eventsCount,
      vaultLinksSynced: vaultLinksCount,
      subjectsCreated: subjectsCreated,
      warnings: warnings,
      syncedAt: now,
    );
  }

  /// Counts local/guest Classroom, Task, Event, Subject, and Classroom-material
  /// rows on this device that belong to another userId (e.g. `'guest'`) and can
  /// be transferred to the currently signed-in Study Vault account.
  Future<int> countTransferableData({required String targetUserId}) async {
    if (targetUserId == 'guest') return 0;
    final db = await _localDb.database;
    int total = 0;
    for (final table in [
      'classrooms',
      'academic_tasks',
      'academic_events',
      'academic_subjects',
    ]) {
      final res = await db.rawQuery(
        'SELECT COUNT(*) as cnt FROM $table WHERE user_id != ? AND deleted_at IS NULL',
        [targetUserId],
      );
      total += (res.first['cnt'] as num?)?.toInt() ?? 0;
    }
    final matRes = await db.rawQuery(
      "SELECT COUNT(*) as cnt FROM materials WHERE user_id != ? AND source = 'Google Classroom' AND deleted_at IS NULL",
      [targetUserId],
    );
    total += (matRes.first['cnt'] as num?)?.toInt() ?? 0;
    return total;
  }

  /// Transfers local/guest (or previous-account) Google Classroom courses, items,
  /// submissions, announcements, tasks, events, subjects, and Classroom materials
  /// to [targetUserId] and resets them for immediate Supabase Cloud Sync.
  Future<int> transferLocalClassroomDataToUser({
    required String targetUserId,
  }) async {
    if (targetUserId.isEmpty || targetUserId == 'guest') return 0;
    final db = await _localDb.database;
    final now = DateTime.now().toIso8601String();
    int moved = 0;

    await db.transaction((txn) async {
      const uniformTables = [
        'classrooms',
        'classroom_topics',
        'classroom_items',
        'classroom_submissions',
        'classroom_announcements',
        'academic_tasks',
        'academic_events',
      ];
      for (final table in uniformTables) {
        moved += await txn.update(
          table,
          {
            'user_id': targetUserId,
            'remote_updated_at': null,
            'sync_status': 'pending',
            'updated_at': now,
          },
          where: 'user_id != ?',
          whereArgs: [targetUserId],
        );
      }

      // Align non-uniform owner columns when owned by guest/old account
      await txn.update(
        'classroom_submissions',
        {'student_id': targetUserId},
        where: 'student_id != ?',
        whereArgs: [targetUserId],
      );
      await txn.update(
        'classrooms',
        {'creator_id': targetUserId},
        where: "creator_id != ? AND creator_id != 'google_classroom'",
        whereArgs: [targetUserId],
      );

      // Transfer Vault subjects & Google Classroom materials
      moved += await txn.update(
        'academic_subjects',
        {
          'user_id': targetUserId,
          'remote_updated_at': null,
          'updated_at': now,
        },
        where: 'user_id != ?',
        whereArgs: [targetUserId],
      );
      moved += await txn.update(
        'materials',
        {
          'user_id': targetUserId,
          'remote_updated_at': null,
          'sync_status': 'pending',
          'updated_at': now,
        },
        where: "user_id != ? AND source = 'Google Classroom'",
        whereArgs: [targetUserId],
      );
    });

    return moved;
  }

  /// Removes previously synced Google Classroom courses (and their linked
  /// assignments/events/link-only materials) while preserving local Study Vault
  /// classrooms, downloaded offline files, and user-created notes.
  Future<void> clearGoogleClassroomCourses({required String userId}) async {
    final db = await _localDb.database;
    await db.transaction((txn) async {
      final gcCourses = await txn.query(
        'classrooms',
        columns: ['id'],
        where: "source = 'google_classroom' AND user_id = ?",
        whereArgs: [userId],
      );
      for (final row in gcCourses) {
        final cid = row['id'] as String;
        final itemRows = await txn.query(
          'classroom_items',
          columns: ['id'],
          where: 'classroom_id = ?',
          whereArgs: [cid],
        );
        for (final item in itemRows) {
          final itemId = item['id'] as String;
          await txn.delete(
            'academic_events',
            where: 'external_id = ?',
            whereArgs: [itemId],
          );
          await txn.delete(
            'academic_tasks',
            where: 'classroom_item_id = ?',
            whereArgs: [itemId],
          );
        }
        await txn.delete('classroom_topics', where: 'classroom_id = ?', whereArgs: [cid]);
        await txn.delete('classroom_items', where: 'classroom_id = ?', whereArgs: [cid]);
        await txn.delete('classroom_submissions', where: 'classroom_id = ?', whereArgs: [cid]);
        await txn.delete('classroom_announcements', where: 'classroom_id = ?', whereArgs: [cid]);
        await txn.delete('classrooms', where: 'id = ?', whereArgs: [cid]);
      }
      // Remove link-only Google Classroom references (keep offline-downloaded PDFs!)
      await txn.delete(
        'materials',
        where: "source = 'Google Classroom' AND (file_path IS NULL OR file_path = '')",
      );
    });
  }

  /// Downloads a Google Drive attachment offline into Study Vault (requesting
  /// incremental `drive.readonly` scope if needed), updates the Vault `materials`
  /// record so PDF viewing works offline, and triggers RAG indexing for AI Study Mode.
  Future<String> downloadAttachmentToVault({
    required ClassroomAttachment attachment,
    required String userId,
    required String classroomId,
    String? itemId,
    String? announcementId,
    String? workspaceId,
    String? academicPeriodId,
    String? subjectId,
  }) async {
    if (!attachment.isDownloadable) {
      throw const GoogleClassroomAuthException(
        'Only Google Drive attachments can be downloaded offline. Use Open Link for external URLs.',
      );
    }

    final driveToken = await authService.getDriveAccessToken(promptIfNeeded: true);
    final result = await _api.downloadDriveFile(
      fileId: attachment.id,
      accessToken: driveToken,
      fallbackTitle: attachment.title,
      onUnauthorizedRetry: (expired) async {
        await authService.clearAccessToken(expired);
        return authService.getDriveAccessToken(promptIfNeeded: true);
      },
    );

    Directory baseDir;
    try {
      baseDir = await getApplicationDocumentsDirectory();
    } catch (_) {
      baseDir = Directory(p.join(Directory.systemTemp.path, 'study_vault_test_docs'));
    }
    final materialsDir = Directory(p.join(baseDir.path, 'study_materials'));
    if (!await materialsDir.exists()) {
      await materialsDir.create(recursive: true);
    }

    final sanitized = result.fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final targetFile = File(p.join(materialsDir.path, 'gc_${attachment.id}_$sanitized'));
    await targetFile.writeAsBytes(result.bytes, flush: true);

    final db = await _localDb.database;
    final now = DateTime.now().toIso8601String();
    final materialId = attachment.localMaterialId ??
        _deterministicUuid('material:${attachment.id}');
    final vaultType = _vaultTypeForMime(result.mimeType, result.extension);

    final existing = await db.query(
      'materials',
      where: 'id = ?',
      whereArgs: [materialId],
      limit: 1,
    );

    final row = <String, dynamic>{
      'id': materialId,
      'user_id': userId,
      'workspace_id': workspaceId,
      'academic_period_id': academicPeriodId,
      'subject_id': subjectId,
      'title': attachment.title,
      'original_file_name': result.fileName,
      'type': vaultType.toDbString(),
      'file_path': targetFile.path,
      'mime_type': result.mimeType,
      'file_size': result.bytes.length,
      'remote_url': attachment.url,
      'source': 'Google Classroom',
      'import_status': 'imported',
      'indexing_status': 'NOT_INDEXED',
      'external_id': attachment.id,
      'updated_at': now,
      'sync_status': 'pending',
    };

    if (existing.isEmpty) {
      row['created_at'] = now;
      await db.insert('materials', row, conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await db.update('materials', row, where: 'id = ?', whereArgs: [materialId]);
    }

    // Back-link the parent Classroom item/announcement attachment with `localMaterialId`
    if (itemId != null) {
      await _patchItemAttachmentMaterialId(db, itemId, attachment.id, materialId);
    }
    if (announcementId != null) {
      await _patchAnnouncementAttachmentMaterialId(db, announcementId, attachment.id, materialId);
    }

    // Kick off RAG indexing in the background so AI Study Assistant can cite it.
    if (onMaterialDownloaded != null) {
      try {
        await onMaterialDownloaded!(materialId);
      } catch (e) {
        debugPrint('[GoogleClassroomSync] AI indexing skipped for $materialId: $e');
      }
    }

    return materialId;
  }

  Future<void> _patchItemAttachmentMaterialId(
    Database db,
    String itemId,
    String attachmentId,
    String materialId,
  ) async {
    final rows = await db.query(
      'classroom_items',
      columns: ['attachments_json'],
      where: 'id = ?',
      whereArgs: [itemId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final list = ClassroomAttachment.decodeList(rows.first['attachments_json'])
        .map((a) => a.id == attachmentId ? a.copyWith(localMaterialId: materialId) : a)
        .toList();
    await db.update(
      'classroom_items',
      {'attachments_json': ClassroomAttachment.encodeList(list)},
      where: 'id = ?',
      whereArgs: [itemId],
    );
  }

  Future<void> _patchAnnouncementAttachmentMaterialId(
    Database db,
    String announcementId,
    String attachmentId,
    String materialId,
  ) async {
    final rows = await db.query(
      'classroom_announcements',
      columns: ['attachments_json'],
      where: 'id = ?',
      whereArgs: [announcementId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final list = ClassroomAttachment.decodeList(rows.first['attachments_json'])
        .map((a) => a.id == attachmentId ? a.copyWith(localMaterialId: materialId) : a)
        .toList();
    await db.update(
      'classroom_announcements',
      {'attachments_json': ClassroomAttachment.encodeList(list)},
      where: 'id = ?',
      whereArgs: [announcementId],
    );
  }

  Future<({List<ClassroomAttachment> attachments, int newLinks})> _syncAttachmentsToVault({
    required Database db,
    required String userId,
    required String? workspaceId,
    required String? academicPeriodId,
    required String? subjectId,
    required String courseId,
    required String courseName,
    required String sourceTitle,
    required List<ClassroomAttachment> attachments,
    required DateTime now,
  }) async {
    if (attachments.isEmpty) {
      return (attachments: attachments, newLinks: 0);
    }

    int newLinks = 0;
    final updated = <ClassroomAttachment>[];

    for (final att in attachments) {
      if (att.url.isEmpty) {
        updated.add(att);
        continue;
      }
      final key = att.isDriveFile && att.id.isNotEmpty
          ? att.id
          : '$courseId:${att.url}';
      final materialId = _deterministicUuid('material:$key');

      final existing = await db.query(
        'materials',
        columns: ['id', 'file_path'],
        where: 'id = ?',
        whereArgs: [materialId],
        limit: 1,
      );

      if (existing.isEmpty) {
        await db.insert('materials', {
          'id': materialId,
          'user_id': userId,
          'workspace_id': workspaceId,
          'academic_period_id': academicPeriodId,
          'subject_id': subjectId,
          'title': att.title,
          'description': 'From Google Classroom • $courseName ($sourceTitle)',
          'type': VaultMaterialType.link.toDbString(),
          'remote_url': att.url,
          'source': 'Google Classroom',
          'import_status': 'imported',
          'indexing_status': 'NOT_INDEXED',
          'external_id': att.id.isNotEmpty ? att.id : null,
          'created_at': now.toIso8601String(),
          'updated_at': now.toIso8601String(),
          'sync_status': 'pending',
        });
        newLinks++;
      }

      updated.add(att.copyWith(localMaterialId: materialId));
    }

    return (attachments: updated, newLinks: newLinks);
  }

  Future<({String? subjectId, bool created})> _findOrCreateSubject({
    required Database db,
    required String userId,
    required String? workspaceId,
    required String? academicPeriodId,
    required String courseId,
    required String courseName,
    required String? section,
    required String? room,
    required bool autoCreate,
  }) async {
    final normalizedName = courseName.trim().toLowerCase();
    final existing = await db.query(
      'academic_subjects',
      columns: ['id', 'name'],
      where: 'user_id = ? AND deleted_at IS NULL',
      whereArgs: [userId],
    );

    for (final row in existing) {
      final name = (row['name'] as String?)?.trim().toLowerCase() ?? '';
      if (name == normalizedName ||
          (name.isNotEmpty && normalizedName.contains(name)) ||
          (name.isNotEmpty && name.contains(normalizedName))) {
        return (subjectId: row['id'] as String, created: false);
      }
    }

    if (!autoCreate) return (subjectId: null, created: false);

    final now = DateTime.now().toIso8601String();
    final newId = _deterministicUuid('subject:$userId:$courseId');
    await db.insert(
      'academic_subjects',
      {
        'id': newId,
        'academic_period_id': academicPeriodId,
        'user_id': userId,
        'name': courseName,
        'description': section,
        'room': room,
        'order_index': existing.length,
        'is_archived': 0,
        'color_hex': '#10B981',
        'created_at': now,
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    return (subjectId: newId, created: true);
  }

  Future<List<Map<String, dynamic>>> _safeFetch({
    required String label,
    required List<String> warnings,
    required Future<List<Map<String, dynamic>>> Function() call,
  }) async {
    try {
      return await call();
    } on GoogleClassroomApiException catch (e) {
      if (e.isForbidden || e.isNotFound) {
        warnings.add('$label restricted (${e.statusCode})');
        return const [];
      }
      rethrow;
    }
  }

  static SubmissionStatus _mapSubmissionStatus(
    String rawState,
    double? grade,
    bool isLate,
  ) {
    switch (rawState.toUpperCase()) {
      case 'RETURNED':
        return grade != null ? SubmissionStatus.graded : SubmissionStatus.turnedIn;
      case 'TURNED_IN':
        return SubmissionStatus.turnedIn;
      default:
        return isLate ? SubmissionStatus.missing : SubmissionStatus.assigned;
    }
  }

  static VaultMaterialType _vaultTypeForMime(String mimeType, String ext) {
    final m = mimeType.toLowerCase();
    final e = ext.toLowerCase();
    if (m.contains('pdf') || e == 'pdf') return VaultMaterialType.pdf;
    if (m.startsWith('image/') || ['png', 'jpg', 'jpeg', 'webp'].contains(e)) {
      return VaultMaterialType.image;
    }
    if (m.startsWith('text/') || e == 'md' || e == 'txt') {
      return VaultMaterialType.note;
    }
    return VaultMaterialType.document;
  }

  static String? _nonEmptyOrNull(dynamic raw) {
    final s = raw?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  static DateTime? _parseIso(dynamic raw) {
    if (raw == null) return null;
    return DateTime.tryParse(raw.toString());
  }
}
