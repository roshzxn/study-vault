import 'package:flutter/foundation.dart';
import "package:study_vault/core/error/result.dart";
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/error/failures.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import '../../data/repositories/vault_repository.dart';
import '../../domain/models/models.dart';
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
  static const int _pageSize = 20;

  VaultNotifier(this._repository, this._ref) : super(const VaultState()) {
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

    final initRes = await _repository.ensureInitialized(userId: userId, workspaceId: workspaceId);
    if (initRes is FailureResult) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: initRes.failure.message,
      );
      return;
    }

    final labelsRes = await _repository.getLabels(userId: userId, workspaceId: workspaceId);
    labelsRes.fold(
      (labels) {
        state = state.copyWith(labels: labels);
        loadData();
      },
      (failure) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: failure.message,
        );
      },
    );
  }

  /// Reloads materials and folders according to active tab, filter, and sort.
  /// Resets pagination.
  Future<void> loadData() async {
    state = state.copyWith(
      isLoading: true,
      currentPage: 0,
      hasMore: true,
      materials: [],
      clearError: true,
    );

    await _fetchMaterials(page: 0);
    await _fetchFoldersAndBreadcrumbs();
  }

  /// Fetches a specific page of materials and updates the state.
  Future<void> _fetchMaterials({required int page}) async {
    final userId = _currentUserId;
    final workspaceId = _currentWorkspaceId;

    MaterialFilter activeFilter = state.filter.copyWith(
      searchQuery: state.searchQuery,
    );

    switch (state.activeTab) {
      case VaultTab.all:
      case VaultTab.subjects:
        activeFilter = activeFilter.copyWith(isFavoriteOnly: false, isArchivedOnly: false);
        break;
      case VaultTab.recent:
        activeFilter = activeFilter.copyWith(isFavoriteOnly: false, isArchivedOnly: false);
        break;
      case VaultTab.favorites:
        activeFilter = activeFilter.copyWith(isFavoriteOnly: true, isArchivedOnly: false);
        break;
      case VaultTab.folders:
        activeFilter = activeFilter.copyWith(
          folderId: state.selectedFolderId,
          clearFolder: state.selectedFolderId == null,
          isArchivedOnly: false,
        );
        break;
      case VaultTab.downloads:
        activeFilter = activeFilter.copyWith(isFavoriteOnly: false, isArchivedOnly: false);
        break;
      case VaultTab.trash:
        activeFilter = activeFilter.copyWith(isFavoriteOnly: false, isArchivedOnly: true);
        break;
    }

    final sort = state.activeTab == VaultTab.recent
        ? MaterialSortOption.recentlyOpened
        : state.sortOption;

    final materialsRes = await _repository.getMaterials(
      userId: userId,
      workspaceId: workspaceId,
      filter: activeFilter,
      sort: sort,
      limit: _pageSize,
      offset: page * _pageSize,
    );

    if (materialsRes is FailureResult) {
      state = state.copyWith(
        isLoading: false,
        isPaginationLoading: false,
        errorMessage: materialsRes.failure.message,
      );
      return;
    }

    final newMaterials = (materialsRes as Success).value;
    final hasMore = newMaterials.length == _pageSize;

    if (mounted) {
      state = state.copyWith(
        materials: page == 0 ? newMaterials : [...state.materials, ...newMaterials],
        currentPage: page,
        hasMore: hasMore,
        isLoading: page == 0 ? false : state.isLoading,
        isPaginationLoading: false,
      );
    }
  }

  /// Loads the next page of materials.
  Future<void> loadMore() async {
    if (state.isLoading || state.isPaginationLoading || !state.hasMore) return;

    state = state.copyWith(isPaginationLoading: true);
    await _fetchMaterials(page: state.currentPage + 1);
  }

  /// Fetches folders and breadcrumbs when needed.
  Future<void> _fetchFoldersAndBreadcrumbs() async {
    if (state.activeTab != VaultTab.folders) return;

    final userId = _currentUserId;
    final workspaceId = _currentWorkspaceId;

    final foldersRes = await _repository.getFolders(
      userId: userId,
      workspaceId: workspaceId,
      parentId: state.selectedFolderId,
    );

    List<VaultFolder> folders = [];
    if (foldersRes is Success) {
      folders = foldersRes.value;
    } else if (foldersRes is FailureResult) {
      state = state.copyWith(errorMessage: foldersRes.failure.message);
    }

    List<VaultFolder> breadcrumbs = [];
    if (state.selectedFolderId != null) {
      final breadRes = await _repository.getBreadcrumbs(state.selectedFolderId!);
      if (breadRes is Success) {
        breadcrumbs = breadRes.value;
      }
    }

    if (mounted) {
      state = state.copyWith(
        folders: folders,
        folderBreadcrumbs: breadcrumbs,
      );
    }
  }

  void setTab(VaultTab tab) {
    if (state.activeTab == tab) return;
    state = state.copyWith(
      activeTab: tab,
      selectedMaterialIds: {},
      isBulkSelectionMode: false,
    );
    loadData();
  }

  void selectFolder(String? folderId) {
    state = state.copyWith(
      selectedFolderId: folderId,
      clearSelectedFolder: folderId == null,
      selectedMaterialIds: {},
      isBulkSelectionMode: false,
    );
    loadData();
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
    loadData();
  }

  void applyFilter(MaterialFilter filter) {
    state = state.copyWith(filter: filter);
    loadData();
  }

  void setSort(MaterialSortOption sort) {
    state = state.copyWith(sortOption: sort);
    loadData();
  }

  void toggleViewMode() {
    state = state.copyWith(isGridView: !state.isGridView);
  }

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

    final res = await _repository.bulkMove(
      ids,
      workspaceId: workspaceId,
      academicPeriodId: academicPeriodId,
      subjectId: subjectId,
      folderId: folderId,
    );
    
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      clearSelection();
      await loadData();
    }
  }

  Future<void> bulkAddLabels(List<String> labelIds) async {
    final ids = state.selectedMaterialIds.toList();
    if (ids.isEmpty || labelIds.isEmpty) return;

    final res = await _repository.bulkAddLabels(ids, labelIds);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      clearSelection();
      await loadData();
    }
  }

  Future<void> bulkArchive() async {
    final ids = state.selectedMaterialIds.toList();
    if (ids.isEmpty) return;

    final res = await _repository.bulkArchive(ids);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      clearSelection();
      await loadData();
    }
  }

  Future<void> bulkDelete() async {
    final ids = state.selectedMaterialIds.toList();
    if (ids.isEmpty) return;

    final res = await _repository.bulkDelete(ids);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      state = state.copyWith(
        materials: state.materials.where((m) => !ids.contains(m.id)).toList(),
        selectedMaterialIds: {},
      );
      clearSelection();
      await loadData();
    }
  }

  Future<void> toggleFavorite(String id) async {
    final material = state.materials.where((m) => m.id == id).firstOrNull;
    if (material == null) return;
    final res = await _repository.toggleFavorite(id, !material.isFavorite);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      await loadData();
    }
  }

  Future<void> renameMaterial(String id, String newTitle) async {
    final res = await _repository.renameMaterial(id, newTitle);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      await loadData();
    }
  }

  Future<void> moveMaterial(
    String id, {
    String? workspaceId,
    String? academicPeriodId,
    String? subjectId,
    String? folderId,
  }) async {
    final res = await _repository.moveMaterial(
      id,
      workspaceId: workspaceId,
      academicPeriodId: academicPeriodId,
      subjectId: subjectId,
      folderId: folderId,
    );
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      await loadData();
    }
  }

  Future<void> archiveMaterial(String id) async {
    final res = await _repository.archiveMaterial(id);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      await loadData();
    }
  }

  Future<void> restoreMaterial(String id) async {
    final res = await _repository.restoreMaterial(id);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      await loadData();
    }
  }

  Future<void> markOpened(String id) async {
    final res = await _repository.markOpened(id);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    }
  }

  Future<void> deleteMaterial(String id) async {
    final res = await _repository.deleteMaterial(id);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      state = state.copyWith(
        materials: state.materials.where((m) => m.id != id).toList(),
        selectedMaterialIds: state.selectedMaterialIds.where((it) => it != id).toSet(),
      );
      await loadData();
    }
  }

  Future<VaultFolder> createFolder(
    String name, {
    String? parentId,
    String? subjectId,
  }) async {
    final userId = _currentUserId;
    final workspaceId = _currentWorkspaceId;

    final res = await _repository.createFolder(
      userId: userId,
      name: name,
      workspaceId: workspaceId,
      subjectId: subjectId,
      parentId: parentId ?? state.selectedFolderId,
    );
    
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
      throw res.failure;
    }
    
    await loadData();
    return (res as Success).value;
  }

  Future<void> renameFolder(String folderId, String newName) async {
    final res = await _repository.renameFolder(folderId, newName);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      await loadData();
    }
  }

  Future<void> moveFolder(String folderId, String? newParentId) async {
    final res = await _repository.moveFolder(folderId, newParentId);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      await loadData();
    }
  }

  Future<void> deleteFolder(
    String folderId, {
    bool deleteContents = false,
    String? moveContentsToParentId,
  }) async {
    final res = await _repository.deleteFolder(
      folderId,
      deleteContents: deleteContents,
      moveContentsToParentId: moveContentsToParentId,
    );
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      if (state.selectedFolderId == folderId) {
        state = state.copyWith(clearSelectedFolder: true);
      }
      await loadData();
    }
  }

  Future<VaultLabel> createLabel(String name, {String? colorHex}) async {
    final userId = _currentUserId;
    final workspaceId = _currentWorkspaceId;
    final res = await _repository.createLabel(
      userId: userId,
      name: name,
      colorHex: colorHex,
      workspaceId: workspaceId,
    );
    
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
      throw res.failure;
    }
    
    final labelsRes = await _repository.getLabels(userId: userId, workspaceId: workspaceId);
    if (labelsRes is Success) {
      state = state.copyWith(labels: labelsRes.value);
    }
    return (res as Success).value;
  }

  Future<void> renameLabel(String labelId, String newName) async {
    final res = await _repository.renameLabel(labelId, newName);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      final userId = _currentUserId;
      final labelsRes = await _repository.getLabels(userId: userId, workspaceId: _currentWorkspaceId);
      if (labelsRes is Success) {
        state = state.copyWith(labels: labelsRes.value);
      }
    }
  }

  Future<void> deleteLabel(String labelId) async {
    final res = await _repository.deleteLabel(labelId);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      final userId = _currentUserId;
      final labelsRes = await _repository.getLabels(userId: userId, workspaceId: _currentWorkspaceId);
      if (labelsRes is Success) {
        state = state.copyWith(labels: labelsRes.value);
      }
      await loadData();
    }
  }

  Future<void> setMaterialLabels(String materialId, List<String> labelIds) async {
    final res = await _repository.setMaterialLabels(materialId, labelIds);
    if (res is FailureResult) {
      state = state.copyWith(errorMessage: res.failure.message);
    } else {
      await loadData();
    }
  }
}

/// Main Vault provider.
final vaultProvider = StateNotifierProvider<VaultNotifier, VaultState>((ref) {
  final repo = ref.watch(vaultRepositoryProvider);
  return VaultNotifier(repo, ref);
});
