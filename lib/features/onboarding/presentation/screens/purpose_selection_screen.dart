import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/onboarding/presentation/providers/onboarding_provider.dart';
import 'package:study_vault/features/onboarding/presentation/widgets/onboarding_scaffold.dart';

/// Screen 1: Purpose selection with multi-select support for College, School, and Personal Learning.
class PurposeSelectionScreen extends ConsumerWidget {
  final VoidCallback onContinue;

  const PurposeSelectionScreen({
    super.key,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboarding = ref.watch(onboardingProvider);
    final notifier = ref.read(onboardingProvider.notifier);
    final hasSelection = onboarding.hasSelectedPurposes;

    return OnboardingScaffold(
      currentStep: OnboardingStep.purpose,
      errorMessage: onboarding.errorMessage,
      onDismissError: () => notifier.clearError(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSpacing.v16,

          // Header
          Text(
            'What are you organizing?',
            textAlign: TextAlign.center,
            style: AppTypography.display.copyWith(
              fontSize: 28,
              letterSpacing: -0.8,
            ),
          ),
          AppSpacing.v8,
          Text(
            'Choose the learning space that fits you.\nYou can add another space later.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.adaptiveTextSecondary(context),
              height: 1.45,
            ),
          ),

          AppSpacing.v32,

          // Purpose Cards (School, College, University, Other)
          _buildPurposeCard(
            context: context,
            purpose: OnboardingPurpose.school,
            title: OnboardingPurpose.school.title,
            description: OnboardingPurpose.school.description,
            icon: OnboardingPurpose.school.icon,
            isSelected: onboarding.isSchoolSelected,
            onTap: () => notifier.togglePurpose(OnboardingPurpose.school),
          ),
          AppSpacing.v12,

          _buildPurposeCard(
            context: context,
            purpose: OnboardingPurpose.college,
            title: OnboardingPurpose.college.title,
            description: OnboardingPurpose.college.description,
            icon: OnboardingPurpose.college.icon,
            isSelected: onboarding.isCollegeSelected,
            onTap: () => notifier.togglePurpose(OnboardingPurpose.college),
          ),
          AppSpacing.v12,

          _buildPurposeCard(
            context: context,
            purpose: OnboardingPurpose.university,
            title: OnboardingPurpose.university.title,
            description: OnboardingPurpose.university.description,
            icon: OnboardingPurpose.university.icon,
            isSelected: onboarding.isUniversitySelected,
            onTap: () => notifier.togglePurpose(OnboardingPurpose.university),
          ),
          AppSpacing.v12,

          _buildPurposeCard(
            context: context,
            purpose: OnboardingPurpose.other,
            title: OnboardingPurpose.other.title,
            description: OnboardingPurpose.other.description,
            icon: OnboardingPurpose.other.icon,
            isSelected: onboarding.isOtherSelected,
            onTap: () => notifier.togglePurpose(OnboardingPurpose.other),
          ),

          AppSpacing.v32,

          // Primary Continue Action
          AppButton.primary(
            text: 'Continue',
            onPressed: hasSelection ? onContinue : null,
          ),
          AppSpacing.v24,
        ],
      ),
    );
  }

  Widget _buildPurposeCard({
    required BuildContext context,
    required OnboardingPurpose purpose,
    required String title,
    required String description,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return AppCard(
      variant: isSelected ? AppCardVariant.selected : AppCardVariant.interactive,
      onTap: onTap,
      padding: AppSpacing.p20,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon badge with subtle background
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primary.withValues(alpha: 0.18)
                  : AppColors.adaptiveSurfaceSecondary(context),
              borderRadius: AppRadius.brMd,
              border: Border.all(
                color: isSelected
                    ? AppColors.primaryLight.withValues(alpha: 0.4)
                    : AppColors.adaptiveBorder(context),
              ),
            ),
            child: Icon(
              icon,
              size: AppIcons.lg,
              color: isSelected
                  ? AppColors.primaryLight
                  : AppColors.adaptiveTextSecondary(context),
            ),
          ),
          AppSpacing.h16,

          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title.copyWith(
                          color: AppColors.adaptiveTextPrimary(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (isSelected) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ],
                ),
                AppSpacing.v4,
                Text(
                  description,
                  style: AppTypography.bodySmall.copyWith(
                    color: isSelected
                        ? AppColors.adaptiveTextSecondary(context)
                        : AppColors.adaptiveTextMuted(context),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
