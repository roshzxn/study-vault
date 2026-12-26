import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_personalization_provider.dart';
import '../tokens/tokens.dart';
import '../../tutorials/tutorial_targets.dart';
import 'app_glass_surface.dart';

/// Navigation item model representing a Study Vault core destination.
class AppNavigationItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final int? badgeCount;
  final bool isCentralAction;

  const AppNavigationItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    this.badgeCount,
    this.isCentralAction = false,
  });

  /// Classic 5-slot model: 1. Home, 2. Library, 3. Add, 4. Shared, 5. Profile
  static const List<AppNavigationItem> defaultItems = [
    AppNavigationItem(
      label: 'Home',
      icon: AppIcons.home,
      activeIcon: AppIcons.homeActive,
    ),
    AppNavigationItem(
      label: 'Library',
      icon: AppIcons.library_,
      activeIcon: AppIcons.libraryActive,
    ),
    AppNavigationItem(
      label: 'Add',
      icon: Icons.add_rounded,
      activeIcon: Icons.add_rounded,
      isCentralAction: true,
    ),
    AppNavigationItem(
      label: 'Shared',
      icon: AppIcons.shared,
      activeIcon: AppIcons.sharedActive,
    ),
    AppNavigationItem(
      label: 'Profile',
      icon: AppIcons.profile,
      activeIcon: AppIcons.profileActive,
    ),
  ];

  /// 5-slot primary mobile bottom navigation capsule with exact central '+' action:
  /// HOME | PLANNER | (+) | CALENDAR | TASKS
  static const List<AppNavigationItem> primaryMobileItems = [
    AppNavigationItem(
      label: 'Home',
      icon: CupertinoIcons.house,
      activeIcon: CupertinoIcons.house_fill,
    ),
    AppNavigationItem(
      label: 'Planner',
      icon: CupertinoIcons.square_grid_2x2,
      activeIcon: CupertinoIcons.square_grid_2x2_fill,
    ),
    AppNavigationItem(
      label: 'Add',
      icon: Icons.add_rounded,
      activeIcon: Icons.add_rounded,
      isCentralAction: true,
    ),
    AppNavigationItem(
      label: 'Calendar',
      icon: CupertinoIcons.calendar,
      activeIcon: CupertinoIcons.calendar,
    ),
    AppNavigationItem(
      label: 'Tasks',
      icon: CupertinoIcons.checkmark_circle,
      activeIcon: CupertinoIcons.checkmark_circle_fill,
    ),
  ];

  /// 8-destination navigation for Tablet & Desktop floating glass sidebar/rail.
  static const List<AppNavigationItem> primaryDesktopItems = [
    AppNavigationItem(
      label: 'Home',
      icon: AppIcons.home,
      activeIcon: AppIcons.homeActive,
    ),
    AppNavigationItem(
      label: 'Planner',
      icon: Icons.view_agenda_outlined,
      activeIcon: Icons.view_agenda_rounded,
    ),
    AppNavigationItem(
      label: 'Calendar',
      icon: Icons.calendar_month_outlined,
      activeIcon: Icons.calendar_month_rounded,
    ),
    AppNavigationItem(
      label: 'Tasks',
      icon: Icons.check_circle_outline_rounded,
      activeIcon: Icons.check_circle_rounded,
    ),
    AppNavigationItem(
      label: 'Vault',
      icon: Icons.folder_copy_outlined,
      activeIcon: Icons.folder_copy_rounded,
    ),
    AppNavigationItem(
      label: 'AI Assistant',
      icon: Icons.auto_awesome_outlined,
      activeIcon: Icons.auto_awesome_rounded,
    ),
    AppNavigationItem(
      label: 'Study Tools',
      icon: Icons.style_outlined,
      activeIcon: Icons.style_rounded,
    ),
    AppNavigationItem(
      label: 'Profile',
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
    ),
  ];
}

/// Floating iOS 26–inspired Liquid Glass navigation capsule.
///
/// Features:
/// - Inset 16dp horizontally, floating 12dp + safeBottom above the bottom edge.
/// - Live BackdropFilter blur (σ=30, honors GlassQualityScope) with diagonal specular rim.
/// - Smoothly gliding translucent active pill lens behind the selected tab.
/// - Luminous 48dp glass '+' orb seated flush inside the center slot.
/// - Preserves exact 5-slot center symmetry (`plusDx == width / 2`).
class AppBottomNavigation extends StatelessWidget {
  final int? currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback? onAddTap;
  final VoidCallback? onAddLongPress;
  final List<AppNavigationItem> items;

  const AppBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.onAddTap,
    this.onAddLongPress,
    this.items = AppNavigationItem.defaultItems,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isNarrow = screenWidth < 360;
    final isDark = AppColors.isDark(context);
    final prefs = PersonalizationScope.of(context);
    final showLabels = prefs.navLabels == NavBarLabelMode.iconsAndLabels;
    final accentColor = prefs.accent.adaptive(context);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final activeIdx = currentIndex;
    final showLens = activeIdx != null &&
        activeIdx >= 0 &&
        activeIdx < items.length &&
        !items[activeIdx].isCentralAction;

    final horizontalMargin = isNarrow ? 16.0 : AppDimensions.bottomNavFloatingMarginH;
    final capsuleHeight = showLabels
        ? AppDimensions.bottomNavLabeledHeight
        : AppDimensions.bottomNavCompactHeight;

    final bgColor = AppColors.adaptiveBackground(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            bgColor.withValues(alpha: 0.0),
            bgColor.withValues(alpha: isDark ? 0.72 : 0.65),
            bgColor.withValues(alpha: isDark ? 0.94 : 0.92),
          ],
          stops: const [0.0, 0.45, 1.0],
        ),
      ),
      child: Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalMargin,
        10,
        horizontalMargin,
        AppDimensions.bottomNavFloatingMarginBottom + bottomPadding,
      ),
      child: Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: AppGlassSurface(
            height: capsuleHeight,
            pill: true,
            variant: AppGlassVariant.chrome,
            useBlur: true,
            blurSigma: 32,
            borderWidth: 0.65,
            shadows: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.10),
                blurRadius: 24,
                spreadRadius: -4,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final slotWidth = constraints.maxWidth / items.length;
                final lensLeft = showLens ? activeIdx * slotWidth + 2 : 0.0;

                return Stack(
                  alignment: Alignment.center,
                  children: [
                    // Gliding accent-tinted Liquid Glass active pill lens
                    AnimatedPositioned(
                      duration: AppAnimations.spring,
                      curve: AppAnimations.appleEaseOut,
                      left: lensLeft,
                      width: slotWidth - 4,
                      top: 5,
                      bottom: 5,
                      child: AnimatedOpacity(
                        duration: AppAnimations.fast,
                        opacity: showLens ? 1.0 : 0.0,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: prefs.accent.primary.withValues(
                                alpha: isDark ? 0.18 : 0.11,
                              ),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.14)
                                    : Colors.white.withValues(alpha: 0.78),
                                width: 0.65,
                              ),
                              boxShadow: isDark
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: prefs.accent.primary.withValues(alpha: 0.12),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // 5-slot destination row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: List.generate(items.length, (index) {
                        final item = items[index];
                        final isSelected = showLens && activeIdx == index;

                        if (item.isCentralAction) {
                          final isPrimaryNav =
                              identical(items, AppNavigationItem.primaryMobileItems);
                          return Expanded(
                            child: Center(
                              child: _CentralGlassOrb(
                                key: isPrimaryNav ? TutorialTargets.navAddOrb : null,
                                isNarrow: isNarrow,
                                isDark: isDark,
                                gradient: prefs.accent.gradient,
                                glowColor: prefs.accent.primary,
                                onTap: () {
                                  HapticFeedback.mediumImpact();
                                  if (onAddTap != null) {
                                    onAddTap!();
                                  } else {
                                    onTap(index);
                                  }
                                },
                                onLongPress: onAddLongPress == null
                                    ? null
                                    : () {
                                        HapticFeedback.heavyImpact();
                                        onAddLongPress!();
                                      },
                              ),
                            ),
                          );
                        }

                        final inactiveColor = isDark
                            ? Colors.white.withValues(alpha: 0.62)
                            : const Color(0xFF4A5368);

                        final isPrimaryNav =
                            identical(items, AppNavigationItem.primaryMobileItems);
                        final GlobalKey? navKey = !isPrimaryNav
                            ? null
                            : switch (index) {
                                0 => TutorialTargets.navHome,
                                1 => TutorialTargets.navPlanner,
                                3 => TutorialTargets.navCalendar,
                                4 => TutorialTargets.navTasks,
                                _ => null,
                              };

                        return Expanded(
                          child: Semantics(
                            key: navKey,
                            button: true,
                            selected: isSelected,
                            label: item.label,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                onTap(index);
                              },
                              child: SizedBox(
                                height: capsuleHeight,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: showLabels ? 6 : 0,
                                    horizontal: 2,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AnimatedScale(
                                        scale: isSelected ? 1.06 : 1.0,
                                        duration: AppAnimations.fast,
                                        curve: AppAnimations.appleEaseOut,
                                        child: Icon(
                                          isSelected ? item.activeIcon : item.icon,
                                          size: showLabels
                                              ? (isNarrow ? 18.5 : 20)
                                              : (isNarrow ? 20.5 : 22),
                                          color: isSelected ? accentColor : inactiveColor,
                                        ),
                                      ),
                                      if (!showLabels) ...[
                                        const SizedBox(height: 3),
                                        AnimatedContainer(
                                          duration: AppAnimations.fast,
                                          curve: AppAnimations.appleEaseOut,
                                          width: isSelected ? 4 : 0,
                                          height: isSelected ? 4 : 0,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: accentColor,
                                          ),
                                        ),
                                      ] else ...[
                                        const SizedBox(height: 2),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            item.label,
                                            maxLines: 1,
                                            style: AppTypography.caption.copyWith(
                                              fontSize: isNarrow ? 9 : 10,
                                              fontWeight: isSelected
                                                  ? FontWeight.w600
                                                  : FontWeight.w500,
                                              letterSpacing: -0.1,
                                              height: 1.05,
                                              color: isSelected ? accentColor : inactiveColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _CentralGlassOrb extends StatefulWidget {
  final bool isNarrow;
  final bool isDark;
  final LinearGradient gradient;
  final Color glowColor;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _CentralGlassOrb({
    super.key,
    required this.isNarrow,
    required this.isDark,
    required this.gradient,
    required this.glowColor,
    required this.onTap,
    this.onLongPress,
  });

  @override
  State<_CentralGlassOrb> createState() => _CentralGlassOrbState();
}

class _CentralGlassOrbState extends State<_CentralGlassOrb> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final size = widget.isNarrow ? 38.0 : 40.0;

    return Tooltip(
      message: 'Create (hold for full menu)',
      child: Semantics(
        button: true,
        label: 'Create',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapUp: (_) {
            setState(() => _isPressed = false);
            widget.onTap();
          },
          onTapCancel: () => setState(() => _isPressed = false),
          onLongPress: widget.onLongPress == null
              ? null
              : () {
                  setState(() => _isPressed = false);
                  widget.onLongPress!();
                },
          child: AnimatedScale(
            scale: _isPressed ? 0.89 : 1.0,
            duration: const Duration(milliseconds: 200),
            curve: _isPressed ? Curves.easeOut : Curves.easeOutBack,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: widget.gradient,
                border: Border.all(
                  color: Colors.white.withValues(alpha: widget.isDark ? 0.36 : 0.62),
                  width: 0.85,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.glowColor.withValues(alpha: widget.isDark ? 0.36 : 0.28),
                    blurRadius: 12,
                    spreadRadius: -2,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Subtle top specular inner sheen
                  Positioned(
                    top: 2,
                    left: 5,
                    right: 5,
                    height: size * 0.40,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(size),
                          bottom: const Radius.circular(8),
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.32),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.add_rounded,
                    size: widget.isNarrow ? 21 : 23,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
