import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'tutorial_models.dart';

const _kCompletedToursKey = 'sv_tutorials_completed';
const _kSkippedToursKey = 'sv_tutorials_skipped';
const _kSkipAllKey = 'sv_tutorials_skip_all';

/// Persisted completion & opt-out state for Study Vault's in-app tutorials.
class TutorialState {
  final Set<String> completedTours;
  final Set<String> skippedTours;
  final bool skipAllTutorials;
  final bool isLoaded;

  const TutorialState({
    this.completedTours = const {},
    this.skippedTours = const {},
    this.skipAllTutorials = false,
    this.isLoaded = false,
  });

  bool isCompleted(TutorialId id) => completedTours.contains(id.name);
  bool isSkipped(TutorialId id) => skippedTours.contains(id.name);

  /// Returns `true` only when loaded, global skip-all is off, and this tour
  /// has neither been completed nor skipped before.
  bool shouldShowTour(TutorialId id) {
    if (!isLoaded || skipAllTutorials) return false;
    return !completedTours.contains(id.name) && !skippedTours.contains(id.name);
  }

  TutorialState copyWith({
    Set<String>? completedTours,
    Set<String>? skippedTours,
    bool? skipAllTutorials,
    bool? isLoaded,
  }) {
    return TutorialState(
      completedTours: completedTours ?? this.completedTours,
      skippedTours: skippedTours ?? this.skippedTours,
      skipAllTutorials: skipAllTutorials ?? this.skipAllTutorials,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }
}

class TutorialNotifier extends StateNotifier<TutorialState> {
  TutorialNotifier() : super(const TutorialState()) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      state = TutorialState(
        completedTours: (prefs.getStringList(_kCompletedToursKey) ?? []).toSet(),
        skippedTours: (prefs.getStringList(_kSkippedToursKey) ?? []).toSet(),
        skipAllTutorials: prefs.getBool(_kSkipAllKey) ?? false,
        isLoaded: true,
      );
    } catch (e) {
      debugPrint('TutorialNotifier._load failed: $e');
      if (mounted) state = state.copyWith(isLoaded: true);
    }
  }

  Future<void> completeTour(TutorialId id) async {
    final completed = {...state.completedTours, id.name};
    final skipped = {...state.skippedTours}..remove(id.name);
    state = state.copyWith(completedTours: completed, skippedTours: skipped);
    await _persist();
  }

  Future<void> skipTour(TutorialId id) async {
    if (state.completedTours.contains(id.name)) return;
    final skipped = {...state.skippedTours, id.name};
    state = state.copyWith(skippedTours: skipped);
    await _persist();
  }

  Future<void> skipAll() async {
    state = state.copyWith(skipAllTutorials: true);
    await _persist();
  }

  Future<void> setSkipAll(bool value) async {
    state = state.copyWith(skipAllTutorials: value);
    await _persist();
  }

  Future<void> resetAllTutorials() async {
    state = const TutorialState(isLoaded: true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.remove(_kCompletedToursKey),
        prefs.remove(_kSkippedToursKey),
        prefs.remove(_kSkipAllKey),
      ]);
    } catch (e) {
      debugPrint('TutorialNotifier.resetAllTutorials failed: $e');
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.setStringList(_kCompletedToursKey, state.completedTours.toList()),
        prefs.setStringList(_kSkippedToursKey, state.skippedTours.toList()),
        prefs.setBool(_kSkipAllKey, state.skipAllTutorials),
      ]);
    } catch (e) {
      debugPrint('TutorialNotifier._persist failed: $e');
    }
  }
}

final tutorialProvider =
    StateNotifierProvider<TutorialNotifier, TutorialState>((ref) {
  return TutorialNotifier();
});
