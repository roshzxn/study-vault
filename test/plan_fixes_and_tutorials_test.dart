import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/core/design/widgets/add_material_sheet.dart';
import 'package:study_vault/core/tutorials/tutorial_models.dart';
import 'package:study_vault/core/tutorials/tutorial_overlay_sheet.dart';
import 'package:study_vault/core/tutorials/tutorial_provider.dart';
import 'package:study_vault/features/academic/data/repositories/academic_workspace_repository.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Compact Liquid Glass AppBottomNavigation', () {
    testWidgets('uses 52dp compact height in iconsOnly mode and preserves center +', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: PersonalizationScope(
            personalization: const AppPersonalization(
              accent: AppAccentPreset.emerald,
              navLabels: NavBarLabelMode.iconsOnly,
            ),
            child: Scaffold(
              bottomNavigationBar: AppBottomNavigation(
                currentIndex: 0,
                items: AppNavigationItem.primaryMobileItems,
                onTap: (_) {},
              ),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final surface = tester.widget<AppGlassSurface>(find.byType(AppGlassSurface));
      expect(surface.height, AppDimensions.bottomNavCompactHeight);
      expect(surface.height, 52.0);
      final plusDx = tester.getCenter(find.byIcon(Icons.add_rounded)).dx;
      expect(plusDx, closeTo(400.0, 2.0));
    });

    testWidgets('uses 58dp labeled height in iconsAndLabels mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: PersonalizationScope(
            personalization: const AppPersonalization(
              navLabels: NavBarLabelMode.iconsAndLabels,
            ),
            child: Scaffold(
              bottomNavigationBar: AppBottomNavigation(
                currentIndex: 1,
                items: AppNavigationItem.primaryMobileItems,
                onTap: (_) {},
              ),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final surface = tester.widget<AppGlassSurface>(find.byType(AppGlassSurface));
      expect(surface.height, AppDimensions.bottomNavLabeledHeight);
      expect(surface.height, 58.0);
    });
  });

  group('AddMaterialSheet swipe-down-to-exit', () {
    testWidgets('dismisses smoothly when swiping down from pinned header', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => AddMaterialSheet.show(context),
                    child: const Text('Open Sheet'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();
      expect(find.text('Create in Study Vault'), findsOneWidget);

      await tester.drag(find.text('Create in Study Vault'), const Offset(0, 240));
      await tester.pumpAndSettle();
      expect(find.text('Create in Study Vault'), findsNothing);
    });
  });

  group('AcademicWorkspaceRepository deduplication & concurrency', () {
    test('merges duplicate default workspaces, years, and Semester 4 without losing data', () async {
      final dbService = LocalDbService.instance;
      final db = await dbService.database;
      await dbService.clearAllData();
      final repo = AcademicWorkspaceRepository(localDb: dbService);

      final now = DateTime.now().toIso8601String();
      final earlier = DateTime.now().subtract(const Duration(days: 5)).toIso8601String();

      await db.insert('workspaces', {
        'id': 'ws_1',
        'user_id': 'u1',
        'name': 'My Academic Vault',
        'purpose': 'college',
        'created_at': earlier,
        'updated_at': earlier,
      });
      await db.insert('workspaces', {
        'id': 'ws_2',
        'user_id': 'u1',
        'name': 'My Study Vault',
        'purpose': 'college',
        'created_at': now,
        'updated_at': now,
      });
      await db.insert('academic_years', {
        'id': 'yr_1',
        'workspace_id': 'ws_1',
        'user_id': 'u1',
        'year_name': '2026–27',
        'is_current': 1,
        'created_at': earlier,
      });
      await db.insert('academic_years', {
        'id': 'yr_2',
        'workspace_id': 'ws_2',
        'user_id': 'u1',
        'year_name': '2026–27',
        'is_current': 1,
        'created_at': now,
      });
      await db.insert('academic_periods', {
        'id': 'p_1',
        'workspace_id': 'ws_1',
        'academic_year_id': 'yr_1',
        'user_id': 'u1',
        'name': 'Semester 4',
        'period_type': 'semester',
        'is_current': 1,
        'created_at': earlier,
        'updated_at': earlier,
      });
      await db.insert('academic_periods', {
        'id': 'p_2',
        'workspace_id': 'ws_2',
        'academic_year_id': 'yr_2',
        'user_id': 'u1',
        'name': 'semester 4',
        'period_type': 'semester',
        'is_current': 1,
        'created_at': now,
        'updated_at': now,
      });
      await db.insert('academic_subjects', {
        'id': 'sub_1',
        'academic_period_id': 'p_2',
        'user_id': 'u1',
        'name': 'Computer Network',
        'created_at': now,
        'updated_at': now,
      });
      await db.insert('materials', {
        'id': 'mat_1',
        'user_id': 'u1',
        'workspace_id': 'ws_2',
        'academic_period_id': 'p_2',
        'subject_id': 'sub_1',
        'title': 'Unit 4',
        'type': 'PDF',
        'created_at': now,
        'updated_at': now,
      });

      final result = await repo.deduplicateHierarchy(userId: 'u1');
      expect(result.workspacesMerged, 1);
      expect(result.yearsMerged, 1);
      expect(result.periodsMerged, 1);

      final ws = await db.query('workspaces', where: 'user_id = ? AND deleted_at IS NULL', whereArgs: ['u1']);
      expect(ws, hasLength(1));
      expect(ws.single['name'], 'My Study Vault');

      final yrs = await db.query('academic_years', where: 'user_id = ? AND deleted_at IS NULL', whereArgs: ['u1']);
      expect(yrs, hasLength(1));

      final periods = await db.query('academic_periods', where: 'user_id = ? AND deleted_at IS NULL', whereArgs: ['u1']);
      expect(periods, hasLength(1));
      final survivorPeriodId = periods.single['id'];

      final subj = await db.query('academic_subjects', where: 'id = ?', whereArgs: ['sub_1']);
      expect(subj.single['academic_period_id'], survivorPeriodId);

      final mat = await db.query('materials', where: 'id = ?', whereArgs: ['mat_1']);
      expect(mat.single['workspace_id'], ws.single['id']);
      expect(mat.single['academic_period_id'], survivorPeriodId);

      await dbService.clearAllData();
    });

    test('concurrent ensureInitialized creates exactly one default workspace', () async {
      final dbService = LocalDbService.instance;
      final db = await dbService.database;
      await dbService.clearAllData();
      final repo = AcademicWorkspaceRepository(localDb: dbService);

      await Future.wait([
        repo.ensureInitialized(userId: 'u_race'),
        repo.ensureInitialized(userId: 'u_race'),
        repo.ensureInitialized(userId: 'u_race'),
      ]);

      final ws = await db.query('workspaces', where: 'user_id = ? AND deleted_at IS NULL', whereArgs: ['u_race']);
      expect(ws, hasLength(1));
      await dbService.clearAllData();
    });
  });

  group('Tutorial system & Skip All', () {
    test('skipTour and skipAll persist and suppress tutorials cleanly', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(tutorialProvider.notifier);
      // Let async _load complete
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(container.read(tutorialProvider).shouldShowTour(TutorialId.home), isTrue);

      await notifier.skipTour(TutorialId.home);
      expect(container.read(tutorialProvider).shouldShowTour(TutorialId.home), isFalse);
      expect(container.read(tutorialProvider).shouldShowTour(TutorialId.vault), isTrue);

      await notifier.skipAll();
      for (final id in TutorialId.values) {
        expect(container.read(tutorialProvider).shouldShowTour(id), isFalse);
      }

      await notifier.resetAllTutorials();
      expect(container.read(tutorialProvider).shouldShowTour(TutorialId.home), isTrue);
      expect(container.read(tutorialProvider).shouldShowTour(TutorialId.vault), isTrue);
    });

    testWidgets('TutorialOverlaySheet exposes Skip, Skip All, and Next/Got It', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => TutorialOverlaySheet.show(context, TutorialId.createSheet),
                    child: const Text('Launch Tour'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Launch Tour'));
      await tester.pumpAndSettle();

      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Skip All'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Got It'), findsOneWidget);

      await tester.tap(find.text('Skip All'));
      await tester.pumpAndSettle();
      expect(find.text('Got It'), findsNothing);
    });
  });
}
