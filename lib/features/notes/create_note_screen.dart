import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers/database_providers.dart';
import '../../features/dashboard/presentation/providers/dashboard_provider.dart';
import '../../features/vault/presentation/providers/vault_provider.dart';
import '../../features/vault/presentation/providers/subject_vault_provider.dart';
import '../../features/academic/presentation/providers/academic_workspace_provider.dart';
import '../folders/presentation/providers/folders_provider.dart';
import 'presentation/providers/notes_provider.dart';
import 'package:study_vault/core/design/design_system.dart';

class CreateNoteScreen extends ConsumerStatefulWidget {
  final String? initialFolderId;
  final String? initialSubjectId;
  final String? initialWorkspaceId;
  final String? initialPeriodId;

  const CreateNoteScreen({
    super.key,
    this.initialFolderId,
    this.initialSubjectId,
    this.initialWorkspaceId,
    this.initialPeriodId,
  });

  @override
  ConsumerState<CreateNoteScreen> createState() => _CreateNoteScreenState();
}

class _CreateNoteScreenState extends ConsumerState<CreateNoteScreen> with SingleTickerProviderStateMixin {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  late TabController _tabController;
  String? _selectedFolderId;
  String? _selectedSubjectId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedFolderId = widget.initialFolderId;
    _selectedSubjectId = widget.initialSubjectId;
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Widget _buildSubjectPickerStrip(BuildContext context) {
    final subjects = ref.watch(academicWorkspaceProvider.select((s) => s.subjects));
    if (subjects.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        height: 36,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: const Text('Quick Note'),
                selected: _selectedSubjectId == null,
                onSelected: (_) => setState(() => _selectedSubjectId = null),
              ),
            ),
            ...subjects.map(
              (s) => Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(s.name),
                  selected: _selectedSubjectId == s.id,
                  onSelected: (_) => setState(() => _selectedSubjectId = s.id),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveNote() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (title.isEmpty && content.isEmpty) {
      Navigator.pop(context);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final noteRepo = ref.read(noteRepositoryProvider);
      await noteRepo.createNote(
        title: title.isEmpty ? "Untitled Note" : title,
        content: content,
        folderId: _selectedFolderId,
        subjectId: _selectedSubjectId,
        workspaceId: widget.initialWorkspaceId,
        academicPeriodId: widget.initialPeriodId,
      );
      ref.invalidate(allNotesProvider);
      ref.invalidate(foldersProvider);
      ref.invalidate(vaultProvider);
      ref.invalidate(dashboardProvider);
      if (_selectedSubjectId != null) {
        ref.invalidate(subjectVaultProvider(_selectedSubjectId!));
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Note saved successfully to Study Vault!")),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error saving note: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final foldersAsync = ref.watch(foldersProvider);
    final isDark = AppColors.isDark(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final surfaceSecondary = AppColors.adaptiveSurfaceSecondary(context);
    final borderColor = AppColors.adaptiveBorder(context);
    final accentColor = isDark ? AppColors.primaryLight : AppColors.primary;

    final wordCount = _contentController.text.trim().isEmpty
        ? 0
        : _contentController.text.trim().split(RegExp(r'\s+')).length;

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppTopBar(
        title: 'Create Note',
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
                  context.go('/library');
                }
              },
            ),
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: accentColor,
          unselectedLabelColor: textSecondary,
          tabs: const [
            Tab(text: "Edit Note"),
            Tab(text: "Live Preview"),
          ],
        ),
        actions: [
          _isSaving
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0),
                  child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                )
              : Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: _saveNote,
                    child: const Text("Save"),
                  ),
                ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Edit Tab
          Column(
            children: [
              // Folder Selector & Stats
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: surfaceSecondary,
                  border: Border(bottom: BorderSide(color: borderColor)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.folder_outlined, size: 18, color: accentColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: foldersAsync.when(
                        data: (folders) => DropdownButtonHideUnderline(
                          child: DropdownButton<String?>(
                            isExpanded: true,
                            dropdownColor: AppColors.adaptiveSurface(context),
                            style: TextStyle(fontSize: 13, color: textPrimary),
                            value: _selectedFolderId,
                            hint: Text("Select Subject Folder", style: TextStyle(fontSize: 13, color: textSecondary)),
                            items: [
                              DropdownMenuItem<String?>(
                                value: null,
                                child: Text("General / No Folder", style: TextStyle(fontSize: 13, color: textPrimary)),
                              ),
                              ...folders.map((f) => DropdownMenuItem<String?>(
                                    value: f['id'] as String,
                                    child: Text(f['name'] ?? 'Folder', style: TextStyle(fontSize: 13, color: textPrimary)),
                                  )),
                            ],
                            onChanged: (val) => setState(() => _selectedFolderId = val),
                          ),
                        ),
                        loading: () => Text("Loading folders...", style: TextStyle(fontSize: 12, color: textSecondary)),
                        error: (e, _) => Text("General", style: TextStyle(fontSize: 12, color: textSecondary)),
                      ),
                    ),
                    Text(
                      '$wordCount words',
                      style: TextStyle(fontSize: 12, color: textMuted),
                    ),
                  ],
                ),
              ),

              // Title & Content
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Column(
                    children: [
                      _buildSubjectPickerStrip(context),
                      TextField(
                        controller: _titleController,
                        decoration: InputDecoration(
                          hintText: "Note Title...",
                          hintStyle: TextStyle(color: textMuted, fontSize: 20, fontWeight: FontWeight.bold),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                        ),
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: textPrimary),
                      ),
                      Divider(color: borderColor, height: 1),
                      Expanded(
                        child: TextField(
                          controller: _contentController,
                          maxLines: null,
                          expands: true,
                          textAlignVertical: TextAlignVertical.top,
                          decoration: InputDecoration(
                            hintText: "Write your study notes here with markdown...\n\n# Heading 1\n## Heading 2\n* Bullet point\n1. Numbered item\n`code block`",
                            hintStyle: TextStyle(color: textMuted, fontSize: 14, height: 1.6),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                          ),
                          style: TextStyle(fontSize: 15, height: 1.6, color: textPrimary),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Formatting Toolbar
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                  decoration: BoxDecoration(
                    color: surfaceSecondary,
                    border: Border(top: BorderSide(color: borderColor)),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _toolbarItem(Icons.title, () => _insertText('# ', ''), textPrimary),
                        _toolbarItem(Icons.text_fields, () => _insertText('## ', ''), textPrimary),
                        _toolbarItem(Icons.format_bold, () => _insertText('**', '**'), textPrimary),
                        _toolbarItem(Icons.format_italic, () => _insertText('*', '*'), textPrimary),
                        _toolbarItem(Icons.format_list_bulleted, () => _insertText('\n* ', ''), textPrimary),
                        _toolbarItem(Icons.format_list_numbered, () => _insertText('\n1. ', ''), textPrimary),
                        _toolbarItem(Icons.check_box_outlined, () => _insertText('\n- [ ] ', ''), textPrimary),
                        _toolbarItem(Icons.code, () => _insertText('`', '`'), textPrimary),
                        _toolbarItem(Icons.format_quote, () => _insertText('\n> ', ''), textPrimary),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Preview Tab
          Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _titleController.text.trim().isEmpty ? "Untitled Note" : _titleController.text.trim(),
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: textPrimary),
                  ),
                  const SizedBox(height: 12),
                  Divider(color: borderColor),
                  const SizedBox(height: 12),
                  _contentController.text.trim().isEmpty
                      ? Text("Start typing content in the Edit tab to preview formatted markdown here.", style: TextStyle(color: textMuted))
                      : MarkdownBody(
                          data: _contentController.text,
                          styleSheet: MarkdownStyleSheet(
                            p: TextStyle(color: textPrimary, fontSize: 15, height: 1.6),
                            h1: TextStyle(color: textPrimary, fontSize: 20, fontWeight: FontWeight.bold),
                            h2: TextStyle(color: accentColor, fontSize: 17, fontWeight: FontWeight.bold),
                            h3: const TextStyle(color: AppColors.cyan, fontSize: 15, fontWeight: FontWeight.bold),
                            code: TextStyle(
                              backgroundColor: AppColors.adaptiveSurfaceElevated(context),
                              color: isDark ? AppColors.cyan : AppColors.primaryDark,
                            ),
                            blockquote: TextStyle(color: textSecondary, fontStyle: FontStyle.italic),
                          ),
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  void _insertText(String prefix, String suffix) {
    final text = _contentController.text;
    final selection = _contentController.selection;
    if (selection.start >= 0) {
      final newText = text.replaceRange(selection.start, selection.end, '$prefix${selection.textInside(text)}$suffix');
      _contentController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: selection.start + prefix.length),
      );
    } else {
      _contentController.text = '$text$prefix$suffix';
    }
    setState(() {});
  }

  Widget _toolbarItem(IconData icon, VoidCallback onTap, Color iconColor) {
    return IconButton(
      icon: Icon(icon, color: iconColor, size: 20),
      onPressed: onTap,
    );
  }
}

