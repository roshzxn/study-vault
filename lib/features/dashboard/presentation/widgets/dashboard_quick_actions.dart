import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/app_glass_surface.dart';
import '../../domain/models/home_layout_config.dart';
import '../providers/home_customization_provider.dart';

/// Horizontal scrollable strip of user-pinned student quick actions.
class DashboardQuickActions extends ConsumerWidget {
  final bool isPersonalLearning;
  final VoidCallback onAddSubject;

  const DashboardQuickActions({
    super.key,
    required this.isPersonalLearning,
    required this.onAddSubject,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(homeCustomizationProvider);

    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        children: [
          ...config.pinnedQuickActions.map((action) {
            final spec = _specFor(context, action);
            return Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: _QuickActionPill(
                icon: spec.icon,
                label: spec.label,
                isPrimary: action == config.pinnedQuickActions.first,
                accentColor: spec.color,
                onTap: spec.onTap,
              ),
            );
          }),
          if (!config.pinnedQuickActions.contains(QuickActionId.vault)) ...[
            _QuickActionPill(
              icon: Icons.folder_copy_outlined,
              label: 'Vault',
              accentColor: AppColors.primaryLight,
              onTap: () => context.push('/library'),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
          _QuickActionPill(
            icon: Icons.add_rounded,
            label: isPersonalLearning ? 'Add Topic' : 'Add Subject',
            accentColor: AppColors.primaryLight,
            onTap: onAddSubject,
          ),
        ],
      ),
    );
  }

  ({IconData icon, String label, Color color, VoidCallback onTap}) _specFor(
    BuildContext context,
    QuickActionId action,
  ) {
    switch (action) {
      case QuickActionId.focusTimer:
        return (
          icon: Icons.timer_outlined,
          label: 'Start Focus',
          color: AppColors.success,
          onTap: () => context.go('/planner?tab=3'),
        );
      case QuickActionId.addTask:
        return (
          icon: Icons.check_circle_outline_rounded,
          label: 'New Task',
          color: AppColors.primaryLight,
          onTap: () => context.go('/tasks?action=add'),
        );
      case QuickActionId.importTimetable:
        return (
          icon: Icons.calendar_view_week_rounded,
          label: 'Timetable',
          color: AppColors.info,
          onTap: () => context.go('/planner?tab=0'),
        );
      case QuickActionId.quickNote:
        return (
          icon: Icons.note_add_outlined,
          label: 'Quick Note',
          color: AppColors.amber,
          onTap: () => context.push('/notes/create'),
        );
      case QuickActionId.scanDoc:
        return (
          icon: Icons.document_scanner_outlined,
          label: 'Scan Note',
          color: AppColors.cyan,
          onTap: () => context.push('/scan'),
        );
      case QuickActionId.askAi:
        return (
          icon: Icons.auto_awesome_rounded,
          label: 'Ask AI',
          color: AppColors.primary,
          onTap: () => context.push('/ai'),
        );
      case QuickActionId.flashcards:
        return (
          icon: Icons.style_outlined,
          label: 'Flashcards',
          color: const Color(0xFFBF5AF2),
          onTap: () => context.push('/tools'),
        );
      case QuickActionId.attendance:
        return (
          icon: Icons.fact_check_outlined,
          label: 'Attendance',
          color: AppColors.success,
          onTap: () => context.go('/planner?tab=4'),
        );
      case QuickActionId.vault:
        return (
          icon: Icons.folder_copy_outlined,
          label: 'Vault',
          color: AppColors.primaryLight,
          onTap: () => context.push('/library'),
        );
      case QuickActionId.studyTools:
        return (
          icon: Icons.school_outlined,
          label: 'Study Tools',
          color: const Color(0xFF64D2FF),
          onTap: () => context.push('/tools'),
        );
      case QuickActionId.calendar:
        return (
          icon: Icons.calendar_month_outlined,
          label: 'Calendar',
          color: AppColors.info,
          onTap: () => context.go('/calendar'),
        );
      case QuickActionId.exams:
        return (
          icon: Icons.event_note_outlined,
          label: 'Exams',
          color: AppColors.warning,
          onTap: () => context.go('/planner?tab=2'),
        );
    }
  }
}

class _QuickActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isPrimary;
  final Color accentColor;

  const _QuickActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isPrimary = false,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final fgColor = AppColors.adaptiveTextPrimary(context);

    return AppGlassSurface(
      pill: true,
      variant: isPrimary ? AppGlassVariant.elevated : AppGlassVariant.regular,
      tintColor: isPrimary
          ? accentColor.withValues(alpha: isDark ? 0.24 : 0.14)
          : null,
      borderColorOverride: isPrimary
          ? accentColor.withValues(alpha: isDark ? 0.55 : 0.38)
          : null,
      borderWidth: isPrimary ? 1.0 : 0.8,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: accentColor),
          const SizedBox(width: 7),
          Text(
            label,
            style: AppTypography.caption.copyWith(
              color: fgColor,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
