import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../tokens/tokens.dart';

/// iOS Reminders–inspired circular spring-animated check control.
/// Provides a 24dp visual glass circle inside a comfortable 40–44dp tap target.
class AppGlassCheckCircle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? activeColor;
  final double size;
  final String? semanticLabel;

  const AppGlassCheckCircle({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
    this.size = 24.0,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final fill = activeColor ?? AppColors.adaptivePrimary(context);
    final borderIdle = isDark
        ? Colors.white.withValues(alpha: 0.34)
        : Colors.black.withValues(alpha: 0.24);
    final bgIdle = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.white.withValues(alpha: 0.65);

    return Semantics(
      checked: value,
      enabled: onChanged != null,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onChanged!(!value);
              },
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: AnimatedContainer(
              duration: AppAnimations.fast,
              curve: AppAnimations.appleEaseOut,
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: value ? fill : bgIdle,
                border: Border.all(
                  color: value ? fill : borderIdle,
                  width: value ? 1.5 : 1.75,
                ),
                boxShadow: value
                    ? [
                        BoxShadow(
                          color: fill.withValues(alpha: isDark ? 0.42 : 0.28),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: AnimatedScale(
                scale: value ? 1.0 : 0.0,
                duration: AppAnimations.fast,
                curve: Curves.easeOutBack,
                child: Icon(
                  Icons.check_rounded,
                  size: size * 0.62,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
