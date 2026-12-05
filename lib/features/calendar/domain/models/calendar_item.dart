import 'package:flutter/material.dart';

/// Unified category for the integrated Academic Calendar (Classes, Exams, Tasks, Events, Holidays).
enum CalendarItemKind {
  classSession,
  exam,
  assignment,
  task,
  holiday,
  milestone,
  event,
}

/// Unified agenda / calendar item rendered across Monthly, Weekly, and Daily calendar views.
class CalendarItem {
  final String id;
  final String sourceId;
  final String title;
  final String? subtitle;
  final CalendarItemKind kind;
  final DateTime dateTime;
  final DateTime? endTime;
  final bool isAllDay;
  final bool isCompleted;
  final String? subjectId;
  final String? subjectName;
  final String? room;
  final String? colorHex;

  const CalendarItem({
    required this.id,
    required this.sourceId,
    required this.title,
    this.subtitle,
    required this.kind,
    required this.dateTime,
    this.endTime,
    this.isAllDay = false,
    this.isCompleted = false,
    this.subjectId,
    this.subjectName,
    this.room,
    this.colorHex,
  });

  String get kindLabel {
    switch (kind) {
      case CalendarItemKind.classSession:
        return 'Class';
      case CalendarItemKind.exam:
        return 'Exam';
      case CalendarItemKind.assignment:
        return 'Assignment';
      case CalendarItemKind.task:
        return 'Task';
      case CalendarItemKind.holiday:
        return 'Holiday';
      case CalendarItemKind.milestone:
        return 'Milestone';
      case CalendarItemKind.event:
        return 'Event';
    }
  }

  Color accentColor(ColorScheme scheme) {
    if (colorHex != null && colorHex!.isNotEmpty) {
      final parsed = _parseHex(colorHex!);
      if (parsed != null) return parsed;
    }
    switch (kind) {
      case CalendarItemKind.classSession:
        return const Color(0xFF0A84FF);
      case CalendarItemKind.exam:
        return const Color(0xFFFF3B30);
      case CalendarItemKind.assignment:
        return const Color(0xFFFF9500);
      case CalendarItemKind.task:
        return const Color(0xFF34C759);
      case CalendarItemKind.holiday:
        return const Color(0xFFAF52DE);
      case CalendarItemKind.milestone:
        return const Color(0xFF5856D6);
      case CalendarItemKind.event:
        return scheme.primary;
    }
  }

  static Color? _parseHex(String hex) {
    final cleaned = hex.replaceFirst('#', '');
    if (cleaned.length == 6) {
      final val = int.tryParse('FF$cleaned', radix: 16);
      if (val != null) return Color(val);
    } else if (cleaned.length == 8) {
      final val = int.tryParse(cleaned, radix: 16);
      if (val != null) return Color(val);
    }
    return null;
  }
}
