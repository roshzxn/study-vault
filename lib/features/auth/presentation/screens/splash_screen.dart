import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:study_vault/features/onboarding/presentation/providers/onboarding_provider.dart';

/// Minimal Liquid Glass academic splash screen.
/// Initializes core session state and routes without artificial delays.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: AppAnimations.slow,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: AppAnimations.decelerate,
    );
    _animController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeApp();
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _initializeApp() async {
    try {
      final authRepo = ref.read(authRepositoryProvider);
      final currentUser = authRepo.getCurrentUser();
      final isAuthenticated = currentUser != null;

      if (!mounted) return;

      if (isAuthenticated) {
        final onboardingState = ref.read(onboardingProvider);
        if (onboardingState.isLoaded && !onboardingState.hasCompletedOnboarding) {
          context.go('/onboarding');
        } else {
          final startRoute = ref.read(appPersonalizationProvider).startTab.route;
          context.go(startRoute);
        }
      } else {
        context.go('/welcome');
      }
    } catch (_) {
      if (mounted) {
        context.go('/welcome');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final accent = PersonalizationScope.of(context).accent;

    return AppGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppGlassSurface(
                  width: 80,
                  height: 80,
                  borderRadius: BorderRadius.circular(22),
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
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xF2F5F7FF) : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Image.asset(
                        'assets/images/logo.png',
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => Center(
                          child: Icon(
                            Icons.auto_stories_rounded,
                            size: AppIcons.lg,
                            color: accent.adaptive(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                AppSpacing.v24,
                Text(
                  'Study Vault',
                  style: AppTypography.headline.copyWith(
                    color: AppColors.adaptiveTextPrimary(context),
                    letterSpacing: -0.5,
                  ),
                ),
                AppSpacing.v8,
                Text(
                  'Your academic workspace',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.adaptiveTextMuted(context),
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
