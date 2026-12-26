import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/models.dart';
import '../../domain/models/vault_preferences.dart';

const _kVaultPrefsKey = 'sv_vault_prefs_v1';

class VaultPreferencesNotifier extends StateNotifier<VaultPreferences> {
  VaultPreferencesNotifier() : super(const VaultPreferences()) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kVaultPrefsKey);
      if (mounted && raw != null && raw.isNotEmpty) {
        state = VaultPreferences.fromJsonString(raw);
      }
    } catch (e) {
      debugPrint('VaultPreferencesNotifier._load failed: $e');
    }
  }

  Future<void> _save(VaultPreferences next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kVaultPrefsKey, next.toJsonString());
    } catch (e) {
      debugPrint('VaultPreferencesNotifier._save failed: $e');
    }
  }

  Future<void> setLayout(VaultViewLayout layout) =>
      _save(state.copyWith(layout: layout));

  Future<void> setGridColumns(int cols) =>
      _save(state.copyWith(gridColumns: cols.clamp(1, 3)));

  Future<void> setDefaultTab(VaultTab tab) =>
      _save(state.copyWith(
        defaultTab: tab,
        visibleTabs: {...state.visibleTabs, tab},
      ));

  Future<void> toggleTabVisibility(VaultTab tab) {
    if (tab == VaultTab.all) return Future.value();
    final next = Set<VaultTab>.from(state.visibleTabs);
    if (next.contains(tab)) {
      next.remove(tab);
    } else {
      next.add(tab);
    }
    final nextDefault = next.contains(state.defaultTab)
        ? state.defaultTab
        : VaultTab.all;
    return _save(state.copyWith(visibleTabs: next, defaultTab: nextDefault));
  }

  Future<void> setDefaultSort(MaterialSortOption sort) =>
      _save(state.copyWith(defaultSort: sort));

  Future<void> setShowSubjectMeta(bool v) =>
      _save(state.copyWith(showSubjectMeta: v));

  Future<void> setShowFileSize(bool v) =>
      _save(state.copyWith(showFileSize: v));

  Future<void> setShowModifiedDate(bool v) =>
      _save(state.copyWith(showModifiedDate: v));

  Future<void> setShowTags(bool v) =>
      _save(state.copyWith(showTags: v));

  Future<void> setShowFilterChips(bool v) =>
      _save(state.copyWith(showFilterChips: v));

  Future<void> resetAll() async {
    state = const VaultPreferences();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kVaultPrefsKey);
    } catch (e) {
      debugPrint('VaultPreferencesNotifier.resetAll failed: $e');
    }
  }
}

final vaultPreferencesProvider =
    StateNotifierProvider<VaultPreferencesNotifier, VaultPreferences>((ref) {
  return VaultPreferencesNotifier();
});
