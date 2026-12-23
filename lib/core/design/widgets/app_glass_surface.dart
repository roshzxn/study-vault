import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/glass_quality_provider.dart';
import '../tokens/tokens.dart';

/// Visual density tier for [AppGlassSurface].
enum AppGlassVariant {
  /// Light subtle tint (chips, nested pills, inactive controls).
  subtle,

  /// Standard card glass (scrolling cards, Bento tiles, inset grouped lists).
  regular,

  /// Brighter lifted glass (selected states, active pills, raised buttons).
  elevated,

  /// Translucent chrome glass designed for live BackdropFilter blur
  /// (floating nav capsule, top bars, sheets, dialogs, floating toolbars).
  chrome,
}

/// Foundational iOS 26–inspired Liquid Glass container.
///
/// Performance contract:
/// - [useBlur] defaults to `false` (fast faux-glass with translucent tint,
///   diagonal specular hairline rim, and top inner sheen) so scrolling lists
///   stay locked at 60 FPS on budget Android devices.
/// - Set [useBlur] to `true` strictly on persistent/floating chrome & modals.
/// - Automatically honors [GlassQualityScope] (`liquid` / `frosted` / `solid`).
class AppGlassSurface extends StatefulWidget {
  final Widget child;
  final AppGlassVariant variant;
  final BorderRadius? borderRadius;
  final bool pill;
  final bool squircle;
  final bool useBlur;
  final double blurSigma;
  final Color? tintColor;
  final Color? borderColorOverride;
  final double borderWidth;
  final bool showInnerSheen;
  final List<BoxShadow>? shadows;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool enableHaptic;
  final double pressedScale;

  const AppGlassSurface({
    super.key,
    required this.child,
    this.variant = AppGlassVariant.regular,
    this.borderRadius,
    this.pill = false,
    this.squircle = false,
    this.useBlur = false,
    this.blurSigma = 28.0,
    this.tintColor,
    this.borderColorOverride,
    this.borderWidth = 0.9,
    this.showInnerSheen = true,
    this.shadows,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.onTap,
    this.onLongPress,
    this.enableHaptic = true,
    this.pressedScale = AppAnimations.cardPressScale,
  });

  @override
  State<AppGlassSurface> createState() => _AppGlassSurfaceState();
}

class _AppGlassSurfaceState extends State<AppGlassSurface> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed != value && mounted) {
      setState(() => _isPressed = value);
    }
  }

  double _effectiveSigma(GlassQuality quality) {
    if (!widget.useBlur || quality == GlassQuality.solid) return 0;
    if (quality == GlassQuality.frosted) {
      return (widget.blurSigma * 0.5).clamp(6.0, 16.0);
    }
    return widget.blurSigma;
  }

  Color _resolveFill(BuildContext context, bool isDark, GlassQuality quality) {
    if (widget.tintColor != null) {
      if (quality == GlassQuality.solid) {
        return Color.alphaBlend(
          widget.tintColor!,
          isDark ? AppColors.surface : AppColors.lightSurface,
        );
      }
      return widget.tintColor!;
    }

    if (quality == GlassQuality.solid) {
      switch (widget.variant) {
        case AppGlassVariant.subtle:
          return isDark
              ? AppColors.surfaceSecondary
              : AppColors.lightSurfaceSecondary;
        case AppGlassVariant.regular:
        case AppGlassVariant.chrome:
          return isDark ? AppColors.surface : AppColors.lightSurface;
        case AppGlassVariant.elevated:
          return isDark
              ? AppColors.surfaceElevated
              : AppColors.lightSurfaceElevated;
      }
    }

    final frostedBoost = quality == GlassQuality.frosted ? 0.14 : 0.0;
    final Color base;
    switch (widget.variant) {
      case AppGlassVariant.subtle:
        base = AppColors.adaptiveGlassSubtle(context);
        break;
      case AppGlassVariant.regular:
        base = AppColors.adaptiveGlassRegular(context);
        break;
      case AppGlassVariant.elevated:
        base = AppColors.adaptiveGlassElevated(context);
        break;
      case AppGlassVariant.chrome:
        base = AppColors.adaptiveGlassChrome(context);
        break;
    }
    if (frostedBoost == 0.0) return base;
    return base.withValues(alpha: (base.a + frostedBoost).clamp(0.0, 0.96));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final quality = GlassQualityScope.of(context);
    final sigma = _effectiveSigma(quality);
    final fillColor = _resolveFill(context, isDark, quality);
    final effectiveRadius = widget.pill
        ? BorderRadius.circular(999)
        : (widget.borderRadius ?? BorderRadius.circular(AppRadius.glassCard));

    final rimTop = widget.borderColorOverride ??
        (quality == GlassQuality.solid
            ? AppColors.adaptiveBorder(context)
            : AppColors.adaptiveGlassRimTop(context));
    final rimBottom = widget.borderColorOverride ??
        (quality == GlassQuality.solid
            ? AppColors.adaptiveBorder(context)
            : AppColors.adaptiveGlassRimBottom(context));

    final effectiveShadows =
        widget.shadows ?? (widget.variant == AppGlassVariant.chrome
            ? AppElevation.floatingCapsule(isDark)
            : AppElevation.none);

    Widget innerContent = widget.padding != null
        ? Padding(padding: widget.padding!, child: widget.child)
        : widget.child;

    // Subtle top inner sheen creates crisp refractive thickness
    if (widget.showInnerSheen && quality != GlassQuality.solid) {
      innerContent = DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.36, 1.0],
            colors: isDark
                ? [
                    Colors.white.withValues(alpha: widget.variant == AppGlassVariant.chrome ? 0.09 : 0.045),
                    Colors.white.withValues(alpha: 0.01),
                    Colors.transparent,
                  ]
                : [
                    Colors.white.withValues(alpha: widget.variant == AppGlassVariant.chrome ? 0.50 : 0.42),
                    Colors.white.withValues(alpha: 0.10),
                    Colors.transparent,
                  ],
          ),
        ),
        child: innerContent,
      );
    }

    // Solid tint layer + Material for clean ink/typography inheritance
    Widget surface = ColoredBox(
      color: fillColor,
      child: innerContent,
    );

    if (sigma > 0) {
      surface = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: surface,
      );
    }

    // Diagonal specular hairline rim painter
    surface = CustomPaint(
      foregroundPainter: _SpecularRimPainter(
        radius: effectiveRadius,
        squircle: widget.squircle,
        topColor: rimTop,
        bottomColor: rimBottom,
        strokeWidth: widget.borderWidth,
      ),
      child: surface,
    );

    // Clip to pill / squircle / rounded rect
    if (widget.squircle && !widget.pill) {
      surface = ClipPath(
        clipper: ShapeBorderClipper(
          shape: AppRadius.squircle(effectiveRadius.topLeft.x),
        ),
        child: surface,
      );
    } else {
      surface = ClipRRect(
        borderRadius: effectiveRadius,
        child: surface,
      );
    }

    if (widget.onTap != null || widget.onLongPress != null) {
      surface = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap != null
            ? () {
                if (widget.enableHaptic) HapticFeedback.lightImpact();
                widget.onTap!();
              }
            : null,
        onLongPress: widget.onLongPress != null
            ? () {
                if (widget.enableHaptic) HapticFeedback.mediumImpact();
                widget.onLongPress!();
              }
            : null,
        child: AnimatedScale(
          scale: _isPressed ? widget.pressedScale : 1.0,
          duration: AppAnimations.press,
          curve: AppAnimations.appleEaseOut,
          child: surface,
        ),
      );
    }

    if (effectiveShadows.isNotEmpty) {
      surface = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: effectiveRadius,
          boxShadow: effectiveShadows,
        ),
        child: surface,
      );
    }

    if (widget.width != null || widget.height != null) {
      surface = SizedBox(
        width: widget.width,
        height: widget.height,
        child: surface,
      );
    }

    if (widget.margin != null) {
      surface = Padding(padding: widget.margin!, child: surface);
    }

    return surface;
  }
}

class _SpecularRimPainter extends CustomPainter {
  final BorderRadius radius;
  final bool squircle;
  final Color topColor;
  final Color bottomColor;
  final double strokeWidth;

  const _SpecularRimPainter({
    required this.radius,
    required this.squircle,
    required this.topColor,
    required this.bottomColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || strokeWidth <= 0) return;
    final rect = Offset.zero & size;
    final half = strokeWidth / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          topColor,
          Color.lerp(topColor, bottomColor, 0.55)!,
          bottomColor,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(rect);

    if (squircle) {
      final path = ContinuousRectangleBorder(
        borderRadius: BorderRadius.circular(radius.topLeft.x * 1.45),
      ).getOuterPath(rect.deflate(half));
      canvas.drawPath(path, paint);
    } else {
      final rrect = radius.toRRect(rect).deflate(half);
      canvas.drawRRect(rrect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpecularRimPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.squircle != squircle ||
      oldDelegate.topColor != topColor ||
      oldDelegate.bottomColor != bottomColor ||
      oldDelegate.strokeWidth != strokeWidth;
}
