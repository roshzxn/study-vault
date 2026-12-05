import 'package:flutter/material.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/app_pressable.dart';
import '../../domain/models/models.dart';
import 'material_action_sheet.dart';
import 'material_preview_widget.dart';

/// Clean academic material card for both list and grid view contexts.
/// Features integrated material preview thumbnail for every material type.
class MaterialCard extends StatelessWidget {
  final MaterialItem material;
  final bool isSelected;
  final bool isSelectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<bool?>? onSelectChanged;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onRename;
  final VoidCallback? onMove;
  final VoidCallback? onCopy;
  final VoidCallback? onEditLabels;
  final VoidCallback? onArchive;
  final VoidCallback? onRestore;
  final VoidCallback? onDelete;
  final VoidCallback? onShareStudent;
  final VoidCallback? onShareGroup;
  final VoidCallback? onCreatePack;

  const MaterialCard({
    super.key,
    required this.material,
    this.isSelected = false,
    this.isSelectionMode = false,
    this.onTap,
    this.onLongPress,
    this.onSelectChanged,
    this.onToggleFavorite,
    this.onRename,
    this.onMove,
    this.onCopy,
    this.onEditLabels,
    this.onArchive,
    this.onRestore,
    this.onDelete,
    this.onShareStudent,
    this.onShareGroup,
    this.onCreatePack,
  });

  @override
  Widget build(BuildContext context) {
    final type = material.type;

    return AppPressable(
      onTap: isSelectionMode ? () => onSelectChanged?.call(!isSelected) : onTap,
      onLongPress: onLongPress,
      borderRadius: AppRadius.card,
      backgroundColor: isSelected
          ? AppColors.primary.withValues(alpha: 0.08)
          : AppColors.adaptiveSurface(context),
      border: isSelected
          ? Border.all(color: AppColors.primary, width: 1.5)
          : Border.all(color: AppColors.adaptiveBorder(context)),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            // Top Row: Type badge + File size + Privacy badge + Actions
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Type Icon Badge (high contrast)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: type.color.withValues(alpha: 0.15),
                            borderRadius: AppRadius.chip,
                            border: Border.all(color: type.color.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(type.icon, size: 14, color: type.color),
                              const SizedBox(width: 4),
                              Text(
                                type.label,
                                style: AppTypography.caption.copyWith(
                                  color: type.color,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (material.formattedFileSize.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          Text(
                            material.formattedFileSize,
                            style: AppTypography.caption.copyWith(
                              color: AppColors.adaptiveTextSecondary(context),
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                          ),
                        ],
                        const SizedBox(width: 4),
                        // Subtle Privacy Indicator (always present: Private vs Shared)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.adaptiveSurfaceSecondary(context),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppColors.adaptiveBorder(context)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                material.source?.startsWith('Shared') == true
                                    ? Icons.group_outlined
                                    : Icons.lock_outline_rounded,
                                size: 10,
                                color: material.source?.startsWith('Shared') == true
                                    ? AppColors.emerald
                                    : AppColors.adaptiveTextSecondary(context),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                material.source?.startsWith('Shared') == true ? 'Shared' : 'Private',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: material.source?.startsWith('Shared') == true
                                      ? AppColors.emerald
                                      : AppColors.adaptiveTextSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Bulk Selection Checkbox
                if (isSelectionMode)
                  Checkbox(
                    value: isSelected,
                    onChanged: onSelectChanged,
                    activeColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                  )
                else ...[
                  // Favorite Star Button
                  IconButton(
                    icon: Icon(
                      material.isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: material.isFavorite ? const Color(0xFFFBBF24) : AppColors.adaptiveTextMuted(context),
                      size: 18,
                    ),
                    onPressed: onToggleFavorite,
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: const Size(28, 28),
                      padding: EdgeInsets.zero,
                    ),
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    splashRadius: 16,
                    tooltip: material.isFavorite ? 'Remove from favorites' : 'Add to favorites',
                  ),

                  // Context Menu replaced with responsive Action Sheet
                  IconButton(
                    icon: Icon(Icons.more_vert_rounded, size: 18, color: AppColors.adaptiveTextSecondary(context)),
                    tooltip: 'Material actions',
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: const Size(28, 28),
                      padding: EdgeInsets.zero,
                    ),
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    splashRadius: 16,
                    onPressed: () {
                      MaterialActionSheet.show(
                        context: context,
                        material: material,
                        onRename: onRename,
                        onMove: onMove,
                        onCopy: onCopy,
                        onEditLabels: onEditLabels,
                        onToggleFavorite: onToggleFavorite,
                        onArchive: onArchive,
                        onRestore: onRestore,
                        onDelete: onDelete,
                      );
                    },
                  ),
                ],
              ],
            ),

            const SizedBox(height: AppSpacing.sm),

            // Material Content Row: Preview Thumbnail + Title & Metadata
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: MaterialPreviewWidget(
                      material: material,
                      isCompact: true,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Material Title (bold, wrapped safely)
                      Text(
                        material.title,
                        style: AppTypography.subtitle.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.adaptiveTextPrimary(context),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      // Secondary metadata line: Type · Size · Location
                      Text(
                        '${material.type.label}${material.formattedFileSize.isNotEmpty ? ' · ${material.formattedFileSize}' : ''}${material.locationSubtitle.isNotEmpty ? ' · ${material.locationSubtitle}' : ''}',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.adaptiveTextSecondary(context),
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Labels Row
            if (material.labels.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: material.labels.take(3).map((l) {
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: l.color.withValues(alpha: 0.1),
                      borderRadius: AppRadius.chip,
                    ),
                    child: Text(
                      l.name,
                      style: AppTypography.caption.copyWith(
                        color: l.color,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],

            const Spacer(),

            // Footer: Relative updated timestamp + AI indexing status chip
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  Text(
                    'Updated ${material.relativeUpdatedTime}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.tabular.copyWith(
                      color: AppColors.adaptiveTextMuted(context),
                      fontSize: 11,
                    ),
                  ),
                  _buildIndexingBadge(context),
                ],
              ),
            ),
          ],
        ),
    );
  }

  Widget _buildIndexingBadge(BuildContext context) {
    final status = (material.indexingStatus ?? '').toUpperCase();
    final Color color;
    final String label;
    final IconData icon;

    if (status == 'INDEXED') {
      color = AppColors.studyModeAccent;
      label = 'AI Ready';
      icon = Icons.verified_outlined;
    } else if (status == 'INDEXING') {
      color = AppColors.info;
      label = 'Indexing';
      icon = Icons.sync_rounded;
    } else if (status == 'FAILED') {
      color = AppColors.destructive;
      label = 'Index Error';
      icon = Icons.error_outline_rounded;
    } else {
      color = AppColors.adaptiveTextMuted(context);
      label = 'Pending AI';
      icon = Icons.schedule_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
