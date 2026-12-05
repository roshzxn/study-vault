import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../tokens/tokens.dart';

/// Authentic iOS Inset Grouped Card container.
/// Automatically places subtle indented hairline dividers between children.
class AppGroupedCard extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final Color? backgroundColor;
  final double dividerIndent;

  const AppGroupedCard({
    super.key,
    required this.children,
    this.margin,
    this.borderRadius,
    this.backgroundColor,
    this.dividerIndent = 54.0,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = borderRadius ?? BorderRadius.circular(16);
    final isDark = AppColors.isDark(context);
    final sepColor = AppColors.adaptiveSeparator(context).withValues(alpha: isDark ? 0.85 : 0.6);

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

    final borderSide = BorderSide(
      color: isDark
          ? const Color(0x1EFFFFFF)
          : AppColors.lightBorder.withValues(alpha: 0.55),
      width: 0.5,
    );

    final card = Material(
      color: backgroundColor ?? AppColors.adaptiveSurface(context),
      shape: RoundedRectangleBorder(
        borderRadius: effectiveRadius,
        side: borderSide,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: items,
      ),
    );

    if (margin != null) {
      return Padding(padding: margin!, child: card);
    }
    return card;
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
          color: iconBackgroundColor ?? (isDestructive ? AppColors.destructive : AppColors.primary),
          borderRadius: BorderRadius.circular(7),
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

    Widget trailingWidget = trailing ??
        (onTap != null && showChevron
            ? Icon(
                AppIcons.chevronRight,
                size: 16,
                color: AppColors.adaptiveTextMuted(context),
              )
            : const SizedBox.shrink());

    final isDark = AppColors.isDark(context);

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
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.body.copyWith(
                        fontWeight: FontWeight.w500,
                        fontSize: 15,
                        letterSpacing: -0.2,
                        color: isDestructive
                            ? (isDark ? AppColors.destructiveLight : AppColors.destructive)
                            : AppColors.adaptiveTextPrimary(context),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: AppTypography.caption.copyWith(
                          fontSize: 12,
                          color: AppColors.adaptiveTextMuted(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              trailingWidget,
            ],
          ),
        ),
      ),
    );
  }
}
