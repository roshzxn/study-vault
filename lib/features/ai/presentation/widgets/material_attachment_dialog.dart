import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/features/ai/presentation/providers/chat_provider.dart';
import 'package:study_vault/features/vault/presentation/providers/vault_provider.dart';

/// Multi-select study material picker allowing the student to scope AI
/// to one or multiple uploaded documents, or search across their entire Vault.
class MaterialAttachmentDialog extends ConsumerStatefulWidget {
  const MaterialAttachmentDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.48),
      builder: (context) => const MaterialAttachmentDialog(),
    );
  }

  @override
  ConsumerState<MaterialAttachmentDialog> createState() =>
      _MaterialAttachmentDialogState();
}

class _MaterialAttachmentDialogState
    extends ConsumerState<MaterialAttachmentDialog> {
  final TextEditingController _searchController = TextEditingController();
  String _filterQuery = '';
  late Map<String, String> _pendingSelection;

  @override
  void initState() {
    super.initState();
    final chatState = ref.read(chatProvider);
    _pendingSelection = Map<String, String>.from(chatState.activeMaterialTitles);
    if (_pendingSelection.isEmpty &&
        chatState.activeMaterialId != null &&
        chatState.activeMaterialId!.isNotEmpty) {
      _pendingSelection[chatState.activeMaterialId!] =
          chatState.activeMaterialTitle ?? 'Selected Material';
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vaultState = ref.watch(vaultProvider);

    final allMaterials = vaultState.materials;
    final filtered = _filterQuery.isEmpty
        ? allMaterials
        : allMaterials.where((m) {
            final t = m.title.toLowerCase();
            final s = (m.subjectName ?? '').toLowerCase();
            return t.contains(_filterQuery.toLowerCase()) ||
                s.contains(_filterQuery.toLowerCase());
          }).toList();

    final isAllSelected = _pendingSelection.isEmpty;

    return Container(
      height: MediaQuery.of(context).size.height * 0.76,
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: AppColors.adaptiveBorder(context)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.adaptiveBorder(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.auto_stories_rounded,
                    color: AppColors.studyModeAccent,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select Material to Ask',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Select one or more documents to ground answers strictly',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.adaptiveTextSecondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _filterQuery = val.trim()),
                decoration: InputDecoration(
                  hintText: 'Search study materials...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _filterQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _filterQuery = '');
                          },
                        )
                      : null,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  filled: true,
                  fillColor: AppColors.adaptiveSurfaceSecondary(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: isAllSelected
                          ? AppColors.studyModeAccent
                          : AppColors.adaptiveBorder(context),
                      width: isAllSelected ? 1.5 : 1,
                    ),
                  ),
                  tileColor: isAllSelected
                      ? AppColors.studyModeSubtle
                      : AppColors.adaptiveSurfaceSecondary(context),
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.studyModeSubtle,
                    child: const Icon(
                      Icons.all_inclusive_rounded,
                      size: 18,
                      color: AppColors.studyModeAccent,
                    ),
                  ),
                  title: Text(
                    'Search All Materials',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isAllSelected ? AppColors.studyModeAccent : null,
                    ),
                  ),
                  subtitle: Text(
                    'Retrieve across your entire Study Vault library',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.adaptiveTextSecondary(context),
                    ),
                  ),
                  trailing: isAllSelected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.studyModeAccent,
                        )
                      : null,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref.read(chatProvider.notifier).clearMaterial();
                    Navigator.of(context).pop();
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.folder_open_rounded,
                            size: 40,
                            color: AppColors.adaptiveTextMuted(context),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _filterQuery.isEmpty
                                ? 'No study materials uploaded yet'
                                : 'No materials match "$_filterQuery"',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: AppColors.adaptiveTextSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        final isSelected =
                            _pendingSelection.containsKey(item.id);
                        final typeColor = item.type.color;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: Colors.transparent,
                            child: CheckboxListTile(
                              value: isSelected,
                              activeColor: AppColors.studyModeAccent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: isSelected
                                      ? AppColors.studyModeAccent
                                      : AppColors.adaptiveBorder(context),
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              tileColor: isSelected
                                  ? AppColors.studyModeSubtle
                                  : AppColors.adaptiveSurfaceElevated(context),
                              secondary: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: typeColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  item.type.icon,
                                  color: typeColor,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Row(
                                children: [
                                  if (item.subjectName != null &&
                                      item.subjectName!.isNotEmpty) ...[
                                    Flexible(
                                      child: Text(
                                        item.subjectName!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.adaptiveTextSecondary(
                                              context),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Text(
                                    item.type.label,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: typeColor,
                                    ),
                                  ),
                                ],
                              ),
                              onChanged: (checked) {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  if (checked == true) {
                                    _pendingSelection[item.id] = item.title;
                                  } else {
                                    _pendingSelection.remove(item.id);
                                  }
                                });
                              },
                            ),
                          ),
                        );
                      },
                    ),
            ),
            if (filtered.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    if (_pendingSelection.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          setState(() => _pendingSelection.clear());
                        },
                        child: const Text('Clear'),
                      ),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.studyModeAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                      ),
                      onPressed: () {
                        ref
                            .read(chatProvider.notifier)
                            .setSelectedMaterials(_pendingSelection);
                        Navigator.of(context).pop();
                      },
                      child: Text(
                        _pendingSelection.isEmpty
                            ? 'Use All Materials'
                            : 'Apply (${_pendingSelection.length})',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
