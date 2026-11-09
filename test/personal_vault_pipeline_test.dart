import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/features/notes/data/repositories/note_repository.dart';
import 'package:study_vault/features/vault/data/repositories/vault_repository.dart';
import 'package:study_vault/features/vault/domain/models/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Personal Study Vault Note & Material Pipeline Tests', () {
    late Directory tempDir;
    late LocalDbService localDb;
    late VaultRepository vaultRepo;
    late NoteRepository noteRepo;
    const testUserId = 'student_personal_vault_1';
    const testWorkspaceId = 'ws_college';
    const testSubjectId = 'sub_algorithms';

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('study_vault_pipeline_tests_');
      localDb = LocalDbService.instance;
      localDb.setCustomPathForTesting('${tempDir.path}/test_pipeline.db');
      vaultRepo = VaultRepository(localDb: localDb);
      noteRepo = NoteRepository(localDb: localDb);

      final db = await localDb.database;
      await db.delete('materials');
      await db.delete('notes');
      await db.delete('folders');
    });

    tearDown(() async {
      await localDb.closeForTesting();
      try {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      } catch (_) {}
    });

    test('Creating a study note automatically surfaces in Personal Vault materials', () async {
      // 1. Create a folder in the vault
      final folder = await vaultRepo.createFolder(
        userId: testUserId,
        workspaceId: testWorkspaceId,
        subjectId: testSubjectId,
        name: 'Dynamic Programming Unit 3',
      );

      // 2. Create note associated with this folder
      final noteId = await noteRepo.createNote(
        userId: testUserId,
        title: 'Bellman-Ford & Dijkstra Walkthrough',
        content: '# Graph Shortest Paths\n\n* Dijkstra handles positive edge weights.\n* Bellman-Ford detects negative weight cycles.',
        folderId: folder.id,
        subjectId: testSubjectId,
        workspaceId: testWorkspaceId,
      );

      expect(noteId, isNotEmpty);

      // 3. Query Personal Vault materials
      final materials = await vaultRepo.getMaterials(
        userId: testUserId,
        subjectId: testSubjectId,
      );

      expect(materials.length, 1);
      final material = materials.first;
      expect(material.id, noteId);
      expect(material.title, 'Bellman-Ford & Dijkstra Walkthrough');
      expect(material.type, VaultMaterialType.note);
      expect(material.folderId, folder.id);
      expect(material.subjectId, testSubjectId);
      expect(material.content, contains('Bellman-Ford detects negative weight cycles.'));

      // 4. Verify search in vault finds this note by content
      final searchResults = await vaultRepo.getMaterials(
        userId: testUserId,
        filter: const MaterialFilter(searchQuery: 'Dijkstra'),
      );
      expect(searchResults.length, 1);
      expect(searchResults.first.id, noteId);
    });

    test('Updating a study note updates both notes and materials table', () async {
      final noteId = await noteRepo.createNote(
        userId: testUserId,
        title: 'Draft Formulas',
        content: 'Initial scratchpad formula: E = mc^2',
        subjectId: testSubjectId,
      );

      await noteRepo.updateNote(
        noteId,
        title: 'Final Physics Formulas',
        content: 'Revised formula: E = mc^2 and F = ma',
      );

      final material = await vaultRepo.getMaterialById(noteId);
      expect(material, isNotNull);
      expect(material!.title, 'Final Physics Formulas');
      expect(material.content, contains('F = ma'));
    });

    test('Deleting a study note removes it from both notes and materials table', () async {
      final noteId = await noteRepo.createNote(
        userId: testUserId,
        title: 'Temporary Note',
        content: 'Will be deleted soon',
        subjectId: testSubjectId,
      );

      var materials = await vaultRepo.getMaterials(userId: testUserId);
      expect(materials.length, 1);

      await noteRepo.deleteNote(noteId);

      materials = await vaultRepo.getMaterials(userId: testUserId);
      expect(materials.length, 0);

      final noteInNotes = await noteRepo.getNoteById(noteId);
      expect(noteInNotes, isNull);
    });
  });
}
