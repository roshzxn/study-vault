import 'dart:convert';

/// Modular Home Dashboard sections that the user can toggle and drag-reorder.
enum HomeWidgetId {
  overviewStats('overview_stats', 'Today Overview'),
  upNextClass('up_next_class', 'Up Next & Live Class'),
  todayTasks('today_tasks', "Today's Tasks & Assignments"),
  upcomingExams('upcoming_exams', 'Exam Countdowns'),
  focusGoal('focus_goal', 'Daily Study Goal & Streak'),
  pinnedSubjects('pinned_subjects', 'Subjects & Attendance'),
  quickActions('quick_actions', 'Quick Actions'),
  aiTutorPrompt('ai_tutor_prompt', 'AI Study Insights'),
  classrooms('classrooms', 'Google Classrooms');

  final String id;
  final String label;
  const HomeWidgetId(this.id, this.label);

  static HomeWidgetId? fromId(String raw) {
    for (final v in values) {
      if (v.id == raw) return v;
    }
    return null;
  }
}

/// Education/study mode presets for 1-tap Home layout tailoring.
enum HomePreset {
  school('school', 'School'),
  college('college', 'College'),
  university('university', 'University'),
  examCrunch('exam_crunch', 'Exam Crunch'),
  minimal('minimal', 'Minimal'),
  custom('custom', 'Custom');

  final String id;
  final String label;
  const HomePreset(this.id, this.label);

  static HomePreset fromId(String? raw) {
    for (final v in values) {
      if (v.id == raw) return v;
    }
    return HomePreset.college;
  }
}

/// Home card density setting.
enum HomeCardDensity {
  compact('compact', 'Compact'),
  detailed('detailed', 'Detailed');

  final String id;
  final String label;
  const HomeCardDensity(this.id, this.label);

  static HomeCardDensity fromId(String? raw) {
    for (final v in values) {
      if (v.id == raw) return v;
    }
    return HomeCardDensity.detailed;
  }
}

/// Quick actions pin-able on the Home Quick Actions strip.
enum QuickActionId {
  focusTimer('focus_timer', 'Start Focus'),
  addTask('add_task', 'New Task'),
  importTimetable('import_timetable', 'Timetable'),
  quickNote('quick_note', 'Quick Note'),
  scanDoc('scan_doc', 'Scan Doc'),
  askAi('ask_ai', 'Ask AI'),
  flashcards('flashcards', 'Flashcards'),
  attendance('attendance', 'Attendance');

  final String id;
  final String label;
  const QuickActionId(this.id, this.label);

  static QuickActionId? fromId(String raw) {
    for (final v in values) {
      if (v.id == raw) return v;
    }
    return null;
  }
}

/// Persisted customization state for the Student Home Dashboard.
class HomeLayoutConfig {
  final HomePreset preset;
  final HomeCardDensity density;
  final List<HomeWidgetId> orderedWidgets;
  final Set<HomeWidgetId> hiddenWidgets;
  final List<String> pinnedSubjectIds;
  final List<QuickActionId> pinnedQuickActions;

  const HomeLayoutConfig({
    this.preset = HomePreset.college,
    this.density = HomeCardDensity.detailed,
    this.orderedWidgets = const [
      HomeWidgetId.overviewStats,
      HomeWidgetId.upNextClass,
      HomeWidgetId.todayTasks,
      HomeWidgetId.upcomingExams,
      HomeWidgetId.focusGoal,
      HomeWidgetId.quickActions,
      HomeWidgetId.pinnedSubjects,
      HomeWidgetId.aiTutorPrompt,
      HomeWidgetId.classrooms,
    ],
    this.hiddenWidgets = const {},
    this.pinnedSubjectIds = const [],
    this.pinnedQuickActions = const [
      QuickActionId.focusTimer,
      QuickActionId.addTask,
      QuickActionId.importTimetable,
      QuickActionId.quickNote,
      QuickActionId.askAi,
    ],
  });

  List<HomeWidgetId> get visibleWidgets =>
      orderedWidgets.where((w) => !hiddenWidgets.contains(w)).toList();

  bool isVisible(HomeWidgetId id) => !hiddenWidgets.contains(id);

  static HomeLayoutConfig forPreset(
    HomePreset preset, {
    List<String> pinnedSubjectIds = const [],
  }) {
    switch (preset) {
      case HomePreset.school:
        return HomeLayoutConfig(
          preset: HomePreset.school,
          density: HomeCardDensity.detailed,
          orderedWidgets: const [
            HomeWidgetId.overviewStats,
            HomeWidgetId.upNextClass,
            HomeWidgetId.todayTasks,
            HomeWidgetId.pinnedSubjects,
            HomeWidgetId.focusGoal,
            HomeWidgetId.upcomingExams,
            HomeWidgetId.quickActions,
            HomeWidgetId.aiTutorPrompt,
            HomeWidgetId.classrooms,
          ],
          hiddenWidgets: const {},
          pinnedSubjectIds: pinnedSubjectIds,
          pinnedQuickActions: const [
            QuickActionId.addTask,
            QuickActionId.quickNote,
            QuickActionId.focusTimer,
            QuickActionId.flashcards,
            QuickActionId.scanDoc,
          ],
        );
      case HomePreset.college:
      case HomePreset.university:
        return HomeLayoutConfig(
          preset: preset,
          density: HomeCardDensity.detailed,
          orderedWidgets: const [
            HomeWidgetId.overviewStats,
            HomeWidgetId.upNextClass,
            HomeWidgetId.todayTasks,
            HomeWidgetId.upcomingExams,
            HomeWidgetId.focusGoal,
            HomeWidgetId.quickActions,
            HomeWidgetId.pinnedSubjects,
            HomeWidgetId.aiTutorPrompt,
            HomeWidgetId.classrooms,
          ],
          hiddenWidgets: const {},
          pinnedSubjectIds: pinnedSubjectIds,
          pinnedQuickActions: const [
            QuickActionId.focusTimer,
            QuickActionId.addTask,
            QuickActionId.importTimetable,
            QuickActionId.attendance,
            QuickActionId.askAi,
          ],
        );
      case HomePreset.examCrunch:
        return HomeLayoutConfig(
          preset: HomePreset.examCrunch,
          density: HomeCardDensity.detailed,
          orderedWidgets: const [
            HomeWidgetId.upcomingExams,
            HomeWidgetId.focusGoal,
            HomeWidgetId.todayTasks,
            HomeWidgetId.overviewStats,
            HomeWidgetId.upNextClass,
            HomeWidgetId.quickActions,
            HomeWidgetId.pinnedSubjects,
            HomeWidgetId.aiTutorPrompt,
            HomeWidgetId.classrooms,
          ],
          hiddenWidgets: const {HomeWidgetId.classrooms},
          pinnedSubjectIds: pinnedSubjectIds,
          pinnedQuickActions: const [
            QuickActionId.focusTimer,
            QuickActionId.flashcards,
            QuickActionId.askAi,
            QuickActionId.addTask,
          ],
        );
      case HomePreset.minimal:
        return HomeLayoutConfig(
          preset: HomePreset.minimal,
          density: HomeCardDensity.compact,
          orderedWidgets: const [
            HomeWidgetId.overviewStats,
            HomeWidgetId.upNextClass,
            HomeWidgetId.todayTasks,
            HomeWidgetId.upcomingExams,
            HomeWidgetId.focusGoal,
            HomeWidgetId.quickActions,
            HomeWidgetId.pinnedSubjects,
            HomeWidgetId.aiTutorPrompt,
            HomeWidgetId.classrooms,
          ],
          hiddenWidgets: const {
            HomeWidgetId.aiTutorPrompt,
            HomeWidgetId.classrooms,
            HomeWidgetId.quickActions,
          },
          pinnedSubjectIds: pinnedSubjectIds,
          pinnedQuickActions: const [
            QuickActionId.addTask,
            QuickActionId.focusTimer,
            QuickActionId.quickNote,
          ],
        );
      case HomePreset.custom:
        return HomeLayoutConfig(
          preset: HomePreset.custom,
          pinnedSubjectIds: pinnedSubjectIds,
        );
    }
  }

  HomeLayoutConfig copyWith({
    HomePreset? preset,
    HomeCardDensity? density,
    List<HomeWidgetId>? orderedWidgets,
    Set<HomeWidgetId>? hiddenWidgets,
    List<String>? pinnedSubjectIds,
    List<QuickActionId>? pinnedQuickActions,
  }) {
    return HomeLayoutConfig(
      preset: preset ?? this.preset,
      density: density ?? this.density,
      orderedWidgets: orderedWidgets ?? this.orderedWidgets,
      hiddenWidgets: hiddenWidgets ?? this.hiddenWidgets,
      pinnedSubjectIds: pinnedSubjectIds ?? this.pinnedSubjectIds,
      pinnedQuickActions: pinnedQuickActions ?? this.pinnedQuickActions,
    );
  }

  String toJsonString() => jsonEncode({
        'preset': preset.id,
        'density': density.id,
        'orderedWidgets': orderedWidgets.map((w) => w.id).toList(),
        'hiddenWidgets': hiddenWidgets.map((w) => w.id).toList(),
        'pinnedSubjectIds': pinnedSubjectIds,
        'pinnedQuickActions': pinnedQuickActions.map((a) => a.id).toList(),
      });

  factory HomeLayoutConfig.fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return const HomeLayoutConfig();
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final ordered = <HomeWidgetId>[];
      final rawOrdered = decoded['orderedWidgets'] as List? ?? [];
      for (final item in rawOrdered) {
        final w = HomeWidgetId.fromId(item.toString());
        if (w != null && !ordered.contains(w)) ordered.add(w);
      }
      // Ensure any newly introduced widgets are appended gracefully
      for (final w in HomeWidgetId.values) {
        if (!ordered.contains(w)) ordered.add(w);
      }

      final hidden = <HomeWidgetId>{};
      final rawHidden = decoded['hiddenWidgets'] as List? ?? [];
      for (final item in rawHidden) {
        final w = HomeWidgetId.fromId(item.toString());
        if (w != null) hidden.add(w);
      }

      final quick = <QuickActionId>[];
      final rawQuick = decoded['pinnedQuickActions'] as List? ?? [];
      for (final item in rawQuick) {
        final q = QuickActionId.fromId(item.toString());
        if (q != null && !quick.contains(q)) quick.add(q);
      }

      final pinnedSubjects = (decoded['pinnedSubjectIds'] as List? ?? [])
          .map((e) => e.toString())
          .toList();

      return HomeLayoutConfig(
        preset: HomePreset.fromId(decoded['preset'] as String?),
        density: HomeCardDensity.fromId(decoded['density'] as String?),
        orderedWidgets: ordered,
        hiddenWidgets: hidden,
        pinnedSubjectIds: pinnedSubjects,
        pinnedQuickActions: quick.isEmpty
            ? const HomeLayoutConfig().pinnedQuickActions
            : quick,
      );
    } catch (_) {
      return const HomeLayoutConfig();
    }
  }
}
