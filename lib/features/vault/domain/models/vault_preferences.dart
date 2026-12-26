import 'dart:convert';
import '../../domain/models/models.dart';

/// Display layout mode for materials inside Academic Vault.
enum VaultViewLayout {
  grid('grid', 'Grid'),
  list('list', 'List'),
  compact('compact', 'Compact');

  final String id;
  final String label;
  const VaultViewLayout(this.id, this.label);

  static VaultViewLayout fromId(String? raw) {
    for (final v in values) {
      if (v.id == raw) return v;
    }
    return VaultViewLayout.list;
  }
}

/// Persisted customization settings for the Academic Vault library.
class VaultPreferences {
  final VaultViewLayout layout;
  final int gridColumns; // 2 or 3 (phone/tablet adapted cleanly)
  final VaultTab defaultTab;
  final Set<VaultTab> visibleTabs;
  final MaterialSortOption defaultSort;
  final bool showSubjectMeta;
  final bool showFileSize;
  final bool showModifiedDate;
  final bool showTags;
  final bool showFilterChips;

  const VaultPreferences({
    this.layout = VaultViewLayout.list,
    this.gridColumns = 2,
    this.defaultTab = VaultTab.all,
    this.visibleTabs = const {
      VaultTab.all,
      VaultTab.recent,
      VaultTab.favorites,
      VaultTab.subjects,
      VaultTab.folders,
      VaultTab.downloads,
      VaultTab.trash,
    },
    this.defaultSort = MaterialSortOption.recentlyUpdated,
    this.showSubjectMeta = true,
    this.showFileSize = true,
    this.showModifiedDate = true,
    this.showTags = true,
    this.showFilterChips = true,
  });

  List<VaultTab> get orderedVisibleTabs {
    final result = VaultTab.values
        .where((t) => t == VaultTab.all || visibleTabs.contains(t))
        .toList();
    return result.isEmpty ? const [VaultTab.all] : result;
  }

  VaultPreferences copyWith({
    VaultViewLayout? layout,
    int? gridColumns,
    VaultTab? defaultTab,
    Set<VaultTab>? visibleTabs,
    MaterialSortOption? defaultSort,
    bool? showSubjectMeta,
    bool? showFileSize,
    bool? showModifiedDate,
    bool? showTags,
    bool? showFilterChips,
  }) {
    return VaultPreferences(
      layout: layout ?? this.layout,
      gridColumns: (gridColumns ?? this.gridColumns).clamp(1, 3),
      defaultTab: defaultTab ?? this.defaultTab,
      visibleTabs: visibleTabs ?? this.visibleTabs,
      defaultSort: defaultSort ?? this.defaultSort,
      showSubjectMeta: showSubjectMeta ?? this.showSubjectMeta,
      showFileSize: showFileSize ?? this.showFileSize,
      showModifiedDate: showModifiedDate ?? this.showModifiedDate,
      showTags: showTags ?? this.showTags,
      showFilterChips: showFilterChips ?? this.showFilterChips,
    );
  }

  String toJsonString() => jsonEncode({
        'layout': layout.id,
        'gridColumns': gridColumns,
        'defaultTab': defaultTab.name,
        'visibleTabs': visibleTabs.map((t) => t.name).toList(),
        'defaultSort': defaultSort.name,
        'showSubjectMeta': showSubjectMeta,
        'showFileSize': showFileSize,
        'showModifiedDate': showModifiedDate,
        'showTags': showTags,
        'showFilterChips': showFilterChips,
      });

  factory VaultPreferences.fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return const VaultPreferences();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final tabs = <VaultTab>{VaultTab.all};
      final rawTabs = map['visibleTabs'] as List?;
      if (rawTabs != null && rawTabs.isNotEmpty) {
        for (final item in rawTabs) {
          for (final t in VaultTab.values) {
            if (t.name == item.toString()) tabs.add(t);
          }
        }
      } else {
        tabs.addAll(VaultTab.values);
      }

      VaultTab defaultTab = VaultTab.all;
      final rawDefaultTab = map['defaultTab']?.toString();
      for (final t in VaultTab.values) {
        if (t.name == rawDefaultTab) defaultTab = t;
      }

      MaterialSortOption defaultSort = MaterialSortOption.recentlyUpdated;
      final rawSort = map['defaultSort']?.toString();
      for (final s in MaterialSortOption.values) {
        if (s.name == rawSort) defaultSort = s;
      }

      final cols = (map['gridColumns'] as num?)?.toInt() ?? 2;

      return VaultPreferences(
        layout: VaultViewLayout.fromId(map['layout']?.toString()),
        gridColumns: cols.clamp(1, 3),
        defaultTab: defaultTab,
        visibleTabs: tabs,
        defaultSort: defaultSort,
        showSubjectMeta: map['showSubjectMeta'] as bool? ?? true,
        showFileSize: map['showFileSize'] as bool? ?? true,
        showModifiedDate: map['showModifiedDate'] as bool? ?? true,
        showTags: map['showTags'] as bool? ?? true,
        showFilterChips: map['showFilterChips'] as bool? ?? true,
      );
    } catch (_) {
      return const VaultPreferences();
    }
  }
}
