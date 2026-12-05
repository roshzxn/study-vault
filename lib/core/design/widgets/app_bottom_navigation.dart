import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../tokens/tokens.dart';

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

  /// 5-slot primary mobile bottom navigation bar with exact central '+' Create action:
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
      activeIcon: CupertinoIcons.calendar_today,
    ),
    AppNavigationItem(
      label: 'Tasks',
      icon: CupertinoIcons.checkmark_circle,
      activeIcon: CupertinoIcons.checkmark_circle_fill,
    ),
  ];

  /// 8-destination navigation for Tablet & Desktop sidebar/rail aligned with mobile sections:
  /// Home, Planner, Calendar, Tasks, Vault, AI Assistant, Study Tools, Profile.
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

/// Precision floating navigation bar for Study Vault adhering to Appllama Anti-slop Laws.
/// - Restrained obsidian surface with specular hairline border.
/// - Diffuse black ambient shadow (no neon purple halos).
/// - 0.96 scale touch feedback on central action with haptic punctuation.
/// - Tabular labels and crisp single-accent selection indicator.
class AppBottomNavigation extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback? onAddTap;
  final List<AppNavigationItem> items;

  const AppBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.onAddTap,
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
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final sepColor = AppColors.adaptiveSeparator(context).withValues(alpha: isDark ? 0.85 : 0.75);
    final barHeight = AppDimensions.bottomNavHeight + bottomPadding;
    const protrudeHeight = 14.0;

    return SizedBox(
      height: barHeight + protrudeHeight,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: barHeight,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xDC13161F)
                        : const Color(0xECF9FAFD),
                    border: Border(
                      top: BorderSide(color: sepColor, width: 0.75),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
                        blurRadius: 16,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 6,
            right: 6,
            bottom: bottomPadding,
            height: AppDimensions.bottomNavHeight + protrudeHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(items.length, (index) {
                final item = items[index];
                final isSelected = currentIndex == index && !item.isCentralAction;

                if (item.isCentralAction) {
                  return Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: EdgeInsets.only(top: isNarrow ? 2 : 0),
                        child: _CentralActionButton(
                          isNarrow: isNarrow,
                          ringColor: isDark
                              ? AppColors.surface
                              : AppColors.lightSurface,
                          onTap: () {
                            HapticFeedback.mediumImpact();
                            if (onAddTap != null) {
                              onAddTap!();
                            } else {
                              onTap(index);
                            }
                          },
                        ),
                      ),
                    ),
                  );
                }

                final activeColor = AppColors.adaptivePrimary(context);
                final inactiveColor = AppColors.adaptiveTextMuted(context);

                return Expanded(
                  child: SizedBox(
                    height: AppDimensions.bottomNavHeight,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onTap(index);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedScale(
                              scale: isSelected ? 1.08 : 1.0,
                              duration: AppAnimations.fast,
                              curve: AppAnimations.appleEaseOut,
                              child: Icon(
                                isSelected ? item.activeIcon : item.icon,
                                size: isNarrow ? 21 : 23,
                                color: isSelected ? activeColor : inactiveColor,
                              ),
                            ),
                            const SizedBox(height: 3),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                item.label,
                                maxLines: 1,
                                style: AppTypography.caption.copyWith(
                                  fontSize: isNarrow ? 10.0 : 11.0,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                  letterSpacing: -0.1,
                                  color: isSelected ? activeColor : inactiveColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _CentralActionButton extends StatefulWidget {
  final bool isNarrow;
  final Color ringColor;
  final VoidCallback onTap;

  const _CentralActionButton({
    required this.isNarrow,
    required this.ringColor,
    required this.onTap,
  });

  @override
  State<_CentralActionButton> createState() => _CentralActionButtonState();
}

class _CentralActionButtonState extends State<_CentralActionButton>
    with SingleTickerProviderStateMixin {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final size = widget.isNarrow ? 50.0 : 54.0;

    return Tooltip(
      message: 'Create note, folder, material or quiz',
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
          child: AnimatedScale(
            scale: _isPressed ? 0.90 : 1.0,
            duration: const Duration(milliseconds: 220),
            curve: _isPressed ? Curves.easeOut : Curves.easeOutBack,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: widget.ringColor,
                  width: 3.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.38),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(
                Icons.add_rounded,
                size: widget.isNarrow ? 26 : 28,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
