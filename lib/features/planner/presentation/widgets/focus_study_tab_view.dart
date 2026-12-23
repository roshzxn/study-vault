import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/gamification/presentation/providers/gamification_provider.dart';
import 'package:study_vault/features/tasks/presentation/providers/tasks_provider.dart';
import '../../domain/models/study_session.dart';
import '../providers/planner_providers.dart';

/// Focus & Study tab: Pomodoro / Deep Focus timer, daily goal ring, streak & 7-day study stats.
class FocusStudyTabView extends ConsumerStatefulWidget {
  final String? initialSubjectId;

  const FocusStudyTabView({super.key, this.initialSubjectId});

  @override
  ConsumerState<FocusStudyTabView> createState() => _FocusStudyTabViewState();
}

class _FocusStudyTabViewState extends ConsumerState<FocusStudyTabView> {
  static const _presets = [5, 15, 25, 45, 50];

  Timer? _timer;
  int _plannedMinutes = 25;
  int _remainingSeconds = 25 * 60;
  bool _isRunning = false;
  StudySessionType _sessionType = StudySessionType.pomodoro;
  String? _selectedSubjectId;
  String? _selectedTaskId;
  final TextEditingController _titleCtrl = TextEditingController(text: 'Focus Session');

  @override
  void initState() {
    super.initState();
    _selectedSubjectId = widget.initialSubjectId;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _titleCtrl.dispose();
    super.dispose();
  }

  void _selectDuration(int mins) {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _plannedMinutes = mins;
      _remainingSeconds = mins * 60;
      _sessionType = mins == 5
          ? StudySessionType.revision
          : (mins >= 45 ? StudySessionType.focus : StudySessionType.pomodoro);
    });
  }

  void _toggleTimer() {
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
      return;
    }
    setState(() => _isRunning = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        t.cancel();
        setState(() {
          _remainingSeconds = 0;
          _isRunning = false;
        });
        _logSession(completedFull: true);
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  Future<void> _logSession({bool completedFull = false}) async {
    _timer?.cancel();
    final elapsedSeconds = (_plannedMinutes * 60) - _remainingSeconds;
    final actualMinutes = completedFull
        ? _plannedMinutes
        : ((elapsedSeconds / 60).round().clamp(1, _plannedMinutes));
    await ref.read(studySessionsProvider.notifier).logCompleted(
          subjectId: _selectedSubjectId,
          taskId: _selectedTaskId,
          title: _titleCtrl.text.trim().isEmpty ? 'Focus Session' : _titleCtrl.text.trim(),
          sessionType: _sessionType,
          plannedMinutes: _plannedMinutes,
          actualMinutes: actualMinutes,
        );
    await ref.read(gamificationProvider.notifier).refreshFromDb();
    if (mounted) {
      setState(() {
        _isRunning = false;
        _remainingSeconds = _plannedMinutes * 60;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logged ${actualMinutes}m focus session!')),
      );
    }
  }

  String _formatTimer(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(academicWorkspaceProvider.select((s) => s.subjects));
    final pendingTasks = ref.watch(tasksProvider).pendingTasks;
    final goalMinutes =
        ref.watch(academicWorkspaceProvider.select((s) => s.dailyStudyGoalMinutes));
    final sessionsAsync = ref.watch(studySessionsProvider);
    final sessions = sessionsAsync.valueOrNull ?? const <StudySession>[];
    final sessionRepo = ref.read(studySessionRepositoryProvider);
    final todayMinutes = sessionRepo.calculateTodayMinutes(sessions);
    final weekMinutes = sessionRepo.calculateLast7DaysMinutes(sessions);
    final streak = ref.watch(gamificationProvider.select((s) => s.currentStreak));

    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final timerProgress = _plannedMinutes > 0
        ? (1.0 - (_remainingSeconds / (_plannedMinutes * 60))).clamp(0.0, 1.0)
        : 0.0;
    final maxBar = weekMinutes.fold<int>(goalMinutes, (a, b) => a > b ? a : b);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        AppDimensions.bottomNavClearance(context),
      ),
      children: [
        // Pomodoro Card
        AppCard.standard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: _presets.map((mins) {
                  return ChoiceChip(
                    shape: const StadiumBorder(),
                    label: Text(mins == 5 ? '5m Break' : '${mins}m'),
                    selected: _plannedMinutes == mins,
                    onSelected: (_) => _selectDuration(mins),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: 156,
                height: 156,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: timerProgress,
                      strokeWidth: 9,
                      strokeCap: StrokeCap.round,
                      backgroundColor: AppColors.isDark(context)
                          ? Colors.white.withValues(alpha: 0.09)
                          : Colors.black.withValues(alpha: 0.07),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _formatTimer(_remainingSeconds),
                            style: AppTypography.tabularMetric.copyWith(
                              color: textPrimary,
                              fontSize: 34,
                            ),
                          ),
                          Text(
                            _sessionType.label,
                            style: AppTypography.caption.copyWith(color: textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Session Goal',
                  prefixIcon: Icon(Icons.flag_outlined),
                ),
              ),
              const SizedBox(height: 10),
              if (subjects.isNotEmpty) ...[
                DropdownButtonFormField<String?>(
                  initialValue: _selectedSubjectId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Subject (optional)'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('General Study')),
                    ...subjects.map(
                      (s) => DropdownMenuItem(value: s.id, child: Text(s.name)),
                    ),
                  ],
                  onChanged: (v) => setState(() => _selectedSubjectId = v),
                ),
                const SizedBox(height: 10),
              ],
              if (pendingTasks.isNotEmpty) ...[
                DropdownButtonFormField<String?>(
                  initialValue: _selectedTaskId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Linked Task (optional)'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('None')),
                    ...pendingTasks.take(10).map(
                          (t) => DropdownMenuItem(
                            value: t.id,
                            child: Text(
                              t.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                  ],
                  onChanged: (v) => setState(() => _selectedTaskId = v),
                ),
                const SizedBox(height: 14),
              ],
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    onPressed: _toggleTimer,
                    icon: Icon(_isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded),
                    label: Text(_isRunning ? 'Pause' : 'Start Focus'),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    ),
                    onPressed: () => _logSession(completedFull: false),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Log Now'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Daily Goal & Streak Summary
        AppCard.standard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Today: $todayMinutes / $goalMinutes min',
                      style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: goalMinutes > 0
                            ? (todayMinutes / goalMinutes).clamp(0.0, 1.0)
                            : 0.0,
                        minHeight: 8,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              AppStatusPill(
                label: '${streak}d streak',
                color: AppColors.amber,
                icon: Icons.local_fire_department_rounded,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 7-Day Study Statistics Bar Chart
        AppCard.standard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'LAST 7 DAYS STUDY MINUTES',
                style: AppTypography.sectionHeader.copyWith(color: textSecondary),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 110,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(7, (idx) {
                    final mins = weekMinutes[idx];
                    final ratio = maxBar > 0 ? (mins / maxBar).clamp(0.05, 1.0) : 0.05;
                    final day = DateTime.now().subtract(Duration(days: 6 - idx));
                    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                    return Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            mins > 0 ? '${mins}m' : '',
                            style: AppTypography.caption.copyWith(
                              color: textSecondary,
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Flexible(
                            child: FractionallySizedBox(
                              heightFactor: ratio,
                              child: Container(
                                width: 18,
                                decoration: BoxDecoration(
                                  color: idx == 6
                                      ? AppColors.primary
                                      : AppColors.primaryLight.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            labels[day.weekday - 1],
                            style: AppTypography.caption.copyWith(color: textSecondary),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        Text(
          'RECENT STUDY SESSIONS (${sessions.length})',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        if (sessions.isEmpty)
          AppCard.standard(
            padding: const EdgeInsets.all(14),
            child: Text(
              'Complete a Pomodoro timer or tap Log Now to record your study sessions.',
              style: AppTypography.bodySmall.copyWith(color: textSecondary),
            ),
          )
        else
          ...sessions.take(10).map(
                (s) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard.standard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        const Icon(Icons.timer_rounded, color: AppColors.success, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.title,
                                style: AppTypography.body.copyWith(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${s.sessionType.label} • ${s.actualMinutes} min • ${s.startedAt.day}/${s.startedAt.month}',
                                style: AppTypography.caption.copyWith(color: textSecondary),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, size: 18),
                          onPressed: () =>
                              ref.read(studySessionsProvider.notifier).deleteSession(s.id),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ],
    );
  }
}
