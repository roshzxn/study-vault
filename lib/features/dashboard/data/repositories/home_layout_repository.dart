import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/home_layout_config.dart';

/// Persists Home Dashboard customization (layout order, visibility, presets, pinned items, density).
class HomeLayoutRepository {
  static const _keyPrefix = 'home_layout_v1';

  String _buildKey(String userId, String? workspaceId) =>
      '${_keyPrefix}_${userId}_${workspaceId ?? 'default'}';

  Future<HomeLayoutConfig> loadConfig({
    required String userId,
    String? workspaceId,
    String? fallbackEducationLevel,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_buildKey(userId, workspaceId));
      if (raw != null && raw.isNotEmpty) {
        return HomeLayoutConfig.fromJsonString(raw);
      }
    } catch (_) {}

    final preset = _presetFromEducationLevel(fallbackEducationLevel);
    return HomeLayoutConfig.forPreset(preset);
  }

  Future<void> saveConfig({
    required String userId,
    String? workspaceId,
    required HomeLayoutConfig config,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_buildKey(userId, workspaceId), config.toJsonString());
    } catch (_) {}
  }

  Future<void> resetToPreset({
    required String userId,
    String? workspaceId,
    required HomePreset preset,
  }) async {
    final config = HomeLayoutConfig.forPreset(preset);
    await saveConfig(userId: userId, workspaceId: workspaceId, config: config);
  }

  HomePreset _presetFromEducationLevel(String? level) {
    switch (level?.toLowerCase().trim()) {
      case 'school':
        return HomePreset.school;
      case 'university':
        return HomePreset.university;
      case 'other':
      case 'personal':
      case 'personal_learning':
        return HomePreset.minimal;
      case 'college':
      default:
        return HomePreset.college;
    }
  }
}
