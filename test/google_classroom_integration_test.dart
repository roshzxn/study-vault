import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:study_vault/core/config/google_classroom_config.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/features/classroom/data/services/google_classroom_api_client.dart';
import 'package:study_vault/features/classroom/data/services/google_classroom_auth_service.dart';
import 'package:study_vault/features/classroom/data/services/google_classroom_sync_service.dart';
import 'package:study_vault/features/classroom/domain/models/models.dart';
import 'package:study_vault/features/classroom/presentation/widgets/google_classroom_sheet.dart';
import 'package:study_vault/features/tasks/data/repositories/task_repository.dart';

class _FakeGoogleClassroomAuthService extends GoogleClassroomAuthService {
  _FakeGoogleClassroomAuthService();

  final String email = 'student@college.edu';
  final String name = 'Arun Student';
  String token = 'token-v1';
  bool driveGranted = false;
  DateTime? lastSynced;
  int clearCalls = 0;

  @override
  Future<String?> getConnectedEmail() async => email;

  @override
  Future<String?> getConnectedDisplayName() async => name;

  @override
  Future<DateTime?> getLastSyncedAt() async => lastSynced;

  @override
  Future<void> setLastSyncedAt(DateTime dt) async {
    lastSynced = dt;
  }

  @override
  Future<bool> hasDriveAccess() async => driveGranted;

  @override
  Future<String> getClassroomAccessToken({bool promptIfNeeded = false}) async =>
      token;

  @override
  Future<String> getDriveAccessToken({bool promptIfNeeded = true}) async {
    driveGranted = true;
    return token;
  }

  @override
  Future<void> clearAccessToken(String accessToken) async {
    clearCalls++;
    token = 'token-v2';
  }
}

final _uuidRegex = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('ClassroomAttachment parsing', () {
    test('parses Drive files, YouTube videos, web links, and Google Forms', () {
      final parsed = ClassroomAttachment.parseApiMaterials([
        {
          'driveFile': {
            'driveFile': {
              'id': 'drv_123',
              'title': 'Unit 1 Notes.pdf',
              'alternateLink': 'https://drive.google.com/file/d/drv_123/view',
              'thumbnailUrl': 'https://example.com/thumb.png',
            },
            'shareMode': 'VIEW',
          },
        },
        {
          'youtubeVideo': {
            'id': 'yt_456',
            'title': 'OS Scheduling Lecture',
            'alternateLink': 'https://www.youtube.com/watch?v=yt_456',
          },
        },
        {
          'link': {
            'url': 'https://cs.example.edu/syllabus',
            'title': 'Syllabus Page',
          },
        },
        {
          'form': {
            'formUrl': 'https://docs.google.com/forms/d/abc/viewform',
            'title': 'Weekly Quiz',
          },
        },
        {'invalid': true},
      ]);

      expect(parsed.length, 4);
      expect(parsed[0].kind, ClassroomAttachmentKind.driveFile);
      expect(parsed[0].id, 'drv_123');
      expect(parsed[0].isDownloadable, isTrue);
      expect(parsed[1].kind, ClassroomAttachmentKind.youtubeVideo);
      expect(parsed[1].isDownloadable, isFalse);
      expect(parsed[2].kind, ClassroomAttachmentKind.link);
      expect(parsed[3].kind, ClassroomAttachmentKind.form);
    });
  });

  group('GoogleClassroomApiClient', () {
    test('paginates courses and parses dueDate with and without dueTime', () async {
      var callCount = 0;
      final mockClient = MockClient((req) async {
        callCount++;
        expect(req.headers['Authorization'], 'Bearer valid-token');
        if (callCount == 1) {
          return http.Response(
            jsonEncode({
              'courses': [
                {'id': 'c1', 'name': 'Operating Systems'},
              ],
              'nextPageToken': 'page2',
            }),
            200,
          );
        }
        expect(req.url.queryParameters['pageToken'], 'page2');
        return http.Response(
          jsonEncode({
            'courses': [
              {'id': 'c2', 'name': 'Computer Networks'},
            ],
          }),
          200,
        );
      });

      final api = GoogleClassroomApiClient(httpClient: mockClient);
      final courses = await api.listCourses(accessToken: 'valid-token');
      expect(courses.length, 2);
      expect(courses.map((c) => c['id']), ['c1', 'c2']);

      final dateWithTime = GoogleClassroomApiClient.parseDueDate(
        {'year': 2026, 'month': 12, 'day': 30},
        {'hours': 18, 'minutes': 30},
      );
      expect(dateWithTime, isNotNull);
      expect(dateWithTime!.toUtc().hour, 18);
      expect(dateWithTime.toUtc().minute, 30);

      final dateOnly = GoogleClassroomApiClient.parseDueDate(
        {'year': 2026, 'month': 12, 'day': 31},
        null,
      );
      expect(dateOnly, DateTime(2026, 12, 31, 23, 59));
    });

    test('exports Google Docs as PDF and retries once on HTTP 401', () async {
      final seenPaths = <String>[];
      var refreshed = false;
      final mockClient = MockClient((req) async {
        seenPaths.add(req.url.toString());
        if (req.headers['Authorization'] == 'Bearer expired') {
          return http.Response(
            jsonEncode({
              'error': {'message': 'Invalid Credentials'},
            }),
            401,
          );
        }
        if (!req.url.path.endsWith('/export')) {
          return http.Response(
            jsonEncode({
              'id': 'doc1',
              'name': 'Lab Manual',
              'mimeType': 'application/vnd.google-apps.document',
            }),
            200,
          );
        }
        return http.Response.bytes([0x25, 0x50, 0x44, 0x46], 200);
      });

      final api = GoogleClassroomApiClient(httpClient: mockClient);
      final result = await api.downloadDriveFile(
        fileId: 'doc1',
        accessToken: 'expired',
        onUnauthorizedRetry: (_) async {
          refreshed = true;
          return 'fresh';
        },
      );

      expect(refreshed, isTrue);
      expect(result.fileName, 'Lab Manual.pdf');
      expect(result.mimeType, 'application/pdf');
      expect(result.bytes, [0x25, 0x50, 0x44, 0x46]);
      expect(seenPaths.any((u) => u.contains('/export?mimeType=application%2Fpdf')), isTrue);
    });
  });

  group('GoogleClassroomSyncService end-to-end', () {
    late Directory tempDir;
    late String dbPath;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempDir = await Directory.systemTemp.createTemp('gc_sync_test_');
      dbPath = p.join(tempDir.path, 'test_gc.db');
      LocalDbService.instance.setCustomPathForTesting(dbPath);
      await LocalDbService.instance.database;
    });

    tearDown(() async {
      await LocalDbService.instance.closeForTesting();
      LocalDbService.instance.setCustomPathForTesting(null);
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('syncs courses, items, submissions, tasks, events, subjects & links idempotently and handles 403 gracefully', () async {
      final mockHttp = MockClient((req) async {
        final path = req.url.path;
        if (path == '/v1/courses') {
          return http.Response(
            jsonEncode({
              'courses': [
                {
                  'id': '101',
                  'name': 'Distributed Systems',
                  'section': 'Sec A',
                  'room': 'CS-302',
                  'enrollmentCode': 'abc123',
                  'alternateLink': 'https://classroom.google.com/c/101',
                },
              ],
            }),
            200,
          );
        }
        if (path == '/v1/courses/101/topics') {
          return http.Response(
            jsonEncode({
              'topic': [
                {'topicId': 't1', 'name': 'Unit 1: Consensus'},
              ],
            }),
            200,
          );
        }
        if (path == '/v1/courses/101/courseWork') {
          return http.Response(
            jsonEncode({
              'courseWork': [
                {
                  'id': 'cw1',
                  'title': 'Raft Paper Summary',
                  'description': 'Write 2 pages on Raft leader election.',
                  'workType': 'ASSIGNMENT',
                  'topicId': 't1',
                  'maxPoints': 50,
                  'dueDate': {'year': 2027, 'month': 1, 'day': 15},
                  'dueTime': {'hours': 17, 'minutes': 0},
                  'alternateLink': 'https://classroom.google.com/c/101/a/cw1',
                  'materials': [
                    {
                      'driveFile': {
                        'driveFile': {
                          'id': 'drv_raft',
                          'title': 'Raft Paper.pdf',
                          'alternateLink': 'https://drive.google.com/file/d/drv_raft/view',
                        },
                      },
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }
        if (path == '/v1/courses/101/courseWorkMaterials') {
          return http.Response(
            jsonEncode({
              'courseWorkMaterial': [
                {
                  'id': 'm1',
                  'title': 'Lecture Slides 1',
                  'topicId': 't1',
                  'materials': [
                    {
                      'link': {
                        'url': 'https://example.edu/slides1',
                        'title': 'Slides PDF',
                      },
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }
        if (path == '/v1/courses/101/announcements') {
          // Simulate Workspace admin blocking announcements
          return http.Response(
            jsonEncode({'error': {'message': 'Permission denied'}}),
            403,
          );
        }
        if (path == '/v1/courses/101/courseWork/-/studentSubmissions') {
          return http.Response(
            jsonEncode({
              'studentSubmissions': [
                {
                  'id': 'sub1',
                  'courseWorkId': 'cw1',
                  'state': 'TURNED_IN',
                  'late': false,
                  'alternateLink': 'https://classroom.google.com/c/101/a/cw1/sub',
                },
              ],
            }),
            200,
          );
        }
        if (path == '/drive/v3/files/drv_raft') {
          if (req.url.queryParameters['alt'] == 'media') {
            return http.Response.bytes([1, 2, 3, 4], 200);
          }
          return http.Response(
            jsonEncode({
              'id': 'drv_raft',
              'name': 'Raft Paper.pdf',
              'mimeType': 'application/pdf',
              'size': '4',
            }),
            200,
          );
        }
        return http.Response('Not Found: ${req.url}', 404);
      });

      final indexedIds = <String>[];
      final fakeAuth = _FakeGoogleClassroomAuthService();
      final sync = GoogleClassroomSyncService(
        authService: fakeAuth,
        apiClient: GoogleClassroomApiClient(httpClient: mockHttp),
        onMaterialDownloaded: (id) async => indexedIds.add(id),
      );

      final first = await sync.syncAll(
        userId: 'user-1',
        workspaceId: 'ws-1',
        academicPeriodId: 'p-1',
      );
      expect(first.coursesSynced, 1);
      expect(first.topicsSynced, 1);
      expect(first.assignmentsSynced, 1);
      expect(first.materialsSynced, 1);
      expect(first.submissionsSynced, 1);
      expect(first.tasksSynced, 1);
      expect(first.eventsSynced, 1);
      expect(first.vaultLinksSynced, 2);
      expect(first.subjectsCreated, 1);
      expect(first.warnings.length, 1);
      expect(first.warnings.first, contains('announcements'));

      // Verify Supabase-compatible UUID v5 IDs on ALL synced tables
      final db = await LocalDbService.instance.database;
      for (final tbl in [
        'classrooms',
        'classroom_topics',
        'classroom_items',
        'classroom_submissions',
        'academic_subjects',
        'materials',
        'academic_events',
      ]) {
        final rows = await db.query(tbl, where: 'user_id = ?', whereArgs: ['user-1']);
        expect(rows, isNotEmpty, reason: '$tbl should have synced rows');
        for (final r in rows) {
          expect(
            _uuidRegex.hasMatch(r['id'] as String),
            isTrue,
            reason: '$tbl.id=${r['id']} must be a valid UUID',
          );
        }
      }
      final subjects = await db.query('academic_subjects', where: 'user_id = ?', whereArgs: ['user-1']);
      expect(subjects.length, 1);

      final materials = await db.query('materials', where: 'user_id = ?', whereArgs: ['user-1']);
      expect(materials.length, 2);
      for (final m in materials) {
        expect(m['subject_id'], subjects.first['id']);
      }

      final events = await db.query('academic_events', where: 'user_id = ?', whereArgs: ['user-1']);
      expect(events.length, 1);

      // Verify TaskRepository marked turnedIn submission as completed & used UUID v5
      final tasks = await TaskRepository().fetchTasks(userId: 'user-1');
      expect(tasks.length, 1);
      expect(_uuidRegex.hasMatch(tasks.first.id), isTrue);
      expect(tasks.first.title, 'Raft Paper Summary');
      expect(tasks.first.isCompleted, isTrue);
      expect(tasks.first.subjectId, subjects.first['id']);

      // Re-run sync to prove full idempotency (zero duplicates!)
      final second = await sync.syncAll(
        userId: 'user-1',
        workspaceId: 'ws-1',
        academicPeriodId: 'p-1',
      );
      expect(second.subjectsCreated, 0);
      expect(second.vaultLinksSynced, 0);
      expect((await db.query('academic_subjects')).length, 1);
      expect((await db.query('materials')).length, 2);
      expect((await db.query('academic_events')).length, 1);
      expect((await db.query('academic_tasks')).length, 1);

      // Test on-demand offline Drive download + AI indexing callback
      final itemRows = await db.query('classroom_items', where: 'external_id = ?', whereArgs: ['cw1']);
      final item = ClassroomItem.fromMap(itemRows.first);
      final downloadedMatId = await sync.downloadAttachmentToVault(
        attachment: item.attachments.first,
        userId: 'user-1',
        classroomId: item.classroomId,
        itemId: item.id,
        workspaceId: 'ws-1',
        academicPeriodId: 'p-1',
        subjectId: subjects.first['id'] as String,
      );
      expect(downloadedMatId, item.attachments.first.localMaterialId);
      expect(indexedIds, [downloadedMatId]);
      expect(fakeAuth.driveGranted, isTrue);

      final updatedMat = (await db.query('materials', where: 'id = ?', whereArgs: [downloadedMatId])).first;
      expect(updatedMat['type'], 'PDF');
      expect(updatedMat['file_path'], isNotNull);
      expect(await File(updatedMat['file_path'] as String).exists(), isTrue);

      // Test Transfer: guest/user-1 -> signed-in Supabase account user-2
      final transferable = await sync.countTransferableData(targetUserId: 'user-2');
      expect(transferable, greaterThanOrEqualTo(5));
      final moved = await sync.transferLocalClassroomDataToUser(targetUserId: 'user-2');
      expect(moved, greaterThanOrEqualTo(8));
      expect(await sync.countTransferableData(targetUserId: 'user-2'), 0);
      final movedTasks = await db.query('academic_tasks', where: 'user_id = ?', whereArgs: ['user-2']);
      expect(movedTasks.length, 1);
      expect(movedTasks.first['sync_status'], 'pending');

      // Test Replace & Switch: removes Google Classroom courses & link-only materials, keeps downloaded PDF!
      await db.insert('classrooms', {
        'id': 'local-keep-1',
        'user_id': 'user-2',
        'name': 'Local Study Group',
        'code': 'SV-KEEP',
        'creator_id': 'user-2',
        'creator_name': 'Me',
        'source': 'local',
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });
      await sync.clearGoogleClassroomCourses(userId: 'user-2');
      final remainingClasses = await db.query('classrooms', where: 'user_id = ?', whereArgs: ['user-2']);
      expect(remainingClasses.map((c) => c['id']), ['local-keep-1']);
      final remainingMats = await db.query('materials', where: 'user_id = ?', whereArgs: ['user-2']);
      expect(remainingMats.length, 1);
      expect(remainingMats.first['id'], downloadedMatId);
    });
  });

  group('GoogleClassroomSheet widget', () {
    testWidgets('renders disconnected state and saves Web Client ID', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: GoogleClassroomSheet(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Google Classroom Sync'), findsOneWidget);
      expect(find.text('Setup Pending'), findsOneWidget);
      expect(find.text('Set Up Now'), findsOneWidget);
      await tester.ensureVisible(find.text('Setup Guide & Web Client ID'));
      await tester.tap(find.text('Setup Guide & Web Client ID'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(
        find.byType(TextField),
        '123456-test.apps.googleusercontent.com',
      );
      await tester.ensureVisible(find.text('Save Client ID'));
      await tester.tap(find.text('Save Client ID'));
      await tester.pumpAndSettle();

      expect(find.text('Google Web Client ID saved.'), findsOneWidget);
      expect(find.text('Ready'), findsOneWidget);
      expect(find.text('Connect Google Classroom'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString('gc_web_client_id'),
        '123456-test.apps.googleusercontent.com',
      );
    });

    test('public builds disable restricted drive.readonly scope by default', () async {
      expect(GoogleClassroomConfig.enableDriveDownload, isFalse);
      final auth = GoogleClassroomAuthService();
      await expectLater(
        () => auth.getDriveAccessToken(promptIfNeeded: true),
        throwsA(
          isA<GoogleClassroomAuthException>().having(
            (e) => e.code,
            'code',
            'drive_download_disabled',
          ),
        ),
      );
    });
  });
}
