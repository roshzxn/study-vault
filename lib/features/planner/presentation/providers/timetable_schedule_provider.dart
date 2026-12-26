import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/timetable_schedule_config.dart';

const _kTimetableSchedulePrefsKey = 'sv_timetable_schedule_config_v1';

/// Persists Weekdays vs custom Day-Order / Cycle timetable configuration in SharedPreferences.
class TimetableScheduleNotifier extends StateNotifier<TimetableScheduleConfig> {
  bool _hasLocalMutation = false;

  TimetableScheduleNotifier([TimetableScheduleConfig? initial])
      : super(initial ?? const TimetableScheduleConfig()) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kTimetableSchedulePrefsKey);
      if (mounted && !_hasLocalMutation && raw != null && raw.isNotEmpty) {
        state = TimetableScheduleConfig.fromJsonString(raw);
      }
    } catch (e) {
      debugPrint('TimetableScheduleNotifier._load failed: $e');
    }
  }

  Future<void> _save(TimetableScheduleConfig next) async {
    _hasLocalMutation = true;
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kTimetableSchedulePrefsKey, next.toJsonString());
    } catch (e) {
      debugPrint('TimetableScheduleNotifier._save failed: $e');
    }
  }

  Future<void> setMode(ScheduleMode mode) {
    if (state.mode == mode) return Future.value();
    return _save(state.copyWith(mode: mode));
  }

  /// Appends a new cycle day (defaulting to the next available "Day N") and
  /// returns its 1-based slot index.
  Future<int> addDay({String? label}) async {
    final labels = List<String>.from(state.normalizedLabels);
    final trimmed = label?.trim() ?? '';
    labels.add(trimmed.isEmpty ? state.suggestNextLabel() : trimmed);
    await _save(state.copyWith(customDayLabels: labels));
    return labels.length;
  }

  /// Renames the cycle day at a 1-based [dayIndex].
  Future<bool> renameDay(int dayIndex, String newLabel) async {
    final labels = List<String>.from(state.normalizedLabels);
    final trimmed = newLabel.trim();
    if (trimmed.isEmpty || dayIndex < 1 || dayIndex > labels.length) {
      return false;
    }
    labels[dayIndex - 1] = trimmed;
    await _save(state.copyWith(customDayLabels: labels));
    return true;
  }

  /// Removes the cycle day at a 1-based [dayIndex] (minimum 1 day kept).
  /// Returns `false` if removal was skipped.
  Future<bool> removeDay(int dayIndex) async {
    final labels = List<String>.from(state.normalizedLabels);
    if (labels.length <= 1 || dayIndex < 1 || dayIndex > labels.length) {
      return false;
    }
    labels.removeAt(dayIndex - 1);
    var nextActive = state.clampedActiveDayIndex;
    if (dayIndex < nextActive) {
      nextActive -= 1;
    } else if (nextActive > labels.length) {
      nextActive = labels.length;
    }
    await _save(
      state.copyWith(
        customDayLabels: labels,
        activeDayIndex: nextActive,
      ),
    );
    return true;
  }

  /// Reorders a cycle day using normalized 0-based [fromIndex] and [toIndex].
  /// Keeps [TimetableScheduleConfig.activeDayIndex] anchored to the same day label.
  Future<void> reorderDay(int fromIndex, int toIndex) async {
    final labels = List<String>.from(state.normalizedLabels);
    if (fromIndex < 0 ||
        fromIndex >= labels.length ||
        toIndex < 0 ||
        toIndex >= labels.length ||
        fromIndex == toIndex) {
      return;
    }
    final order = List<int>.generate(labels.length, (i) => i + 1);
    final movedLabel = labels.removeAt(fromIndex);
    labels.insert(toIndex, movedLabel);

    final movedSlot = order.removeAt(fromIndex);
    order.insert(toIndex, movedSlot);

    final nextActive = order.indexOf(state.clampedActiveDayIndex) + 1;
    await _save(
      state.copyWith(
        customDayLabels: labels,
        activeDayIndex: nextActive < 1 ? 1 : nextActive,
      ),
    );
  }

  /// Sets the 1-based active "Today is Day X" slot.
  Future<void> setActiveDay(int dayIndex) {
    final clamped = dayIndex.clamp(1, state.normalizedLabels.length);
    if (clamped == state.clampedActiveDayIndex) return Future.value();
    return _save(state.copyWith(activeDayIndex: clamped));
  }

  /// Advances "Today" to the next cycle day, wrapping from Day N back to Day 1.
  Future<int> advanceToNextDay() async {
    final next = state.nextActiveDayIndex;
    await _save(state.copyWith(activeDayIndex: next));
    return next;
  }

  Future<void> resetToDefaults() async {
    _hasLocalMutation = true;
    state = const TimetableScheduleConfig();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kTimetableSchedulePrefsKey);
    } catch (e) {
      debugPrint('TimetableScheduleNotifier.resetToDefaults failed: $e');
    }
  }
}

final timetableScheduleProvider =
    StateNotifierProvider<TimetableScheduleNotifier, TimetableScheduleConfig>(
  (ref) => TimetableScheduleNotifier(),
);
