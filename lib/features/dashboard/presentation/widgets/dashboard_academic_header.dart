import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/theme/app_personalization_provider.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/app_bottom_sheet.dart';
import 'package:study_vault/core/design/widgets/app_glass_icon_button.dart';
import 'package:study_vault/core/tutorials/tutorial_targets.dart';
import 'package:study_vault/features/dashboard/domain/models/home_layout_config.dart';
import 'package:study_vault/features/dashboard/presentation/providers/dashboard_state.dart';
import 'package:study_vault/features/dashboard/presentation/providers/home_customization_provider.dart';
import 'package:study_vault/features/sync/presentation/providers/sync_provider.dart';
import 'package:study_vault/features/sharing/presentation/providers/sharing_providers.dart';
import 'package:study_vault/features/profile/presentation/providers/profile_provider.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
import 'package:study_vault/features/academic/presentation/widgets/semester_transition_dialog.dart';
import 'customize_home_sheet.dart';
import 'period_selector_sheet.dart';

/// Unified modal sheet for switching active workspace and/or academic period.
Future<void> showWorkspaceAndPeriodSheet({
  required BuildContext context,
  required DashboardState state,
  required ValueChanged<String> onWorkspaceSelected,
  required ValueChanged<String> onPeriodSelected,
}) {
  final hasMultipleWorkspaces = state.workspaces.length > 1;
  final hasPeriods = !state.isPersonalLearning && state.history.isNotEmpty;

  return AppBottomSheet.show<void>(
    context: context,
    title: hasMultipleWorkspaces ? 'Workspace & Period' : 'Switch Period',
    isScrollable: true,
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.sm,
      AppSpacing.md,
      AppSpacing.lg,
    ),
    child: Builder(
      builder: (ctx) {
        final borderColor = AppColors.adaptiveBorder(ctx);
        final textPrimary = AppColors.adaptiveTextPrimary(ctx);
        final textSecondary = AppColors.adaptiveTextSecondary(ctx);
        final textMuted = AppColors.adaptiveTextMuted(ctx);
        final accent = PersonalizationScope.of(ctx).accent.adaptive(ctx);

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasMultipleWorkspaces) ...[
              Text(
                'WORKSPACES',
                style: AppTypography.sectionHeader.copyWith(color: textMuted),
              ),
              const SizedBox(height: 8),
              ...state.workspaces.map((ws) {
                final isSelected = ws.id == state.activeWorkspace?.id;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.button,
                    border: Border.all(
                      color: isSelected ? accent : borderColor,
                      width: isSelected ? 1.4 : 0.85,
                    ),
                  ),
                  child: Material(
                    color: isSelected
                        ? accent.withValues(alpha: AppColors.isDark(ctx) ? 0.16 : 0.08)
                        : AppColors.adaptiveSurface(ctx),
                    borderRadius: AppRadius.button,
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      dense: true,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.pop(ctx);
                        onWorkspaceSelected(ws.id);
                      },
                      leading: Icon(
                        ws.purpose.icon,
                        color: isSelected ? accent : textSecondary,
                      ),
                      title: Text(
                        ws.name,
                        style: AppTypography.body.copyWith(
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? textPrimary : textSecondary,
                        ),
                      ),
                      subtitle: Text(
                        ws.purpose.title,
                        style: AppTypography.caption.copyWith(color: textMuted),
                      ),
                      trailing: isSelected
                          ? Icon(Icons.check_circle_rounded, color: accent, size: 20)
                          : null,
                    ),
                  ),
                );
              }),
            ],
            if (hasPeriods) ...[
              if (hasMultipleWorkspaces) const SizedBox(height: 12),
              Text(
                'ACADEMIC PERIOD',
                style: AppTypography.sectionHeader.copyWith(color: textMuted),
              ),
              const SizedBox(height: 8),
              ...state.history.expand((yr) => yr.periods.map((pw) => (yr: yr.year, pw: pw))).map((entry) {
                final period = entry.pw.period;
                final yearName = entry.yr.yearName;
                final isSelected = period.id == state.selectedPeriod?.id;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.button,
                    border: Border.all(
                      color: isSelected ? accent : borderColor,
                      width: isSelected ? 1.4 : 0.85,
                    ),
                  ),
                  child: Material(
                    color: isSelected
                        ? accent.withValues(alpha: AppColors.isDark(ctx) ? 0.16 : 0.08)
                        : AppColors.adaptiveSurface(ctx),
                    borderRadius: AppRadius.button,
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      dense: true,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.pop(ctx);
                        onPeriodSelected(period.id);
                      },
                      leading: Icon(
                        period.isCurrent
                            ? Icons.calendar_month_rounded
                            : Icons.history_rounded,
                        color: isSelected ? accent : textSecondary,
                      ),
                      title: Text(
                        period.name,
                        style: AppTypography.body.copyWith(
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? textPrimary : textSecondary,
                        ),
                      ),
                      subtitle: Text(
                        '${period.isCurrent ? 'Current Period' : 'Historical Archive'} · $yearName',
                        style: AppTypography.caption.copyWith(color: textMuted),
                      ),
                      trailing: isSelected
                          ? Icon(Icons.check_circle_rounded, color: accent, size: 20)
                          : null,
                    ),
                  ),
                );
              }),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    final currentName = state.selectedPeriod?.name ??
                        state.currentPeriod?.name ??
                        'Semester 1';
                    final numMatch = RegExp(r'(\d+)$').firstMatch(currentName);
                    final nextName = numMatch != null
                        ? '${currentName.substring(0, numMatch.start)}${int.parse(numMatch.group(1)!) + 1}'
                        : '$currentName (Next)';
                    final currentYear = state.history
                        .where((yr) => yr.periods.any(
                              (p) => p.period.id == (state.currentPeriod?.id ?? state.selectedPeriod?.id),
                            ))
                        .firstOrNull
                        ?.year
                        .yearName;
                    final prevSubjects = state.subjects.map((s) => s.subject.name).toList();
                    final parentCtx = Navigator.of(ctx, rootNavigator: true).context;
                    Navigator.pop(ctx);
                    SemesterTransitionDialog.show(
                      context: parentCtx,
                      currentPeriodName: currentName,
                      suggestedNextPeriodName: nextName,
                      previousSubjectNames: prevSubjects,
                      currentYearName: currentYear,
                    );
                  },
                  icon: Icon(Icons.add_circle_outline_rounded, size: 18, color: accent),
                  label: Text(
                    'Start Next Semester',
                    style: TextStyle(color: accent, fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: accent.withValues(alpha: 0.45)),
                    shape: RoundedRectangleBorder(borderRadius: AppRadius.button),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    ),
  );
}

/// Ultra-clean Apple-style Home header.
/// Supports `simple` (default 1-row), `minimal` (name + icons), and `classic` (with chips).
class DashboardAcademicHeader extends ConsumerWidget {
  final DashboardState state;
  final ValueChanged<String> onWorkspaceSelected;
  final ValueChanged<String> onPeriodSelected;

  const DashboardAcademicHeader({
    super.key,
    required this.state,
    required this.onWorkspaceSelected,
    required this.onPeriodSelected,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(homeCustomizationProvider);
    final prefs = PersonalizationScope.of(context);
    final accentColor = prefs.accent.adaptive(context);
    final hasMultipleWorkspaces = state.workspaces.length > 1;
    final hasPeriods = !state.isPersonalLearning && state.history.isNotEmpty;

    final syncState = ref.watch(syncProvider);
    final unreadCount = ref.watch(shareNotificationsProvider).unreadCount +
        ref.watch(unreadReminderCountProvider);
    final profile = ref.watch(profileDataProvider).valueOrNull;

    final fullName = (state.userFullName?.trim().isNotEmpty == true)
        ? state.userFullName!.trim()
        : (profile?['full_name']?.toString().trim().isNotEmpty == true
            ? profile!['full_name'].toString().trim()
            : 'Scholar');
    final initial = fullName.isNotEmpty ? fullName[0].toUpperCase() : 'S';
    final currentUser = ref.watch(authRepositoryProvider).getCurrentUser();

    final String syncLabel;
    final Color syncColor;
    if (syncState.isSyncing) {
      syncLabel = 'Syncing...';
      syncColor = accentColor;
    } else if (currentUser == null) {
      syncLabel = 'Saved on this device';
      syncColor = AppColors.adaptiveTextMuted(context);
    } else if (syncState.isOffline) {
      syncLabel = 'Offline mode';
      syncColor = AppColors.warning;
    } else if (syncState.schemaWarning != null || syncState.hasError) {
      syncLabel = syncState.schemaWarning != null
          ? 'Sync schema update required'
          : 'Sync issue — tap Settings';
      syncColor = AppColors.destructive;
    } else {
      syncLabel = 'Synced to cloud';
      syncColor = AppColors.emerald;
    }

    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final isClassic = config.headerStyle == HomeHeaderStyle.classic;
    final isMinimal = config.headerStyle == HomeHeaderStyle.minimal;

    final showGreetingLine = config.showGreeting && !isMinimal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Row 1: Identity + 3 tight 36dp Liquid Glass circles
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showGreetingLine) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            state.greeting,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption.copyWith(
                              color: textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ),
                        if (config.showSyncDot) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            message: syncLabel,
                            child: Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: syncColor,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: syncColor.withValues(alpha: 0.45),
                                    blurRadius: 5,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 1),
                  ],
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          fullName,
                          style: AppTypography.headline.copyWith(
                            fontSize: isMinimal ? 20 : 22,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                            letterSpacing: -0.5,
                            height: 1.15,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (!showGreetingLine && config.showSyncDot) ...[
                        const SizedBox(width: 7),
                        Tooltip(
                          message: syncLabel,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: syncColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (isClassic) ...[
                    const SizedBox(height: 2),
                    Text(
                      hasMultipleWorkspaces
                          ? (state.activeWorkspace?.purpose.title ?? state.academicIdentityTitle)
                          : state.academicIdentityTitle,
                      style: AppTypography.caption.copyWith(
                        color: accentColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(width: AppSpacing.xs),

            AppGlassIconButton(
              key: TutorialTargets.homeCustomizeBtn,
              icon: Icons.tune_rounded,
              size: 36,
              iconSize: 18,
              tooltip: 'Customize Home',
              onPressed: () => CustomizeHomeSheet.show(context),
            ),

            const SizedBox(width: 6),

            AppGlassIconButton(
              icon: CupertinoIcons.bell,
              size: 36,
              iconSize: 18,
              tooltip: 'Reminders & Notifications',
              badgeCount: unreadCount.toInt(),
              onPressed: () => context.push('/reminders'),
            ),

            const SizedBox(width: 6),

            Tooltip(
              key: TutorialTargets.homeAvatarBtn,
              message: 'Profile & Study Spaces',
              child: GestureDetector(
                onTap: () => context.push('/profile'),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: prefs.accent.gradient,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: AppColors.isDark(context) ? 0.32 : 0.65),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: prefs.accent.primary.withValues(alpha: 0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        // Classic-only secondary chip row (Simple & Minimal put context inside the search pill)
        if (isClassic && (hasMultipleWorkspaces || hasPeriods || state.academicSubtitle.isNotEmpty)) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (hasMultipleWorkspaces)
                ActionChip(
                  shape: const StadiumBorder(),
                  backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                  side: BorderSide(color: AppColors.adaptiveBorder(context)),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  avatar: Icon(
                    state.activeWorkspace?.purpose.icon ?? Icons.school_outlined,
                    size: 14,
                    color: accentColor,
                  ),
                  label: Text(
                    state.activeWorkspace?.name ?? 'Workspace',
                    style: AppTypography.caption.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  onPressed: () => showWorkspaceAndPeriodSheet(
                    context: context,
                    state: state,
                    onWorkspaceSelected: onWorkspaceSelected,
                    onPeriodSelected: onPeriodSelected,
                  ),
                ),
              if (hasPeriods)
                ActionChip(
                  shape: const StadiumBorder(),
                  backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                  side: BorderSide(
                    color: state.isViewingHistoricalPeriod
                        ? AppColors.warning.withValues(alpha: 0.5)
                        : AppColors.adaptiveBorder(context),
                  ),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  avatar: Icon(
                    state.isViewingHistoricalPeriod
                        ? Icons.history_rounded
                        : Icons.calendar_month_outlined,
                    size: 14,
                    color: state.isViewingHistoricalPeriod ? AppColors.warning : accentColor,
                  ),
                  label: Text(
                    state.selectedPeriodName,
                    style: AppTypography.caption.copyWith(
                      color: state.isViewingHistoricalPeriod ? AppColors.warning : textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  onPressed: () {
                    PeriodSelectorSheet.show(
                      context: context,
                      history: state.history,
                      selectedPeriodId: state.selectedPeriod?.id ?? '',
                      onPeriodSelected: onPeriodSelected,
                    );
                  },
                ),
              if (state.academicSubtitle.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    state.academicSubtitle,
                    style: AppTypography.caption.copyWith(
                      color: textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
