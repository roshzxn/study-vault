import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/ai/ai_screen.dart';
import 'package:study_vault/features/ai/data/repositories/ai_conversation_repository.dart';
import 'package:study_vault/features/ai/presentation/providers/chat_provider.dart';
import 'package:study_vault/features/ai/presentation/widgets/material_attachment_dialog.dart';
import 'package:study_vault/features/ai/presentation/widgets/streaming_message.dart';
import 'package:study_vault/features/vault/domain/models/models.dart';
import 'package:study_vault/features/vault/presentation/providers/vault_provider.dart';

class _FakeVaultNotifier extends StateNotifier<VaultState>
    implements VaultNotifier {
  _FakeVaultNotifier(super.state);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalDbService localDb;
  late Directory tempDir;
  late AiConversationRepository conversationRepo;

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('study_vault_chat_redesign_');
    localDb = LocalDbService.instance;
    localDb.setCustomPathForTesting('${tempDir.path}/chat_redesign.db');
    final db = await localDb.database;
    await db.delete('ai_messages');
    await db.delete('ai_conversations');
    conversationRepo = AiConversationRepository(localDb: localDb);
  });

  tearDown(() async {
    await localDb.closeForTesting();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  group('ChatGPT-Inspired AI Workspace Redesign Tests', () {
    test('ChatNotifier supports multi-material selection and search query', () {
      final container = ProviderContainer(
        overrides: [
          aiConversationRepositoryProvider.overrideWithValue(conversationRepo),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(chatProvider.notifier);
      notifier.setSelectedMaterials({
        'mat_1': 'OS Lecture 1.pdf',
        'mat_2': 'OS Lecture 2.pdf',
      });

      final state = container.read(chatProvider);
      expect(state.activeMaterialIds, equals(['mat_1', 'mat_2']));
      expect(state.selectedSourceCount, equals(2));
      expect(state.activeMaterialTitle, contains('+1 more'));

      notifier.toggleMaterialSelection('mat_1', 'OS Lecture 1.pdf');
      expect(container.read(chatProvider).activeMaterialIds, equals(['mat_2']));

      notifier.clearMaterial();
      expect(container.read(chatProvider).activeMaterialIds, isEmpty);
      expect(container.read(chatProvider).selectedSourceCount, equals(0));
    });

    test('ChatNotifier persists feedback on assistant message', () async {
      final container = ProviderContainer(
        overrides: [
          aiConversationRepositoryProvider.overrideWithValue(conversationRepo),
        ],
      );
      addTearDown(container.dispose);

      final conv = await conversationRepo.createConversation(
        title: 'Algorithms Review',
        userId: 'guest',
      );
      final msg = ChatMessage(
        id: 'msg_fb_1',
        role: 'assistant',
        content: 'Dynamic programming solves overlapping subproblems.',
      );
      await conversationRepo.saveMessage(conv.id, msg, userId: 'guest');
      await container.read(chatProvider.notifier).loadConversation(conv.id);

      await container
          .read(chatProvider.notifier)
          .setMessageFeedback('msg_fb_1', 1);

      expect(
        container.read(chatProvider).messages.first.feedback,
        equals(1),
      );
    });

    testWidgets('AIScreen displays Study Mode badge and all 4 starter prompts',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            aiConversationRepositoryProvider.overrideWithValue(conversationRepo),
            vaultProvider.overrideWith(
              (ref) => _FakeVaultNotifier(const VaultState(materials: [])),
            ),
          ],
          child: const MaterialApp(
            home: AIScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(StudyModeBadge), findsOneWidget);
      expect(find.text('Explain this chapter'), findsOneWidget);
      expect(find.text('Summarize my notes'), findsOneWidget);
      expect(find.text('Prepare exam questions'), findsOneWidget);
      expect(find.text('Explain this topic step by step'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ChatHistoryDrawer filters conversations by search query',
        (tester) async {
      await tester.runAsync(() async {
        await conversationRepo.createConversation(
          title: 'Operating Systems Deadlock',
          userId: 'guest',
        );
        await Future<void>.delayed(const Duration(milliseconds: 2));
        await conversationRepo.createConversation(
          title: 'Linear Algebra Eigenvalues',
          userId: 'guest',
        );
      });

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            aiConversationRepositoryProvider.overrideWithValue(conversationRepo),
            vaultProvider.overrideWith(
              (ref) => _FakeVaultNotifier(const VaultState(materials: [])),
            ),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return const AIScreen();
              },
            ),
          ),
        ),
      );
      for (int i = 0; i < 20 && container.read(chatProvider).isLoadingHistory; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(find.byIcon(Icons.menu_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Operating Systems Deadlock'), findsOneWidget);
      expect(find.text('Linear Algebra Eigenvalues'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Search conversations...'),
        'Eigenvalues',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Operating Systems Deadlock'), findsNothing);
      expect(find.text('Linear Algebra Eigenvalues'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('MaterialAttachmentDialog supports multi-material selection',
        (tester) async {
      final now = DateTime.now();
      final materials = [
        MaterialItem(
          id: 'm1',
          userId: 'guest',
          title: 'Chapter 1 - CPU Scheduling.pdf',
          type: VaultMaterialType.pdf,
          createdAt: now,
          updatedAt: now,
        ),
        MaterialItem(
          id: 'm2',
          userId: 'guest',
          title: 'Chapter 2 - Memory Management.pdf',
          type: VaultMaterialType.pdf,
          createdAt: now,
          updatedAt: now,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            aiConversationRepositoryProvider.overrideWithValue(conversationRepo),
            vaultProvider.overrideWith(
              (ref) => _FakeVaultNotifier(VaultState(materials: materials)),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: MaterialAttachmentDialog()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Chapter 1 - CPU Scheduling.pdf'));
      await tester.tap(find.text('Chapter 2 - Memory Management.pdf'));
      await tester.pumpAndSettle();

      expect(find.text('Apply (2)'), findsOneWidget);
    });

    testWidgets(
        'StreamingMessageWidget expands inline CitationEvidenceCard and shows Abstention notice',
        (tester) async {
      final abstentionMsg = ChatMessage(
        role: 'assistant',
        content:
            "I couldn't find this information in your uploaded study materials. Please upload the relevant chapter or select another document.",
      );
      final citedMsg = ChatMessage(
        role: 'assistant',
        content: 'Page replacement removes the least recently used frame.',
        sources: [
          AiSource(
            fileId: 'mat_os',
            fileName: 'OS_Notes.pdf',
            pageNumber: 14,
            chunkId: 'c1',
            similarity: 0.92,
            snippet: 'LRU selects the page that has not been used for the longest period.',
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            aiConversationRepositoryProvider.overrideWithValue(conversationRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: ListView(
                children: [
                  StreamingMessageWidget(message: abstentionMsg),
                  StreamingMessageWidget(message: citedMsg),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Not Found in Selected Study Materials'), findsOneWidget);
      expect(find.text('OS_Notes.pdf • p. 14'), findsOneWidget);

      await tester.tap(find.text('OS_Notes.pdf • p. 14'));
      await tester.pumpAndSettle();

      expect(find.byType(CitationEvidenceCard), findsOneWidget);
      expect(find.text('Open Page 14 in PDF Reader'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
