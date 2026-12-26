import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:study_vault/core/design/widgets/full_content_viewer_sheet.dart';
import '../../features/dashboard/presentation/providers/dashboard_provider.dart';
import '../../features/vault/presentation/providers/vault_provider.dart';
import 'presentation/providers/notes_provider.dart';
import '../../core/services/text_to_speech_service.dart';
import '../../core/providers/database_providers.dart';
import '../ai/presentation/providers/chat_provider.dart';
import 'package:study_vault/core/design/design_system.dart';

class NoteViewerScreen extends ConsumerStatefulWidget {
  final String id;
  const NoteViewerScreen({super.key, required this.id});

  @override
  ConsumerState<NoteViewerScreen> createState() => _NoteViewerScreenState();
}

class _NoteViewerScreenState extends ConsumerState<NoteViewerScreen> {
  final TextToSpeechService _tts = TextToSpeechService();
  bool _isPlaying = false;
  bool _showRaw = false;

  Future<void> _openLink(String? href) async {
    if (href == null || href.trim().isEmpty) return;
    final uri = Uri.tryParse(href.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _toggleTTS(String text) async {
    if (_isPlaying) {
      await _tts.stop();
      if (mounted) setState(() => _isPlaying = false);
    } else {
      if (mounted) setState(() => _isPlaying = true);
      await _tts.speak(text);
      if (mounted) setState(() => _isPlaying = false);
    }
  }

  void _showEditSheet(BuildContext context, Map<String, dynamic> note) {
    final titleCtrl = TextEditingController(text: note['title'] ?? '');
    final contentCtrl = TextEditingController(text: note['content'] ?? '');
    bool isSaving = false;

    AppBottomSheet.show<void>(
      context: context,
      isScrollable: true,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: StatefulBuilder(
        builder: (ctx, setSheetState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Edit Note',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.adaptiveTextPrimary(ctx),
                    ),
                  ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: isSaving
                            ? null
                            : () async {
                                final newTitle = titleCtrl.text.trim();
                                final newContent = contentCtrl.text.trim();
                                if (newTitle.isEmpty && newContent.isEmpty) return;

                                setSheetState(() => isSaving = true);
                                try {
                                  await ref.read(noteRepositoryProvider).updateNote(
                                        widget.id,
                                        title: newTitle.isEmpty ? 'Untitled Note' : newTitle,
                                        content: newContent,
                                      );
                                  ref.invalidate(noteDetailsProvider(widget.id));
                                  ref.invalidate(allNotesProvider);
                                  ref.invalidate(vaultProvider);
                                  ref.invalidate(dashboardProvider);

                                  if (ctx.mounted) {
                                    Navigator.pop(ctx);
                                  }
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Note updated successfully!')),
                                    );
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Failed to update note: $e')),
                                    );
                                  }
                                } finally {
                                  if (ctx.mounted) {
                                    setSheetState(() => isSaving = false);
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        child: isSaving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Save'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Note Title',
                  border: OutlineInputBorder(),
                ),
                style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.adaptiveTextPrimary(ctx)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: contentCtrl,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'Content (Markdown)',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                style: TextStyle(fontSize: 14, height: 1.5, color: AppColors.adaptiveTextPrimary(ctx)),
              ),
            ],
          ),
        ),
    ).whenComplete(() {
      titleCtrl.dispose();
      contentCtrl.dispose();
    });
  }

  Future<void> _confirmDelete(BuildContext context, String title) async {
    final ok = await AppModal.confirmCupertino(
      context: context,
      title: 'Delete Note?',
      message: 'Are you sure you want to delete "$title"?',
      confirmText: 'Delete',
      isDestructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(noteRepositoryProvider).deleteNote(widget.id);
      if (context.mounted) {
        ref.invalidate(allNotesProvider);
        ref.invalidate(vaultProvider);
        ref.invalidate(dashboardProvider);
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/home');
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Something went wrong: $e'),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => _confirmDelete(context, title),
            ),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final noteAsync = ref.watch(noteDetailsProvider(widget.id));

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppTopBar(
        title: 'Study Note',
        leading: Center(
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: AppGlassIconButton(
              icon: AppIcons.back,
              size: 36,
              iconSize: 18,
              tooltip: 'Back',
              onPressed: () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/library');
                }
              },
            ),
          ),
        ),
        actions: [
          noteAsync.when(
            data: (note) => Row(
              children: [
                IconButton(
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                  icon: Icon(_isPlaying ? Icons.stop_circle : Icons.volume_up_outlined, size: 20),
                  tooltip: _isPlaying ? 'Stop Audio' : 'Read Aloud',
                  onPressed: () => _toggleTTS('${note['title']}. ${note['content']}'),
                ),
                IconButton(
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  tooltip: 'Edit Note',
                  onPressed: () => _showEditSheet(context, note),
                ),
                IconButton(
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.copy_outlined, size: 20),
                  tooltip: 'Copy Note',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: '${note['title']}\n\n${note['content']}'));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Note copied to clipboard!')),
                    );
                  },
                ),
                IconButton(
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
                  tooltip: 'Delete Note',
                  onPressed: () => _confirmDelete(context, note['title'] ?? 'Note'),
                ),
                const SizedBox(width: 4),
              ],
            ),
            loading: () => const SizedBox.shrink(),
            error: (e, _) => const SizedBox.shrink(),
          ),

        ],
      ),
      body: noteAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text("Error: $err")),
        data: (note) {
          final content = note['content'] ?? '';
          final title = note['title'] ?? 'Untitled Note';
          final isDark = AppColors.isDark(context);
          final textPrimary = AppColors.adaptiveTextPrimary(context);
          final textSecondary = AppColors.adaptiveTextSecondary(context);
          final border = AppColors.adaptiveBorder(context);
          final codeSurface =
              isDark ? AppColors.surfaceVariant : AppColors.codeBlockLight;
          final headingAccent = Theme.of(context).colorScheme.secondary;
          final subHeadingAccent =
              isDark ? AppColors.cyan : AppColors.primaryDark;
          final words = FullContentViewerSheet.countWords(content);

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: textPrimary),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text('Study Note', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: headingAccent)),
                          ),
                          const SizedBox(width: 10),
                          Icon(Icons.access_time, size: 14, color: textSecondary),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              "Updated: ${note['updated_at']?.toString().split('T')[0] ?? 'Recently'} • $words words",
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: textSecondary, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          ChoiceChip(
                            label: const Text('Formatted'),
                            selected: !_showRaw,
                            onSelected: (_) => setState(() => _showRaw = false),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Plain'),
                            selected: _showRaw,
                            onSelected: (_) => setState(() => _showRaw = true),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Divider(color: border),
                      const SizedBox(height: 14),
                      _showRaw
                          ? SelectableText(
                              content,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 13.5,
                                height: 1.6,
                                color: textPrimary,
                              ),
                            )
                          : MarkdownBody(
                              data: MathMarkdownPreprocessor.format(content),
                              selectable: true,
                              syntaxHighlighter: StudyVaultSyntaxHighlighter(context),
                              onTapLink: (_, href, _) => _openLink(href),
                              styleSheet: MarkdownStyleSheet(
                                p: TextStyle(fontSize: 15, height: 1.65, color: textPrimary),
                                h1: TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: textPrimary),
                                h2: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: headingAccent),
                                h3: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: subHeadingAccent),
                                strong: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
                                a: TextStyle(color: headingAccent, decoration: TextDecoration.underline),
                                listBullet: TextStyle(color: headingAccent, fontWeight: FontWeight.bold),
                                tableBorder: TableBorder.all(color: border),
                                tableHead: TextStyle(fontWeight: FontWeight.bold, color: headingAccent),
                                tableCellsPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                code: TextStyle(backgroundColor: codeSurface, color: subHeadingAccent, fontFamily: 'monospace'),
                                codeblockDecoration: BoxDecoration(
                                  color: codeSurface,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: border),
                                ),
                                blockquote: TextStyle(color: textSecondary, fontStyle: FontStyle.italic),
                                blockquoteDecoration: BoxDecoration(
                                  color: headingAccent.withValues(alpha: 0.08),
                                  border: Border(left: BorderSide(color: headingAccent, width: 3)),
                                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
                                ),
                              ),
                            ),
                    ],
                  ),
                ),
              ),

              // AI Actions Footer Bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.adaptiveSurfaceElevated(context),
                  border: Border(top: BorderSide(color: border)),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _aiActionButton(
                        context,
                        icon: Icons.auto_awesome,
                        label: 'Ask AI',
                        onTap: () {
                          ref.read(chatProvider.notifier).sendMessage('Explain the key concepts in this note: $title');
                          context.push('/ai');
                        },
                      ),
                      _aiActionButton(
                        context,
                        icon: Icons.summarize_outlined,
                        label: 'Summarize',
                        onTap: () {
                          ref.read(chatProvider.notifier).setMode('summarize');
                          ref.read(chatProvider.notifier).sendMessage('Summarize this note for exam revision: $title\n$content');
                          context.push('/ai');
                        },
                      ),
                      _aiActionButton(
                        context,
                        icon: Icons.quiz_outlined,
                        label: 'Take Quiz',
                        onTap: () => context.push('/study/quiz/${Uri.encodeComponent(title)}'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
      ),
    );
  }

  Widget _aiActionButton(BuildContext context, {required IconData icon, required String label, required VoidCallback onTap}) {
    final isDark = AppColors.isDark(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isDark ? AppColors.primaryLight : AppColors.primary),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.adaptiveTextPrimary(context))),
          ],
        ),
      ),
    );
  }
}

