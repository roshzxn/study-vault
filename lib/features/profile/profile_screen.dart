import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:study_vault/core/design/theme/app_personalization_provider.dart';
import 'package:study_vault/core/design/theme/glass_quality_provider.dart';
import 'package:study_vault/core/design/theme/theme_provider.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/profile/presentation/providers/profile_provider.dart';
import 'package:study_vault/features/sharing/presentation/providers/sharing_providers.dart';
import 'package:study_vault/features/sharing/presentation/screens/privacy_sharing_settings_screen.dart';
import 'package:study_vault/features/sharing/presentation/widgets/qr_discovery_modal.dart';
import 'package:study_vault/features/sync/presentation/providers/sync_provider.dart';
import 'package:study_vault/features/vault/presentation/providers/vault_provider.dart';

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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showAboutDialog(BuildContext context) {
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);

    AppModal.show<void>(
      context: context,
      title: 'Study Vault',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Version 1.3.1+3 • Academic Edition',
            style: AppTypography.body.copyWith(
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your high-performance academic companion designed for university scholars. Offline-first local SQLite with cloud sync, contextual AI, and peer study groups.',
            style: AppTypography.caption.copyWith(
              color: textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Built with Flutter & Supabase',
            style: AppTypography.caption.copyWith(color: textMuted),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  String _themeModeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
        ThemeMode.system => 'System',
      };

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileDataProvider);
    final syncState = ref.watch(syncProvider);
    final themeMode = ref.watch(themeModeProvider);
    final glassQuality = ref.watch(glassQualityProvider);
    final personalization = ref.watch(appPersonalizationProvider);

    final syncSubtitle = syncState.isSyncing
        ? 'Syncing materials now...'
        : syncState.hasError
            ? 'Sync issue • Review outbox & cloud backup'
            : syncState.lastSyncTime != null
                ? 'Last synced ${syncState.lastSyncTime!.hour.toString().padLeft(2, '0')}:${syncState.lastSyncTime!.minute.toString().padLeft(2, '0')} • Quota & Wi-Fi prefs'
                : 'Offline storage active • Sync queue & cloud backup';

    final appearanceSummary =
        '${_themeModeLabel(themeMode)} • ${glassQuality.label} • ${personalization.accent.label} • Home layout';

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppTopBar(
        title: 'Settings',
        centerTitle: true,
        leading: Center(
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: AppGlassIconButton(
              icon: CupertinoIcons.chevron_back,
              size: 36,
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
          ),
        ),
      ),
      body: profileAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primaryLight),
        ),
        error: (err, _) => Center(
          child: Text(
            'Error: $err',
            style: TextStyle(color: AppColors.adaptiveTextSecondary(context)),
          ),
        ),
        data: (profile) {
          User? user;
          try {
            user = Supabase.instance.client.auth.currentUser;
          } catch (_) {}
          final name = (profile?['full_name'] as String?) ??
              (user != null ? 'Study Vault Scholar' : 'Guest Scholar');
          final email = user?.email ?? 'Offline Mode (Local Storage)';
          final initial =
              name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'S';
          final textPrimary = AppColors.adaptiveTextPrimary(context);
          final textSecondary = AppColors.adaptiveTextSecondary(context);
          final accentColor = personalization.accent.adaptive(context);
          final sep = AppColors.adaptiveSeparator(context).withValues(alpha: 0.45);

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppDimensions.bottomNavClearance(context),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. iOS Apple-ID Style Profile Header Card
                AppCard.standard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              gradient: personalization.accent.gradient,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                initial,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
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
                                  style: AppTypography.title.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Consumer(
                                  builder: (ctx, ref, _) {
                                    final studentProfile = ref
                                        .watch(currentStudentProfileProvider)
                                        .value;
                                    final username =
                                        studentProfile?.displayUsername ??
                                            '@scholar';
                                    return Text(
                                      username,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: accentColor,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12.5,
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption.copyWith(
                                    color: textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          AppGlassIconButton(
                            icon: CupertinoIcons.pencil,
                            size: 36,
                            iconSize: 16,
                            iconColor: accentColor,
                            tooltip: 'Edit Name',
                            onPressed: () {
                              _nameController.text = name;
                              setState(() => _isEditing = !_isEditing);
                            },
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
                                style: TextStyle(
                                  color: textPrimary,
                                  fontSize: 14,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Display Name',
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            AppGlassIconButton(
                              icon: CupertinoIcons.xmark,
                              size: 36,
                              iconSize: 16,
                              tooltip: 'Cancel',
                              onPressed: () =>
                                  setState(() => _isEditing = false),
                            ),
                            const SizedBox(width: 6),
                            AppGlassIconButton(
                              icon: CupertinoIcons.checkmark,
                              size: 36,
                              iconSize: 16,
                              iconColor: Colors.white,
                              tintColor: accentColor,
                              tooltip: 'Save Name',
                              onPressed: _isLoading ? null : _saveProfile,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 2. Read-only KPI Stats Strip (avoids duplicating hub routes below)
                Consumer(
                  builder: (context, ref, _) {
                    final academicState = ref.watch(academicWorkspaceProvider);
                    final vaultState = ref.watch(vaultProvider);
                    final subjectCount = academicState.subjects.length;
                    final materialCount = vaultState.materials.length;
                    final folderCount = vaultState.folders.length;

                    return AppCard.standard(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildStatItem(
                                context,
                                icon: CupertinoIcons.book_fill,
                                color: AppColors.primaryLight,
                                title: '$subjectCount',
                                subtitle:
                                    subjectCount == 1 ? 'Subject' : 'Subjects',
                              ),
                            ),
                            VerticalDivider(
                              width: 1,
                              thickness: 0.5,
                              color: sep,
                            ),
                            Expanded(
                              child: _buildStatItem(
                                context,
                                icon: CupertinoIcons.doc_text_fill,
                                color: AppColors.emerald,
                                title: '$materialCount',
                                subtitle: materialCount == 1
                                    ? 'Material'
                                    : 'Materials',
                              ),
                            ),
                            VerticalDivider(
                              width: 1,
                              thickness: 0.5,
                              color: sep,
                            ),
                            Expanded(
                              child: _buildStatItem(
                                context,
                                icon: CupertinoIcons.folder_fill,
                                color: AppColors.cyan,
                                title: '$folderCount',
                                subtitle:
                                    folderCount == 1 ? 'Folder' : 'Folders',
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.lg),

                // 3. STUDY SPACES
                _buildSectionHeader('STUDY SPACES'),
                AppGroupedCard(
                  dividerIndent: 58,
                  children: [
                    AppGroupedTile(
                      icon: CupertinoIcons.folder_fill,
                      iconBackgroundColor: AppColors.primary,
                      title: 'Study Vault & Files',
                      subtitle: 'PDFs, folders, notes & offline documents',
                      onTap: () => context.push('/library'),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.sparkles,
                      iconBackgroundColor: AppColors.info,
                      title: 'AI Study Assistant',
                      subtitle: 'Ask questions grounded in your materials',
                      onTap: () => context.push('/ai'),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.square_stack_3d_up_fill,
                      iconBackgroundColor: AppColors.amber,
                      title: 'Study Tools & Flashcards',
                      subtitle: 'SM-2 spaced repetition decks & quizzes',
                      onTap: () => context.push('/tools'),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.building_2_fill,
                      iconBackgroundColor: AppColors.cyan,
                      title: 'Classrooms',
                      subtitle: 'Enrolled classes, assignments & updates',
                      onTap: () => context.push('/classrooms'),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.person_2_fill,
                      iconBackgroundColor: AppColors.studyModeAccent,
                      title: 'Shared Materials & Groups',
                      subtitle: 'Peer shares, study packs & group feeds',
                      onTap: () => context.push('/shared'),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.tray_arrow_down_fill,
                      iconBackgroundColor: AppColors.warning,
                      title: 'Import Inbox',
                      subtitle: 'Review and organize incoming shared files',
                      onTap: () => context.push('/inbox'),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.bell_fill,
                      iconBackgroundColor: AppColors.destructive,
                      title: 'Reminders & Alerts',
                      subtitle: 'Due tasks, exam countdowns & attendance',
                      onTap: () => context.push('/reminders'),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.chart_bar_fill,
                      iconBackgroundColor: AppColors.emerald,
                      title: 'Study Analytics & Progress',
                      subtitle: 'Revision time, mastery scores & badges',
                      onTap: () => context.push('/progress'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // 4. ACADEMIC
                _buildSectionHeader('ACADEMIC'),
                AppGroupedCard(
                  dividerIndent: 58,
                  children: [
                    Consumer(
                      builder: (ctx, ref, _) {
                        final academicState =
                            ref.watch(academicWorkspaceProvider);
                        final program = academicState.activeWorkspace?.name ??
                            'Academic Program';
                        final period = academicState.activePeriod?.name ??
                            'Current Term';
                        return AppGroupedTile(
                          icon: CupertinoIcons.person_badge_plus_fill,
                          iconBackgroundColor: const Color(0xFFF59E0B),
                          title: 'Academic Profile',
                          subtitle: '$program • $period',
                          onTap: () => context.push('/academic/settings'),
                        );
                      },
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.book_fill,
                      iconBackgroundColor: AppColors.primary,
                      title: 'Manage Subjects',
                      subtitle: 'Courses, subject codes & instructors',
                      onTap: () => context.push('/academic'),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.clock_fill,
                      iconBackgroundColor: AppColors.cyan,
                      title: 'Academic Year & History',
                      subtitle: 'Previous semesters and milestones',
                      onTap: () => context.push('/academic/history'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // 5. APPEARANCE & AI (single unambiguous entry for each)
                _buildSectionHeader('APPEARANCE & AI'),
                AppGroupedCard(
                  dividerIndent: 58,
                  children: [
                    AppGroupedTile(
                      icon: CupertinoIcons.paintbrush_fill,
                      iconBackgroundColor: accentColor,
                      title: 'Appearance Studio',
                      subtitle: appearanceSummary,
                      onTap: () => context.push('/settings/appearance'),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.wand_stars,
                      iconBackgroundColor: AppColors.info,
                      title: 'AI Assistant Settings',
                      subtitle: 'Model selection, API key & RAG indexing',
                      onTap: () => context.push('/ai/settings'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // 6. STORAGE & SYNC (distinct remote sync vs local file manager)
                _buildSectionHeader('STORAGE & SYNC'),
                AppGroupedCard(
                  dividerIndent: 58,
                  children: [
                    AppGroupedTile(
                      icon: syncState.isSyncing
                          ? CupertinoIcons.arrow_2_circlepath
                          : (syncState.hasError
                              ? CupertinoIcons.exclamationmark_triangle_fill
                              : CupertinoIcons.cloud_fill),
                      iconBackgroundColor: syncState.hasError
                          ? AppColors.destructive
                          : (syncState.isSyncing
                              ? AppColors.primary
                              : AppColors.emerald),
                      title: 'Cloud Sync & Backup',
                      subtitle: syncSubtitle,
                      onTap: () => context.push('/settings/storage-sync'),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.doc_on_doc_fill,
                      iconBackgroundColor: AppColors.fileNote,
                      title: 'On-Device Files & Cache',
                      subtitle:
                          'Browse local Vault files, clear cache & flush RAM',
                      onTap: () => context.push('/profile/storage'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // 7. PRIVACY & SHARING (distinct peer sharing vs encryption/export)
                _buildSectionHeader('PRIVACY & SHARING'),
                AppGroupedCard(
                  dividerIndent: 58,
                  children: [
                    AppGroupedTile(
                      icon: CupertinoIcons.qrcode,
                      iconBackgroundColor: AppColors.emerald,
                      title: 'Student QR Card',
                      subtitle: 'Quick scan for classmate discovery',
                      onTap: () => QrDiscoveryModal.show(context),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.person_crop_circle_badge_checkmark,
                      iconBackgroundColor: AppColors.studyModeAccent,
                      title: 'Peer Discovery & Sharing',
                      subtitle: 'Public username, student search & invites',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PrivacySharingSettingsScreen(),
                        ),
                      ),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.lock_shield_fill,
                      iconBackgroundColor: const Color(0xFFF59E0B),
                      title: 'Data Privacy & Encryption',
                      subtitle:
                          'Local SQLite security, data export & deletion',
                      onTap: () => context.push('/privacy'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // 8. ACCOUNT & ABOUT (single entry to AccountSettingsScreen & Logout)
                _buildSectionHeader('ACCOUNT & ABOUT'),
                AppGroupedCard(
                  dividerIndent: 58,
                  children: [
                    AppGroupedTile(
                      icon: CupertinoIcons.slider_horizontal_3,
                      iconBackgroundColor: AppColors.primary,
                      title: 'Account & Preferences',
                      subtitle: 'Password, study toggles & reset • $email',
                      onTap: () => context.push('/settings'),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.question_circle_fill,
                      iconBackgroundColor: accentColor,
                      title: 'Help & Tutorials',
                      subtitle: '8 interactive feature guides, Skip All & reset',
                      onTap: () => context.push('/settings/tutorials'),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.info_circle_fill,
                      iconBackgroundColor: textSecondary,
                      title: 'About Study Vault',
                      subtitle: 'v1.3.1+3 • Academic Edition',
                      onTap: () => _showAboutDialog(context),
                    ),
                    AppGroupedTile(
                      icon: CupertinoIcons.square_arrow_right,
                      title: user != null
                          ? 'Log Out of Study Vault'
                          : 'End Guest Session / Sign In',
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
          style: AppTypography.sectionHeader.copyWith(
            color: AppColors.adaptiveTextSecondary(context),
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption.copyWith(
              fontSize: 11.5,
              color: AppColors.adaptiveTextSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}
