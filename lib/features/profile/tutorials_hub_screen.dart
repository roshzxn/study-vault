import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/core/tutorials/interactive_tour_controller.dart';
import 'package:study_vault/core/tutorials/tutorial_models.dart';
import 'package:study_vault/core/tutorials/tutorial_provider.dart';

/// Help & Tutorials hub accessible from Settings.
/// Lists all 8 guided feature tours with Start/Replay, global Skip All toggle,
/// and Reset All Tutorials.
class TutorialsHubScreen extends ConsumerWidget {
  const TutorialsHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tutState = ref.watch(tutorialProvider);
    final notifier = ref.read(tutorialProvider.notifier);
    final accent = PersonalizationScope.of(context).accent;
    final adaptiveAccent = accent.adaptive(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppGlassBackdrop(
      accentHint: adaptiveAccent,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppTopBar(
          title: 'Help & Tutorials',
          leading: Center(
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: AppGlassIconButton(
                icon: AppIcons.back,
                size: 36,
                iconSize: 18,
                tooltip: 'Back',
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/profile');
                  }
                },
              ),
            ),
          ),
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            AppDimensions.safeBottomClearance(context, extra: 28),
          ),
          children: [
            // Master Skip All toggle card
            AppGlassSurface(
              borderRadius: BorderRadius.circular(AppRadius.glassCard),
              squircle: true,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      tutState.skipAllTutorials
                          ? Icons.notifications_off_outlined
                          : Icons.tips_and_updates_outlined,
                      color: adaptiveAccent,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Skip All Auto-Tutorials',
                          style: AppTypography.body.copyWith(
                            color: textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tutState.skipAllTutorials
                              ? 'All in-app tips hidden. Replay any tour below.'
                              : 'Show subtle first-visit tips with Skip / Skip All.',
                          style: AppTypography.caption.copyWith(color: textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: tutState.skipAllTutorials,
                    activeThumbColor: adaptiveAccent,
                    onChanged: (val) => notifier.setSkipAll(val),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Quick actions row
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      notifier.skipAll();
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                        const SnackBar(content: Text('All tutorials skipped.')),
                      );
                    },
                    icon: const Icon(Icons.skip_next_rounded, size: 18),
                    label: const Text('Skip All'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textSecondary,
                      side: BorderSide(color: AppColors.adaptiveBorder(context)),
                      shape: RoundedRectangleBorder(borderRadius: AppRadius.button),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      notifier.resetAllTutorials();
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                        const SnackBar(content: Text('All tutorials reset.')),
                      );
                    },
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: const Text('Reset All'),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: AppRadius.button),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                'FEATURE GUIDES (${TutorialRegistry.allTours.length})',
                style: AppTypography.sectionHeader.copyWith(color: textSecondary),
              ),
            ),

            ...TutorialRegistry.allTours.map((tour) {
              final done = tutState.isCompleted(tour.id);
              final skipped = tutState.isSkipped(tour.id);
              final statusLabel = done
                  ? 'Done'
                  : (skipped ? 'Skipped' : 'New');
              final statusColor = done
                  ? AppColors.emerald
                  : (skipped ? AppColors.adaptiveTextMuted(context) : adaptiveAccent);

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppGlassSurface(
                  borderRadius: BorderRadius.circular(AppRadius.glassCard),
                  squircle: true,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  onTap: () => ref
                      .read(interactiveTourProvider.notifier)
                      .startTour(tour.id, navigate: (r) => context.go(r)),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accent.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(tour.id.icon, color: adaptiveAccent, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    tour.id.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.body.copyWith(
                                      color: textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${tour.subtitle} · ${tour.steps.length} steps',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(color: textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        CupertinoIcons.chevron_forward,
                        size: 16,
                        color: AppColors.adaptiveTextMuted(context),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
