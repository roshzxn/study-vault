import 'dart:convert';
import 'package:flutter/foundation.dart';

/// Scheduling mode for the student timetable.
///
/// Reuses the existing integer `day_of_week` slot column in SQLite with zero
/// breaking migration:
/// - [weekdays]: 1 = Monday .. 7 = Sunday
/// - [dayOrder]: 1..N rotating custom cycle slots (Day 1, Day 2, ..., Day N)
enum ScheduleMode {
  weekdays('Weekdays'),
  dayOrder('Day Order');

  final String label;
  const ScheduleMode(this.label);

  static ScheduleMode fromName(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final v in values) {
      if (v.name.toLowerCase() == normalized ||
          v.label.toLowerCase() == normalized) {
        return v;
      }
    }
    return ScheduleMode.weekdays;
  }
}

/// Persisted configuration for classic Weekdays vs custom Day-Order / Cycle timetables.
@immutable
class TimetableScheduleConfig {
  static const List<String> defaultDayLabels = [
    'Day 1',
    'Day 2',
    'Day 3',
    'Day 4',
    'Day 5',
    'Day 6',
  ];

  final ScheduleMode mode;
  final List<String> customDayLabels;

  /// 1-based cycle slot index representing "Today is Day X".
  final int activeDayIndex;

  const TimetableScheduleConfig({
    this.mode = ScheduleMode.weekdays,
    this.customDayLabels = defaultDayLabels,
    this.activeDayIndex = 1,
  });

  bool get isDayOrder => mode == ScheduleMode.dayOrder;

  List<String> get normalizedLabels =>
      customDayLabels.isEmpty ? defaultDayLabels : customDayLabels;

  /// Total number of navigable day slots in the active mode.
  int get dayCount => isDayOrder ? normalizedLabels.length : 7;

  /// Effective 1-based active cycle day index clamped to valid bounds.
  int get clampedActiveDayIndex =>
      activeDayIndex.clamp(1, normalizedLabels.length);

  /// Returns the integer timetable slot corresponding to "today" in the active mode.
  int effectiveTodaySlot([DateTime? now]) {
    if (isDayOrder) return clampedActiveDayIndex;
    return (now ?? DateTime.now()).weekday;
  }

  /// Display label for a 1-based day slot under this configuration.
  String labelForDay(int day, {bool short = false}) {
    if (isDayOrder) {
      final labels = normalizedLabels;
      if (day >= 1 && day <= labels.length) {
        return labels[day - 1];
      }
      return 'Day $day';
    }
    return short ? weekdayShort(day) : weekdayFull(day);
  }

  /// Next non-colliding default label when adding a new cycle day.
  String suggestNextLabel() {
    final labels = normalizedLabels;
    final lower = labels.map((l) => l.trim().toLowerCase()).toSet();
    var number = labels.length + 1;
    while (lower.contains('day $number')) {
      number++;
    }
    return 'Day $number';
  }

  /// Next cycle day index wrapping cleanly back to 1 after the last day.
  int get nextActiveDayIndex => (clampedActiveDayIndex % normalizedLabels.length) + 1;

  TimetableScheduleConfig copyWith({
    ScheduleMode? mode,
    List<String>? customDayLabels,
    int? activeDayIndex,
  }) {
    final sanitizedLabels = _sanitizeLabels(customDayLabels ?? this.customDayLabels);
    final rawActive = activeDayIndex ?? this.activeDayIndex;
    return TimetableScheduleConfig(
      mode: mode ?? this.mode,
      customDayLabels: List.unmodifiable(sanitizedLabels),
      activeDayIndex: rawActive.clamp(1, sanitizedLabels.length),
    );
  }

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'custom_day_labels': normalizedLabels,
        'active_day_index': clampedActiveDayIndex,
      };

  factory TimetableScheduleConfig.fromJson(Map<String, dynamic> json) {
    final rawLabels = json['custom_day_labels'];
    final labels = rawLabels is List
        ? _sanitizeLabels(rawLabels.map((e) => e.toString()).toList())
        : defaultDayLabels;
    final rawActive = (json['active_day_index'] as num?)?.toInt() ?? 1;
    return TimetableScheduleConfig(
      mode: ScheduleMode.fromName(json['mode'] as String?),
      customDayLabels: List.unmodifiable(labels),
      activeDayIndex: rawActive.clamp(1, labels.length),
    );
  }

  String toJsonString() => jsonEncode(toJson());

  factory TimetableScheduleConfig.fromJsonString(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return TimetableScheduleConfig.fromJson(decoded);
      }
      if (decoded is Map) {
        return TimetableScheduleConfig.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (_) {}
    return const TimetableScheduleConfig();
  }

  static List<String> _sanitizeLabels(List<String> raw) {
    final cleaned = raw
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (cleaned.isEmpty) return List<String>.from(defaultDayLabels);
    return cleaned;
  }

  static String weekdayShort(int dayOfWeek) {
    switch (dayOfWeek) {
      case 1:
        return 'Mon';
      case 2:
        return 'Tue';
      case 3:
        return 'Wed';
      case 4:
        return 'Thu';
      case 5:
        return 'Fri';
      case 6:
        return 'Sat';
      case 7:
        return 'Sun';
      default:
        return 'Day';
    }
  }

  static String weekdayFull(int dayOfWeek) {
    switch (dayOfWeek) {
      case 1:
        return 'Monday';
      case 2:
        return 'Tuesday';
      case 3:
        return 'Wednesday';
      case 4:
        return 'Thursday';
      case 5:
        return 'Friday';
      case 6:
        return 'Saturday';
      case 7:
        return 'Sunday';
      default:
        return 'Monday';
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TimetableScheduleConfig &&
        other.mode == mode &&
        other.clampedActiveDayIndex == clampedActiveDayIndex &&
        listEquals(other.normalizedLabels, normalizedLabels);
  }

  @override
  int get hashCode => Object.hash(
        mode,
        clampedActiveDayIndex,
        Object.hashAll(normalizedLabels),
      );
}
