import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import '../../domain/models/models.dart';
import '../providers/vault_provider.dart';
import '../providers/subject_vault_provider.dart';
import '../widgets/label_picker_dialog.dart';
import '../widgets/move_dialog.dart';
import '../widgets/rename_dialog.dart';
import '../../../sharing/presentation/widgets/share_material_dialog.dart';
import '../../../sharing/presentation/widgets/share_to_group_dialog.dart';
import '../../../sharing/presentation/screens/create_study_pack_screen.dart';
import '../widgets/ai_material_side_panel.dart';
import '../widgets/material_preview_widget.dart';
import 'package:study_vault/core/services/file_action_service.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/core/design/widgets/full_content_viewer_sheet.dart';

/// Screen presenting comprehensive metadata, content preview, and actions for an academic material.
class MaterialDetailScreen extends ConsumerStatefulWidget {
  final String materialId;

  const MaterialDetailScreen({
    super.key,
    required this.materialId,
  });

  @override
  ConsumerState<MaterialDetailScreen> createState() => _MaterialDetailScreenState();
}

class _MaterialDetailScreenState extends ConsumerState<MaterialDetailScreen> {
  MaterialItem? _material;
  bool _isLoading = true;
  bool _isTextExpanded = false;

  @override
  void initState() {
    super.initState();
    _loadMaterial();
  }

  Future<void> _loadMaterial() async {
    setState(() => _isLoading = true);
    final repo = ref.read(vaultRepositoryProvider);
    final item = await repo.getMaterialById(widget.materialId);
    if (item != null) {
      await repo.markOpened(widget.materialId);
    }
    if (mounted) {
      setState(() {
        _material = item;
        _isLoading = false;
      });
    }
  }

  void _showShareOptions(BuildContext context) {
    if (_material == null) return;
    AppBottomSheet.show<void>(
      context: context,
      title: 'Share "${_material!.title}"',
      isScrollable: false,
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
      child: Builder(
        builder: (ctx) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1A3B82F6),
                  child: Icon(Icons.person_add_alt_1_outlined, color: AppColors.primaryLight),
                ),
                title: const Text('Share with Student', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Send directly to another Study Vault user via @username'),
                onTap: () {
                  Navigator.pop(ctx);
                  ShareMaterialDialog.show(
                    context: context,
                    resourceId: _material!.id,
                    resourceTitle: _material!.title,
                  );
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1A10B981),
                  child: Icon(Icons.groups_outlined, color: Color(0xFF10B981)),
                ),
                title: const Text('Share with Group', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Publish to a study group feed for all members to view'),
                onTap: () {
                  Navigator.pop(ctx);
                  ShareToGroupDialog.show(
                    context,
                    preselectedResourceId: _material!.id,
                    preselectedResourceTitle: _material!.title,
                  );
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1A8B5CF6),
                  child: Icon(Icons.folder_zip_outlined, color: Color(0xFF8B5CF6)),
                ),
                title: const Text('Create Study Pack', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Curate this material into a revision collection'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CreateStudyPackScreen(initialMaterialIds: [_material!.id]),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1AF59E0B),
                  child: Icon(Icons.open_in_new_rounded, color: Color(0xFFF59E0B)),
                ),
                title: const Text('Share Externally', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Export or copy text outside Study Vault'),
                onTap: () {
                  Navigator.pop(ctx);
                  if (_material!.content != null && _material!.content!.isNotEmpty) {
                    Clipboard.setData(ClipboardData(text: _material!.content!));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Copied material content to clipboard!')),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Sharing "${_material!.title}" externally')),
                    );
                  }
                },
              ),
            ],
          ),
      ),
    );
  }

  void _handleRename() async {
    if (_material == null) return;
    final newTitle = await RenameDialog.show(
      context: context,
      title: 'Rename Material',
      initialValue: _material!.title,
      labelText: 'Display Title',
    );
    if (newTitle != null && newTitle.trim().isNotEmpty) {
      final repo = ref.read(vaultRepositoryProvider);
      await repo.renameMaterial(_material!.id, newTitle.trim());
      await _loadMaterial();
      ref.read(vaultProvider.notifier).loadData();
    }
  }

  void _handleMove() async {
    if (_material == null) return;
    final academicState = ref.read(academicWorkspaceProvider);
    final vaultRepo = ref.read(vaultRepositoryProvider);
    final allFolders = await vaultRepo.getFolders(
      userId: _material!.userId,
      workspaceId: _material!.workspaceId,
    );

    if (!mounted) return;
    final destination = await MoveDialog.show(
      context: context,
      title: 'Move "${_material!.title}"',
      availableSubjects: academicState.subjects,
      availableFolders: allFolders,
      currentSubjectId: _material!.subjectId,
      currentFolderId: _material!.folderId,
    );

    if (destination != null) {
      await vaultRepo.moveMaterial(
        _material!.id,
        subjectId: destination.subjectId,
        folderId: destination.folderId,
      );
      await _loadMaterial();
      ref.read(vaultProvider.notifier).loadData();
    }
  }

  void _handleEditLabels() async {
    if (_material == null) return;
    final vaultState = ref.read(vaultProvider);
    final selectedIds = await LabelPickerDialog.show(
      context: context,
      availableLabels: vaultState.labels,
      initialSelectedLabelIds: _material!.labels.map((l) => l.id).toList(),
      onCreateLabel: (name) => ref.read(vaultProvider.notifier).createLabel(name),
    );

    if (selectedIds != null) {
      final repo = ref.read(vaultRepositoryProvider);
      await repo.setMaterialLabels(_material!.id, selectedIds);
      await _loadMaterial();
      ref.read(vaultProvider.notifier).loadData();
    }
  }

  void _handleToggleFavorite() async {
    if (_material == null) return;
    final repo = ref.read(vaultRepositoryProvider);
    await repo.toggleFavorite(_material!.id, !_material!.isFavorite);
    await _loadMaterial();
    ref.read(vaultProvider.notifier).loadData();
  }

  void _handleArchiveToggle() async {
    if (_material == null) return;
    final repo = ref.read(vaultRepositoryProvider);
    if (_material!.isArchived) {
      await repo.restoreMaterial(_material!.id);
    } else {
      await repo.archiveMaterial(_material!.id);
    }
    await _loadMaterial();
    ref.read(vaultProvider.notifier).loadData();
  }

  void _handleDelete() async {
    if (_material == null) return;
    final confirmed = await AppModal.confirmCupertino(
      context: context,
      title: 'Delete "${_material!.title}"?',
      message: 'This action will permanently delete this material from your vault.',
      confirmText: 'Delete',
      isDestructive: true,
    );

    if (confirmed && mounted) {
      final targetId = _material?.id ?? widget.materialId;
      setState(() => _isLoading = true);
      try {
        final repo = ref.read(vaultRepositoryProvider);
        await repo.deleteMaterial(targetId);
        if (mounted) {
          // Notify ALL relevant providers so every screen refreshes
          ref.read(vaultProvider.notifier).loadData();
          ref.invalidate(subjectVaultProvider(widget.materialId));
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/home');
          }
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Something went wrong: $e'),
              action: SnackBarAction(
                label: 'Retry',
                onPressed: _handleDelete,
              ),
            ),
          );
        }
      }
    }
  }

  void _handleOpenViewer() {
    if (_material == null) return;
    if (_material!.type == VaultMaterialType.note) {
      context.push('/notes/${_material!.id}');
    } else {
      context.push('/files/${_material!.id}');
    }
  }

  void _handleOpenWith() {
    if (_material == null) return;
    final path = _material!.filePath ?? _material!.storagePath ?? _material!.remoteUrl ?? '';
    if (path.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No file path available to open.')),
      );
      return;
    }
    FileActionService.instance.openWith(
      context: context,
      filePath: path,
      mimeType: _material!.mimeType,
      title: _material!.title,
      storagePath: _material!.storagePath,
      remoteUrl: _material!.remoteUrl,
    );
  }

  void _handleSystemShare() {
    if (_material == null) return;
    final path = _material!.filePath ?? _material!.storagePath ?? _material!.remoteUrl ?? '';
    if (path.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No file path available to share.')),
      );
      return;
    }
    FileActionService.instance.shareSystemFile(
      context: context,
      filePath: path,
      title: _material!.title,
      storagePath: _material!.storagePath,
      remoteUrl: _material!.remoteUrl,
    );
  }

  void _handleDownload() {
    if (_material == null) return;
    final path = _material!.filePath ?? _material!.storagePath ?? _material!.remoteUrl ?? '';
    if (path.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File path is not available.')),
      );
      return;
    }
    FileActionService.instance.downloadFile(
      context: context,
      sourceFilePath: path,
      fileName: _material!.originalFileName ?? '${_material!.title}.${_material!.type.fileExtension}',
      storagePath: _material!.storagePath,
      remoteUrl: _material!.remoteUrl,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AppGlassBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(child: CircularProgressIndicator(color: AppColors.primaryLight)),
        ),
      );
    }

    final material = _material;
    if (material == null) {
      return AppGlassBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppTopBar(
            leading: Center(
              child: Padding(
                padding: const EdgeInsets.only(left: 10),
                child: AppGlassIconButton(
                  icon: AppIcons.back,
                  size: 36,
                  iconSize: 18,
                  tooltip: 'Back',
                  onPressed: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/library');
                    }
                  },
                ),
              ),
            ),
          ),
          body: Center(
            child: Text('Material not found', style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
          ),
        ),
      );
    }

    final type = material.type;

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: ContextualAiFloatingButton(
        heroTag: 'material_ai_fab_${material.id}',
        materialId: material.id,
        materialTitle: material.title,
        subject: material.subjectName,
        initialQuery: 'Summarize the core concepts and exam insights in "${material.title}".',
        bottomOffset: 16.0,
      ),
      appBar: AppTopBar(
        titleWidget: Text(
          material.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.title.copyWith(
            fontSize: 16,
            height: 1.2,
            fontWeight: FontWeight.w600,
            color: AppColors.adaptiveTextPrimary(context),
          ),
        ),
        leading: Center(
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: AppGlassIconButton(
              icon: AppIcons.back,
              size: 36,
              iconSize: 18,
              tooltip: 'Back',
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/library');
                }
              },
            ),
          ),
        ),
        actions: [
          IconButton(
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            icon: Icon(
              material.isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 20,
              color: material.isFavorite ? const Color(0xFFF59E0B) : AppColors.adaptiveTextMuted(context),
            ),
            onPressed: _handleToggleFavorite,
            tooltip: material.isFavorite ? 'Unfavorite' : 'Favorite',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xxl),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ==========================================
                  // 1. [DOCUMENT PREVIEW] - FIRST MAJOR SECTION
                  // ==========================================
                  _buildDocumentPreview(material),

                  const SizedBox(height: AppSpacing.md),

                  // ==========================================
                  // 2. [FILE & ACADEMIC DETAILS]
                  // ==========================================
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.adaptiveSurface(context),
                      borderRadius: AppRadius.card,
                      border: Border.all(color: AppColors.adaptiveBorder(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'File & Academic Details',
                              style: AppTypography.caption.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.adaptiveTextSecondary(context),
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: type.color.withValues(alpha: 0.12),
                                borderRadius: AppRadius.chip,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(type.icon, size: 12, color: type.color),
                                  const SizedBox(width: 4),
                                  Text(
                                    type.label,
                                    style: AppTypography.caption.copyWith(
                                      color: type.color,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _buildMetaRow(Icons.description_outlined, 'File Name', material.originalFileName ?? material.title),
                        _buildMetaRow(Icons.category_outlined, 'Type', material.type.label),
                        if (material.formattedFileSize.isNotEmpty)
                          _buildMetaRow(Icons.data_usage_rounded, 'File Size', material.formattedFileSize),
                        _buildMetaRow(Icons.place_outlined, 'Location', material.locationSubtitle),
                        _buildMetaRow(Icons.book_outlined, 'Subject', material.subjectName ?? 'Vault Root'),
                        if (material.folderName != null)
                          _buildMetaRow(Icons.folder_outlined, 'Folder', material.folderName!),
                        _buildMetaRow(Icons.calendar_today_outlined, 'Created', material.createdAt.toLocal().toString().split('.')[0]),
                        _buildMetaRow(Icons.update_rounded, 'Modified', material.updatedAt.toLocal().toString().split('.')[0]),
                        _buildMetaRow(
                          material.source?.startsWith('Shared') == true ? Icons.group_outlined : Icons.lock_outline_rounded,
                          'Privacy',
                          material.source?.startsWith('Shared') == true ? 'Shared Resource' : 'Private (My Vault)',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.md),

                  // ==========================================
                  // 3. [LABELS]
                  // ==========================================
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.adaptiveSurface(context),
                      borderRadius: AppRadius.card,
                      border: Border.all(color: AppColors.adaptiveBorder(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Labels',
                              style: AppTypography.caption.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.adaptiveTextSecondary(context),
                              ),
                            ),
                            TextButton.icon(
                              icon: Icon(
                                Icons.edit_outlined,
                                size: 14,
                                color: Theme.of(context).colorScheme.secondary,
                              ),
                              label: Text(
                                'Manage Labels',
                                style: AppTypography.caption.copyWith(
                                  color: Theme.of(context).colorScheme.secondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onPressed: _handleEditLabels,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        if (material.labels.isEmpty)
                          Text(
                            'No labels attached yet.',
                            style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(context)),
                          )
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: material.labels.map((l) {
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: l.color.withValues(alpha: 0.12),
                                  borderRadius: AppRadius.chip,
                                ),
                                child: Text(
                                  l.name,
                                  style: AppTypography.caption.copyWith(
                                    color: l.color,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ),
                  ),

                  // Description
                  if (material.description != null && material.description!.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.adaptiveSurface(context),
                        borderRadius: AppRadius.card,
                        border: Border.all(color: AppColors.adaptiveBorder(context)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Description',
                            style: AppTypography.caption.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.adaptiveTextSecondary(context),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            material.description!,
                            style: AppTypography.body.copyWith(color: AppColors.adaptiveTextPrimary(context)),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Compact, click-to-expand Text Content card (avoids dumping 80KB+ PDFs directly into page)
                  if (material.type != VaultMaterialType.note &&
                      material.content != null &&
                      material.content!.trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Builder(
                      builder: (context) {
                        final rawText = material.content!.trim();
                        final collapsedPreview = rawText
                            .replaceAll(RegExp(r'\s+'), ' ')
                            .trim();
                        final previewText = collapsedPreview.length > 360
                            ? '${collapsedPreview.substring(0, 360)}…'
                            : collapsedPreview;
                        final words = FullContentViewerSheet.countWords(rawText);
                        final readTime = FullContentViewerSheet.readingTimeLabel(words);
                        final accent = Theme.of(context).colorScheme.secondary;

                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.adaptiveSurface(context),
                            borderRadius: AppRadius.card,
                            border: Border.all(color: AppColors.adaptiveBorder(context)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => setState(() => _isTextExpanded = !_isTextExpanded),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 2),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Text Content',
                                          style: AppTypography.caption.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.adaptiveTextSecondary(context),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '$words words • $readTime',
                                        style: AppTypography.caption.copyWith(
                                          color: AppColors.adaptiveTextMuted(context),
                                          fontSize: 11,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        _isTextExpanded
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.keyboard_arrow_down_rounded,
                                        size: 18,
                                        color: AppColors.adaptiveTextSecondary(context),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                alignment: Alignment.topCenter,
                                child: _isTextExpanded
                                    ? ConstrainedBox(
                                        constraints: const BoxConstraints(maxHeight: 260),
                                        child: SingleChildScrollView(
                                          child: SelectableText(
                                            rawText.length > 12000
                                                ? '${rawText.substring(0, 12000)}\n\n… (tap "View Full Content" to read all $words words)'
                                                : rawText,
                                            style: AppTypography.bodySmall.copyWith(
                                              color: AppColors.adaptiveTextPrimary(context),
                                              height: 1.5,
                                            ),
                                          ),
                                        ),
                                      )
                                    : GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => setState(() => _isTextExpanded = true),
                                        child: Text(
                                          previewText,
                                          maxLines: 4,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.bodySmall.copyWith(
                                            color: AppColors.adaptiveTextPrimary(context),
                                            height: 1.45,
                                          ),
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton.icon(
                                    key: const ValueKey('toggle_text_content_expand'),
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      foregroundColor: AppColors.adaptiveTextSecondary(context),
                                    ),
                                    onPressed: () =>
                                        setState(() => _isTextExpanded = !_isTextExpanded),
                                    icon: Icon(
                                      _isTextExpanded
                                          ? Icons.unfold_less_rounded
                                          : Icons.unfold_more_rounded,
                                      size: 15,
                                    ),
                                    label: Text(
                                      _isTextExpanded ? 'Show less' : 'Expand',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  TextButton.icon(
                                    key: const ValueKey('material_view_full_content'),
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      foregroundColor: accent,
                                    ),
                                    onPressed: () => FullContentViewerSheet.show(
                                      context,
                                      title: material.title,
                                      content: rawText,
                                      typeLabel: material.type.label,
                                    ),
                                    icon: const Icon(Icons.article_outlined, size: 15),
                                    label: const Text(
                                      'View Full Content',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],

                  const SizedBox(height: AppSpacing.md),

                  // ==========================================
                  // 4. [ACTIONS]
                  // ==========================================
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.adaptiveSurface(context),
                      borderRadius: AppRadius.card,
                      border: Border.all(color: AppColors.adaptiveBorder(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Actions',
                          style: AppTypography.caption.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.adaptiveTextSecondary(context),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            // Open Document
                            ElevatedButton.icon(
                              icon: const Icon(Icons.visibility_outlined, size: 18),
                              label: const Text('Open Document'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                              ),
                              onPressed: _handleOpenViewer,
                            ),
                            // Open with...
                            ElevatedButton.icon(
                              icon: const Icon(Icons.open_in_new_rounded, size: 18),
                              label: const Text('Open with...'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                                foregroundColor: AppColors.adaptiveTextPrimary(context),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                              ),
                              onPressed: _handleOpenWith,
                            ),
                            // Share File
                            ElevatedButton.icon(
                              icon: const Icon(Icons.share_rounded, size: 18),
                              label: const Text('Share File'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                                foregroundColor: AppColors.adaptiveTextPrimary(context),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                              ),
                              onPressed: _handleSystemShare,
                            ),
                            // Share in Vault (peers / groups / study pack)
                            ElevatedButton.icon(
                              icon: const Icon(Icons.groups_outlined, size: 18),
                              label: const Text('Share in Vault'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                                foregroundColor: AppColors.adaptiveTextPrimary(context),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                              ),
                              onPressed: () => _showShareOptions(context),
                            ),
                            // Download
                            ElevatedButton.icon(
                              icon: const Icon(Icons.download_rounded, size: 18),
                              label: const Text('Download'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                                foregroundColor: AppColors.adaptiveTextPrimary(context),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                              ),
                              onPressed: _handleDownload,
                            ),
                            // AI Assistant
                            ElevatedButton.icon(
                              icon: Icon(
                                Icons.psychology_outlined,
                                size: 18,
                                color: Theme.of(context).colorScheme.secondary,
                              ),
                              label: const Text('AI Assistant'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                                foregroundColor: Theme.of(context).colorScheme.secondary,
                                side: BorderSide(color: Theme.of(context).colorScheme.secondary),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                              ),
                              onPressed: () => AiMaterialSidePanel.showModal(context, material),
                            ),
                            // Rename
                            ElevatedButton.icon(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: const Text('Rename'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                                foregroundColor: AppColors.adaptiveTextPrimary(context),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                              ),
                              onPressed: _handleRename,
                            ),
                            // Move
                            ElevatedButton.icon(
                              icon: const Icon(Icons.drive_file_move_outlined, size: 18),
                              label: const Text('Move'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                                foregroundColor: AppColors.adaptiveTextPrimary(context),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                              ),
                              onPressed: _handleMove,
                            ),
                            // Archive / Restore
                            ElevatedButton.icon(
                              icon: Icon(
                                material.isArchived ? Icons.unarchive_outlined : Icons.archive_outlined,
                                size: 18,
                              ),
                              label: Text(material.isArchived ? 'Restore' : 'Archive'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                                foregroundColor: AppColors.adaptiveTextPrimary(context),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                              ),
                              onPressed: _handleArchiveToggle,
                            ),
                            // Delete
                            ElevatedButton.icon(
                              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                              label: const Text('Delete', style: TextStyle(color: AppColors.error)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.error.withValues(alpha: 0.12),
                                foregroundColor: AppColors.error,
                                side: BorderSide(color: AppColors.error.withValues(alpha: 0.4)),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                              ),
                              onPressed: _handleDelete,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }

  /// Builds a prominent, interactive preview card for the document.
  Widget _buildDocumentPreview(MaterialItem material) {
    final previewHeight = (MediaQuery.of(context).size.width * 0.65).clamp(220.0, 360.0);

    return MaterialPreviewWidget(
      material: material,
      height: previewHeight,
      showInteractiveOverlay: true,
      onTap: _handleOpenViewer,
    );
  }

  Widget _buildMetaRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.adaptiveTextMuted(context)),
          const SizedBox(width: AppSpacing.sm),
          Text(
            '$label: ',
            style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextSecondary(context), fontWeight: FontWeight.w500),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextPrimary(context), fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
