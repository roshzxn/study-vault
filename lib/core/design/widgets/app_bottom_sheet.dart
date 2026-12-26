import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/glass_quality_provider.dart';
import '../tokens/tokens.dart';

/// Flush-bottom Liquid Glass modal sheet with 28dp rounded top corners,
/// live BackdropFilter blur (respects [GlassQualityScope]), top specular rim,
/// slim grab handle, and built-in keyboard inset handling.
class AppBottomSheet extends StatelessWidget {
  final String? title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final bool isScrollable;
  final double maxHeightFactor;

  const AppBottomSheet({
    super.key,
    this.title,
    required this.child,
    this.trailing,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
    this.isScrollable = false,
    this.maxHeightFactor = 0.90,
  });

  static Future<T?> show<T>({
    required BuildContext context,
    String? title,
    required Widget child,
    Widget? trailing,
    bool isScrollControlled = true,
    bool isScrollable = true,
    double maxHeightFactor = 0.90,
    EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.md,
      AppSpacing.lg,
      AppSpacing.xl,
    ),
  }) {
    final isDark = AppColors.isDark(context);
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: isScrollControlled,
      enableDrag: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: isDark ? 0.54 : 0.36),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: AppBottomSheet(
          title: title,
          trailing: trailing,
          padding: padding,
          isScrollable: isScrollable,
          maxHeightFactor: maxHeightFactor,
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final quality = GlassQualityScope.of(context);
    final sepColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : AppColors.lightBorder.withValues(alpha: 0.72);
    final radius = const BorderRadius.vertical(
      top: Radius.circular(AppRadius.glassSheet),
    );
    final maxHeight = MediaQuery.sizeOf(context).height * maxHeightFactor;
    final sigma = quality == GlassQuality.solid
        ? 0.0
        : (quality == GlassQuality.frosted ? 15.0 : 30.0);

    final bgColor = quality == GlassQuality.solid
        ? (isDark ? AppColors.surface : AppColors.lightSurface)
        : (isDark ? const Color(0xD8121622) : const Color(0xE8F8FAFF));

    final contentWidget = isScrollable
        ? Flexible(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: padding,
              child: child,
            ),
          )
        : Padding(padding: padding, child: child);

    Widget sheet = Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: radius,
        border: Border(
          top: BorderSide(
            color: quality == GlassQuality.solid
                ? AppColors.adaptiveBorder(context)
                : AppColors.adaptiveGlassRimTop(context),
            width: 0.9,
          ),
        ),
        boxShadow: AppElevation.bottomSheet,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Grab Handle (iOS HIG specification)
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  width: 38,
                  height: 5,
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.28)
                        : Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(2.5),
                  ),
                ),
              ),

              // Header (optional)
              if (title != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.xs,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title!,
                          style: AppTypography.title.copyWith(
                            letterSpacing: -0.3,
                            fontWeight: FontWeight.w600,
                            color: AppColors.adaptiveTextPrimary(context),
                          ),
                        ),
                      ),
                      ?trailing,
                    ],
                  ),
                ),
                Divider(color: sepColor, height: 0.5, thickness: 0.5),
              ],

              contentWidget,
            ],
          ),
        ),
      ),
    );

    if (sigma > 0) {
      sheet = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: sheet,
      );
    }

    return ClipRRect(borderRadius: radius, child: sheet);
  }
}
