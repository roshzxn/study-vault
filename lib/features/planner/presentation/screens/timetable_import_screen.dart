import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import '../providers/planner_providers.dart';
import 'timetable_review_screen.dart';

/// Imports weekly timetables from PDF, gallery/camera image, document file, or pasted text.
class TimetableImportScreen extends ConsumerStatefulWidget {
  const TimetableImportScreen({super.key});

  @override
  ConsumerState<TimetableImportScreen> createState() =>
      _TimetableImportScreenState();
}

class _TimetableImportScreenState extends ConsumerState<TimetableImportScreen> {
  final TextEditingController _pasteCtrl = TextEditingController();
  bool _isProcessing = false;
  String? _statusMessage;

  @override
  void dispose() {
    _pasteCtrl.dispose();
    super.dispose();
  }

  ({String userId, String? wsId, String? periodId}) _contextIds() {
    final userId = ref.read(authControllerProvider).userId ?? 'guest';
    final wsState = ref.read(academicWorkspaceProvider);
    final period = wsState.selectedPeriod ?? wsState.currentPeriod;
    return (
      userId: userId,
      wsId: wsState.activeWorkspace?.id,
      periodId: period?.id,
    );
  }

  Future<void> _openReview(dynamic result) async {
    if (!mounted) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TimetableReviewScreen(importResult: result),
      ),
    );
    if (saved == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _pickPdf() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      final path = picked?.files.single.path;
      if (path == null) return;
      setState(() {
        _isProcessing = true;
        _statusMessage = 'Extracting PDF timetable text...';
      });
      final ids = _contextIds();
      final result = await ref.read(timetableImportServiceProvider).extractFromPdf(
            filePath: path,
            userId: ids.userId,
            workspaceId: ids.wsId,
            academicPeriodId: ids.periodId,
          );
      await _openReview(result);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to import PDF: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _statusMessage = null;
        });
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final image = await ImagePicker().pickImage(source: source, imageQuality: 90);
      if (image == null) return;
      setState(() {
        _isProcessing = true;
        _statusMessage = 'Running OCR & AI schedule extraction...';
      });
      final ids = _contextIds();
      final result = await ref.read(timetableImportServiceProvider).extractFromImage(
            imagePath: image.path,
            userId: ids.userId,
            workspaceId: ids.wsId,
            academicPeriodId: ids.periodId,
          );
      await _openReview(result);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to read image: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _statusMessage = null;
        });
      }
    }
  }

  Future<void> _pickDocument() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['txt', 'csv', 'md'],
      );
      final path = picked?.files.single.path;
      if (path == null) return;
      setState(() {
        _isProcessing = true;
        _statusMessage = 'Parsing document timetable...';
      });
      final ids = _contextIds();
      final result =
          await ref.read(timetableImportServiceProvider).extractFromDocumentOrText(
                filePath: path,
                userId: ids.userId,
                workspaceId: ids.wsId,
                academicPeriodId: ids.periodId,
              );
      await _openReview(result);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to read document: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _statusMessage = null;
        });
      }
    }
  }

  Future<void> _parsePastedText() async {
    final text = _pasteCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _isProcessing = true;
      _statusMessage = 'Analyzing schedule text...';
    });
    try {
      final ids = _contextIds();
      final result =
          await ref.read(timetableImportServiceProvider).extractFromDocumentOrText(
                rawText: text,
                userId: ids.userId,
                workspaceId: ids.wsId,
                academicPeriodId: ids.periodId,
              );
      await _openReview(result);
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _statusMessage = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const AppTopBar(title: 'Import Timetable'),
      body: _isProcessing
          ? AppLoadingState(
              message: _statusMessage ?? 'Extracting classes...',
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppDimensions.contentMaxWidth),
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    Text(
                      'AI & OCR Timetable Extractor',
                      style: AppTypography.title.copyWith(color: textPrimary, fontSize: 18),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Import from a college PDF, timetable photo, CSV/document, or pasted text. You will review and edit every class before saving.',
                      style: AppTypography.bodySmall.copyWith(color: textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    _ImportSourceCard(
                      icon: Icons.picture_as_pdf_outlined,
                      color: AppColors.filePdf,
                      title: 'Import from PDF',
                      subtitle: 'Extract weekly periods directly from your syllabus or semester PDF',
                      onTap: _pickPdf,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _ImportSourceCard(
                      icon: Icons.photo_library_outlined,
                      color: AppColors.info,
                      title: 'Import from Photo / Image',
                      subtitle: 'Run OCR + Vision AI over a screenshot or gallery photo',
                      onTap: () => _pickImage(ImageSource.gallery),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _ImportSourceCard(
                      icon: Icons.camera_alt_outlined,
                      color: AppColors.success,
                      title: 'Capture Printed Timetable',
                      subtitle: 'Take a photo of a paper schedule or notice board',
                      onTap: () => _pickImage(ImageSource.camera),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _ImportSourceCard(
                      icon: Icons.description_outlined,
                      color: AppColors.amber,
                      title: 'Import from Document (CSV / TXT / MD)',
                      subtitle: 'Read structured timetable exports and extract all slots',
                      onTap: _pickDocument,
                    ),

                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'OR PASTE SCHEDULE TEXT',
                      style: AppTypography.sectionHeader.copyWith(color: textSecondary),
                    ),
                    const SizedBox(height: 8),
                    AppCard.standard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _pasteCtrl,
                            maxLines: 5,
                            decoration: const InputDecoration(
                              hintText:
                                  'Example:\nMon 09:00-10:00 Operating Systems | Room CS201 | Dr. Rao\nMon 10:15-11:15 Database Lab | Lab 3\nTue 09:30-10:30 Linear Algebra | Room 105',
                              border: InputBorder.none,
                            ),
                          ),
                          const SizedBox(height: 12),
                          AppButton.primary(
                            text: 'Extract & Review Classes',
                            onPressed: _parsePastedText,
                          ),
                        ],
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

class _ImportSourceCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ImportSourceCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppCard.interactive(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.title.copyWith(color: textPrimary, fontSize: 15)),
                const SizedBox(height: 2),
                Text(subtitle, style: AppTypography.caption.copyWith(color: textSecondary)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}
