import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/core/services/speech_service.dart';
import 'package:study_vault/core/services/text_to_speech_service.dart';
import 'package:study_vault/features/ai/data/repositories/ai_conversation_repository.dart';
import 'package:study_vault/features/ai/data/services/chat_export_service.dart';
import 'package:study_vault/features/ai/presentation/providers/chat_provider.dart';
import 'package:study_vault/features/ai/presentation/widgets/chat_composer.dart';
import 'package:study_vault/features/ai/presentation/widgets/chat_empty_state.dart';
import 'package:study_vault/features/ai/presentation/widgets/chat_history_drawer.dart';
import 'package:study_vault/features/ai/presentation/widgets/material_attachment_dialog.dart';
import 'package:study_vault/features/ai/presentation/widgets/streaming_message.dart';
import 'package:study_vault/features/ai/presentation/widgets/voice_study_modal.dart';
import 'package:study_vault/features/import/presentation/widgets/import_source_dialog.dart';

/// Clean ChatGPT-inspired AI Study Assistant screen.
class AIScreen extends ConsumerStatefulWidget {
  final String? initialSubject;
  final String? initialMaterialId;
  final String? initialMaterialTitle;
  final String? initialMode;
  final String? initialQuery;
  final bool startFreshSession;

  const AIScreen({
    super.key,
    this.initialSubject,
    this.initialMaterialId,
    this.initialMaterialTitle,
    this.initialMode,
    this.initialQuery,
    this.startFreshSession = false,
  });

  @override
  ConsumerState<AIScreen> createState() => _AIScreenState();
}

class _AIScreenState extends ConsumerState<AIScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final TextToSpeechService _tts = TextToSpeechService();
  final SpeechService _speech = SpeechService();
  bool _isListening = false;
  String? _attachedImagePath;

  void _applyInitialContext() {
    if (!mounted) return;
    final hasContext = widget.initialSubject != null ||
        widget.initialMaterialId != null ||
        (widget.initialQuery != null && widget.initialQuery!.trim().isNotEmpty);
    final notifier = ref.read(chatProvider.notifier);

    if (widget.startFreshSession && hasContext) {
      notifier.startNewChat(
        subject: widget.initialSubject,
        materialId: widget.initialMaterialId,
        materialTitle: widget.initialMaterialTitle,
      );
    } else if (widget.initialSubject != null || widget.initialMaterialId != null) {
      notifier.setContext(
        subject: widget.initialSubject,
        materialId: widget.initialMaterialId,
        materialTitle: widget.initialMaterialTitle,
      );
    }
    if (widget.initialMode != null) {
      notifier.setMode(widget.initialMode!);
    }
    if (widget.initialQuery != null && widget.initialQuery!.trim().isNotEmpty) {
      _sendQuery(widget.initialQuery!.trim());
    }
  }

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      if (mounted) setState(() {});
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _applyInitialContext());
  }

  @override
  void didUpdateWidget(covariant AIScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed = oldWidget.initialMaterialId != widget.initialMaterialId ||
        oldWidget.initialQuery != widget.initialQuery ||
        oldWidget.initialSubject != widget.initialSubject ||
        oldWidget.initialMode != widget.initialMode;
    if (changed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _applyInitialContext());
    }
  }

  void _sendQuery(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return;
    HapticFeedback.lightImpact();
    ref
        .read(chatProvider.notifier)
        .sendMessage(clean, imagePath: _attachedImagePath);
    _controller.clear();
    setState(() => _attachedImagePath = null);
    _scrollToBottom();
  }

  void _toggleListening() async {
    if (_isListening) {
      _speech.stopListening();
      if (mounted) setState(() => _isListening = false);
    } else {
      final available = await _speech.init();
      if (!mounted) return;
      if (available) {
        setState(() => _isListening = true);
        _speech.startListening((recognized) {
          if (mounted) {
            setState(() {
              _controller.text = recognized;
            });
          }
        });
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Speech recognition not available on this device'),
          ),
        );
      }
    }
  }

  Future<void> _pickImageAttachment(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final image = await picker.pickImage(source: source);
      if (image != null && mounted) {
        setState(() => _attachedImagePath = image.path);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Image attached for material reasoning'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not access image: $e')),
        );
      }
    }
  }

  void _showAttachmentOptions() {
    AppBottomSheet.show<void>(
      context: context,
      title: 'Add Study Context',
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(Icons.auto_stories_rounded,
                color: AppColors.studyModeAccent),
            title: Text('Attach Material from Vault',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.adaptiveTextPrimary(context),
                )),
            subtitle: Text('Select one or more uploaded PDFs or notes',
                style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
            onTap: () {
              Navigator.of(context).pop();
              MaterialAttachmentDialog.show(context);
            },
          ),
          ListTile(
            leading: Icon(Icons.upload_file_rounded,
                color: AppColors.primaryLight),
            title: Text('Upload New Study Material',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.adaptiveTextPrimary(context),
                )),
            subtitle: Text('Open Materials Library to upload files',
                style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
            onTap: () {
              Navigator.of(context).pop();
              context.push('/library');
            },
          ),
          ListTile(
            leading: Icon(Icons.camera_alt_rounded,
                color: AppColors.info),
            title: Text('Take Photo / Scan Page',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.adaptiveTextPrimary(context),
                )),
            subtitle: Text('Capture notes or textbook pages',
                style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
            onTap: () {
              Navigator.of(context).pop();
              _pickImageAttachment(ImageSource.camera);
            },
          ),
          ListTile(
            leading: Icon(Icons.photo_library_rounded,
                color: AppColors.warning),
            title: Text('Upload Image from Gallery',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.adaptiveTextPrimary(context),
                )),
            subtitle: Text('Attach diagram or screenshot',
                style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
            onTap: () {
              Navigator.of(context).pop();
              _pickImageAttachment(ImageSource.gallery);
            },
          ),
        ],
      ),
    );
  }

  void _showModelPicker(String currentModel) {
    final models = [
      ('auto', 'Auto-Router (Gemini + Claude)', 'Smart routing with failover', Icons.psychology_rounded),
      ('gemini-3.5-flash-lite', 'Gemini 3.5 Flash-Lite', 'Fast everyday study tutor', Icons.bolt_rounded),
      ('gemini-3.8-flash', 'Gemini 3.8 Flash', 'Deep multi-step reasoning', Icons.auto_awesome_rounded),
      ('gemini-3.5-flash', 'Gemini 3.5 Flash', 'Large document context', Icons.flash_on_rounded),
      ('claude-3-7-sonnet-20250219', 'Claude 3.7 Sonnet', 'Math proofs & logic analysis', Icons.calculate_rounded),
      ('claude-3-5-sonnet-20241022', 'Claude 3.5 Sonnet', 'Code & structured quizzes', Icons.terminal_rounded),
      ('claude-3-5-haiku-20241022', 'Claude 3.5 Haiku', 'Rapid definitions & recall', Icons.speed_rounded),
      ('ollama-local', 'Ollama Local Node', 'Local Wi-Fi / LAN inference', Icons.wifi_tethering_rounded),
    ];

    AppBottomSheet.show<void>(
      context: context,
      title: 'Select AI Model',
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.55,
        ),
        child: ListView(
          shrinkWrap: true,
          children: models.map((m) {
            final isSelected = currentModel == m.$1;
            return ListTile(
              leading: Icon(
                m.$4,
                color: isSelected
                    ? AppColors.studyModeAccent
                    : AppColors.adaptiveTextSecondary(context),
              ),
              title: Text(
                m.$2,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: AppColors.adaptiveTextPrimary(context),
                ),
              ),
              subtitle: Text(
                m.$3,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.adaptiveTextSecondary(context),
                ),
              ),
              trailing: isSelected
                  ? const Icon(Icons.check_circle_rounded,
                      color: AppColors.studyModeAccent)
                  : null,
              onTap: () {
                ref.read(chatProvider.notifier).setModel(m.$1);
                Navigator.of(context).pop();
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showRenameDialog(AiConversationItem conv) {
    final textCtrl = TextEditingController(text: conv.title);
    AppModal.show<void>(
      context: context,
      title: 'Rename Conversation',
      content: TextField(
        controller: textCtrl,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Conversation title'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final next = textCtrl.text.trim();
            if (next.isNotEmpty) {
              ref.read(chatProvider.notifier).renameConversation(conv.id, next);
            }
            Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
    );
  }

  Future<void> _exportChatAsStudyNote(ChatState chatState) async {
    if (chatState.messages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No conversation messages to export yet'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    try {
      final result =
          await ChatExportService.exportToStudyNote(chatState: chatState);
      if (result != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Exported to Vault Notes as "${result.title}"'),
            backgroundColor: AppColors.emerald,
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'View Note',
              textColor: Colors.white,
              onPressed: () => context.push('/notes/${result.noteId}'),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error exporting study note: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _tts.stop();
    _speech.stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatProvider);
    final resolvedSubjectName = chatState.activeSubjectLabel;
    final theme = Theme.of(context);
    final modelLabel = switch (chatState.activeModel) {
      'auto' => 'Auto-Router',
      'gemini-3.5-flash-lite' => 'Gemini 3.5 Lite',
      'gemini-3.8-flash' => 'Gemini 3.8 Flash',
      'gemini-3.5-flash' => 'Gemini 3.5 Flash',
      'claude-3-7-sonnet-20250219' => 'Claude 3.7 Sonnet',
      'claude-3-5-sonnet-20241022' => 'Claude 3.5 Sonnet',
      'claude-3-5-haiku-20241022' => 'Claude 3.5 Haiku',
      'ollama-local' => 'Ollama Local',
      _ => chatState.activeModel,
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          context.go('/home');
        }
      },
      child: Scaffold(
      backgroundColor: Colors.transparent,
      drawer: ChatHistoryDrawer(
        onRenamePromptRequired: () {},
        onRenameConversation: _showRenameDialog,
      ),
      appBar: AppTopBar(
        showBottomBorder: false,
        enableBlur: false,
        centerTitle: true,
        leadingWidth: AppBreakpoints.isMobile(context) ? 92 : 52,
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (AppBreakpoints.isMobile(context)) ...[
              const SizedBox(width: 8),
              AppGlassIconButton(
                icon: AppIcons.back,
                size: 36,
                iconSize: 17,
                tooltip: 'Back',
                onPressed: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    context.go('/home');
                  }
                },
              ),
            ],
            const SizedBox(width: 6),
            Builder(
              builder: (ctx) => AppGlassIconButton(
                icon: Icons.menu_rounded,
                size: 36,
                iconSize: 18,
                tooltip: 'Chat History',
                onPressed: () => Scaffold.of(ctx).openDrawer(),
              ),
            ),
          ],
        ),
        titleWidget: GestureDetector(
          onTap: () => _showModelPicker(chatState.activeModel),
          child: AppGlassSurface(
            pill: true,
            variant: AppGlassVariant.elevated,
            useBlur: true,
            blurSigma: 20,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    modelLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 17),
              ],
            ),
          ),
        ),
        actions: [
          AppGlassIconButton(
            icon: Icons.edit_square,
            size: 36,
            iconSize: 17,
            tooltip: 'New Chat',
            onPressed: () {
              HapticFeedback.mediumImpact();
              ref.read(chatProvider.notifier).startNewChat();
            },
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 36,
            height: 36,
            child: PopupMenuButton<String>(
              key: const ValueKey('ai_more_options_button'),
              icon: const Icon(Icons.more_horiz_rounded, size: 21),
              tooltip: 'More Options',
              padding: EdgeInsets.zero,
              onSelected: (value) {
                if (value == 'voice') {
                  VoiceStudyModal.show(
                    context,
                    initialContext: chatState.activeMaterialTitle != null
                        ? 'Material: ${chatState.activeMaterialTitle}'
                        : null,
                    topicOrSubject: resolvedSubjectName,
                  );
                } else if (value == 'export') {
                  _exportChatAsStudyNote(chatState);
                } else if (value == 'all_materials') {
                  final notifier = ref.read(chatProvider.notifier);
                  notifier.clearMaterial();
                  notifier.setSubject(null);
                } else if (value == 'materials') {
                  MaterialAttachmentDialog.show(context);
                } else if (value == 'upload') {
                  ImportSourceDialog.show(context);
                } else if (value == 'ai_settings') {
                  context.push('/ai/settings');
                } else if (value == 'home') {
                  context.go('/home');
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  key: ValueKey('voice_study_mode_button'),
                  value: 'voice',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.headset_mic_outlined, size: 18),
                    title: Text('Voice Study Mode'),
                  ),
                ),
                PopupMenuItem(
                  key: ValueKey('export_chat_button'),
                  value: 'export',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.bookmark_add_outlined, size: 18),
                    title: Text('Export as Study Note'),
                  ),
                ),
                PopupMenuDivider(),
                PopupMenuItem(
                  value: 'all_materials',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.all_inclusive_rounded, size: 18),
                    title: Text('Scope: All Materials'),
                  ),
                ),
                PopupMenuItem(
                  value: 'materials',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.auto_stories_outlined, size: 18),
                    title: Text('Select Specific Materials'),
                  ),
                ),
                PopupMenuItem(
                  value: 'upload',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.upload_file_outlined, size: 18),
                    title: Text('Upload Files'),
                  ),
                ),
                PopupMenuItem(
                  value: 'ai_settings',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.tune_rounded, size: 18),
                    title: Text('AI & Privacy Settings'),
                  ),
                ),
                PopupMenuItem(
                  value: 'home',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.home_outlined, size: 18),
                    title: Text('Back to Home'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Ultra-lightweight borderless mode strip
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  StudyModeBadge(
                    isStrictStudyMode: chatState.isStudyMode,
                    selectedMaterialCount: chatState.selectedSourceCount,
                    subjectName: resolvedSubjectName,
                    onTap: () => MaterialAttachmentDialog.show(context),
                  ),
                  const SizedBox(width: 8),
                  ..._modeChips(chatState.currentMode),
                ],
              ),
            ),
          ),

          // Main Conversation Stream / Airy Minimal Empty State
          Expanded(
            child: chatState.messages.isEmpty
                ? ChatEmptyState(onPromptSelected: _sendQuery)
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(AppSpacing.md),
                        itemCount: chatState.messages.length,
                        itemBuilder: (context, index) {
                          final msg = chatState.messages[index];
                          return StreamingMessageWidget(
                            message: msg,
                            onListen: () => _tts.speak(msg.content),
                            onStop: chatState.isGenerating
                                ? () => ref
                                    .read(chatProvider.notifier)
                                    .stopGeneration()
                                : null,
                            onRetry: () =>
                                ref.read(chatProvider.notifier).retryLast(),
                          );
                        },
                      ),
                    ),
                  ),
          ),

          // Show quick follow-up actions only during active conversations
          if (chatState.messages.isNotEmpty)
            _buildQuickActionsBar(context, chatState, resolvedSubjectName),

          if (_attachedImagePath != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              color: AppColors.adaptiveSurfaceSecondary(context),
              child: Row(
                children: [
                  const Icon(Icons.image_rounded,
                      color: AppColors.primaryLight, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Image attached for reasoning',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 17),
                    onPressed: () => setState(() => _attachedImagePath = null),
                  ),
                ],
              ),
            ),

          ChatComposer(
            controller: _controller,
            isListening: _isListening,
            onAttachmentPressed: _showAttachmentOptions,
            onVoicePressed: _toggleListening,
            onSend: _sendQuery,
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildQuickActionsBar(
    BuildContext context,
    ChatState chatState,
    String? resolvedSubjectName,
  ) {
    final topic = chatState.activeMaterialTitle ??
        resolvedSubjectName ??
        'Study Review';
    final selectedIds = chatState.activeMaterialIds.isNotEmpty
        ? chatState.activeMaterialIds
        : (chatState.activeMaterialId != null
            ? [chatState.activeMaterialId!]
            : <String>[]);

    final actions = <(String, IconData, VoidCallback)>[
      (
        'Explain simply',
        Icons.lightbulb_outline_rounded,
        () {
          ref.read(chatProvider.notifier).setMode('explain');
          _sendQuery(
            'Explain the core concepts from my selected study materials simply with clear examples.',
          );
        },
      ),
      (
        'Explain step by step',
        Icons.format_list_numbered_rounded,
        () {
          ref.read(chatProvider.notifier).setMode('explain');
          _sendQuery(
            'Walk through the key concepts in my selected study materials step by step.',
          );
        },
      ),
      (
        'Summarize',
        Icons.summarize_outlined,
        () {
          ref.read(chatProvider.notifier).setMode('summarize');
          _sendQuery(
            'Summarize my selected study materials clearly with key definitions, formulas, and takeaways.',
          );
        },
      ),
      (
        'Generate Quiz',
        Icons.quiz_outlined,
        () {
          context.push(
            '/study/quiz/${Uri.encodeComponent(topic)}',
            extra: {
              if (chatState.activeMaterialId != null)
                'materialId': chatState.activeMaterialId,
              if (selectedIds.isNotEmpty) 'materialIds': selectedIds,
              if (chatState.activeSubject != null)
                'subjectId': chatState.activeSubject,
            },
          );
        },
      ),
      (
        'Generate Flashcards',
        Icons.style_outlined,
        () {
          context.push(
            '/study/flashcards/${Uri.encodeComponent(topic)}',
            extra: {
              if (chatState.activeMaterialId != null)
                'materialId': chatState.activeMaterialId,
              if (selectedIds.isNotEmpty) 'materialIds': selectedIds,
              if (chatState.activeSubject != null)
                'subjectId': chatState.activeSubject,
            },
          );
        },
      ),
      (
        'Create Notes',
        Icons.edit_note_rounded,
        () {
          ref.read(chatProvider.notifier).setMode('summarize');
          _sendQuery(
            'Create structured revision study notes in Markdown with headings, definitions, and bullet takeaways.',
          );
        },
      ),
      (
        'Compare Documents',
        Icons.compare_arrows_rounded,
        () {
          if (selectedIds.length < 2) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Select 2 or more documents to compare.'),
                duration: Duration(seconds: 2),
              ),
            );
            MaterialAttachmentDialog.show(context);
            return;
          }
          ref.read(chatProvider.notifier).setMode('ask');
          _sendQuery(
            'Compare the selected study documents: highlight key similarities, differences, and unique details with source citations.',
          );
        },
      ),
    ];

    return Container(
      height: 40,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border(
          top: BorderSide(
            color: AppColors.adaptiveSeparator(context).withValues(alpha: 0.45),
            width: 0.5,
          ),
        ),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: actions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final item = actions[index];
          return ActionChip(
            avatar: Icon(
              item.$2,
              size: 14,
              color: AppColors.adaptivePrimary(context),
            ),
            label: Text(
              item.$1,
              style: AppTypography.caption.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.adaptiveTextPrimary(context),
              ),
            ),
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            backgroundColor: AppColors.adaptiveSurface(context),
            side: BorderSide(color: AppColors.adaptiveBorder(context)),
            shape: const StadiumBorder(),
            onPressed: chatState.isGenerating ? null : item.$3,
          );
        },
      ),
    );
  }

  List<Widget> _modeChips(String currentMode) {
    final modes = [
      ('ask', 'Ask Q&A'),
      ('tutor', 'Socratic Tutor'),
      ('explain', 'Explain Simply'),
      ('summarize', 'Summarize'),
      ('quiz', 'Practice Quiz'),
    ];

    final accent = PersonalizationScope.of(context).accent;
    final adaptiveAccent = accent.adaptive(context);
    final isDark = AppColors.isDark(context);
    return modes.map((m) {
      final isSelected = currentMode == m.$1;
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            ref.read(chatProvider.notifier).setMode(m.$1);
          },
          child: AnimatedContainer(
            duration: AppAnimations.fast,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: isSelected
                  ? accent.primary.withValues(alpha: isDark ? 0.22 : 0.14)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: isSelected
                    ? adaptiveAccent.withValues(alpha: 0.55)
                    : AppColors.adaptiveBorder(context).withValues(alpha: 0.55),
                width: 0.75,
              ),
            ),
            child: Text(
              m.$2,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected
                    ? adaptiveAccent
                    : AppColors.adaptiveTextSecondary(context),
              ),
            ),
          ),
        ),
      );
    }).toList();
  }
}
