import 'package:flutter/cupertino.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';

/// Visually integrated iOS search entry bar for the Study Vault Dashboard.
class DashboardSearchBar extends StatelessWidget {
  final String hintText;

  const DashboardSearchBar({
    super.key,
    this.hintText = 'Search notes, PDFs, subjects...',
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final isMobile = AppBreakpoints.isMobile(context);
    final surfaceColor = AppColors.adaptiveSurface(context);
    final borderColor = AppColors.adaptiveSeparator(context).withValues(alpha: isDark ? 0.65 : 0.5);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final secondarySurface = AppColors.adaptiveSurfaceSecondary(context);
    final accentColor = isDark ? AppColors.primaryLight : AppColors.primary;

    return GestureDetector(
      onTap: () => context.push('/search'),
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: borderColor,
            width: 0.5,
          ),
        ),
        child: Row(
          children: [
            Icon(
              CupertinoIcons.search,
              color: accentColor,
              size: 19,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                hintText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body.copyWith(
                  color: textMuted,
                  fontSize: 14,
                ),
              ),
            ),
            if (!isMobile)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: secondarySurface,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: borderColor, width: 0.5),
                ),
                child: Text(
                  'Ctrl K',
                  style: TextStyle(
                    fontSize: 10,
                    color: textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
