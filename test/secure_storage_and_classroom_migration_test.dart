import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault/core/ai/ai_config.dart';
import 'package:study_vault/core/database/local_db_service.dart';

void main() {
  group('AiConfig secure BYOK key storage', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
    });

    test('persists Gemini, Claude, and open-source keys in FlutterSecureStorage only', () async {
      await AiConfig.setApiKey('  AIzaTestGemini123  ');
      await AiConfig.setClaudeApiKey('sk-ant-test-claude-456');
      await AiConfig.setOpenSourceCloudApiKey('gsk_test_groq_789');

      expect(await AiConfig.getApiKey(), 'AIzaTestGemini123');
      expect(await AiConfig.getClaudeApiKey(), 'sk-ant-test-claude-456');
      expect(await AiConfig.getOpenSourceCloudApiKey(), 'gsk_test_groq_789');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('gemini_api_key'), isNull);
      expect(prefs.getString('claude_api_key'), isNull);
      expect(prefs.getString('open_source_cloud_api_key'), isNull);

      const storage = FlutterSecureStorage();
      expect(await storage.read(key: 'gemini_api_key'), 'AIzaTestGemini123');
      expect(await storage.read(key: 'claude_api_key'), 'sk-ant-test-claude-456');
      expect(await storage.read(key: 'open_source_cloud_api_key'), 'gsk_test_groq_789');
    });

    test('transparently migrates legacy plaintext keys out of SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({
        'gemini_api_key': 'AIzaLegacyKey',
        'claude_api_key': 'sk-ant-legacy',
        'open_source_cloud_api_key': 'gsk_legacy',
      });

      expect(await AiConfig.getApiKey(), 'AIzaLegacyKey');
      expect(await AiConfig.getClaudeApiKey(), 'sk-ant-legacy');
      expect(await AiConfig.getOpenSourceCloudApiKey(), 'gsk_legacy');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('gemini_api_key'), isNull);
      expect(prefs.getString('claude_api_key'), isNull);
      expect(prefs.getString('open_source_cloud_api_key'), isNull);

      const storage = FlutterSecureStorage();
      expect(await storage.read(key: 'gemini_api_key'), 'AIzaLegacyKey');
      expect(await storage.read(key: 'claude_api_key'), 'sk-ant-legacy');
      expect(await storage.read(key: 'open_source_cloud_api_key'), 'gsk_legacy');
    });

    test('clearing a key removes it from both secure storage and legacy prefs', () async {
      await AiConfig.setApiKey('AIzaDeleteMe');
      expect(await AiConfig.getApiKey(), 'AIzaDeleteMe');

      await AiConfig.setApiKey('');
      expect(await AiConfig.getApiKey(), isEmpty);

      const storage = FlutterSecureStorage();
      expect(await storage.read(key: 'gemini_api_key'), isNull);
    });
  });

  group('LocalDbService.migrateUserData classroom & RAG chunk migration', () {
    test('migrates classroom tables and document_chunks without unique collisions', () async {
      final dbService = LocalDbService.instance;
      final db = await dbService.database;
      await dbService.clearAllData();

      final now = DateTime.now().toIso8601String();
      await db.insert('classrooms', {
        'id': 'cls_mig_1',
        'name': 'OS Lab',
        'code': 'OSMIG1',
        'creator_id': 'guest',
        'creator_name': 'Guest',
        'created_at': now,
        'updated_at': now,
      });
      await db.insert('classroom_items', {
        'id': 'item_mig_1',
        'classroom_id': 'cls_mig_1',
        'title': 'Lab 1',
        'creator_id': 'guest',
        'created_at': now,
        'updated_at': now,
      });
      // Both guest and auth_user already have membership & submission rows (unique collision test)
      await db.insert('classroom_members', {
        'id': 'mem_guest',
        'classroom_id': 'cls_mig_1',
        'user_id': 'guest',
        'name': 'Guest',
        'joined_at': now,
      });
      await db.insert('classroom_members', {
        'id': 'mem_auth',
        'classroom_id': 'cls_mig_1',
        'user_id': 'auth_user',
        'name': 'Auth User',
        'joined_at': now,
      });
      await db.insert('classroom_submissions', {
        'id': 'sub_guest',
        'classroom_id': 'cls_mig_1',
        'item_id': 'item_mig_1',
        'student_id': 'guest',
        'student_name': 'Guest',
      });
      await db.insert('classroom_submissions', {
        'id': 'sub_auth',
        'classroom_id': 'cls_mig_1',
        'item_id': 'item_mig_1',
        'student_id': 'auth_user',
        'student_name': 'Auth User',
      });
      await db.insert('classroom_announcements', {
        'id': 'ann_guest',
        'classroom_id': 'cls_mig_1',
        'author_id': 'guest',
        'author_name': 'Guest',
        'content': 'Welcome',
        'created_at': now,
      });
      await db.insert('document_chunks', {
        'id': 'chk_guest',
        'user_id': 'guest',
        'material_id': 'mat_1',
        'page_number': 1,
        'chunk_index': 0,
        'text': 'Operating systems manage hardware resources.',
        'created_at': now,
        'updated_at': now,
      });

      await dbService.migrateUserData('guest', 'auth_user');

      final cls = await db.query('classrooms', where: 'id = ?', whereArgs: ['cls_mig_1']);
      expect(cls.single['creator_id'], 'auth_user');

      final items = await db.query('classroom_items', where: 'id = ?', whereArgs: ['item_mig_1']);
      expect(items.single['creator_id'], 'auth_user');

      final ann = await db.query('classroom_announcements', where: 'id = ?', whereArgs: ['ann_guest']);
      expect(ann.single['author_id'], 'auth_user');

      final chunks = await db.query('document_chunks', where: 'id = ?', whereArgs: ['chk_guest']);
      expect(chunks.single['user_id'], 'auth_user');

      // No leftover guest rows after unique conflict resolution
      expect(await db.query('classroom_members', where: 'user_id = ?', whereArgs: ['guest']), isEmpty);
      expect(await db.query('classroom_submissions', where: 'student_id = ?', whereArgs: ['guest']), isEmpty);
      expect(await db.query('classroom_members', where: 'user_id = ?', whereArgs: ['auth_user']), hasLength(1));
      expect(await db.query('classroom_submissions', where: 'student_id = ?', whereArgs: ['auth_user']), hasLength(1));

      await dbService.clearAllData();
    });
  });
}
