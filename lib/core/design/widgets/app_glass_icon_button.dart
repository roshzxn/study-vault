import 'package:flutter/material.dart';
import '../tokens/tokens.dart';
import 'app_glass_surface.dart';

/// Circular frosted Liquid Glass icon button with specular rim, haptic press scale,
/// and optional notification badge dot/count.
class AppGlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final double iconSize;
  final Color? iconColor;
  final Color? tintColor;
  final int badgeCount;
  final bool showBadgeDot;
  final bool useBlur;

  const AppGlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 40.0,
    this.iconSize = 20.0,
    this.iconColor,
    this.tintColor,
    this.badgeCount = 0,
    this.showBadgeDot = false,
    this.useBlur = false,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = iconColor ?? AppColors.adaptiveTextPrimary(context);
    final hasBadge = badgeCount > 0 || showBadgeDot;

    Widget button = AppGlassSurface(
      pill: true,
      width: size,
      height: size,
      variant: AppGlassVariant.elevated,
      useBlur: useBlur,
      blurSigma: 20,
      tintColor: tintColor,
      borderWidth: 0.85,
      pressedScale: 0.91,
      onTap: onPressed,
      shadows: AppElevation.subtle,
      child: Center(
        child: Icon(
          icon,
          size: iconSize,
          color: onPressed == null
              ? effectiveColor.withValues(alpha: 0.45)
              : effectiveColor,
        ),
      ),
    );

    if (hasBadge) {
      button = Stack(
        clipBehavior: Clip.none,
        children: [
          button,
          Positioned(
            top: -1,
            right: -1,
            child: IgnorePointer(
              child: Container(
                padding: badgeCount > 0
                    ? const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5)
                    : null,
                width: badgeCount > 0 ? null : 9,
                height: badgeCount > 0 ? 17 : 9,
                constraints: badgeCount > 0
                    ? const BoxConstraints(minWidth: 17)
                    : null,
                decoration: BoxDecoration(
                  color: AppColors.destructive,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: AppColors.adaptiveBackground(context),
                    width: 1.5,
                  ),
                ),
                child: badgeCount > 0
                    ? Center(
                        child: Text(
                          badgeCount > 99 ? '99+' : '$badgeCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            height: 1.0,
                          ),
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ],
      );
    }

    if (tooltip != null && tooltip!.isNotEmpty) {
      button = Tooltip(message: tooltip!, child: button);
    }

    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: tooltip,
      child: button,
    );
  }
}
