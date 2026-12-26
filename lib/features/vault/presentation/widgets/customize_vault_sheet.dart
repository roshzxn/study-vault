import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/design_system.dart';
import '../../domain/models/models.dart';
import '../../domain/models/vault_preferences.dart';
import '../providers/vault_preferences_provider.dart';
import '../providers/vault_provider.dart';

/// Flush Liquid Glass customization sheet for the Academic Vault library.
class CustomizeVaultSheet extends ConsumerWidget {
  const CustomizeVaultSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppBottomSheet.show<void>(
      context: context,
      title: 'Customize Vault',
      isScrollable: true,
      maxHeightFactor: 0.90,
      padding: const EdgeInsets.all(AppSpacing.md),
      trailing: Consumer(
        builder: (context, ref, _) => TextButton(
          onPressed: () {
            ref.read(vaultPreferencesProvider.notifier).resetAll();
            final vaultNotifier = ref.read(vaultProvider.notifier);
            vaultNotifier.setViewLayout(VaultViewLayout.list);
            vaultNotifier.setTab(VaultTab.all);
            vaultNotifier.setSort(MaterialSortOption.recentlyUpdated);
          },
          child: const Text('Reset'),
        ),
      ),
      child: const CustomizeVaultSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(vaultPreferencesProvider);
    final prefsNotifier = ref.read(vaultPreferencesProvider.notifier);
    final vaultNotifier = ref.read(vaultProvider.notifier);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'VIEW LAYOUT',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        AppSegmentedControl.fromLabels<VaultViewLayout>(
          groupValue: prefs.layout,
          labels: {
            for (final l in VaultViewLayout.values) l: l.label,
          },
          onValueChanged: (layout) {
            if (layout != null) {
              HapticFeedback.selectionClick();
              prefsNotifier.setLayout(layout);
              vaultNotifier.setGridMode(layout == VaultViewLayout.grid);
            }
          },
        ),
        if (prefs.layout == VaultViewLayout.grid) ...[
          const SizedBox(height: 12),
          Text(
            'GRID COLUMNS',
            style: AppTypography.sectionHeader.copyWith(color: textSecondary),
          ),
          const SizedBox(height: 8),
          AppSegmentedControl.fromLabels<int>(
            groupValue: prefs.gridColumns == 3 ? 3 : (prefs.gridColumns == 1 ? 1 : 2),
            labels: const {
              1: '1 Col',
              2: '2 Cols',
              3: '3 Cols',
            },
            onValueChanged: (cols) {
              if (cols != null) {
                HapticFeedback.selectionClick();
                prefsNotifier.setGridColumns(cols);
              }
            },
          ),
        ],
        const SizedBox(height: 20),

        Text(
          'DEFAULT TAB',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: VaultTab.values.map((tab) {
            return ChoiceChip(
              shape: const StadiumBorder(),
              label: Text(tab.label),
              selected: prefs.defaultTab == tab,
              onSelected: (_) {
                HapticFeedback.selectionClick();
                prefsNotifier.setDefaultTab(tab);
                vaultNotifier.setTab(tab);
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 20),

        Text(
          'DEFAULT SORT ORDER',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: MaterialSortOption.values.map((sort) {
            return ChoiceChip(
              shape: const StadiumBorder(),
              label: Text(sort.label),
              selected: prefs.defaultSort == sort,
              onSelected: (_) {
                HapticFeedback.selectionClick();
                prefsNotifier.setDefaultSort(sort);
                vaultNotifier.setSort(sort);
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 20),

        Text(
          'VISIBLE TABS',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: VaultTab.values
              .where((t) => t != VaultTab.all)
              .map((tab) {
            final shown = prefs.visibleTabs.contains(tab);
            return FilterChip(
              shape: const StadiumBorder(),
              label: Text(tab.label),
              selected: shown,
              onSelected: (_) {
                HapticFeedback.selectionClick();
                prefsNotifier.toggleTabVisibility(tab);
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 20),

        Text(
          'CARD DETAILS',
          style: AppTypography.sectionHeader.copyWith(color: textSecondary),
        ),
        const SizedBox(height: 8),
        AppCard.standard(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            children: [
              SwitchListTile.adaptive(
                dense: true,
                title: Text(
                  'Show Subject / Location',
                  style: AppTypography.body.copyWith(color: textPrimary),
                ),
                value: prefs.showSubjectMeta,
                onChanged: prefsNotifier.setShowSubjectMeta,
              ),
              SwitchListTile.adaptive(
                dense: true,
                title: Text(
                  'Show File Size',
                  style: AppTypography.body.copyWith(color: textPrimary),
                ),
                value: prefs.showFileSize,
                onChanged: prefsNotifier.setShowFileSize,
              ),
              SwitchListTile.adaptive(
                dense: true,
                title: Text(
                  'Show Updated Date',
                  style: AppTypography.body.copyWith(color: textPrimary),
                ),
                value: prefs.showModifiedDate,
                onChanged: prefsNotifier.setShowModifiedDate,
              ),
              SwitchListTile.adaptive(
                dense: true,
                title: Text(
                  'Show Labels / Tags',
                  style: AppTypography.body.copyWith(color: textPrimary),
                ),
                value: prefs.showTags,
                onChanged: prefsNotifier.setShowTags,
              ),
              SwitchListTile.adaptive(
                dense: true,
                title: Text(
                  'Show Filter & Sort Bar',
                  style: AppTypography.body.copyWith(color: textPrimary),
                ),
                value: prefs.showFilterChips,
                onChanged: prefsNotifier.setShowFilterChips,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppButton.primary(
          text: 'Done Customizing',
          onPressed: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
