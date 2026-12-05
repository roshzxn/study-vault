import 'package:flutter/material.dart';
import '../tokens/tokens.dart';

/// Compact indicator showing whether strict material-only Study Mode is active
/// and how many sources or subjects are currently scoped.
class StudyModeBadge extends StatelessWidget {
  final bool isStrictStudyMode;
  final int selectedMaterialCount;
  final String? subjectName;
  final VoidCallback? onTap;

  const StudyModeBadge({
    super.key,
    this.isStrictStudyMode = true,
    this.selectedMaterialCount = 0,
    this.subjectName,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final accentColor = isStrictStudyMode
        ? AppColors.studyModeAccent
        : AppColors.warning;

    final String label;
    if (!isStrictStudyMode) {
      label = 'General Mode';
    } else if (selectedMaterialCount > 0) {
      label = 'Study Mode • $selectedMaterialCount ${selectedMaterialCount == 1 ? 'source' : 'sources'}';
    } else if (subjectName != null && subjectName!.trim().isNotEmpty) {
      label = 'Study Mode • $subjectName';
    } else {
      label = 'Study Mode • Vault';
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: isDark ? 0.14 : 0.10),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.35),
              width: 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isStrictStudyMode
                    ? Icons.verified_user_outlined
                    : Icons.public_outlined,
                size: 13,
                color: accentColor,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: accentColor,
                  ),
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 2),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 14,
                  color: accentColor,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
