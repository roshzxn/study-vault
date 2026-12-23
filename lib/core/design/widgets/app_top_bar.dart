import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/glass_quality_provider.dart';
import '../tokens/tokens.dart';
import 'app_glass_icon_button.dart';

/// Translucent Liquid Glass top bar adhering to iOS 26 aesthetics.
/// Honors [GlassQualityScope] (`liquid` / `frosted` / `solid`).
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final Widget? titleWidget;
  final Widget? leading;
  final double? leadingWidth;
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
    this.leadingWidth,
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
    final quality = GlassQualityScope.of(context);

    final barContent = AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: effectiveCenterTitle,
      leading: leading ??
          (canPop
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: AppGlassIconButton(
                      icon: AppIcons.back,
                      size: 36,
                      iconSize: 18,
                      tooltip: 'Back',
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        Navigator.of(context).maybePop();
                      },
                    ),
                  ),
                )
              : null),
      leadingWidth: leadingWidth ?? (leading != null ? null : (canPop ? 56 : null)),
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
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppColors.lightBorder.withValues(alpha: 0.72),
              width: 0.6,
            ),
          )
        : null;

    if (!enableBlur || quality == GlassQuality.solid) {
      return Container(
        decoration: BoxDecoration(
          color: AppColors.adaptiveBackground(context),
          border: border,
        ),
        child: barContent,
      );
    }

    final sigma = quality == GlassQuality.frosted ? 14.0 : 28.0;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.adaptiveGlassChrome(context),
            border: border,
          ),
          child: barContent,
        ),
      ),
    );
  }
}
