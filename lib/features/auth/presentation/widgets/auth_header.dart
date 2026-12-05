import 'package:flutter/material.dart';
import 'package:study_vault/core/design/design_system.dart';

/// Minimal academic brand header for authentication screens.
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showLogo) ...[
          Container(
            width: 64,
            height: 64,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F6FA),
              borderRadius: AppRadius.brLg,
              border: Border.all(
                color: AppColors.adaptiveBorder(context),
                width: 0.75,
              ),
            ),
            child: ClipRRect(
              borderRadius: AppRadius.brMd,
              child: Image.asset(
                'assets/images/logo.png',
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Center(
                  child: Icon(
                    AppIcons.subjectsActive,
                    size: 26,
                    color: AppColors.primary,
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

