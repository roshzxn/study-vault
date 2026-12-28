import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/config/google_classroom_config.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:study_vault/features/classroom/presentation/providers/google_classroom_provider.dart';

/// Polished workflow modal for Google Classroom setup, account connection,
/// live sync controls, and clear Cloud Sync / Google Auth status transparency.
/// Designed to feel complete and helpful even when the user defers OAuth setup.
class GoogleClassroomSheet extends ConsumerStatefulWidget {
  const GoogleClassroomSheet({super.key});

  static const String androidPackageName = 'com.mif.studyvault';
  static const String debugSha1 =
      'A3:23:C3:B5:6D:F7:FE:6E:8E:85:57:E5:21:59:7B:5E:70:D1:7B:2A';

  static Future<void> show(BuildContext context) {
    return AppBottomSheet.show<void>(
      context: context,
      isScrollable: true,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: const GoogleClassroomSheet(),
    );
  }

  @override
  ConsumerState<GoogleClassroomSheet> createState() =>
      _GoogleClassroomSheetState();
}

class _GoogleClassroomSheetState extends ConsumerState<GoogleClassroomSheet> {
  final TextEditingController _clientIdCtrl = TextEditingController();
  bool _showSetup = false;
  bool _clientIdLoaded = false;

  @override
  void dispose() {
    _clientIdCtrl.dispose();
    super.dispose();
  }

  String _formatSyncTime(DateTime? dt) {
    if (dt == null) return 'Not synced yet';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 45) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _copyValue(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied to clipboard'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gcState = ref.watch(googleClassroomProvider);
    final controller = ref.read(googleClassroomProvider.notifier);
    final accent = Theme.of(context).colorScheme.secondary;
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);

    if (!_clientIdLoaded && gcState.webClientId.isNotEmpty) {
      _clientIdCtrl.text = gcState.webClientId;
      _clientIdLoaded = true;
    }

    final hasClientId = gcState.webClientId.trim().isNotEmpty;
    final Color statusColor;
    final String statusBadge;
    final IconData statusIcon;

    if (gcState.isConnected) {
      statusColor = accent;
      statusBadge = 'Connected';
      statusIcon = Icons.check_circle_rounded;
    } else if (hasClientId) {
      statusColor = accent;
      statusBadge = 'Ready';
      statusIcon = Icons.bolt_rounded;
    } else {
      statusColor = AppColors.warning;
      statusBadge = 'Setup Pending';
      statusIcon = Icons.schedule_rounded;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.school_rounded, color: accent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Google Classroom Sync',
                    style: AppTypography.title.copyWith(color: textPrimary),
                  ),
                  Text(
                    'Works with any college Workspace or personal Google account',
                    style: AppTypography.caption.copyWith(color: textMuted),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: statusColor.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(statusIcon, size: 12, color: statusColor),
                  const SizedBox(width: 4),
                  Text(
                    statusBadge,
                    style: AppTypography.labelSmall.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // Workflow Strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.adaptiveSurfaceSecondary(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.adaptiveBorder(context)),
          ),
          child: Row(
            children: [
              _buildFlowStep(
                context,
                label: 'Setup',
                done: hasClientId || gcState.isConnected,
                active: !hasClientId && !gcState.isConnected,
                accent: accent,
              ),
              _buildFlowConnector(context, hasClientId || gcState.isConnected, accent),
              _buildFlowStep(
                context,
                label: 'Connect',
                done: gcState.isConnected,
                active: hasClientId && !gcState.isConnected,
                accent: accent,
              ),
              _buildFlowConnector(context, gcState.isConnected, accent),
              _buildFlowStep(
                context,
                label: 'Sync',
                done: gcState.lastSyncedAt != null,
                active: gcState.isConnected && gcState.lastSyncedAt == null,
                accent: accent,
              ),
              _buildFlowConnector(context, gcState.lastSyncedAt != null, accent),
              _buildFlowStep(
                context,
                label: 'Study AI',
                done: GoogleClassroomConfig.enableDriveDownload
                    ? gcState.hasDriveScope
                    : gcState.lastSyncedAt != null,
                active: false,
                accent: accent,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Status Card
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.adaptiveSurfaceSecondary(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: gcState.isConnected
                  ? accent.withValues(alpha: 0.35)
                  : AppColors.adaptiveBorder(context),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    gcState.isConnected
                        ? Icons.verified_user_outlined
                        : hasClientId
                            ? Icons.link_rounded
                            : Icons.info_outline_rounded,
                    color: statusColor,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      gcState.isConnected
                          ? 'Connected: ${gcState.connectedEmail}'
                          : hasClientId
                              ? 'Web Client ID saved — ready to connect'
                              : 'You can finish Google Cloud setup anytime later',
                      style: AppTypography.bodySmall.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                gcState.isConnected
                    ? 'Last synced: ${_formatSyncTime(gcState.lastSyncedAt)} • Drive: ${GoogleClassroomConfig.enableDriveDownload ? (gcState.hasDriveScope ? "Offline enabled" : "Ask on download") : "Links only"}'
                    : 'Once connected, your courses, assignments, due dates, announcements, and materials automatically flow into Classrooms, Tasks, Calendar, and Vault Subjects.',
                style: AppTypography.caption.copyWith(
                  color: textSecondary,
                  height: 1.35,
                ),
              ),
              if (gcState.lastSummary != null) ...[
                const SizedBox(height: 8),
                Text(
                  gcState.lastSummary!,
                  style: AppTypography.caption.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (gcState.warnings.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Notes: ${gcState.warnings.take(3).join(" • ")}',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.warning,
                  ),
                ),
              ],
            ],
          ),
        ),

        if (gcState.errorMessage != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.destructive.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.destructive.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.destructive,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    gcState.errorMessage!,
                    style: AppTypography.caption.copyWith(
                      color: textPrimary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: AppSpacing.md),

        // Primary Actions
        if (!gcState.isConnected)
          Row(
            children: [
              Expanded(
                child: AppButton(
                  text: gcState.isConnecting || gcState.isSyncing
                      ? 'Connecting...'
                      : hasClientId
                          ? 'Connect Google Classroom'
                          : 'Set Up Now',
                  isLoading: gcState.isConnecting || gcState.isSyncing,
                  icon: Icon(
                    hasClientId ? Icons.login_rounded : Icons.tune_rounded,
                    size: 18,
                  ),
                  onPressed: gcState.isConnecting || gcState.isSyncing
                      ? null
                      : () async {
                          if (!hasClientId &&
                              _clientIdCtrl.text.trim().isEmpty) {
                            setState(() => _showSetup = true);
                            return;
                          }
                          if (!hasClientId &&
                              _clientIdCtrl.text.trim().isNotEmpty) {
                            await controller.saveWebClientId(
                              _clientIdCtrl.text,
                            );
                          }
                          await controller.connectAndSync();
                        },
                ),
              ),
              if (!hasClientId) ...[
                const SizedBox(width: 10),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Later'),
                ),
              ],
            ],
          )
        else ...[
          AppButton(
            text: gcState.isSyncing ? 'Syncing Classroom...' : 'Sync Now',
            isLoading: gcState.isSyncing,
            icon: const Icon(Icons.sync_rounded, size: 18),
            onPressed: gcState.isSyncing
                ? null
                : () => controller.syncNow(promptIfNeeded: true),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.destructive,
                side: BorderSide(
                  color: AppColors.destructive.withValues(alpha: 0.45),
                ),
                minimumSize: const Size.fromHeight(42),
              ),
              icon: const Icon(Icons.link_off_rounded, size: 17),
              label: const Text('Disconnect Google Classroom'),
              onPressed:
                  gcState.isSyncing ? null : () => controller.disconnect(),
            ),
          ),
        ],

        const SizedBox(height: AppSpacing.md),

        // Cloud Sync & Transfer Between Google Auth Flows
        Consumer(
          builder: (context, ref, _) {
            final authUser = ref.watch(authRepositoryProvider).getCurrentUser();
            final isSignedInVault = authUser != null;
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.adaptiveSurfaceSecondary(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.adaptiveBorder(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.swap_horiz_rounded, size: 17, color: accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Cloud Sync, Google Auth & Transfer',
                          style: AppTypography.bodySmall.copyWith(
                            color: textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildInfoLine(
                    context,
                    title: '1. Study Vault Login (Supabase Google OAuth)',
                    detail: isSignedInVault
                        ? 'Live & signed in as ${authUser.email}.'
                        : 'Live & enabled on Supabase — currently in Guest mode.',
                    color: accent,
                  ),
                  const SizedBox(height: 4),
                  _buildInfoLine(
                    context,
                    title: '2. Google Classroom OAuth',
                    detail: gcState.isConnected
                        ? 'Connected: ${gcState.connectedEmail} (separate picker).'
                        : 'Separate college/personal picker • $statusBadge.',
                    color: statusColor,
                  ),
                  const SizedBox(height: 4),
                  _buildInfoLine(
                    context,
                    title: '3. Supabase Cloud Backup',
                    detail:
                        'Subjects, Materials, Classrooms, Tasks & Calendar all wired to sync.',
                    color: accent,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: accent,
                          side: BorderSide(color: accent.withValues(alpha: 0.45)),
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.login_rounded, size: 15),
                        label: Text(
                          isSignedInVault
                              ? 'Switch Vault Google'
                              : 'Sign In Vault (Google)',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onPressed: gcState.isSyncing
                            ? null
                            : () async {
                                await ref
                                    .read(authControllerProvider.notifier)
                                    .signInWithGoogle();
                                await controller.loadState();
                              },
                      ),
                      if (isSignedInVault && gcState.transferableCount > 0)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.drive_file_move_rounded, size: 15),
                          label: Text(
                            'Transfer ${gcState.transferableCount} Local Items',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: gcState.isSyncing
                              ? null
                              : () => controller.transferDataToCurrentAccount(),
                        ),
                      if (gcState.isConnected)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: textPrimary,
                            side: BorderSide(
                              color: AppColors.adaptiveBorder(context),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.switch_account_rounded, size: 15),
                          label: const Text(
                            'Transfer Classroom Account',
                            style: TextStyle(fontSize: 11.5),
                          ),
                          onPressed: gcState.isSyncing
                              ? null
                              : () => _showTransferAccountDialog(context, controller),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),

        const SizedBox(height: AppSpacing.sm),

        // Sync Preferences
        Material(
          color: Colors.transparent,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Auto-create Vault Subjects',
              style: AppTypography.bodySmall.copyWith(color: textPrimary),
            ),
            subtitle: Text(
              'Link each course to a matching subject so AI can read its materials',
              style: AppTypography.caption.copyWith(color: textMuted),
            ),
            value: gcState.autoCreateSubjects,
            activeThumbColor: accent,
            onChanged: controller.setAutoCreateSubjects,
          ),
        ),
        Material(
          color: Colors.transparent,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Include Archived Courses',
              style: AppTypography.bodySmall.copyWith(color: textPrimary),
            ),
            subtitle: Text(
              'Also import past semesters from Google Classroom',
              style: AppTypography.caption.copyWith(color: textMuted),
            ),
            value: gcState.includeArchived,
            activeThumbColor: accent,
            onChanged: controller.setIncludeArchived,
          ),
        ),

        const Divider(height: AppSpacing.md),

        // Collapsible 4-Step Setup Checklist & Web Client ID
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _showSetup = !_showSetup),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Icon(Icons.checklist_rounded, size: 18, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Setup Guide & Web Client ID',
                    style: AppTypography.bodySmall.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  _showSetup
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: textSecondary,
                ),
              ],
            ),
          ),
        ),
        if (_showSetup) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.adaptiveSurfaceSecondary(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.adaptiveBorder(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildChecklistItem(
                  context,
                  step: '1',
                  text: GoogleClassroomConfig.enableDriveDownload
                      ? 'Enable "Google Classroom API" and "Google Drive API" in Google Cloud Console.'
                      : 'Enable "Google Classroom API" in Google Cloud Console (Drive API only needed if enabling offline downloads).',
                  accent: accent,
                ),
                const SizedBox(height: 8),
                _buildChecklistItem(
                  context,
                  step: '2',
                  text:
                      'Configure OAuth consent screen with read-only Classroom scopes + add your email as a Test user.',
                  accent: accent,
                ),
                const SizedBox(height: 8),
                _buildChecklistItem(
                  context,
                  step: '3',
                  text:
                      'Create an Android OAuth Client ID using these values:',
                  accent: accent,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ActionChip(
                      avatar: Icon(Icons.copy_rounded, size: 14, color: accent),
                      label: const Text(
                        'Package: com.mif.studyvault',
                        style: TextStyle(fontSize: 11),
                      ),
                      onPressed: () => _copyValue(
                        'Package name',
                        GoogleClassroomSheet.androidPackageName,
                      ),
                    ),
                    ActionChip(
                      avatar: Icon(Icons.fingerprint_rounded, size: 14, color: accent),
                      label: const Text(
                        'Copy Debug SHA-1',
                        style: TextStyle(fontSize: 11),
                      ),
                      onPressed: () => _copyValue(
                        'Debug SHA-1',
                        GoogleClassroomSheet.debugSha1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildChecklistItem(
                  context,
                  step: '4',
                  text:
                      'Create a Web Application Client ID and paste it below (no client secret needed on Android):',
                  accent: accent,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _clientIdCtrl,
                  style: TextStyle(color: textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'Web Application Client ID',
                    hintText: '123456789-abc.apps.googleusercontent.com',
                    suffixIcon: IconButton(
                      tooltip: 'Paste from clipboard',
                      icon: const Icon(Icons.content_paste_rounded, size: 18),
                      onPressed: () async {
                        final data = await Clipboard.getData('text/plain');
                        if (data?.text != null &&
                            data!.text!.trim().isNotEmpty) {
                          _clientIdCtrl.text = data.text!.trim();
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    icon: const Icon(Icons.save_outlined, size: 16),
                    label: const Text('Save Client ID'),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await controller.saveWebClientId(_clientIdCtrl.text);
                      if (!mounted) return;
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Google Web Client ID saved.'),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _showTransferAccountDialog(
    BuildContext context,
    GoogleClassroomController controller,
  ) async {
    await AppModal.show<void>(
      context: context,
      title: 'Switch / Transfer Classroom Account',
      content: Text(
        'Choose what to do with previously synced Google Classroom courses before connecting a different Google account.\n\n'
        'Your personal notes, local classrooms, and offline-downloaded PDFs are always kept safe.',
        style: AppTypography.bodySmall.copyWith(
          color: AppColors.adaptiveTextSecondary(context),
          height: 1.4,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            controller.switchGoogleClassroomAccount(replaceOldData: true);
          },
          child: const Text(
            'Replace & Switch',
            style: TextStyle(color: AppColors.destructive),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.secondary,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            Navigator.of(context).pop();
            controller.switchGoogleClassroomAccount(replaceOldData: false);
          },
          child: const Text('Keep & Switch'),
        ),
      ],
    );
  }

  Widget _buildFlowStep(
    BuildContext context, {
    required String label,
    required bool done,
    required bool active,
    required Color accent,
  }) {
    final textMuted = AppColors.adaptiveTextMuted(context);
    final color = done || active ? accent : textMuted;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done
                ? accent
                : active
                    ? accent.withValues(alpha: 0.16)
                    : Colors.transparent,
            border: Border.all(
              color: done || active
                  ? accent
                  : AppColors.adaptiveBorder(context),
              width: 1.4,
            ),
          ),
          child: Icon(
            done ? Icons.check_rounded : Icons.circle,
            size: done ? 13 : 6,
            color: done ? Colors.white : color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: AppTypography.labelSmall.copyWith(
            fontSize: 10,
            color: done || active
                ? AppColors.adaptiveTextPrimary(context)
                : textMuted,
            fontWeight: done || active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildFlowConnector(BuildContext context, bool done, Color accent) {
    return Expanded(
      child: Container(
        height: 1.5,
        margin: const EdgeInsets.only(bottom: 14, left: 4, right: 4),
        color: done ? accent : AppColors.adaptiveBorder(context),
      ),
    );
  }

  Widget _buildInfoLine(
    BuildContext context, {
    required String title,
    required String detail,
    required Color color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 6,
          height: 6,
          margin: const EdgeInsets.only(top: 5, right: 7),
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: AppTypography.caption.copyWith(
                color: AppColors.adaptiveTextSecondary(context),
                height: 1.35,
              ),
              children: [
                TextSpan(
                  text: '$title: ',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.adaptiveTextPrimary(context),
                  ),
                ),
                TextSpan(text: detail),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChecklistItem(
    BuildContext context, {
    required String step,
    required String text,
    required Color accent,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          margin: const EdgeInsets.only(top: 1, right: 8),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.16),
            shape: BoxShape.circle,
          ),
          child: Text(
            step,
            style: TextStyle(
              color: accent,
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Expanded(
          child: Text(
            text,
            style: AppTypography.caption.copyWith(
              color: AppColors.adaptiveTextSecondary(context),
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
