import 'package:flutter/material.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import '../../domain/models/models.dart';

/// Breadcrumb navigation component for deeply nested folder hierarchies.
class FolderBreadcrumbs extends StatelessWidget {
  final String rootLabel;
  final List<VaultFolder> breadcrumbs;
  final ValueChanged<String?> onSelectFolder;

  const FolderBreadcrumbs({
    super.key,
    required this.rootLabel,
    required this.breadcrumbs,
    required this.onSelectFolder,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          // Root Item
          InkWell(
            onTap: () => onSelectFolder(null),
            borderRadius: AppRadius.chip,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                children: [
                  Icon(Icons.home_outlined, size: 16, color: accent),
                  const SizedBox(width: 4),
                  Text(
                    rootLabel,
                    style: AppTypography.caption.copyWith(
                      color: breadcrumbs.isEmpty ? textPrimary : accent,
                      fontWeight: breadcrumbs.isEmpty ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Breadcrumb Trail
          for (int i = 0; i < breadcrumbs.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Icon(Icons.chevron_right_rounded, size: 16, color: textMuted),
            ),
            InkWell(
              onTap: i == breadcrumbs.length - 1
                  ? null
                  : () => onSelectFolder(breadcrumbs[i].id),
              borderRadius: AppRadius.chip,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  breadcrumbs[i].name,
                  style: AppTypography.caption.copyWith(
                    color: i == breadcrumbs.length - 1 ? textPrimary : accent,
                    fontWeight: i == breadcrumbs.length - 1 ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
