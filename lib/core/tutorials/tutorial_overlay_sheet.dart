import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/theme/app_personalization_provider.dart';
import 'package:study_vault/core/design/theme/glass_quality_provider.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'interactive_tour_controller.dart';
import 'tutorial_models.dart';
import 'tutorial_provider.dart';

/// Compact Liquid Glass guided tour sheet with per-step navigation,
/// **Skip Tour**, and global **Skip All** opt-out.
class TutorialOverlaySheet extends ConsumerStatefulWidget {
  final TutorialTour tour;

  const TutorialOverlaySheet({super.key, required this.tour});

  /// Shows the guided tour modal for [tourId]. Returns once completed/skipped.
  static Future<void> show(
    BuildContext context,
    TutorialId tourId,
  ) {
    final tour = TutorialRegistry.byId(tourId);
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      builder: (_) => TutorialOverlaySheet(tour: tour),
    );
  }

  @override
  ConsumerState<TutorialOverlaySheet> createState() =>
      _TutorialOverlaySheetState();
}

class _TutorialOverlaySheetState extends ConsumerState<TutorialOverlaySheet> {
  int _stepIndex = 0;

  @override
  Widget build(BuildContext context) {
    final step = widget.tour.steps[_stepIndex];
    final total = widget.tour.steps.length;
    final isFirst = _stepIndex == 0;
    final isLast = _stepIndex == total - 1;
    final isDark = AppColors.isDark(context);
    final accent = PersonalizationScope.of(context).accent;
    final adaptiveAccent = accent.adaptive(context);
    final quality = GlassQualityScope.of(context);
    final sigma = quality == GlassQuality.solid
        ? 0.0
        : (quality == GlassQuality.frosted ? 14.0 : 28.0);
    final bg = quality == GlassQuality.solid
        ? (isDark ? AppColors.surface : AppColors.lightSurface)
        : (isDark ? const Color(0xDF131826) : const Color(0xEEF8FAFF));
    const radius = BorderRadius.vertical(top: Radius.circular(AppRadius.glassSheet));

    final inner = Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        border: Border(
          top: BorderSide(
            color: AppColors.adaptiveGlassRimTop(context),
            width: 0.85,
          ),
        ),
        boxShadow: AppElevation.bottomSheet,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.28)
                        : Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Top row: tour badge + Skip Tour / Skip All
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: accent.primary.withValues(alpha: isDark ? 0.20 : 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${widget.tour.id.title} · ${_stepIndex + 1}/$total',
                      style: AppTypography.caption.copyWith(
                        color: adaptiveAccent,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      foregroundColor: AppColors.adaptiveTextSecondary(context),
                    ),
                    onPressed: () {
                      ref.read(tutorialProvider.notifier).skipTour(widget.tour.id);
                      Navigator.of(context).pop();
                    },
                    child: const Text('Skip'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      foregroundColor: AppColors.adaptiveTextMuted(context),
                    ),
                    onPressed: () {
                      ref.read(tutorialProvider.notifier).skipAll();
                      final messenger = ScaffoldMessenger.maybeOf(context);
                      Navigator.of(context).pop();
                      messenger?.showSnackBar(
                        const SnackBar(
                          content: Text(
                            'All tutorials skipped. Replay anytime in Settings → Help & Tutorials.',
                          ),
                        ),
                      );
                    },
                    child: const Text('Skip All'),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Step progress dots
              Row(
                children: List.generate(total, (i) {
                  final active = i == _stepIndex;
                  return AnimatedContainer(
                    duration: AppAnimations.fast,
                    margin: const EdgeInsets.only(right: 6),
                    height: 4,
                    width: active ? 22 : 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      color: active
                          ? adaptiveAccent
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.18)
                              : Colors.black.withValues(alpha: 0.12)),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),

              // Content card
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: accent.gradient,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(step.icon, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.title,
                          style: AppTypography.title.copyWith(
                            color: AppColors.adaptiveTextPrimary(context),
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          step.description,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.adaptiveTextSecondary(context),
                            height: 1.45,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              if (step.tip != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: accent.primary.withValues(alpha: isDark ? 0.12 : 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: adaptiveAccent.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lightbulb_outline_rounded, size: 16, color: adaptiveAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          step.tip!,
                          style: AppTypography.caption.copyWith(
                            color: AppColors.adaptiveTextPrimary(context),
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),

              // Bottom actions
              Row(
                children: [
                  if (!isFirst)
                    OutlinedButton(
                      onPressed: () => setState(() => _stepIndex--),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.adaptiveTextPrimary(context),
                        side: BorderSide(color: AppColors.adaptiveBorder(context)),
                        shape: RoundedRectangleBorder(borderRadius: AppRadius.button),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      ),
                      child: const Text('Back'),
                    )
                  else
                    const SizedBox.shrink(),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: () {
                      if (isLast) {
                        ref.read(tutorialProvider.notifier).completeTour(widget.tour.id);
                        Navigator.of(context).pop();
                      } else {
                        setState(() => _stepIndex++);
                      }
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: accent.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: AppRadius.button),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    icon: Icon(
                      isLast ? Icons.check_rounded : Icons.arrow_forward_rounded,
                      size: 18,
                    ),
                    label: Text(isLast ? 'Got It' : 'Next'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    return ClipRRect(
      borderRadius: radius,
      child: sigma > 0
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: inner,
            )
          : inner,
    );
  }
}

/// Non-blocking inline first-visit tutorial prompt banner.
/// Renders nothing once the tour is completed/skipped or `Skip All` is active.
class TutorialInlineBanner extends ConsumerWidget {
  final TutorialId tourId;
  final String? promptLabel;

  const TutorialInlineBanner({
    super.key,
    required this.tourId,
    this.promptLabel,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(tutorialProvider);
    if (!state.shouldShowTour(tourId)) {
      return const SizedBox.shrink();
    }

    final isDark = AppColors.isDark(context);
    final accent = PersonalizationScope.of(context).accent;
    final adaptiveAccent = accent.adaptive(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: accent.primary.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: adaptiveAccent.withValues(alpha: 0.30),
          width: 0.85,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 290;
          final titleRow = Row(
            children: [
              Icon(tourId.icon, size: 17, color: adaptiveAccent),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => ref
                      .read(interactiveTourProvider.notifier)
                      .startTour(tourId, navigate: (r) => context.go(r)),
                  child: Text(
                    promptLabel ?? 'Quick tip: ${tourId.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.adaptiveTextPrimary(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          );

          final actions = [
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(0, 26),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                foregroundColor: adaptiveAccent,
              ),
              onPressed: () => ref
                  .read(interactiveTourProvider.notifier)
                  .startTour(tourId, navigate: (r) => context.go(r)),
              child: const Text('Start', style: TextStyle(fontSize: 12)),
            ),
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(0, 26),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                foregroundColor: AppColors.adaptiveTextMuted(context),
              ),
              onPressed: () => ref.read(tutorialProvider.notifier).skipTour(tourId),
              child: const Text('Skip', style: TextStyle(fontSize: 12)),
            ),
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(0, 26),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                foregroundColor: AppColors.adaptiveTextMuted(context),
              ),
              onPressed: () => ref.read(tutorialProvider.notifier).skipAll(),
              child: const Text('Skip All', style: TextStyle(fontSize: 12)),
            ),
          ];

          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                titleRow,
                const SizedBox(height: 4),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 4,
                  children: actions,
                ),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: titleRow),
              const SizedBox(width: 4),
              ...actions,
            ],
          );
        },
      ),
    );
  }
}
