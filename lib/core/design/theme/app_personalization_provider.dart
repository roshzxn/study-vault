import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Curated Apple HIG–inspired accent tint presets for Study Vault.
enum AppAccentPreset {
  indigo('Indigo', Color(0xFF5B5BD6), Color(0xFF818CF8)),
  ocean('Ocean', Color(0xFF0A84FF), Color(0xFF64B5FF)),
  emerald('Emerald', Color(0xFF10B981), Color(0xFF34D399)),
  amethyst('Amethyst', Color(0xFF8B5CF6), Color(0xFFA78BFA)),
  amber('Amber', Color(0xFFD97706), Color(0xFFFBBF24)),
  rose('Rose', Color(0xFFE11D48), Color(0xFFFB7185));

  final String label;
  final Color primary;
  final Color primaryLight;
  const AppAccentPreset(this.label, this.primary, this.primaryLight);

  Color adaptive(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? primaryLight : primary;

  LinearGradient get gradient => LinearGradient(
        colors: [primary, Color.lerp(primary, primaryLight, 0.55)!],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  static AppAccentPreset fromName(String? raw) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return AppAccentPreset.indigo;
  }
}

/// Ambient mesh backdrop mood behind Liquid Glass surfaces.
enum AppWallpaperMood {
  aurora('Aurora'),
  ocean('Ocean'),
  midnight('Midnight'),
  sunset('Sunset'),
  forest('Forest');

  final String label;
  const AppWallpaperMood(this.label);

  List<Color> previewSwatches(bool isDark) {
    switch (this) {
      case AppWallpaperMood.aurora:
        return isDark
            ? const [Color(0xFF1B1D4A), Color(0xFF11294A), Color(0xFF281A4A)]
            : const [Color(0xFFDCE2FF), Color(0xFFD4ECFF), Color(0xFFE7DCFF)];
      case AppWallpaperMood.ocean:
        return isDark
            ? const [Color(0xFF0B2540), Color(0xFF0D3B56), Color(0xFF0A2E38)]
            : const [Color(0xFFCDE9FF), Color(0xFFC6F1FA), Color(0xFFD4E7FF)];
      case AppWallpaperMood.midnight:
        return isDark
            ? const [Color(0xFF11131A), Color(0xFF171A24), Color(0xFF0D0F14)]
            : const [Color(0xFFE8ECF2), Color(0xFFF0F2F7), Color(0xFFE2E6EE)];
      case AppWallpaperMood.sunset:
        return isDark
            ? const [Color(0xFF3A1D2E), Color(0xFF3D2719), Color(0xFF23183A)]
            : const [Color(0xFFFFE0DA), Color(0xFFFFEAC9), Color(0xFFECDCFF)];
      case AppWallpaperMood.forest:
        return isDark
            ? const [Color(0xFF0D2B24), Color(0xFF123029), Color(0xFF0E2530)]
            : const [Color(0xFFCFF4E4), Color(0xFFD6EFE8), Color(0xFFD3EBF5)];
    }
  }

  static AppWallpaperMood fromName(String? raw) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return AppWallpaperMood.aurora;
  }
}

/// Global font scale preset.
enum AppTextScalePreset {
  compact('Compact', 0.92),
  normal('Normal', 1.0),
  large('Large', 1.12);

  final String label;
  final double factor;
  const AppTextScalePreset(this.label, this.factor);

  static AppTextScalePreset fromName(String? raw) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return AppTextScalePreset.normal;
  }
}

/// Floating bottom navigation capsule display mode.
enum NavBarLabelMode {
  iconsAndLabels('Labels'),
  iconsOnly('Icons Only');

  final String label;
  const NavBarLabelMode(this.label);

  static NavBarLabelMode fromName(String? raw) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return NavBarLabelMode.iconsAndLabels;
  }
}

/// Single-tap default action for the floating capsule's center '+' orb.
/// Long-press always opens the full universal AddMaterialSheet.
enum CreateButtonAction {
  openMenu('Menu'),
  quickNote('Quick Note'),
  newTask('New Task'),
  newEvent('New Event'),
  scanDoc('Scan Doc'),
  askAi('Ask AI');

  final String label;
  const CreateButtonAction(this.label);

  static CreateButtonAction fromName(String? raw) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return CreateButtonAction.openMenu;
  }
}

/// Initial primary tab when launching into the workspace.
enum StartTabOption {
  home('Home', '/home'),
  planner('Planner', '/planner'),
  calendar('Calendar', '/calendar'),
  tasks('Tasks', '/tasks');

  final String label;
  final String route;
  const StartTabOption(this.label, this.route);

  static StartTabOption fromName(String? raw) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return StartTabOption.home;
  }
}

/// Immutable bundle of user-selected visual & behavior preferences.
class AppPersonalization {
  final AppAccentPreset accent;
  final AppWallpaperMood mood;
  final AppTextScalePreset textScale;
  final NavBarLabelMode navLabels;
  final CreateButtonAction createAction;
  final StartTabOption startTab;

  const AppPersonalization({
    this.accent = AppAccentPreset.indigo,
    this.mood = AppWallpaperMood.aurora,
    this.textScale = AppTextScalePreset.normal,
    this.navLabels = NavBarLabelMode.iconsAndLabels,
    this.createAction = CreateButtonAction.openMenu,
    this.startTab = StartTabOption.home,
  });

  AppPersonalization copyWith({
    AppAccentPreset? accent,
    AppWallpaperMood? mood,
    AppTextScalePreset? textScale,
    NavBarLabelMode? navLabels,
    CreateButtonAction? createAction,
    StartTabOption? startTab,
  }) {
    return AppPersonalization(
      accent: accent ?? this.accent,
      mood: mood ?? this.mood,
      textScale: textScale ?? this.textScale,
      navLabels: navLabels ?? this.navLabels,
      createAction: createAction ?? this.createAction,
      startTab: startTab ?? this.startTab,
    );
  }
}

const _kAccentKey = 'sv_pref_accent';
const _kMoodKey = 'sv_pref_mood';
const _kTextScaleKey = 'sv_pref_text_scale';
const _kNavLabelsKey = 'sv_pref_nav_labels';
const _kCreateActionKey = 'sv_pref_create_action';
const _kStartTabKey = 'sv_pref_start_tab';

class PersonalizationNotifier extends StateNotifier<AppPersonalization> {
  PersonalizationNotifier() : super(const AppPersonalization()) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      state = AppPersonalization(
        accent: AppAccentPreset.fromName(prefs.getString(_kAccentKey)),
        mood: AppWallpaperMood.fromName(prefs.getString(_kMoodKey)),
        textScale: AppTextScalePreset.fromName(prefs.getString(_kTextScaleKey)),
        navLabels: NavBarLabelMode.fromName(prefs.getString(_kNavLabelsKey)),
        createAction: CreateButtonAction.fromName(prefs.getString(_kCreateActionKey)),
        startTab: StartTabOption.fromName(prefs.getString(_kStartTabKey)),
      );
    } catch (e) {
      debugPrint('PersonalizationNotifier._load failed: $e');
    }
  }

  Future<void> setAccent(AppAccentPreset value) async {
    state = state.copyWith(accent: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kAccentKey, value.name);
    } catch (e) {
      debugPrint('PersonalizationNotifier.setAccent failed: $e');
    }
  }

  Future<void> setMood(AppWallpaperMood value) async {
    state = state.copyWith(mood: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kMoodKey, value.name);
    } catch (e) {
      debugPrint('PersonalizationNotifier.setMood failed: $e');
    }
  }

  Future<void> setTextScale(AppTextScalePreset value) async {
    state = state.copyWith(textScale: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kTextScaleKey, value.name);
    } catch (e) {
      debugPrint('PersonalizationNotifier.setTextScale failed: $e');
    }
  }

  Future<void> setNavLabels(NavBarLabelMode value) async {
    state = state.copyWith(navLabels: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kNavLabelsKey, value.name);
    } catch (e) {
      debugPrint('PersonalizationNotifier.setNavLabels failed: $e');
    }
  }

  Future<void> setCreateAction(CreateButtonAction value) async {
    state = state.copyWith(createAction: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kCreateActionKey, value.name);
    } catch (e) {
      debugPrint('PersonalizationNotifier.setCreateAction failed: $e');
    }
  }

  Future<void> setStartTab(StartTabOption value) async {
    state = state.copyWith(startTab: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kStartTabKey, value.name);
    } catch (e) {
      debugPrint('PersonalizationNotifier.setStartTab failed: $e');
    }
  }

  Future<void> resetAll() async {
    state = const AppPersonalization();
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.remove(_kAccentKey),
        prefs.remove(_kMoodKey),
        prefs.remove(_kTextScaleKey),
        prefs.remove(_kNavLabelsKey),
        prefs.remove(_kCreateActionKey),
        prefs.remove(_kStartTabKey),
      ]);
    } catch (e) {
      debugPrint('PersonalizationNotifier.resetAll failed: $e');
    }
  }
}

final appPersonalizationProvider =
    StateNotifierProvider<PersonalizationNotifier, AppPersonalization>((ref) {
  return PersonalizationNotifier();
});

/// InheritedWidget exposing [AppPersonalization] anywhere without requiring
/// a [ProviderScope] ancestor (keeps isolated widget tests safe).
class PersonalizationScope extends InheritedWidget {
  final AppPersonalization personalization;

  const PersonalizationScope({
    super.key,
    required this.personalization,
    required super.child,
  });

  static AppPersonalization of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<PersonalizationScope>();
    return scope?.personalization ?? const AppPersonalization();
  }

  @override
  bool updateShouldNotify(covariant PersonalizationScope oldWidget) =>
      oldWidget.personalization.accent != personalization.accent ||
      oldWidget.personalization.mood != personalization.mood ||
      oldWidget.personalization.textScale != personalization.textScale ||
      oldWidget.personalization.navLabels != personalization.navLabels ||
      oldWidget.personalization.createAction != personalization.createAction ||
      oldWidget.personalization.startTab != personalization.startTab;
}
