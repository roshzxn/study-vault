import 'package:flutter_test/flutter_test.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/features/academic/data/repositories/academic_workspace_repository.dart';

void main() {
  group('Active period deduplication and fallback', () {
    late LocalDbService dbService;
    late AcademicWorkspaceRepository repo;

    setUp(() async {
      dbService = LocalDbService.instance;
      await dbService.clearAllData();
      repo = AcademicWorkspaceRepository(localDb: dbService);
    });

    tearDown(() async {
      await dbService.clearAllData();
    });

    test('deduplicateHierarchy keeps populated Semester 4 over newer empty Semester 1 when both are current', () async {
      final db = await dbService.database;
      const earlier = '2026-01-01T00:00:00.000Z';
      const newer = '2026-06-01T00:00:00.000Z';

      await db.insert('workspaces', {
        'id': 'ws_1',
        'user_id': 'u_period',
        'name': 'My Study Vault',
        'purpose': 'college',
        'created_at': earlier,
        'updated_at': earlier,
      });
      await db.insert('academic_years', {
        'id': 'yr_1',
        'workspace_id': 'ws_1',
        'user_id': 'u_period',
        'year_name': '2026–27',
        'is_current': 1,
        'created_at': earlier,
      });
      // Empty Semester 1 with a newer updated_at
      await db.insert('academic_periods', {
        'id': 'p_sem1',
        'workspace_id': 'ws_1',
        'academic_year_id': 'yr_1',
        'user_id': 'u_period',
        'name': 'Semester 1',
        'period_type': 'semester',
        'is_current': 1,
        'created_at': earlier,
        'updated_at': newer,
      });
      // Populated Semester 4 with an older updated_at
      await db.insert('academic_periods', {
        'id': 'p_sem4',
        'workspace_id': 'ws_1',
        'academic_year_id': 'yr_1',
        'user_id': 'u_period',
        'name': 'Semester 4',
        'period_type': 'semester',
        'is_current': 1,
        'created_at': earlier,
        'updated_at': earlier,
      });
      await db.insert('academic_subjects', {
        'id': 'sub_cn',
        'academic_period_id': 'p_sem4',
        'user_id': 'u_period',
        'name': 'Computer Network',
        'created_at': earlier,
        'updated_at': earlier,
      });

      await repo.deduplicateHierarchy(userId: 'u_period');

      final current = await repo.getCurrentPeriod('ws_1');
      expect(current, isNotNull);
      expect(current!.id, 'p_sem4');
      expect(current.name, 'Semester 4');

      final sem1Row = await db.query('academic_periods', where: 'id = ?', whereArgs: ['p_sem1']);
      expect(sem1Row.single['is_current'], 0);
    });

    test('getCurrentPeriod preserves sole empty current period (e.g. freshly started next semester)', () async {
      final db = await dbService.database;
      const earlier = '2026-01-01T00:00:00.000Z';
      const newer = '2026-06-01T00:00:00.000Z';

      await db.insert('workspaces', {
        'id': 'ws_2',
        'user_id': 'u_next',
        'name': 'My Study Vault',
        'purpose': 'college',
        'created_at': earlier,
        'updated_at': earlier,
      });
      await db.insert('academic_years', {
        'id': 'yr_2',
        'workspace_id': 'ws_2',
        'user_id': 'u_next',
        'year_name': '2026–27',
        'is_current': 1,
        'created_at': earlier,
      });
      await db.insert('academic_periods', {
        'id': 'p_old',
        'workspace_id': 'ws_2',
        'academic_year_id': 'yr_2',
        'user_id': 'u_next',
        'name': 'Semester 4',
        'period_type': 'semester',
        'is_current': 0,
        'created_at': earlier,
        'updated_at': earlier,
      });
      await db.insert('academic_subjects', {
        'id': 'sub_old',
        'academic_period_id': 'p_old',
        'user_id': 'u_next',
        'name': 'Operating Systems',
        'created_at': earlier,
        'updated_at': earlier,
      });
      await db.insert('academic_periods', {
        'id': 'p_new',
        'workspace_id': 'ws_2',
        'academic_year_id': 'yr_2',
        'user_id': 'u_next',
        'name': 'Semester 5',
        'period_type': 'semester',
        'is_current': 1,
        'created_at': newer,
        'updated_at': newer,
      });

      final current = await repo.getCurrentPeriod('ws_2');
      expect(current, isNotNull);
      expect(current!.id, 'p_new');
      expect(current.name, 'Semester 5');
    });

    test('getCurrentPeriod falls back to populated period when none are marked current', () async {
      final db = await dbService.database;
      const earlier = '2026-01-01T00:00:00.000Z';
      const newer = '2026-06-01T00:00:00.000Z';

      await db.insert('workspaces', {
        'id': 'ws_3',
        'user_id': 'u_none',
        'name': 'My Study Vault',
        'purpose': 'college',
        'created_at': earlier,
        'updated_at': earlier,
      });
      await db.insert('academic_years', {
        'id': 'yr_3',
        'workspace_id': 'ws_3',
        'user_id': 'u_none',
        'year_name': '2026–27',
        'is_current': 1,
        'created_at': earlier,
      });
      await db.insert('academic_periods', {
        'id': 'p_empty',
        'workspace_id': 'ws_3',
        'academic_year_id': 'yr_3',
        'user_id': 'u_none',
        'name': 'Semester 1',
        'period_type': 'semester',
        'is_current': 0,
        'created_at': earlier,
        'updated_at': newer,
      });
      await db.insert('academic_periods', {
        'id': 'p_full',
        'workspace_id': 'ws_3',
        'academic_year_id': 'yr_3',
        'user_id': 'u_none',
        'name': 'Semester 4',
        'period_type': 'semester',
        'is_current': 0,
        'created_at': earlier,
        'updated_at': earlier,
      });
      await db.insert('academic_subjects', {
        'id': 'sub_full',
        'academic_period_id': 'p_full',
        'user_id': 'u_none',
        'name': 'DBMS',
        'created_at': earlier,
        'updated_at': earlier,
      });

      final current = await repo.getCurrentPeriod('ws_3');
      expect(current, isNotNull);
      expect(current!.id, 'p_full');
      expect(current.name, 'Semester 4');
    });
  });
}
