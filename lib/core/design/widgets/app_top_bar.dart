import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../tokens/tokens.dart';

/// Translucent academic top bar adhering to iOS HIG and Study Vault design tokens.
/// Features subtle frosted glass backdrop filter, iOS back chevron, and hairline border.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final Widget? titleWidget;
  final Widget? leading;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final bool showBottomBorder;
  final bool? centerTitle;
  final bool enableBlur;

  const AppTopBar({
    super.key,
    this.title,
    this.titleWidget,
    this.leading,
    this.actions,
    this.bottom,
    this.showBottomBorder = true,
    this.centerTitle,
    this.enableBlur = true,
  });

  @override
  Size get preferredSize => Size.fromHeight(
        AppDimensions.topBarHeight + (bottom?.preferredSize.height ?? 0.0),
      );

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final effectiveCenterTitle = centerTitle ?? canPop;
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final isDark = AppColors.isDark(context);

    final barContent = AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: effectiveCenterTitle,
      leading: leading ??
          (canPop
              ? IconButton(
                  icon: Icon(
                    AppIcons.back,
                    size: 20,
                    color: textPrimary,
                  ),
                  tooltip: 'Back',
                  splashRadius: 20,
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Navigator.of(context).maybePop();
                  },
                )
              : null),
      title: titleWidget ??
          (title != null
              ? Text(
                  title!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.title.copyWith(
                    letterSpacing: -0.3,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                )
              : null),
      actions: actions != null
          ? [
              ...actions!,
              AppSpacing.h8,
            ]
          : null,
      bottom: bottom,
    );

    final border = showBottomBorder
        ? Border(
            bottom: BorderSide(
              color: AppColors.adaptiveSeparator(context).withValues(alpha: isDark ? 0.7 : 0.65),
              width: 0.5,
            ),
          )
        : null;

    if (!enableBlur) {
      return Container(
        decoration: BoxDecoration(
          color: AppColors.adaptiveBackground(context),
          border: border,
        ),
        child: barContent,
      );
    }

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
        child: Container(
          decoration: BoxDecoration(
            color: (isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF9F9F9))
                .withValues(alpha: 0.82),
            border: border,
          ),
          child: barContent,
        ),
      ),
    );
  }
}
