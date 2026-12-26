import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/embedding_service.dart';
import 'package:study_vault/core/ai/hybrid_retriever.dart';
import 'package:study_vault/core/ai/retriever.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/core/design/widgets/add_material_sheet.dart';
import 'package:study_vault/features/ai/ai_screen.dart';
import 'package:study_vault/features/ai/data/repositories/ai_conversation_repository.dart';
import 'package:study_vault/features/auth/domain/entities/auth_user.dart';
import 'package:study_vault/features/auth/domain/repositories/auth_repository.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:study_vault/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:study_vault/features/profile/account_settings_screen.dart';
import 'package:study_vault/features/profile/ai_settings_screen.dart';
import 'package:study_vault/features/profile/profile_screen.dart';
import 'package:study_vault/features/study/presentation/screens/study_tools_screen.dart';
import 'package:study_vault/features/vault/domain/models/models.dart';
import 'package:study_vault/features/vault/presentation/screens/vault_screen.dart';
import 'package:study_vault/features/vault/presentation/widgets/material_list_row.dart';

class _QaAuthRepo implements AuthRepository {
  AuthUser? _user = AuthUser(
    id: 'qa_student_1',
    email: 'qa@studyvault.edu',
    fullName: 'QA Scholar',
  );

  @override
  AuthUser? getCurrentUser() => _user;
  @override
  Future<void> signIn({required String email, required String password}) async {}
  @override
  Future<void> signUp({required String email, required String password, required String fullName}) async {}
  @override
  Future<void> signOut() async { _user = null; }
  @override
  Future<void> resetPassword({required String email}) async {}
  @override
  Future<void> signInWithGoogle({String? redirectTo}) async {}
  @override
  Future<void> exchangeCodeOrUrl(String urlOrCode) async {}
}

class _ZeroVectorEmbeddingService implements EmbeddingService {
  @override
  int get dimension => 3;

  @override
  double calculateCosineSimilarity(List<double> a, List<double> b) => 0.0;

  @override
  Future<List<double>> embed(AiEmbeddingInput input) async => [0.0, 0.0, 0.0];

  @override
  Future<List<double>> generateEmbedding(String text, {AiEmbeddingTaskType taskType = AiEmbeddingTaskType.retrievalDocument}) async =>
      [0.0, 0.0, 0.0];

  @override
  Future<List<List<double>>> generateEmbeddings(List<String> texts, {AiEmbeddingTaskType taskType = AiEmbeddingTaskType.retrievalDocument}) async =>
      texts.map((_) => [0.0, 0.0, 0.0]).toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalDbService localDb;
  late Directory tempDir;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'current_user_id': 'qa_student_1'});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('study_vault_qa_suite_');
    localDb = LocalDbService.instance;
    localDb.setCustomPathForTesting('${tempDir.path}/qa_suite.db');
    await localDb.database;
  });

  tearDownAll(() async {
    await localDb.closeForTesting();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('Bottom Navigation & Create Sheet QA', () {
    testWidgets('5-slot bottom nav is exact HOME | PLANNER | + | CALENDAR | TASKS with centered +', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      int tappedIndex = -1;
      bool addTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            bottomNavigationBar: AppBottomNavigation(
              items: AppNavigationItem.primaryMobileItems,
              currentIndex: 0,
              onTap: (i) => tappedIndex = i,
              onAddTap: () => addTapped = true,
            ),
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final homeDx = tester.getCenter(find.text('Home')).dx;
      final plannerDx = tester.getCenter(find.text('Planner')).dx;
      final plusDx = tester.getCenter(find.byIcon(Icons.add_rounded)).dx;
      final calendarDx = tester.getCenter(find.text('Calendar')).dx;
      final tasksDx = tester.getCenter(find.text('Tasks')).dx;

      expect(homeDx, lessThan(plannerDx));
      expect(plannerDx, lessThan(plusDx));
      expect(plusDx, closeTo(200.0, 2.0));
      expect(plusDx, lessThan(calendarDx));
      expect(calendarDx, lessThan(tasksDx));

      await tester.tap(find.text('Planner'));
      expect(tappedIndex, 1);
      await tester.tap(find.byIcon(Icons.add_rounded));
      expect(addTapped, isTrue);
      await tester.tap(find.text('Calendar'));
      expect(tappedIndex, 3);
      await tester.tap(find.text('Tasks'));
      expect(tappedIndex, 4);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AddMaterialSheet shows all 6 core actions and expands Import Material options', (tester) async {
      tester.view.physicalSize = const Size(360, 772);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(_QaAuthRepo())],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(body: AddMaterialSheet()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('New Note'), findsOneWidget);
      expect(find.text('New Folder'), findsOneWidget);
      expect(find.text('Import Material'), findsOneWidget);
      expect(find.text('Scan Document'), findsOneWidget);
      expect(find.text('Create Quiz'), findsOneWidget);
      expect(find.text('Create Flashcards'), findsOneWidget);

      await tester.tap(find.text('Import Material'));
      await tester.pumpAndSettle();

      expect(find.text('PDF Document'), findsOneWidget);
      expect(find.text('Office Documents & Slides'), findsOneWidget);
      expect(find.text('Photos & Diagrams'), findsOneWidget);
      expect(find.text('Web Link / URL'), findsOneWidget);
      expect(find.text('Record Lecture Audio'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('RAG Selected Document & Multi-Document Retrieval QA', () {
    test('Generic prompts retrieve content from selected materials, multi-docs, notes, and subject names', () async {
      final db = await localDb.database;
      await db.delete('document_chunks');
      await db.delete('materials');
      await db.delete('academic_subjects');

      final now = DateTime.now().toIso8601String();
      await db.insert('academic_subjects', {
        'id': 'subj_os_uuid',
        'user_id': 'qa_student_1',
        'name': 'Operating Systems',
        'code': 'CS301',
        'created_at': now,
        'updated_at': now,
      });
      await db.insert('materials', {
        'id': 'mat_1',
        'user_id': 'qa_student_1',
        'subject_id': 'subj_os_uuid',
        'title': 'CPU Scheduling.pdf',
        'type': 'pdf',
        'is_archived': 0,
        'created_at': now,
        'updated_at': now,
      });
      await db.insert('document_chunks', {
        'id': 'c_1',
        'material_id': 'mat_1',
        'user_id': 'qa_student_1',
        'subject_id': 'subj_os_uuid',
        'page_number': 2,
        'chunk_index': 0,
        'text': 'Shortest Job First minimizes average waiting time for ready processes.',
        'token_count': 12,
        'embedding': jsonEncode([0.0, 0.0, 0.0]),
        'created_at': now,
        'updated_at': now,
      });
      await db.insert('materials', {
        'id': 'mat_2',
        'user_id': 'qa_student_1',
        'subject_id': 'subj_os_uuid',
        'title': 'Virtual Memory.pdf',
        'type': 'pdf',
        'is_archived': 0,
        'created_at': now,
        'updated_at': now,
      });
      await db.insert('document_chunks', {
        'id': 'c_2',
        'material_id': 'mat_2',
        'user_id': 'qa_student_1',
        'subject_id': 'subj_os_uuid',
        'page_number': 5,
        'chunk_index': 0,
        'text': 'Demand paging loads pages into physical frames only on page faults.',
        'token_count': 12,
        'embedding': jsonEncode([0.0, 0.0, 0.0]),
        'created_at': now,
        'updated_at': now,
      });
      await db.insert('materials', {
        'id': 'mat_note_only',
        'user_id': 'qa_student_1',
        'title': 'Eigenvalues Quick Sheet',
        'type': 'note',
        'content': 'A characteristic polynomial det(A - lambda I) = 0 yields eigenvalues.',
        'is_archived': 0,
        'created_at': now,
        'updated_at': now,
      });

      final retriever = HybridRetriever(
        embeddingService: _ZeroVectorEmbeddingService(),
        localDb: localDb,
      );

      // 1. Generic "Summarize" with single explicit material returns chunks
      final singleRes = await retriever.retrieve(RetrievalQuery(
        queryText: 'Summarize this chapter',
        userId: 'qa_student_1',
        materialIds: ['mat_1'],
      ));
      expect(singleRes, isNotEmpty);
      expect(singleRes.first.materialId, equals('mat_1'));
      expect(singleRes.first.text, contains('Shortest Job First'));

      // 2. "Compare" with multiple selected materials returns chunks from BOTH
      final compareRes = await retriever.retrieve(RetrievalQuery(
        queryText: 'Compare these documents',
        userId: 'qa_student_1',
        materialIds: ['mat_1', 'mat_2'],
      ));
      expect(compareRes.any((c) => c.materialId == 'mat_1'), isTrue);
      expect(compareRes.any((c) => c.materialId == 'mat_2'), isTrue);

      // 3. Unchunked Note with explicit materialId falls back to note content
      final noteRes = await retriever.retrieve(RetrievalQuery(
        queryText: 'Explain simply',
        userId: 'qa_student_1',
        materialId: 'mat_note_only',
      ));
      expect(noteRes, isNotEmpty);
      expect(noteRes.first.text, contains('characteristic polynomial'));

      // 4. Passing human Subject Name resolves matching subject_id UUID
      final subjectNameRes = await retriever.retrieve(RetrievalQuery(
        queryText: 'Explain simply',
        userId: 'qa_student_1',
        subjectId: 'Operating Systems',
      ));
      expect(subjectNameRes, isNotEmpty);
    });
  });

  group('Compact MaterialListRow & Responsive Viewport Audit', () {
    testWidgets('MaterialListRow renders cleanly on 320px width in Dark and Light mode', (tester) async {
      final now = DateTime.now();
      final item = MaterialItem(
        id: 'row_1',
        userId: 'qa_student_1',
        title: 'Extremely Long Computer Networks Chapter 4 Congestion Control Lecture Notes.pdf',
        type: VaultMaterialType.pdf,
        fileSize: 2457600,
        indexingStatus: 'INDEXED',
        isFavorite: true,
        createdAt: now,
        updatedAt: now,
      );

      for (final theme in [AppTheme.darkTheme, AppTheme.lightTheme]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: SizedBox(
                width: 320,
                child: MaterialListRow(
                  material: item,
                  onTap: () {},
                  onToggleFavorite: () {},
                  onMorePressed: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('AI'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    final viewports = <String, Size>{
      'small_phone_320': const Size(320, 640),
      'phone_360': const Size(360, 772),
      'phone_430': const Size(430, 932),
      'landscape_phone': const Size(844, 390),
      'desktop_1280': const Size(1280, 800),
    };

    for (final entry in viewports.entries) {
      testWidgets('Critical screens have zero layout overflow on ${entry.key}', (tester) async {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final convRepo = AiConversationRepository(localDb: localDb);
        final screens = <Widget>[
          const DashboardScreen(),
          const VaultScreen(),
          const AIScreen(),
          const StudyToolsScreen(),
          const ProfileScreen(),
          const AccountSettingsScreen(),
          const AiSettingsScreen(),
        ];

        for (final screen in screens) {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authRepositoryProvider.overrideWithValue(_QaAuthRepo()),
                aiConversationRepositoryProvider.overrideWithValue(convRepo),
              ],
              child: MaterialApp(
                theme: entry.key == 'phone_360' ? AppTheme.lightTheme : AppTheme.darkTheme,
                home: Scaffold(body: screen),
              ),
            ),
          );
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          expect(
            tester.takeException(),
            isNull,
            reason: 'Expected zero overflow/layout exceptions on ${entry.key} for ${screen.runtimeType}',
          );
        }
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
        await tester.pump();
      });
    }
  });
}
