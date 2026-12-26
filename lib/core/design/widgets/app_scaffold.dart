import 'package:flutter/material.dart';
import '../tokens/tokens.dart';
import 'app_bottom_navigation.dart';
import 'app_glass_backdrop.dart';
import 'app_glass_surface.dart';
import 'logout_dialog.dart';

/// Responsive Liquid Glass scaffold supporting adaptive navigation:
/// - Floating glass capsule on primary mobile tabs (< 600px, when [showMobileBottomNav] is true)
/// - Full-height clean body on secondary mobile routes (e.g. Vault, AI, Study Tools, Profile)
/// - Floating inset glass navigation rail on tablet (600px - 1024px)
/// - Floating inset glass sidebar on desktop (>= 1024px)
class AppScaffold extends StatelessWidget {
  final Widget body;
  final PreferredSizeWidget? topBar;
  final Widget? floatingActionButton;
  final int? navigationIndex;
  final ValueChanged<int>? onNavigationChanged;
  final VoidCallback? onAddTap;
  final VoidCallback? onAddLongPress;
  final VoidCallback? onAiTap;
  final List<AppNavigationItem> navigationItems;
  final Widget? customBottomBar;
  final Color? backgroundColor;
  final bool showMobileBottomNav;
  final Color? ambientAccentHint;

  const AppScaffold({
    super.key,
    required this.body,
    this.topBar,
    this.floatingActionButton,
    this.navigationIndex,
    this.onNavigationChanged,
    this.onAddTap,
    this.onAddLongPress,
    this.onAiTap,
    this.navigationItems = AppNavigationItem.defaultItems,
    this.customBottomBar,
    this.backgroundColor,
    this.showMobileBottomNav = true,
    this.ambientAccentHint,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = AppBreakpoints.isMobile(context);
    final hasNav = navigationIndex != null && onNavigationChanged != null;
    final scaffoldBg = backgroundColor ?? Colors.transparent;

    if (isMobile) {
      final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
      final shouldShowBar = hasNav && showMobileBottomNav && !isKeyboardOpen;

      return AppGlassBackdrop(
        accentHint: ambientAccentHint,
        child: Scaffold(
          backgroundColor: scaffoldBg,
          extendBody: shouldShowBar || customBottomBar != null,
          appBar: topBar,
          body: body,
          floatingActionButton: floatingActionButton,
          bottomNavigationBar: shouldShowBar
              ? (customBottomBar ??
                  AppBottomNavigation(
                    currentIndex: navigationIndex,
                    onTap: onNavigationChanged!,
                    onAddTap: onAddTap,
                    onAddLongPress: onAddLongPress,
                    items: navigationItems,
                  ))
              : (!hasNav ? customBottomBar : null),
        ),
      );
    }

    // Tablet & Desktop: Floating Inset Liquid Glass Rail / Sidebar
    final isDesktop = AppBreakpoints.isDesktop(context);
    final isDark = AppColors.isDark(context);

    return AppGlassBackdrop(
      accentHint: ambientAccentHint,
      child: Scaffold(
        backgroundColor: scaffoldBg,
        appBar: topBar,
        floatingActionButton: floatingActionButton,
        body: Row(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 0, 10),
              child: AppGlassSurface(
                width: isDesktop
                    ? AppDimensions.sidebarWidth
                    : AppDimensions.navRailWidth,
                borderRadius: BorderRadius.circular(24),
                variant: AppGlassVariant.chrome,
                useBlur: true,
                blurSigma: 26,
                shadows: AppElevation.floatingCapsule(isDark),
                child: SafeArea(
                  child: Column(
                    children: [
                      // App Brand Mark
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.lg,
                        ),
                        child: Row(
                          mainAxisAlignment: isDesktop
                              ? MainAxisAlignment.start
                              : MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF6B6EFF), Color(0xFF8B5CF6)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.35),
                                  width: 0.75,
                                ),
                                boxShadow: AppElevation.glassOrb(
                                  AppColors.primary,
                                  isDark,
                                ),
                              ),
                              child: const Icon(
                                Icons.auto_stories_rounded,
                                size: 19,
                                color: Colors.white,
                              ),
                            ),
                            if (isDesktop) ...[
                              AppSpacing.h12,
                              Text(
                                'Study Vault',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.4,
                                  color: AppColors.adaptiveTextPrimary(context),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Divider(
                        color: AppColors.adaptiveSeparator(context)
                            .withValues(alpha: isDark ? 0.5 : 0.65),
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                      ),
                      AppSpacing.v8,

                      // Navigation Links
                      Expanded(
                        child: ListView.builder(
                          itemCount: navigationItems.length,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                          ),
                          itemBuilder: (context, index) {
                            final item = navigationItems[index];
                            final isSelected = navigationIndex == index;

                            if (isDesktop) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: AppGlassSurface(
                                  borderRadius: BorderRadius.circular(14),
                                  variant: isSelected
                                      ? AppGlassVariant.elevated
                                      : AppGlassVariant.subtle,
                                  tintColor: isSelected
                                      ? AppColors.primary.withValues(
                                          alpha: isDark ? 0.24 : 0.14,
                                        )
                                      : Colors.transparent,
                                  borderColorOverride: isSelected
                                      ? AppColors.primaryLight.withValues(alpha: 0.45)
                                      : Colors.transparent,
                                  showInnerSheen: isSelected,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: 10,
                                  ),
                                  onTap: () => onNavigationChanged?.call(index),
                                  child: Row(
                                    children: [
                                      Icon(
                                        isSelected ? item.activeIcon : item.icon,
                                        size: AppIcons.md,
                                        color: isSelected
                                            ? AppColors.adaptivePrimary(context)
                                            : AppColors.adaptiveTextSecondary(context),
                                      ),
                                      AppSpacing.h12,
                                      Expanded(
                                        child: Text(
                                          item.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.bodySmall.copyWith(
                                            color: isSelected
                                                ? AppColors.adaptiveTextPrimary(context)
                                                : AppColors.adaptiveTextSecondary(context),
                                            fontWeight: isSelected
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            } else {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Center(
                                  child: Container(
                                    decoration: isSelected
                                        ? BoxDecoration(
                                            color: AppColors.primary.withValues(
                                              alpha: isDark ? 0.24 : 0.14,
                                            ),
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(
                                              color: AppColors.primaryLight.withValues(alpha: 0.4),
                                              width: 0.75,
                                            ),
                                          )
                                        : null,
                                    child: IconButton(
                                      icon: Icon(
                                        isSelected ? item.activeIcon : item.icon,
                                        size: AppIcons.md,
                                        color: isSelected
                                            ? AppColors.adaptivePrimary(context)
                                            : AppColors.adaptiveTextSecondary(context),
                                      ),
                                      tooltip: item.label,
                                      onPressed: () => onNavigationChanged?.call(index),
                                    ),
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ),

                      // Bottom Log Out Action
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: isDesktop
                            ? SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.destructive,
                                    backgroundColor: AppColors.destructive.withValues(alpha: 0.08),
                                    side: BorderSide(
                                      color: AppColors.destructive.withValues(alpha: 0.35),
                                    ),
                                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: () => LogoutConfirmationDialog.show(context),
                                  icon: const Icon(Icons.logout_rounded, size: 16),
                                  label: const Text(
                                    'Log Out',
                                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                  ),
                                ),
                              )
                            : IconButton(
                                icon: const Icon(Icons.logout_rounded, color: AppColors.destructive),
                                tooltip: 'Log Out',
                                onPressed: () => LogoutConfirmationDialog.show(context),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Main Screen Content
            Expanded(
              child: Column(
                children: [
                  if (topBar == null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                      child: AppGlassSurface(
                        height: 52,
                        borderRadius: BorderRadius.circular(18),
                        variant: AppGlassVariant.chrome,
                        useBlur: true,
                        blurSigma: 22,
                        shadows: AppElevation.subtle,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                        child: Row(
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: AppColors.studyModeAccent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Study Vault',
                                  style: AppTypography.caption.copyWith(
                                    color: AppColors.adaptiveTextSecondary(context),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  child: Text(
                                    '/',
                                    style: TextStyle(
                                      color: AppColors.adaptiveTextMuted(context),
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                Text(
                                  _getSectionTitle(navigationIndex),
                                  style: AppTypography.bodySmall.copyWith(
                                    color: AppColors.adaptiveTextPrimary(context),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            if (onAddTap != null) ...[
                              OutlinedButton.icon(
                                onPressed: onAddTap,
                                icon: const Icon(Icons.upload_file_rounded, size: 15),
                                label: const Text('Upload', style: TextStyle(fontSize: 12)),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                            ],
                            if (onAiTap != null) ...[
                              FilledButton.icon(
                                key: const ValueKey('desktop_top_ai_nav_button'),
                                onPressed: onAiTap,
                                icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                                label: const Text('Ask AI', style: TextStyle(fontSize: 12)),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                            ],
                            IconButton(
                              icon: const Icon(Icons.logout_rounded, color: AppColors.destructive, size: 19),
                              tooltip: 'Log Out of Study Vault',
                              onPressed: () => LogoutConfirmationDialog.show(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Expanded(child: body),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getSectionTitle(int? index) {
    if (index == null || index < 0 || index >= navigationItems.length) {
      return 'Overview';
    }
    return navigationItems[index].label;
  }
}
