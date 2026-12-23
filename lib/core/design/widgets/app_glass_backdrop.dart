import 'package:flutter/material.dart';
import '../theme/app_personalization_provider.dart';
import '../theme/glass_quality_provider.dart';
import '../tokens/tokens.dart';

/// Static, GPU-friendly ambient mesh backdrop providing color & light depth
/// behind Study Vault's Liquid Glass surfaces.
///
/// Honors both [GlassQualityScope] (`liquid` / `frosted` / `solid`) and
/// [PersonalizationScope] (`AppWallpaperMood`). Wrapped in a [RepaintBoundary]
/// so the radial mesh is rasterized once with zero per-frame ticks.
class AppGlassBackdrop extends StatelessWidget {
  final Widget child;
  final Color? accentHint;

  const AppGlassBackdrop({
    super.key,
    required this.child,
    this.accentHint,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final quality = GlassQualityScope.of(context);
    final prefs = PersonalizationScope.of(context);
    final baseColor = isDark
        ? AppColors.ambientDarkBase
        : AppColors.ambientLightBase;

    if (quality == GlassQuality.solid) {
      return ColoredBox(
        color: AppColors.adaptiveBackground(context),
        child: child,
      );
    }

    final intensity = quality == GlassQuality.frosted ? 0.52 : 1.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: IgnorePointer(
              child: CustomPaint(
                isComplex: true,
                willChange: false,
                painter: _AmbientMeshPainter(
                  baseColor: baseColor,
                  isDark: isDark,
                  intensity: intensity,
                  mood: prefs.mood,
                  accentHint: accentHint,
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _AmbientMeshPainter extends CustomPainter {
  final Color baseColor;
  final bool isDark;
  final double intensity;
  final AppWallpaperMood mood;
  final Color? accentHint;

  const _AmbientMeshPainter({
    required this.baseColor,
    required this.isDark,
    required this.intensity,
    required this.mood,
    this.accentHint,
  });

  Color _scale(Color color) =>
      color.withValues(alpha: (color.a * intensity).clamp(0.0, 1.0));

  (Color, Color, Color, Color) _paletteForMood() {
    switch (mood) {
      case AppWallpaperMood.aurora:
        return isDark
            ? (
                AppColors.ambientDarkIndigo,
                AppColors.ambientDarkSky,
                AppColors.ambientDarkViolet,
                AppColors.ambientDarkEmerald,
              )
            : (
                AppColors.ambientLightPeriwinkle,
                AppColors.ambientLightSky,
                AppColors.ambientLightLavender,
                AppColors.ambientLightMint,
              );
      case AppWallpaperMood.ocean:
        return isDark
            ? const (Color(0x360284C7), Color(0x2E06B6D4), Color(0x260E7490), Color(0x1C3B82F6))
            : const (Color(0x3038BDF8), Color(0x2C22D3EE), Color(0x2660A5FA), Color(0x1C2DD4BF));
      case AppWallpaperMood.midnight:
        return isDark
            ? const (Color(0x14FFFFFF), Color(0x0D94A3B8), Color(0x1064748B), Color(0x08FFFFFF))
            : const (Color(0x1864748B), Color(0x1294A3B8), Color(0x14CBD5E1), Color(0x10475569));
      case AppWallpaperMood.sunset:
        return isDark
            ? const (Color(0x33F97316), Color(0x2CE11D48), Color(0x288B5CF6), Color(0x1AF59E0B))
            : const (Color(0x2EFB923C), Color(0x28FB7185), Color(0x26C084FC), Color(0x20FCD34D));
      case AppWallpaperMood.forest:
        return isDark
            ? const (Color(0x3210B981), Color(0x280D9488), Color(0x24059669), Color(0x1A0EA5E9))
            : const (Color(0x2E34D399), Color(0x282DD4BF), Color(0x246EE7B7), Color(0x207DD3FC));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final baseGrad = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: isDark
          ? const [Color(0xFF0A0D16), Color(0xFF090B12), Color(0xFF0C0F19)]
          : const [Color(0xFFF0F4FC), Color(0xFFEEF2FA), Color(0xFFE9EEFA)],
    );
    canvas.drawRect(rect, Paint()..shader = baseGrad.createShader(rect));

    final maxDim = size.longestSide;
    final (p1, p2, p3, p4) = _paletteForMood();

    _drawGlow(
      canvas,
      center: Offset(size.width * 0.12, size.height * 0.08),
      radius: maxDim * 0.56,
      color: _scale(p1),
    );

    final topRightColor = accentHint != null && mood == AppWallpaperMood.aurora
        ? accentHint!.withValues(alpha: (isDark ? 0.20 : 0.16) * intensity)
        : _scale(p2);
    _drawGlow(
      canvas,
      center: Offset(size.width * 0.92, size.height * 0.20),
      radius: maxDim * 0.50,
      color: topRightColor,
    );

    _drawGlow(
      canvas,
      center: Offset(size.width * 0.28, size.height * 0.88),
      radius: maxDim * 0.52,
      color: _scale(p3),
    );

    _drawGlow(
      canvas,
      center: Offset(size.width * 0.88, size.height * 0.82),
      radius: maxDim * 0.44,
      color: _scale(p4),
    );
  }

  void _drawGlow(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
  }) {
    final shader = RadialGradient(
      colors: [color, color.withValues(alpha: 0)],
      stops: const [0.0, 1.0],
    ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _AmbientMeshPainter oldDelegate) =>
      oldDelegate.baseColor != baseColor ||
      oldDelegate.isDark != isDark ||
      oldDelegate.intensity != intensity ||
      oldDelegate.mood != mood ||
      oldDelegate.accentHint != accentHint;
}
