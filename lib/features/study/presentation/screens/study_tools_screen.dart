import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/add_material_sheet.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/core/providers/ai_providers.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/ai/presentation/widgets/ai_quick_setup_sheet.dart';
import 'package:study_vault/features/study/presentation/screens/study_planner_screen.dart';
import 'package:study_vault/features/vault/domain/models/material_item.dart';
import 'package:study_vault/features/vault/presentation/providers/vault_provider.dart';

/// Unified Study Hub combining strictly grounded Study Tools and Exam Planner
/// under an iOS sliding segmented switch.
class StudyToolsScreen extends ConsumerStatefulWidget {
  final int initialSegment;
  const StudyToolsScreen({super.key, this.initialSegment = 0});

  @override
  ConsumerState<StudyToolsScreen> createState() => _StudyToolsScreenState();
}

class _StudyToolsScreenState extends ConsumerState<StudyToolsScreen> {
  late int _segment;
  String? _selectedSubjectId;
  final Set<String> _selectedMaterialIds = {};
  bool _isGenerating = false;
  String? _generatedOutput;
  bool _needsAiSetup = false;
  List<AiSource> _generatedSources = const [];
  String? _generatedTitle;

  @override
  void initState() {
    super.initState();
    _segment = widget.initialSegment.clamp(0, 1);
  }

  Future<void> _generateGroundedToolOutput(String toolType) async {
    final materials = _filteredMaterials(ref.read(vaultProvider).materials);
    if (materials.isEmpty && _selectedMaterialIds.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Upload or select at least one study material first.'),
          ),
        );
      }
      return;
    }

    final targetIds = _selectedMaterialIds.isNotEmpty
        ? _selectedMaterialIds.toList()
        : materials.take(3).map((m) => m.id).toList();
    final primaryMaterial = materials.where((m) => targetIds.contains(m.id)).firstOrNull;
    final topic = primaryMaterial?.title ??
        _resolveSubjectName() ??
        'Selected Study Materials';

    if (toolType == 'flashcards') {
      context.push(
        '/study/flashcards/${Uri.encodeComponent(topic)}',
        extra: {
          'materialId': primaryMaterial?.id,
          'materialIds': targetIds,
          'subjectId': _selectedSubjectId,
        },
      );
      return;
    }

    if (toolType == 'quiz') {
      context.push(
        '/study/quiz/${Uri.encodeComponent(topic)}',
        extra: {
          'materialId': primaryMaterial?.id,
          'materialIds': targetIds,
          'subjectId': _selectedSubjectId,
        },
      );
      return;
    }

    setState(() {
      _isGenerating = true;
      _generatedOutput = null;
      _needsAiSetup = false;
      _generatedSources = const [];
      _generatedTitle = toolType == 'summary'
          ? 'Material Summary: $topic'
          : 'Important Exam Questions: $topic';
    });

    try {
      final orchestrator = ref.read(aiOrchestratorProvider);
      final query = toolType == 'summary'
          ? 'Generate a structured, comprehensive summary with key definitions, formulas, and takeaways strictly from the selected study materials.'
          : 'Generate 6 high-yield important exam questions with model answers grounded strictly in the selected study materials.';

      final response = await orchestrator.ask(
        AiRequest(
          mode: toolType == 'summary' ? AiMode.summary : AiMode.quiz,
          userMessage: query,
          subjectContext: _selectedSubjectId,
          materialId: primaryMaterial?.id,
          targetMaterialIds: targetIds,
          isStrictGrounded: true,
        ),
      );

      if (mounted) {
        setState(() {
          _generatedOutput = response.answer;
          _generatedSources = response.sources;
          _isGenerating = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString();
        setState(() {
          _needsAiSetup = msg.contains('NO_PROVIDER_CONFIGURED') ||
              msg.contains('Configure AI Provider') ||
              msg.contains('API key');
          _generatedOutput = _needsAiSetup
              ? 'Connect a Gemini, Claude, or Local Ollama provider to generate summaries and exam questions from your materials.'
              : 'Unable to generate from your materials right now: $e';
          _isGenerating = false;
        });
      }
    }
  }

  List<MaterialItem> _filteredMaterials(List<MaterialItem> all) {
    if (_selectedSubjectId == null) return all;
    return all.where((m) => m.subjectId == _selectedSubjectId).toList();
  }

  String? _resolveSubjectName() {
    if (_selectedSubjectId == null) return null;
    final subjects = ref.read(academicWorkspaceProvider).subjects;
    return subjects.where((s) => s.id == _selectedSubjectId).firstOrNull?.name;
  }

  @override
  Widget build(BuildContext context) {
    final vaultState = ref.watch(vaultProvider);
    final academicState = ref.watch(academicWorkspaceProvider);
    final subjects = academicState.subjects;
    final materials = _filteredMaterials(vaultState.materials);
    final isDark = AppColors.isDark(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppDimensions.safeBottomClearance(context),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (AppBreakpoints.isMobile(context)) ...[
                        AppGlassIconButton(
                          icon: AppIcons.back,
                          size: 38,
                          iconSize: 18,
                          tooltip: 'Back',
                          onPressed: () {
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            } else {
                              context.go('/home');
                            }
                          },
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _segment == 0 ? 'Study Tools' : 'Study Planner',
                              style: AppTypography.headline.copyWith(
                                color: AppColors.adaptiveTextPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _segment == 0
                                  ? 'Learn, practice, and organize around your study materials.'
                                  : 'Upcoming exams, revision goals, and spaced repetition due.',
                              style: AppTypography.bodySmall.copyWith(
                                color: AppColors.adaptiveTextSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: AppSegmentedControl.fromLabels<int>(
                      groupValue: _segment,
                      labels: const {
                        0: 'Study Tools',
                        1: 'Exam Planner',
                      },
                      onValueChanged: (val) {
                        if (val != null) setState(() => _segment = val);
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  if (_segment == 1) ...[
                    const StudyPlannerScreen(embedded: true),
                  ] else ...[
                    StudyModeBadge(
                      isStrictStudyMode: true,
                      selectedMaterialCount: _selectedMaterialIds.isNotEmpty
                          ? _selectedMaterialIds.length
                          : materials.length,
                      subjectName: _resolveSubjectName(),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    if (materials.isEmpty) ...[
                      GestureDetector(
                        onTap: () => AddMaterialSheet.show(context),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: AppColors.adaptiveSurface(context),
                            borderRadius: AppRadius.card,
                            border: Border.all(
                              color: AppColors.adaptiveSeparator(context).withValues(alpha: 0.65),
                              width: 0.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.primarySubtle,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Icon(
                                  CupertinoIcons.plus,
                                  size: 18,
                                  color: isDark ? AppColors.primaryLight : AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'No Study Materials Yet',
                                      style: AppTypography.body.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.adaptiveTextPrimary(context),
                                      ),
                                    ),
                                    Text(
                                      'Tap to upload PDFs, scans, or notes first.',
                                      style: AppTypography.caption.copyWith(
                                        color: AppColors.adaptiveTextSecondary(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                CupertinoIcons.chevron_forward,
                                size: 16,
                                color: AppColors.adaptiveTextMuted(context),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ] else ...[
                      if (subjects.isNotEmpty) ...[
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              AppChip(
                                label: 'All Subjects',
                                isSelected: _selectedSubjectId == null,
                                onTap: () => setState(() {
                                  _selectedSubjectId = null;
                                  _selectedMaterialIds.clear();
                                }),
                              ),
                              const SizedBox(width: 8),
                              ...subjects.map(
                                (s) => Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: AppChip(
                                    label: s.name,
                                    isSelected: _selectedSubjectId == s.id,
                                    onTap: () => setState(() {
                                      _selectedSubjectId = s.id;
                                      _selectedMaterialIds.clear();
                                    }),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      Text(
                        'Source Materials (${_selectedMaterialIds.isEmpty ? "Auto: top ${materials.take(3).length}" : "${_selectedMaterialIds.length} selected"})',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.adaptiveTextSecondary(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: materials.take(8).map((m) {
                          final selected = _selectedMaterialIds.contains(m.id);
                          return FilterChip(
                            selected: selected,
                            label: Text(
                              m.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            onSelected: (val) {
                              setState(() {
                                if (val) {
                                  _selectedMaterialIds.add(m.id);
                                } else {
                                  _selectedMaterialIds.remove(m.id);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    // Organized Study Sections: LEARN | PRACTICE | ORGANIZE
                    _buildCategorySection(
                      context,
                      header: 'LEARN',
                      cards: [
                        _ToolCard(
                          icon: CupertinoIcons.pencil_outline,
                          title: 'Notes',
                          subtitle:
                              'Create clean Markdown notes, formulas & chapter summaries',
                          accent: AppColors.amber,
                          onTap: () => context.push('/notes/create', extra: {
                            if (_selectedSubjectId != null) 'subjectId': _selectedSubjectId,
                          }),
                        ),
                        _ToolCard(
                          icon: CupertinoIcons.doc_text,
                          title: 'Summarize Materials',
                          subtitle:
                              'Distill key concepts, definitions & citations from files',
                          accent: AppColors.primaryLight,
                          onTap: () => _generateGroundedToolOutput('summary'),
                        ),
                        _ToolCard(
                          icon: CupertinoIcons.square_stack_3d_up,
                          title: 'Flashcards (SM-2)',
                          subtitle:
                              'Spaced repetition active recall cards generated from notes',
                          accent: AppColors.studyModeAccent,
                          onTap: () => _generateGroundedToolOutput('flashcards'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    _buildCategorySection(
                      context,
                      header: 'PRACTICE',
                      cards: [
                        _ToolCard(
                          icon: CupertinoIcons.checkmark_circle,
                          title: 'Practice Quiz',
                          subtitle:
                              'Multiple-choice self-test with grounded explanations',
                          accent: AppColors.info,
                          onTap: () => _generateGroundedToolOutput('quiz'),
                        ),
                        _ToolCard(
                          icon: CupertinoIcons.question_circle,
                          title: 'Important Questions',
                          subtitle:
                              'Likely exam questions and model answers from your chapters',
                          accent: AppColors.warning,
                          onTap: () => _generateGroundedToolOutput('questions'),
                        ),
                        _ToolCard(
                          icon: CupertinoIcons.timer,
                          title: 'Mock Tests',
                          subtitle:
                              'Full-length timed test simulation across selected topics',
                          accent: const Color(0xFF8B5CF6),
                          onTap: () {
                            final mats = _filteredMaterials(materials);
                            final ids = _selectedMaterialIds.isNotEmpty
                                ? _selectedMaterialIds.toList()
                                : mats.take(5).map((m) => m.id).toList();
                            final topic = _resolveSubjectName() ??
                                (mats.isNotEmpty ? '${mats.first.title} Mock Test' : 'Comprehensive Mock Test');
                            context.push(
                              '/study/quiz/${Uri.encodeComponent(topic)}',
                              extra: {
                                if (ids.isNotEmpty) 'materialIds': ids,
                                if (_selectedSubjectId != null) 'subjectId': _selectedSubjectId,
                              },
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    _buildCategorySection(
                      context,
                      header: 'ORGANIZE',
                      cards: [
                        _ToolCard(
                          icon: CupertinoIcons.calendar_today,
                          title: 'Study Planner',
                          subtitle:
                              'Plan exam targets, milestones & daily workload targets',
                          accent: AppColors.primary,
                          onTap: () => setState(() => _segment = 1),
                        ),
                        _ToolCard(
                          icon: CupertinoIcons.arrow_2_circlepath,
                          title: 'Revision',
                          subtitle:
                              'Review due spaced-repetition flashcards before memory decays',
                          accent: AppColors.emerald,
                          onTap: () {
                            final mats = _filteredMaterials(materials);
                            final topic = _resolveSubjectName() ??
                                (mats.isNotEmpty ? mats.first.title : 'Daily Revision');
                            context.push(
                              '/study/flashcards/${Uri.encodeComponent(topic)}',
                              extra: {
                                if (_selectedMaterialIds.isNotEmpty)
                                  'materialIds': _selectedMaterialIds.toList(),
                                if (_selectedSubjectId != null) 'subjectId': _selectedSubjectId,
                              },
                            );
                          },
                        ),
                        _ToolCard(
                          icon: CupertinoIcons.clock,
                          title: 'Study Schedule',
                          subtitle:
                              'View your upcoming exam timetable and countdown milestones',
                          accent: AppColors.cyan,
                          onTap: () => context.push('/planner?tab=2'),
                        ),
                      ],
                    ),

                    if (_isGenerating) ...[
                      const SizedBox(height: AppSpacing.lg),
                      const AppLoadingState(
                        message: 'Analyzing selected study materials...',
                      ),
                    ],

                    if (_generatedOutput != null && !_isGenerating) ...[
                      const SizedBox(height: AppSpacing.lg),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.adaptiveSurface(context),
                          borderRadius: AppRadius.card,
                          border: Border.all(
                            color: AppColors.adaptiveSeparator(context).withValues(alpha: 0.65),
                            width: 0.5,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _generatedTitle ?? 'Generated Study Material',
                              style: AppTypography.title.copyWith(
                                color: AppColors.adaptiveTextPrimary(context),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            MarkdownBody(
                              data: MathMarkdownPreprocessor.format(_generatedOutput!),
                              selectable: true,
                              syntaxHighlighter: StudyVaultSyntaxHighlighter(context),
                              styleSheet: MarkdownStyleSheet(
                                p: AppTypography.body.copyWith(
                                  color: AppColors.adaptiveTextPrimary(context),
                                  height: 1.55,
                                ),
                                h2: AppTypography.title.copyWith(
                                  color: AppColors.adaptiveTextPrimary(context),
                                ),
                                h3: AppTypography.subtitle.copyWith(
                                  color: AppColors.primaryLight,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (_needsAiSetup) ...[
                              const SizedBox(height: AppSpacing.md),
                              CupertinoButton(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                minimumSize: Size.zero,
                                color: AppColors.primary,
                                borderRadius: AppRadius.button,
                                onPressed: () => AiQuickSetupSheet.show(context),
                                child: const Text(
                                  'Configure AI Provider',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                            if (_generatedSources.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.md),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _generatedSources
                                    .map(
                                      (s) => CitationChip(
                                        source: s,
                                        onTap: () => context.push(
                                          '/files/${s.fileId}?page=${s.pageNumber}',
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategorySection(
    BuildContext context, {
    required String header,
    required List<Widget> cards,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(
            header,
            style: AppTypography.caption.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.adaptiveTextMuted(context),
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 540;
            if (isWide) {
              return GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 2.4,
                children: cards
                    .map((c) => Container(
                          decoration: BoxDecoration(
                            color: AppColors.adaptiveSurface(context),
                            borderRadius: AppRadius.card,
                            border: Border.all(
                              color: AppColors.adaptiveSeparator(context)
                                  .withValues(alpha: 0.65),
                              width: 0.5,
                            ),
                          ),
                          child: c,
                        ))
                    .toList(),
              );
            }
            return AppGroupedCard(
              dividerIndent: 68,
              children: cards,
            );
          },
        ),
      ],
    );
  }
}

class _ToolCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;

  const _ToolCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: accent, size: 19),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: AppTypography.subtitle.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.adaptiveTextPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.adaptiveTextSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              CupertinoIcons.chevron_forward,
              size: 16,
              color: AppColors.adaptiveTextMuted(context),
            ),
          ],
        ),
      ),
    );
  }
}
