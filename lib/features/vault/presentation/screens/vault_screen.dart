import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/core/tutorials/tutorial_models.dart';
import 'package:study_vault/core/tutorials/tutorial_overlay_sheet.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import '../../domain/models/models.dart';
import '../../domain/models/vault_preferences.dart';
import '../providers/vault_preferences_provider.dart';
import '../providers/vault_provider.dart';
import '../widgets/bulk_action_bar.dart';
import '../widgets/create_folder_dialog.dart';
import '../widgets/customize_vault_sheet.dart';
import '../widgets/delete_folder_dialog.dart';
import '../widgets/filter_bottom_sheet.dart';
import '../widgets/folder_breadcrumbs.dart';
import '../widgets/folder_card.dart';
import '../widgets/label_picker_dialog.dart';
import '../widgets/material_action_sheet.dart';
import '../widgets/material_card.dart';
import '../widgets/material_list_row.dart';
import '../widgets/move_dialog.dart';
import '../widgets/rename_dialog.dart';
import '../widgets/sort_bottom_sheet.dart';
import '../widgets/vault_search_bar.dart';
import '../../../sharing/presentation/widgets/share_material_dialog.dart';
import '../../../sharing/presentation/widgets/share_to_group_dialog.dart';
import '../../../sharing/presentation/screens/create_study_pack_screen.dart';
import '../../../ai/presentation/providers/chat_provider.dart';
import '../../../dashboard/presentation/providers/dashboard_provider.dart';
import '../../../dashboard/presentation/widgets/subject_card.dart';
import 'package:study_vault/core/design/widgets/add_material_sheet.dart';

/// Primary central Vault library screen.
/// Implements complete material, folder, label, search, filter, and bulk operations.
class VaultScreen extends ConsumerStatefulWidget {
  const VaultScreen({super.key});

  @override
  ConsumerState<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends ConsumerState<VaultScreen> {
  // ===========================================================================
  // DIALOG & ACTION HANDLERS
  // ===========================================================================

  void _handleOpenFilters(BuildContext context, VaultState state) {
    final academicState = ref.read(academicWorkspaceProvider);
    FilterBottomSheet.show(
      context: context,
      currentFilter: state.filter,
      availableSubjects: academicState.subjects,
      availableLabels: state.labels,
      onApply: (filter) => ref.read(vaultProvider.notifier).applyFilter(filter),
    );
  }

  void _handleOpenSort(BuildContext context, VaultState state) {
    SortBottomSheet.show(
      context: context,
      currentSort: state.sortOption,
      onSelectSort: (sort) => ref.read(vaultProvider.notifier).setSort(sort),
    );
  }

  void _handleCreateFolder(BuildContext context) async {
    final name = await CreateFolderDialog.show(context: context);
    if (name != null && name.trim().isNotEmpty) {
      await ref.read(vaultProvider.notifier).createFolder(name.trim());
    }
  }

  void _handleRenameFolder(BuildContext context, VaultFolder folder) async {
    final newName = await RenameDialog.show(
      context: context,
      title: 'Rename Folder',
      initialValue: folder.name,
      labelText: 'Folder Name',
    );
    if (newName != null && newName.trim().isNotEmpty) {
      await ref.read(vaultProvider.notifier).renameFolder(folder.id, newName.trim());
    }
  }

  void _handleMoveFolder(BuildContext context, VaultFolder folder) async {
    final academicState = ref.read(academicWorkspaceProvider);
    final vaultRepo = ref.read(vaultRepositoryProvider);
    final allFolders = await vaultRepo.getFolders(
      userId: folder.userId,
      workspaceId: folder.workspaceId,
    );

    if (!context.mounted) return;
    final destination = await MoveDialog.show(
      context: context,
      title: 'Move "${folder.name}"',
      availableSubjects: academicState.subjects,
      availableFolders: allFolders,
      currentFolderId: folder.parentId,
      movingFolderId: folder.id,
    );

    if (destination != null) {
      await ref.read(vaultProvider.notifier).moveFolder(folder.id, destination.folderId);
    }
  }

  void _handleDeleteFolder(BuildContext context, VaultFolder folder) async {
    final action = await DeleteFolderDialog.show(
      context: context,
      folder: folder,
    );

    if (action == DeleteFolderAction.deleteAll) {
      await ref.read(vaultProvider.notifier).deleteFolder(folder.id, deleteContents: true);
    } else if (action == DeleteFolderAction.moveContentsAndDelete) {
      await ref.read(vaultProvider.notifier).deleteFolder(
        folder.id,
        deleteContents: false,
        moveContentsToParentId: folder.parentId,
      );
    }
  }

  void _handleRenameMaterial(BuildContext context, MaterialItem material) async {
    final newTitle = await RenameDialog.show(
      context: context,
      title: 'Rename Material',
      initialValue: material.title,
      labelText: 'Display Title',
    );
    if (newTitle != null && newTitle.trim().isNotEmpty) {
      await ref.read(vaultProvider.notifier).renameMaterial(material.id, newTitle.trim());
    }
  }

  void _handleMoveMaterial(BuildContext context, MaterialItem material) async {
    final academicState = ref.read(academicWorkspaceProvider);
    final vaultRepo = ref.read(vaultRepositoryProvider);
    final allFolders = await vaultRepo.getFolders(
      userId: material.userId,
      workspaceId: material.workspaceId,
    );

    if (!context.mounted) return;
    final destination = await MoveDialog.show(
      context: context,
      title: 'Move "${material.title}"',
      availableSubjects: academicState.subjects,
      availableFolders: allFolders,
      currentSubjectId: material.subjectId,
      currentFolderId: material.folderId,
    );

    if (destination != null) {
      await ref.read(vaultProvider.notifier).moveMaterial(
        material.id,
        subjectId: destination.subjectId,
        folderId: destination.folderId,
      );
    }
  }

  void _handleCopyMaterial(BuildContext context, MaterialItem material) async {
    await ref.read(vaultProvider.notifier).copyMaterial(material.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Copied "${material.title}"')),
      );
    }
  }

  void _handleBulkCopy(BuildContext context, VaultState state) async {
    final copiedCount = await ref.read(vaultProvider.notifier).bulkCopy();
    if (context.mounted && copiedCount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Duplicated $copiedCount ${copiedCount == 1 ? 'material' : 'materials'}')),
      );
    }
  }

  void _handleEditLabels(BuildContext context, MaterialItem material, VaultState state) async {
    final selectedIds = await LabelPickerDialog.show(
      context: context,
      availableLabels: state.labels,
      initialSelectedLabelIds: material.labels.map((l) => l.id).toList(),
      onCreateLabel: (name) => ref.read(vaultProvider.notifier).createLabel(name),
    );

    if (selectedIds != null) {
      await ref.read(vaultProvider.notifier).setMaterialLabels(material.id, selectedIds);
    }
  }

  void _handleDeleteMaterial(BuildContext context, MaterialItem material) async {
    final confirmed = await AppModal.confirmCupertino(
      context: context,
      title: 'Delete "${material.title}"?',
      message: 'This action will permanently remove this material from your vault.',
      confirmText: 'Delete',
      isDestructive: true,
    );

    if (confirmed) {
      await ref.read(vaultProvider.notifier).deleteMaterial(material.id);
    }
  }

  void _handleBulkMove(BuildContext context, VaultState state) async {
    final academicState = ref.read(academicWorkspaceProvider);
    final vaultRepo = ref.read(vaultRepositoryProvider);
    final allFolders = await vaultRepo.getFolders(
      userId: academicState.activeWorkspace?.userId ?? 'guest',
      workspaceId: academicState.activeWorkspace?.id,
    );

    if (!context.mounted) return;
    final destination = await MoveDialog.show(
      context: context,
      title: 'Move ${state.selectedCount} Materials',
      availableSubjects: academicState.subjects,
      availableFolders: allFolders,
    );

    if (destination != null) {
      await ref.read(vaultProvider.notifier).bulkMove(
        subjectId: destination.subjectId,
        folderId: destination.folderId,
      );
    }
  }

  void _handleBulkLabel(BuildContext context, VaultState state) async {
    final selectedIds = await LabelPickerDialog.show(
      context: context,
      availableLabels: state.labels,
      initialSelectedLabelIds: [],
      onCreateLabel: (name) => ref.read(vaultProvider.notifier).createLabel(name),
    );

    if (selectedIds != null && selectedIds.isNotEmpty) {
      await ref.read(vaultProvider.notifier).bulkAddLabels(selectedIds);
    }
  }

  void _handleBulkShare(BuildContext context, VaultState state) {
    final selectedIds = state.selectedMaterialIds.toList();
    final titles = <String, String>{};
    for (final m in state.materials) {
      if (selectedIds.contains(m.id)) {
        titles[m.id] = m.title;
      }
    }
    ShareMaterialDialog.show(
      context: context,
      multipleResourceIds: selectedIds,
      resourceTitles: titles,
    );
  }

  void _handleBulkCreatePack(BuildContext context, VaultState state) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreateStudyPackScreen(
          initialMaterialIds: state.selectedMaterialIds.toList(),
        ),
      ),
    );
  }

  void _handleBulkAskAi(BuildContext context, VaultState state) {
    final selectedIds = state.selectedMaterialIds.toList();
    final selectedMap = <String, String>{};
    for (final m in state.materials) {
      if (selectedIds.contains(m.id)) {
        selectedMap[m.id] = m.title;
      }
    }
    if (selectedMap.isEmpty) return;
    ref.read(chatProvider.notifier).setSelectedMaterials(selectedMap);
    ref.read(vaultProvider.notifier).clearSelection();
    context.push('/ai');
  }

  void _handleBulkDelete(BuildContext context, VaultState state) async {
    final count = state.selectedCount;
    final confirmed = await AppModal.confirmCupertino(
      context: context,
      title: 'Delete $count materials?',
      message: 'This action will permanently remove the selected materials from your vault.',
      confirmText: 'Delete $count',
      isDestructive: true,
    );

    if (confirmed) {
      await ref.read(vaultProvider.notifier).bulkDelete();
    }
  }

  // ===========================================================================
  // BUILD UI
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(vaultProvider);
    final notifier = ref.read(vaultProvider.notifier);
    final prefs = ref.watch(vaultPreferencesProvider);
    final prefsNotifier = ref.read(vaultPreferencesProvider.notifier);
    final accent = PersonalizationScope.of(context).accent.adaptive(context);
    final isDark = AppColors.isDark(context);

    final currentFolderName = state.selectedFolderId != null
        ? state.folders.where((f) => f.id == state.selectedFolderId).firstOrNull?.name
        : null;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButtonLocation: const FloatingAboveNavLocation(hasBottomNav: false),
      floatingActionButton: state.isBulkSelectionMode
          ? null
          : ContextualAiFloatingButton(
              heroTag: 'vault_ai_fab',
              folderId: state.selectedFolderId,
              folderName: currentFolderName,
              initialQuery: currentFolderName != null
                  ? 'Help me study all materials in the folder: "$currentFolderName".'
                  : null,
            ),
      body: Stack(
        children: [
          SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    // 1. Top Header: Back pill (mobile) + Title & Actions
                    Padding(
                      padding: const EdgeInsets.only(
                        left: AppSpacing.md,
                        right: AppSpacing.md,
                        top: AppSpacing.md,
                        bottom: AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          if (AppBreakpoints.isMobile(context)) ...[
                            AppGlassIconButton(
                              icon: AppIcons.back,
                              size: 38,
                              iconSize: 18,
                              tooltip: 'Back',
                              onPressed: () {
                                if (Navigator.of(context).canPop()) {
                                  Navigator.of(context).pop();
                                } else {
                                  context.go('/home');
                                }
                              },
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'My Vault',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.headline.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.adaptiveTextPrimary(context),
                                  ),
                                ),
                                Text(
                                  'Central Academic Library',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption.copyWith(
                                    color: AppColors.adaptiveTextSecondary(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Customize Vault glass button
                          AppGlassIconButton(
                            icon: Icons.tune_rounded,
                            size: 38,
                            iconSize: 19,
                            iconColor: AppColors.adaptiveTextPrimary(context),
                            onPressed: () => CustomizeVaultSheet.show(context),
                            tooltip: 'Customize Vault',
                          ),
                          const SizedBox(width: 8),

                          // Add Material quick glass button
                          AppGlassIconButton(
                            icon: Icons.add_rounded,
                            size: 38,
                            iconSize: 21,
                            iconColor: accent,
                            onPressed: () => AddMaterialSheet.show(context, folderId: state.selectedFolderId),
                            tooltip: 'Add Material',
                          ),
                        ],
                      ),
                    ),

                    // 2. Search Bar (Full Width)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
                      child: VaultSearchBar(
                        initialQuery: state.searchQuery,
                        onSearchChanged: notifier.setSearchQuery,
                      ),
                    ),

                    const SizedBox(height: AppSpacing.xs),

                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      child: TutorialInlineBanner(
                        tourId: TutorialId.vault,
                        promptLabel: 'Guide: Organizing Vault & AI badges',
                      ),
                    ),

                    // 3. Top-Level Tabs: stadium Liquid Glass pills honoring visibleTabs
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 2),
                      child: Row(
                        children: prefs.orderedVisibleTabs.map((tab) {
                          final isSelected = state.activeTab == tab;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: AppGlassSurface(
                              pill: true,
                              variant: isSelected ? AppGlassVariant.elevated : AppGlassVariant.subtle,
                              tintColor: isSelected
                                  ? accent.withValues(alpha: isDark ? 0.28 : 0.18)
                                  : null,
                              borderColorOverride: isSelected
                                  ? accent.withValues(alpha: isDark ? 0.85 : 0.72)
                                  : null,
                              borderWidth: isSelected ? 1.25 : 0.85,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                              onTap: () => notifier.setTab(tab),
                              child: Text(
                                tab.label,
                                style: AppTypography.caption.copyWith(
                                  color: isSelected
                                      ? (isDark ? Colors.white : accent)
                                      : AppColors.adaptiveTextSecondary(context),
                                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                    const SizedBox(height: 4),

                    // 4. Secondary Action Row: Filter, Sort, View Mode, Select (stadium Liquid Glass pills)
                    if (prefs.showFilterChips)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final secondaryColor = AppColors.adaptiveTextSecondary(context);
                            final hasActiveFilter = state.filter.activeFilterCount > 0;
                            final isCompactBar = constraints.maxWidth < 400;
                            final pillPadH = isCompactBar ? 9.0 : 11.0;
                            final pillGap = isCompactBar ? 5.0 : 8.0;
                            final sortText = isCompactBar
                                ? switch (state.sortOption) {
                                    MaterialSortOption.recentlyUpdated => 'Updated',
                                    MaterialSortOption.recentlyOpened => 'Opened',
                                    MaterialSortOption.nameAsc => 'A–Z',
                                    MaterialSortOption.nameDesc => 'Z–A',
                                  }
                                : state.sortOption.label;
                            final nextLayout = switch (prefs.layout) {
                              VaultViewLayout.list => VaultViewLayout.grid,
                              VaultViewLayout.grid => VaultViewLayout.compact,
                              VaultViewLayout.compact => VaultViewLayout.list,
                            };
                            final layoutIcon = switch (prefs.layout) {
                              VaultViewLayout.grid => Icons.grid_view_rounded,
                              VaultViewLayout.list => Icons.view_list_rounded,
                              VaultViewLayout.compact => Icons.view_headline_rounded,
                            };

                            return SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // Filter pill
                                        AppGlassSurface(
                                          pill: true,
                                          variant: hasActiveFilter
                                              ? AppGlassVariant.elevated
                                              : AppGlassVariant.subtle,
                                          tintColor: hasActiveFilter
                                              ? accent.withValues(alpha: isDark ? 0.24 : 0.14)
                                              : null,
                                          borderColorOverride: hasActiveFilter
                                              ? accent.withValues(alpha: 0.78)
                                              : null,
                                          borderWidth: hasActiveFilter ? 1.15 : 0.85,
                                          padding: EdgeInsets.symmetric(horizontal: pillPadH, vertical: 6),
                                          onTap: () => _handleOpenFilters(context, state),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.filter_list_rounded,
                                                size: 14,
                                                color: hasActiveFilter ? accent : secondaryColor,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                hasActiveFilter
                                                    ? 'Filter (${state.filter.activeFilterCount})'
                                                    : 'Filter',
                                                style: AppTypography.caption.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: isCompactBar ? 11.5 : 12,
                                                  color: hasActiveFilter ? accent : secondaryColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        SizedBox(width: pillGap),

                                        // Sort pill
                                        AppGlassSurface(
                                          pill: true,
                                          variant: AppGlassVariant.subtle,
                                          padding: EdgeInsets.symmetric(horizontal: pillPadH, vertical: 6),
                                          onTap: () => _handleOpenSort(context, state),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.swap_vert_rounded,
                                                size: 14,
                                                color: secondaryColor,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                sortText,
                                                style: AppTypography.caption.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: isCompactBar ? 11.5 : 12,
                                                  color: secondaryColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(width: pillGap),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // View layout cycle pill (List -> Grid -> Compact)
                                        Tooltip(
                                          message: 'Switch to ${nextLayout.label} view',
                                          child: AppGlassSurface(
                                            pill: true,
                                            variant: AppGlassVariant.subtle,
                                            padding: EdgeInsets.symmetric(horizontal: pillPadH, vertical: 6),
                                            onTap: () {
                                              prefsNotifier.setLayout(nextLayout);
                                              notifier.setViewLayout(nextLayout);
                                            },
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(layoutIcon, color: secondaryColor, size: 14),
                                                const SizedBox(width: 4),
                                                Text(
                                                  prefs.layout.label,
                                                  style: AppTypography.caption.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: isCompactBar ? 11.5 : 12,
                                                    color: secondaryColor,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: pillGap),

                                        // Bulk Select Mode pill
                                        AppGlassSurface(
                                          pill: true,
                                          variant: state.isBulkSelectionMode
                                              ? AppGlassVariant.elevated
                                              : AppGlassVariant.subtle,
                                          tintColor: state.isBulkSelectionMode
                                              ? accent.withValues(alpha: isDark ? 0.24 : 0.14)
                                              : null,
                                          borderColorOverride: state.isBulkSelectionMode
                                              ? accent.withValues(alpha: 0.78)
                                              : null,
                                          borderWidth: state.isBulkSelectionMode ? 1.15 : 0.85,
                                          padding: EdgeInsets.symmetric(horizontal: pillPadH, vertical: 6),
                                          onTap: notifier.toggleBulkMode,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                state.isBulkSelectionMode
                                                    ? Icons.check_circle_rounded
                                                    : Icons.checklist_rounded,
                                                size: 14,
                                                color: state.isBulkSelectionMode ? accent : secondaryColor,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                state.isBulkSelectionMode ? 'Cancel' : 'Select',
                                                style: AppTypography.caption.copyWith(
                                                  color: state.isBulkSelectionMode ? accent : secondaryColor,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: isCompactBar ? 11.5 : 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                    Divider(height: 1, color: AppColors.adaptiveBorder(context)),

                    // Folders Sub-Bar (When on Folders Tab)
                    if (state.activeTab == VaultTab.folders)
                      AppGlassSurface(
                        variant: AppGlassVariant.subtle,
                        borderRadius: BorderRadius.zero,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: FolderBreadcrumbs(
                                rootLabel: 'All Folders',
                                breadcrumbs: state.folderBreadcrumbs,
                                onSelectFolder: notifier.selectFolder,
                              ),
                            ),
                            TextButton.icon(
                              icon: Icon(Icons.create_new_folder_outlined, size: 16, color: accent),
                              label: Text(
                                'New Folder',
                                style: AppTypography.caption.copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onPressed: () => _handleCreateFolder(context),
                            ),
                          ],
                        ),
                      ),

                    // Main Content View
                    Expanded(
                      child: _buildMainContent(context, state, notifier, prefs),
                    ),
                  ],
                ),

                // Bulk Action Bar (floating Liquid Glass pill safely above bottom safe area)
                if (state.isBulkSelectionMode && state.selectedCount > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: MediaQuery.paddingOf(context).bottom + AppSpacing.xs,
                    child: BulkActionBar(
                      selectedCount: state.selectedCount,
                      isAllSelected: state.isAllSelected,
                      onSelectAll: state.isAllSelected ? notifier.clearSelection : notifier.selectAll,
                      onClearSelection: notifier.clearSelection,
                      onMove: () => _handleBulkMove(context, state),
                      onCopy: () => _handleBulkCopy(context, state),
                      onLabel: () => _handleBulkLabel(context, state),
                      onArchive: notifier.bulkArchive,
                      onDelete: () => _handleBulkDelete(context, state),
                      onShare: () => _handleBulkShare(context, state),
                      onCreatePack: () => _handleBulkCreatePack(context, state),
                      onAskAi: () => _handleBulkAskAi(context, state),
                    ),
                  ),
              ],
            ),
          ),
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AppStatusBarScrim(),
          ),
        ],
      ),
    );
  }

  Widget _wrapEmptyScrollable(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(child: child),
          ),
        );
      },
    );
  }

  Widget _buildMainContent(
    BuildContext context,
    VaultState state,
    VaultNotifier notifier,
    VaultPreferences prefs,
  ) {
    final accent = PersonalizationScope.of(context).accent.adaptive(context);
    if (state.isLoading) {
      return Center(
        child: CircularProgressIndicator(color: accent),
      );
    }

    if (state.errorMessage != null) {
      return _wrapEmptyScrollable(
        AppEmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Something went wrong',
          description: state.errorMessage!,
          actionText: 'Try again',
          onAction: notifier.loadData,
        ),
      );
    }

    // Search Empty State
    if (state.isSearching && state.materials.isEmpty && state.folders.isEmpty) {
      return _wrapEmptyScrollable(
        const AppEmptyState(
          icon: Icons.search_off_rounded,
          title: 'No materials found',
          description: 'Try a different search query or reset your filters.',
        ),
      );
    }

    // Subjects Tab Custom Content View
    if (state.activeTab == VaultTab.subjects) {
      final dashboardState = ref.watch(dashboardProvider);
      final subjects = dashboardState.subjects;
      if (subjects.isEmpty) {
        return _wrapEmptyScrollable(
          AppEmptyState(
            icon: Icons.school_outlined,
            title: 'No subjects created yet',
            description: 'Add your courses and subjects to organize your study vault.',
            actionText: 'Manage Subjects',
            onAction: () => context.push('/academic/subjects'),
          ),
        );
      }
      return LayoutBuilder(
        builder: (context, constraints) {
          final isLarge = constraints.maxWidth >= 600;
          return GridView.builder(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppDimensions.bottomNavClearance(context),
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isLarge ? 3 : 2,
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
              childAspectRatio: 0.88,
            ),
            itemCount: subjects.length,
            itemBuilder: (context, index) {
              final item = subjects[index];
              return SubjectCard(
                subjectWithCount: item,
                onTap: () => context.push('/subject/${item.subject.id}'),
              );
            },
          );
        },
      );
    }

    // Tab-Specific Empty States
    if (state.materials.isEmpty && state.folders.isEmpty) {
      switch (state.activeTab) {
        case VaultTab.all:
          return _wrapEmptyScrollable(
            AppEmptyState(
              icon: Icons.folder_open_rounded,
              title: 'No materials yet',
              description: 'Materials you add will appear here in your central library.',
              actionText: 'Add Material',
              onAction: () => AddMaterialSheet.show(context, folderId: state.selectedFolderId),
            ),
          );
        case VaultTab.subjects:
          return _wrapEmptyScrollable(
            const AppEmptyState(
              icon: Icons.school_outlined,
              title: 'No subjects created yet',
              description: 'Add your courses and subjects to organize your study vault.',
            ),
          );
        case VaultTab.recent:
          return _wrapEmptyScrollable(
            const AppEmptyState(
              icon: Icons.schedule_rounded,
              title: 'No recent materials yet',
              description: 'Materials you open or update will appear here.',
            ),
          );
        case VaultTab.favorites:
          return _wrapEmptyScrollable(
            const AppEmptyState(
              icon: Icons.star_outline_rounded,
              title: 'No favorites yet',
              description: 'Tap the star icon on any material to access it quickly here.',
            ),
          );
        case VaultTab.folders:
          return _wrapEmptyScrollable(
            AppEmptyState(
              icon: Icons.create_new_folder_outlined,
              title: 'No folders created yet',
              description: 'Create folders to organize your study materials.',
              actionText: 'New Folder',
              onAction: () => _handleCreateFolder(context),
            ),
          );
        case VaultTab.downloads:
          return _wrapEmptyScrollable(
            const AppEmptyState(
              icon: Icons.download_done_rounded,
              title: 'No downloaded materials',
              description: 'Materials downloaded for offline study will appear here.',
            ),
          );
        case VaultTab.trash:
          return _wrapEmptyScrollable(
            const AppEmptyState(
              icon: Icons.delete_outline_rounded,
              title: 'Trash is empty',
              description: 'Deleted materials are moved to trash before permanent removal.',
            ),
          );
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isLarge = constraints.maxWidth >= 600;
        final crossAxisCount = prefs.gridColumns.clamp(1, 3);
        final isDenseGrid = crossAxisCount == 3 && constraints.maxWidth < 460;
        final textScale =
            MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
        final folderExtent = 72.0 + (textScale - 1.0) * 32.0;
        final materialExtent = switch (crossAxisCount) {
          1 => 182.0 + (textScale - 1.0) * 90.0,
          3 => (isDenseGrid ? 184.0 : 198.0) + (textScale - 1.0) * 90.0,
          _ => 208.0 + (textScale - 1.0) * 110.0,
        };

        return RefreshIndicator(
          onRefresh: notifier.loadData,
          color: accent,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: CustomScrollView(
              slivers: [
                // Folders Section (if any folders present)
                if (state.folders.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      'Folders (${state.folders.length})',
                      style: AppTypography.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.adaptiveTextSecondary(context),
                      ),
                    ),
                  ),
                ),
                SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: isLarge ? 2 : 1,
                    mainAxisExtent: folderExtent,
                    crossAxisSpacing: AppSpacing.md,
                    mainAxisSpacing: AppSpacing.sm,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (ctx, index) {
                      final folder = state.folders[index];
                      return FolderCard(
                        folder: folder,
                        onTap: () => notifier.selectFolder(folder.id),
                        onRename: () => _handleRenameFolder(context, folder),
                        onMove: () => _handleMoveFolder(context, folder),
                        onDelete: () => _handleDeleteFolder(context, folder),
                      );
                    },
                    childCount: state.folders.length,
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.lg)),
              ],

              // Materials Section (if any materials present)
              if (state.materials.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      'Materials (${state.materials.length})',
                      style: AppTypography.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.adaptiveTextSecondary(context),
                      ),
                    ),
                  ),
                ),
                if (prefs.layout == VaultViewLayout.grid)
                  SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisExtent: materialExtent,
                      crossAxisSpacing: isDenseGrid ? AppSpacing.xs : AppSpacing.md,
                      mainAxisSpacing: isDenseGrid ? AppSpacing.xs : AppSpacing.md,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (ctx, index) {
                        final material = state.materials[index];
                        final isSel = state.selectedMaterialIds.contains(material.id);
                        return MaterialCard(
                          material: material,
                          isSelected: isSel,
                          isSelectionMode: state.isBulkSelectionMode,
                          isDenseGrid: isDenseGrid,
                          showSubjectMeta: prefs.showSubjectMeta,
                          showFileSize: prefs.showFileSize,
                          showModifiedDate: prefs.showModifiedDate,
                          showTags: prefs.showTags,
                          onTap: () {
                            notifier.markOpened(material.id);
                            context.push('/material/${material.id}');
                          },
                          onLongPress: () {
                            if (!state.isBulkSelectionMode) {
                              notifier.toggleBulkMode();
                              notifier.toggleSelectMaterial(material.id);
                            }
                          },
                          onSelectChanged: (_) => notifier.toggleSelectMaterial(material.id),
                          onToggleFavorite: () => notifier.toggleFavorite(material.id),
                          onRename: () => _handleRenameMaterial(context, material),
                          onMove: () => _handleMoveMaterial(context, material),
                          onCopy: () => _handleCopyMaterial(context, material),
                          onEditLabels: () => _handleEditLabels(context, material, state),
                          onArchive: () => notifier.archiveMaterial(material.id),
                          onRestore: () => notifier.restoreMaterial(material.id),
                          onDelete: () => _handleDeleteMaterial(context, material),
                          onShareStudent: () => ShareMaterialDialog.show(
                            context: context,
                            resourceId: material.id,
                            resourceTitle: material.title,
                          ),
                          onShareGroup: () => ShareToGroupDialog.show(
                            context,
                            preselectedResourceId: material.id,
                            preselectedResourceTitle: material.title,
                          ),
                          onCreatePack: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => CreateStudyPackScreen(initialMaterialIds: [material.id]),
                            ),
                          ),
                        );
                      },
                      childCount: state.materials.length,
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (ctx, index) {
                        final material = state.materials[index];
                        final isSel = state.selectedMaterialIds.contains(material.id);
                        final isCompact = prefs.layout == VaultViewLayout.compact;
                        return Padding(
                          padding: EdgeInsets.only(bottom: isCompact ? 5 : AppSpacing.xs),
                          child: MaterialListRow(
                            material: material,
                            isSelected: isSel,
                            isSelectionMode: state.isBulkSelectionMode,
                            isCompact: isCompact,
                            showSubjectMeta: prefs.showSubjectMeta,
                            showFileSize: prefs.showFileSize,
                            showModifiedDate: prefs.showModifiedDate,
                            showTags: prefs.showTags,
                            onTap: () {
                              notifier.markOpened(material.id);
                              context.push('/material/${material.id}');
                            },
                            onLongPress: () {
                              if (!state.isBulkSelectionMode) {
                                notifier.toggleBulkMode();
                                notifier.toggleSelectMaterial(material.id);
                              }
                            },
                            onSelectChanged: (_) => notifier.toggleSelectMaterial(material.id),
                            onToggleFavorite: () => notifier.toggleFavorite(material.id),
                            onMorePressed: () {
                              MaterialActionSheet.show(
                                context: context,
                                material: material,
                                onRename: () => _handleRenameMaterial(context, material),
                                onMove: () => _handleMoveMaterial(context, material),
                                onCopy: () => _handleCopyMaterial(context, material),
                                onEditLabels: () => _handleEditLabels(context, material, state),
                                onToggleFavorite: () => notifier.toggleFavorite(material.id),
                                onArchive: () => notifier.archiveMaterial(material.id),
                                onRestore: () => notifier.restoreMaterial(material.id),
                                onDelete: () => _handleDeleteMaterial(context, material),
                              );
                            },
                          ),
                        );
                      },
                      childCount: state.materials.length,
                    ),
                  ),
              ],
              SliverToBoxAdapter(child: SizedBox(height: AppDimensions.bottomNavClearance(context) + 20)),
            ],
          ),
        ),
      );
    },
  );
  }
}
