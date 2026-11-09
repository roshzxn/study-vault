import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/citation_builder.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/providers/ai_providers.dart';
import 'package:study_vault/features/ai/presentation/providers/chat_provider.dart';
import 'dart:convert';

/// Professional AI Message Bubble.
/// Implements rich academic rendering, grounding citations, and action-oriented footers.
class StreamingMessageWidget extends ConsumerWidget {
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

  Future<void> _saveAsNote(BuildContext context) async {
    final titleMatch = RegExp(r'^#+\s+(.+)$', multiLine: true).firstMatch(message.content);
    final title = titleMatch?.group(1)?.trim() ??
        'AI Study Insight (${DateTime.now().month}/${DateTime.now().day})';

    try {
      final db = await LocalDbService.instance.database;
      final now = DateTime.now().toIso8601String();
      await db.insert('notes', {
        'id': 'note_ai_${DateTime.now().millisecondsSinceEpoch}',
        'user_id': 'guest',
        'title': title,
        'content': message.content,
        'created_at': now,
        'updated_at': now,
        'sync_status': 'synced'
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

  Future<void> _createFlashcards(BuildContext context, WidgetRef ref) async {
    final titleMatch = RegExp(r'^#+\s+(.+)$', multiLine: true).firstMatch(message.content);
    final topic = titleMatch?.group(1)?.trim() ??
        (message.sources?.isNotEmpty == true ? message.sources!.first.fileName : 'AI Study Topic');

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
        context: message.content,
      );

      if (cards.isNotEmpty) {
        final now = DateTime.now().toIso8601String();
        final dbCards = cards.asMap().entries.map((entry) {
          return {
            'id': 'card_${DateTime.now().millisecondsSinceEpoch}_${entry.key}',
            'user_id': 'guest',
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
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not generate flashcards from this response')),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error creating flashcards: $e')),
        );
      }
    }
  }

  Future<void> _generateStudyPlan(BuildContext context, WidgetRef ref) async {
    final titleMatch = RegExp(r'^#+\s+(.+)$', multiLine: true).firstMatch(message.content);
    final topic = titleMatch?.group(1)?.trim() ??
        (message.sources?.isNotEmpty == true ? message.sources!.first.fileName : 'AI Study Topic');

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Designing your personalized study plan...'),
        duration: Duration(seconds: 1),
      ),
    );

    try {
      final llm = ref.read(llmServiceProvider);
      final planItems = await llm.generateExamMilestones(
        subject: topic,
        topics: [topic],
        days: 7, // Default to 1 week
        studyTime: '2 hours',
        difficulty: 'medium',
      );

      if (planItems.isNotEmpty) {
        final planId = 'plan_${DateTime.now().millisecondsSinceEpoch}';
        await LocalDbService.instance.saveStudyPlan(
          id: planId,
          userId: 'guest',
          title: 'Study Plan for $topic',
          planData: jsonEncode(planItems),
        );

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Study plan for "$topic" generated!'),
              backgroundColor: AppColors.primary,
              behavior: SnackBarBehavior.floating,
              action: SnackBarAction(
                label: 'View Plan',
                textColor: Colors.white,
                onPressed: () {
                  context.push('/study/plans/$planId');
                },
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error generating study plan: $e')),
        );
      }
    }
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
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.image_outlined, color: Colors.white70, size: 48),
                            const SizedBox(height: 12),
                            Text(
                              path.split(Platform.pathSeparator).last,
                              style: const TextStyle(color: Colors.white70, fontSize: 13),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 24),
                tooltip: 'Close preview',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                ),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isUser = message.isUser;
    final isPartial = message.isPartial;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (isUser) {
      final hasImage = message.imagePath != null && message.imagePath!.isNotEmpty;
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.8,
          ),
          margin: const EdgeInsets.only(bottom: AppSpacing.md, right: 12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.aiBubbleUser,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(4),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasImage) ...[
                GestureDetector(
                  key: const ValueKey('chat_image_thumbnail'),
                  onTap: () => _openImageLightbox(context, message.imagePath!),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      constraints: const BoxConstraints(
                        maxHeight: 180,
                        maxWidth: 240,
                      ),
                      color: Colors.black26,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (File(message.imagePath!).existsSync())
                            Image.file(
                              File(message.imagePath!),
                              fit: BoxFit.cover,
                              width: double.infinity,
                            )
                          else
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.image, size: 20, color: Colors.white),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      message.imagePath!.split(Platform.pathSeparator).last,
                                      style: const TextStyle(color: Colors.white, fontSize: 12),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Positioned(
                            bottom: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Icon(Icons.zoom_in, color: Colors.white, size: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (message.content.isNotEmpty) const SizedBox(height: 8),
              ],
              if (message.content.isNotEmpty)
                Text(
                  message.content,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    height: 1.45,
                    fontWeight: FontWeight.w400,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    // Assistant Message Layout (The "Hub" design)
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            margin: const EdgeInsets.only(top: 2, right: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border, width: 1.0),
            ),
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 16,
              color: AppColors.primaryLight,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The Message Bubble
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.aiBubbleBot,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(18),
                      topRight: Radius.circular(18),
                      bottomLeft: Radius.circular(18),
                      bottomRight: Radius.circular(4),
                    ),
                    border: Border.all(color: AppColors.borderSubtle, width: 1.0),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (message.content.isEmpty && isPartial)
                        _buildGeneratingPlaceholder(theme, isDark)
                      else
                        _buildMarkdownContent(context, message.content, isStreaming: isPartial),

                      // Stop Generating button
                      if (isPartial && onStop != null) ...[
                        const SizedBox(height: 8),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            backgroundColor: AppColors.destructiveSubtle,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.stop_circle_outlined, size: 14, color: AppColors.destructive),
                          label: const Text(
                            'Stop generating',
                            style: TextStyle(fontSize: 12, color: AppColors.destructive, fontWeight: FontWeight.bold),
                          ),
                          onPressed: onStop,
                        ),
                      ],
                    ],
                  ),
                ),

                // Grounding Sources (Placed below bubble for better readability)
                if (message.sources != null && message.sources!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _buildSourcesSection(context, message.sources!),
                ],

                // Action Footer
                if (!isPartial) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.start,
                    children: [
                      _buildActionButton(
                        icon: Icons.volume_up_outlined,
                        label: 'Listen',
                        color: AppColors.textSecondary,
                        onPressed: onListen,
                      ),
                      _buildActionButton(
                        icon: Icons.copy_outlined,
                        label: 'Copy',
                        color: AppColors.textSecondary,
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: message.content));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Copied to clipboard'), duration: Duration(seconds: 1)),
                          );
                        },
                      ),
                      _buildActionButton(
                        icon: Icons.bookmark_add_outlined,
                        label: 'Save Note',
                        color: AppColors.emerald,
                        onPressed: () => _saveAsNote(context),
                      ),
                      _buildActionButton(
                        icon: Icons.style_outlined,
                        label: 'Flashcards',
                        color: AppColors.amber,
                        onPressed: () => _createFlashcards(context, ref),
                      ),
                      _buildActionButton(
                        icon: Icons.calendar_month_outlined,
                        label: 'Study Plan',
                        color: AppColors.primary,
                        onPressed: () => _generateStudyPlan(context, ref),
                      ),
                      _buildActionButton(
                        icon: Icons.quiz_outlined,
                        label: 'Quiz',
                        color: AppColors.cyan,
                        onPressed: () {
                          final titleMatch = RegExp(r'^#+\s+(.+)$', multiLine: true).firstMatch(message.content);
                          final topic = titleMatch?.group(1)?.trim() ??
                              (message.sources?.isNotEmpty == true ? message.sources!.first.fileName : 'AI Study Topic');
                          context.push('/study/quiz/${Uri.encodeComponent(topic)}');
                        },
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback? onPressed,
  }) {
    if (onPressed == null) return const SizedBox.shrink();
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGeneratingPlaceholder(ThemeData theme, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: SizedBox(
        height: 24,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            return TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: Duration(milliseconds: 600 + (index * 200)),
              curve: Curves.easeInOut,
              builder: (context, value, child) {
                return Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(
                      alpha: 0.3 + (value * 0.7),
                    ),
                    shape: BoxShape.circle,
                  ),
                );
              },
              onEnd: () {}, 
            );
          }),
        ),
      ),
    );
  }

  Widget _buildMarkdownContent(BuildContext context, String content, {bool isStreaming = false}) {
    // Pre-process content to turn [1], [2] into clickable markdown links [1](citation:1)
    String processedContent = content;
    if (message.sources != null && message.sources!.isNotEmpty) {
      for (var i = 0; i < message.sources!.length; i++) {
        final pattern = ' \\[\\${i + 1}\\]';
        processedContent = processedContent.replaceAll(pattern, ' [${i + 1}](citation:${i + 1})');
      }
    }

    final displayContent = isStreaming ? '$processedContent ▎' : processedContent;
    return MarkdownBody(
      data: displayContent,
      selectable: true,
      onTapLink: (text, url, opensApp) {
        if (url != null && url.startsWith('citation:')) {
          final index = int.tryParse(url.replaceFirst('citation:', ''));
          if (index != null && index > 0 && index <= (message.sources?.length ?? 0)) {
            final source = message.sources![index - 1];
            if (onOpenSource != null) {
              onOpenSource!(source);
            } else {
              _showSourceDetail(context, source);
            }
          }
          
        }
        
      },
      styleSheet: MarkdownStyleSheet(
        p: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 14.5,
          height: 1.55,
        ),
        h1: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.bold,
          height: 1.3,
        ),
        h2: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.bold,
          height: 1.3,
        ),
        h3: const TextStyle(
          color: AppColors.primaryLight,
          fontSize: 14.5,
          fontWeight: FontWeight.bold,
        ),
        strong: const TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
        em: const TextStyle(
          color: AppColors.textSecondary,
          fontStyle: FontStyle.italic,
        ),
        tableBorder: TableBorder.all(
          color: AppColors.cardBorder,
          width: 1,
        ),
        tableHead: const TextStyle(
          fontWeight: FontWeight.bold,
          color: AppColors.primaryLight,
        ),
        code: const TextStyle(
          backgroundColor: AppColors.surfaceVariant,
          color: AppColors.cyan,
          fontFamily: 'monospace',
          fontSize: 13,
        ),
        codeblockDecoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.cardBorder),
        ),
        blockquote: const TextStyle(
          color: AppColors.textSecondary,
          fontStyle: FontStyle.italic,
        ),
        blockquoteDecoration: const BoxDecoration(
          border: Border(left: BorderSide(color: AppColors.primary, width: 3)),
        ),
      ),
    );
  }

  Widget _buildSourcesSection(BuildContext context, List<AiSource> sources) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.source_outlined, size: 14, color: AppColors.primaryLight),
            const SizedBox(width: 6),
            Text(
              'Grounded Sources (${sources.length})',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: sources.map((source) {
            final label = CitationBuilder.formatCitationChip(source);
            return ActionChip(
              avatar: const Icon(Icons.description_outlined, size: 12, color: AppColors.primaryLight),
              label: Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryLight,
                ),
              ),
              backgroundColor: AppColors.primary.withValues(alpha: 0.08),
              side: BorderSide(color: AppColors.primary.withValues(alpha: 0.25)),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              onPressed: () {
                if (onOpenSource != null) {
                  onOpenSource!(source);
                } else {
                  _showSourceDetail(context, source);
                }
              },
            );
          }).toList(),
        ),
      ],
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
