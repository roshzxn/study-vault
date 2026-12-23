import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../tokens/tokens.dart';
import 'app_glass_surface.dart';

/// Authentic iOS 26 Liquid Glass Inset Grouped Card container.
/// Automatically places subtle indented hairline dividers between children.
class AppGroupedCard extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final Color? backgroundColor;
  final double dividerIndent;
  final bool frosted;

  const AppGroupedCard({
    super.key,
    required this.children,
    this.margin,
    this.borderRadius,
    this.backgroundColor,
    this.dividerIndent = 54.0,
    this.frosted = false,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = borderRadius ?? BorderRadius.circular(20);
    final isDark = AppColors.isDark(context);
    final sepColor = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : AppColors.lightBorder.withValues(alpha: 0.72);

    final items = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(
          Padding(
            padding: EdgeInsets.only(left: dividerIndent),
            child: Divider(
              color: sepColor,
              height: 0.5,
              thickness: 0.5,
            ),
          ),
        );
      }
    }

    return AppGlassSurface(
      margin: margin,
      borderRadius: effectiveRadius,
      squircle: true,
      variant: AppGlassVariant.regular,
      useBlur: frosted,
      tintColor: backgroundColor,
      shadows: AppElevation.glassCard(isDark),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: items,
        ),
      ),
    );
  }
}

/// An individual row inside an [AppGroupedCard] following iOS Inset Grouped list conventions.
class AppGroupedTile extends StatelessWidget {
  final Widget? leading;
  final IconData? icon;
  final Color? iconColor;
  final Color? iconBackgroundColor;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;
  final bool isDestructive;

  const AppGroupedTile({
    super.key,
    this.leading,
    this.icon,
    this.iconColor,
    this.iconBackgroundColor,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.showChevron = true,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget? leadingWidget = leading;
    if (leadingWidget == null && icon != null) {
      leadingWidget = Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: iconBackgroundColor ??
              (isDestructive ? AppColors.destructive : AppColors.primary),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.25),
            width: 0.5,
          ),
        ),
        child: Center(
          child: Icon(
            icon,
            size: 16,
            color: iconColor ?? Colors.white,
          ),
        ),
      );
    }

    final trailingWidget = trailing ??
        (onTap != null && showChevron
            ? Icon(
                AppIcons.chevronRight,
                size: 16,
                color: AppColors.adaptiveTextMuted(context),
              )
            : const SizedBox.shrink());

    final isDark = AppColors.isDark(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap != null
            ? () {
                HapticFeedback.lightImpact();
                onTap!();
              }
            : null,
        splashFactory: NoSplash.splashFactory,
        highlightColor: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.04),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              if (leadingWidget != null) ...[
                leadingWidget,
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: AppTypography.body.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        letterSpacing: -0.2,
                        color: isDestructive ? AppColors.destructive : textPrimary,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: AppTypography.caption.copyWith(
                          fontSize: 12.5,
                          color: textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailingWidget,
            ],
          ),
        ),
      ),
    );
  }
}
