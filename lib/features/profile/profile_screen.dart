import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/theme/theme_provider.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/profile/presentation/providers/profile_provider.dart';
import 'package:study_vault/features/sharing/presentation/widgets/qr_discovery_modal.dart';
import 'package:study_vault/features/sharing/presentation/screens/privacy_sharing_settings_screen.dart';
import 'package:study_vault/features/sharing/presentation/providers/sharing_providers.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/vault/presentation/providers/vault_provider.dart';
import 'package:study_vault/features/sync/presentation/providers/sync_provider.dart';
import 'package:study_vault/features/dashboard/presentation/widgets/customize_home_sheet.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameController = TextEditingController();
  bool _isEditing = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(updateProfileProvider)(fullName: _nameController.text.trim());
      ref.invalidate(profileDataProvider);
      if (mounted) {
        setState(() => _isEditing = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showAboutDialog(BuildContext context) {
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final accentColor = AppColors.isDark(context) ? AppColors.primaryLight : AppColors.primary;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.adaptiveSurface(ctx),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.card),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.school_rounded, color: accentColor, size: 22),
            ),
            const SizedBox(width: 12),
            Text('Study Vault', style: TextStyle(color: textPrimary)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Version 1.3.0+2 • Academic Edition',
              style: AppTypography.body.copyWith(fontWeight: FontWeight.bold, color: textPrimary),
            ),
            const SizedBox(height: 8),
            Text(
              'Your high-performance academic companion designed for university scholars. Offline-first local SQLite with cloud sync, contextual AI, and peer study groups.',
              style: AppTypography.caption.copyWith(color: textSecondary, height: 1.4),
            ),
            const SizedBox(height: 12),
            Text('Built with Flutter & Supabase', style: AppTypography.caption.copyWith(color: textMuted)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileDataProvider);
    final syncState = ref.watch(syncProvider);
    final syncNotifier = ref.read(syncProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.adaptiveBackground(context),
      appBar: AppTopBar(
        title: 'Settings',
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            CupertinoIcons.chevron_back,
            size: 20,
            color: AppColors.adaptiveTextPrimary(context),
          ),
          tooltip: 'Back',
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go('/home');
            }
          },
        ),
        actions: [
          IconButton(
            icon: Icon(CupertinoIcons.qrcode, size: 20, color: AppColors.adaptiveTextPrimary(context)),
            tooltip: 'My QR Card',
            onPressed: () => QrDiscoveryModal.show(context),
          ),
          IconButton(
            icon: Icon(CupertinoIcons.slider_horizontal_3, size: 20, color: AppColors.adaptiveTextPrimary(context)),
            tooltip: 'Account Settings',
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primaryLight)),
        error: (err, _) => Center(child: Text('Error: $err', style: TextStyle(color: AppColors.adaptiveTextSecondary(context)))),
        data: (profile) {
          User? user;
          try {
            user = Supabase.instance.client.auth.currentUser;
          } catch (_) {}
          final name = profile?['full_name'] ?? (user != null ? 'Study Vault Scholar' : 'Guest Scholar');
          final email = user?.email ?? 'Offline Mode (Local Storage)';
          final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'S';
          final textPrimary = AppColors.adaptiveTextPrimary(context);
          final textSecondary = AppColors.adaptiveTextSecondary(context);
          final borderColor = AppColors.adaptiveBorder(context);
          final accentColor = AppColors.isDark(context) ? AppColors.primaryLight : AppColors.primary;

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppDimensions.bottomNavClearance(context)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. iOS Apple-ID Style Profile Header Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.adaptiveSurface(context),
                    borderRadius: AppRadius.card,
                    border: Border.all(color: borderColor.withValues(alpha: 0.65), width: 0.5),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: AppColors.primary,
                            child: Text(
                              initial,
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.title.copyWith(fontWeight: FontWeight.w700, color: textPrimary),
                                ),
                                const SizedBox(height: 2),
                                Consumer(
                                  builder: (ctx, ref, _) {
                                    final studentProfile = ref.watch(currentStudentProfileProvider).value;
                                    final username = studentProfile?.displayUsername ?? '@scholar';
                                    return Text(
                                      username,
                                      style: TextStyle(color: accentColor, fontWeight: FontWeight.w600, fontSize: 12.5),
                                    );
                                  },
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption.copyWith(color: textSecondary),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit Name',
                            onPressed: () {
                              _nameController.text = name;
                              setState(() => _isEditing = !_isEditing);
                            },
                            icon: Icon(
                              CupertinoIcons.pencil_circle,
                              size: 24,
                              color: accentColor,
                            ),
                          ),
                        ],
                      ),
                      if (_isEditing) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _nameController,
                                autofocus: true,
                                style: TextStyle(color: textPrimary, fontSize: 14),
                                decoration: const InputDecoration(
                                  labelText: 'Display Name',
                                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: const Icon(CupertinoIcons.xmark),
                              onPressed: () => setState(() => _isEditing = false),
                            ),
                            IconButton.filled(
                              icon: const Icon(CupertinoIcons.checkmark),
                              onPressed: _isLoading ? null : _saveProfile,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 2. Inline Vault Stats Strip
                Consumer(
                  builder: (context, ref, _) {
                    final academicState = ref.watch(academicWorkspaceProvider);
                    final vaultState = ref.watch(vaultProvider);
                    final subjectCount = academicState.subjects.length;
                    final materialCount = vaultState.materials.length;
                    final folderCount = vaultState.folders.length;
                    final sep = AppColors.adaptiveSeparator(context).withValues(alpha: 0.5);

                    return Container(
                      decoration: BoxDecoration(
                        color: AppColors.adaptiveSurface(context),
                        borderRadius: AppRadius.card,
                        border: Border.all(color: sep, width: 0.5),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildStatCard(
                                icon: CupertinoIcons.book_fill,
                                color: AppColors.primaryLight,
                                title: '$subjectCount',
                                subtitle: subjectCount == 1 ? 'Subject' : 'Subjects',
                                onTap: () => context.push('/academic/settings'),
                              ),
                            ),
                            VerticalDivider(width: 1, thickness: 0.5, color: sep),
                            Expanded(
                              child: _buildStatCard(
                                icon: CupertinoIcons.doc_text_fill,
                                color: AppColors.emerald,
                                title: '$materialCount',
                                subtitle: materialCount == 1 ? 'Material' : 'Materials',
                                onTap: () => context.go('/library'),
                              ),
                            ),
                            VerticalDivider(width: 1, thickness: 0.5, color: sep),
                            Expanded(
                              child: _buildStatCard(
                                icon: CupertinoIcons.folder_fill,
                                color: AppColors.cyan,
                                title: '$folderCount',
                                subtitle: folderCount == 1 ? 'Folder' : 'Folders',
                                onTap: () => context.go('/library'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.lg),

                // =============================================================
                // 2.5 STUDY SPACES & HUB NAVIGATION
                // =============================================================
                _buildSectionHeader('STUDY SPACES & TOOLS'),
                _buildCardGroup(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.folder_copy_outlined, color: AppColors.primaryLight),
                      title: Text('Study Vault & Files', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('PDFs, folders, notes & offline documents', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.go('/library'),
                    ),
                    Divider(color: AppColors.adaptiveSeparator(context), height: 1, indent: 56),
                    ListTile(
                      leading: const Icon(Icons.auto_awesome_outlined, color: AppColors.info),
                      title: Text('AI Study Assistant', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Ask questions grounded in your materials', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.go('/ai'),
                    ),
                    Divider(color: AppColors.adaptiveSeparator(context), height: 1, indent: 56),
                    ListTile(
                      leading: const Icon(Icons.style_outlined, color: AppColors.amber),
                      title: Text('Study Tools & Flashcards', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('SM-2 spaced repetition decks & practice quizzes', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.go('/tools'),
                    ),
                    Divider(color: AppColors.adaptiveSeparator(context), height: 1, indent: 56),
                    ListTile(
                      leading: const Icon(Icons.notifications_none_rounded, color: AppColors.warning),
                      title: Text('Reminders & Alerts', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Due assignments, exam countdowns & attendance alerts', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/reminders'),
                    ),
                    Divider(color: AppColors.adaptiveSeparator(context), height: 1, indent: 56),
                    ListTile(
                      leading: const Icon(Icons.tune_rounded, color: AppColors.success),
                      title: Text('Customize Home Screen', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Presets, section order, pinned subjects & density', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => CustomizeHomeSheet.show(context),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // =============================================================
                // 3. GROUP 1: ACADEMIC
                // =============================================================
                _buildSectionHeader('ACADEMIC'),
                _buildCardGroup(
                  children: [
                    Consumer(
                      builder: (ctx, ref, _) {
                        final academicState = ref.watch(academicWorkspaceProvider);
                        final program = academicState.activeWorkspace?.name ?? 'Academic Program';
                        final period = academicState.activePeriod?.name ?? 'Current Term';

                        return ListTile(
                          leading: _buildTileIcon(Icons.school_rounded, const Color(0xFFF59E0B)),
                          title: Text('Academic Profile', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                          subtitle: Text('$program • $period', style: AppTypography.caption.copyWith(color: textSecondary)),
                          trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                          onTap: () => context.push('/academic/settings'),
                        );
                      },
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: _buildTileIcon(Icons.auto_stories_rounded, AppColors.primaryLight),
                      title: Text('Manage Subjects', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Courses, subject codes, and instructors', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                      onTap: () => context.push('/academic'),
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: _buildTileIcon(Icons.history_edu_rounded, AppColors.cyan),
                      title: Text('Academic Year & History', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Previous semesters and academic milestones', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                      onTap: () => context.push('/academic/history'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // =============================================================
                // 4. GROUP 2: ACCOUNT & CLOUD SYNC
                // =============================================================
                _buildSectionHeader('ACCOUNT & STORAGE'),
                _buildCardGroup(
                  children: [
                    ListTile(
                      leading: _buildTileIcon(
                        syncState.isSyncing
                            ? Icons.sync_rounded
                            : (syncState.hasError ? Icons.sync_problem_rounded : Icons.cloud_done_rounded),
                        syncState.hasError ? AppColors.destructive : (syncState.isSyncing ? AppColors.primaryLight : AppColors.emerald),
                      ),
                      title: Text('Cloud & Sync Status', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text(
                        syncState.isSyncing
                            ? 'Syncing materials now...'
                            : (syncState.lastSyncTime != null
                                ? 'Last synced: ${syncState.lastSyncTime!.hour.toString().padLeft(2, '0')}:${syncState.lastSyncTime!.minute.toString().padLeft(2, '0')}'
                                : 'Offline storage active'),
                        style: AppTypography.caption.copyWith(color: textSecondary),
                      ),
                      trailing: TextButton(
                        onPressed: syncState.isSyncing ? null : () => syncNotifier.syncNow(),
                        child: const Text('Sync Now', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: _buildTileIcon(Icons.pie_chart_outline_rounded, AppColors.primaryLight),
                      title: Text('Storage Breakdown', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Local cache size and offline copies', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                      onTap: () => context.push('/settings/storage-sync'),
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: _buildTileIcon(Icons.folder_special_rounded, AppColors.fileNote),
                      title: Text('Storage & File Manager', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Inspect local documents, clean cache & free RAM', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                      onTap: () => context.push('/profile/storage'),
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: _buildTileIcon(Icons.shield_outlined, AppColors.emerald),
                      title: Text('Privacy & Sharing Preferences', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Student search visibility, QR and invites', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const PrivacySharingSettingsScreen()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // =============================================================
                // 5. GROUP 3: APP PREFERENCES & COLLABORATION
                // =============================================================
                _buildSectionHeader('APP PREFERENCES & SPACES'),
                _buildCardGroup(
                  children: [
                    Consumer(
                      builder: (context, ref, _) {
                        final mode = ref.watch(themeModeProvider);
                        final isLight = mode == ThemeMode.light;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _buildTileIcon(
                                    isLight ? CupertinoIcons.sun_max_fill : CupertinoIcons.moon_fill,
                                    AppColors.primaryLight,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Appearance',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                            color: textPrimary,
                                          ),
                                        ),
                                        Text(
                                          isLight ? 'Soft Light Mode' : 'Charcoal Dark Mode',
                                          style: AppTypography.caption.copyWith(color: textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: AppSegmentedControl.fromLabels<ThemeMode>(
                                  groupValue: isLight ? ThemeMode.light : ThemeMode.dark,
                                  labels: const {
                                    ThemeMode.dark: 'Dark',
                                    ThemeMode.light: 'Light',
                                  },
                                  onValueChanged: (sel) {
                                    if (sel != null) {
                                      ref.read(themeModeProvider.notifier).setThemeMode(sel);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: _buildTileIcon(Icons.group_outlined, AppColors.studyModeAccent),
                      title: Text('Shared Materials & Groups', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Peer shares, study packs & collaborative feeds', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                      onTap: () => context.push('/shared'),
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: _buildTileIcon(Icons.school_outlined, AppColors.info),
                      title: Text('Classrooms', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Enrolled classes, assignments & announcements', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                      onTap: () => context.push('/classrooms'),
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: _buildTileIcon(Icons.inbox_outlined, AppColors.warning),
                      title: Text('Import Inbox', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Review and organize shared incoming files', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                      onTap: () => context.push('/inbox'),
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: _buildTileIcon(Icons.lock_outline_rounded, const Color(0xFFF59E0B)),
                      title: Text('Local SQLite & Encryption', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Offline-first data security and local database', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                      onTap: () => context.push('/privacy'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // =============================================================
                // 6. GROUP 4: TOOLS & AI
                // =============================================================
                _buildSectionHeader('TOOLS & INTELLIGENCE'),
                _buildCardGroup(
                  children: [
                    ListTile(
                      leading: _buildTileIcon(Icons.auto_awesome_rounded, AppColors.primaryLight),
                      title: Text('AI Assistant Settings', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Model configuration, API key & RAG indexing', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                      onTap: () => context.push('/ai/settings'),
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: _buildTileIcon(Icons.bar_chart_rounded, AppColors.primaryLight),
                      title: Text('Study Analytics & Progress', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Revision time, mastery scores & badges', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                      onTap: () => context.push('/progress'),
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: _buildTileIcon(Icons.qr_code_2_rounded, AppColors.emerald),
                      title: Text('Student QR Card', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('Quick scan for classmate discovery', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                      onTap: () => QrDiscoveryModal.show(context),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // =============================================================
                // 7. GROUP 5: ABOUT
                // =============================================================
                _buildSectionHeader('ABOUT'),
                _buildCardGroup(
                  children: [
                    ListTile(
                      leading: _buildTileIcon(Icons.info_outline_rounded, textSecondary),
                      title: Text('About Study Vault', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary)),
                      subtitle: Text('v1.3.0+2 • Academic Productivity Suite', style: AppTypography.caption.copyWith(color: textSecondary)),
                      trailing: Icon(Icons.chevron_right, size: 20, color: textSecondary),
                      onTap: () => _showAboutDialog(context),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),

                // 8. Session & Destructive Sign Out (iOS Grouped Row)
                _buildSectionHeader('SESSION & ACCOUNT'),
                AppGroupedCard(
                  dividerIndent: 56,
                  children: [
                    AppGroupedTile(
                      icon: CupertinoIcons.person_crop_circle,
                      iconBackgroundColor: AppColors.primary,
                      title: 'Account Security & Auth',
                      subtitle: email,
                      onTap: () => context.push('/settings'),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.square_arrow_right,
                      title: user != null ? 'Log Out of Study Vault' : 'End Guest Session / Sign In',
                      isDestructive: true,
                      showChevron: false,
                      onTap: () => LogoutConfirmationDialog.show(context),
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

  Widget _buildSectionHeader(String title) {
    return Builder(
      builder: (context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(
          title,
          style: AppTypography.caption.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.adaptiveTextSecondary(context),
            letterSpacing: 0.8,
            fontSize: 11,
          ),
        ),
      ),
    );
  }

  Widget _buildTileIcon(IconData icon, Color color) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, color: color, size: 17),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Builder(
      builder: (context) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 19),
                const SizedBox(height: 6),
                Text(
                  title,
                  style: AppTypography.title.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    letterSpacing: -0.3,
                    color: AppColors.adaptiveTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: AppTypography.caption.copyWith(
                    fontSize: 11.5,
                    color: AppColors.adaptiveTextSecondary(context),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCardGroup({required List<Widget> children}) {
    return AppGroupedCard(
      dividerIndent: 58,
      children: children,
    );
  }
}
