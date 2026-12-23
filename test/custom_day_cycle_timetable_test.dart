import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/calendar/presentation/providers/calendar_provider.dart';
import 'package:study_vault/features/dashboard/presentation/widgets/up_next_class_card.dart';
import 'package:study_vault/features/planner/data/repositories/timetable_repository.dart';
import 'package:study_vault/features/planner/domain/models/academic_event.dart';
import 'package:study_vault/features/planner/domain/models/timetable_entry.dart';
import 'package:study_vault/features/planner/domain/models/timetable_schedule_config.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
import 'package:study_vault/features/planner/presentation/providers/timetable_schedule_provider.dart';
import 'package:study_vault/features/planner/presentation/widgets/timetable_entry_editor_sheet.dart';
import 'package:study_vault/features/planner/presentation/widgets/timetable_tab_view.dart';
import 'package:study_vault/features/tasks/domain/models/academic_task.dart';

class _FakeTimetableNotifier extends TimetableNotifier {
  final List<TimetableEntry> _seed;

  _FakeTimetableNotifier(this._seed)
      : super(
          repo: _NoopTimetableRepository(),
          userId: 'test-user',
        ) {
    state = AsyncValue.data(_seed);
  }

  @override
  Future<void> refresh() async {
    state = AsyncValue.data(_seed);
  }
}

class _NoopTimetableRepository extends TimetableRepository {
  @override
  Future<List<TimetableEntry>> fetchEntries({
    required String userId,
    String? workspaceId,
    String? academicPeriodId,
  }) async =>
      const [];
}

class _FakeAcademicWorkspaceNotifier extends StateNotifier<AcademicWorkspaceState>
    implements AcademicWorkspaceNotifier {
  _FakeAcademicWorkspaceNotifier() : super(const AcademicWorkspaceState());

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

TimetableEntry _slot({
  required String id,
  required String title,
  required int day,
  required int startMinutes,
  required int endMinutes,
  TimetableEntryType type = TimetableEntryType.classSession,
  String? room,
}) {
  final now = DateTime(2026, 12, 21, 9, 0);
  return TimetableEntry(
    id: id,
    userId: 'test-user',
    title: title,
    entryType: type,
    dayOfWeek: day,
    startMinutes: startMinutes,
    endMinutes: endMinutes,
    room: room,
    createdAt: now,
    updatedAt: now,
  );
}

Widget _wrapTestApp(
  Widget child, {
  List<Override> overrides = const [],
  Size? surfaceSize,
}) {
  return ProviderScope(
    overrides: overrides,
    child: PersonalizationScope(
      personalization: const AppPersonalization(),
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: MediaQueryData(
            size: surfaceSize ?? const Size(390, 844),
          ),
          child: AppGlassBackdrop(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: child,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('TimetableScheduleConfig', () {
    test('defaults and JSON round-trip preserve all fields', () {
      const defaults = TimetableScheduleConfig();
      expect(defaults.mode, ScheduleMode.weekdays);
      expect(defaults.customDayLabels, ['Day 1', 'Day 2', 'Day 3', 'Day 4', 'Day 5', 'Day 6']);
      expect(defaults.activeDayIndex, 1);
      expect(defaults.dayCount, 7);

      const custom = TimetableScheduleConfig(
        mode: ScheduleMode.dayOrder,
        customDayLabels: ['Day 1', 'Day 2 • Lab', 'Shift A'],
        activeDayIndex: 2,
      );
      final roundTrip = TimetableScheduleConfig.fromJsonString(custom.toJsonString());
      expect(roundTrip, custom);
      expect(roundTrip.isDayOrder, isTrue);
      expect(roundTrip.dayCount, 3);
      expect(roundTrip.labelForDay(2), 'Day 2 • Lab');
      expect(roundTrip.labelForDay(3, short: true), 'Shift A');
      expect(roundTrip.labelForDay(9), 'Day 9');
      expect(
        TimetableEntry.dayLabel(2, config: roundTrip),
        'Day 2 • Lab',
      );
      expect(
        TimetableEntry.dayLabel(2, short: true),
        'Tue',
      );
    });

    test('handles corrupt JSON, empty labels, and out-of-range activeDayIndex', () {
      final fromBad = TimetableScheduleConfig.fromJsonString('{bad json');
      expect(fromBad, const TimetableScheduleConfig());

      final sanitized = TimetableScheduleConfig.fromJson({
        'mode': 'dayOrder',
        'custom_day_labels': ['   ', ''],
        'active_day_index': 99,
      });
      expect(sanitized.customDayLabels, TimetableScheduleConfig.defaultDayLabels);
      expect(sanitized.clampedActiveDayIndex, 6);
    });

    test('suggestNextLabel avoids duplicates after middle removal', () {
      const config = TimetableScheduleConfig(
        mode: ScheduleMode.dayOrder,
        customDayLabels: ['Day 1', 'Day 3'],
      );
      expect(config.suggestNextLabel(), 'Day 4');
    });
  });

  group('TimetableScheduleNotifier', () {
    test('add, rename, remove, reorder, and wrap activeDayIndex', () async {
      final notifier = TimetableScheduleNotifier();

      await notifier.setMode(ScheduleMode.dayOrder);
      expect(notifier.state.isDayOrder, isTrue);

      final day7 = await notifier.addDay();
      expect(day7, 7);
      expect(notifier.state.customDayLabels.last, 'Day 7');

      final shiftIdx = await notifier.addDay(label: '  Shift A  ');
      expect(shiftIdx, 8);
      expect(notifier.state.customDayLabels.last, 'Shift A');

      final renamed = await notifier.renameDay(2, 'Day 2 • Lab');
      expect(renamed, isTrue);
      expect(notifier.state.labelForDay(2), 'Day 2 • Lab');

      final blankRename = await notifier.renameDay(2, '   ');
      expect(blankRename, isFalse);
      expect(notifier.state.labelForDay(2), 'Day 2 • Lab');

      await notifier.setActiveDay(2);
      // Move 'Day 2 • Lab' (index 1) to index 0 -> active day stays anchored to it (slot 1).
      await notifier.reorderDay(1, 0);
      expect(notifier.state.labelForDay(1), 'Day 2 • Lab');
      expect(notifier.state.clampedActiveDayIndex, 1);

      // Move back to index 1 so removing day 1 decrements activeDayIndex to 1.
      await notifier.reorderDay(0, 1);
      expect(notifier.state.clampedActiveDayIndex, 2);
      final removed = await notifier.removeDay(1);
      expect(removed, isTrue);
      expect(notifier.state.clampedActiveDayIndex, 1);
      expect(notifier.state.labelForDay(1), 'Day 2 • Lab');

      // Advance wraps from last day back to 1.
      final count = notifier.state.customDayLabels.length;
      await notifier.setActiveDay(count);
      final wrapped = await notifier.advanceToNextDay();
      expect(wrapped, 1);
      expect(notifier.state.clampedActiveDayIndex, 1);

      // Persists to SharedPreferences.
      final reloaded = TimetableScheduleNotifier();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(reloaded.state.mode, ScheduleMode.dayOrder);
      expect(reloaded.state.labelForDay(1), 'Day 2 • Lab');

      // Cannot remove below 1 day.
      while (notifier.state.customDayLabels.length > 1) {
        await notifier.removeDay(notifier.state.customDayLabels.length);
      }
      expect(await notifier.removeDay(1), isFalse);
      expect(notifier.state.customDayLabels.length, 1);
    });
  });

  group('Active Day Order integration', () {
    test('computeNextUpcomingClassForSlot respects daySlot and skips breaks', () {
      final entries = [
        _slot(id: '1', title: 'Monday Math', day: 1, startMinutes: 540, endMinutes: 600),
        _slot(id: 'b', title: 'Break', day: 2, startMinutes: 600, endMinutes: 620, type: TimetableEntryType.breakTime),
        _slot(id: '2', title: 'Day 2 Physics', day: 2, startMinutes: 630, endMinutes: 690),
        _slot(id: '3', title: 'Day 2 Chemistry', day: 2, startMinutes: 720, endMinutes: 780),
      ];

      final at1005 = DateTime(2026, 12, 21, 10, 5); // Monday 10:05 AM
      final next = computeNextUpcomingClassForSlot(
        entries: entries,
        daySlot: 2,
        now: at1005,
      );
      expect(next, isNotNull);
      expect(next!.entry.title, 'Day 2 Physics');
      expect(next.isLiveNow, isFalse);
      expect(next.minutesUntilStart, 25);

      final at1045 = DateTime(2026, 12, 21, 10, 45);
      final live = computeNextUpcomingClassForSlot(
        entries: entries,
        daySlot: 2,
        now: at1045,
      );
      expect(live, isNotNull);
      expect(live!.isLiveNow, isTrue);
      expect(live.minutesRemaining, 45);
    });

    test('nextUpcomingClassProvider switches classes based on activeDayIndex in dayOrder mode', () async {
      final now = DateTime.now();
      final futureStart = (now.hour * 60 + now.minute + 30).clamp(0, 1400);
      final futureEnd = (futureStart + 45).clamp(1, 1439);
      // Only run timing assertion if there's room left today; otherwise use a live window.
      final useLive = futureEnd <= futureStart;
      final start = useLive ? (now.hour * 60 + now.minute - 5).clamp(0, 1430) : futureStart;
      final end = useLive ? (start + 30).clamp(1, 1439) : futureEnd;

      final entries = [
        _slot(id: 'd1', title: 'Day 1 Algorithms', day: 1, startMinutes: start, endMinutes: end),
        _slot(id: 'd2', title: 'Day 2 Networks', day: 2, startMinutes: start, endMinutes: end),
      ];

      final scheduleNotifier = TimetableScheduleNotifier(
        const TimetableScheduleConfig(
          mode: ScheduleMode.dayOrder,
          activeDayIndex: 2,
        ),
      );
      final container = ProviderContainer(
        overrides: [
          timetableProvider.overrideWith((_) => _FakeTimetableNotifier(entries)),
          timetableScheduleProvider.overrideWith((_) => scheduleNotifier),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(nextUpcomingClassProvider)?.entry.title, 'Day 2 Networks');

      await scheduleNotifier.setActiveDay(1);
      expect(container.read(nextUpcomingClassProvider)?.entry.title, 'Day 1 Algorithms');
    });

    test('buildCalendarItemsForDate honors overrideDaySlot and includeTimetable', () {
      final monday = DateTime(2026, 12, 21); // weekday == 1
      final entries = [
        _slot(id: 'd1', title: 'Weekday Mon Slot', day: 1, startMinutes: 540, endMinutes: 600),
        _slot(id: 'd3', title: 'Cycle Day 3 Slot', day: 3, startMinutes: 600, endMinutes: 660),
      ];
      final events = [
        AcademicEvent(
          id: 'ev1',
          userId: 'test-user',
          title: 'Seminar',
          startDate: monday,
          createdAt: monday,
          updatedAt: monday,
        ),
      ];
      final tasks = [
        AcademicTask(
          id: 't1',
          userId: 'test-user',
          title: 'Submit Lab',
          dueDate: monday,
          createdAt: monday,
          updatedAt: monday,
        ),
      ];

      final dayOrderToday = buildCalendarItemsForDate(
        date: monday,
        timetable: entries,
        exams: const [],
        tasks: tasks,
        events: events,
        overrideDaySlot: 3,
      );
      expect(dayOrderToday.any((i) => i.title == 'Cycle Day 3 Slot'), isTrue);
      expect(dayOrderToday.any((i) => i.title == 'Weekday Mon Slot'), isFalse);

      final dayOrderOtherDay = buildCalendarItemsForDate(
        date: monday,
        timetable: entries,
        exams: const [],
        tasks: tasks,
        events: events,
        includeTimetable: false,
      );
      expect(dayOrderOtherDay.any((i) => i.title == 'Weekday Mon Slot'), isFalse);
      expect(dayOrderOtherDay.any((i) => i.title == 'Seminar'), isTrue);
      expect(dayOrderOtherDay.any((i) => i.title == 'Submit Lab'), isTrue);
    });
  });

  group('Timetable widgets', () {
    testWidgets('TimetableTabView switches Weekdays <-> Day Order, adds Day 7, advances active day, and shows custom labels', (tester) async {
      final scheduleNotifier = TimetableScheduleNotifier();
      await tester.pumpWidget(
        _wrapTestApp(
          const TimetableTabView(),
          surfaceSize: const Size(360, 800),
          overrides: [
            timetableProvider.overrideWith((_) => _FakeTimetableNotifier(const [])),
            timetableScheduleProvider.overrideWith((_) => scheduleNotifier),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Default Weekdays mode.
      expect(find.text('Mon'), findsOneWidget);
      expect(find.text('Day Order'), findsOneWidget);

      // Switch to Day Order.
      await tester.tap(find.text('Day Order'));
      await tester.pumpAndSettle();

      expect(find.text('Today: Day 1'), findsOneWidget);
      expect(find.text('Day 1'), findsOneWidget);
      expect(find.text('Day 2'), findsOneWidget);
      expect(find.text('No classes for Day 1'), findsOneWidget);

      // Select Day 2 -> empty state reflects Day 2.
      await tester.tap(find.text('Day 2'));
      await tester.pumpAndSettle();
      expect(find.text('No classes for Day 2'), findsOneWidget);

      // Advance Today from Day 1 -> Day 2.
      await tester.tap(find.text('Next Day'));
      await tester.pumpAndSettle();
      expect(find.text('Today: Day 2'), findsOneWidget);

      // Quick + Day chip adds Day 7 and selects it.
      await tester.scrollUntilVisible(
        find.text('Day'),
        120,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
        ),
      );
      await tester.tap(find.text('Day'));
      await tester.pumpAndSettle();
      expect(find.text('No classes for Day 7'), findsOneWidget);

      // Custom renamed label updates immediately.
      await scheduleNotifier.renameDay(2, 'Day 2 • Lab');
      await tester.pumpAndSettle();
      expect(find.text('Today: Day 2 • Lab'), findsOneWidget);
      expect(find.text('Day 2 • Lab'), findsOneWidget);

      // Open Customize Timetable sheet via tune icon button.
      await tester.tap(find.byTooltip('Customize schedule'));
      await tester.pumpAndSettle();
      expect(find.text('Customize Timetable'), findsOneWidget);
      expect(find.text('CYCLE DAYS (7)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('UpNextClassCard displays active Day label badge in dayOrder mode', (tester) async {
      final now = DateTime.now();
      final start = (now.hour * 60 + now.minute - 5).clamp(0, 1400);
      final end = (start + 45).clamp(1, 1439);
      final scheduleNotifier = TimetableScheduleNotifier(
        const TimetableScheduleConfig(
          mode: ScheduleMode.dayOrder,
          customDayLabels: ['Day 1', 'Day 2 • Lab'],
          activeDayIndex: 2,
        ),
      );
      final entries = [
        _slot(id: 'c1', title: 'Operating Systems', day: 2, startMinutes: start, endMinutes: end, room: 'B204'),
      ];

      await tester.pumpWidget(
        _wrapTestApp(
          const UpNextClassCard(),
          overrides: [
            timetableProvider.overrideWith((_) => _FakeTimetableNotifier(entries)),
            timetableScheduleProvider.overrideWith((_) => scheduleNotifier),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Day 2 • Lab'), findsOneWidget);
      expect(find.text('Operating Systems'), findsOneWidget);
    });

    testWidgets('TimetableEntryEditorSheet shows Cycle Day picker with custom labels in dayOrder mode', (tester) async {
      final scheduleNotifier = TimetableScheduleNotifier(
        const TimetableScheduleConfig(
          mode: ScheduleMode.dayOrder,
          customDayLabels: ['Day 1', 'Day 2 • Lab', 'Shift A'],
          activeDayIndex: 2,
        ),
      );

      await tester.pumpWidget(
        _wrapTestApp(
          const SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: TimetableEntryEditorSheet(initialDay: 2),
          ),
          overrides: [
            timetableProvider.overrideWith((_) => _FakeTimetableNotifier(const [])),
            timetableScheduleProvider.overrideWith((_) => scheduleNotifier),
            academicWorkspaceProvider.overrideWith(
              (_) => _FakeAcademicWorkspaceNotifier(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cycle Day'), findsOneWidget);
      expect(find.text('Repeats every cycle'), findsOneWidget);
      expect(find.text('Day 2 • Lab'), findsOneWidget);
    });
  });
}
