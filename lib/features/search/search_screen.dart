import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'presentation/providers/search_provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/design/tokens/tokens.dart';
import '../../core/design/widgets/widgets.dart';
import '../academic/presentation/providers/academic_workspace_provider.dart';
import '../planner/presentation/providers/planner_providers.dart';
import '../tasks/presentation/providers/tasks_provider.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _searchController = TextEditingController();
  String _query = "";
  String _filterType = "All"; // All, PDFs, Notes, Folders, Favorites
  String? _filterSubjectId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _applySuggested(String text, {String? subjectId}) {
    _searchController.text = text;
    setState(() {
      _query = text.trim();
      if (subjectId != null) {
        _filterSubjectId = subjectId;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final searchAsync = ref.watch(searchProvider(_query));
    final realSubjects = ref.watch(academicWorkspaceProvider).subjects;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppTopBar(
        leading: Center(
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: AppGlassIconButton(
              icon: AppIcons.back,
              size: 36,
              iconSize: 18,
              tooltip: 'Back',
              onPressed: () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/home');
                }
              },
            ),
          ),
        ),
        titleWidget: Container(
          height: 46,
          decoration: BoxDecoration(
            color: AppColors.adaptiveSurfaceElevated(context),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.adaptiveBorder(context)),
          ),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: "Search notes, PDFs, topics, tags...",
              hintStyle: TextStyle(fontSize: 13, color: AppColors.adaptiveTextMuted(context)),
              prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.primary),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = "");
                      },
                    )
                  : null,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              filled: false,
            ),
            onChanged: (val) => setState(() => _query = val.trim()),
          ),
        ),
      ),
      body: Column(
        children: [
          // Filter Chips
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ...['All', 'PDFs', 'Notes', 'Folders', 'Favorites'].map((type) {
                    final isSel = _filterType == type;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: FilterChip(
                        selected: isSel,
                        label: Text(type),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                          color: isSel ? Colors.white : AppColors.adaptiveTextPrimary(context),
                        ),
                        backgroundColor: AppColors.adaptiveSurfaceElevated(context),
                        selectedColor: AppColors.primary,
                        side: BorderSide(color: isSel ? AppColors.primary : AppColors.adaptiveBorder(context)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        onSelected: (_) => setState(() => _filterType = type),
                      ),
                    );
                  }),
                  if (_filterSubjectId != null) ...[
                    Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: Chip(
                        label: Text(
                          realSubjects
                                  .where((s) => s.id == _filterSubjectId)
                                  .firstOrNull
                                  ?.name ??
                              'Subject Filtered',
                          style: const TextStyle(fontSize: 11, color: AppColors.primaryLight, fontWeight: FontWeight.bold),
                        ),
                        backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                        deleteIcon: const Icon(Icons.close, size: 14),
                        onDeleted: () => setState(() => _filterSubjectId = null),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Divider(height: 1, color: AppColors.adaptiveBorder(context)),

          // Search Results or Empty State
          Expanded(
            child: _query.isEmpty
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (realSubjects.isNotEmpty) ...[
                          Text(
                            "Filter by Subject",
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.adaptiveTextPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: realSubjects
                                .take(8)
                                .map((s) => _suggestChip(context, s.name, subjectId: s.id))
                                .toList(),
                          ),
                          const SizedBox(height: 32),
                        ],
                        Center(
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: AppColors.adaptiveSurfaceElevated(context),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.adaptiveBorder(context)),
                                ),
                                child: const Icon(Icons.saved_search_rounded, size: 48, color: AppColors.primaryLight),
                              ),
                              const SizedBox(height: 16),
                              Text("Instant Vault Search", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.adaptiveTextPrimary(context))),
                              const SizedBox(height: 6),
                              Text(
                                "Search across all your lecture notes, uploaded PDFs, and subject folders.",
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.adaptiveTextSecondary(context), fontSize: 13, height: 1.4),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                : searchAsync.when(
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (err, stack) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
                            const SizedBox(height: 16),
                            Text(
                              "Unable to complete search",
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.adaptiveTextPrimary(context)),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "Check your connection and try again.",
                              style: TextStyle(color: AppColors.adaptiveTextSecondary(context), fontSize: 13),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => ref.invalidate(searchProvider(_query)),
                              icon: const Icon(Icons.refresh, size: 18),
                              label: const Text("Retry"),
                            ),
                          ],
                        ),
                      ),
                    ),
                    data: (results) {
                      final filtered = results.where((item) {
                        if (_filterSubjectId != null && item['subject_id'] != _filterSubjectId) {
                          return false;
                        }
                        if (_filterType == 'All') return true;
                        if (_filterType == 'Favorites') {
                          return item['is_favorite'] == 1 || item['is_favorite'] == true;
                        }
                        final rawType = (item['type'] ?? item['file_type'] ?? '').toString().toLowerCase();
                        final String category;
                        if (rawType == 'document_chunk') {
                          category = 'PDFs';
                        } else if (rawType == 'note') {
                          category = 'Notes';
                        } else if (item.containsKey('original_file_name') || item.containsKey('storage_path') || rawType.isNotEmpty) {
                          category = 'PDFs';
                        } else if (item.containsKey('content')) {
                          category = 'Notes';
                        } else {
                          category = 'Folders';
                        }
                        return _filterType == category;
                      }).toList();

                      final lowerQ = _query.trim().toLowerCase();
                      final plannerMatches = <({String title, String subtitle, String kind, VoidCallback onTap})>[];
                      if (lowerQ.isNotEmpty) {
                        for (final t in ref.watch(tasksProvider).tasks) {
                          if (t.title.toLowerCase().contains(lowerQ) ||
                              (t.description?.toLowerCase().contains(lowerQ) ?? false)) {
                            plannerMatches.add((
                              title: t.title,
                              subtitle: '${t.taskType.label} • ${t.priority.label}',
                              kind: 'Task',
                              onTap: () => context.go('/tasks'),
                            ));
                          }
                        }
                        for (final c in ref.watch(timetableProvider).valueOrNull ?? const []) {
                          if (c.title.toLowerCase().contains(lowerQ) ||
                              (c.room?.toLowerCase().contains(lowerQ) ?? false) ||
                              (c.teacherName?.toLowerCase().contains(lowerQ) ?? false)) {
                            plannerMatches.add((
                              title: c.title,
                              subtitle: '${c.dayShortName} • ${c.timeRangeFormatted}',
                              kind: 'Class',
                              onTap: () => context.go('/planner?tab=0'),
                            ));
                          }
                        }
                        for (final ex in ref.watch(examsProvider).valueOrNull ?? const []) {
                          if (ex.title.toLowerCase().contains(lowerQ) ||
                              ex.subject.toLowerCase().contains(lowerQ)) {
                            plannerMatches.add((
                              title: ex.title,
                              subtitle: '${ex.subject} • ${ex.daysRemaining}d left',
                              kind: 'Exam',
                              onTap: () => context.push('/exam/plan', extra: ex),
                            ));
                          }
                        }
                        for (final ev in ref.watch(academicEventsProvider).valueOrNull ?? const []) {
                          if (ev.title.toLowerCase().contains(lowerQ)) {
                            plannerMatches.add((
                              title: ev.title,
                              subtitle: '${ev.eventType.label} • ${ev.startDate.day}/${ev.startDate.month}',
                              kind: 'Event',
                              onTap: () => context.go('/calendar'),
                            ));
                          }
                        }
                      }

                      if (filtered.isEmpty && plannerMatches.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.search_off_rounded, size: 56, color: AppColors.adaptiveTextMuted(context)),
                              const SizedBox(height: 16),
                              Text("No results for '$_query'", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.adaptiveTextPrimary(context))),
                              const SizedBox(height: 6),
                              Text("Try searching with broader terms or keywords", style: TextStyle(color: AppColors.adaptiveTextSecondary(context), fontSize: 13)),
                            ],
                          ),
                        );
                      }

                      final totalCount = plannerMatches.length + filtered.length;
                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xxl),
                        itemCount: totalCount,
                        separatorBuilder: (context, index) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          if (index < plannerMatches.length) {
                            final pm = plannerMatches[index];
                            return AppCard.interactive(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              onTap: pm.onTap,
                              child: Row(
                                children: [
                                  const Icon(Icons.event_note_rounded, color: AppColors.primaryLight, size: 20),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          pm.title,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.adaptiveTextPrimary(context),
                                          ),
                                        ),
                                        Text(
                                          pm.subtitle,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppColors.adaptiveTextSecondary(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  AppStatusPill(label: pm.kind, color: AppColors.primaryLight),
                                ],
                              ),
                            );
                          }
                          final item = filtered[index - plannerMatches.length];
                          final isChunk = item['type'] == 'document_chunk';
                          final rawType = (item['type'] ?? item['file_type'] ?? '').toString().toUpperCase();
                          final String type;
                          if (isChunk) {
                            type = 'Page ${item['page_number']} Match';
                          } else if (rawType == 'NOTE') {
                            type = 'Note';
                          } else if (rawType.isNotEmpty || item.containsKey('original_file_name') || item.containsKey('storage_path')) {
                            type = rawType.isNotEmpty ? rawType : 'PDF';
                          } else if (item.containsKey('content')) {
                            type = 'Note';
                          } else {
                            type = 'Folder';
                          }
                          final String name = item['title'] ?? item['name'] ?? 'Untitled';
                          
                          final IconData icon = isChunk
                              ? Icons.find_in_page_rounded
                              : (type == 'Note'
                                  ? Icons.note_alt_outlined
                                  : (type == 'Folder' ? Icons.folder_outlined : Icons.picture_as_pdf_outlined));
                          final Color color = isChunk
                              ? const Color(0xFF6366F1)
                              : (type == 'Note'
                                  ? AppColors.primary
                                  : (type == 'Folder' ? AppColors.amber : AppColors.cyan));

                          return Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.adaptiveBorder(context)),
                            ),
                            child: Material(
                              color: AppColors.adaptiveSurfaceElevated(context),
                              borderRadius: BorderRadius.circular(16),
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                onTap: () {
                                  if (isChunk) {
                                    final matId = item['material_id'] ?? item['id'];
                                    final pageNum = item['page_number'] ?? 1;
                                    final qParam = Uri.encodeComponent(item['query'] ?? _query);
                                    context.push('/files/$matId?page=$pageNum&query=$qParam');
                                  } else if (item.containsKey('original_file_name') || (item.containsKey('type') && item['type'] != null)) {
                                    context.push('/material/${item['id']}');
                                  } else if (type == 'Note') {
                                    context.push('/notes/${item['id']}');
                                  } else if (type == 'PDF') {
                                    context.push('/files/${item['id']}');
                                  } else if (type == 'Folder') {
                                    context.push('/folder/${item['id']}');
                                  }
                                },
                                leading: CircleAvatar(
                                  backgroundColor: color.withValues(alpha: 0.15),
                                  child: Icon(icon, color: color, size: 20),
                                ),
                                title: Text(name, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.adaptiveTextPrimary(context))),
                                subtitle: isChunk
                                    ? Text(
                                        'Page ${item['page_number']} • ${item['snippet']}',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: AppColors.adaptiveTextSecondary(context).withValues(alpha: 0.9), fontSize: 11, height: 1.3),
                                      )
                                    : Text(type, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
                                trailing: Icon(Icons.chevron_right, size: 18, color: AppColors.adaptiveTextMuted(context)),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _suggestChip(BuildContext context, String label, {String? subjectId}) {
    return ActionChip(
      backgroundColor: AppColors.adaptiveSurfaceElevated(context),
      side: BorderSide(color: AppColors.adaptiveBorder(context)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      label: Text(label, style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextPrimary(context))),
      onPressed: () => _applySuggested(label, subjectId: subjectId),
    );
  }
}

