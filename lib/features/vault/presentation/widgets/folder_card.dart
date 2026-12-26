import 'package:flutter/material.dart';
import 'package:study_vault/core/design/design_system.dart';
import '../../domain/models/models.dart';

/// Academic folder card displaying name, material and subfolder counts, and context actions.
class FolderCard extends StatelessWidget {
  final VaultFolder folder;
  final VoidCallback? onTap;
  final VoidCallback? onRename;
  final VoidCallback? onMove;
  final VoidCallback? onDelete;

  const FolderCard({
    super.key,
    required this.folder,
    this.onTap,
    this.onRename,
    this.onMove,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final accent = PersonalizationScope.of(context).accent.adaptive(context);
    final isDark = AppColors.isDark(context);
    final contentsParts = <String>[];
    if (folder.materialCount > 0) {
      contentsParts.add('${folder.materialCount} ${folder.materialCount == 1 ? 'material' : 'materials'}');
    }
    if (folder.subfolderCount > 0) {
      contentsParts.add('${folder.subfolderCount} ${folder.subfolderCount == 1 ? 'subfolder' : 'subfolders'}');
    }
    final subtitle = contentsParts.isEmpty ? 'Empty folder' : contentsParts.join(' • ');

    return AppCard.interactive(
      onTap: onTap,
      borderRadius: AppRadius.card,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
              borderRadius: AppRadius.button,
              border: Border.all(
                color: accent.withValues(alpha: isDark ? 0.28 : 0.20),
                width: 0.75,
              ),
            ),
            child: Icon(
              Icons.folder_rounded,
              color: accent,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  folder.name,
                  style: AppTypography.subtitle.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.adaptiveTextPrimary(context),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.caption.tabular.copyWith(
                    color: AppColors.adaptiveTextSecondary(context),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, size: 18, color: AppColors.adaptiveTextMuted(context)),
            color: AppColors.adaptiveSurface(context),
            shape: const RoundedRectangleBorder(borderRadius: AppRadius.card),
            onSelected: (val) {
              switch (val) {
                case 'rename':
                  onRename?.call();
                  break;
                case 'move':
                  onMove?.call();
                  break;
                case 'delete':
                  onDelete?.call();
                  break;
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'rename',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 18, color: AppColors.adaptiveTextPrimary(ctx)),
                    const SizedBox(width: 8),
                    const Text('Rename Folder'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'move',
                child: Row(
                  children: [
                    Icon(Icons.drive_file_move_outlined, size: 18, color: AppColors.adaptiveTextPrimary(ctx)),
                    const SizedBox(width: 8),
                    const Text('Move Folder'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                    SizedBox(width: 8),
                    Text('Delete Folder', style: TextStyle(color: AppColors.error)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
