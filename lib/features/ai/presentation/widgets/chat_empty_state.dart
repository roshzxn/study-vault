import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/ai/presentation/providers/chat_provider.dart';
import 'package:study_vault/features/ai/presentation/widgets/material_attachment_dialog.dart';
import 'package:study_vault/features/import/presentation/widgets/import_source_dialog.dart';

/// Ultra-minimal, airy ChatGPT/Claude-inspired empty state.
/// Keeps breathing room wide, trims heavy card stacks into sleek prompt rows,
/// and follows the user's selected accent tint everywhere.
class ChatEmptyState extends ConsumerWidget {
  final void Function(String prompt) onPromptSelected;

  const ChatEmptyState({
    super.key,
    required this.onPromptSelected,
  });

  void _showSubjectPicker(
    BuildContext context,
    WidgetRef ref,
    String? activeSubject,
    Color adaptiveAccent,
  ) {
    AppBottomSheet.show<void>(
      context: context,
      title: 'Filter by Subject',
      isScrollable: false,
      padding: EdgeInsets.zero,
      child: Consumer(
        builder: (context, ref, _) {
          final subjects = ref.watch(academicWorkspaceProvider).subjects;
          return SafeArea(
            top: false,
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(16),
              children: [
                ListTile(
                  leading: const Icon(Icons.all_inclusive_rounded),
                  title: const Text('All Subjects'),
                  trailing: activeSubject == null
                      ? Icon(Icons.check_rounded, color: adaptiveAccent)
                      : null,
                  onTap: () {
                    ref.read(chatProvider.notifier).setSubject(null);
                    Navigator.of(context).pop();
                  },
                ),
                ...subjects.map((s) {
                  final isSelected =
                      activeSubject == s.id || activeSubject == s.name;
                  return ListTile(
                    leading: const Icon(Icons.folder_open_rounded),
                    title: Text(s.name),
                    trailing: isSelected
                        ? Icon(Icons.check_rounded, color: adaptiveAccent)
                        : null,
                    onTap: () {
                      ref
                          .read(chatProvider.notifier)
                          .setSubject(s.id, displayName: s.name);
                      Navigator.of(context).pop();
                    },
                  );
                }),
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
    final accent = PersonalizationScope.of(context).accent;
    final adaptiveAccent = accent.adaptive(context);
    final isDark = AppColors.isDark(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final resolvedSubjectName = chatState.activeSubjectLabel;
    final isAllMaterials =
        chatState.activeSubject == null && chatState.selectedSourceCount == 0;

    final prompts = [
      (
        icon: Icons.menu_book_rounded,
        title: 'Explain this chapter',
        query: 'Explain this chapter clearly using my uploaded study materials.',
      ),
      (
        icon: Icons.summarize_outlined,
        title: 'Summarize my notes',
        query: 'Summarize my notes highlighting core definitions and key formulas.',
      ),
      (
        icon: Icons.quiz_outlined,
        title: 'Prepare exam questions',
        query: 'Prepare 5 practice exam questions with model answers from my uploaded materials.',
      ),
      (
        icon: Icons.psychology_outlined,
        title: 'Explain this topic step by step',
        query: 'Explain the main topic step by step based on my uploaded study materials.',
      ),
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Clean minimal sparkle mark
              Icon(
                Icons.auto_awesome_rounded,
                size: 30,
                color: adaptiveAccent,
              ),
              const SizedBox(height: 14),
              Text(
                'What do you want to learn today?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.45,
                  height: 1.2,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Answers grounded strictly in your notes with page citations.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: textMuted,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 18),

              // Ultra-light source scope pills (single calm row, wraps cleanly on 320px)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  _ScopePill(
                    icon: Icons.all_inclusive_rounded,
                    label: 'All',
                    selected: isAllMaterials,
                    accentColor: adaptiveAccent,
                    onTap: () {
                      final notifier = ref.read(chatProvider.notifier);
                      notifier.clearMaterial();
                      notifier.setSubject(null);
                    },
                  ),
                  _ScopePill(
                    icon: Icons.folder_open_rounded,
                    label: resolvedSubjectName ?? 'Subject',
                    showChevron: true,
                    selected: chatState.activeSubject != null,
                    accentColor: adaptiveAccent,
                    onTap: () => _showSubjectPicker(
                      context,
                      ref,
                      chatState.activeSubject,
                      adaptiveAccent,
                    ),
                  ),
                  _ScopePill(
                    icon: chatState.selectedSourceCount > 0
                        ? Icons.description_rounded
                        : Icons.attach_file_rounded,
                    label: chatState.activeMaterialTitle ?? 'Materials',
                    selected: chatState.selectedSourceCount > 0,
                    accentColor: adaptiveAccent,
                    onTap: () => MaterialAttachmentDialog.show(context),
                  ),
                  _ScopePill(
                    icon: Icons.upload_file_rounded,
                    label: 'Upload',
                    selected: false,
                    accentColor: adaptiveAccent,
                    onTap: () => ImportSourceDialog.show(context),
                  ),
                ],
              ),

              const SizedBox(height: 28),

              // Sleek minimal single-line prompt suggestions (half the height of old cards)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: prompts.map((p) {
                  return InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => onPromptSelected(p.query),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : Colors.black.withValues(alpha: 0.035),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.10)
                              : Colors.black.withValues(alpha: 0.08),
                          width: 0.7,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(p.icon, size: 15, color: adaptiveAccent),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              p.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScopePill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool showChevron;
  final Color accentColor;
  final VoidCallback onTap;

  const _ScopePill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accentColor,
    required this.onTap,
    this.showChevron = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? accentColor.withValues(alpha: isDark ? 0.16 : 0.10)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? accentColor.withValues(alpha: 0.45)
                : AppColors.adaptiveBorder(context).withValues(alpha: 0.6),
            width: 0.7,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13.5,
              color: selected ? accentColor : textSecondary,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? accentColor : textSecondary,
                ),
              ),
            ),
            if (showChevron) ...[
              const SizedBox(width: 2),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 14,
                color: selected ? accentColor : textSecondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
