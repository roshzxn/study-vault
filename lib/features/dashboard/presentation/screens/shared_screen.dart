import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/sharing/domain/models/models.dart';
import 'package:study_vault/features/sharing/presentation/providers/sharing_providers.dart';
import 'package:study_vault/features/sharing/presentation/widgets/student_search_sheet.dart';
import 'package:study_vault/features/sharing/presentation/widgets/qr_discovery_modal.dart';
import 'package:study_vault/features/sharing/presentation/widgets/save_to_vault_dialog.dart';
import 'package:study_vault/features/sharing/presentation/widgets/create_group_dialog.dart';
import 'package:study_vault/features/sharing/presentation/screens/group_detail_screen.dart';
import 'package:study_vault/features/sharing/presentation/screens/create_study_pack_screen.dart';
import 'package:study_vault/features/sharing/presentation/screens/study_pack_detail_screen.dart';
import 'package:study_vault/features/sharing/presentation/screens/privacy_sharing_settings_screen.dart';

/// Phase 9: Student Sharing, Study Groups, Study Packs, and Collaboration Suite.
class SharedScreen extends ConsumerStatefulWidget {
  const SharedScreen({super.key});

  @override
  ConsumerState<SharedScreen> createState() => _SharedScreenState();
}

class _SharedScreenState extends ConsumerState<SharedScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _groupsSubTab = 0; // 0: Study Groups, 1: Study Packs

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _handleRevokeAccess(ShareItem item) async {
    final confirmed = await AppModal.confirmCupertino(
      context: context,
      title: 'Stop Sharing?',
      message:
          'Stop sharing "${item.resourceTitle}" with @${item.recipientUsername ?? "student"}? '
          'They will lose access to this shared resource. Any copy already saved into their Vault remains theirs.',
      confirmText: 'Stop Sharing',
      isDestructive: true,
    );

    if (confirmed && mounted) {
      await ref.read(sharedByMeProvider.notifier).revokeShare(item.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Access revoked successfully.'), backgroundColor: AppColors.success),
        );
      }
    }
  }

  void _showNotificationsSheet(BuildContext context) {
    AppBottomSheet.show<void>(
      context: context,
      isScrollable: false,
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Builder(
          builder: (sheetCtx) => _buildNotificationsSheetContent(
            sheetCtx,
            ScrollController(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unreadNotifs = ref.watch(shareNotificationsProvider).unreadCount;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppTopBar(
        title: 'Shared',
        leading: (GoRouter.maybeOf(context)?.canPop() ?? (Navigator.maybeOf(context)?.canPop() ?? false))
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: AppGlassIconButton(
                    icon: AppIcons.back,
                    size: 36,
                    iconSize: 18,
                    tooltip: 'Back',
                    onPressed: () {
                      if (GoRouter.maybeOf(context)?.canPop() ?? false) {
                        context.pop();
                      } else if (Navigator.maybeOf(context)?.canPop() ?? false) {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                ),
              )
            : null,
        actions: [
          IconButton(
            icon: Icon(Icons.person_search_rounded, color: AppColors.adaptiveTextPrimary(context)),
            tooltip: 'Search Students',
            onPressed: () => StudentSearchSheet.show(context),
          ),
          // Notification Bell
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: Icon(Icons.notifications_outlined, color: AppColors.adaptiveTextPrimary(context)),
                tooltip: 'Sharing Notifications',
                onPressed: () => _showNotificationsSheet(context),
              ),
              if (unreadNotifs > 0)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.error,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      unreadNotifs > 9 ? '9+' : '$unreadNotifs',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_horiz_rounded, color: AppColors.adaptiveTextPrimary(context)),
            tooltip: 'More Options',
            onSelected: (value) {
              switch (value) {
                case 'classrooms':
                  context.push('/classrooms');
                  break;
                case 'qr':
                  QrDiscoveryModal.show(context);
                  break;
                case 'privacy':
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PrivacySharingSettingsScreen()),
                  );
                  break;
              }
            },
            itemBuilder: (ctx) => const [
              PopupMenuItem(
                value: 'classrooms',
                child: Row(
                  children: [
                    Icon(Icons.school_outlined, size: 18, color: AppColors.primary),
                    SizedBox(width: 10),
                    Text('Classrooms'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'qr',
                child: Row(
                  children: [
                    Icon(Icons.qr_code_rounded, size: 18),
                    SizedBox(width: 10),
                    Text('My Study Vault QR'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'privacy',
                child: Row(
                  children: [
                    Icon(Icons.shield_outlined, size: 18),
                    SizedBox(width: 10),
                    Text('Privacy & Sharing'),
                  ],
                ),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Theme.of(context).colorScheme.secondary,
          labelColor: Theme.of(context).colorScheme.secondary,
          unselectedLabelColor: AppColors.adaptiveTextMuted(context),
          labelStyle: AppTypography.subtitle.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
          tabs: const [
            Tab(text: 'Shared With Me'),
            Tab(text: 'Shared By Me'),
            Tab(text: 'Groups'),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildSharedWithMeTab(context),
            _buildSharedByMeTab(context),
            _buildUnifiedGroupsTab(context),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 1: SHARED WITH ME
  // ===========================================================================
  Widget _buildSharedWithMeTab(BuildContext context) {
    final state = ref.watch(sharedWithMeProvider);

    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primaryLight));
    }

    if (state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: AppEmptyState(
            icon: Icons.inbox_rounded,
            title: 'Nothing has been shared with you yet.',
            description: 'Connect with classmates or scan student QR codes to exchange notes.',
            actionText: 'Search Students',
            onAction: () => StudentSearchSheet.show(context),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(sharedWithMeProvider.notifier).loadItems(),
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppDimensions.bottomNavClearance(context)),
        itemCount: state.items.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (ctx, index) {
          final item = state.items[index];
          final isExpired = item.isExpired;

          return AppCard.standard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: isExpired
                          ? AppColors.adaptiveTextMuted(ctx).withValues(alpha: 0.15)
                          : AppColors.primaryLight.withValues(alpha: 0.15),
                      child: Icon(
                        Icons.description_outlined,
                        size: 18,
                        color: isExpired ? AppColors.adaptiveTextMuted(ctx) : AppColors.primaryLight,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.resourceTitle,
                            style: AppTypography.body.copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppColors.adaptiveTextPrimary(ctx),
                              decoration: isExpired ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          Text(
                            'Shared by @${item.ownerUsername?.replaceAll('@', '') ?? "scholar"} • ${item.relativeCreatedTime}',
                            style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(ctx)),
                          ),
                        ],
                      ),
                    ),
                    // Status Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: item.status.color.withValues(alpha: 0.12),
                        borderRadius: AppRadius.chip,
                      ),
                      child: Text(
                        item.displayStatusText,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: item.status.color),
                      ),
                    ),
                  ],
                ),
                if (item.message?.isNotEmpty == true) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.adaptiveSurfaceSecondary(ctx),
                      borderRadius: AppRadius.chip,
                    ),
                    child: Text(
                      '"${item.message!}"',
                      style: AppTypography.caption.copyWith(
                        fontStyle: FontStyle.italic,
                        color: AppColors.adaptiveTextSecondary(ctx),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!isExpired)
                      TextButton.icon(
                        icon: const Icon(Icons.visibility_outlined, size: 16),
                        label: const Text('Open'),
                        onPressed: () {
                          context.push('/material/${item.resourceId}');
                        },
                      ),
                    if (!isExpired && item.canSaveCopy) ...[
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryLight,
                          foregroundColor: Colors.white,
                          shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        ),
                        icon: const Icon(Icons.save_alt_rounded, size: 16),
                        label: const Text('Save to Library'),
                        onPressed: () => SaveToVaultDialog.show(context, share: item),
                      ),
                    ],
                    IconButton(
                      icon: Icon(Icons.close_rounded, size: 18, color: AppColors.adaptiveTextMuted(ctx)),
                      tooltip: 'Remove from Shared',
                      onPressed: () => ref.read(sharedWithMeProvider.notifier).removeItem(item.id),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ===========================================================================
  // TAB 2: SHARED BY ME
  // ===========================================================================
  Widget _buildSharedByMeTab(BuildContext context) {
    final state = ref.watch(sharedByMeProvider);

    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primaryLight));
    }

    if (state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: AppEmptyState(
            icon: Icons.send_outlined,
            title: 'Shared by me',
            description: 'You haven\'t shared any materials yet. Open any material in your Vault to share with classmates.',
            actionText: 'Go to Library',
            onAction: () => context.push('/library'),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(sharedByMeProvider.notifier).loadItems(),
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppDimensions.bottomNavClearance(context)),
        itemCount: state.items.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (ctx, index) {
          final item = state.items[index];

          return AppCard.standard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: AppColors.emerald.withValues(alpha: 0.15),
                      child: const Icon(Icons.arrow_outward_rounded, size: 18, color: AppColors.emerald),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.resourceTitle,
                            style: AppTypography.body.copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppColors.adaptiveTextPrimary(ctx),
                            ),
                          ),
                          Text(
                            'Shared with @${item.recipientUsername?.replaceAll('@', '') ?? "student"} • ${item.expiryDescription}',
                            style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(ctx)),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: item.status.color.withValues(alpha: 0.12),
                        borderRadius: AppRadius.chip,
                      ),
                      child: Text(
                        item.displayStatusText,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: item.status.color),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Permissions: ${item.permissions.map((p) => p.label).join(', ')}',
                      style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextSecondary(ctx), fontSize: 12),
                    ),
                    if (item.isActive)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: const BorderSide(color: AppColors.error),
                          shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        ),
                        onPressed: () => _handleRevokeAccess(item),
                        child: const Text('Revoke Access', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ===========================================================================
  // TAB 3: UNIFIED GROUPS & PACKS
  // ===========================================================================
  Widget _buildUnifiedGroupsTab(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          child: Material(
            color: AppColors.adaptiveSurfaceSecondary(context),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.adaptiveBorder(context)),
              ),
              padding: const EdgeInsets.all(4),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _groupsSubTab = 0),
                      borderRadius: BorderRadius.circular(10),
                      child: Ink(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _groupsSubTab == 0 ? AppColors.adaptiveSurface(context) : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: _groupsSubTab == 0
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.1),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.groups_rounded,
                              size: 16,
                              color: _groupsSubTab == 0 ? AppColors.primaryLight : AppColors.adaptiveTextSecondary(context),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Study Groups',
                              style: AppTypography.caption.copyWith(
                                fontWeight: _groupsSubTab == 0 ? FontWeight.bold : FontWeight.normal,
                                color: _groupsSubTab == 0 ? AppColors.adaptiveTextPrimary(context) : AppColors.adaptiveTextSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _groupsSubTab = 1),
                      borderRadius: BorderRadius.circular(10),
                      child: Ink(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _groupsSubTab == 1 ? AppColors.adaptiveSurface(context) : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: _groupsSubTab == 1
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.1),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.folder_zip_outlined,
                              size: 16,
                              color: _groupsSubTab == 1 ? AppColors.primaryLight : AppColors.adaptiveTextSecondary(context),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Study Packs',
                              style: AppTypography.caption.copyWith(
                                fontWeight: _groupsSubTab == 1 ? FontWeight.bold : FontWeight.normal,
                                color: _groupsSubTab == 1 ? AppColors.adaptiveTextPrimary(context) : AppColors.adaptiveTextSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: _groupsSubTab == 0 ? _buildGroupsTab(context) : _buildStudyPacksTab(context),
        ),
      ],
    );
  }

  // ===========================================================================
  // SUB-VIEW: STUDY GROUPS
  // ===========================================================================
  Widget _buildGroupsTab(BuildContext context) {
    final groupsState = ref.watch(studyGroupsProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButtonLocation: const FloatingAboveNavLocation(),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primaryLight,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.group_add_outlined),
        label: const Text('Create Group'),
        onPressed: () => CreateGroupDialog.show(context),
      ),
      body: groupsState.isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primaryLight))
          : groupsState.groups.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: AppEmptyState(
                      icon: Icons.groups_outlined,
                      title: 'Study Groups',
                      description: 'You\'re not in any study groups yet. Create a group for your semester or batch to exchange materials and questions.',
                      actionText: 'Create Study Group',
                      onAction: () => CreateGroupDialog.show(context),
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => ref.read(studyGroupsProvider.notifier).loadGroups(),
                  child: ListView.separated(
                    padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppDimensions.bottomNavClearance(context)),
                    itemCount: groupsState.groups.length,
                    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (ctx, index) {
                      final group = groupsState.groups[index];
                      return AppCard.interactive(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => GroupDetailScreen(group: group)),
                          );
                        },
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 22,
                              backgroundColor: AppColors.primaryLight.withValues(alpha: 0.15),
                              child: const Icon(Icons.groups_rounded, color: AppColors.primaryLight),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    group.name,
                                    style: AppTypography.body.copyWith(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: AppColors.adaptiveTextPrimary(ctx),
                                    ),
                                  ),
                                  if (group.description?.isNotEmpty == true) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      group.description!,
                                      style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextSecondary(ctx)),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    'Owner: ${group.displayOwner} • ${group.memberCount} members',
                                    style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(ctx), fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right, color: AppColors.adaptiveTextMuted(ctx)),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  // ===========================================================================
  // TAB 4: STUDY PACKS
  // ===========================================================================
  Widget _buildStudyPacksTab(BuildContext context) {
    final packsState = ref.watch(studyPacksProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButtonLocation: const FloatingAboveNavLocation(),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.folder_zip_outlined),
        label: const Text('Create Pack'),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const CreateStudyPackScreen()),
          );
        },
      ),
      body: packsState.isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primaryLight))
          : packsState.packs.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: AppEmptyState(
                      icon: Icons.folder_zip_outlined,
                      title: 'Study Packs',
                      description: 'No Study Packs yet. Create curated collections of notes, diagrams, and question banks for focused exam revision.',
                      actionText: 'Create Study Pack',
                      onAction: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const CreateStudyPackScreen()),
                        );
                      },
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => ref.read(studyPacksProvider.notifier).loadPacks(),
                  child: ListView.separated(
                    padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppDimensions.bottomNavClearance(context)),
                    itemCount: packsState.packs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (ctx, index) {
                      final pack = packsState.packs[index];
                      return AppPressable(
                        backgroundColor: AppColors.adaptiveSurface(ctx),
                        border: Border.all(color: AppColors.adaptiveBorder(ctx)),
                        borderRadius: AppRadius.card,
                        padding: const EdgeInsets.all(AppSpacing.md),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => StudyPackDetailScreen(pack: pack)),
                          );
                        },
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 22,
                              backgroundColor: AppColors.primaryLight.withValues(alpha: 0.15),
                              child: const Icon(Icons.folder_zip_outlined, color: AppColors.primaryLight),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pack.name,
                                    style: AppTypography.body.copyWith(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: AppColors.adaptiveTextPrimary(ctx),
                                    ),
                                  ),
                                  if (pack.description?.isNotEmpty == true) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      pack.description!,
                                      style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextSecondary(ctx)),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    'Created by ${pack.displayOwner} • ${pack.itemCount} materials',
                                    style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(ctx), fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right, color: AppColors.adaptiveTextMuted(ctx)),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  Widget _buildNotificationsSheetContent(BuildContext context, ScrollController scrollCtrl) {
    final notifsState = ref.watch(shareNotificationsProvider);
    final notifsNotifier = ref.read(shareNotificationsProvider.notifier);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Sharing Notifications',
                style: AppTypography.subtitle.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.adaptiveTextPrimary(context),
                ),
              ),
              if (notifsState.notifications.isNotEmpty)
                TextButton(
                  onPressed: () => notifsNotifier.markAllAsRead(),
                  child: const Text('Mark all as read', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
        ),
        const AppDivider(),
        Expanded(
          child: notifsState.notifications.isEmpty
              ? Center(
                  child: AppEmptyState(
                    icon: Icons.notifications_none_rounded,
                    title: 'No notifications',
                    description: 'You have no pending sharing notifications.',
                  ),
                )
              : ListView.separated(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: notifsState.notifications.length,
                  separatorBuilder: (_, _) => const AppDivider(),
                  itemBuilder: (ctx, index) {
                    final notif = notifsState.notifications[index];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: notif.type.color.withValues(alpha: 0.15),
                        child: Icon(notif.type.icon, color: notif.type.color, size: 20),
                      ),
                      title: Text(
                        notif.title,
                        style: AppTypography.body.copyWith(
                          fontWeight: notif.isRead ? FontWeight.normal : FontWeight.bold,
                          color: AppColors.adaptiveTextPrimary(ctx),
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(notif.message, style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextSecondary(ctx))),
                          const SizedBox(height: 2),
                          Text(notif.relativeTime, style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(ctx), fontSize: 11)),
                        ],
                      ),
                      onTap: () {
                        notifsNotifier.markAsRead(notif.id);
                        Navigator.pop(ctx);
                        if (notif.type == ShareNotificationType.materialShared) {
                          _tabController.animateTo(0);
                        } else {
                          _tabController.animateTo(2);
                        }
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}
