import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../tokens/tokens.dart';
import 'code_block_builder.dart';

/// Reusable, theme-aware full-screen reader sheet for notes, shared text,
/// links, and local `.txt` / `.md` / `.csv` files.
///
/// Features:
/// - Formatted Markdown (`flutter_markdown_plus` + syntax highlighting + math)
/// - Selectable text + clickable HTTP/HTTPS links
/// - Instant **Formatted / Plain** toggle
/// - Word count & estimated reading time
/// - One-tap Copy All & Share actions
class FullContentViewerSheet extends StatefulWidget {
  final String title;
  final String? content;
  final String? filePath;
  final String? typeLabel;
  final String? sourceLabel;

  const FullContentViewerSheet({
    super.key,
    required this.title,
    this.content,
    this.filePath,
    this.typeLabel,
    this.sourceLabel,
  });

  static Future<void> show(
    BuildContext context, {
    required String title,
    String? content,
    String? filePath,
    String? typeLabel,
    String? sourceLabel,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FullContentViewerSheet(
        title: title,
        content: content,
        filePath: filePath,
        typeLabel: typeLabel,
        sourceLabel: sourceLabel,
      ),
    );
  }

  /// Counts words cleanly across whitespace-separated tokens.
  static int countWords(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }

  /// Human-readable reading time assuming ~200 words/min.
  static String readingTimeLabel(int words) {
    if (words == 0) return 'Empty';
    final minutes = (words / 200).ceil();
    return '~$minutes min read';
  }

  /// Checks whether a filename or MIME type represents readable text content.
  static bool isReadableTextFile({String? fileName, String? mimeType}) {
    final name = (fileName ?? '').toLowerCase();
    final mime = (mimeType ?? '').toLowerCase();
    const exts = ['.txt', '.md', '.markdown', '.csv', '.log', '.json', '.xml'];
    if (exts.any(name.endsWith)) return true;
    return mime.startsWith('text/') || mime.contains('markdown');
  }

  @override
  State<FullContentViewerSheet> createState() => _FullContentViewerSheetState();
}

class _FullContentViewerSheetState extends State<FullContentViewerSheet> {
  String _resolvedText = '';
  bool _isLoading = false;
  bool _showRaw = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    final inline = widget.content?.trim() ?? '';
    if (inline.isNotEmpty) {
      _resolvedText = widget.content!;
    } else if (widget.filePath != null && widget.filePath!.trim().isNotEmpty) {
      _loadFromFile(widget.filePath!);
    }
  }

  Future<void> _loadFromFile(String path) async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final file = File(path);
      if (!await file.exists()) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _loadError = 'File is no longer available at this path.';
          });
        }
        return;
      }
      final bytes = await file.length();
      // Guard memory for very large raw text files.
      if (bytes > 2 * 1024 * 1024) {
        final raf = await file.open();
        final chunk = await raf.read(2 * 1024 * 1024);
        await raf.close();
        if (mounted) {
          setState(() {
            _resolvedText =
                '${String.fromCharCodes(chunk)}\n\n... (preview truncated at 2 MB)';
            _isLoading = false;
          });
        }
        return;
      }
      final text = await file.readAsString();
      if (mounted) {
        setState(() {
          _resolvedText = text;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError = 'Unable to read text content: $e';
        });
      }
    }
  }

  Future<void> _openLink(String? href) async {
    if (href == null || href.trim().isEmpty) return;
    final uri = Uri.tryParse(href.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final accent = Theme.of(context).colorScheme.secondary;
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final border = AppColors.adaptiveBorder(context);
    final surface = AppColors.adaptiveSurface(context);
    final codeSurface = isDark ? AppColors.surfaceVariant : AppColors.codeBlockLight;

    final words = FullContentViewerSheet.countWords(_resolvedText);
    final readTime = FullContentViewerSheet.readingTimeLabel(words);

    return Container(
      height: MediaQuery.of(context).size.height * 0.90,
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 10, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title.copyWith(
                          color: textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (widget.typeLabel != null && widget.typeLabel!.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                widget.typeLabel!,
                                style: AppTypography.caption.copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          if (widget.sourceLabel != null && widget.sourceLabel!.isNotEmpty)
                            Text(
                              widget.sourceLabel!,
                              style: AppTypography.caption.copyWith(color: textSecondary),
                            ),
                          if (!_isLoading && _loadError == null)
                            Text(
                              '$words words • $readTime',
                              style: AppTypography.caption.copyWith(color: textSecondary),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),

          // Controls bar (Formatted / Plain + Copy + Share)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 14, 10),
            child: Row(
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
                const Spacer(),
                IconButton(
                  tooltip: 'Copy All',
                  icon: const Icon(Icons.copy_rounded, size: 19),
                  onPressed: _resolvedText.trim().isEmpty
                      ? null
                      : () {
                          Clipboard.setData(ClipboardData(text: _resolvedText));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Copied full content to clipboard')),
                          );
                        },
                ),
                IconButton(
                  tooltip: 'Share',
                  icon: const Icon(Icons.share_outlined, size: 19),
                  onPressed: _resolvedText.trim().isEmpty
                      ? null
                      : () => SharePlus.instance.share(
                            ShareParams(
                              text: _resolvedText,
                              subject: widget.title,
                            ),
                          ),
                ),
              ],
            ),
          ),
          Divider(color: border, height: 1),

          // Scrollable content body
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _loadError != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _loadError!,
                            textAlign: TextAlign.center,
                            style: AppTypography.body.copyWith(color: textSecondary),
                          ),
                        ),
                      )
                    : _resolvedText.trim().isEmpty
                        ? Center(
                            child: Text(
                              'No text content available.',
                              style: AppTypography.body.copyWith(color: textSecondary),
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                            child: _showRaw
                                ? SelectableText(
                                    _resolvedText,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 13.5,
                                      height: 1.6,
                                      color: textPrimary,
                                    ),
                                  )
                                : MarkdownBody(
                                    data: MathMarkdownPreprocessor.format(_resolvedText),
                                    selectable: true,
                                    syntaxHighlighter: StudyVaultSyntaxHighlighter(context),
                                    onTapLink: (_, href, _) => _openLink(href),
                                    styleSheet: MarkdownStyleSheet(
                                      p: TextStyle(fontSize: 15, height: 1.65, color: textPrimary),
                                      h1: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: textPrimary, height: 1.4),
                                      h2: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: accent, height: 1.4),
                                      h3: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: textPrimary, height: 1.35),
                                      strong: TextStyle(color: textPrimary, fontWeight: FontWeight.w700),
                                      a: TextStyle(color: accent, decoration: TextDecoration.underline),
                                      listBullet: TextStyle(color: accent, fontWeight: FontWeight.bold),
                                      tableBorder: TableBorder.all(color: border),
                                      tableHead: TextStyle(fontWeight: FontWeight.bold, color: accent),
                                      tableCellsPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      code: TextStyle(
                                        backgroundColor: codeSurface,
                                        color: accent,
                                        fontFamily: 'monospace',
                                        fontSize: 13,
                                      ),
                                      codeblockDecoration: BoxDecoration(
                                        color: codeSurface,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: border),
                                      ),
                                      blockquote: TextStyle(color: textSecondary, fontStyle: FontStyle.italic),
                                      blockquoteDecoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.08),
                                        border: Border(left: BorderSide(color: accent, width: 3)),
                                        borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
                                      ),
                                    ),
                                  ),
                          ),
          ),
        ],
      ),
    );
  }
}
