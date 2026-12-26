import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'tutorial_models.dart';
import 'tutorial_provider.dart';
import 'tutorial_targets.dart';

/// A single live, operated step inside an interactive spotlight walkthrough.
class OperatedTourStep {
  /// Short 1-line action instruction (kept concise — never a paragraph).
  final String prompt;

  /// Optional live anchor key to cut a spotlight hole around.
  final GlobalKey? targetKey;

  /// Optional route to navigate to automatically when entering this step.
  final String? route;

  /// If true, tapping the highlighted real control automatically advances.
  final bool advanceOnTargetTap;

  const OperatedTourStep({
    required this.prompt,
    this.targetKey,
    this.route,
    this.advanceOnTargetTap = true,
  });
}

/// Maps each [TutorialId] to concise, operated, tap-through steps on the real UI.
class OperatedTourRegistry {
  OperatedTourRegistry._();

  static List<OperatedTourStep> stepsFor(TutorialId id) {
    switch (id) {
      case TutorialId.home:
        return [
          OperatedTourStep(
            prompt: 'Tap your Semester pill to switch terms or start the next one',
            targetKey: TutorialTargets.homePeriodPill,
            route: '/home',
          ),
          OperatedTourStep(
            prompt: 'Tap the sliders button to customize Home cards',
            targetKey: TutorialTargets.homeCustomizeBtn,
            route: '/home',
          ),
          OperatedTourStep(
            prompt: 'Tap + anytime to create notes, PDFs, tasks, or classes',
            targetKey: TutorialTargets.navAddOrb,
            route: '/home',
          ),
          OperatedTourStep(
            prompt: 'Tap your avatar to open Vault, AI, Sync & Tutorials',
            targetKey: TutorialTargets.homeAvatarBtn,
            route: '/home',
          ),
        ];

      case TutorialId.nextSemester:
        return [
          OperatedTourStep(
            prompt: 'Tap the Semester pill → choose “Start Next Semester”',
            targetKey: TutorialTargets.homePeriodPill,
            route: '/home',
          ),
          OperatedTourStep(
            prompt: 'Or tap your avatar → Manage Subjects → Start Next',
            targetKey: TutorialTargets.homeAvatarBtn,
            route: '/home',
          ),
        ];

      case TutorialId.createSheet:
        return [
          OperatedTourStep(
            prompt: 'Tap + to open Quick Create (swipe down anytime to close)',
            targetKey: TutorialTargets.navAddOrb,
            route: '/home',
          ),
        ];

      case TutorialId.planner:
        return [
          OperatedTourStep(
            prompt: 'Tap Planner to open Timetable & Day Order cycles',
            targetKey: TutorialTargets.navPlanner,
            route: '/planner',
          ),
          OperatedTourStep(
            prompt: 'Tap + to add a class, lab, break, or import a PDF',
            targetKey: TutorialTargets.navAddOrb,
            route: '/planner',
          ),
        ];

      case TutorialId.calendarTasks:
        return [
          OperatedTourStep(
            prompt: 'Tap Calendar for Month / Week / Day agenda',
            targetKey: TutorialTargets.navCalendar,
            route: '/calendar',
          ),
          OperatedTourStep(
            prompt: 'Tap Tasks to filter assignments & start Focus timers',
            targetKey: TutorialTargets.navTasks,
            route: '/tasks',
          ),
        ];

      case TutorialId.vault:
        return const [
          OperatedTourStep(
            prompt: 'Open Settings → Study Vault & Files to browse PDFs & AI tags',
            route: '/library',
            advanceOnTargetTap: false,
          ),
        ];

      case TutorialId.aiAssistant:
        return const [
          OperatedTourStep(
            prompt: 'Pick a subject or PDF, then ask — answers cite exact pages',
            route: '/ai',
            advanceOnTargetTap: false,
          ),
        ];

      case TutorialId.syncAndAppearance:
        return [
          const OperatedTourStep(
            prompt: 'Tune accent tint, glass quality & nav bar style here',
            route: '/settings/appearance',
            advanceOnTargetTap: false,
          ),
          OperatedTourStep(
            prompt: 'Open your avatar anytime for Cloud Sync & Help & Tutorials',
            targetKey: TutorialTargets.homeAvatarBtn,
            route: '/home',
          ),
        ];
    }
  }
}

class InteractiveTourState {
  final TutorialId? activeTour;
  final int stepIndex;

  const InteractiveTourState({
    this.activeTour,
    this.stepIndex = 0,
  });

  bool get isActive => activeTour != null;

  List<OperatedTourStep> get steps =>
      activeTour == null ? const [] : OperatedTourRegistry.stepsFor(activeTour!);

  OperatedTourStep? get currentStep {
    final s = steps;
    if (s.isEmpty || stepIndex < 0 || stepIndex >= s.length) return null;
    return s[stepIndex];
  }

  InteractiveTourState copyWith({
    TutorialId? activeTour,
    int? stepIndex,
    bool clearTour = false,
  }) {
    return InteractiveTourState(
      activeTour: clearTour ? null : (activeTour ?? this.activeTour),
      stepIndex: clearTour ? 0 : (stepIndex ?? this.stepIndex),
    );
  }
}

class InteractiveTourNotifier extends StateNotifier<InteractiveTourState> {
  final Ref _ref;

  InteractiveTourNotifier(this._ref) : super(const InteractiveTourState());

  void startTour(
    TutorialId id, {
    void Function(String route)? navigate,
  }) {
    final steps = OperatedTourRegistry.stepsFor(id);
    if (steps.isEmpty) return;
    final firstRoute = steps.first.route;
    if (firstRoute != null && navigate != null) {
      navigate(firstRoute);
    }
    state = InteractiveTourState(activeTour: id, stepIndex: 0);
  }

  void nextStep({void Function(String route)? navigate}) {
    final active = state.activeTour;
    if (active == null) return;
    final steps = state.steps;
    if (state.stepIndex + 1 >= steps.length) {
      _ref.read(tutorialProvider.notifier).completeTour(active);
      state = const InteractiveTourState();
      return;
    }
    final nextIdx = state.stepIndex + 1;
    final route = steps[nextIdx].route;
    if (route != null && navigate != null) {
      navigate(route);
    }
    state = state.copyWith(stepIndex: nextIdx);
  }

  void skipTour() {
    final active = state.activeTour;
    if (active != null) {
      _ref.read(tutorialProvider.notifier).skipTour(active);
    }
    state = const InteractiveTourState();
  }

  void skipAll() {
    _ref.read(tutorialProvider.notifier).skipAll();
    state = const InteractiveTourState();
  }
}

final interactiveTourProvider =
    StateNotifierProvider<InteractiveTourNotifier, InteractiveTourState>((ref) {
  return InteractiveTourNotifier(ref);
});
