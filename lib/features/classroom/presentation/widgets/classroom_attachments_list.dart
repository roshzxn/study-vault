import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/config/google_classroom_config.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/classroom/domain/models/classroom_attachment.dart';
import 'package:study_vault/features/classroom/presentation/providers/google_classroom_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Displays Google Classroom / Drive attachments with:
/// - **Open**: launches the Drive / YouTube / Web / Form URL externally.
/// - **Save Offline** (for Drive files): incrementally authorizes `drive.readonly`,
///   downloads the file (exporting Docs/Slides/Sheets to PDF) into Vault, and
///   triggers AI indexing. Switches to **Open in Vault** once cached locally.
class ClassroomAttachmentsList extends ConsumerStatefulWidget {
  final List<ClassroomAttachment> attachments;
  final String classroomId;
  final String? itemId;
  final String? announcementId;
  final String? subjectId;

  const ClassroomAttachmentsList({
    super.key,
    required this.attachments,
    required this.classroomId,
    this.itemId,
    this.announcementId,
    this.subjectId,
  });

  @override
  ConsumerState<ClassroomAttachmentsList> createState() =>
      _ClassroomAttachmentsListState();
}

class _ClassroomAttachmentsListState
    extends ConsumerState<ClassroomAttachmentsList> {
  final Set<String> _offlineReadyMaterialIds = {};

  @override
  void initState() {
    super.initState();
    _checkLocalDownloads();
  }

  @override
  void didUpdateWidget(covariant ClassroomAttachmentsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attachments != widget.attachments) {
      _checkLocalDownloads();
    }
  }

  Future<void> _checkLocalDownloads() async {
    final ids = widget.attachments
        .map((a) => a.localMaterialId)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toList();
    if (ids.isEmpty) return;

    try {
      final db = await LocalDbService.instance.database;
      final placeholders = List.filled(ids.length, '?').join(',');
      final rows = await db.query(
        'materials',
        columns: ['id', 'file_path'],
        where: 'id IN ($placeholders)',
        whereArgs: ids,
      );
      final ready = <String>{};
      for (final row in rows) {
        final path = row['file_path'] as String?;
        if (path != null && path.isNotEmpty) {
          ready.add(row['id'] as String);
        }
      }
      if (!mounted) return;
      setState(() {
        _offlineReadyMaterialIds
          ..clear()
          ..addAll(ready);
      });
    } catch (_) {}
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open attachment link.')),
      );
    }
  }

  IconData _iconForKind(ClassroomAttachmentKind kind) => switch (kind) {
        ClassroomAttachmentKind.driveFile => Icons.insert_drive_file_outlined,
        ClassroomAttachmentKind.youtubeVideo => Icons.play_circle_outline_rounded,
        ClassroomAttachmentKind.form => Icons.dynamic_form_outlined,
        ClassroomAttachmentKind.link => Icons.link_rounded,
      };

  @override
  Widget build(BuildContext context) {
    if (widget.attachments.isEmpty) return const SizedBox.shrink();
    final gcState = ref.watch(googleClassroomProvider);
    final accent = Theme.of(context).colorScheme.secondary;
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widget.attachments.map((att) {
        final isDownloading = gcState.isDownloading(att.id);
        final isOfflineReady = att.localMaterialId != null &&
            _offlineReadyMaterialIds.contains(att.localMaterialId);

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.adaptiveSurfaceElevated(context),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.adaptiveBorder(context)),
          ),
          child: Row(
            children: [
              Icon(_iconForKind(att.kind), size: 20, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      att.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      isOfflineReady
                          ? 'Saved offline in Vault • Ready for AI'
                          : (att.isDriveFile ? 'Google Drive file' : att.kind.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        color: isOfflineReady ? accent : textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (isOfflineReady && att.localMaterialId != null)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: accent,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () =>
                      context.push('/library/material/${att.localMaterialId}'),
                  child: const Text('Vault'),
                )
              else if (att.isDownloadable && GoogleClassroomConfig.enableDriveDownload)
                IconButton(
                  tooltip: 'Save offline to Vault (for PDF viewer & AI)',
                  onPressed: isDownloading
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final matId = await ref
                              .read(googleClassroomProvider.notifier)
                              .downloadAttachment(
                                attachment: att,
                                classroomId: widget.classroomId,
                                itemId: widget.itemId,
                                announcementId: widget.announcementId,
                                subjectId: widget.subjectId,
                              );
                          if (!mounted) return;
                          if (matId != null) {
                            setState(() => _offlineReadyMaterialIds.add(matId));
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Saved "${att.title}" to Vault for offline reading & AI.',
                                ),
                                backgroundColor: accent,
                              ),
                            );
                          } else {
                            final err =
                                ref.read(googleClassroomProvider).errorMessage;
                            if (err != null) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(err),
                                  backgroundColor: AppColors.destructive,
                                ),
                              );
                            }
                          }
                        },
                  icon: isDownloading
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: accent,
                          ),
                        )
                      : Icon(Icons.download_for_offline_outlined,
                          size: 20, color: accent),
                ),
              IconButton(
                tooltip: 'Open externally',
                onPressed: att.url.isEmpty ? null : () => _openUrl(att.url),
                icon: Icon(
                  Icons.open_in_new_rounded,
                  size: 18,
                  color: AppColors.adaptiveTextSecondary(context),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
