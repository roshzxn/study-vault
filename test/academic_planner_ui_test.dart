import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/academic/domain/models/academic_subject_entity.dart';
import 'package:study_vault/features/auth/domain/entities/auth_user.dart';
import 'package:study_vault/features/auth/domain/repositories/auth_repository.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:study_vault/features/calendar/presentation/screens/calendar_screen.dart';
import 'package:study_vault/features/dashboard/domain/models/home_layout_config.dart';
import 'package:study_vault/features/dashboard/presentation/providers/home_customization_provider.dart';
import 'package:study_vault/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:study_vault/features/dashboard/presentation/widgets/customize_home_sheet.dart';
import 'package:study_vault/features/dashboard/presentation/widgets/subject_hub_tabs_section.dart';
import 'package:study_vault/features/onboarding/presentation/screens/purpose_selection_screen.dart';
import 'package:study_vault/features/onboarding/presentation/widgets/study_preferences_card.dart';
import 'package:study_vault/features/planner/data/services/timetable_import_service.dart';
import 'package:study_vault/features/planner/domain/models/timetable_entry.dart';
import 'package:study_vault/features/planner/presentation/screens/planner_hub_screen.dart';
import 'package:study_vault/features/planner/presentation/screens/reminders_screen.dart';
import 'package:study_vault/features/planner/presentation/screens/timetable_review_screen.dart';
import 'package:study_vault/features/tasks/presentation/screens/tasks_screen.dart';

class _TestAuthRepo implements AuthRepository {
  @override
  AuthUser? getCurrentUser() => AuthUser(
        id: 'planner_ui_user',
        email: 'planner@studyvault.edu',
        fullName: 'Ariana Scholar',
      );

  @override
  Future<void> signIn({required String email, required String password}) async {}
  @override
  Future<void> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {}
  @override
  Future<void> signOut() async {}
  @override
  Future<void> resetPassword({required String email}) async {}
  @override
  Future<void> signInWithGoogle({String? redirectTo}) async {}
  @override
  Future<void> exchangeCodeOrUrl(String urlOrCode) async {}
}

Widget _wrapUi(
  Widget child, {
  ThemeData? theme,
  List<Override> overrides = const [],
}) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(_TestAuthRepo()),
      ...overrides,
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      home: Scaffold(body: child),
    ),
  );
}

Future<void> _drainSqflite(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
  }
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({
      'current_user_id': 'planner_ui_user',
    });
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('study_vault_planner_ui_');
    LocalDbService.instance.setCustomPathForTesting('${tempDir.path}/planner_ui.db');
    await LocalDbService.instance.database;
  });

  tearDownAll(() async {
    await LocalDbService.instance.closeForTesting();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('Multi-Level Onboarding & Study Preferences UI', () {
    testWidgets('PurposeSelectionScreen renders all 4 education levels cleanly', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        _wrapUi(
          PurposeSelectionScreen(onContinue: () {}),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('School Student'), findsOneWidget);
      expect(find.text('College Student'), findsOneWidget);
      expect(find.text('University Student'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('StudyPreferencesCard updates daily goal, focus length & study window', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      int goal = 120;
      int focus = 25;
      String window = 'Morning';
      bool trackAttendance = true;

      await tester.pumpWidget(
        _wrapUi(
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: StatefulBuilder(
              builder: (context, setState) {
                return StudyPreferencesCard(
                  dailyStudyGoalMinutes: goal,
                  preferredStudyWindow: window,
                  preferredFocusMinutes: focus,
                  trackAttendance: trackAttendance,
                  onDailyGoalChanged: (v) => setState(() => goal = v),
                  onStudyWindowChanged: (v) => setState(() => window = v),
                  onFocusMinutesChanged: (v) => setState(() => focus = v),
                  onTrackAttendanceChanged: (v) => setState(() => trackAttendance = v),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Schedule & Study Preferences'), findsOneWidget);
      await tester.tap(find.text('45m block'));
      await tester.pumpAndSettle();
      expect(focus, equals(45));

      await tester.tap(find.text('Night'));
      await tester.pumpAndSettle();
      expect(window, equals('Night'));
      expect(tester.takeException(), isNull);
    });
  });

  group('Home Customization & Responsive Dashboard', () {
    testWidgets('CustomizeHomeSheet switches presets & density and updates state', (tester) async {
      tester.view.physicalSize = const Size(420, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      late WidgetRef capturedRef;
      await tester.pumpWidget(
        _wrapUi(
          Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              return const CustomizeHomeSheet();
            },
          ),
        ),
      );
      await _drainSqflite(tester);

      expect(find.text('Customize Home'), findsOneWidget);
      expect(find.text('LAYOUT PRESETS'), findsOneWidget);
      expect(find.text('Exam Crunch'), findsOneWidget);
      expect(find.text('Minimal'), findsOneWidget);

      await tester.tap(find.text('Exam Crunch'));
      await tester.pumpAndSettle();

      expect(capturedRef.read(homeCustomizationProvider).preset, HomePreset.examCrunch);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await _drainSqflite(tester);
    });
  });

  group('Planner Hub, Review, Calendar, Tasks, Reminders & Subject Hub', () {
    testWidgets('PlannerHubScreen switches between all 5 tabs cleanly', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_wrapUi(const PlannerHubScreen()));
      await _drainSqflite(tester);

      expect(find.text('Planner'), findsOneWidget);
      for (final tab in ['Roadmap', 'Exams', 'Focus', 'Attendance', 'Timetable']) {
        final tabFinder = find.text(tab).first;
        await tester.ensureVisible(tabFinder);
        await tester.tap(tabFinder);
        await _drainSqflite(tester);
      }
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await _drainSqflite(tester);
    });

    testWidgets('TimetableReviewScreen displays extracted drafts before saving', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime.now();
      final result = TimetableImportResult(
        usedAi: false,
        rawExtractedText: 'Mon 09:00-10:00 Algorithms',
        entries: [
          TimetableEntry(
            id: 'draft_ui_1',
            userId: 'planner_ui_user',
            title: 'Algorithms Lecture',
            dayOfWeek: 1,
            startMinutes: 540,
            endMinutes: 600,
            room: 'CS-101',
            createdAt: now,
            updatedAt: now,
          ),
        ],
      );

      await tester.pumpWidget(_wrapUi(TimetableReviewScreen(importResult: result)));
      await _drainSqflite(tester);

      expect(find.text('Review Extracted Timetable'), findsOneWidget);
      expect(find.text('Algorithms Lecture'), findsOneWidget);
      expect(find.text('Save 1 Timetable Slot(s)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await _drainSqflite(tester);
    });

    testWidgets('CalendarScreen switches Month, Week, and Day modes cleanly', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_wrapUi(const CalendarScreen()));
      await _drainSqflite(tester);

      expect(find.byTooltip('Add Event or Holiday'), findsOneWidget);
      expect(find.text('Month'), findsOneWidget);
      await tester.tap(find.text('Week'));
      await _drainSqflite(tester);
      await tester.tap(find.text('Day'));
      await _drainSqflite(tester);
      await tester.tap(find.text('Month'));
      await _drainSqflite(tester);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await _drainSqflite(tester);
    });

    testWidgets('TasksScreen opens task creation sheet cleanly', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_wrapUi(const TasksScreen()));
      await _drainSqflite(tester);

      expect(find.text('Tasks'), findsOneWidget);
      await tester.tap(find.byTooltip('New Task or Assignment'));
      await _drainSqflite(tester);

      expect(find.text('Title *'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await _drainSqflite(tester);
    });

    testWidgets('SubjectOverviewTab renders metadata, attendance, tasks & exams cleanly', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime.now();
      final subject = AcademicSubjectEntity(
        id: 'subj_ui_1',
        academicStructureId: 'ws_1',
        academicPeriodId: 'per_1',
        userId: 'planner_ui_user',
        name: 'Linear Algebra',
        code: 'MATH204',
        teacherName: 'Prof. Euler',
        room: 'B-202',
        credits: 4,
        createdAt: now,
        updatedAt: now,
      );

      await tester.pumpWidget(
        _wrapUi(SubjectOverviewTab(subject: subject)),
      );
      await _drainSqflite(tester);

      expect(find.text('Present'), findsOneWidget);
      expect(find.text('Missed'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await _drainSqflite(tester);
    });

    final responsiveViewports = <({String name, Size size, bool dark})>[
      (name: 'narrow_320', size: const Size(320, 680), dark: false),
      (name: 'phone_light_360', size: const Size(360, 780), dark: false),
      (name: 'phone_dark_360', size: const Size(360, 780), dark: true),
      (name: 'landscape_844x390', size: const Size(844, 390), dark: true),
      (name: 'desktop_1280', size: const Size(1280, 800), dark: false),
    ];

    for (final vp in responsiveViewports) {
      testWidgets('New planner screens have zero overflow on ${vp.name}', (tester) async {
        tester.view.physicalSize = vp.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final theme = vp.dark ? AppTheme.darkTheme : AppTheme.lightTheme;
        for (final screen in <Widget>[
          const DashboardScreen(),
          const PlannerHubScreen(),
          const CalendarScreen(),
          const TasksScreen(),
          const RemindersScreen(),
        ]) {
          await tester.pumpWidget(_wrapUi(screen, theme: theme));
          await _drainSqflite(tester);
          expect(
            tester.takeException(),
            isNull,
            reason: 'Expected zero overflow/exceptions on ${vp.name} for ${screen.runtimeType}',
          );
        }

        await tester.pumpWidget(const SizedBox.shrink());
        await _drainSqflite(tester);
      });
    }
  });
}
