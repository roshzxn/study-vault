import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/ai_orchestrator.dart';
import 'package:study_vault/core/ai/llm_service.dart';
import 'package:study_vault/core/ai/retriever.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/core/providers/ai_providers.dart';
import 'package:study_vault/features/flashcards/presentation/screens/flashcard_screen.dart';
import 'package:study_vault/features/quiz/presentation/screens/quiz_player_screen.dart';
import 'package:study_vault/features/study/presentation/screens/study_planner_screen.dart';
import 'package:study_vault/features/study/presentation/screens/study_tools_screen.dart';
import 'package:study_vault/features/vault/presentation/providers/vault_provider.dart';

class _SpyOrchestrator extends AiOrchestrator {
  bool quizCalled = false;
  bool flashcardsCalled = false;
  String? capturedMaterialId;
  List<String>? capturedMaterialIds;

  _SpyOrchestrator() : super(_NoopLlm(), _NoopRetriever());

  @override
  Future<QuizSet> generateQuiz(
    String topic, {
    String? materialId,
    List<String>? materialIds,
    String? subjectId,
    int count = 5,
    String difficulty = 'medium',
    bool isStrictGrounded = true,
  }) async {
    quizCalled = true;
    capturedMaterialId = materialId;
    capturedMaterialIds = materialIds;
    return QuizSet(
      id: 'q1',
      topic: topic,
      title: 'Quiz: $topic',
      sources: ['Distributed_Systems.pdf (p. 7)'],
      questions: [
        const QuizQuestion(
          question: 'Which property ensures Raft leader completeness?',
          options: [
            'Election restriction checks log up-to-date',
            'Random network drops',
            'Unbounded clock drift',
            'Single node storage',
          ],
          correctIndex: 0,
          explanation: 'Raft ensures candidates contain all committed entries.',
          sources: ['Distributed_Systems.pdf (p. 7)'],
        ),
      ],
    );
  }

  @override
  Future<List<FlashcardItem>> generateFlashcards(
    String topic, {
    String? materialId,
    List<String>? materialIds,
    int count = 5,
    String difficulty = 'medium',
    bool isStrictGrounded = true,
  }) async {
    flashcardsCalled = true;
    capturedMaterialId = materialId;
    capturedMaterialIds = materialIds;
    return [
      FlashcardItem(
        front: 'What is a Raft term?',
        back: 'A logical clock epoch divided into elections and normal operation.',
        topic: topic,
        sourceReference: 'Distributed_Systems.pdf (p. 4)',
      ),
    ];
  }
}

class _NoopLlm implements LlmService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoopRetriever implements Retriever {
  @override
  Future<List<RetrievedChunk>> retrieve(RetrievalQuery query) async => [];
}

class _FakeVaultNotifier extends StateNotifier<VaultState>
    implements VaultNotifier {
  _FakeVaultNotifier(super.state);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    LocalDbService.instance.setCustomPathForTesting(inMemoryDatabasePath);
    await LocalDbService.instance.database;
  });

  tearDownAll(() async {
    await LocalDbService.instance.closeForTesting();
  });

  group('Grounded Study Tools & Planner Integration Tests', () {
    testWidgets('QuizPlayerScreen routes generation through AiOrchestrator and displays source citation',
        (tester) async {
      final spy = _SpyOrchestrator();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            aiOrchestratorProvider.overrideWithValue(spy),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const QuizPlayerScreen(
              topic: 'Raft Consensus',
              materialId: 'mat_raft',
              persistProgress: false,
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pumpAndSettle();

      expect(spy.quizCalled, isTrue);
      expect(spy.capturedMaterialId, equals('mat_raft'));
      expect(
        find.text('Which property ensures Raft leader completeness?'),
        findsOneWidget,
      );

      await tester.tap(find.text('Election restriction checks log up-to-date'));
      await tester.pumpAndSettle();

      expect(find.text('Distributed_Systems.pdf (p. 7)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('FlashcardScreen routes generation through AiOrchestrator',
        (tester) async {
      final spy = _SpyOrchestrator();

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            aiOrchestratorProvider.overrideWithValue(spy),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const FlashcardScreen(
              topic: 'Raft Terms',
              materialId: 'mat_raft',
              persistProgress: false,
            ),
          ),
        ),
      );
      for (int i = 0; i < 15 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(spy.flashcardsCalled, isTrue);
      expect(spy.capturedMaterialId, equals('mat_raft'));
      expect(find.text('What is a Raft term?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('StudyToolsScreen and StudyPlannerScreen render cleanly without overflow',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            vaultProvider.overrideWith(
              (ref) => _FakeVaultNotifier(const VaultState(materials: [])),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const StudyToolsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Study Tools'), findsNWidgets(2));
      expect(find.text('Summarize Materials'), findsOneWidget);
      expect(find.text('Flashcards (SM-2)'), findsOneWidget);
      expect(find.text('Practice Quiz'), findsOneWidget);
      expect(find.text('Important Questions'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const StudyPlannerScreen(),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Study Planner'), findsOneWidget);
      expect(find.text('Spaced Repetition Due'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    });
  });
}
