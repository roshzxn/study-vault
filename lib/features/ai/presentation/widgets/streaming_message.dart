import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/core/providers/ai_providers.dart';
import 'package:study_vault/features/ai/presentation/providers/chat_provider.dart';
import 'package:study_vault/features/ai/presentation/widgets/ai_quick_setup_sheet.dart';
import 'package:study_vault/features/ai/presentation/widgets/material_attachment_dialog.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';

/// Clean ChatGPT-style message bubble supporting live streaming tokens,
/// Markdown + syntax code blocks + mathematical equation formatting,
/// inline expandable source citations, edit-and-resend, regenerate, and feedback.
class StreamingMessageWidget extends ConsumerStatefulWidget {
  final ChatMessage message;
  final VoidCallback? onListen;
  final VoidCallback? onStop;
  final VoidCallback? onRetry;
  final void Function(AiSource source)? onOpenSource;

  const StreamingMessageWidget({
    super.key,
    required this.message,
    this.onListen,
    this.onStop,
    this.onRetry,
    this.onOpenSource,
  });

  @override
  ConsumerState<StreamingMessageWidget> createState() =>
      _StreamingMessageWidgetState();
}

class _StreamingMessageWidgetState extends ConsumerState<StreamingMessageWidget> {
  AiSource? _expandedSource;

  String _resolveUserId() {
    try {
      final authUser = ref.read(authRepositoryProvider).getCurrentUser();
      if (authUser != null && authUser.id.isNotEmpty) return authUser.id;
    } catch (_) {}
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) return user.id;
    } catch (_) {}
    return 'guest';
  }

  Future<void> _saveAsNote(BuildContext context) async {
    final titleMatch =
        RegExp(r'^#+\s+(.+)$', multiLine: true).firstMatch(widget.message.content);
    final title = titleMatch?.group(1)?.trim() ??
        'AI Study Insight (${DateTime.now().month}/${DateTime.now().day})';
    final userId = _resolveUserId();

    try {
      final db = await LocalDbService.instance.database;
      final now = DateTime.now().toIso8601String();
      await db.insert('notes', {
        'id': 'note_ai_${DateTime.now().millisecondsSinceEpoch}',
        'user_id': userId,
        'title': title,
        'content': widget.message.content,
        'created_at': now,
        'updated_at': now,
        'sync_status': userId == 'guest' ? 'pending' : 'synced',
      });

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved "$title" to Vault Notes'),
            backgroundColor: AppColors.emerald,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving note: $e')),
        );
      }
    }
  }

  Future<void> _createFlashcards(BuildContext context) async {
    final titleMatch =
        RegExp(r'^#+\s+(.+)$', multiLine: true).firstMatch(widget.message.content);
    final topic = titleMatch?.group(1)?.trim() ??
        (widget.message.sources?.isNotEmpty == true
            ? widget.message.sources!.first.fileName
            : 'AI Study Topic');

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Generating flashcards from response...'),
        duration: Duration(seconds: 1),
      ),
    );

    try {
      final llm = ref.read(llmServiceProvider);
      final cards = await llm.generateFlashcardDeck(
        topic: topic,
        context: widget.message.content,
      );

      if (cards.isNotEmpty) {
        final now = DateTime.now().toIso8601String();
        final userId = _resolveUserId();
        final dbCards = cards.asMap().entries.map((entry) {
          return {
            'id': 'card_${DateTime.now().millisecondsSinceEpoch}_${entry.key}',
            'user_id': userId,
            'topic': topic,
            'front': entry.value['front'] ?? '',
            'back': entry.value['back'] ?? '',
            'mastery_level': 0,
            'created_at': now,
            'last_reviewed': null,
          };
        }).toList();

        await LocalDbService.instance.saveFlashcards(dbCards);

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Created ${cards.length} flashcards for "$topic"'),
              backgroundColor: AppColors.emerald,
              behavior: SnackBarBehavior.floating,
              action: SnackBarAction(
                label: 'Study Now',
                textColor: Colors.white,
                onPressed: () {
                  context.push('/study/flashcards/${Uri.encodeComponent(topic)}');
                },
              ),
            ),
          );
        }
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not generate flashcards from this response'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error creating flashcards: $e')),
        );
      }
    }
  }

  void _showEditMessageDialog(BuildContext context) {
    final editCtrl = TextEditingController(text: widget.message.content);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Prompt'),
        content: TextField(
          controller: editCtrl,
          minLines: 2,
          maxLines: 6,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Update your question...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final next = editCtrl.text.trim();
              Navigator.of(ctx).pop();
              if (next.isNotEmpty) {
                ref
                    .read(chatProvider.notifier)
                    .editAndResendMessage(widget.message.id, next);
              }
            },
            child: const Text('Save & Send'),
          ),
        ],
      ),
    );
  }

  void _openImageLightbox(BuildContext context, String path) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: InteractiveViewer(
                panEnabled: true,
                minScale: 0.5,
                maxScale: 4.0,
                child: File(path).existsSync()
                    ? Image.file(File(path), fit: BoxFit.contain)
                    : Container(
                        padding: const EdgeInsets.all(32),
                        color: Colors.black54,
                        child: Text(
                          path.split(Platform.pathSeparator).last,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                tooltip: 'Close preview',
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final msg = widget.message;
    final isDark = AppColors.isDark(context);

    if (msg.isUser) {
      return _buildUserBubble(context, msg, isDark);
    }

    return _buildAssistantMessage(context, msg, isDark);
  }

  Widget _buildUserBubble(BuildContext context, ChatMessage msg, bool isDark) {
    final hasImage = msg.imagePath != null && msg.imagePath!.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 15),
            color: AppColors.adaptiveTextMuted(context),
            tooltip: 'Edit message',
            constraints: const BoxConstraints(),
            padding: const EdgeInsets.only(right: 6, bottom: 6),
            onPressed: () => _showEditMessageDialog(context),
          ),
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.78,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.chatUserBubbleDark
                    : AppColors.chatUserBubbleLight,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(4),
                ),
                border: Border.all(color: AppColors.adaptiveBorder(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasImage) ...[
                    GestureDetector(
                      key: const ValueKey('chat_image_thumbnail'),
                      onTap: () => _openImageLightbox(context, msg.imagePath!),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          constraints: const BoxConstraints(
                            maxHeight: 160,
                            maxWidth: 220,
                          ),
                          child: File(msg.imagePath!).existsSync()
                              ? Image.file(
                                  File(msg.imagePath!),
                                  fit: BoxFit.cover,
                                )
                              : Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Text(
                                    msg.imagePath!
                                        .split(Platform.pathSeparator)
                                        .last,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                        ),
                      ),
                    ),
                    if (msg.content.isNotEmpty) const SizedBox(height: 8),
                  ],
                  if (msg.content.isNotEmpty)
                    SelectableText(
                      msg.content,
                      style: TextStyle(
                        color: AppColors.adaptiveTextPrimary(context),
                        fontSize: 14.5,
                        height: 1.45,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAssistantMessage(
    BuildContext context,
    ChatMessage msg,
    bool isDark,
  ) {
    final isPartial = msg.isPartial;
    final isAbstained = msg.isAbstention;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            margin: const EdgeInsets.only(top: 2, right: 12),
            decoration: BoxDecoration(
              color: isAbstained
                  ? AppColors.warningSubtle
                  : AppColors.studyModeSubtle,
              shape: BoxShape.circle,
              border: Border.all(
                color: isAbstained
                    ? AppColors.warning.withValues(alpha: 0.4)
                    : AppColors.studyModeAccent.withValues(alpha: 0.4),
              ),
            ),
            child: Icon(
              isAbstained
                  ? Icons.search_off_rounded
                  : Icons.auto_awesome_rounded,
              size: 14,
              color: isAbstained
                  ? AppColors.warning
                  : AppColors.studyModeAccent,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (msg.content.isEmpty && isPartial)
                  _buildGeneratingPlaceholder()
                else if (isAbstained && !isPartial)
                  _buildAbstentionCard(context, msg.content)
                else
                  _buildMarkdownContent(
                    context,
                    msg.content,
                    isStreaming: isPartial,
                  ),

                if (!isPartial &&
                    (msg.content.contains('Configure AI Provider') ||
                        msg.content.contains('NO_PROVIDER_CONFIGURED'))) ...[
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => AiQuickSetupSheet.show(context),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 15, color: Colors.white),
                    label: const Text(
                      'Configure AI Provider',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],

                if (isPartial && widget.onStop != null) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: AppColors.destructiveSubtle,
                    ),
                    icon: const Icon(
                      Icons.stop_circle_outlined,
                      size: 14,
                      color: AppColors.destructive,
                    ),
                    label: const Text(
                      'Stop generating',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.destructive,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: widget.onStop,
                  ),
                ],

                // Expandable Verifiable Source Citations
                if (msg.sources != null && msg.sources!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildCitationsBlock(context, msg.sources!),
                ],

                // Action Bar
                if (!isPartial) ...[
                  const SizedBox(height: 8),
                  _buildActionBar(context, msg),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAbstentionCard(BuildContext context, String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warningSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.warning.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: AppColors.warning,
              ),
              const SizedBox(width: 6),
              Text(
                'Not Found in Selected Study Materials',
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            text,
            style: AppTypography.body.copyWith(
              color: AppColors.adaptiveTextPrimary(context),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () => MaterialAttachmentDialog.show(context),
                icon: const Icon(Icons.attach_file_rounded, size: 15),
                label: const Text('Select Other Material',
                    style: TextStyle(fontSize: 12)),
              ),
              TextButton.icon(
                onPressed: () => context.push('/library'),
                icon: const Icon(Icons.upload_file_rounded, size: 15),
                label: const Text('Upload Material',
                    style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGeneratingPlaceholder() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: AppColors.studyModeAccent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'Searching your study materials...',
            style: AppTypography.caption.copyWith(
              color: AppColors.adaptiveTextSecondary(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMarkdownContent(
    BuildContext context,
    String content, {
    bool isStreaming = false,
  }) {
    final formatted = MathMarkdownPreprocessor.format(content);
    final displayContent = isStreaming ? '$formatted ▎' : formatted;
    final textColor = AppColors.adaptiveTextPrimary(context);
    final secondaryColor = AppColors.adaptiveTextSecondary(context);

    return MarkdownBody(
      data: displayContent,
      selectable: true,
      syntaxHighlighter: StudyVaultSyntaxHighlighter(context),
      styleSheet: MarkdownStyleSheet(
        p: TextStyle(color: textColor, fontSize: 14.5, height: 1.55),
        h1: TextStyle(
          color: textColor,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          height: 1.35,
        ),
        h2: TextStyle(
          color: textColor,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          height: 1.35,
        ),
        h3: TextStyle(
          color: AppColors.primaryLight,
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
        ),
        strong: TextStyle(color: textColor, fontWeight: FontWeight.w700),
        em: TextStyle(color: secondaryColor, fontStyle: FontStyle.italic),
        tableBorder: TableBorder.all(
          color: AppColors.adaptiveBorder(context),
          width: 1,
        ),
        tableHead: const TextStyle(
          fontWeight: FontWeight.w700,
          color: AppColors.primaryLight,
        ),
        code: TextStyle(
          backgroundColor: AppColors.adaptiveSurfaceElevated(context),
          color: AppColors.studyModeAccent,
          fontFamily: 'monospace',
          fontSize: 13,
        ),
        codeblockPadding: const EdgeInsets.all(12),
        codeblockDecoration: BoxDecoration(
          color: AppColors.isDark(context)
              ? AppColors.codeBlockDark
              : AppColors.codeBlockLight,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.adaptiveBorder(context)),
        ),
        blockquote: TextStyle(
          color: secondaryColor,
          fontStyle: FontStyle.italic,
        ),
        blockquoteDecoration: const BoxDecoration(
          border: Border(
            left: BorderSide(color: AppColors.studyModeAccent, width: 3),
          ),
        ),
      ),
    );
  }

  Widget _buildCitationsBlock(BuildContext context, List<AiSource> sources) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Grounded Sources (${sources.length})',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.adaptiveTextMuted(context),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: sources.map((source) {
            final isSelected = _expandedSource?.chunkId == source.chunkId &&
                _expandedSource?.pageNumber == source.pageNumber;
            return CitationChip(
              source: source,
              isSelected: isSelected,
              onTap: () {
                if (widget.onOpenSource != null) {
                  widget.onOpenSource!(source);
                } else {
                  setState(() {
                    _expandedSource = isSelected ? null : source;
                  });
                }
              },
            );
          }).toList(),
        ),
        if (_expandedSource != null) ...[
          const SizedBox(height: 8),
          CitationEvidenceCard(
            source: _expandedSource!,
            onClose: () => setState(() => _expandedSource = null),
            onQuizMaterial: () {
              final s = _expandedSource!;
              context.push(
                '/study/quiz/${Uri.encodeComponent(s.fileName)}',
                extra: {
                  if (s.fileId.isNotEmpty) 'materialId': s.fileId,
                },
              );
            },
            onOpenViewer: () {
              final s = _expandedSource!;
              final targetId =
                  s.fileId.isNotEmpty && s.fileId != 'local_id' ? s.fileId : '';
              if (targetId.isEmpty) return;
              final firstWords = (s.snippet ?? '')
                  .trim()
                  .split(RegExp(r'\s+'))
                  .take(4)
                  .join(' ');
              final queryPart = firstWords.isNotEmpty
                  ? '&query=${Uri.encodeComponent(firstWords)}'
                  : '';
              context.push('/files/$targetId?page=${s.pageNumber}$queryPart');
            },
          ),
        ],
      ],
    );
  }

  Widget _buildActionBar(BuildContext context, ChatMessage msg) {
    final muted = AppColors.adaptiveTextMuted(context);
    final isErrorOrMissingConfig = msg.content.contains('⚠️') ||
        msg.content.contains('Configure AI Provider') ||
        msg.content.contains('NO_PROVIDER_CONFIGURED');
    final suppressStudyActions = msg.isAbstention || isErrorOrMissingConfig;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 2,
      runSpacing: 2,
      children: [
        IconButton(
          icon: const Icon(Icons.copy_outlined, size: 15),
          color: muted,
          tooltip: 'Copy response',
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          padding: EdgeInsets.zero,
          onPressed: () {
            Clipboard.setData(ClipboardData(text: msg.content));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Copied response to clipboard'),
                duration: Duration(seconds: 1),
              ),
            );
          },
        ),
        IconButton(
          icon: const Icon(Icons.refresh_rounded, size: 16),
          color: muted,
          tooltip: 'Regenerate response',
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          padding: EdgeInsets.zero,
          onPressed: () {
            ref.read(chatProvider.notifier).regenerateResponse(msg.id);
          },
        ),
        if (!suppressStudyActions && widget.onListen != null)
          IconButton(
            icon: const Icon(Icons.volume_up_outlined, size: 16),
            color: muted,
            tooltip: 'Read aloud',
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
            onPressed: widget.onListen,
          ),
        if (!suppressStudyActions) ...[
          IconButton(
            icon: Icon(
              msg.feedback == 1
                  ? Icons.thumb_up_rounded
                  : Icons.thumb_up_outlined,
              size: 15,
            ),
            color: msg.feedback == 1 ? AppColors.studyModeAccent : muted,
            tooltip: 'Helpful',
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
            onPressed: () =>
                ref.read(chatProvider.notifier).setMessageFeedback(msg.id, 1),
          ),
          IconButton(
            icon: Icon(
              msg.feedback == -1
                  ? Icons.thumb_down_rounded
                  : Icons.thumb_down_outlined,
              size: 15,
            ),
            color: msg.feedback == -1 ? AppColors.destructive : muted,
            tooltip: 'Not helpful',
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
            onPressed: () =>
                ref.read(chatProvider.notifier).setMessageFeedback(msg.id, -1),
          ),
          IconButton(
            icon: const Icon(Icons.bookmark_add_outlined, size: 15),
            color: muted,
            tooltip: 'Save as Note',
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
            onPressed: () => _saveAsNote(context),
          ),
          IconButton(
            icon: const Icon(Icons.style_outlined, size: 15),
            color: muted,
            tooltip: 'Create Flashcards',
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
            onPressed: () => _createFlashcards(context),
          ),
          IconButton(
            icon: const Icon(Icons.quiz_outlined, size: 15),
            color: muted,
            tooltip: 'Practice Quiz',
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
            onPressed: () {
              final titleMatch =
                  RegExp(r'^#+\s+(.+)$', multiLine: true).firstMatch(msg.content);
              final topic = titleMatch?.group(1)?.trim() ??
                  (msg.sources?.isNotEmpty == true
                      ? msg.sources!.first.fileName
                      : 'AI Study Topic');
              context.push(
                '/study/quiz/${Uri.encodeComponent(topic)}',
                extra: {
                  if (msg.sources?.isNotEmpty == true)
                    'materialIds': msg.sources!
                        .map((s) => s.fileId)
                        .where((id) => id.isNotEmpty)
                        .toList(),
                },
              );
            },
          ),
        ],
        if (isErrorOrMissingConfig && widget.onRetry != null)
          TextButton(
            onPressed: widget.onRetry,
            child: const Text('Retry', style: TextStyle(fontSize: 12)),
          ),
      ],
    );
  }
}
