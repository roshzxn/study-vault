import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/services/spaced_repetition_service.dart';
import 'package:study_vault/features/academic/domain/models/academic_subject_entity.dart';
import 'package:study_vault/features/calendar/presentation/providers/calendar_provider.dart';
import 'package:study_vault/features/dashboard/data/repositories/home_layout_repository.dart';
import 'package:study_vault/features/dashboard/domain/models/home_layout_config.dart';
import 'package:study_vault/features/planner/data/repositories/attendance_repository.dart';
import 'package:study_vault/features/planner/data/repositories/calendar_event_repository.dart';
import 'package:study_vault/features/planner/data/repositories/exam_planner_repository.dart';
import 'package:study_vault/features/planner/data/repositories/reminder_repository.dart';
import 'package:study_vault/features/planner/data/repositories/study_session_repository.dart';
import 'package:study_vault/features/planner/data/repositories/timetable_repository.dart';
import 'package:study_vault/features/planner/data/services/smart_academic_advisor_service.dart';
import 'package:study_vault/features/planner/data/services/timetable_import_service.dart';
import 'package:study_vault/features/planner/domain/models/academic_event.dart';
import 'package:study_vault/features/planner/domain/models/attendance_record.dart';
import 'package:study_vault/features/planner/domain/models/exam_goal_item.dart';
import 'package:study_vault/features/planner/domain/models/timetable_entry.dart';
import 'package:study_vault/features/tasks/data/repositories/task_repository.dart';
import 'package:study_vault/features/tasks/domain/models/academic_task.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    LocalDbService.instance.setCustomPathForTesting(inMemoryDatabasePath);
  });

  tearDownAll(() async {
    await LocalDbService.instance.closeForTesting();
  });

  group('SQLite v8 Schema, Migration & Multi-User Isolation', () {
    test('v8 tables exist and user data migrates & clears cleanly', () async {
      final db = await LocalDbService.instance.database;
      for (final table in const [
        'academic_tasks',
        'timetable_entries',
        'academic_events',
        'study_sessions',
        'attendance_records',
        'in_app_reminders',
        'exam_goals',
      ]) {
        final rows = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
          [table],
        );
        expect(rows, isNotEmpty, reason: 'Expected SQLite v8 table $table');
      }

      final taskRepo = TaskRepository();
      final now = DateTime.now();
      await taskRepo.saveTask(
        AcademicTask(
          id: 't_guest_1',
          userId: 'guest',
          title: 'Guest Lab Sheet',
          priority: AcademicTaskPriority.high,
          dueDate: now.add(const Duration(hours: 4)),
          createdAt: now,
          updatedAt: now,
        ),
      );

      await LocalDbService.instance.migrateUserData('guest', 'user_123');
      final userTasks = await taskRepo.fetchTasks(userId: 'user_123');
      expect(userTasks.map((t) => t.id), contains('t_guest_1'));

      await LocalDbService.instance.clearUserData('user_123');
      final afterClear = await taskRepo.fetchTasks(userId: 'user_123');
      expect(afterClear, isEmpty);
    });

    test('Flashcard SM-2 persistence updates next_review_date & interval_days', () async {
      final db = await LocalDbService.instance.database;
      await db.insert('flashcards', {
        'id': 'fc_sm2_1',
        'front': 'What is paging?',
        'back': 'Memory management scheme eliminating contiguous allocation.',
        'topic': 'OS',
        'mastery_level': 0,
        'created_at': DateTime.now().toIso8601String(),
      });

      final sm2 = SpacedRepetitionService.calculateNextReview(
        rating: FlashcardRating.good,
        currentRepetitions: 0,
      );
      await LocalDbService.instance.updateFlashcardSm2(
        id: 'fc_sm2_1',
        masteryLevel: sm2.masteryLevel,
        intervalDays: sm2.intervalDays,
        repetitions: sm2.repetitions,
        easeFactor: sm2.easeFactor,
        nextReviewDate: sm2.nextReviewDate,
      );

      final rows = await db.query(
        'flashcards',
        where: 'id = ?',
        whereArgs: ['fc_sm2_1'],
      );
      expect(rows.single['interval_days'], sm2.intervalDays);
      expect(rows.single['repetitions'], 1);
      expect(rows.single['next_review_date'], isNotNull);
    });
  });

  group('Home Layout Customization Persistence & Presets', () {
    test('Saves presets, visibility toggles, widget order, pinned items & density', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = HomeLayoutRepository();
      final base = await repo.loadConfig(
        userId: 'u1',
        workspaceId: 'ws1',
        fallbackEducationLevel: 'university',
      );
      expect(base.preset, HomePreset.university);
      expect(base.density, HomeCardDensity.detailed);

      final edited = HomeLayoutConfig.forPreset(
        HomePreset.examCrunch,
        pinnedSubjectIds: const ['subj_os', 'subj_algo'],
      ).copyWith(
        density: HomeCardDensity.compact,
        pinnedQuickActions: const [QuickActionId.focusTimer, QuickActionId.askAi],
      );
      await repo.saveConfig(userId: 'u1', workspaceId: 'ws1', config: edited);

      final reloaded = await repo.loadConfig(userId: 'u1', workspaceId: 'ws1');
      expect(reloaded.preset, HomePreset.examCrunch);
      expect(reloaded.density, HomeCardDensity.compact);
      expect(reloaded.pinnedSubjectIds, ['subj_os', 'subj_algo']);
      expect(reloaded.isVisible(HomeWidgetId.classrooms), false);
      expect(
        reloaded.pinnedQuickActions,
        [QuickActionId.focusTimer, QuickActionId.askAi],
      );
    });
  });

  group('Timetable Import, Conflict Check & Upcoming Class Logic', () {
    test('Parses heuristic schedule text and JSON drafts before saving', () {
      final service = TimetableImportService();
      const sample = '''
Mon 09:00-10:00 Operating Systems | Room 204 | Dr. Sen
Mon 10:00-10:30 Morning Break
Tue 11:00 AM - 12:30 PM Algorithms Lab | Lab 3 | Prof. Lin
''';
      final drafts = service.parsePlainTextHeuristically(
        sample,
        userId: 'u1',
      );
      expect(drafts.length, 3);
      expect(drafts[0].title, 'Operating Systems');
      expect(drafts[0].dayOfWeek, 1);
      expect(drafts[0].startMinutes, 540);
      expect(drafts[0].endMinutes, 600);
      expect(drafts[0].room, '204');
      expect(drafts[1].entryType, TimetableEntryType.breakTime);
      expect(drafts[2].dayOfWeek, 2);
      expect(drafts[2].entryType, TimetableEntryType.lab);

      const fencedJson = '''
```json
[
  {"title":"Linear Algebra","entry_type":"class","day_of_week":3,"start_time":"08:30","end_time":"09:30","teacher_name":"Dr. Ray","room":"102"}
]
```
''';
      final fromJson = service.parseJsonEntries(fencedJson, userId: 'u1');
      expect(fromJson.length, 1);
      expect(fromJson.single.title, 'Linear Algebra');
      expect(fromJson.single.dayOfWeek, 3);
      expect(fromJson.single.startMinutes, 510);
    });

    test('Detects overlapping slots and finds next upcoming class', () {
      final repo = TimetableRepository();
      final now = DateTime.now();
      final monday10am = DateTime(2026, 11, 30, 10, 0); // Monday

      final slotA = TimetableEntry(
        id: 's1',
        userId: 'u1',
        title: 'Physics',
        dayOfWeek: 1,
        startMinutes: 9 * 60,
        endMinutes: 10 * 60 + 30,
        createdAt: now,
        updatedAt: now,
      );
      final slotOverlap = TimetableEntry(
        id: 's2',
        userId: 'u1',
        title: 'Chemistry',
        dayOfWeek: 1,
        startMinutes: 10 * 60,
        endMinutes: 11 * 60,
        createdAt: now,
        updatedAt: now,
      );
      final slotAfternoon = TimetableEntry(
        id: 's3',
        userId: 'u1',
        title: 'DBMS',
        dayOfWeek: 1,
        startMinutes: 14 * 60,
        endMinutes: 15 * 60,
        createdAt: now,
        updatedAt: now,
      );

      expect(repo.findConflicts(slotOverlap, [slotA, slotAfternoon]), hasLength(1));

      final live = repo.getNextUpcomingClass([slotA, slotAfternoon], now: monday10am);
      expect(live?.entry.id, 's1');
      expect(live?.isLiveNow, true);

      final later = repo.getNextUpcomingClass(
        [slotA, slotAfternoon],
        now: DateTime(2026, 11, 30, 11, 0),
      );
      expect(later?.entry.id, 's3');
      expect(later?.isLiveNow, false);
      expect(later?.minutesUntilStart, 180);
    });
  });

  group('Attendance, Tasks, Exams, Calendar Events, Sessions & Reminders', () {
    test('Attendance percentage & target recovery/safe-bunk math is accurate', () {
      final repo = AttendanceRepository();
      final now = DateTime.now();
      final sub = AcademicSubjectEntity(
        id: 'sub1',
        userId: 'u1',
        name: 'Operating Systems',
        targetAttendancePercent: 75,
        createdAt: now,
        updatedAt: now,
      );

      // 6 present, 4 absent (60%, target 75%) -> needs (0.75*10 - 6)/0.25 = 6 classes
      final records = <AttendanceRecord>[
        for (int i = 0; i < 6; i++)
          AttendanceRecord(
            id: 'p$i',
            userId: 'u1',
            subjectId: 'sub1',
            sessionDate: now,
            status: AttendanceStatus.present,
            createdAt: now,
            updatedAt: now,
          ),
        for (int i = 0; i < 4; i++)
          AttendanceRecord(
            id: 'a$i',
            userId: 'u1',
            subjectId: 'sub1',
            sessionDate: now,
            status: AttendanceStatus.absent,
            createdAt: now,
            updatedAt: now,
          ),
        AttendanceRecord(
          id: 'c1',
          userId: 'u1',
          subjectId: 'sub1',
          sessionDate: now,
          status: AttendanceStatus.cancelled,
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final summary = repo.computeSummaries(subjects: [sub], records: records).single;
      expect(summary.totalClasses, 10);
      expect(summary.cancelledClasses, 1);
      expect(summary.percentage, closeTo(60.0, 0.01));
      expect(summary.isBelowTarget, true);
      expect(summary.classesNeededForTarget, 6);
    });

    test('Exam prep plan persists day completion and updates exam syllabus %', () async {
      final repo = ExamPlannerRepository();
      final now = DateTime.now();
      final exam = ExamGoalItem(
        id: 'ex1',
        userId: 'u_exam',
        title: 'Midterm',
        subject: 'Algorithms',
        targetDate: now.add(const Duration(days: 4)),
        topics: const ['Sorting', 'Graphs', 'DP', 'Greedy'],
        createdAt: now,
      );
      await repo.saveExam(exam);
      final plan = repo.buildDeterministicPrepPlan(exam);
      await repo.savePrepPlan(exam: exam, plan: plan);

      final fetched = await repo.fetchPrepPlan('ex1');
      expect(fetched, isNotNull);
      expect(fetched!.items.length, 4);

      final modified = plan.items
          .asMap()
          .entries
          .map((e) => e.key == 0
              ? StudyPlanItem(
                  day: e.value.day,
                  topic: e.value.topic,
                  goal: e.value.goal,
                  suggestedActivity: e.value.suggestedActivity,
                  revisionCheckpoint: e.value.revisionCheckpoint,
                  isCompleted: true,
                )
              : e.value)
          .toList();
      await repo.savePrepPlan(
        exam: exam,
        plan: StudyPlan(
          id: plan.id,
          title: plan.title,
          subject: plan.subject,
          items: modified,
          totalDays: plan.totalDays,
        ),
      );

      final reloadedExams = await repo.fetchExams(userId: 'u_exam');
      expect(reloadedExams.single.syllabusPercent, 25);
    });

    test('Classroom assignment sync avoids duplicates, calendar merges & advisor computes workload', () async {
      final db = await LocalDbService.instance.database;
      final now = DateTime.now();
      await db.insert('classroom_items', {
        'id': 'cls_item_1',
        'classroom_id': 'c1',
        'type': 'assignment',
        'title': 'Compiler Design PA1',
        'due_date': now.add(const Duration(days: 1)).toIso8601String(),
        'creator_id': 'prof',
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });

      final taskRepo = TaskRepository();
      final firstInserted = await taskRepo.syncClassroomAssignments(userId: 'u_sync');
      final secondInserted = await taskRepo.syncClassroomAssignments(userId: 'u_sync');
      expect(firstInserted, greaterThanOrEqualTo(1));
      expect(secondInserted, 0);

      final tasks = await taskRepo.fetchTasks(userId: 'u_sync');
      expect(tasks.any((t) => t.title == 'Compiler Design PA1'), true);

      final sessionRepo = StudySessionRepository();
      await sessionRepo.logCompletedSession(
        userId: 'u_sync',
        title: 'Compilers Prep',
        plannedMinutes: 25,
        actualMinutes: 25,
      );
      final sessions = await sessionRepo.fetchSessions(userId: 'u_sync');
      expect(sessionRepo.calculateTodayMinutes(sessions), 25);

      final eventRepo = CalendarEventRepository();
      final ev = await eventRepo.saveEvent(
        AcademicEvent(
          id: 'ev1',
          userId: 'u_sync',
          title: 'Fall Break',
          eventType: AcademicEventType.holiday,
          startDate: DateTime(now.year, now.month, now.day),
          createdAt: now,
          updatedAt: now,
        ),
      );
      final calItems = buildCalendarItemsForDate(
        date: now,
        timetable: const [],
        exams: const [],
        tasks: tasks,
        events: [ev],
      );
      expect(calItems.any((i) => i.title == 'Fall Break'), true);

      final reminderRepo = ReminderRepository();
      final reminders1 = await reminderRepo.syncAutomaticReminders(
        userId: 'u_sync',
        tasks: tasks,
        exams: const [],
        events: [ev],
        attendanceSummaries: const [],
      );
      final reminders2 = await reminderRepo.syncAutomaticReminders(
        userId: 'u_sync',
        tasks: tasks,
        exams: const [],
        events: [ev],
        attendanceSummaries: const [],
      );
      expect(reminders1.length, reminders2.length);

      const advisor = SmartAcademicAdvisorService();
      final insight = advisor.analyze(
        tasks: tasks,
        exams: const [],
        attendanceRecords: const [],
        attendanceSummaries: const [],
        sessions: sessions,
        configuredDailyGoalMinutes: 120,
      );
      expect(insight.workloadScore, inInclusiveRange(10, 100));
      expect(insight.headline, isNotEmpty);
    });
  });
}
