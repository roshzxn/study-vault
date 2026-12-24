import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/theme/app_personalization_provider.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/app_glass_surface.dart';
import 'package:study_vault/core/tutorials/tutorial_targets.dart';

/// Visually integrated 48dp Liquid Glass search pill with optional trailing
/// workspace/period switcher button so the Home header stays ultra-compact.
class DashboardSearchBar extends StatelessWidget {
  final String hintText;
  final String? contextLabel;
  final VoidCallback? onContextTap;
  final bool isHistorical;

  const DashboardSearchBar({
    super.key,
    this.hintText = 'Search Study Vault...',
    this.contextLabel,
    this.onContextTap,
    this.isHistorical = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final isMobile = AppBreakpoints.isMobile(context);
    final separator = AppColors.adaptiveSeparator(context).withValues(alpha: isDark ? 0.55 : 0.45);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final secondarySurface = AppColors.adaptiveSurfaceSecondary(context);
    final accentColor = PersonalizationScope.of(context).accent.adaptive(context);
    final showContextPill = contextLabel != null &&
        contextLabel!.trim().isNotEmpty &&
        onContextTap != null;

    return AppGlassSurface(
      height: 48,
      pill: true,
      variant: AppGlassVariant.regular,
      padding: EdgeInsets.only(left: AppSpacing.md, right: showContextPill ? 6 : AppSpacing.md),
      shadows: AppElevation.glassCard(isDark),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => context.push('/search'),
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
                ],
              ),
            ),
          ),
          if (!isMobile && !showContextPill)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: secondarySurface,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: separator, width: 0.5),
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
          if (showContextPill) ...[
            Container(
              width: 0.8,
              height: 20,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              color: separator,
            ),
            ConstrainedBox(
              key: TutorialTargets.homePeriodPill,
              constraints: const BoxConstraints(maxWidth: 132),
              child: Material(
                color: isHistorical
                    ? AppColors.warning.withValues(alpha: isDark ? 0.22 : 0.14)
                    : (isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.05)),
                borderRadius: BorderRadius.circular(999),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onContextTap,
                  borderRadius: BorderRadius.circular(999),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isHistorical) ...[
                          const Icon(
                            Icons.history_rounded,
                            size: 13,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            contextLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption.copyWith(
                              color: isHistorical ? AppColors.warning : textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.unfold_more_rounded,
                          size: 14,
                          color: isHistorical ? AppColors.warning : textMuted,
                        ),
                      ],
                    ),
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
