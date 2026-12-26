import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/app_glass_check_circle.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:study_vault/features/onboarding/presentation/providers/onboarding_provider.dart';
import 'package:study_vault/features/profile/presentation/providers/profile_provider.dart';
import 'package:study_vault/features/sharing/presentation/providers/sharing_providers.dart';
import 'package:study_vault/features/vault/presentation/providers/vault_provider.dart';
import 'package:study_vault/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:study_vault/features/notes/presentation/providers/notes_provider.dart';

/// Professional, enterprise-grade confirmation dialog for logging out of Study Vault.
/// Preserves offline-first local study data while allowing clean session termination
/// or optional local cache purging on shared/public university computers.
class LogoutConfirmationDialog extends ConsumerStatefulWidget {
  const LogoutConfirmationDialog({super.key});

  /// Displays the logout confirmation modal.
  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const LogoutConfirmationDialog(),
    );
  }

  @override
  ConsumerState<LogoutConfirmationDialog> createState() => _LogoutConfirmationDialogState();
}

class _LogoutConfirmationDialogState extends ConsumerState<LogoutConfirmationDialog> {
  bool _clearLocalCache = false;
  bool _isLoggingOut = false;

  Future<void> _handleLogout() async {
    setState(() => _isLoggingOut = true);

    try {
      // 1. Perform Auth Sign Out with optional cache purge
      await ref.read(authControllerProvider.notifier).signOut(
        clearLocalCache: _clearLocalCache,
      );

      // 2. Reset onboarding state
      try {
        await ref.read(onboardingProvider.notifier).resetOnboarding();
      } catch (e) {
        debugPrint('Logout reset onboarding note: $e');
      }

      // 3. Invalidate active user caches
      ref.invalidate(profileDataProvider);
      ref.invalidate(currentStudentProfileProvider);
      ref.invalidate(dashboardProvider);
      ref.invalidate(vaultProvider);
      ref.invalidate(allNotesProvider);

      if (mounted) {
        final snackBarBg = AppColors.adaptiveSurfaceSecondary(context);
        Navigator.of(context, rootNavigator: true).pop(true);
        context.go('/login');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Logged out of Study Vault successfully.'),
            backgroundColor: snackBarBg,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoggingOut = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error logging out: $e'),
            backgroundColor: AppColors.destructive,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final user = ref.watch(authRepositoryProvider).getCurrentUser();
    final isGuest = user == null;
    final profile = ref.watch(profileDataProvider).valueOrNull;
    final studentProfile = ref.watch(currentStudentProfileProvider).valueOrNull;

    final name = profile?['full_name'] ??
        user?.fullName ??
        (isGuest ? 'Guest Scholar' : 'Study Vault Scholar');
    final email = user?.email ?? 'Offline Guest Session';
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'S';

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xF21C1C1E) : const Color(0xFAFFFFFF),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : AppColors.lightBorder,
                width: 0.5,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 30,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              // Header Icon & Title
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.destructive.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.logout_rounded,
                      color: AppColors.destructive,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Log Out of Study Vault',
                          style: AppTypography.subtitle.copyWith(
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                            color: AppColors.adaptiveTextPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Are you sure you want to end your session?',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.adaptiveTextSecondary(context),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.lg),

              // Current Account Identity Box
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.adaptiveSurfaceSecondary(context),
                  borderRadius: AppRadius.card,
                  border: Border.all(color: AppColors.adaptiveBorder(context)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: isGuest ? AppColors.amber : AppColors.primary,
                      child: Text(
                        initial,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: AppColors.adaptiveTextPrimary(context),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (isGuest ? AppColors.amber : AppColors.emerald)
                                      .withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  isGuest ? 'Guest' : 'Online',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isGuest ? AppColors.amber : AppColors.emerald,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            studentProfile?.displayUsername ?? email,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.adaptiveTextSecondary(context),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.md),

              // Reassurance info banner
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm + 2),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: AppRadius.button,
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      size: 16,
                      color: AppColors.primaryLight,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Your study vault materials, notes, and academic structure remain safely preserved on this device.',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.adaptiveTextPrimary(context),
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Wipe Cache Checkbox (For Shared / University Computers)
              if (!isGuest) ...[
                const SizedBox(height: AppSpacing.sm),
                InkWell(
                  onTap: _isLoggingOut
                      ? null
                      : () => setState(() => _clearLocalCache = !_clearLocalCache),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                    child: Row(
                      children: [
                        AppGlassCheckCircle(
                          value: _clearLocalCache,
                          size: 20,
                          activeColor: AppColors.destructive,
                          semanticLabel: 'Wipe local copy on this device (public computer)',
                          onChanged: _isLoggingOut
                              ? null
                              : (v) => setState(() => _clearLocalCache = v),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Wipe local copy on this device (public computer)',
                            style: TextStyle(fontSize: 11.5, color: AppColors.adaptiveTextSecondary(context)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: AppSpacing.lg),

              // Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isLoggingOut ? null : () => Navigator.of(context).pop(false),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    child: Text('Cancel', style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.destructive,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                    ),
                    onPressed: _isLoggingOut ? null : _handleLogout,
                    icon: _isLoggingOut
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.logout_rounded, size: 16),
                    label: Text(
                      _isLoggingOut ? 'Logging Out...' : 'Log Out',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  ),
),
);
  }
}
