import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/theme/app_personalization_provider.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/app_glass_surface.dart';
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
    final bottomPadding = media.viewInsets.bottom > 0 ? 6.0 : 8.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 6, 12, bottomPadding),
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

                // Main Liquid Glass Floating Capsule Composer
                AppGlassSurface(
                  borderRadius: BorderRadius.circular(26),
                  variant: AppGlassVariant.chrome,
                  useBlur: true,
                  blurSigma: 26,
                  borderWidth: 0.7,
                  shadows: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.08),
                      blurRadius: 18,
                      spreadRadius: -4,
                      offset: const Offset(0, 6),
                    ),
                  ],
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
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
                                        ? PersonalizationScope.of(context).accent.primary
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

                const SizedBox(height: 4),
                Center(
                  child: Text(
                    chatState.isStudyMode
                        ? 'Study Mode · Grounded in your notes'
                        : 'General Mode · Verify with your notes',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.adaptiveTextMuted(context).withValues(alpha: 0.8),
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
