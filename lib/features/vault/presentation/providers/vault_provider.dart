import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import '../../data/repositories/vault_repository.dart';
import '../../domain/models/models.dart';
import '../../domain/models/vault_preferences.dart';
import 'vault_preferences_provider.dart';
import 'vault_state.dart';

export 'vault_state.dart';

/// Provider for VaultRepository instance.
final vaultRepositoryProvider = Provider<VaultRepository>((ref) {
  return VaultRepository();
});

/// Central StateNotifier managing the Vault experience.
class VaultNotifier extends StateNotifier<VaultState> {
  final VaultRepository _repository;
  final Ref _ref;
  Future<void>? _initFuture;
  bool _hasUserSelectedTab = false;
  bool _hasUserSelectedSort = false;
  bool _hasAppliedLoadedPrefs = false;

  static VaultState _initialState(Ref ref) {
    final prefs = ref.read(vaultPreferencesProvider);
    return VaultState(
      activeTab: prefs.orderedVisibleTabs.contains(prefs.defaultTab)
          ? prefs.defaultTab
          : VaultTab.all,
      sortOption: prefs.defaultSort,
      isGridView: prefs.layout == VaultViewLayout.grid,
      viewLayout: prefs.layout,
    );
  }

  VaultNotifier(this._repository, this._ref) : super(_initialState(_ref)) {
    _ref.listen<VaultPreferences>(vaultPreferencesProvider, (previous, next) {
      if (!mounted) return;
      var updated = state;
      var needsReload = false;

      if (previous?.layout != next.layout) {
        updated = updated.copyWith(
          isGridView: next.layout == VaultViewLayout.grid,
          viewLayout: next.layout,
        );
      }

      final visibleTabs = next.orderedVisibleTabs;
      if (!visibleTabs.contains(updated.activeTab)) {
        updated = updated.copyWith(
          activeTab: visibleTabs.contains(next.defaultTab)
              ? next.defaultTab
              : VaultTab.all,
          selectedMaterialIds: {},
          isBulkSelectionMode: false,
        );
        needsReload = true;
      } else if (!_hasUserSelectedTab &&
          !_hasAppliedLoadedPrefs &&
          previous?.defaultTab != next.defaultTab) {
        updated = updated.copyWith(activeTab: next.defaultTab);
        needsReload = true;
      }

      if (!_hasUserSelectedSort &&
          !_hasAppliedLoadedPrefs &&
          previous?.defaultSort != next.defaultSort) {
        updated = updated.copyWith(sortOption: next.defaultSort);
        needsReload = true;
      }

      _hasAppliedLoadedPrefs = true;
      if (updated != state) {
        state = updated;
        if (needsReload) {
          loadData();
        }
      }
    });
    Future.microtask(() => init());
  }

  String get _currentUserId {
    try {
      final authRepo = _ref.read(authRepositoryProvider);
      return authRepo.getCurrentUser()?.id ?? 'guest';
    } catch (_) {
      return 'guest';
    }
  }

  String? get _currentWorkspaceId {
    final academicState = _ref.read(academicWorkspaceProvider);
    return academicState.activeWorkspace?.id;
  }

  /// Bootstraps default labels and loads initial materials and folders.
  Future<void> init() {
    _initFuture ??= _performInit();
    return _initFuture!;
  }

  Future<void> _performInit() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final userId = _currentUserId;
    final workspaceId = _currentWorkspaceId;

    try {
      await _repository.ensureInitialized(userId: userId, workspaceId: workspaceId);
      if (!mounted) return;
      final labels = await _repository.getLabels(userId: userId, workspaceId: workspaceId);
      if (!mounted) return;
      state = state.copyWith(labels: labels);
      await loadData();
    } catch (e) {
      debugPrint('Error initializing vault: $e');
      if (mounted) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'We couldn\'t load your vault materials.',
        );
      }
    }
  }

  /// Reloads materials and folders according to active tab, filter, and sort.
  Future<void> loadData() async {
    if (!mounted) return;
    final userId = _currentUserId;
    final workspaceId = _currentWorkspaceId;

    try {
      // Build filter according to active tab
      MaterialFilter activeFilter = state.filter.copyWith(
        searchQuery: state.searchQuery,
      );

      switch (state.activeTab) {
        case VaultTab.all:
        case VaultTab.subjects:
          activeFilter = activeFilter.copyWith(
            isFavoriteOnly: false,
            isArchivedOnly: false,
          );
          break;
        case VaultTab.recent:
          activeFilter = activeFilter.copyWith(
            isFavoriteOnly: false,
            isArchivedOnly: false,
          );
          break;
        case VaultTab.favorites:
          activeFilter = activeFilter.copyWith(
            isFavoriteOnly: true,
            isArchivedOnly: false,
          );
          break;
        case VaultTab.folders:
          activeFilter = activeFilter.copyWith(
            folderId: state.selectedFolderId,
            clearFolder: state.selectedFolderId == null,
            isArchivedOnly: false,
          );
          break;
        case VaultTab.downloads:
          activeFilter = activeFilter.copyWith(
            isFavoriteOnly: false,
            isArchivedOnly: false,
          );
          break;
        case VaultTab.trash:
          activeFilter = activeFilter.copyWith(
            isFavoriteOnly: false,
            isArchivedOnly: true,
          );
          break;
      }

      // Sort strategy: force recentlyOpened for Recent tab
      final sort = state.activeTab == VaultTab.recent
          ? MaterialSortOption.recentlyOpened
          : state.sortOption;

      // Query materials
      final materials = await _repository.getMaterials(
        userId: userId,
        workspaceId: workspaceId,
        filter: activeFilter,
        sort: sort,
      );

      // Query folders (only needed when on Folders tab or browsing root)
      List<VaultFolder> folders = [];
      List<VaultFolder> breadcrumbs = [];

      if (state.activeTab == VaultTab.folders) {
        folders = await _repository.getFolders(
          userId: userId,
          workspaceId: workspaceId,
          parentId: state.selectedFolderId,
        );

        if (state.selectedFolderId != null) {
          breadcrumbs = await _repository.getBreadcrumbs(state.selectedFolderId!);
        }
      }

      if (mounted) {
        state = state.copyWith(
          materials: materials,
          folders: folders,
          folderBreadcrumbs: breadcrumbs,
          isLoading: false,
          clearError: true,
        );
      }
    } catch (e) {
      debugPrint('Error loading vault data: $e');
      if (mounted) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Unable to load study materials.',
        );
      }
    }
  }

  /// Switches active top-level tab (All, Recent, Favorites, Folders, Archive).
  void setTab(VaultTab tab) {
    _hasUserSelectedTab = true;
    if (state.activeTab == tab) return;
    state = state.copyWith(
      activeTab: tab,
      selectedMaterialIds: {},
      isBulkSelectionMode: false,
    );
    loadData();
  }

  /// Drills down into a folder or navigates back up.
  void selectFolder(String? folderId) {
    state = state.copyWith(
      selectedFolderId: folderId,
      clearSelectedFolder: folderId == null,
      selectedMaterialIds: {},
      isBulkSelectionMode: false,
    );
    loadData();
  }

  /// Sets live debounced search query.
  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
    loadData();
  }

  /// Applies user filter criteria.
  void applyFilter(MaterialFilter filter) {
    state = state.copyWith(filter: filter);
    loadData();
  }

  /// Updates sort strategy.
  void setSort(MaterialSortOption sort) {
    _hasUserSelectedSort = true;
    state = state.copyWith(sortOption: sort);
    loadData();
  }

  /// Sets whether materials are displayed in grid mode while preserving compact mode.
  void setGridMode(bool isGrid) {
    final nextLayout = isGrid
        ? VaultViewLayout.grid
        : (state.viewLayout == VaultViewLayout.compact
            ? VaultViewLayout.compact
            : VaultViewLayout.list);
    state = state.copyWith(isGridView: isGrid, viewLayout: nextLayout);
  }

  /// Sets the explicit Vault view layout mode (grid, list, or compact).
  void setViewLayout(VaultViewLayout layout) {
    state = state.copyWith(
      isGridView: layout == VaultViewLayout.grid,
      viewLayout: layout,
    );
  }

  /// Cycles through List, Grid, and Compact view layouts.
  void toggleViewMode() {
    final nextLayout = switch (state.viewLayout) {
      VaultViewLayout.list => VaultViewLayout.grid,
      VaultViewLayout.grid => VaultViewLayout.compact,
      VaultViewLayout.compact => VaultViewLayout.list,
    };
    setViewLayout(nextLayout);
  }

  // ===========================================================================
  // BULK SELECTION ACTIONS
  // ===========================================================================

  void toggleBulkMode() {
    final next = !state.isBulkSelectionMode;
    state = state.copyWith(
      isBulkSelectionMode: next,
      selectedMaterialIds: next ? state.selectedMaterialIds : {},
    );
  }

  void toggleSelectMaterial(String id) {
    final updated = Set<String>.from(state.selectedMaterialIds);
    if (updated.contains(id)) {
      updated.remove(id);
    } else {
      updated.add(id);
    }
    state = state.copyWith(
      selectedMaterialIds: updated,
      isBulkSelectionMode: updated.isNotEmpty || state.isBulkSelectionMode,
    );
  }

  void selectAll() {
    final allIds = state.materials.map((m) => m.id).toSet();
    state = state.copyWith(
      selectedMaterialIds: allIds,
      isBulkSelectionMode: true,
    );
  }

  void clearSelection() {
    state = state.copyWith(
      selectedMaterialIds: {},
      isBulkSelectionMode: false,
    );
  }

  Future<void> bulkMove({
    String? workspaceId,
    String? academicPeriodId,
    String? subjectId,
    String? folderId,
  }) async {
    final ids = state.selectedMaterialIds.toList();
    if (ids.isEmpty) return;

    await _repository.bulkMove(
      ids,
      workspaceId: workspaceId,
      academicPeriodId: academicPeriodId,
      subjectId: subjectId,
      folderId: folderId,
    );
    clearSelection();
    await loadData();
  }

  Future<void> bulkAddLabels(List<String> labelIds) async {
    final ids = state.selectedMaterialIds.toList();
    if (ids.isEmpty || labelIds.isEmpty) return;

    await _repository.bulkAddLabels(ids, labelIds);
    clearSelection();
    await loadData();
  }

  Future<void> bulkArchive() async {
    final ids = state.selectedMaterialIds.toList();
    if (ids.isEmpty) return;

    await _repository.bulkArchive(ids);
    clearSelection();
    await loadData();
  }

  Future<void> bulkDelete() async {
    final ids = state.selectedMaterialIds.toList();
    if (ids.isEmpty) return;

    await _repository.bulkDelete(ids);
    clearSelection();
    await loadData();
  }

  // ===========================================================================
  // SINGLE MATERIAL ACTIONS
  // ===========================================================================

  Future<void> toggleFavorite(String id) async {
    final material = state.materials.where((m) => m.id == id).firstOrNull;
    if (material == null) return;
    await _repository.toggleFavorite(id, !material.isFavorite);
    await loadData();
  }

  Future<void> renameMaterial(String id, String newTitle) async {
    await _repository.renameMaterial(id, newTitle);
    await loadData();
  }

  Future<void> moveMaterial(
    String id, {
    String? workspaceId,
    String? academicPeriodId,
    String? subjectId,
    String? folderId,
  }) async {
    await _repository.moveMaterial(
      id,
      workspaceId: workspaceId,
      academicPeriodId: academicPeriodId,
      subjectId: subjectId,
      folderId: folderId,
    );
    await loadData();
  }

  Future<void> copyMaterial(
    String id, {
    String? targetFolderId,
    String? targetSubjectId,
  }) async {
    final source = await _repository.getMaterialById(id);
    if (source == null) return;

    String? copiedPath = source.filePath;
    if (copiedPath != null && copiedPath.isNotEmpty) {
      try {
        final srcFile = File(copiedPath);
        if (await srcFile.exists()) {
          final ext = p.extension(copiedPath);
          final base = p.basenameWithoutExtension(copiedPath);
          final dir = p.dirname(copiedPath);
          final dest = p.join(dir, '${base}_copy_${DateTime.now().millisecondsSinceEpoch}$ext');
          await srcFile.copy(dest);
          copiedPath = dest;
        }
      } catch (e) {
        debugPrint('VaultNotifier.copyMaterial file copy warning: $e');
      }
    }

    await _repository.createMaterial(
      userId: source.userId,
      title: '${source.title} (Copy)',
      type: source.type,
      workspaceId: source.workspaceId,
      academicPeriodId: source.academicPeriodId,
      subjectId: targetSubjectId ?? source.subjectId,
      folderId: targetFolderId ?? source.folderId,
      description: source.description,
      originalFileName: source.originalFileName,
      content: source.content,
      filePath: copiedPath,
      storagePath: source.storagePath,
      mimeType: source.mimeType,
      fileSize: source.fileSize,
      remoteUrl: source.remoteUrl,
      labelIds: source.labels.map((l) => l.id).toList(),
      isFavorite: false,
      isInbox: source.isInbox,
      source: source.source ?? 'Copied',
      importStatus: source.importStatus,
      contentHash: source.contentHash,
    );
    await loadData();
  }

  Future<int> bulkCopy({
    String? targetFolderId,
    String? targetSubjectId,
  }) async {
    final ids = state.selectedMaterialIds.toList();
    if (ids.isEmpty) return 0;

    int count = 0;
    for (final id in ids) {
      await copyMaterial(
        id,
        targetFolderId: targetFolderId,
        targetSubjectId: targetSubjectId,
      );
      count++;
    }
    clearSelection();
    await loadData();
    return count;
  }

  Future<void> archiveMaterial(String id) async {
    await _repository.archiveMaterial(id);
    await loadData();
  }

  Future<void> restoreMaterial(String id) async {
    await _repository.restoreMaterial(id);
    await loadData();
  }

  Future<void> markOpened(String id) async {
    await _repository.markOpened(id);
  }

  Future<void> deleteMaterial(String id) async {
    state = state.copyWith(
      materials: state.materials.where((m) => m.id != id).toList(),
      selectedMaterialIds: state.selectedMaterialIds.where((it) => it != id).toSet(),
    );
    await _repository.deleteMaterial(id);
    await loadData();
  }

  // ===========================================================================
  // FOLDER & LABEL MANAGEMENT
  // ===========================================================================

  Future<VaultFolder> createFolder(
    String name, {
    String? parentId,
    String? subjectId,
  }) async {
    final userId = _currentUserId;
    final workspaceId = _currentWorkspaceId;

    final folder = await _repository.createFolder(
      userId: userId,
      name: name,
      workspaceId: workspaceId,
      subjectId: subjectId,
      parentId: parentId ?? state.selectedFolderId,
    );
    await loadData();
    return folder;
  }

  Future<void> renameFolder(String folderId, String newName) async {
    await _repository.renameFolder(folderId, newName);
    await loadData();
  }

  Future<void> moveFolder(String folderId, String? newParentId) async {
    await _repository.moveFolder(folderId, newParentId);
    await loadData();
  }

  Future<void> deleteFolder(
    String folderId, {
    bool deleteContents = false,
    String? moveContentsToParentId,
  }) async {
    await _repository.deleteFolder(
      folderId,
      deleteContents: deleteContents,
      moveContentsToParentId: moveContentsToParentId,
    );
    if (state.selectedFolderId == folderId) {
      state = state.copyWith(clearSelectedFolder: true);
    }
    await loadData();
  }

  Future<VaultLabel> createLabel(String name, {String? colorHex}) async {
    final userId = _currentUserId;
    final workspaceId = _currentWorkspaceId;
    final label = await _repository.createLabel(
      userId: userId,
      name: name,
      colorHex: colorHex,
      workspaceId: workspaceId,
    );
    final labels = await _repository.getLabels(userId: userId, workspaceId: workspaceId);
    state = state.copyWith(labels: labels);
    return label;
  }

  Future<void> renameLabel(String labelId, String newName) async {
    await _repository.renameLabel(labelId, newName);
    final userId = _currentUserId;
    final labels = await _repository.getLabels(userId: userId, workspaceId: _currentWorkspaceId);
    state = state.copyWith(labels: labels);
  }

  Future<void> deleteLabel(String labelId) async {
    await _repository.deleteLabel(labelId);
    final userId = _currentUserId;
    final labels = await _repository.getLabels(userId: userId, workspaceId: _currentWorkspaceId);
    state = state.copyWith(labels: labels);
    await loadData();
  }

  Future<void> setMaterialLabels(String materialId, List<String> labelIds) async {
    await _repository.setMaterialLabels(materialId, labelIds);
    await loadData();
  }
}

/// Main Vault provider.
final vaultProvider = StateNotifierProvider<VaultNotifier, VaultState>((ref) {
  final repo = ref.watch(vaultRepositoryProvider);
  return VaultNotifier(repo, ref);
});
