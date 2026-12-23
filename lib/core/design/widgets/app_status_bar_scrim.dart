import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/glass_quality_provider.dart';
import '../tokens/tokens.dart';

/// Pinned frosted glass status-bar scrim that prevents scrolled content from
/// colliding visually behind the OS clock, signal, and battery indicators.
class AppStatusBarScrim extends StatelessWidget {
  final double fadeExtra;

  const AppStatusBarScrim({
    super.key,
    this.fadeExtra = 14.0,
  });

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    if (topInset <= 0) return const SizedBox.shrink();

    final isDark = AppColors.isDark(context);
    final quality = GlassQualityScope.of(context);
    final baseColor = isDark
        ? AppColors.ambientDarkBase
        : AppColors.ambientLightBase;

    final sigma = quality == GlassQuality.solid
        ? 0.0
        : (quality == GlassQuality.frosted ? 10.0 : 18.0);

    Widget scrim = Container(
      height: topInset + fadeExtra,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.65, 1.0],
          colors: [
            baseColor.withValues(alpha: quality == GlassQuality.solid ? 1.0 : 0.88),
            baseColor.withValues(alpha: quality == GlassQuality.solid ? 0.92 : 0.56),
            baseColor.withValues(alpha: 0.0),
          ],
        ),
      ),
    );

    if (sigma > 0) {
      scrim = ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: scrim,
        ),
      );
    }

    return IgnorePointer(child: scrim);
  }
}
