import 'package:flutter_test/flutter_test.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/features/dashboard/data/repositories/dashboard_repository.dart';

void main() {
  group('DashboardRepository recent materials deduplication', () {
    late LocalDbService dbService;
    late DashboardRepository repo;

    setUp(() async {
      dbService = LocalDbService.instance;
      await dbService.clearAllData();
      repo = DashboardRepository(localDb: dbService);
    });

    tearDown(() async {
      await dbService.clearAllData();
    });

    test('deduplicates mirrored materials and files PDF rows, keeping the one with subjectName', () async {
      final db = await dbService.database;
      const now = '2026-12-26T10:00:00.000Z';

      await db.insert('academic_subjects', {
        'id': 'subj_cn',
        'academic_period_id': 'p_4',
        'user_id': 'u_dedup',
        'name': 'Computer Networks',
        'created_at': now,
        'updated_at': now,
      });

      await db.insert('materials', {
        'id': 'mat_cn_1',
        'user_id': 'u_dedup',
        'subject_id': 'subj_cn',
        'title': 'COMPUTER NETWORKS NOTES 261226160607',
        'type': 'PDF',
        'is_archived': 0,
        'created_at': now,
        'updated_at': now,
      });

      await db.insert('files', {
        'id': 'file_cn_1',
        'user_id': 'u_dedup',
        'name': 'COMPUTER NETWORKS NOTES_261226160607.pdf',
        'file_type': 'PDF',
        'created_at': '2026-12-26T10:01:00.000Z',
      });

      final recent = await repo.getRecentMaterials(userId: 'u_dedup', limit: 5);
      expect(recent, hasLength(1));
      expect(recent.single.id, 'mat_cn_1');
      expect(recent.single.subjectName, 'Computer Networks');
    });
  });
}
