import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/core/providers/ai_providers.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/planner/domain/models/exam_goal_item.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';

/// Persisted Exam Setup screen creating real [ExamGoalItem] + [StudyPlan] in SQLite.
class ExamSetupScreen extends ConsumerStatefulWidget {
  const ExamSetupScreen({super.key});

  @override
  ConsumerState<ExamSetupScreen> createState() => _ExamSetupScreenState();
}

class _ExamSetupScreenState extends ConsumerState<ExamSetupScreen> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _subjectCtrl = TextEditingController();
  final TextEditingController _roomCtrl = TextEditingController();
  final TextEditingController _topicsCtrl = TextEditingController();

  String? _selectedSubjectId;
  DateTime _targetDate = DateTime.now().add(const Duration(days: 14));
  TimeOfDay _examTime = const TimeOfDay(hour: 9, minute: 30);
  String _difficulty = 'Medium';
  String _dailyStudyTime = '2 hrs';
  int _reminderDaysBefore = 3;
  bool _isSaving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subjectCtrl.dispose();
    _roomCtrl.dispose();
    _topicsCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAndGeneratePlan() async {
    final subjectText = _subjectCtrl.text.trim();
    if (subjectText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter or select a subject.')),
      );
      return;
    }

    final titleText =
        _titleCtrl.text.trim().isEmpty ? '$subjectText Exam' : _titleCtrl.text.trim();
    final topics = _topicsCtrl.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    setState(() => _isSaving = true);
    try {
      final timeStr =
          '${_examTime.hour.toString().padLeft(2, '0')}:${_examTime.minute.toString().padLeft(2, '0')}';

      final savedExam = await ref.read(examsProvider.notifier).createOrUpdateExam(
            subjectId: _selectedSubjectId,
            title: titleText,
            subject: subjectText,
            targetDate: _targetDate,
            examTime: timeStr,
            room: _roomCtrl.text.trim().isEmpty ? null : _roomCtrl.text.trim(),
            difficulty: _difficulty,
            dailyStudyTime: _dailyStudyTime,
            topics: topics,
            reminderDaysBefore: _reminderDaysBefore,
          );

      final repo = ref.read(examPlannerRepositoryProvider);
      StudyPlan plan;
      try {
        final llm = ref.read(llmServiceProvider);
        if (await llm.isAvailable()) {
          plan = await ref.read(aiOrchestratorProvider).generateStudyPlan(
                subject: subjectText,
                topics: topics.isNotEmpty ? topics : [titleText],
                days: savedExam.daysRemaining.clamp(1, 21),
                dailyStudyTime: _dailyStudyTime,
                difficulty: _difficulty,
              );
        } else {
          plan = repo.buildDeterministicPrepPlan(savedExam);
        }
      } catch (_) {
        plan = repo.buildDeterministicPrepPlan(savedExam);
      }

      await ref.read(examsProvider.notifier).savePrepPlan(savedExam, plan);

      if (mounted) {
        context.pushReplacement('/exam/plan', extra: savedExam);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create exam goal: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(academicWorkspaceProvider.select((s) => s.subjects));
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const AppTopBar(title: 'Schedule Exam'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppDimensions.contentMaxWidth),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              AppCard.standard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (subjects.isNotEmpty) ...[
                      DropdownButtonFormField<String?>(
                        initialValue: _selectedSubjectId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Choose Subject',
                        ),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('Custom Subject')),
                          ...subjects.map(
                            (s) => DropdownMenuItem(value: s.id, child: Text(s.name)),
                          ),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _selectedSubjectId = v;
                            if (v != null) {
                              final sub = subjects.firstWhere((s) => s.id == v);
                              _subjectCtrl.text = sub.name;
                              if ((sub.room?.isNotEmpty ?? false) &&
                                  _roomCtrl.text.trim().isEmpty) {
                                _roomCtrl.text = sub.room!;
                              }
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    AppTextField(
                      label: 'Subject Name *',
                      hint: 'e.g. Data Structures',
                      controller: _subjectCtrl,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: 'Exam Title',
                      hint: 'e.g. Midterm Exam, Final Board',
                      controller: _titleCtrl,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('Exam Date', style: AppTypography.caption.copyWith(color: textSecondary)),
                            subtitle: Text(
                              '${_targetDate.day}/${_targetDate.month}/${_targetDate.year}',
                              style: AppTypography.body.copyWith(color: textPrimary, fontWeight: FontWeight.w600),
                            ),
                            trailing: const Icon(Icons.calendar_today_rounded, size: 18),
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _targetDate,
                                firstDate: DateTime.now().subtract(const Duration(days: 1)),
                                lastDate: DateTime(2035),
                              );
                              if (picked != null) setState(() => _targetDate = picked);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('Time', style: AppTypography.caption.copyWith(color: textSecondary)),
                            subtitle: Text(
                              _examTime.format(context),
                              style: AppTypography.body.copyWith(color: textPrimary, fontWeight: FontWeight.w600),
                            ),
                            trailing: const Icon(Icons.access_time_rounded, size: 18),
                            onTap: () async {
                              final picked = await showTimePicker(
                                context: context,
                                initialTime: _examTime,
                              );
                              if (picked != null) setState(() => _examTime = picked);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    AppTextField(
                      label: 'Exam Hall / Room (optional)',
                      hint: 'e.g. Auditorium B',
                      controller: _roomCtrl,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: 'Key Topics (comma-separated)',
                      hint: 'e.g. Trees, Graphs, Dynamic Programming',
                      controller: _topicsCtrl,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Difficulty Level',
                      style: AppTypography.caption.copyWith(color: textSecondary, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: ['Easy', 'Medium', 'Hard']
                          .map((d) => ChoiceChip(
                                label: Text(d),
                                selected: _difficulty == d,
                                onSelected: (_) => setState(() => _difficulty = d),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Daily Revision Commitment',
                      style: AppTypography.caption.copyWith(color: textSecondary, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: ['1 hr', '2 hrs', '3 hrs', '4+ hrs']
                          .map((d) => ChoiceChip(
                                label: Text(d),
                                selected: _dailyStudyTime == d,
                                onSelected: (_) => setState(() => _dailyStudyTime = d),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Revision Reminder Window',
                      style: AppTypography.caption.copyWith(color: textSecondary, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [1, 3, 7, 14]
                          .map((days) => ChoiceChip(
                                label: Text('$days day${days == 1 ? '' : 's'} before'),
                                selected: _reminderDaysBefore == days,
                                onSelected: (_) => setState(() => _reminderDaysBefore = days),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 20),
                    AppButton.primary(
                      text: 'Save Exam & Generate Prep Plan',
                      isLoading: _isSaving,
                      onPressed: _saveAndGeneratePlan,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
