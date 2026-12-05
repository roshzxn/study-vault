import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:go_router/go_router.dart';
import '../../features/dashboard/presentation/providers/dashboard_provider.dart';
import '../../features/vault/presentation/providers/vault_provider.dart';
import 'presentation/providers/notes_provider.dart';
import 'package:study_vault/core/design/tokens/app_colors.dart';
import '../../core/services/text_to_speech_service.dart';
import '../../core/providers/database_providers.dart';
import '../ai/presentation/providers/chat_provider.dart';

class NoteViewerScreen extends ConsumerStatefulWidget {
  final String id;
  const NoteViewerScreen({super.key, required this.id});

  @override
  ConsumerState<NoteViewerScreen> createState() => _NoteViewerScreenState();
}

class _NoteViewerScreenState extends ConsumerState<NoteViewerScreen> {
  final TextToSpeechService _tts = TextToSpeechService();
  bool _isPlaying = false;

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

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.adaptiveSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            top: 16,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 20,
          ),
          child: Column(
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
                        onPressed: () => Navigator.pop(sheetCtx),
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

                                  if (sheetCtx.mounted) {
                                    Navigator.pop(sheetCtx);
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
                                  if (sheetCtx.mounted) {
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
      ),
    ).whenComplete(() {
      titleCtrl.dispose();
      contentCtrl.dispose();
    });
  }

  void _confirmDelete(BuildContext context, String title) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.adaptiveSurfaceElevated(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Note?'),
        content: Text('Are you sure you want to delete "$title"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.pop(ctx);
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
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final noteAsync = ref.watch(noteDetailsProvider(widget.id));

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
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
        title: const Text("Study Note"),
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
          final headingAccent = isDark ? AppColors.primaryLight : AppColors.primary;
          final subHeadingAccent =
              isDark ? AppColors.cyan : AppColors.primaryDark;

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
                          Text(
                            "Updated: ${note['updated_at']?.toString().split('T')[0] ?? 'Recently'}",
                            style: TextStyle(color: textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Divider(color: border),
                      const SizedBox(height: 16),
                      MarkdownBody(
                        data: content,
                        styleSheet: MarkdownStyleSheet(
                          p: TextStyle(fontSize: 15, height: 1.6, color: textPrimary),
                          h1: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textPrimary),
                          h2: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: headingAccent),
                          h3: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: subHeadingAccent),
                          strong: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
                          tableBorder: TableBorder.all(color: border),
                          tableHead: TextStyle(fontWeight: FontWeight.bold, color: headingAccent),
                          code: TextStyle(backgroundColor: codeSurface, color: subHeadingAccent),
                          codeblockDecoration: BoxDecoration(
                            color: codeSurface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: border),
                          ),
                          blockquote: TextStyle(color: textSecondary, fontStyle: FontStyle.italic),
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

