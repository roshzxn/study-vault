import 'package:flutter/material.dart';
import 'package:study_vault/core/design/design_system.dart';

/// Minimal Liquid Glass academic brand header for authentication screens.
class AuthHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool showLogo;

  const AuthHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.showLogo = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final accent = PersonalizationScope.of(context).accent;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showLogo) ...[
          AppGlassSurface(
            width: 72,
            height: 72,
            borderRadius: BorderRadius.circular(20),
            variant: AppGlassVariant.elevated,
            useBlur: true,
            blurSigma: 22,
            borderWidth: 1.0,
            padding: const EdgeInsets.all(10),
            tintColor: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.white.withValues(alpha: 0.80),
            shadows: [
              BoxShadow(
                color: accent.primary.withValues(alpha: isDark ? 0.30 : 0.16),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xF2F5F7FF) : Colors.transparent,
                borderRadius: BorderRadius.circular(13),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/images/logo.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Center(
                    child: Icon(
                      AppIcons.subjectsActive,
                      size: 28,
                      color: accent.adaptive(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
          AppSpacing.v16,
        ],
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppTypography.headline.copyWith(
            color: AppColors.adaptiveTextPrimary(context),
            letterSpacing: -0.5,
          ),
        ),
        AppSpacing.v8,
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.adaptiveTextSecondary(context),
          ),
        ),
      ],
    );
  }
}
