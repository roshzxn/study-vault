import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import '../tokens/tokens.dart';

/// Authentic iOS sliding segmented control for Study Vault.
/// Built on [CupertinoSlidingSegmentedControl] with haptic punctuation
/// and restrained dark obsidian / zinc surface styling.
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

  /// Factory constructor to quickly build a segmented control from string labels.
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

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    return CupertinoSlidingSegmentedControl<T>(
      groupValue: groupValue,
      children: children,
      padding: padding,
      backgroundColor: backgroundColor ??
          (isDark ? const Color(0xFF1C1C1E) : const Color(0xFFE5E5EA)),
      thumbColor: thumbColor ??
          (isDark ? const Color(0xFF3A3A3C) : CupertinoColors.white),
      onValueChanged: (value) {
        if (value != null && value != groupValue) {
          HapticFeedback.selectionClick();
          onValueChanged(value);
        }
      },
    );
  }
}

class _SegmentedLabel extends StatelessWidget {
  final String label;
  final bool isSelected;

  const _SegmentedLabel({required this.label, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          fontSize: 12.5,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          color: isSelected
              ? AppColors.adaptiveTextPrimary(context)
              : AppColors.adaptiveTextMuted(context),
          letterSpacing: -0.2,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
