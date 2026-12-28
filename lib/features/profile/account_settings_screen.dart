import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:study_vault/features/classroom/presentation/providers/google_classroom_provider.dart';
import 'package:study_vault/features/classroom/presentation/widgets/google_classroom_sheet.dart';

const _kDailyRemindersKey = 'sv_pref_daily_reminders';
const _kSoundEffectsKey = 'sv_pref_sound_effects';
const _kHapticFeedbackKey = 'sv_pref_haptic_feedback';

/// Focused Account, Security & Study Experience screen.
/// Appearance, AI, Academic, Storage, Privacy, and About settings live solely
/// in [ProfileScreen] so zero settings or destinations are repeated.
class AccountSettingsScreen extends ConsumerStatefulWidget {
  const AccountSettingsScreen({super.key});

  @override
  ConsumerState<AccountSettingsScreen> createState() =>
      _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends ConsumerState<AccountSettingsScreen> {
  bool _dailyReminders = true;
  bool _soundEffects = true;
  bool _hapticFeedback = true;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _dailyReminders = prefs.getBool(_kDailyRemindersKey) ?? true;
        _soundEffects = prefs.getBool(_kSoundEffectsKey) ?? true;
        _hapticFeedback = prefs.getBool(_kHapticFeedbackKey) ?? true;
      });
    } catch (_) {}
  }

  Future<void> _setBoolPref(String key, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (_) {}
  }

  void _toggleDailyReminders(bool value) {
    setState(() => _dailyReminders = value);
    _setBoolPref(_kDailyRemindersKey, value);
  }

  void _toggleSoundEffects(bool value) {
    setState(() => _soundEffects = value);
    _setBoolPref(_kSoundEffectsKey, value);
  }

  void _toggleHapticFeedback(bool value) {
    setState(() => _hapticFeedback = value);
    _setBoolPref(_kHapticFeedbackKey, value);
  }

  Future<void> _handlePasswordReset(String email) async {
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No registered email found for password reset.'),
        ),
      );
      return;
    }

    try {
      await ref.read(authRepositoryProvider).resetPassword(email: email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Password reset link sent to $email'),
            backgroundColor: AppColors.emerald,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not send reset email: $e'),
            backgroundColor: AppColors.destructive,
          ),
        );
      }
    }
  }

  Future<void> _handleWipeLocalVault() async {
    final confirm = await AppModal.confirmCupertino(
      context: context,
      title: 'Wipe Local Vault?',
      message:
          'This will permanently delete all offline study materials and database entries from this device. '
          'Cloud-synced data will remain in your Supabase account.',
      confirmText: 'Wipe All',
      isDestructive: true,
    );
    if (confirm) {
      await LocalDbService.instance.clearAllData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Local vault database wiped clean.'),
            backgroundColor: AppColors.destructive,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authRepositoryProvider).getCurrentUser();
    final email = user?.email ?? 'Offline Guest User';
    final isGuest = user == null;

    return AppGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppTopBar(
          title: 'Account & Preferences',
          leading: Center(
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: AppGlassIconButton(
                icon: AppIcons.back,
                size: 36,
                iconSize: 18,
                tooltip: 'Back to Profile',
                onPressed: () {
                  if (GoRouter.maybeOf(context)?.canPop() ?? false) {
                    context.pop();
                  } else if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else if (GoRouter.maybeOf(context) != null) {
                    context.go('/profile');
                  }
                },
              ),
            ),
          ),
          actions: [
            AppGlassIconButton(
              icon: CupertinoIcons.square_arrow_right,
              size: 36,
              iconSize: 18,
              iconColor: AppColors.destructive,
              tintColor: AppColors.destructive.withValues(alpha: 0.10),
              tooltip: 'Log Out',
              onPressed: () => LogoutConfirmationDialog.show(context),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.xxl,
                ),
                children: [
                  // 1. ACCOUNT & SECURITY
                  _buildSectionHeader('ACCOUNT & SECURITY'),
                  AppGroupedCard(
                    dividerIndent: 58,
                    children: [
                      AppGroupedTile(
                        icon: CupertinoIcons.person_fill,
                        iconBackgroundColor: AppColors.primary,
                        title: isGuest ? 'Guest Scholar' : 'Registered Student',
                        subtitle: email,
                        showChevron: false,
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (isGuest
                                    ? AppColors.warning
                                    : AppColors.emerald)
                                .withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isGuest ? 'Local Mode' : 'Cloud Sync',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isGuest
                                  ? AppColors.warning
                                  : AppColors.emerald,
                            ),
                          ),
                        ),
                      ),
                      if (!isGuest)
                        AppGroupedTile(
                          icon: CupertinoIcons.lock_rotation,
                          iconBackgroundColor: AppColors.cyan,
                          title: 'Reset Password',
                          subtitle: 'Receive a password reset link via email',
                          onTap: () => _handlePasswordReset(email),
                        ),
                      Consumer(
                        builder: (context, ref, _) {
                          final gc = ref.watch(googleClassroomProvider);
                          return AppGroupedTile(
                            icon: Icons.school_rounded,
                            iconBackgroundColor: AppColors.emerald,
                            title: 'Google Classroom',
                            subtitle: gc.isConnected
                                ? 'Connected: ${gc.connectedEmail}'
                                : 'Link a college or personal Google Classroom',
                            onTap: () => GoogleClassroomSheet.show(context),
                          );
                        },
                      ),
                      AppGroupedTile(
                        icon: CupertinoIcons.square_arrow_right,
                        title: user != null
                            ? 'Log Out of Study Vault'
                            : 'End Guest Session / Sign In',
                        subtitle: user != null
                            ? 'Signed in as $email'
                            : 'Active Offline Session',
                        isDestructive: true,
                        showChevron: false,
                        onTap: () => LogoutConfirmationDialog.show(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // 2. STUDY EXPERIENCE
                  _buildSectionHeader('STUDY EXPERIENCE'),
                  AppGroupedCard(
                    dividerIndent: 58,
                    children: [
                      AppGroupedTile(
                        icon: CupertinoIcons.bell_fill,
                        iconBackgroundColor: AppColors.primary,
                        title: 'Daily Study Reminders',
                        subtitle: 'Gentle nudges before scheduled exams',
                        showChevron: false,
                        onTap: () => _toggleDailyReminders(!_dailyReminders),
                        trailing: Switch.adaptive(
                          value: _dailyReminders,
                          onChanged: _toggleDailyReminders,
                        ),
                      ),
                      AppGroupedTile(
                        icon: CupertinoIcons.speaker_2_fill,
                        iconBackgroundColor: AppColors.cyan,
                        title: 'Audio Cues & Speech Reader',
                        subtitle: 'Voice recitation and audio feedback',
                        showChevron: false,
                        onTap: () => _toggleSoundEffects(!_soundEffects),
                        trailing: Switch.adaptive(
                          value: _soundEffects,
                          onChanged: _toggleSoundEffects,
                        ),
                      ),
                      AppGroupedTile(
                        icon: CupertinoIcons.hand_draw_fill,
                        iconBackgroundColor: AppColors.warning,
                        title: 'Haptic Feedback',
                        subtitle: 'Tactile feedback on flips and actions',
                        showChevron: false,
                        onTap: () => _toggleHapticFeedback(!_hapticFeedback),
                        trailing: Switch.adaptive(
                          value: _hapticFeedback,
                          onChanged: _toggleHapticFeedback,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // 3. DANGER ZONE
                  _buildSectionHeader('DANGER ZONE'),
                  AppGroupedCard(
                    dividerIndent: 58,
                    children: [
                      AppGroupedTile(
                        icon: CupertinoIcons.trash_fill,
                        title: 'Wipe All Local Vault Data',
                        subtitle:
                            'Delete cached materials and notes on this device',
                        isDestructive: true,
                        onTap: _handleWipeLocalVault,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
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
}
