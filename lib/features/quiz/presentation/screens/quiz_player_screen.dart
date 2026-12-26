import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:study_vault/core/providers/ai_providers.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/features/ai/presentation/widgets/ai_quick_setup_sheet.dart';
import 'package:study_vault/features/progress/presentation/providers/progress_provider.dart';
import 'package:study_vault/core/design/design_system.dart';

class QuizPlayerScreen extends ConsumerStatefulWidget {
  final String topic;
  final String? materialId;
  final List<String>? materialIds;
  final String? subjectId;
  final List<Map<String, dynamic>>? initialQuestions;
  final bool persistProgress;

  const QuizPlayerScreen({
    super.key,
    required this.topic,
    this.materialId,
    this.materialIds,
    this.subjectId,
    this.initialQuestions,
    this.persistProgress = true,
  });

  @override
  ConsumerState<QuizPlayerScreen> createState() => _QuizPlayerScreenState();
}

class _QuizPlayerScreenState extends ConsumerState<QuizPlayerScreen> {
  int _currentQuestionIndex = 0;
  int? _selectedOption;
  bool _isAnswerSubmitted = false;
  final List<int> _userAnswers = [];
  bool _isFinished = false;
  bool _isLoading = true;
  bool _needsAiSetup = false;

  List<Map<String, dynamic>> _questions = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialQuestions != null && widget.initialQuestions!.isNotEmpty) {
      _questions = List.from(widget.initialQuestions!);
      _isLoading = false;
    } else {
      _fetchDynamicQuestions();
    }
  }

  Future<void> _fetchDynamicQuestions() async {
    setState(() {
      _isLoading = true;
      _needsAiSetup = false;
    });
    try {
      final cachedQuizzes = await LocalDbService.instance.getAiQuizzes(topic: widget.topic);
      if (cachedQuizzes.isNotEmpty) {
        final rawJson = cachedQuizzes.first['questions_data'] as String?;
        if (rawJson != null && rawJson.isNotEmpty) {
          try {
            final decoded = jsonDecode(rawJson) as List;
            final parsed = decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
            if (parsed.isNotEmpty && mounted) {
              setState(() {
                _questions = parsed;
                _isLoading = false;
              });
              return;
            }
          } catch (_) {}
        }
      }

      final orchestrator = ref.read(aiOrchestratorProvider);
      final quizSet = await orchestrator.generateQuiz(
        widget.topic,
        materialId: widget.materialId,
        materialIds: widget.materialIds,
        subjectId: widget.subjectId,
        isStrictGrounded: true,
      );
      final questions = quizSet.questions
          .map((q) => {
                ...q.toMap(),
                if (q.sources.isEmpty && quizSet.sources.isNotEmpty)
                  'sources': quizSet.sources,
              })
          .toList();
      if (questions.isNotEmpty) {
        if (widget.persistProgress) {
          try {
            final user = Supabase.instance.client.auth.currentUser;
            final userId = user?.id ?? 'guest';
            await LocalDbService.instance.saveAiQuiz(
              id: 'quiz_${DateTime.now().millisecondsSinceEpoch}',
              userId: userId,
              title: widget.topic,
              questionsJson: jsonEncode(questions),
            );
          } catch (_) {}
        }
        if (mounted) {
          setState(() {
            _questions = questions;
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString();
        setState(() {
          _needsAiSetup = msg.contains('NO_PROVIDER_CONFIGURED') ||
              msg.contains('API key') ||
              msg.contains('not configured');
          _isLoading = false;
        });
      }
    }
  }


  void _submitAnswer(int optionIndex) {
    if (_isAnswerSubmitted) return;
    HapticFeedback.lightImpact();
    setState(() {
      _selectedOption = optionIndex;
      _isAnswerSubmitted = true;
      _userAnswers.add(optionIndex);
    });
  }

  void _nextQuestion() {
    HapticFeedback.lightImpact();
    if (_currentQuestionIndex < _questions.length - 1) {
      setState(() {
        _currentQuestionIndex++;
        _selectedOption = null;
        _isAnswerSubmitted = false;
      });
    } else {
      setState(() => _isFinished = true);
      if (widget.persistProgress && _questions.isNotEmpty) {
        try {
          int correctCount = 0;
          for (int i = 0; i < _questions.length; i++) {
            final q = _questions[i];
            final correctIdx = q['correctIndex'] ?? q['correct_index'] ?? 0;
            if (i < _userAnswers.length && _userAnswers[i] == correctIdx) {
              correctCount++;
            }
          }
          final user = Supabase.instance.client.auth.currentUser;
          final userId = user?.id ?? 'guest';
          LocalDbService.instance.recordQuizResult(
            topic: widget.topic,
            totalQuestions: _questions.length,
            correctAnswers: correctCount,
            userId: userId,
          );
          ref.invalidate(topicProgressProvider);
        } catch (_) {}
      }
    }
  }

  void _restartQuiz() {
    setState(() {
      _currentQuestionIndex = 0;
      _selectedOption = null;
      _isAnswerSubmitted = false;
      _userAnswers.clear();
      _isFinished = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return AppGlassBackdrop(
        child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppTopBar(title: 'Quiz • ${widget.topic}'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.auto_awesome, size: 36, color: AppColors.primary),
                ),
                const SizedBox(height: 20),
                const Text(
                  "Generating Adaptive Quiz...",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  "Google Gemini is crafting practice questions for ${widget.topic}",
                  style: TextStyle(fontSize: 13, color: AppColors.adaptiveTextSecondary(context)),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ),
          ),
        ),
      ),
      );
    }

    if (_isFinished) {
      return _buildResultsScreen();
    }

    if (_questions.isEmpty) {
      final hasMaterialScope = widget.materialId != null ||
          (widget.materialIds?.isNotEmpty ?? false);
      return AppGlassBackdrop(
        child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppTopBar(title: 'Quiz • ${widget.topic}'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.quiz_outlined, size: 48, color: AppColors.adaptiveTextMuted(context)),
                const SizedBox(height: 16),
                Text(
                  "No grounded questions available",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: AppColors.adaptiveTextPrimary(context),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  _needsAiSetup
                      ? "Configure Gemini, Claude, or Ollama on your LAN to generate a grounded quiz from your materials."
                      : hasMaterialScope
                          ? "I couldn't find enough indexed content in your selected study materials to build a grounded quiz. Ensure the document is indexed or upload relevant notes."
                          : "Please select or upload study materials to generate a grounded quiz.",
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.adaptiveTextSecondary(context),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                if (_needsAiSetup)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CupertinoButton.filled(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      onPressed: () async {
                        final ok = await AiQuickSetupSheet.show(context);
                        if (ok && mounted) _fetchDynamicQuestions();
                      },
                      child: const Text('Configure AI Provider'),
                    ),
                  ),
                ElevatedButton(onPressed: _fetchDynamicQuestions, child: const Text("Retry")),
              ],
            ),
          ),
        ),
      ),
      );
    }

    final q = _questions[_currentQuestionIndex];
    final progress = (_currentQuestionIndex + 1) / _questions.length;
    final topicName = widget.topic.isEmpty ? 'General Knowledge' : widget.topic;
    final int correctIdx = (q['correct'] ?? q['correctIndex'] ?? 0) as int;

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppTopBar(
        title: 'Quiz • $topicName',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Progress Bar & Question Count
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Question ${_currentQuestionIndex + 1} of ${_questions.length}",
                  style: const TextStyle(color: AppColors.primaryLight, fontWeight: FontWeight.bold, fontSize: 13),
                ),
                Text(
                  "${(progress * 100).toInt()}%",
                  style: TextStyle(color: AppColors.adaptiveTextSecondary(context), fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: AppColors.adaptiveBorder(context),
                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
              ),
            ),
            const SizedBox(height: 24),

            // Question Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.adaptiveSurface(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.adaptiveBorder(context), width: AppBorders.hairlineWidth),
              ),
              child: Text(
                q['question'] as String,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, height: 1.4, color: AppColors.adaptiveTextPrimary(context)),
              ),
            ),
            const SizedBox(height: 20),

            // Options List (rendered smoothly inline without nested scroll pinching)
            ...List.generate((q['options'] as List).length, (index) {
              final optionText = q['options'][index] as String;
              final isSelected = _selectedOption == index;
              final isCorrect = index == correctIdx;

              Color borderColor = AppColors.adaptiveBorder(context);
              Color bgColor = AppColors.adaptiveSurface(context);

              if (_isAnswerSubmitted) {
                if (isCorrect) {
                  borderColor = AppColors.emerald;
                  bgColor = AppColors.emerald.withValues(alpha: 0.15);
                } else if (isSelected && !isCorrect) {
                  borderColor = AppColors.rose;
                  bgColor = AppColors.rose.withValues(alpha: 0.15);
                }
              } else if (isSelected) {
                borderColor = AppColors.primary;
                bgColor = AppColors.primary.withValues(alpha: 0.1);
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeInOutCubic,
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.card,
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: borderColor.withValues(alpha: 0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: AppPressable(
                    borderRadius: AppRadius.card,
                    backgroundColor: bgColor,
                    border: Border.all(color: borderColor, width: isSelected ? 2.0 : 1.5),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    onTap: _isAnswerSubmitted ? null : () => _submitAnswer(index),
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeInOutCubic,
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: borderColor.withValues(alpha: 0.2),
                            border: Border.all(
                              color: borderColor.withValues(alpha: 0.4),
                              width: 1,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            String.fromCharCode(65 + index),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: borderColor == AppColors.adaptiveBorder(context) ? AppColors.adaptiveTextPrimary(context) : borderColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            optionText,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.adaptiveTextPrimary(context)),
                          ),
                        ),
                        if (_isAnswerSubmitted && isCorrect)
                          const Icon(Icons.check_circle, color: AppColors.emerald, size: 20),
                        if (_isAnswerSubmitted && isSelected && !isCorrect)
                          const Icon(Icons.cancel, color: AppColors.rose, size: 20),
                      ],
                    ),
                  ),
                ),
              );
            }),

            // Explanation & Next Button
            if (_isAnswerSubmitted) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.adaptiveSurface(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.adaptiveBorder(context), width: AppBorders.hairlineWidth),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.lightbulb_outline, size: 18, color: AppColors.amber),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            q['explanation'] ?? '',
                            style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context), height: 1.4),
                          ),
                        ),
                      ],
                    ),
                    if (q['sources'] is List && (q['sources'] as List).isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: (q['sources'] as List)
                            .map(
                              (s) => Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.studyModeSubtle,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  s.toString(),
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.studyModeAccent,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: _nextQuestion,
                  child: Text(
                    _currentQuestionIndex == _questions.length - 1 ? "See Final Results" : "Next Question",
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 32),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildResultsScreen() {
    int score = 0;
    for (int i = 0; i < _questions.length; i++) {
      final corr = (_questions[i]['correct'] ?? _questions[i]['correctIndex'] ?? 0) as int;
      if (i < _userAnswers.length && _userAnswers[i] == corr) {
        score++;
      }
    }
    final percentage = _questions.isNotEmpty ? ((score / _questions.length) * 100).toInt() : 0;
    final topicName = widget.topic.isEmpty ? 'Knowledge' : widget.topic;

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const AppTopBar(title: 'Quiz Results'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.adaptiveSurface(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.adaptiveBorder(context), width: AppBorders.hairlineWidth),
              ),
              child: Column(
                children: [
                  SizedBox(
                    width: 100,
                    height: 100,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 100,
                          height: 100,
                          child: CircularProgressIndicator(
                            value: _questions.isNotEmpty ? (score / _questions.length) : 0.0,
                            strokeWidth: 7,
                            strokeCap: StrokeCap.round,
                            backgroundColor: AppColors.adaptiveBorder(context),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              percentage >= 70 ? AppColors.emerald : AppColors.amber,
                            ),
                          ),
                        ),
                        CircleAvatar(
                          radius: 36,
                          backgroundColor: percentage >= 70
                              ? AppColors.emerald.withValues(alpha: 0.15)
                              : AppColors.amber.withValues(alpha: 0.15),
                          child: Icon(
                            percentage >= 70 ? Icons.emoji_events_rounded : Icons.psychology_rounded,
                            size: 40,
                            color: percentage >= 70 ? AppColors.emerald : AppColors.amber,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    percentage >= 70 ? "Excellent Mastery!" : "Good Practice Attempt!",
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.adaptiveTextPrimary(context)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "You scored $score out of ${_questions.length} ($percentage%) on $topicName",
                    style: TextStyle(color: AppColors.adaptiveTextSecondary(context), fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.emerald.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.emerald.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_circle_rounded, size: 14, color: AppColors.emerald),
                            const SizedBox(width: 4),
                            Text("$score Correct", style: const TextStyle(color: AppColors.emerald, fontWeight: FontWeight.bold, fontSize: 12)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.rose.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.rose.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.cancel_rounded, size: 14, color: AppColors.rose),
                            const SizedBox(width: 4),
                            Text("${_questions.length - score} Incorrect", style: const TextStyle(color: AppColors.rose, fontWeight: FontWeight.bold, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            Align(
              alignment: Alignment.centerLeft,
              child: Text("Answer Review", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.adaptiveTextPrimary(context))),
            ),
            const SizedBox(height: 12),

            ...List.generate(_questions.length, (i) {
              final q = _questions[i];
              final corr = (q['correct'] ?? q['correctIndex'] ?? 0) as int;
              final isCorrect = i < _userAnswers.length && _userAnswers[i] == corr;
              final opts = q['options'] as List;
              final correctOptText = corr < opts.length ? opts[corr] : '';

              return AppCard.standard(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isCorrect ? Icons.check_circle : Icons.cancel,
                          color: isCorrect ? AppColors.emerald : AppColors.rose,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            q['question'],
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.adaptiveTextPrimary(context)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Correct: $correctOptText",
                      style: const TextStyle(color: AppColors.emerald, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      q['explanation'] ?? '',
                      style: TextStyle(color: AppColors.adaptiveTextSecondary(context), fontSize: 12),
                    ),
                  ],
                ),
              );
            }),


            const SizedBox(height: 20),


            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                    onPressed: _restartQuiz,
                    icon: const Icon(Icons.replay),
                    label: const Text("Retry Quiz"),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                    onPressed: () => context.go('/home'),
                    icon: const Icon(Icons.check),
                    label: const Text("Finish"),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }
}

