import 'dart:ui';
import 'package:flutter/material.dart';
import '../tokens/tokens.dart';

/// Draggable modal bottom sheet container with grab handle and frosted glass surface.
class AppBottomSheet extends StatelessWidget {
  final String? title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const AppBottomSheet({
    super.key,
    this.title,
    required this.child,
    this.trailing,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
  });

  static Future<T?> show<T>({
    required BuildContext context,
    String? title,
    required Widget child,
    Widget? trailing,
    bool isScrollControlled = true,
    EdgeInsetsGeometry padding = const EdgeInsets.all(AppSpacing.xl),
  }) {
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: isScrollControlled,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.48),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: AppBottomSheet(
          title: title,
          trailing: trailing,
          padding: padding,
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final sepColor = AppColors.adaptiveSeparator(context).withValues(alpha: 0.7);

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xF0161922) : const Color(0xF5FBFBFD),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(
                color: isDark ? const Color(0x22FFFFFF) : sepColor,
                width: 0.5,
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
                    width: 36,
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xl,
                      vertical: AppSpacing.sm,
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

                // Content
                Padding(
                  padding: padding,
                  child: child,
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
