import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/theme/app_personalization_provider.dart';
import 'package:study_vault/core/design/theme/glass_quality_provider.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';

/// Custom FAB location ensuring buttons float safely above the bottom safe area
/// (and floating Liquid Glass capsule when mounted on a primary mobile tab).
class FloatingAboveNavLocation extends FloatingActionButtonLocation {
  final double bottomClearance;
  final bool hasBottomNav;
  const FloatingAboveNavLocation({
    this.bottomClearance = 16.0,
    this.hasBottomNav = false,
  });

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final double fabX = scaffoldGeometry.scaffoldSize.width -
        scaffoldGeometry.floatingActionButtonSize.width -
        18.0;
    final bool hasMobileBottomNav = hasBottomNav &&
        AppBreakpoints.isMobileWidth(scaffoldGeometry.scaffoldSize.width);
    final double navClearance = hasMobileBottomNav
        ? AppDimensions.bottomNavHeight +
            AppDimensions.bottomNavFloatingMarginBottom +
            scaffoldGeometry.minInsets.bottom
        : scaffoldGeometry.minInsets.bottom;
    final double bottomEdge = scaffoldGeometry.contentBottom <
            scaffoldGeometry.scaffoldSize.height
        ? scaffoldGeometry.contentBottom - bottomClearance
        : scaffoldGeometry.scaffoldSize.height - navClearance - bottomClearance;
    final double fabY = bottomEdge -
        scaffoldGeometry.floatingActionButtonSize.height;
    return Offset(fabX, fabY);
  }
}

/// Contextual Floating AI Button for Study Vault.
///
/// Automatically grounds AI study sessions into the active context:
/// - Dashboard: General study companion & exam readiness.
/// - Subject: Specific subject grounding & syllabus review.
/// - Material / Document: Grounded to the specific file & page.
/// - Folder: Grounded to all notes and files in that folder.
class ContextualAiFloatingButton extends StatelessWidget {
  final String? subject;
  final String? materialId;
  final String? materialTitle;
  final String? folderId;
  final String? folderName;
  final String? initialQuery;
  final String? tooltip;
  final Object? heroTag;
  final double? bottomOffset;
  final VoidCallback? onTap;

  const ContextualAiFloatingButton({
    super.key,
    this.subject,
    this.materialId,
    this.materialTitle,
    this.folderId,
    this.folderName,
    this.initialQuery,
    this.tooltip,
    this.heroTag,
    this.bottomOffset,
    this.onTap,
  });

  String _computedTooltip() {
    if (tooltip != null) return tooltip!;
    if (materialTitle != null && materialTitle!.trim().isNotEmpty) {
      return 'Ask AI about "${materialTitle!.trim()}"';
    }
    if (subject != null && subject!.trim().isNotEmpty) {
      return 'Ask AI about ${subject!.trim()}';
    }
    if (folderName != null && folderName!.trim().isNotEmpty) {
      return 'Ask AI about folder "${folderName!.trim()}"';
    }
    return 'Ask Study Vault AI';
  }

  void _handleTap(BuildContext context) {
    HapticFeedback.lightImpact();
    if (onTap != null) {
      onTap!();
      return;
    }

    final params = <String, String>{};
    if (subject != null && subject!.trim().isNotEmpty) {
      params['subject'] = subject!.trim();
    }
    if (materialId != null && materialId!.trim().isNotEmpty) {
      params['materialId'] = materialId!.trim();
    }
    if (materialTitle != null && materialTitle!.trim().isNotEmpty) {
      params['materialTitle'] = materialTitle!.trim();
    }
    if (folderId != null && folderId!.trim().isNotEmpty) {
      params['folderId'] = folderId!.trim();
    }
    if (folderName != null && folderName!.trim().isNotEmpty) {
      params['folderName'] = folderName!.trim();
    }
    if (initialQuery != null && initialQuery!.trim().isNotEmpty) {
      params['query'] = initialQuery!.trim();
    }

    final targetUri = Uri(
      path: '/ai',
      queryParameters: params.isNotEmpty ? params : null,
    );
    context.push(targetUri.toString());
  }

  @override
  Widget build(BuildContext context) {
    // Hide when keyboard is actively visible so it doesn't obstruct typing
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }

    final hasContext = (subject != null && subject!.trim().isNotEmpty) ||
        (materialId != null && materialId!.trim().isNotEmpty) ||
        (folderName != null && folderName!.trim().isNotEmpty);

    final isDark = AppColors.isDark(context);
    final accent = PersonalizationScope.of(context).accent;
    final quality = GlassQualityScope.of(context);
    final sigma = quality == GlassQuality.solid
        ? 0.0
        : (quality == GlassQuality.frosted ? 10.0 : 20.0);

    final orbInner = Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: quality == GlassQuality.solid
              ? [accent.primary, Color.lerp(accent.primary, accent.primaryLight, 0.5)!]
              : [
                  Color.lerp(accent.primary, accent.primaryLight, 0.45)!
                      .withValues(alpha: 0.88),
                  accent.primary.withValues(alpha: 0.88),
                ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.44 : 0.68),
          width: 1.0,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          splashColor: Colors.white24,
          highlightColor: Colors.white10,
          onTap: () => _handleTap(context),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Subtle top specular inner sheen
              Positioned(
                top: 3,
                left: 8,
                right: 8,
                height: 22,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(30),
                      bottom: Radius.circular(10),
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: 0.34),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(
                width: 56,
                height: 56,
                child: Center(
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
              ),
              if (hasContext)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.emerald,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final buttonWidget = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: AppElevation.glassOrb(const Color(0xFF7B5CF6), isDark),
      ),
      child: ClipOval(
        child: sigma > 0
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: orbInner,
              )
            : orbInner,
      ),
    );

    final fab = heroTag != null
        ? Hero(
            tag: heroTag!,
            child: Tooltip(
              message: _computedTooltip(),
              child: buttonWidget,
            ),
          )
        : Tooltip(
            message: _computedTooltip(),
            child: buttonWidget,
          );

    if (bottomOffset != null && bottomOffset! > 0) {
      return Padding(
        padding: EdgeInsets.only(bottom: bottomOffset!),
        child: fab,
      );
    }

    return fab;
  }
}
