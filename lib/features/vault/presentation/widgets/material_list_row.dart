import 'dart:io';
import 'package:flutter/material.dart';
import 'package:study_vault/core/design/design_system.dart';
import '../../domain/models/models.dart';

/// Compact, scannable Notion/Drive-inspired material row for Vault List & Compact modes.
/// Avoids tall whitespace-heavy cards while surfacing essential metadata and quick actions.
class MaterialListRow extends StatelessWidget {
  final MaterialItem material;
  final bool isSelected;
  final bool isSelectionMode;
  final bool isCompact;
  final bool showSubjectMeta;
  final bool showFileSize;
  final bool showModifiedDate;
  final bool showTags;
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
    this.isCompact = false,
    this.showSubjectMeta = true,
    this.showFileSize = true,
    this.showModifiedDate = true,
    this.showTags = true,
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
    final accentColor = PersonalizationScope.of(context).accent.adaptive(context);
    final isDark = AppColors.isDark(context);

    final metaParts = <String>[type.label];
    if (showSubjectMeta && material.locationSubtitle.isNotEmpty) {
      metaParts.add(material.locationSubtitle);
    }
    if (showFileSize && material.formattedFileSize.isNotEmpty) {
      metaParts.add(material.formattedFileSize);
    }
    if (showModifiedDate) {
      metaParts.add(material.relativeUpdatedTime);
    }

    final isAiReady =
        (material.indexingStatus ?? '').toUpperCase() == 'INDEXED';

    final thumbSize = isCompact ? 32.0 : 44.0;
    final actionSize = isCompact ? 30.0 : 34.0;
    final actionIconSize = isCompact ? 17.0 : 19.0;

    return AppGlassSurface(
      borderRadius: BorderRadius.circular(isCompact ? 12 : AppRadius.glassCard),
      squircle: true,
      variant: isSelected ? AppGlassVariant.elevated : AppGlassVariant.regular,
      tintColor: isSelected
          ? accentColor.withValues(alpha: isDark ? 0.18 : 0.10)
          : null,
      borderColorOverride: isSelected ? accentColor : null,
      borderWidth: isSelected ? 1.4 : 0.85,
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 12,
        vertical: isCompact ? 6 : 10,
      ),
      onTap: isSelectionMode ? () => onSelectChanged?.call(!isSelected) : onTap,
      onLongPress: onLongPress,
      child: Material(
        type: MaterialType.transparency,
        child: Row(
          children: [
            if (isSelectionMode) ...[
              AppGlassCheckCircle(
                value: isSelected,
                activeColor: accentColor,
                onChanged: (v) => onSelectChanged?.call(v),
              ),
              const SizedBox(width: 4),
            ],
            _buildLeadingThumbnail(type, thumbSize),
            SizedBox(width: isCompact ? 10 : 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          material.title,
                          maxLines: isCompact ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.body.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: isCompact ? 13.5 : 14.5,
                            color: textPrimary,
                          ),
                        ),
                      ),
                      if (isAiReady) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: isCompact ? 5 : 6,
                            vertical: isCompact ? 1 : 2,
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
                  SizedBox(height: isCompact ? 1 : 3),
                  Text(
                    metaParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.tabular.copyWith(
                      color: textSecondary,
                      fontSize: isCompact ? 11 : 12,
                    ),
                  ),
                  if (!isCompact && showTags && material.labels.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: material.labels.take(3).map((l) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: l.color.withValues(alpha: 0.12),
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
                ],
              ),
            ),
            if (!isSelectionMode) ...[
              IconButton(
                icon: Icon(
                  material.isFavorite
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: actionIconSize,
                  color: material.isFavorite
                      ? const Color(0xFFF59E0B)
                      : textMuted,
                ),
                tooltip: material.isFavorite
                    ? 'Remove from Favorites'
                    : 'Favorite',
                constraints: BoxConstraints(
                  minWidth: actionSize,
                  minHeight: actionSize,
                ),
                padding: EdgeInsets.zero,
                onPressed: onToggleFavorite,
              ),
              IconButton(
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: actionIconSize,
                  color: textMuted,
                ),
                tooltip: 'More options',
                constraints: BoxConstraints(
                  minWidth: actionSize,
                  minHeight: actionSize,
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
    );
  }

  Widget _buildLeadingThumbnail(VaultMaterialType type, double size) {
    final radius = BorderRadius.circular(isCompact ? 8 : 10);
    final path = material.filePath;
    if (type == VaultMaterialType.image &&
        path != null &&
        path.isNotEmpty &&
        File(path).existsSync()) {
      return ClipRRect(
        borderRadius: radius,
        child: Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: type.color.withValues(alpha: 0.14),
        borderRadius: radius,
      ),
      child: Icon(type.icon, color: type.color, size: isCompact ? 17 : 22),
    );
  }
}
