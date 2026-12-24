import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';

/// Minimal Liquid Glass welcome choice screen shown before login so users
/// explicitly choose between signing in for cloud sync, creating an account,
/// or continuing offline as a guest.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = AppColors.isDark(context);
    final accent = PersonalizationScope.of(context).accent;
    final adaptiveAccent = accent.adaptive(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);

    return AppGlassBackdrop(
      accentHint: adaptiveAccent,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // App icon mark
                    Center(
                      child: AppGlassSurface(
                        width: 78,
                        height: 78,
                        borderRadius: BorderRadius.circular(22),
                        variant: AppGlassVariant.elevated,
                        useBlur: true,
                        blurSigma: 22,
                        borderWidth: 0.9,
                        padding: const EdgeInsets.all(10),
                        tintColor: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.white.withValues(alpha: 0.80),
                        shadows: [
                          BoxShadow(
                            color: accent.primary
                                .withValues(alpha: isDark ? 0.28 : 0.16),
                            blurRadius: 28,
                            offset: const Offset(0, 10),
                          ),
                        ],
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xF2F5F7FF)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: Image.asset(
                              'assets/images/logo.png',
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => Icon(
                                Icons.auto_stories_rounded,
                                size: 32,
                                color: adaptiveAccent,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    Text(
                      'Study Vault',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your offline-first academic companion.\nChoose how you’d like to start.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.45,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 36),

                    // Option 1: Sign in to Sync
                    AppButton.primary(
                      text: 'Sign in to Sync',
                      icon: const Icon(Icons.login_rounded, size: 19, color: Colors.white),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        context.go('/login');
                      },
                    ),
                    const SizedBox(height: 12),

                    // Option 2: Create Account
                    AppButton.secondary(
                      text: 'Create Account',
                      icon: Icon(Icons.person_add_outlined, size: 19, color: textPrimary),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        context.go('/signup');
                      },
                    ),
                    const SizedBox(height: 18),

                    // Option 3: Continue Offline as Guest
                    TextButton.icon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        ref.read(guestModeProvider.notifier).state = true;
                        final startRoute =
                            ref.read(appPersonalizationProvider).startTab.route;
                        context.go(startRoute);
                      },
                      icon: Icon(Icons.offline_pin_outlined, size: 18, color: adaptiveAccent),
                      label: Text(
                        'Continue Offline as Guest',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: adaptiveAccent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'All notes & PDFs stay safely on this device. Sign in anytime to back up to the cloud.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: textMuted,
                      ),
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
