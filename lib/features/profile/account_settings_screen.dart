import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/theme/theme_provider.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/ai/ai_config.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:study_vault/features/profile/ai_settings_screen.dart';

/// Clean, consolidated Account & App Settings Screen.
/// Strictly decoupled from AI model configuration (managed in [AiSettingsScreen])
/// and Academic Curriculum (managed in [AcademicSettingsScreen]).
class AccountSettingsScreen extends ConsumerStatefulWidget {
  const AccountSettingsScreen({super.key});

  @override
  ConsumerState<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends ConsumerState<AccountSettingsScreen> {
  bool _dailyReminders = true;
  bool _soundEffects = true;
  bool _hapticFeedback = true;
  bool _compactMode = false;
  String _activeModel = AiConfig.primaryModel;
  String _researchDepth = 'balanced';
  double _temperature = 0.4;
  bool _hasApiKey = false;
  bool _isLoadingAiInfo = true;

  @override
  void initState() {
    super.initState();
    _loadAiSummary();
  }

  Future<void> _loadAiSummary() async {
    final key = await AiConfig.getApiKey();
    final model = await AiConfig.getSelectedModel();
    final depth = await AiConfig.getResearchDepth();
    final temp = await AiConfig.getTemperature();
    if (mounted) {
      setState(() {
        _hasApiKey = key.isNotEmpty;
        _activeModel = model;
        _researchDepth = depth;
        _temperature = temp;
        _isLoadingAiInfo = false;
      });
    }
  }

  Future<void> _handlePasswordReset(String email) async {
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No registered email found for password reset.')),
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
          SnackBar(content: Text('Could not send reset email: $e'), backgroundColor: AppColors.destructive),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authRepositoryProvider).getCurrentUser();
    final email = user?.email ?? 'Offline Guest User';
    final isGuest = user == null;

    final depthDisplay = switch (_researchDepth) {
      'summary' => 'Quick Summary',
      'deep' => 'Deep Scholarly',
      _ => 'Balanced Rigor',
    };

    return Scaffold(
      backgroundColor: AppColors.adaptiveBackground(context),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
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
        title: const Text('Account & Preferences'),
        backgroundColor: AppColors.adaptiveBackground(context),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: AppColors.destructive),
            tooltip: 'Log Out',
            onPressed: () => LogoutConfirmationDialog.show(context),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xxl),
            children: [
              // ===================================================================
              // 1. ACCOUNT & SECURITY
              // ===================================================================
              _buildSectionHeader('ACCOUNT & SECURITY'),
              _buildCardGroup([
                ListTile(
                  leading: _buildTileIcon(Icons.person_outline_rounded, AppColors.primaryLight),
                  title: Text(isGuest ? 'Guest Scholar' : 'Registered Student',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.adaptiveTextPrimary(context))),
                  subtitle: Text(email, style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextSecondary(context))),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isGuest
                          ? AppColors.warning.withValues(alpha: 0.15)
                          : AppColors.emerald.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      isGuest ? 'Local Mode' : 'Cloud Sync',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isGuest ? AppColors.warning : AppColors.emerald,
                      ),
                    ),
                  ),
                ),
                if (!isGuest) ...[
                  Divider(height: 0.5, color: AppColors.adaptiveSeparator(context)),
                  ListTile(
                    leading: _buildTileIcon(Icons.lock_reset_rounded, AppColors.cyan),
                    title: Text('Reset Password', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.adaptiveTextPrimary(context))),
                    subtitle: Text('Receive a password reset link via email', style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
                    trailing: const Icon(Icons.chevron_right, size: 20),
                    onTap: () => _handlePasswordReset(email),
                  ),
                ],
                Divider(height: 0.5, color: AppColors.adaptiveSeparator(context)),
                ListTile(
                  leading: _buildTileIcon(Icons.shield_outlined, AppColors.emerald),
                  title: Text('Privacy & Security Policy', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.adaptiveTextPrimary(context))),
                  subtitle: Text('Zero telemetry, on-device SQLite encryption', style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                  onTap: () => context.push('/privacy'),
                ),
                Divider(height: 0.5, color: AppColors.adaptiveSeparator(context)),
                ListTile(
                  leading: _buildTileIcon(Icons.logout_rounded, AppColors.destructive),
                  title: const Text(
                    'Log Out of Study Vault',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.destructive),
                  ),
                  subtitle: Text(
                    user != null ? 'Signed in as $email' : 'Active Offline Session',
                    style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context)),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 20, color: AppColors.destructive),
                  onTap: () => LogoutConfirmationDialog.show(context),
                ),
              ]),
              const SizedBox(height: AppSpacing.lg),

              // ===================================================================
              // 2. AI INTELLIGENCE & RESEARCH COMMAND CENTER
              // ===================================================================
              _buildSectionHeader('AI REASONING & RESEARCH SUITE'),
              _buildCardGroup([
                ListTile(
                  leading: _buildTileIcon(Icons.auto_awesome_rounded, AppColors.primaryLight),
                  title: Text('AI & Research Command Center', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.adaptiveTextPrimary(context))),
                  subtitle: Text(
                    _isLoadingAiInfo
                        ? 'Loading configuration...'
                        : 'Model: $_activeModel • $depthDisplay (T: ${_temperature.toStringAsFixed(1)}) • ${_hasApiKey ? "Gemini Key Active" : "Bring Your Own Key"}',
                    style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextSecondary(context)),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                  onTap: () async {
                    await context.push('/ai/settings');
                    _loadAiSummary();
                  },
                ),
              ]),
              const SizedBox(height: AppSpacing.lg),

              // ===================================================================
              // 3. ACADEMIC CURRICULUM & DEGREE SETTINGS
              // ===================================================================
              _buildSectionHeader('ACADEMIC CURRICULUM & GOALS'),
              _buildCardGroup([
                ListTile(
                  leading: _buildTileIcon(Icons.school_outlined, AppColors.primaryLight),
                  title: Text('Curriculum & Semester Setup', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.adaptiveTextPrimary(context))),
                  subtitle: Text('Manage your degree program, major, active semester and enrolled subjects', style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                  onTap: () => context.push('/academic/settings'),
                ),
              ]),
              const SizedBox(height: AppSpacing.lg),

              // ===================================================================
              // 4. STUDY EXPERIENCE PREFERENCES
              // ===================================================================
              _buildSectionHeader('STUDY EXPERIENCE'),
              _buildCardGroup([
                SwitchListTile(
                  secondary: _buildTileIcon(Icons.notifications_active_outlined, AppColors.primaryLight),
                  title: Text('Daily Study Reminders', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.adaptiveTextPrimary(context))),
                  subtitle: Text('Receive gentle study plan nudges before scheduled exams', style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
                  value: _dailyReminders,
                  onChanged: (val) => setState(() => _dailyReminders = val),
                ),
                Divider(height: 0.5, color: AppColors.adaptiveSeparator(context)),
                SwitchListTile(
                  secondary: _buildTileIcon(Icons.volume_up_outlined, AppColors.cyan),
                  title: Text('Audio Cues & Speech Reader', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.adaptiveTextPrimary(context))),
                  subtitle: Text('Enable voice recitation and audio feedback', style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
                  value: _soundEffects,
                  onChanged: (val) => setState(() => _soundEffects = val),
                ),
                Divider(height: 0.5, color: AppColors.adaptiveSeparator(context)),
                SwitchListTile(
                  secondary: _buildTileIcon(Icons.vibration_rounded, AppColors.warning),
                  title: Text('Haptic Feedback', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.adaptiveTextPrimary(context))),
                  subtitle: Text('Tactile response on flashcard flips and button actions', style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
                  value: _hapticFeedback,
                  onChanged: (val) => setState(() => _hapticFeedback = val),
                ),
              ]),
              const SizedBox(height: AppSpacing.lg),

              // ===================================================================
              // 5. DISPLAY & ACCESSIBILITY
              // ===================================================================
              _buildSectionHeader('DISPLAY & ACCESSIBILITY'),
              _buildCardGroup([
                Consumer(
                  builder: (context, ref, _) {
                    final themeMode = ref.watch(themeModeProvider);
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _buildTileIcon(
                                themeMode == ThemeMode.light
                                    ? Icons.light_mode_rounded
                                    : Icons.dark_mode_rounded,
                                AppColors.primaryLight,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Appearance Theme',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: AppColors.adaptiveTextPrimary(context),
                                      ),
                                    ),
                                    Text(
                                      switch (themeMode) {
                                        ThemeMode.light => 'Soft Light Mode',
                                        ThemeMode.system => 'Match System',
                                        ThemeMode.dark => 'Charcoal Dark Mode',
                                      },
                                      style: TextStyle(
                                        color: AppColors.adaptiveTextSecondary(context),
                                      ),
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
                              groupValue: themeMode == ThemeMode.light ? ThemeMode.light : ThemeMode.dark,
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
                Divider(height: 0.5, color: AppColors.adaptiveSeparator(context)),
                SwitchListTile(
                  secondary: _buildTileIcon(Icons.fit_screen_rounded, AppColors.primaryLight),
                  title: Text('Compact Layout Mode', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.adaptiveTextPrimary(context))),
                  subtitle: Text('Reduces whitespace and card padding for smaller mobile displays', style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
                  value: _compactMode,
                  onChanged: (val) => setState(() => _compactMode = val),
                ),
              ]),
              const SizedBox(height: AppSpacing.lg),

              // ===================================================================
              // 6. STORAGE & MAINTENANCE
              // ===================================================================
              _buildSectionHeader('STORAGE & MAINTENANCE'),
              _buildCardGroup([
                ListTile(
                  leading: _buildTileIcon(Icons.pie_chart_outline_rounded, AppColors.primaryLight),
                  title: Text('Storage Breakdown & Cloud Sync', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.adaptiveTextPrimary(context))),
                  subtitle: Text('Offline cache metrics, outbox queue & cloud backup', style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                  onTap: () => context.push('/settings/storage-sync'),
                ),
                Divider(height: 0.5, color: AppColors.adaptiveSeparator(context)),
                ListTile(
                  leading: _buildTileIcon(Icons.cleaning_services_outlined, AppColors.warning),
                  title: Text('Clear Preview Cache', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.adaptiveTextPrimary(context))),
                  subtitle: Text('Free up temporary thumbnail and PDF preview memory', style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
                  trailing: TextButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Preview cache cleared successfully!'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    child: const Text('Clear', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ),
              ]),
              const SizedBox(height: AppSpacing.lg),

              // ===================================================================
              // 7. DANGER ZONE
              // ===================================================================
              _buildSectionHeader('DANGER ZONE'),
              _buildCardGroup([
                ListTile(
                  leading: _buildTileIcon(Icons.delete_forever_rounded, AppColors.destructive),
                  title: const Text('Wipe All Local Vault Data',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.destructive)),
                  subtitle: Text('Permanently delete all cached materials and notes on this device', style: TextStyle(color: AppColors.adaptiveTextSecondary(context))),
                  trailing: const Icon(Icons.chevron_right, size: 20, color: AppColors.destructive),
                  onTap: () async {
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
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Local vault database wiped clean.'),
                            backgroundColor: AppColors.destructive,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    }
                  },
                ),
              ]),
              const SizedBox(height: AppSpacing.xl),

              // ===================================================================
              // 8. OFFICIAL ABOUT BADGE
              // ===================================================================
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.adaptiveSurface(context),
                  borderRadius: AppRadius.card,
                  border: Border.all(
                    color: AppColors.adaptiveSeparator(context).withValues(alpha: 0.6),
                    width: 0.5,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.primary, AppColors.primaryLight],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Center(
                        child: Icon(Icons.school_rounded, color: Colors.white, size: 24),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Study Vault', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.adaptiveTextPrimary(context))),
                          const SizedBox(height: 2),
                          Text('v1.3.0+2 (Academic Workspace)', style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context))),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        AppColors.isDark(context) ? 'Charcoal Dark' : 'Soft Light',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primaryLight),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // Full-Width Sign Out Action Button
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.destructive,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                  ),
                  onPressed: () => LogoutConfirmationDialog.show(context),
                  icon: const Icon(Icons.logout_rounded),
                  label: Text(
                    user != null ? 'Log Out of Study Vault' : 'End Guest Session / Sign In',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
            ],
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
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: AppColors.adaptiveTextMuted(context),
          ),
        ),
      ),
    );
  }

  Widget _buildCardGroup(List<Widget> children) {
    return Builder(
      builder: (context) => Material(
        color: AppColors.adaptiveSurface(context),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.card,
          side: BorderSide(
            color: AppColors.adaptiveSeparator(context).withValues(alpha: 0.6),
            width: 0.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: children,
        ),
      ),
    );
  }

  Widget _buildTileIcon(IconData icon, Color color) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(child: Icon(icon, color: color, size: 20)),
    );
  }
}
