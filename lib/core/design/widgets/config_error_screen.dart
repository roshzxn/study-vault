import 'package:flutter/material.dart';
import '../tokens/tokens.dart';

/// Professional error screen displayed when essential production configuration is missing.
class ConfigErrorScreen extends StatelessWidget {
  final String missingKey;

  const ConfigErrorScreen({super.key, required this.missingKey});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.security_update_warning_rounded,
                color: AppColors.error,
                size: 64,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Configuration Error',
                style: AppTypography.headline.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'The application is missing essential production keys to operate. Please contact your administrator or check your build configuration.',
                textAlign: TextAlign.center,
                style: AppTypography.body.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.xl),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSecondary,
                  borderRadius: AppRadius.card,
                  border: AppBorders.allSubtle,
                ),
                child: Text(
                  'Missing Key: $missingKey',
                  style: AppTypography.caption.copyWith(
                    fontFamily: 'monospace',
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
