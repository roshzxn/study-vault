import "package:study_vault/core/ai/ai_models.dart";
import "dart:io";
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/services/speech_service.dart';
import 'package:study_vault/core/services/text_to_speech_service.dart';
import 'package:study_vault/features/ai/data/repositories/ai_conversation_repository.dart';
import 'package:study_vault/features/ai/data/services/chat_export_service.dart';
import 'package:study_vault/features/ai/presentation/providers/chat_provider.dart';
import 'package:study_vault/features/ai/presentation/widgets/material_attachment_dialog.dart';
import 'package:study_vault/features/ai/presentation/widgets/streaming_message.dart';

/// Professional AI Intelligence Hub.
/// Implements rich grounding, contextual actions, and a high-fidelity chat interface.
class AIScreen extends ConsumerStatefulWidget {
  final String? initialSubject;
  final String? initialMaterialId;
  final String? initialMaterialTitle;
  final String? initialMode;
  final String? initialQuery;

  const AIScreen({
    super.key,
    this.initialSubject,
    this.initialMaterialId,
    this.initialMaterialTitle,
    this.initialMode,
    this.initialQuery,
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

  @override
  void initState() {
    super.initState();
    _speech.init();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.initialSubject != null || widget.initialMaterialId != null) {
        ref.read(chatProvider.notifier).setContext(
              subject: widget.initialSubject,
              materialId: widget.initialMaterialId,
              materialTitle: widget.initialMaterialTitle,
            );
      }
      if (widget.initialMode != null) {
        ref.read(chatProvider.notifier).setMode(widget.initialMode!);
      }
      if (widget.initialQuery != null && widget.initialQuery!.trim().isNotEmpty) {
        _sendQuery(widget.initialQuery!.trim());
      }
    });
  }

  void _sendQuery(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return;
    HapticFeedback.lightImpact();
    ref.read(chatProvider.notifier).sendMessage(clean, imagePath: _attachedImagePath);
    _controller.clear();
    setState(() => _attachedImagePath = null);
    _scrollToBottom();
  }

  void _toggleListening() async {
    if (_isListening) {
      _speech.stopListening();
      setState(() => _isListening = false);
    } else {
      final available = await _speech.init();
      if (available) {
        setState(() => _isListening = true);
        _speech.startListening((recognized) {
          setState(() {
            _controller.text = recognized;
          });
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Speech recognition not available on this device')),
          );
        }
      }
    }
  }

  Future<void> _pickImageAttachment(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final image = await picker.pickImage(source: source);
      if (image != null) {
        setState(() {
          _attachedImagePath = image.path;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Image attached for multimodal AI reasoning'),
              duration: Duration(seconds: 2),
            ),
          );
        }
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1E1E24) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.auto_stories_rounded, color: theme.colorScheme.primary),
                ),
                title: const Text('Attach Material from Vault', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Select a PDF, document, or lecture note to ground AI answers'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  MaterialAttachmentDialog.show(context);
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.teal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.camera_alt_rounded, color: Colors.teal),
                ),
                title: const Text('Take Photo / Scan Note', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Capture whiteboard or book page with camera'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImageAttachment(ImageSource.camera);
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.photo_library_rounded, color: Colors.orange),
                ),
                title: const Text('Upload Image from Gallery', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Attach diagram or screenshot for multimodal analysis'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImageAttachment(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showModelPicker(String currentModel) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final models = [
      {
        'id': 'auto',
        'title': 'Auto-Router (Gemini + Claude)',
        'desc': 'Smart task routing with automatic failover across Gemini, Claude, and open models.',
        'icon': Icons.psychology_rounded,
        'badge': 'Recommended',
      },
      {
        'id': 'gemini-3.5-flash-lite',
        'title': 'Gemini 3.5 Flash-Lite',
        'desc': 'Fast, lightweight & responsive. Ideal for everyday questions and lecture notes.',
        'icon': Icons.bolt_rounded,
        'badge': 'Verified Fast',
      },
      {
        'id': 'gemini-3.8-flash',
        'title': 'Gemini 3.8 Flash',
        'desc': 'Latest flagship reasoning model with built-in thought chains.',
        'icon': Icons.auto_awesome_rounded,
        'badge': 'Deep Thinking',
      },
      {
        'id': 'gemini-3.5-flash',
        'title': 'Gemini 3.5 Flash',
        'desc': 'High throughput multimodal study companion for complex documents.',
        'icon': Icons.flash_on_rounded,
        'badge': 'High Throughput',
      },
      {
        'id': 'claude-3-7-sonnet-20250219',
        'title': 'Claude 3.7 Sonnet',
        'desc': 'Anthropic flagship with thinking budget for university math proofs & advanced logic.',
        'icon': Icons.calculate_rounded,
        'badge': 'Hybrid Reasoning',
      },
      {
        'id': 'claude-3-5-sonnet-20241022',
        'title': 'Claude 3.5 Sonnet',
        'desc': 'Gold-standard code generation and zero-error quiz & flashcard extraction.',
        'icon': Icons.terminal_rounded,
        'badge': 'Code & Quizzes',
      },
      {
        'id': 'claude-3-5-haiku-20241022',
        'title': 'Claude 3.5 Haiku',
        'desc': 'High-speed micro-tutor for rapid definitions and active recall drills.',
        'icon': Icons.speed_rounded,
        'badge': 'High Speed',
      },
      {
        'id': 'gemma-2-2b-it',
        'title': 'Gemma 2 (2B)',
        'desc': 'Google lightweight on-device open model. Fast offline definitions, notes, and study cards.',
        'icon': Icons.memory_rounded,
        'badge': 'Mobile Edge (1.4 GB)',
      },
      {
        'id': 'llama-3.2-3b-instruct',
        'title': 'Llama 3.2 (3B)',
        'desc': 'Meta compact open model with excellent multilingual tutoring and exam reasoning on mobile.',
        'icon': Icons.memory_rounded,
        'badge': 'Mobile Edge (2.1 GB)',
      },
      {
        'id': 'llama-3.2-1b-instruct',
        'title': 'Llama 3.2 (1B)',
        'desc': 'Ultra-compact edge model optimized for low-end mobile hardware, instant quiz drills, and zero lag.',
        'icon': Icons.bolt_outlined,
        'badge': 'Ultra-Lite (750 MB)',
      },
      {
        'id': 'qwen-2.5-1.5b-instruct',
        'title': 'Qwen 2.5 (1.5B)',
        'desc': 'State-of-the-art small open model for coding syntax, math problem solving, and structured JSON.',
        'icon': Icons.code_rounded,
        'badge': 'Math & Code (1.1 GB)',
      },
      {
        'id': 'deepseek-r1-distill-qwen-1.5b',
        'title': 'DeepSeek-R1 (1.5B)',
        'desc': 'Distilled open reasoning model with step-by-step thinking traces designed for mobile processors.',
        'icon': Icons.psychology_outlined,
        'badge': 'Reasoning CoT (1.2 GB)',
      },
      {
        'id': 'ollama-local',
        'title': 'Ollama Local Network Node',
        'desc': 'Connect mobile app over Wi-Fi to your PC running Ollama with 0 mobile battery drain.',
        'icon': Icons.wifi_tethering_rounded,
        'badge': 'PC Wi-Fi Link',
      },
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E1E24) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.85,
        expand: false,
        builder: (context, scrollController) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: ListView(
              controller: scrollController,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Select AI Model',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text('Gemini & Claude', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF8B5CF6))),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                ...models.map((m) {
                  final isSelected = currentModel == m['id'];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? theme.colorScheme.primary
                            : (isDark ? Colors.white12 : Colors.black12),
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Material(
                      color: isSelected
                          ? theme.colorScheme.primary.withValues(alpha: 0.08)
                          : (isDark ? const Color(0xFF282830) : const Color(0xFFF9FAFB)),
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isSelected
                              ? theme.colorScheme.primary
                              : (isDark ? Colors.white10 : Colors.black12),
                          foregroundColor: isSelected ? Colors.white : theme.colorScheme.primary,
                          child: Icon(m['icon'] as IconData, size: 20),
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                m['title'] as String,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: isSelected ? theme.colorScheme.primary : null,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                m['badge'] as String,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Text(m['desc'] as String, style: const TextStyle(fontSize: 12)),
                        trailing: isSelected
                            ? Icon(Icons.check_circle_rounded, color: theme.colorScheme.primary)
                            : null,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref.read(chatProvider.notifier).setModel(m['id'] as String);
                          Navigator.of(ctx).pop();
                        },
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showRenameDialog(AiConversationItem conv) {
    final textCtrl = TextEditingController(text: conv.title);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Conversation'),
        content: TextField(
          controller: textCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Enter conversation title',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final newTitle = textCtrl.text.trim();
              if (newTitle.isNotEmpty) {
                ref.read(chatProvider.notifier).renameConversation(conv.id, newTitle);
              }
              Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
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
      final result = await ChatExportService.exportToStudyNote(chatState: chatState);
      if (result != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Exported study guide to Vault Notes as "${result.title}"'),
            backgroundColor: AppColors.emerald,
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'View Note',
              textColor: Colors.white,
              onPressed: () {
                context.push('/notes/${result.noteId}');
              },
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

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
                onPressed: () => context.pop(),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => _showModelPicker(chatState.activeModel),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.psychology_rounded, size: 16, color: AppColors.primaryLight),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            chatState.activeModel,
                            style: AppTypography.caption.copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: AppColors.textSecondary),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.more_vert_rounded, color: AppColors.textPrimary),
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    backgroundColor: AppColors.surface,
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                    builder: (ctx) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            leading: const Icon(Icons.edit_outlined, color: AppColors.textSecondary),
                            title: const Text('Rename Conversation', style: TextStyle(color: AppColors.textPrimary)),
                            onTap: () {
                              Navigator.pop(ctx);
                              if (chatState.conversationId != null) {
                                final conv = chatState.conversations
                                    .where((c) => c.id == chatState.conversationId)
                                    .firstOrNull;
                                if (conv != null) {
                                  _showRenameDialog(conv);
                                } else {
                                  _showRenameDialog(AiConversationItem(
                                    id: chatState.conversationId!,
                                    userId: 'guest',
                                    title: 'Current Conversation',
                                    mode: 'study',
                                    createdAt: DateTime.now(),
                                    updatedAt: DateTime.now(),
                                  ));
                                }
                              }
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.download_outlined, color: AppColors.textSecondary),
                            title: const Text('Export as Study Note', style: TextStyle(color: AppColors.textPrimary)),
                            onTap: () {
                              Navigator.pop(ctx);
                              _exportChatAsStudyNote(chatState);
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.delete_outline, color: AppColors.destructive),
                            title: const Text('Delete Conversation', style: TextStyle(color: AppColors.destructive)),
                            onTap: () {
                              Navigator.pop(ctx);
                              if (chatState.conversationId != null) {
                                ref.read(chatProvider.notifier).deleteConversation(chatState.conversationId!);
                                context.pop();
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Grounding Bar (Active Context)
            if (chatState.activeMaterialId != null || chatState.activeSubject != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
                color: AppColors.surfaceVariant,
                child: Row(
                  children: [
                    const Icon(Icons.folder_shared_outlined, size: 16, color: AppColors.primaryLight),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        chatState.activeSubject ?? (chatState.activeMaterialId != null ? 'Material Grounding Active' : 'General Study Mode'),
                        style: AppTypography.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 16, color: AppColors.textSecondary),
                      onPressed: () => ref.read(chatProvider.notifier).clearMaterial(),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),

            // Chat Messages
            Expanded(
              child: chatState.messages.isEmpty
                  ? _buildEmptyChatState()
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: chatState.messages.length,
                      itemBuilder: (context, index) {
                        final message = chatState.messages[index];
                        return StreamingMessageWidget(
                          message: message,
                          onListen: () => _tts.speak(message.content),
                          onStop: () => ref.read(chatProvider.notifier).stopGeneration(),
                          onRetry: () => ref.read(chatProvider.notifier).retryLast(),
                          onOpenSource: (source) => _showSourceDetail(context, source),
                        );
                      },
                    ),
            ),

            // Input Area
            _buildInputSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyChatState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.auto_awesome_rounded, size: 64, color: AppColors.primarySubtle),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Your AI Study Partner',
              style: AppTypography.headline.copyWith(color: AppColors.textPrimary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Ask anything about your courses, let me summarize your notes, or generate a practice quiz for your next exam.',
              style: AppTypography.body.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xl),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _buildQuickPrompt('Summarize my last lecture'),
                _buildQuickPrompt('Create a 5-question quiz'),
                _buildQuickPrompt('Explain this concept simply'),
                _buildQuickPrompt('Plan my study week'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickPrompt(String text) {
    return ActionChip(
      label: Text(text, style: AppTypography.caption.copyWith(color: AppColors.textSecondary)),
      backgroundColor: AppColors.surface,
      side: const BorderSide(color: AppColors.border),
      onPressed: () => _sendQuery(text),
    );
  }

  Widget _buildInputSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Attached Image Preview
          if (_attachedImagePath != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      children: [
                        SizedBox(
                          width: 60,
                          height: 60,
                          child: Image.file(File(_attachedImagePath!), fit: BoxFit.cover),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: () => setState(() => _attachedImagePath = null),
                            child: Container(
                              color: Colors.black54,
                              child: const Icon(Icons.close, size: 14, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),

          // The Input Bar
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline_rounded, color: AppColors.textSecondary),
                      onPressed: _showAttachmentOptions,
                    ),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        style: AppTypography.body.copyWith(color: AppColors.textPrimary),
                        decoration: const InputDecoration(
                          hintText: 'Ask your AI tutor...',
                          hintStyle: TextStyle(color: AppColors.textMuted),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                        onSubmitted: _sendQuery,
                      ),
                    ),
                    if (_isListening)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryLight),
                        ),
                      ),
                    IconButton(
                      icon: Icon(
                        _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                        color: _isListening ? AppColors.destructive : AppColors.textSecondary,
                      ),
                      onPressed: _toggleListening,
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => _sendQuery(_controller.text),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 20),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showSourceDetail(BuildContext context, AiSource source) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.menu_book_rounded, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      source.fileName,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Page ${source.pageNumber} • Grounding Confidence: ${(source.similarity * 100).toStringAsFixed(0)}%',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              if (source.snippet != null && source.snippet!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Text(
                    source.snippet!,
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.menu_book_rounded, size: 18),
                  label: Text('Open Page ${source.pageNumber} in PDF Reader'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    final targetId = source.fileId.isNotEmpty && source.fileId != 'local_id'
                        ? source.fileId
                        : 'sample';
                    final firstWords = (source.snippet ?? '')
                        .trim()
                        .split(RegExp(r'\s+'))
                        .take(4)
                        .join(' ');
                    final queryPart = firstWords.isNotEmpty
                        ? '&query=${Uri.encodeComponent(firstWords)}'
                        : '';
                    context.push('/files/$targetId?page=${source.pageNumber}$queryPart');
                  },
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.cyan,
                    side: const BorderSide(color: AppColors.cyan),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.quiz_outlined, size: 18),
                  label: const Text('Quiz Me on this Document'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    context.push('/study/quiz/${Uri.encodeComponent(source.fileName)}');
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
