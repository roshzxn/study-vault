import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_personalization_provider.dart';
import '../tokens/tokens.dart';
import 'app_glass_surface.dart';

/// Liquid Glass iOS sliding segmented control for Study Vault.
///
/// - For 2–4 compact segments, uses [CupertinoSlidingSegmentedControl] wrapped
///   in a translucent specular-rimmed pill track.
/// - For 4–6+ wider segments (like Planner or Tasks tabs), use [AppSegmentedControl.scrollable]
///   so pills scroll smoothly with zero horizontal crowding or overflow.
class AppSegmentedControl<T extends Object> extends StatelessWidget {
  final T groupValue;
  final Map<T, Widget> children;
  final ValueChanged<T?> onValueChanged;
  final Color? backgroundColor;
  final Color? thumbColor;
  final EdgeInsetsGeometry padding;

  const AppSegmentedControl({
    super.key,
    required this.groupValue,
    required this.children,
    required this.onValueChanged,
    this.backgroundColor,
    this.thumbColor,
    this.padding = const EdgeInsets.all(3),
  });

  /// Factory constructor building a glass sliding segmented control from string labels.
  static AppSegmentedControl<T> fromLabels<T extends Object>({
    Key? key,
    required T groupValue,
    required Map<T, String> labels,
    required ValueChanged<T?> onValueChanged,
    Color? backgroundColor,
    Color? thumbColor,
  }) {
    return AppSegmentedControl<T>(
      key: key,
      groupValue: groupValue,
      backgroundColor: backgroundColor,
      thumbColor: thumbColor,
      onValueChanged: onValueChanged,
      children: labels.map((value, label) {
        final isSelected = value == groupValue;
        return MapEntry(
          value,
          _SegmentedLabel(label: label, isSelected: isSelected),
        );
      }),
    );
  }

  /// Scrollable glass pill segment strip for 4–6+ labeled/icon items.
  static Widget scrollable<T extends Object>({
    Key? key,
    required T groupValue,
    required List<({T value, String label, IconData? icon})> items,
    required ValueChanged<T> onValueChanged,
    EdgeInsetsGeometry padding = const EdgeInsets.all(3),
  }) {
    return _ScrollableGlassSegments<T>(
      key: key,
      groupValue: groupValue,
      items: items,
      onValueChanged: onValueChanged,
      padding: padding,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    return AppGlassSurface(
      borderRadius: BorderRadius.circular(11.5),
      variant: AppGlassVariant.subtle,
      borderWidth: 0.75,
      showInnerSheen: false,
      child: CupertinoSlidingSegmentedControl<T>(
        groupValue: groupValue,
        children: children,
        padding: padding,
        backgroundColor: backgroundColor ??
            (isDark
                ? Colors.white.withValues(alpha: 0.04)
                : Colors.black.withValues(alpha: 0.03)),
        thumbColor: thumbColor ??
            (isDark
                ? Colors.white.withValues(alpha: 0.19)
                : Colors.white.withValues(alpha: 0.94)),
        onValueChanged: (value) {
          if (value != null && value != groupValue) {
            HapticFeedback.selectionClick();
            onValueChanged(value);
          }
        },
      ),
    );
  }
}

class _ScrollableGlassSegments<T extends Object> extends StatelessWidget {
  final T groupValue;
  final List<({T value, String label, IconData? icon})> items;
  final ValueChanged<T> onValueChanged;
  final EdgeInsetsGeometry padding;

  const _ScrollableGlassSegments({
    super.key,
    required this.groupValue,
    required this.items,
    required this.onValueChanged,
    required this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textMuted = isDark
        ? Colors.white.withValues(alpha: 0.64)
        : const Color(0xFF556076);

    return AppGlassSurface(
      pill: true,
      variant: AppGlassVariant.subtle,
      borderWidth: 0.75,
      showInnerSheen: false,
      padding: padding,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: items.map((item) {
            final selected = item.value == groupValue;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (!selected) {
                  HapticFeedback.selectionClick();
                  onValueChanged(item.value);
                }
              },
              child: AnimatedContainer(
                duration: AppAnimations.fast,
                curve: AppAnimations.appleEaseOut,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(
                  color: selected
                      ? (isDark
                          ? Colors.white.withValues(alpha: 0.18)
                          : Colors.white.withValues(alpha: 0.94))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  border: selected
                      ? Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.22)
                              : Colors.white,
                          width: 0.65,
                        )
                      : null,
                  boxShadow: selected && !isDark
                      ? [
                          BoxShadow(
                            color: const Color(0xFF1E2942).withValues(alpha: 0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.icon != null) ...[
                      Icon(
                        item.icon,
                        size: 15,
                        color: selected
                            ? PersonalizationScope.of(context).accent.adaptive(context)
                            : textMuted,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      item.label,
                      maxLines: 1,
                      style: AppTypography.caption.copyWith(
                        fontSize: 12.5,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        letterSpacing: -0.2,
                        color: selected ? textPrimary : textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _SegmentedLabel extends StatelessWidget {
  final String label;
  final bool isSelected;

  const _SegmentedLabel({required this.label, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          fontSize: 12.5,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          color: isSelected
              ? AppColors.adaptiveTextPrimary(context)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.64)
                  : const Color(0xFF556076)),
          letterSpacing: -0.2,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
