import 'package:study_vault/features/tasks/domain/models/academic_task.dart';
import '../../domain/models/attendance_record.dart';
import '../../domain/models/exam_goal_item.dart';
import '../../domain/models/study_session.dart';

/// Actionable academic workload and preparation insight derived from real planner data.
class AcademicInsightSnapshot {
  final int workloadScore; // 0..100
  final String workloadLevel; // 'Light' | 'Balanced' | 'Heavy' | 'Exam Crunch'
  final String headline;
  final String suggestion;
  final int recommendedDailyFocusMinutes;
  final AcademicTask? topPriorityTask;
  final ExamGoalItem? nearestExam;

  const AcademicInsightSnapshot({
    required this.workloadScore,
    required this.workloadLevel,
    required this.headline,
    required this.suggestion,
    required this.recommendedDailyFocusMinutes,
    this.topPriorityTask,
    this.nearestExam,
  });
}

/// Deterministic + AI-ready advisor for study workload, exam prep prioritization, and focus pacing.
class SmartAcademicAdvisorService {
  const SmartAcademicAdvisorService();

  AcademicInsightSnapshot analyze({
    required List<AcademicTask> tasks,
    required List<ExamGoalItem> exams,
    required List<AttendanceRecord> attendanceRecords,
    required List<SubjectAttendanceSummary> attendanceSummaries,
    required List<StudySession> sessions,
    required int configuredDailyGoalMinutes,
  }) {
    final pendingTasks = tasks.where((t) => !t.isCompleted).toList()
      ..sort((a, b) {
        final prio = b.priority.value.compareTo(a.priority.value);
        if (prio != 0) return prio;
        if (a.dueDate == null && b.dueDate == null) return 0;
        if (a.dueDate == null) return 1;
        if (b.dueDate == null) return -1;
        return a.dueDate!.compareTo(b.dueDate!);
      });

    final overdueCount = pendingTasks.where((t) => t.isOverdue).length;
    final dueSoonCount = pendingTasks
        .where((t) =>
            t.dueDate != null &&
            !t.isOverdue &&
            t.dueDate!.difference(DateTime.now()).inDays <= 3)
        .length;

    final activeExams = exams.where((e) => !e.isCompleted && e.daysRemaining >= 0).toList()
      ..sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
    final nearestExam = activeExams.isNotEmpty ? activeExams.first : null;
    final urgentExamBonus =
        nearestExam != null && nearestExam.daysRemaining <= 7 ? 30 : (activeExams.isNotEmpty ? 15 : 0);

    final rawScore = (pendingTasks.length * 6) +
        (overdueCount * 15) +
        (dueSoonCount * 8) +
        urgentExamBonus;
    final workloadScore = rawScore.clamp(10, 100);

    final String workloadLevel;
    if (nearestExam != null && nearestExam.daysRemaining <= 5) {
      workloadLevel = 'Exam Crunch';
    } else if (workloadScore >= 70) {
      workloadLevel = 'Heavy';
    } else if (workloadScore >= 35) {
      workloadLevel = 'Balanced';
    } else {
      workloadLevel = 'Light';
    }

    final lowAttendance = attendanceSummaries.where((s) => s.isBelowTarget).toList();
    final topTask = pendingTasks.isNotEmpty ? pendingTasks.first : null;

    String headline;
    String suggestion;

    if (nearestExam != null && nearestExam.daysRemaining <= 7) {
      final daysText = nearestExam.daysRemaining == 0
          ? 'today'
          : (nearestExam.daysRemaining == 1 ? 'tomorrow' : 'in ${nearestExam.daysRemaining} days');
      headline = '${nearestExam.subject}: exam $daysText (${nearestExam.syllabusPercent}% syllabus ready)';
      suggestion =
          'Prioritize 2 Pomodoro blocks on ${nearestExam.topics.isNotEmpty ? nearestExam.topics.first : nearestExam.subject} revision today.';
    } else if (overdueCount > 0 && topTask != null) {
      headline = '$overdueCount overdue item${overdueCount > 1 ? 's' : ''} need attention';
      suggestion =
          'Start with "${topTask.title}" (~${topTask.estimatedMinutes} min) to clear your queue.';
    } else if (lowAttendance.isNotEmpty) {
      final first = lowAttendance.first;
      headline = '${first.subjectName} attendance is ${first.percentage.toStringAsFixed(0)}%';
      suggestion =
          'Attend the next ${first.classesNeededForTarget} class(es) to reach your ${first.targetPercent}% target.';
    } else if (topTask != null) {
      headline = '${pendingTasks.length} active task${pendingTasks.length > 1 ? 's' : ''} this week';
      suggestion =
          'Next best action: "${topTask.title}" (${topTask.priority.label} priority).';
    } else {
      headline = 'Schedule is clear and under control';
      suggestion = 'Review flashcards or preview next week’s lecture notes to stay ahead.';
    }

    final recommendedDailyMinutes = workloadScore >= 75
        ? (configuredDailyGoalMinutes + 45).clamp(60, 360)
        : configuredDailyGoalMinutes.clamp(30, 300);

    return AcademicInsightSnapshot(
      workloadScore: workloadScore,
      workloadLevel: workloadLevel,
      headline: headline,
      suggestion: suggestion,
      recommendedDailyFocusMinutes: recommendedDailyMinutes,
      topPriorityTask: topTask,
      nearestExam: nearestExam,
    );
  }
}
