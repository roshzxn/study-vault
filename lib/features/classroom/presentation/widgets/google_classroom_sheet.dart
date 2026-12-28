import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/classroom/presentation/providers/google_classroom_provider.dart';

/// Modal sheet for connecting a separate Google Classroom account, running live
/// syncs, configuring sync options, and pasting the public Web Application Client ID.
class GoogleClassroomSheet extends ConsumerStatefulWidget {
  const GoogleClassroomSheet({super.key});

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

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                    'Uses a separate Google account — works with college Workspace emails',
                    style: AppTypography.caption.copyWith(color: textMuted),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.close_rounded, color: textSecondary),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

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
                        ? Icons.check_circle_rounded
                        : Icons.link_off_rounded,
                    color: gcState.isConnected ? accent : textMuted,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      gcState.isConnected
                          ? 'Connected: ${gcState.connectedEmail}'
                          : 'Not connected',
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
                    ? 'Last synced: ${_formatSyncTime(gcState.lastSyncedAt)} • Offline Drive: ${gcState.hasDriveScope ? "Enabled" : "Ask on download"}'
                    : 'Imports your courses, topics, assignments, due dates, announcements, materials, and submission status into Study Vault.',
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

        // Primary Action Buttons
        if (!gcState.isConnected)
          AppButton(
            text: gcState.isConnecting || gcState.isSyncing
                ? 'Connecting & Syncing...'
                : 'Connect Google Classroom',
            isLoading: gcState.isConnecting || gcState.isSyncing,
            icon: const Icon(Icons.login_rounded, size: 18),
            onPressed: gcState.isConnecting || gcState.isSyncing
                ? null
                : () async {
                    if (gcState.webClientId.isEmpty &&
                        _clientIdCtrl.text.trim().isNotEmpty) {
                      await controller.saveWebClientId(_clientIdCtrl.text);
                    }
                    await controller.connectAndSync();
                  },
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
              onPressed: gcState.isSyncing ? null : () => controller.disconnect(),
            ),
          ),
        ],

        const SizedBox(height: AppSpacing.md),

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

        // Collapsible Setup Guide & Client ID
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _showSetup = !_showSetup),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Icon(Icons.settings_outlined, size: 18, color: accent),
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
                Text(
                  '1. In Google Cloud Console, enable "Google Classroom API" and "Google Drive API".\n'
                  '2. Create an Android OAuth Client ID with package name "com.mif.studyvault" and your signing SHA-1.\n'
                  '3. Create a Web Application OAuth Client ID and paste it below (no client secret is needed in the app):',
                  style: AppTypography.caption.copyWith(
                    color: textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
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
                        if (data?.text != null && data!.text!.trim().isNotEmpty) {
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
}
