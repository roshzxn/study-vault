import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import '../../domain/models/home_layout_config.dart';
import '../providers/home_customization_provider.dart';

/// Apple HIG modal bottom sheet allowing full Home Dashboard customization:
/// - Education / Mode Presets
/// - Header Style & Toggles
/// - Compact vs Detailed Density & Auto-hide Empty Cards
/// - Drag-to-reorder & Visibility Toggles for all 13 sections
/// - Toggle & Drag-Reorder Quick Actions + Pin Favorite Subjects
/// - Direct shortcut to the full Appearance Studio
class CustomizeHomeSheet extends ConsumerWidget {
  final bool showHeader;
  const CustomizeHomeSheet({super.key, this.showHeader = true});

  static Future<void> show(BuildContext context) {
    return AppBottomSheet.show<void>(
      context: context,
      title: 'Customize Home',
      isScrollable: true,
      maxHeightFactor: 0.92,
      padding: const EdgeInsets.all(AppSpacing.md),
      trailing: Consumer(
        builder: (context, ref, _) => TextButton(
          onPressed: () =>
              ref.read(homeCustomizationProvider.notifier).resetToDefault(),
          child: const Text('Reset'),
        ),
      ),
      child: const CustomizeHomeSheet(showHeader: false),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(homeCustomizationProvider);
    final notifier = ref.read(homeCustomizationProvider.notifier);
    final subjects =
        ref.watch(academicWorkspaceProvider.select((s) => s.subjects));
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeader) ...[
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Customize Home',
                      style: AppTypography.title.copyWith(
                        color: textPrimary,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      'Header style, section order, quick actions & appearance',
                      style:
                          AppTypography.caption.copyWith(color: textSecondary),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => notifier.resetToDefault(),
                child: const Text('Reset'),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],

        // Shortcut to Appearance Studio
        AppCard.interactive(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          onTap: () {
            final nav = Navigator.maybeOf(context);
            final router = GoRouter.maybeOf(context);
            if (router != null) {
              if (!showHeader && nav != null && nav.canPop()) {
                nav.pop();
              }
              router.push('/settings/appearance');
            }
          },
          child: Row(
            children: [
              const Icon(Icons.palette_outlined,
                  color: AppColors.primaryLight, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appearance Studio',
                      style: AppTypography.body.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Colors, moods, glass, text size, nav bar & + button',
                      style: AppTypography.caption.copyWith(
                        color: textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: textSecondary, size: 20),
            ],
          ),
        ),
        const SizedBox(height: 18),

        Text(
          'LAYOUT PRESETS',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            HomePreset.school,
            HomePreset.college,
            HomePreset.university,
            HomePreset.examCrunch,
            HomePreset.minimal,
          ].map((preset) {
            final selected = config.preset == preset;
            return ChoiceChip(
              shape: const StadiumBorder(),
              label: Text(preset.label),
              selected: selected,
              onSelected: (_) => notifier.applyPreset(preset),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),

        Text(
          'HEADER STYLE',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: AppSegmentedControl.fromLabels<HomeHeaderStyle>(
            groupValue: config.headerStyle,
            labels: {
              for (final s in HomeHeaderStyle.values) s: s.label,
            },
            onValueChanged: (s) {
              if (s != null) notifier.setHeaderStyle(s);
            },
          ),
        ),
        const SizedBox(height: 8),
        AppCard.standard(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            children: [
              SwitchListTile.adaptive(
                dense: true,
                title: Text(
                  'Show Greeting Line',
                  style: AppTypography.body.copyWith(color: textPrimary),
                ),
                value: config.showGreeting,
                onChanged: notifier.setShowGreeting,
              ),
              SwitchListTile.adaptive(
                dense: true,
                title: Text(
                  'Show Sync Status Dot',
                  style: AppTypography.body.copyWith(color: textPrimary),
                ),
                value: config.showSyncDot,
                onChanged: notifier.setShowSyncDot,
              ),
              SwitchListTile.adaptive(
                dense: true,
                title: Text(
                  'Workspace Pill Inside Search',
                  style: AppTypography.body.copyWith(color: textPrimary),
                ),
                value: config.showWorkspacePill,
                onChanged: notifier.setShowWorkspacePill,
              ),
              SwitchListTile.adaptive(
                dense: true,
                title: Text(
                  'Auto-hide Empty Cards',
                  style: AppTypography.body.copyWith(color: textPrimary),
                ),
                subtitle: Text(
                  'Hide classrooms, exams, or inbox when empty',
                  style: AppTypography.caption.copyWith(color: textSecondary),
                ),
                value: config.autoHideEmpty,
                onChanged: notifier.setAutoHideEmpty,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        Text(
          'CARD DENSITY',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: AppSegmentedControl.fromLabels<HomeCardDensity>(
            groupValue: config.density,
            labels: {
              for (final d in HomeCardDensity.values) d: d.label,
            },
            onValueChanged: (d) {
              if (d != null) notifier.setDensity(d);
            },
          ),
        ),
        const SizedBox(height: 20),

        Text(
          'SECTIONS (DRAG TO REORDER & TOGGLE)',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        AppCard.standard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: config.orderedWidgets.length,
            onReorderItem: notifier.reorderWidgets,
            itemBuilder: (context, index) {
              final widgetId = config.orderedWidgets[index];
              final visible = config.isVisible(widgetId);
              return ListTile(
                key: ValueKey('custom_widget_${widgetId.id}'),
                dense: true,
                leading: ReorderableDragStartListener(
                  index: index,
                  child: Icon(
                    Icons.drag_handle_rounded,
                    color: textSecondary,
                  ),
                ),
                title: Text(
                  widgetId.label,
                  style: AppTypography.body.copyWith(
                    color: visible ? textPrimary : textSecondary,
                    fontWeight: visible ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                trailing: Switch.adaptive(
                  value: visible,
                  onChanged: (_) => notifier.toggleWidgetVisibility(widgetId),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 20),

        Text(
          'PIN QUICK ACTIONS',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: QuickActionId.values.map((action) {
            final active = config.pinnedQuickActions.contains(action);
            return FilterChip(
              shape: const StadiumBorder(),
              label: Text(action.label),
              selected: active,
              onSelected: (_) => notifier.toggleQuickAction(action),
            );
          }).toList(),
        ),
        if (config.pinnedQuickActions.length > 1) ...[
          const SizedBox(height: 10),
          AppCard.standard(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: config.pinnedQuickActions.length,
              onReorderItem: notifier.reorderQuickActions,
              itemBuilder: (context, index) {
                final action = config.pinnedQuickActions[index];
                return ListTile(
                  key: ValueKey('custom_qa_${action.id}'),
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  leading: ReorderableDragStartListener(
                    index: index,
                    child: Icon(Icons.drag_handle_rounded,
                        size: 18, color: textSecondary),
                  ),
                  title: Text(
                    action.label,
                    style: AppTypography.caption.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              },
            ),
          ),
        ],

        if (subjects.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'PIN FAVORITE SUBJECTS',
            style: AppTypography.sectionHeader.copyWith(color: textSecondary),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: subjects.map((subject) {
              final pinned = config.pinnedSubjectIds.contains(subject.id);
              return FilterChip(
                shape: const StadiumBorder(),
                avatar: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: AppColors.colorForSubject(
                      hex: subject.colorHex,
                      name: subject.name,
                    ),
                    shape: BoxShape.circle,
                  ),
                ),
                label: Text(subject.name),
                selected: pinned,
                onSelected: (_) => notifier.togglePinnedSubject(subject.id),
              );
            }).toList(),
          ),
        ],

        const SizedBox(height: 24),
        AppButton.primary(
          text: 'Done Customizing',
          onPressed: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: 12),
      ],
    );

    if (!showHeader) return content;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: content,
    );
  }
}
