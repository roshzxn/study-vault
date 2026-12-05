import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/ai/presentation/providers/chat_provider.dart';
import 'package:study_vault/features/ai/presentation/widgets/material_attachment_dialog.dart';
import 'package:study_vault/features/import/presentation/widgets/import_source_dialog.dart';

/// Clean ChatGPT-inspired empty state featuring Study Vault branding,
/// subject selector, material grounding action, and starter prompts.
class ChatEmptyState extends ConsumerWidget {
  final void Function(String prompt) onPromptSelected;

  const ChatEmptyState({
    super.key,
    required this.onPromptSelected,
  });

  void _showSubjectPicker(BuildContext context, WidgetRef ref, String? activeSubject) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppColors.adaptiveSurface(context),
      barrierColor: Colors.black.withValues(alpha: 0.48),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final subjects = ref.watch(academicWorkspaceProvider).subjects;
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Filter by Subject',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                ListTile(
                  leading: const Icon(Icons.all_inclusive_rounded),
                  title: const Text('All Subjects'),
                  trailing: activeSubject == null
                      ? const Icon(Icons.check_rounded, color: AppColors.studyModeAccent)
                      : null,
                  onTap: () {
                    ref.read(chatProvider.notifier).setSubject(null);
                    Navigator.of(ctx).pop();
                  },
                ),
                ...subjects.map(
                  (s) {
                    final isSelected =
                        activeSubject == s.id || activeSubject == s.name;
                    return ListTile(
                      leading: const Icon(Icons.folder_open_rounded),
                      title: Text(s.name),
                      trailing: isSelected
                          ? const Icon(Icons.check_rounded, color: AppColors.studyModeAccent)
                          : null,
                      onTap: () {
                        ref.read(chatProvider.notifier).setSubject(s.id, displayName: s.name);
                        Navigator.of(ctx).pop();
                      },
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chatState = ref.watch(chatProvider);
    final theme = Theme.of(context);
    final resolvedSubjectName = chatState.activeSubjectLabel;
    final isAllMaterials =
        chatState.activeSubject == null && chatState.selectedSourceCount == 0;

    final prompts = [
      (
        icon: Icons.menu_book_rounded,
        title: 'Explain this chapter',
        subtitle: 'Clear breakdown strictly from your uploaded material',
        query: 'Explain this chapter clearly using my uploaded study materials.',
      ),
      (
        icon: Icons.summarize_outlined,
        title: 'Summarize my notes',
        subtitle: 'Key formulas, theorems, definitions & page references',
        query: 'Summarize my notes highlighting core definitions and key formulas.',
      ),
      (
        icon: Icons.quiz_outlined,
        title: 'Prepare exam questions',
        subtitle: 'Generate high-yield exam questions from selected sources',
        query: 'Prepare 5 practice exam questions with model answers from my uploaded materials.',
      ),
      (
        icon: Icons.psychology_outlined,
        title: 'Explain this topic step by step',
        subtitle: 'Guided Socratic explanation grounded in your lecture slides',
        query: 'Explain the main topic step by step based on my uploaded study materials.',
      ),
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.studyModeSubtle,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.studyModeAccent.withValues(alpha: 0.35),
                  ),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  size: 20,
                  color: AppColors.studyModeAccent,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'What do you want to learn today?',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: AppColors.adaptiveTextPrimary(context),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Study Mode answers strictly from your uploaded materials with verifiable page citations.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.4,
                  color: AppColors.adaptiveTextSecondary(context),
                ),
              ),
              const SizedBox(height: 14),

              // Context Selector Row: All Materials | Select Subjects | Select Materials | Upload Files
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ActionChip(
                    avatar: Icon(
                      Icons.all_inclusive_rounded,
                      size: 15,
                      color: isAllMaterials
                          ? AppColors.studyModeAccent
                          : AppColors.adaptiveTextMuted(context),
                    ),
                    label: Text(
                      'All Materials',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isAllMaterials
                            ? AppColors.studyModeAccent
                            : AppColors.adaptiveTextPrimary(context),
                      ),
                    ),
                    backgroundColor: isAllMaterials
                        ? AppColors.studyModeSubtle
                        : AppColors.adaptiveSurface(context),
                    side: BorderSide(
                      color: isAllMaterials
                          ? AppColors.studyModeAccent.withValues(alpha: 0.45)
                          : AppColors.adaptiveBorder(context),
                    ),
                    shape: const StadiumBorder(),
                    onPressed: () {
                      final notifier = ref.read(chatProvider.notifier);
                      notifier.clearMaterial();
                      notifier.setSubject(null);
                    },
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => _showSubjectPicker(context, ref, chatState.activeSubject),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.adaptiveSurface(context),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: chatState.activeSubject != null
                              ? AppColors.adaptivePrimary(context)
                              : AppColors.adaptiveBorder(context),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.folder_open_rounded,
                            size: 15,
                            color: AppColors.adaptivePrimary(context),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              resolvedSubjectName ?? 'Select Subjects',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.adaptiveTextPrimary(context),
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(Icons.keyboard_arrow_down_rounded, size: 16),
                        ],
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      side: BorderSide(
                        color: chatState.selectedSourceCount > 0
                            ? AppColors.studyModeAccent
                            : AppColors.adaptiveBorder(context),
                      ),
                      backgroundColor: AppColors.adaptiveSurface(context),
                    ),
                    icon: Icon(
                      chatState.selectedSourceCount > 0
                          ? Icons.description_rounded
                          : Icons.attach_file_rounded,
                      size: 15,
                      color: AppColors.studyModeAccent,
                    ),
                    label: Text(
                      chatState.activeMaterialTitle != null
                          ? chatState.activeMaterialTitle!
                          : 'Select Materials',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.adaptiveTextPrimary(context),
                      ),
                    ),
                    onPressed: () => MaterialAttachmentDialog.show(context),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => ImportSourceDialog.show(context),
                    icon: const Icon(Icons.upload_file_rounded, size: 15),
                    label: const Text(
                      'Upload Files',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // 2x2 Prompt Cards Grid
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 480;
                  if (isWide) {
                    return Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: PromptSuggestionCard(
                                icon: prompts[0].icon,
                                title: prompts[0].title,
                                subtitle: prompts[0].subtitle,
                                onTap: () => onPromptSelected(prompts[0].query),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: PromptSuggestionCard(
                                icon: prompts[1].icon,
                                title: prompts[1].title,
                                subtitle: prompts[1].subtitle,
                                onTap: () => onPromptSelected(prompts[1].query),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: PromptSuggestionCard(
                                icon: prompts[2].icon,
                                title: prompts[2].title,
                                subtitle: prompts[2].subtitle,
                                onTap: () => onPromptSelected(prompts[2].query),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: PromptSuggestionCard(
                                icon: prompts[3].icon,
                                title: prompts[3].title,
                                subtitle: prompts[3].subtitle,
                                onTap: () => onPromptSelected(prompts[3].query),
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  }

                  return Column(
                    children: prompts
                        .map(
                          (p) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: PromptSuggestionCard(
                              icon: p.icon,
                              title: p.title,
                              subtitle: p.subtitle,
                              onTap: () => onPromptSelected(p.query),
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
