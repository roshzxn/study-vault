import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/features/ai/presentation/providers/chat_provider.dart';
import 'package:study_vault/features/ai/presentation/widgets/material_attachment_dialog.dart';

/// Docked ChatGPT-style message composer supporting text input,
/// material selection pills, contextual attachments, voice input, and streaming stop.
class ChatComposer extends ConsumerWidget {
  final TextEditingController controller;
  final bool isListening;
  final VoidCallback onAttachmentPressed;
  final VoidCallback onVoicePressed;
  final void Function(String text) onSend;

  const ChatComposer({
    super.key,
    required this.controller,
    required this.isListening,
    required this.onAttachmentPressed,
    required this.onVoicePressed,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chatState = ref.watch(chatProvider);
    final isDark = AppColors.isDark(context);
    final selectedMaterials = chatState.activeMaterialTitles;
    final hasInput = controller.text.trim().isNotEmpty;

    final media = MediaQuery.of(context);
    final isMobileBarVisible =
        AppBreakpoints.isMobile(context) && media.viewInsets.bottom == 0;
    final bottomBarBuffer = isMobileBarVisible ? 14.0 : 0.0;

    return Container(
      padding: EdgeInsets.fromLTRB(14, 8, 14, 8 + bottomBarBuffer),
      decoration: BoxDecoration(
        color: AppColors.adaptiveBackground(context),
        border: Border(
          top: BorderSide(color: AppColors.adaptiveBorder(context)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Active Material Chips Strip
                if (selectedMaterials.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ...selectedMaterials.entries.map(
                            (entry) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: InputChip(
                                avatar: const Icon(
                                  Icons.description_outlined,
                                  size: 14,
                                  color: AppColors.studyModeAccent,
                                ),
                                label: Text(
                                  entry.value,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                deleteIcon: const Icon(Icons.close_rounded, size: 14),
                                onDeleted: () => ref
                                    .read(chatProvider.notifier)
                                    .toggleMaterialSelection(entry.key, entry.value),
                                backgroundColor: AppColors.studyModeSubtle,
                                side: BorderSide(
                                  color: AppColors.studyModeAccent.withValues(alpha: 0.35),
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                          ),
                          ActionChip(
                            label: const Text('+ Add', style: TextStyle(fontSize: 11.5)),
                            onPressed: () => MaterialAttachmentDialog.show(context),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                  ),

                // Main Composer Pill
                Container(
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.chatComposerDark
                        : AppColors.chatComposerLight,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: AppColors.adaptiveBorder(context),
                      width: 1.0,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.add_rounded, size: 22),
                        color: AppColors.adaptiveTextSecondary(context),
                        tooltip: 'Attach Material or Image',
                        onPressed:
                            chatState.isGenerating ? null : onAttachmentPressed,
                      ),
                      Expanded(
                        child: TextField(
                          controller: controller,
                          enabled: !chatState.isGenerating,
                          minLines: 1,
                          maxLines: 5,
                          textInputAction: TextInputAction.send,
                          onSubmitted: onSend,
                          decoration: InputDecoration(
                            hintText: isListening
                                ? 'Listening...'
                                : (chatState.isGenerating
                                    ? 'Generating grounded response...'
                                    : (chatState.activeMaterialTitle != null
                                        ? 'Ask about ${chatState.activeMaterialTitle}...'
                                        : 'Ask anything about your study materials...')),
                            hintStyle: TextStyle(
                              fontSize: 14,
                              color: AppColors.adaptiveTextMuted(context),
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                          color: isListening
                              ? AppColors.destructive
                              : AppColors.adaptiveTextSecondary(context),
                        ),
                        tooltip: 'Voice Input',
                        onPressed: chatState.isGenerating ? null : onVoicePressed,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4, right: 4),
                        child: chatState.isGenerating
                            ? Semantics(
                                label: 'Stop generation',
                                button: true,
                                child: Tooltip(
                                  message: 'Stop generation',
                                  child: Material(
                                    color: AppColors.destructive,
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: () => ref
                                          .read(chatProvider.notifier)
                                          .stopGeneration(),
                                      child: const Padding(
                                        padding: EdgeInsets.all(8.0),
                                        child: Icon(
                                          Icons.stop_rounded,
                                          size: 20,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            : Semantics(
                                label: 'Send message',
                                button: true,
                                enabled: hasInput,
                                child: Tooltip(
                                  message: 'Send message',
                                  child: Material(
                                    color: hasInput
                                        ? AppColors.primary
                                        : AppColors.adaptiveSurfaceElevated(context),
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: hasInput
                                          ? () => onSend(controller.text)
                                          : null,
                                      child: Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: Icon(
                                          Icons.arrow_upward_rounded,
                                          size: 20,
                                          color: hasInput
                                              ? Colors.white
                                              : AppColors.adaptiveTextMuted(context),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 6),
                Center(
                  child: Text(
                    chatState.isStudyMode
                        ? 'Study Mode active • Grounded strictly in your selected materials.'
                        : 'General Mode • Verify important facts with your course materials.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.adaptiveTextMuted(context),
                    ),
                    textAlign: TextAlign.center,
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
