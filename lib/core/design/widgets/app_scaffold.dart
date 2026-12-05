import 'package:flutter/material.dart';
import '../tokens/tokens.dart';
import 'app_bottom_navigation.dart';
import 'logout_dialog.dart';

/// Responsive scaffold supporting adaptive navigation:
/// - Bottom bar on mobile (< 600px)
/// - Navigation rail on tablet (600px - 1024px)
/// - Navigation sidebar on desktop (>= 1024px)
class AppScaffold extends StatelessWidget {
  final Widget body;
  final PreferredSizeWidget? topBar;
  final Widget? floatingActionButton;
  final int? navigationIndex;
  final ValueChanged<int>? onNavigationChanged;
  final VoidCallback? onAddTap;
  final VoidCallback? onAiTap;
  final List<AppNavigationItem> navigationItems;
  final Widget? customBottomBar;
  final Color? backgroundColor;

  const AppScaffold({
    super.key,
    required this.body,
    this.topBar,
    this.floatingActionButton,
    this.navigationIndex,
    this.onNavigationChanged,
    this.onAddTap,
    this.onAiTap,
    this.navigationItems = AppNavigationItem.defaultItems,
    this.customBottomBar,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = AppBreakpoints.isMobile(context);
    final hasNav = navigationIndex != null && onNavigationChanged != null;
    final scaffoldBg = backgroundColor ?? AppColors.adaptiveBackground(context);

    if (!hasNav && isMobile) {
      return Scaffold(
        backgroundColor: scaffoldBg,
        appBar: topBar,
        body: body,
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: customBottomBar,
      );
    }

    if (isMobile && hasNav) {
      final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

      return Scaffold(
        backgroundColor: scaffoldBg,
        extendBody: true,
        appBar: topBar,
        body: body,
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: !isKeyboardOpen
            ? (customBottomBar ??
                AppBottomNavigation(
                  currentIndex: navigationIndex!,
                  onTap: onNavigationChanged!,
                  onAddTap: onAddTap,
                  items: navigationItems,
                ))
            : null,
      );
    }

    // Tablet & Desktop: Adaptive Rail / Sidebar (Clean, restrained surfaces)
    final isDesktop = AppBreakpoints.isDesktop(context);
    final surfaceBg = AppColors.adaptiveSurface(context);
    final borderColor = AppColors.adaptiveBorder(context);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: topBar,
      floatingActionButton: floatingActionButton,
      body: Row(
        children: [
          Container(
            width: isDesktop
                ? AppDimensions.sidebarWidth
                : AppDimensions.navRailWidth,
            decoration: BoxDecoration(
              color: surfaceBg,
              border: Border(
                right: BorderSide(color: borderColor, width: 1.0),
              ),
            ),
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
                            color: AppColors.primary,
                            borderRadius: AppRadius.button,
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
                  Divider(color: borderColor, height: 1),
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
                            child: Material(
                              color: isSelected
                                  ? AppColors.primarySubtle
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              child: InkWell(
                                onTap: () => onNavigationChanged?.call(index),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: isSelected
                                        ? Border.all(
                                            color: AppColors.primary.withValues(alpha: 0.3),
                                            width: 1,
                                          )
                                        : null,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        isSelected
                                            ? item.activeIcon
                                            : item.icon,
                                        size: AppIcons.md,
                                        color: isSelected
                                            ? AppColors.primaryLight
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
                              ),
                            ),
                          );
                        } else {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: IconButton(
                              icon: Icon(
                                isSelected ? item.activeIcon : item.icon,
                                size: AppIcons.md,
                                color: isSelected
                                    ? AppColors.primaryLight
                                    : AppColors.adaptiveTextSecondary(context),
                              ),
                              tooltip: item.label,
                              onPressed: () => onNavigationChanged?.call(index),
                            ),
                          );
                        }
                      },
                    ),
                  ),

                  // Bottom Log Out Action in Desktop Sidebar & Tablet Rail
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: isDesktop
                        ? SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.destructive,
                                side: BorderSide(
                                  color: AppColors.destructive.withValues(alpha: 0.45),
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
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

          // Main Screen Content
          Expanded(
            child: Column(
              children: [
                if (topBar == null)
                  Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    decoration: BoxDecoration(
                      color: surfaceBg,
                      border: Border(
                        bottom: BorderSide(color: borderColor, width: 1.0),
                      ),
                    ),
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

                Expanded(child: body),
              ],
            ),
          ),
        ],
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
