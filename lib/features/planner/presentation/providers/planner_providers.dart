import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/providers/ai_providers.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:study_vault/features/tasks/presentation/providers/tasks_provider.dart';
import 'package:uuid/uuid.dart';
import '../../data/repositories/attendance_repository.dart';
import '../../data/repositories/calendar_event_repository.dart';
import '../../data/repositories/exam_planner_repository.dart';
import '../../data/repositories/reminder_repository.dart';
import '../../data/repositories/study_session_repository.dart';
import '../../data/repositories/timetable_repository.dart';
import '../../data/services/smart_academic_advisor_service.dart';
import '../../data/services/timetable_import_service.dart';
import '../../domain/models/academic_event.dart';
import '../../domain/models/attendance_record.dart';
import '../../domain/models/exam_goal_item.dart';
import '../../domain/models/reminder_item.dart';
import '../../domain/models/study_session.dart';
import '../../domain/models/timetable_entry.dart';
import 'timetable_schedule_provider.dart';

final timetableRepositoryProvider = Provider<TimetableRepository>((ref) {
  return TimetableRepository();
});

final calendarEventRepositoryProvider = Provider<CalendarEventRepository>((ref) {
  return CalendarEventRepository();
});

final studySessionRepositoryProvider = Provider<StudySessionRepository>((ref) {
  return StudySessionRepository();
});

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository();
});

final examPlannerRepositoryProvider = Provider<ExamPlannerRepository>((ref) {
  return ExamPlannerRepository();
});

final reminderRepositoryProvider = Provider<ReminderRepository>((ref) {
  return ReminderRepository();
});

final timetableImportServiceProvider = Provider<TimetableImportService>((ref) {
  final llm = ref.watch(llmServiceProvider);
  return TimetableImportService(llmService: llm);
});

final smartAcademicAdvisorProvider = Provider<SmartAcademicAdvisorService>((ref) {
  return const SmartAcademicAdvisorService();
});

// ============================================================================
// 1. TIMETABLE NOTIFIER
// ============================================================================

class TimetableNotifier extends StateNotifier<AsyncValue<List<TimetableEntry>>> {
  final TimetableRepository _repo;
  final String _userId;
  final String? _workspaceId;
  final String? _periodId;
  final Uuid _uuid = const Uuid();

  TimetableNotifier({
    required this._repo,
    required this._userId,
    this._workspaceId,
    this._periodId,
  }) : super(const AsyncValue.loading()) {
    refresh();
  }

  Future<void> refresh() async {
    try {
      final list = await _repo.fetchEntries(
        userId: _userId,
        workspaceId: _workspaceId,
      );
      if (mounted) state = AsyncValue.data(list);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<TimetableEntry> saveSlot({
    String? id,
    String? subjectId,
    required String title,
    TimetableEntryType entryType = TimetableEntryType.classSession,
    required int dayOfWeek,
    required int startMinutes,
    required int endMinutes,
    String? teacherName,
    String? room,
    bool isRecurring = true,
    String? specificDate,
    String? colorHex,
    String? notes,
  }) async {
    final now = DateTime.now();
    final entry = TimetableEntry(
      id: id ?? _uuid.v4(),
      userId: _userId,
      workspaceId: _workspaceId,
      academicPeriodId: _periodId,
      subjectId: subjectId,
      title: title.trim(),
      entryType: entryType,
      dayOfWeek: dayOfWeek,
      startMinutes: startMinutes,
      endMinutes: endMinutes,
      teacherName: teacherName?.trim().isEmpty == true ? null : teacherName?.trim(),
      room: room?.trim().isEmpty == true ? null : room?.trim(),
      isRecurring: isRecurring,
      specificDate: specificDate,
      colorHex: colorHex,
      notes: notes,
      createdAt: now,
      updatedAt: now,
    );
    final saved = await _repo.saveEntry(entry);
    await refresh();
    return saved;
  }

  Future<void> saveImportedEntries(
    List<TimetableEntry> entries, {
    bool replaceExisting = false,
  }) async {
    if (replaceExisting) {
      await _repo.clearWorkspaceTimetable(
        userId: _userId,
        workspaceId: _workspaceId,
      );
    }
    final normalized = entries
        .map((e) => e.copyWith(
              userId: _userId,
              workspaceId: _workspaceId ?? e.workspaceId,
              academicPeriodId: _periodId ?? e.academicPeriodId,
            ))
        .toList();
    await _repo.saveBatch(normalized);
    await refresh();
  }

  Future<void> deleteSlot(String entryId) async {
    await _repo.deleteEntry(entryId);
    await refresh();
  }

  /// Keeps existing timetable entries aligned when a Day-Order slot is removed.
  ///
  /// Slots on [removedDay] are reassigned to [reassignToDay] (adjusted for the
  /// shifted index) or soft-deleted when [reassignToDay] is null. Slots after
  /// [removedDay] shift down by 1 so they stay attached to their renamed labels.
  Future<void> remapDaysAfterRemoval({
    required int removedDay,
    int? reassignToDay,
  }) async {
    final current = state.valueOrNull ?? const <TimetableEntry>[];
    final updates = <TimetableEntry>[];
    final toDelete = <String>[];

    for (final entry in current) {
      if (entry.dayOfWeek == removedDay) {
        if (reassignToDay == null) {
          toDelete.add(entry.id);
        } else {
          final target =
              reassignToDay > removedDay ? reassignToDay - 1 : reassignToDay;
          updates.add(entry.copyWith(dayOfWeek: target < 1 ? 1 : target));
        }
      } else if (entry.dayOfWeek > removedDay) {
        updates.add(entry.copyWith(dayOfWeek: entry.dayOfWeek - 1));
      }
    }

    for (final id in toDelete) {
      await _repo.deleteEntry(id);
    }
    if (updates.isNotEmpty) {
      await _repo.saveBatch(updates);
    }
    if (toDelete.isNotEmpty || updates.isNotEmpty) {
      await refresh();
    }
  }

  /// Remaps timetable slot indices after a normalized 0-based cycle reorder.
  Future<void> remapDaysAfterReorder({
    required int fromIndex,
    required int toIndex,
    required int dayCount,
  }) async {
    if (fromIndex == toIndex ||
        fromIndex < 0 ||
        toIndex < 0 ||
        fromIndex >= dayCount ||
        toIndex >= dayCount) {
      return;
    }
    final order = List<int>.generate(dayCount, (i) => i + 1);
    final moved = order.removeAt(fromIndex);
    order.insert(toIndex, moved);
    final newSlotForOld = <int, int>{
      for (var i = 0; i < order.length; i++) order[i]: i + 1,
    };

    final current = state.valueOrNull ?? const <TimetableEntry>[];
    final updates = <TimetableEntry>[];
    for (final entry in current) {
      final mapped = newSlotForOld[entry.dayOfWeek];
      if (mapped != null && mapped != entry.dayOfWeek) {
        updates.add(entry.copyWith(dayOfWeek: mapped));
      }
    }
    if (updates.isNotEmpty) {
      await _repo.saveBatch(updates);
      await refresh();
    }
  }
}

final timetableProvider =
    StateNotifierProvider<TimetableNotifier, AsyncValue<List<TimetableEntry>>>((ref) {
  final repo = ref.watch(timetableRepositoryProvider);
  final userId = ref.watch(authControllerProvider.select((s) => s.userId ?? 'guest'));
  final ws = ref.watch(academicWorkspaceProvider.select((s) => s.activeWorkspace));
  final period = ref.watch(academicWorkspaceProvider.select((s) => s.selectedPeriod ?? s.currentPeriod));
  return TimetableNotifier(
    repo: repo,
    userId: userId,
    workspaceId: ws?.id,
    periodId: period?.id,
  );
});

/// Finds the live or next upcoming class for an explicit 1-based [daySlot].
NextClassInfo? computeNextUpcomingClassForSlot({
  required List<TimetableEntry> entries,
  required int daySlot,
  DateTime? now,
}) {
  final ref = now ?? DateTime.now();
  final currentMinutes = ref.hour * 60 + ref.minute;
  final dayClasses = entries
      .where((e) =>
          e.dayOfWeek == daySlot && e.entryType != TimetableEntryType.breakTime)
      .toList()
    ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

  for (final cls in dayClasses) {
    if (currentMinutes >= cls.startMinutes && currentMinutes < cls.endMinutes) {
      return NextClassInfo(
        entry: cls,
        isLiveNow: true,
        minutesUntilStart: 0,
        minutesRemaining: cls.endMinutes - currentMinutes,
      );
    }
    if (cls.startMinutes > currentMinutes) {
      return NextClassInfo(
        entry: cls,
        isLiveNow: false,
        minutesUntilStart: cls.startMinutes - currentMinutes,
        minutesRemaining: cls.durationMinutes,
      );
    }
  }
  return null;
}

final nextUpcomingClassProvider = Provider<NextClassInfo?>((ref) {
  final repo = ref.watch(timetableRepositoryProvider);
  final entries = ref.watch(timetableProvider).valueOrNull ?? const [];
  final scheduleConfig = ref.watch(timetableScheduleProvider);
  if (!scheduleConfig.isDayOrder) {
    return repo.getNextUpcomingClass(entries);
  }
  return computeNextUpcomingClassForSlot(
    entries: entries,
    daySlot: scheduleConfig.clampedActiveDayIndex,
  );
});

// ============================================================================
// 2. EXAMS NOTIFIER
// ============================================================================

class ExamsNotifier extends StateNotifier<AsyncValue<List<ExamGoalItem>>> {
  final ExamPlannerRepository _repo;
  final String _userId;
  final String? _workspaceId;
  final String? _periodId;
  final Uuid _uuid = const Uuid();

  ExamsNotifier({
    required this._repo,
    required this._userId,
    this._workspaceId,
    this._periodId,
  }) : super(const AsyncValue.loading()) {
    refresh();
  }

  Future<void> refresh() async {
    try {
      final list = await _repo.fetchExams(userId: _userId, workspaceId: _workspaceId);
      if (mounted) state = AsyncValue.data(list);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<ExamGoalItem> createOrUpdateExam({
    String? id,
    String? subjectId,
    required String title,
    required String subject,
    required DateTime targetDate,
    String? examTime,
    String? room,
    String? difficulty,
    String? dailyStudyTime,
    List<String> topics = const [],
    int syllabusPercent = 0,
    int reminderDaysBefore = 3,
    String? notes,
  }) async {
    final now = DateTime.now();
    final exam = ExamGoalItem(
      id: id ?? _uuid.v4(),
      userId: _userId,
      workspaceId: _workspaceId,
      academicPeriodId: _periodId,
      subjectId: subjectId,
      title: title.trim(),
      subject: subject.trim(),
      targetDate: targetDate,
      examTime: examTime,
      room: room,
      difficulty: difficulty,
      dailyStudyTime: dailyStudyTime,
      topics: topics,
      syllabusPercent: syllabusPercent,
      reminderDaysBefore: reminderDaysBefore,
      notes: notes,
      createdAt: now,
    );
    final saved = await _repo.saveExam(exam);
    await refresh();
    return saved;
  }

  Future<void> toggleCompleted(ExamGoalItem exam) async {
    await _repo.markExamCompleted(exam.id, !exam.isCompleted);
    await refresh();
  }

  Future<void> deleteExam(String examId) async {
    await _repo.deleteExam(examId);
    await refresh();
  }

  Future<void> savePrepPlan(ExamGoalItem exam, StudyPlan plan) async {
    await _repo.savePrepPlan(exam: exam, plan: plan);
    await refresh();
  }
}

final examsProvider =
    StateNotifierProvider<ExamsNotifier, AsyncValue<List<ExamGoalItem>>>((ref) {
  final repo = ref.watch(examPlannerRepositoryProvider);
  final userId = ref.watch(authControllerProvider.select((s) => s.userId ?? 'guest'));
  final ws = ref.watch(academicWorkspaceProvider.select((s) => s.activeWorkspace));
  final period = ref.watch(academicWorkspaceProvider.select((s) => s.selectedPeriod ?? s.currentPeriod));
  return ExamsNotifier(
    repo: repo,
    userId: userId,
    workspaceId: ws?.id,
    periodId: period?.id,
  );
});

// ============================================================================
// 3. CALENDAR EVENTS & MILESTONES NOTIFIER
// ============================================================================

class AcademicEventsNotifier extends StateNotifier<AsyncValue<List<AcademicEvent>>> {
  final CalendarEventRepository _repo;
  final String _userId;
  final String? _workspaceId;
  final String? _periodId;
  final Uuid _uuid = const Uuid();

  AcademicEventsNotifier({
    required this._repo,
    required this._userId,
    this._workspaceId,
    this._periodId,
  }) : super(const AsyncValue.loading()) {
    refresh();
  }

  Future<void> refresh() async {
    try {
      final list = await _repo.fetchEvents(userId: _userId, workspaceId: _workspaceId);
      if (mounted) state = AsyncValue.data(list);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<AcademicEvent> addEvent({
    required String title,
    AcademicEventType eventType = AcademicEventType.event,
    required DateTime startDate,
    DateTime? endDate,
    bool isAllDay = true,
    String? subjectId,
    DateTime? reminderAt,
    String? colorHex,
    String? notes,
  }) async {
    final now = DateTime.now();
    final event = AcademicEvent(
      id: _uuid.v4(),
      userId: _userId,
      workspaceId: _workspaceId,
      academicPeriodId: _periodId,
      subjectId: subjectId,
      title: title.trim(),
      eventType: eventType,
      startDate: startDate,
      endDate: endDate,
      isAllDay: isAllDay,
      reminderAt: reminderAt,
      colorHex: colorHex,
      notes: notes,
      createdAt: now,
      updatedAt: now,
    );
    final saved = await _repo.saveEvent(event);
    await refresh();
    return saved;
  }

  Future<void> deleteEvent(String id) async {
    await _repo.deleteEvent(id);
    await refresh();
  }
}

final academicEventsProvider =
    StateNotifierProvider<AcademicEventsNotifier, AsyncValue<List<AcademicEvent>>>((ref) {
  final repo = ref.watch(calendarEventRepositoryProvider);
  final userId = ref.watch(authControllerProvider.select((s) => s.userId ?? 'guest'));
  final ws = ref.watch(academicWorkspaceProvider.select((s) => s.activeWorkspace));
  final period = ref.watch(academicWorkspaceProvider.select((s) => s.selectedPeriod ?? s.currentPeriod));
  return AcademicEventsNotifier(
    repo: repo,
    userId: userId,
    workspaceId: ws?.id,
    periodId: period?.id,
  );
});

// ============================================================================
// 4. STUDY SESSIONS NOTIFIER
// ============================================================================

class StudySessionsNotifier extends StateNotifier<AsyncValue<List<StudySession>>> {
  final StudySessionRepository _repo;
  final String _userId;
  final String? _workspaceId;
  final String? _periodId;

  StudySessionsNotifier({
    required this._repo,
    required this._userId,
    this._workspaceId,
    this._periodId,
  }) : super(const AsyncValue.loading()) {
    refresh();
  }

  Future<void> refresh() async {
    try {
      final list = await _repo.fetchSessions(
        userId: _userId,
        workspaceId: _workspaceId,
        lastDays: 30,
      );
      if (mounted) state = AsyncValue.data(list);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<StudySession> logCompleted({
    String? subjectId,
    String? taskId,
    required String title,
    StudySessionType sessionType = StudySessionType.pomodoro,
    required int plannedMinutes,
    required int actualMinutes,
    String? notes,
  }) async {
    final saved = await _repo.logCompletedSession(
      userId: _userId,
      workspaceId: _workspaceId,
      academicPeriodId: _periodId,
      subjectId: subjectId,
      taskId: taskId,
      title: title,
      sessionType: sessionType,
      plannedMinutes: plannedMinutes,
      actualMinutes: actualMinutes,
      notes: notes,
    );
    await refresh();
    return saved;
  }

  Future<void> deleteSession(String id) async {
    await _repo.deleteSession(id);
    await refresh();
  }
}

final studySessionsProvider =
    StateNotifierProvider<StudySessionsNotifier, AsyncValue<List<StudySession>>>((ref) {
  final repo = ref.watch(studySessionRepositoryProvider);
  final userId = ref.watch(authControllerProvider.select((s) => s.userId ?? 'guest'));
  final ws = ref.watch(academicWorkspaceProvider.select((s) => s.activeWorkspace));
  final period = ref.watch(academicWorkspaceProvider.select((s) => s.selectedPeriod ?? s.currentPeriod));
  return StudySessionsNotifier(
    repo: repo,
    userId: userId,
    workspaceId: ws?.id,
    periodId: period?.id,
  );
});

final todayStudyMinutesProvider = Provider<int>((ref) {
  final repo = ref.watch(studySessionRepositoryProvider);
  final sessions = ref.watch(studySessionsProvider).valueOrNull ?? const [];
  return repo.calculateTodayMinutes(sessions);
});

// ============================================================================
// 5. ATTENDANCE NOTIFIER
// ============================================================================

class AttendanceNotifier extends StateNotifier<AsyncValue<List<AttendanceRecord>>> {
  final AttendanceRepository _repo;
  final String _userId;
  final String? _workspaceId;
  final String? _periodId;

  AttendanceNotifier({
    required this._repo,
    required this._userId,
    this._workspaceId,
    this._periodId,
  }) : super(const AsyncValue.loading()) {
    refresh();
  }

  Future<void> refresh() async {
    try {
      final list = await _repo.fetchRecords(userId: _userId, workspaceId: _workspaceId);
      if (mounted) state = AsyncValue.data(list);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> mark({
    required String subjectId,
    String? timetableEntryId,
    DateTime? sessionDate,
    required AttendanceStatus status,
    String? notes,
  }) async {
    await _repo.markAttendance(
      userId: _userId,
      workspaceId: _workspaceId,
      academicPeriodId: _periodId,
      subjectId: subjectId,
      timetableEntryId: timetableEntryId,
      sessionDate: sessionDate ?? DateTime.now(),
      status: status,
      notes: notes,
    );
    await refresh();
  }

  Future<void> deleteRecord(String id) async {
    await _repo.deleteRecord(id);
    await refresh();
  }
}

final attendanceProvider =
    StateNotifierProvider<AttendanceNotifier, AsyncValue<List<AttendanceRecord>>>((ref) {
  final repo = ref.watch(attendanceRepositoryProvider);
  final userId = ref.watch(authControllerProvider.select((s) => s.userId ?? 'guest'));
  final ws = ref.watch(academicWorkspaceProvider.select((s) => s.activeWorkspace));
  final period = ref.watch(academicWorkspaceProvider.select((s) => s.selectedPeriod ?? s.currentPeriod));
  return AttendanceNotifier(
    repo: repo,
    userId: userId,
    workspaceId: ws?.id,
    periodId: period?.id,
  );
});

final subjectAttendanceSummariesProvider = Provider<List<SubjectAttendanceSummary>>((ref) {
  final repo = ref.watch(attendanceRepositoryProvider);
  final subjects = ref.watch(academicWorkspaceProvider.select((s) => s.subjects));
  final records = ref.watch(attendanceProvider).valueOrNull ?? const [];
  return repo.computeSummaries(subjects: subjects, records: records);
});

// ============================================================================
// 6. REMINDERS CENTER NOTIFIER
// ============================================================================

class RemindersNotifier extends StateNotifier<AsyncValue<List<ReminderItem>>> {
  final ReminderRepository _repo;
  final String _userId;

  RemindersNotifier({
    required this._repo,
    required this._userId,
  }) : super(const AsyncValue.loading()) {
    refresh();
  }

  Future<void> refresh({Ref? ref}) async {
    try {
      final list = await _repo.fetchReminders(userId: _userId);
      if (mounted) state = AsyncValue.data(list);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> syncFromAcademicState({
    required List<dynamic> tasks,
    required List<ExamGoalItem> exams,
    required List<AcademicEvent> events,
    required List<SubjectAttendanceSummary> attendanceSummaries,
  }) async {
    try {
      final list = await _repo.syncAutomaticReminders(
        userId: _userId,
        tasks: tasks.cast(),
        exams: exams,
        events: events,
        attendanceSummaries: attendanceSummaries,
      );
      if (mounted) state = AsyncValue.data(list);
    } catch (_) {}
  }

  Future<void> markRead(String id) async {
    await _repo.markRead(id);
    await refresh();
  }

  Future<void> markAllRead() async {
    await _repo.markAllRead(_userId);
    await refresh();
  }

  Future<void> dismiss(String id) async {
    await _repo.dismissReminder(id);
    await refresh();
  }
}

final remindersProvider =
    StateNotifierProvider<RemindersNotifier, AsyncValue<List<ReminderItem>>>((ref) {
  final repo = ref.watch(reminderRepositoryProvider);
  final userId = ref.watch(authControllerProvider.select((s) => s.userId ?? 'guest'));
  final notifier = RemindersNotifier(repo: repo, userId: userId);

  final tasks = ref.watch(tasksProvider).tasks;
  final exams = ref.watch(examsProvider).valueOrNull ?? const <ExamGoalItem>[];
  final events = ref.watch(academicEventsProvider).valueOrNull ?? const <AcademicEvent>[];
  final summaries = ref.watch(subjectAttendanceSummariesProvider);

  Future.microtask(() {
    notifier.syncFromAcademicState(
      tasks: tasks,
      exams: exams,
      events: events,
      attendanceSummaries: summaries,
    );
  });

  return notifier;
});

final unreadReminderCountProvider = Provider<int>((ref) {
  final list = ref.watch(remindersProvider).valueOrNull ?? const <ReminderItem>[];
  return list.where((r) => !r.isRead && !r.isDismissed).length;
});

// ============================================================================
// 7. WORKLOAD & INSIGHTS SNAPSHOT PROVIDER
// ============================================================================

final academicInsightsProvider = Provider<AcademicInsightSnapshot>((ref) {
  final advisor = ref.watch(smartAcademicAdvisorProvider);
  final tasks = ref.watch(tasksProvider).tasks;
  final exams = ref.watch(examsProvider).valueOrNull ?? const <ExamGoalItem>[];
  final attendance = ref.watch(attendanceProvider).valueOrNull ?? const <AttendanceRecord>[];
  final summaries = ref.watch(subjectAttendanceSummariesProvider);
  final sessions = ref.watch(studySessionsProvider).valueOrNull ?? const <StudySession>[];
  final profile = ref.watch(academicWorkspaceProvider.select((s) => s.academicProfile));
  final dailyGoal = (profile?['daily_study_goal_minutes'] as num?)?.toInt() ?? 120;

  return advisor.analyze(
    tasks: tasks,
    exams: exams,
    attendanceRecords: attendance,
    attendanceSummaries: summaries,
    sessions: sessions,
    configuredDailyGoalMinutes: dailyGoal,
  );
});
