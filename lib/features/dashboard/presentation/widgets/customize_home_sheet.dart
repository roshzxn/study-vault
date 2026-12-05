import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import '../../domain/models/home_layout_config.dart';
import '../providers/home_customization_provider.dart';

/// Apple HIG modal bottom sheet allowing full Home Dashboard customization:
/// - Education / Mode Presets
/// - Compact vs Detailed Density
/// - Drag-to-reorder & Visibility Toggles per section
/// - Pin Quick Actions & Favorite Subjects
class CustomizeHomeSheet extends ConsumerWidget {
  const CustomizeHomeSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const CustomizeHomeSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(homeCustomizationProvider);
    final notifier = ref.read(homeCustomizationProvider.notifier);
    final subjects = ref.watch(academicWorkspaceProvider.select((s) => s.subjects));
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.86,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
              child: Column(
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.adaptiveBorder(context),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 12),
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
                              'Reorder sections, pin subjects & choose a layout mode',
                              style: AppTypography.caption.copyWith(color: textSecondary),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => notifier.resetToDefault(),
                        child: const Text('Reset'),
                      ),
                      IconButton(
                        tooltip: 'Done',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Divider(color: AppColors.adaptiveSeparator(context), height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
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
                        label: Text(preset.label),
                        selected: selected,
                        onSelected: (_) => notifier.applyPreset(preset),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  Text(
                    'CARD DENSITY',
                    style: AppTypography.sectionHeader.copyWith(color: textSecondary),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<HomeCardDensity>(
                    segments: HomeCardDensity.values
                        .map((d) => ButtonSegment(value: d, label: Text(d.label)))
                        .toList(),
                    selected: {config.density},
                    onSelectionChanged: (set) {
                      if (set.isNotEmpty) notifier.setDensity(set.first);
                    },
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
                        label: Text(action.label),
                        selected: active,
                        onSelected: (_) => notifier.toggleQuickAction(action),
                      );
                    }).toList(),
                  ),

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

                  const SizedBox(height: 28),
                  AppButton.primary(
                    text: 'Done Customizing',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
