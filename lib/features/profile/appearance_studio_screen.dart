import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/theme/app_personalization_provider.dart';
import 'package:study_vault/core/design/theme/glass_quality_provider.dart';
import 'package:study_vault/core/design/theme/theme_provider.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/dashboard/presentation/widgets/customize_home_sheet.dart';

/// Full-screen iOS 26–inspired Appearance & Personalization Studio
/// with live interactive preview of Theme, Glass Quality, Accent Tint,
/// Wallpaper Mood, Text Size, Floating Nav Labels, Start Tab, and '+' action.
class AppearanceStudioScreen extends ConsumerWidget {
  const AppearanceStudioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPersonalizationProvider);
    final prefsNotifier = ref.read(appPersonalizationProvider.notifier);
    final themeMode = ref.watch(themeModeProvider);
    final glassQuality = ref.watch(glassQualityProvider);
    final isDark = AppColors.isDark(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final accentColor = prefs.accent.adaptive(context);

    return AppGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppTopBar(
          title: 'Appearance Studio',
          centerTitle: true,
          leading: Center(
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: AppGlassIconButton(
                icon: CupertinoIcons.chevron_back,
                size: 36,
                iconSize: 18,
                tooltip: 'Back',
                onPressed: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    context.go('/profile');
                  }
                },
              ),
            ),
          ),
        ),
        body: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppDimensions.bottomNavClearance(context),
          ),
          children: [
            // Live Mini Preview Card
            _LivePreviewCard(
              prefs: prefs,
              glassQuality: glassQuality,
              isDark: isDark,
            ),
            const SizedBox(height: AppSpacing.lg),

            // 1. Theme & Glass Material
            Text(
              'THEME & GLASS',
              style: AppTypography.sectionHeader.copyWith(color: textSecondary),
            ),
            const SizedBox(height: 8),
            AppCard.standard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Appearance',
                    style: AppTypography.caption.copyWith(
                      color: textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppSegmentedControl.fromLabels<ThemeMode>(
                    groupValue: themeMode,
                    labels: const {
                      ThemeMode.dark: 'Dark',
                      ThemeMode.light: 'Light',
                      ThemeMode.system: 'System',
                    },
                    onValueChanged: (mode) {
                      if (mode != null) {
                        HapticFeedback.selectionClick();
                        ref.read(themeModeProvider.notifier).setThemeMode(mode);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Glass Material',
                    style: AppTypography.caption.copyWith(
                      color: textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppSegmentedControl.fromLabels<GlassQuality>(
                    groupValue: glassQuality,
                    labels: {
                      for (final q in GlassQuality.values) q: q.label,
                    },
                    onValueChanged: (q) {
                      if (q != null) {
                        HapticFeedback.selectionClick();
                        ref.read(glassQualityProvider.notifier).setQuality(q);
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // 2. Accent Tint
            Text(
              'ACCENT COLOR',
              style: AppTypography.sectionHeader.copyWith(color: textSecondary),
            ),
            const SizedBox(height: 8),
            AppCard.standard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minWidth: constraints.maxWidth),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          spacing: 10,
                          children: AppAccentPreset.values.map((preset) {
                      final selected = prefs.accent == preset;
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          prefsNotifier.setAccent(preset);
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: AppAnimations.fast,
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                gradient: preset.gradient,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected
                                      ? (isDark ? Colors.white : textPrimary)
                                      : Colors.white.withValues(alpha: 0.25),
                                  width: selected ? 2.5 : 1.0,
                                ),
                                boxShadow: selected
                                    ? [
                                        BoxShadow(
                                          color: preset.primary.withValues(alpha: 0.45),
                                          blurRadius: 12,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: selected
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 20,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              preset.label,
                              style: AppTypography.caption.copyWith(
                                fontSize: 10.5,
                                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                color: selected ? textPrimary : textSecondary,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // 3. Ambient Wallpaper Mood
            Text(
              'WALLPAPER MOOD',
              style: AppTypography.sectionHeader.copyWith(color: textSecondary),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: AppWallpaperMood.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final mood = AppWallpaperMood.values[idx];
                  final selected = prefs.mood == mood;
                  final swatches = mood.previewSwatches(isDark);
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      prefsNotifier.setMood(mood);
                    },
                    child: AnimatedContainer(
                      duration: AppAnimations.fast,
                      width: 82,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: swatches,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected
                              ? accentColor
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.14)
                                  : Colors.black.withValues(alpha: 0.08)),
                          width: selected ? 2.2 : 0.9,
                        ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: accentColor.withValues(alpha: 0.30),
                                  blurRadius: 12,
                                ),
                              ]
                            : null,
                      ),
                      child: Stack(
                        children: [
                          if (selected)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: accentColor,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  size: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.vertical(
                                  bottom: Radius.circular(16),
                                ),
                                color: (isDark ? Colors.black : Colors.white)
                                    .withValues(alpha: isDark ? 0.35 : 0.55),
                              ),
                              child: Text(
                                mood.label,
                                textAlign: TextAlign.center,
                                style: AppTypography.caption.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // 4. Text Size
            Text(
              'TEXT SIZE',
              style: AppTypography.sectionHeader.copyWith(color: textSecondary),
            ),
            const SizedBox(height: 8),
            AppCard.standard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSegmentedControl.fromLabels<AppTextScalePreset>(
                    groupValue: prefs.textScale,
                    labels: {
                      for (final s in AppTextScalePreset.values) s: s.label,
                    },
                    onValueChanged: (s) {
                      if (s != null) {
                        HapticFeedback.selectionClick();
                        prefsNotifier.setTextScale(s);
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // 5. Navigation & Quick Create Behavior
            Text(
              'NAVIGATION & QUICK CREATE',
              style: AppTypography.sectionHeader.copyWith(color: textSecondary),
            ),
            const SizedBox(height: 8),
            AppCard.standard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Floating Bottom Bar',
                    style: AppTypography.caption.copyWith(
                      color: textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppSegmentedControl.fromLabels<NavBarLabelMode>(
                    groupValue: prefs.navLabels,
                    labels: {
                      for (final m in NavBarLabelMode.values) m: m.label,
                    },
                    onValueChanged: (m) {
                      if (m != null) {
                        HapticFeedback.selectionClick();
                        prefsNotifier.setNavLabels(m);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Opening Tab',
                    style: AppTypography.caption.copyWith(
                      color: textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppSegmentedControl.fromLabels<StartTabOption>(
                    groupValue: prefs.startTab,
                    labels: {
                      for (final t in StartTabOption.values) t: t.label,
                    },
                    onValueChanged: (t) {
                      if (t != null) {
                        HapticFeedback.selectionClick();
                        prefsNotifier.setStartTab(t);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Center + Button Tap',
                    style: AppTypography.caption.copyWith(
                      color: textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Long-press + anytime to open the full creation menu.',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.adaptiveTextMuted(context),
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: CreateButtonAction.values.map((action) {
                      final selected = prefs.createAction == action;
                      return ChoiceChip(
                        shape: const StadiumBorder(),
                        label: Text(action.label),
                        selected: selected,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          prefsNotifier.setCreateAction(action);
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // 6. Home Dashboard Shortcut
            AppCard.interactive(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: () => CustomizeHomeSheet.show(context),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.dashboard_customize_rounded, size: 19, color: accentColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Customize Home Layout',
                          style: AppTypography.body.copyWith(
                            fontWeight: FontWeight.w600,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          'Header style, card order, auto-hide & quick actions',
                          style: AppTypography.caption.copyWith(color: textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: textSecondary),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // 7. Reset Appearance
            Center(
              child: TextButton.icon(
                onPressed: () async {
                  final ok = await AppModal.confirmCupertino(
                    context: context,
                    title: 'Reset Appearance?',
                    message:
                        'Restore default Indigo accent, Aurora mood, Normal text size, labeled nav bar, and Home start tab?',
                    confirmText: 'Reset',
                    isDestructive: true,
                  );
                  if (ok) {
                    await prefsNotifier.resetAll();
                    await ref.read(glassQualityProvider.notifier).setQuality(GlassQuality.liquid);
                  }
                },
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('Reset Appearance to Default'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LivePreviewCard extends StatelessWidget {
  final AppPersonalization prefs;
  final GlassQuality glassQuality;
  final bool isDark;

  const _LivePreviewCard({
    required this.prefs,
    required this.glassQuality,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final swatches = prefs.mood.previewSwatches(isDark);
    final accent = prefs.accent.adaptive(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final showLabels = prefs.navLabels == NavBarLabelMode.iconsAndLabels;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: swatches,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.white.withValues(alpha: 0.8),
          width: 0.9,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Good morning',
                        style: AppTypography.caption.copyWith(
                          color: textMuted,
                          fontSize: 10.5,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppColors.emerald,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Scholar',
                    style: AppTypography.title.copyWith(
                      color: textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  gradient: prefs.accent.gradient,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Text(
                    'S',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AppGlassSurface(
            borderRadius: BorderRadius.circular(14),
            variant: AppGlassVariant.regular,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 16, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${prefs.accent.label} • ${prefs.mood.label} • ${glassQuality.label}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    prefs.textScale.label,
                    style: TextStyle(
                      color: accent,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          AppGlassSurface(
            height: 44,
            pill: true,
            variant: AppGlassVariant.chrome,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _MiniNavItem(icon: CupertinoIcons.house_fill, label: 'Home', active: true, color: accent, showLabel: showLabels),
                _MiniNavItem(icon: CupertinoIcons.square_grid_2x2, label: 'Plan', active: false, color: textMuted, showLabel: showLabels),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    gradient: prefs.accent.gradient,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.add_rounded, size: 17, color: Colors.white),
                ),
                _MiniNavItem(icon: CupertinoIcons.calendar, label: 'Cal', active: false, color: textMuted, showLabel: showLabels),
                _MiniNavItem(icon: CupertinoIcons.checkmark_circle, label: 'Tasks', active: false, color: textMuted, showLabel: showLabels),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color color;
  final bool showLabel;

  const _MiniNavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.color,
    required this.showLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: showLabel ? 14 : 17, color: color),
        if (showLabel)
          Text(
            label,
            style: TextStyle(
              fontSize: 8.5,
              color: color,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
      ],
    );
  }
}
