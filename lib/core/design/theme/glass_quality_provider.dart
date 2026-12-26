import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _glassQualityPrefKey = 'study_vault_glass_quality';

/// Rendering quality tiers for Study Vault's Liquid Glass design system.
///
/// - [liquid]: Full ambient mesh + live BackdropFilter (σ=28–30) on floating chrome/modals + specular-rimmed translucent cards.
/// - [frosted]: Softer ambient mesh + lower blur sigma (σ=14) + higher surface opacity for improved legibility and cooler thermals.
/// - [solid]: Zero BackdropFilter blur, flat ambient backdrop, crisp opaque iOS surfaces (accessibility / Reduce Transparency / low-end devices).
enum GlassQuality {
  liquid,
  frosted,
  solid;

  String get label {
    switch (this) {
      case GlassQuality.liquid:
        return 'Liquid';
      case GlassQuality.frosted:
        return 'Frosted';
      case GlassQuality.solid:
        return 'Solid';
    }
  }

  String get description {
    switch (this) {
      case GlassQuality.liquid:
        return 'Full refractive blur & ambient depth';
      case GlassQuality.frosted:
        return 'Lighter blur, higher readability';
      case GlassQuality.solid:
        return 'Opaque surfaces, zero blur overhead';
    }
  }

  static GlassQuality fromName(String? raw) {
    switch (raw) {
      case 'frosted':
        return GlassQuality.frosted;
      case 'solid':
        return GlassQuality.solid;
      case 'liquid':
      default:
        return GlassQuality.liquid;
    }
  }
}

/// Manages the persisted [GlassQuality] preference via SharedPreferences.
class GlassQualityNotifier extends StateNotifier<GlassQuality> {
  GlassQualityNotifier() : super(GlassQuality.liquid) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_glassQualityPrefKey);
      if (saved != null) {
        state = GlassQuality.fromName(saved);
      }
    } catch (_) {}
  }

  Future<void> setQuality(GlassQuality quality) async {
    state = quality;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_glassQualityPrefKey, quality.name);
    } catch (_) {}
  }
}

final glassQualityProvider =
    StateNotifierProvider<GlassQualityNotifier, GlassQuality>((ref) {
  return GlassQualityNotifier();
});

/// InheritedWidget providing [GlassQuality] across the widget tree without
/// requiring a [ProviderScope] ancestor (keeps isolated widget tests safe).
class GlassQualityScope extends InheritedWidget {
  final GlassQuality quality;

  const GlassQualityScope({
    super.key,
    required this.quality,
    required super.child,
  });

  static GlassQuality of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<GlassQualityScope>();
    return scope?.quality ?? GlassQuality.liquid;
  }

  @override
  bool updateShouldNotify(covariant GlassQualityScope oldWidget) =>
      oldWidget.quality != quality;
}
