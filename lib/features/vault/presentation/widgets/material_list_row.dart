import 'dart:io';
import 'package:flutter/material.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import '../../domain/models/models.dart';

/// Compact, scannable Notion/Drive-inspired material row for Vault List mode.
/// Avoids tall whitespace-heavy cards while surfacing essential metadata and quick actions.
class MaterialListRow extends StatelessWidget {
  final MaterialItem material;
  final bool isSelected;
  final bool isSelectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<bool?>? onSelectChanged;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onMorePressed;

  const MaterialListRow({
    super.key,
    required this.material,
    this.isSelected = false,
    this.isSelectionMode = false,
    this.onTap,
    this.onLongPress,
    this.onSelectChanged,
    this.onToggleFavorite,
    this.onMorePressed,
  });

  @override
  Widget build(BuildContext context) {
    final type = material.type;
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final borderColor = AppColors.adaptiveBorder(context);
    final accentColor = AppColors.adaptivePrimary(context);

    final metaParts = <String>[type.label];
    if (material.formattedFileSize.isNotEmpty) {
      metaParts.add(material.formattedFileSize);
    }
    metaParts.add(material.relativeUpdatedTime);

    final isAiReady =
        (material.indexingStatus ?? '').toUpperCase() == 'INDEXED';

    return Material(
      color: isSelected
          ? AppColors.primary.withValues(alpha: 0.10)
          : AppColors.adaptiveSurface(context),
      borderRadius: AppRadius.card,
      child: InkWell(
        onTap: isSelectionMode ? () => onSelectChanged?.call(!isSelected) : onTap,
        onLongPress: onLongPress,
        borderRadius: AppRadius.card,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: AppRadius.card,
            border: Border.all(
              color: isSelected ? AppColors.primary : borderColor,
              width: isSelected ? 1.5 : 0.85,
            ),
          ),
          child: Row(
            children: [
              if (isSelectionMode) ...[
                Checkbox(
                  value: isSelected,
                  onChanged: onSelectChanged,
                  activeColor: AppColors.primary,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 6),
              ],
              _buildLeadingThumbnail(type),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      material.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            metaParts.join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption.tabular.copyWith(
                              color: textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        if (isAiReady) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.studyModeSubtle,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'AI',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.studyModeAccent,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (!isSelectionMode) ...[
                IconButton(
                  icon: Icon(
                    material.isFavorite
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 19,
                    color: material.isFavorite
                        ? const Color(0xFFF59E0B)
                        : textMuted,
                  ),
                  tooltip: material.isFavorite
                      ? 'Remove from Favorites'
                      : 'Favorite',
                  constraints: const BoxConstraints(
                    minWidth: 34,
                    minHeight: 34,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onToggleFavorite,
                ),
                IconButton(
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 19,
                    color: textMuted,
                  ),
                  tooltip: 'More options',
                  constraints: const BoxConstraints(
                    minWidth: 34,
                    minHeight: 34,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onMorePressed,
                ),
              ] else ...[
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: accentColor,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLeadingThumbnail(VaultMaterialType type) {
    final path = material.filePath;
    if (type == VaultMaterialType.image &&
        path != null &&
        path.isNotEmpty &&
        File(path).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(path),
          width: 44,
          height: 44,
          fit: BoxFit.cover,
        ),
      );
    }

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: type.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(type.icon, color: type.color, size: 22),
    );
  }
}
