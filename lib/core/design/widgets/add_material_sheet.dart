import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/theme/app_personalization_provider.dart';
import 'package:study_vault/core/design/theme/glass_quality_provider.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/app_glass_surface.dart';
import 'package:study_vault/core/design/widgets/app_modal.dart';
import 'package:study_vault/core/services/material_upload_service.dart';
import 'package:study_vault/core/utils/permission_utils.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/calendar/presentation/widgets/calendar_event_editor_sheet.dart';
import 'package:study_vault/features/planner/presentation/widgets/timetable_entry_editor_sheet.dart';
import 'package:study_vault/features/tasks/presentation/widgets/task_editor_sheet.dart';
import 'package:study_vault/features/vault/presentation/providers/vault_provider.dart';
import 'package:study_vault/features/vault/presentation/widgets/create_folder_dialog.dart';
import 'package:study_vault/features/study/presentation/widgets/lecture_audio_recorder_modal.dart';

/// Active tab context passed to [AddMaterialSheet] so the top quick-row
/// highlights the most relevant creation action without reloading the tab.
enum AddSheetContext { general, planner, calendar, tasks }

/// Modal bottom sheet allowing students to create notes, folders, study quizzes,
/// flashcards, or import/scan materials from anywhere in the app.
class AddMaterialSheet extends ConsumerStatefulWidget {
  final String? subjectId;
  final String? folderId;
  final String? workspaceId;
  final String? academicPeriodId;
  final String? destinationLabel;
  final AddSheetContext routeContext;

  const AddMaterialSheet({
    super.key,
    this.subjectId,
    this.folderId,
    this.workspaceId,
    this.academicPeriodId,
    this.destinationLabel,
    this.routeContext = AddSheetContext.general,
  });

  /// Displays the modal bottom sheet above any nested navigation chrome.
  static Future<void> show(
    BuildContext context, {
    String? subjectId,
    String? folderId,
    String? workspaceId,
    String? academicPeriodId,
    String? destinationLabel,
    AddSheetContext routeContext = AddSheetContext.general,
  }) {
    final isDark = AppColors.isDark(context);
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: isDark ? 0.54 : 0.36),
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      useSafeArea: true,
      builder: (_) => AddMaterialSheet(
        subjectId: subjectId,
        folderId: folderId,
        workspaceId: workspaceId,
        academicPeriodId: academicPeriodId,
        destinationLabel: destinationLabel,
        routeContext: routeContext,
      ),
    );
  }

  @override
  ConsumerState<AddMaterialSheet> createState() => _AddMaterialSheetState();
}

class _AddMaterialSheetState extends ConsumerState<AddMaterialSheet>
    with SingleTickerProviderStateMixin {
  late String? _selectedSubjectId;
  late String? _selectedFolderId;
  bool _showImportSources = false;
  double _dragOffset = 0.0;
  bool _isDismissing = false;
  late final AnimationController _springController;
  Animation<double>? _springAnimation;
  final ScrollController _scrollController = ScrollController();

  static const double _dismissDistanceThreshold = 110.0;
  static const double _dismissVelocityThreshold = 650.0;

  @override
  void initState() {
    super.initState();
    _selectedSubjectId = widget.subjectId;
    _selectedFolderId = widget.folderId;
    _springController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        if (_springAnimation != null && mounted) {
          setState(() => _dragOffset = _springAnimation!.value);
        }
      });
  }

  @override
  void dispose() {
    _springController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleDragUpdate(double deltaY) {
    if (_isDismissing) return;
    _springController.stop();
    final next = (_dragOffset + deltaY).clamp(0.0, 600.0);
    if (next != _dragOffset) {
      setState(() => _dragOffset = next);
    }
  }

  void _handleDragEnd({double velocityY = 0.0}) {
    if (_isDismissing || _dragOffset <= 0) return;
    if (_dragOffset > _dismissDistanceThreshold ||
        velocityY > _dismissVelocityThreshold) {
      _isDismissing = true;
      Navigator.of(context).maybePop();
      return;
    }
    _springAnimation = Tween<double>(begin: _dragOffset, end: 0.0).animate(
      CurvedAnimation(parent: _springController, curve: Curves.easeOutCubic),
    );
    _springController
      ..reset()
      ..forward();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification is OverscrollNotification &&
        notification.metrics.axis == Axis.vertical &&
        notification.overscroll < 0 &&
        notification.metrics.pixels <= 0) {
      _handleDragUpdate(-notification.overscroll);
      return true;
    }
    if (notification is ScrollUpdateNotification &&
        notification.metrics.axis == Axis.vertical &&
        _dragOffset > 0 &&
        notification.dragDetails != null) {
      final dy = notification.dragDetails!.delta.dy;
      if (dy != 0) {
        _handleDragUpdate(dy);
        return true;
      }
    }
    if (notification is ScrollEndNotification && _dragOffset > 0) {
      final vy = notification.dragDetails?.velocity.pixelsPerSecond.dy ?? 0.0;
      _handleDragEnd(velocityY: vy);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final uploadService = ref.read(materialUploadServiceProvider);
    final academicState = ref.watch(academicWorkspaceProvider);
    final maxHeight = MediaQuery.of(context).size.height * 0.90;

    final currentSubject = _selectedSubjectId != null
        ? academicState.subjects.where((s) => s.id == _selectedSubjectId).firstOrNull
        : null;

    final destName = currentSubject?.name ?? widget.destinationLabel;
    final isDark = AppColors.isDark(context);
    final quality = GlassQualityScope.of(context);
    final sigma = quality == GlassQuality.solid
        ? 0.0
        : (quality == GlassQuality.frosted ? 15.0 : 30.0);
    final sheetBg = quality == GlassQuality.solid
        ? (isDark ? AppColors.surface : AppColors.lightSurface)
        : (isDark ? const Color(0xD8121622) : const Color(0xE8F8FAFF));
    final topBorderColor = quality == GlassQuality.solid
        ? AppColors.adaptiveBorder(context)
        : AppColors.adaptiveGlassRimTop(context);
    final handleColor = isDark
        ? Colors.white.withValues(alpha: 0.28)
        : Colors.black.withValues(alpha: 0.18);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final chipBg = AppColors.adaptiveGlassRegular(context);
    final accentPreset = PersonalizationScope.of(context).accent;
    final accentColor = accentPreset.adaptive(context);
    const radius = BorderRadius.vertical(top: Radius.circular(AppRadius.glassSheet));

    final sheetInner = Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: radius,
        border: Border(
          top: BorderSide(
            color: topBorderColor,
            width: 0.9,
          ),
        ),
        boxShadow: AppElevation.bottomSheet,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Pinned drag handle & header: instant swipe-down-to-exit
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: (details) =>
                  _handleDragUpdate(details.delta.dy),
              onVerticalDragEnd: (details) => _handleDragEnd(
                velocityY: details.velocity.pixelsPerSecond.dy,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Drag handle
                    Center(
                      child: Container(
                        width: 40,
                        height: 5,
                        decoration: BoxDecoration(
                          color: handleColor,
                          borderRadius: BorderRadius.circular(2.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Header
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Create in Study Vault',
                          style: AppTypography.title.copyWith(
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          destName != null
                              ? 'Target subject: $destName'
                              : 'Choose an action to capture, organize, or practice',
                          style: AppTypography.caption.copyWith(color: textSecondary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            Flexible(
              child: NotificationListener<ScrollNotification>(
                onNotification: _handleScrollNotification,
                child: SingleChildScrollView(
                  controller: _scrollController,
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.only(
                    top: AppSpacing.xs,
                    bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
                    left: AppSpacing.lg,
                    right: AppSpacing.lg,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [

                  // Destination Subjects Row
                  if (academicState.subjects.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'DESTINATION SUBJECT',
                      style: AppTypography.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        fontSize: 10,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: const Text('All / General'),
                              selected: _selectedSubjectId == null,
                              onSelected: (_) => setState(() => _selectedSubjectId = null),
                              selectedColor: accentPreset.primary.withValues(alpha: 0.2),
                              backgroundColor: chipBg,
                              labelStyle: AppTypography.caption.copyWith(
                                color: _selectedSubjectId == null ? accentColor : textSecondary,
                                fontWeight: _selectedSubjectId == null ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          ),
                          ...academicState.subjects.map((subject) {
                            final isSel = _selectedSubjectId == subject.id;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(subject.code?.isNotEmpty == true ? '${subject.code} - ${subject.name}' : subject.name),
                                selected: isSel,
                                onSelected: (_) => setState(() => _selectedSubjectId = subject.id),
                                selectedColor: accentPreset.primary.withValues(alpha: 0.2),
                                backgroundColor: chipBg,
                                labelStyle: AppTypography.caption.copyWith(
                                  color: isSel ? accentColor : textSecondary,
                                  fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: AppSpacing.md),

                  // 0. Quick Planner Actions — context-highlighted & launches extracted sheets directly
                  if (widget.routeContext != AddSheetContext.general) ...[
                    _buildContextQuickBanner(context),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: _buildCompactPlannerButton(
                          context: context,
                          icon: Icons.check_circle_outline_rounded,
                          color: AppColors.primaryLight,
                          label: 'New Task',
                          isHighlighted: widget.routeContext == AddSheetContext.tasks,
                          onTap: () {
                            final rootNav = Navigator.of(context, rootNavigator: true);
                            final parentCtx = rootNav.context;
                            Navigator.of(context).pop();
                            TaskEditorSheet.show(
                              parentCtx,
                              initialSubjectId: _selectedSubjectId,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: _buildCompactPlannerButton(
                          context: context,
                          icon: Icons.schedule_rounded,
                          color: AppColors.info,
                          label: 'Add Class',
                          isHighlighted: widget.routeContext == AddSheetContext.planner,
                          onTap: () {
                            final rootNav = Navigator.of(context, rootNavigator: true);
                            final parentCtx = rootNav.context;
                            Navigator.of(context).pop();
                            TimetableEntryEditorSheet.show(parentCtx);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Expanded(
                        child: _buildCompactPlannerButton(
                          context: context,
                          icon: Icons.timer_outlined,
                          color: AppColors.success,
                          label: 'Start Focus',
                          onTap: () {
                            Navigator.of(context).pop();
                            context.go('/planner?tab=3');
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: _buildCompactPlannerButton(
                          context: context,
                          icon: Icons.event_outlined,
                          color: AppColors.warning,
                          label: 'Exam / Event',
                          isHighlighted: widget.routeContext == AddSheetContext.calendar,
                          onTap: () {
                            final rootNav = Navigator.of(context, rootNavigator: true);
                            final parentCtx = rootNav.context;
                            Navigator.of(context).pop();
                            CalendarEventEditorSheet.show(parentCtx);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Divider(color: AppColors.adaptiveSeparator(context), height: 8),
                  const SizedBox(height: AppSpacing.xs),

                  // 1. New Note
                  _buildActionTile(
                    context: context,
                    icon: Icons.edit_note_rounded,
                    iconColor: AppColors.amber,
                    iconBg: AppColors.amber.withValues(alpha: 0.14),
                    title: 'New Note',
                    subtitle: 'Write Markdown notes, lecture summaries & formulas',
                    badge: 'Note',
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push('/notes/create', extra: {
                        'folderId': _selectedFolderId,
                        'subjectId': _selectedSubjectId,
                        'workspaceId': widget.workspaceId,
                        'academicPeriodId': widget.academicPeriodId,
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // 2. New Folder
                  _buildActionTile(
                    context: context,
                    icon: Icons.create_new_folder_rounded,
                    iconColor: const Color(0xFF38BDF8),
                    iconBg: const Color(0xFF38BDF8).withValues(alpha: 0.14),
                    title: 'New Folder',
                    subtitle: 'Organize materials into units, modules, or lab folders',
                    badge: 'Folder',
                    onTap: () async {
                      Navigator.of(context).pop();
                      final name = await CreateFolderDialog.show(context: context);
                      if (name != null && name.trim().isNotEmpty) {
                        await ref.read(vaultProvider.notifier).createFolder(
                              name.trim(),
                              parentId: _selectedFolderId,
                              subjectId: _selectedSubjectId,
                            );
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // 3. Import Material (expandable sub-sources preserving PDF, Office, Photos, Link, Audio)
                  _buildActionTile(
                    context: context,
                    icon: Icons.upload_file_rounded,
                    iconColor: accentColor,
                    iconBg: accentPreset.primary.withValues(alpha: 0.14),
                    title: 'Import Material',
                    subtitle: 'PDFs, Word/PowerPoint, gallery photos, links or audio',
                    badge: _showImportSources ? 'Hide' : 'Sources',
                    trailingIcon: _showImportSources
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    onTap: () => setState(() => _showImportSources = !_showImportSources),
                  ),

                  AnimatedSize(
                    duration: AppAnimations.normal,
                    curve: AppAnimations.defaultCurve,
                    child: !_showImportSources
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xs, left: 10),
                            child: Column(
                              children: [
                                _buildActionTile(
                                  context: context,
                                  icon: Icons.picture_as_pdf_rounded,
                                  iconColor: const Color(0xFFEF4444),
                                  iconBg: const Color(0xFFEF4444).withValues(alpha: 0.14),
                                  title: 'PDF Document',
                                  subtitle: 'Syllabus, chapters, papers & textbooks',
                                  badge: 'PDF',
                                  onTap: () async {
                                    Navigator.of(context).pop();
                                    await uploadService.pickAndUploadFiles(
                                      context: context,
                                      subjectId: _selectedSubjectId,
                                      folderId: _selectedFolderId,
                                      workspaceId: widget.workspaceId,
                                      academicPeriodId: widget.academicPeriodId,
                                      customAllowedExtensions: ['pdf'],
                                    );
                                  },
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _buildActionTile(
                                  context: context,
                                  icon: Icons.description_outlined,
                                  iconColor: accentColor,
                                  iconBg: accentPreset.primary.withValues(alpha: 0.14),
                                  title: 'Office Documents & Slides',
                                  subtitle: 'PowerPoint, Word docs, spreadsheets, Markdown',
                                  badge: 'DOC, PPT, TXT',
                                  onTap: () async {
                                    Navigator.of(context).pop();
                                    await uploadService.pickAndUploadFiles(
                                      context: context,
                                      subjectId: _selectedSubjectId,
                                      folderId: _selectedFolderId,
                                      workspaceId: widget.workspaceId,
                                      academicPeriodId: widget.academicPeriodId,
                                      customAllowedExtensions: [
                                        'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'txt', 'md', 'rtf', 'csv', 'epub',
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _buildActionTile(
                                  context: context,
                                  icon: Icons.photo_library_rounded,
                                  iconColor: AppColors.cyan,
                                  iconBg: AppColors.cyan.withValues(alpha: 0.14),
                                  title: 'Photos & Diagrams',
                                  subtitle: 'Board captures, assignment photos, diagrams',
                                  badge: 'Gallery',
                                  onTap: () async {
                                    Navigator.of(context).pop();
                                    await uploadService.pickFromGallery(
                                      context: context,
                                      subjectId: _selectedSubjectId,
                                      folderId: _selectedFolderId,
                                      workspaceId: widget.workspaceId,
                                      academicPeriodId: widget.academicPeriodId,
                                    );
                                  },
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _buildActionTile(
                                  context: context,
                                  icon: Icons.link_rounded,
                                  iconColor: const Color(0xFF8B5CF6),
                                  iconBg: const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                                  title: 'Web Link / URL',
                                  subtitle: 'Articles, study guides & online lectures',
                                  badge: 'URL',
                                  onTap: () {
                                    Navigator.of(context).pop();
                                    _showAddLinkDialog(context, uploadService);
                                  },
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _buildActionTile(
                                  context: context,
                                  icon: Icons.mic_rounded,
                                  iconColor: const Color(0xFFA855F7),
                                  iconBg: const Color(0xFFA855F7).withValues(alpha: 0.14),
                                  title: 'Record Lecture Audio',
                                  subtitle: 'Transcribe speech & create notes/cards',
                                  badge: 'Audio',
                                  onTap: () {
                                    Navigator.of(context).pop();
                                    LectureAudioRecorderModal.show(
                                      context,
                                      subjectId: _selectedSubjectId,
                                      subjectName: destName,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // 4. Scan Document
                  _buildActionTile(
                    context: context,
                    icon: Icons.document_scanner_rounded,
                    iconColor: AppColors.emerald,
                    iconBg: AppColors.emerald.withValues(alpha: 0.14),
                    title: 'Scan Document',
                    subtitle: 'Capture pages or handwritten notes via camera OCR',
                    badge: 'OCR',
                    onTap: () async {
                      Navigator.of(context).pop();
                      final hasCam = await PermissionUtils.requestCameraPermission(context: context);
                      if (hasCam && context.mounted) {
                        context.push('/scan');
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // 5. Create Quiz
                  _buildActionTile(
                    context: context,
                    icon: Icons.quiz_rounded,
                    iconColor: const Color(0xFFF59E0B),
                    iconBg: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                    title: 'Create Quiz',
                    subtitle: 'Generate multiple-choice practice questions from your files',
                    badge: 'Practice',
                    onTap: () => _openStudyGeneratorDialog(
                      context,
                      isQuiz: true,
                      defaultSubjectName: destName,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // 6. Create Flashcards
                  _buildActionTile(
                    context: context,
                    icon: Icons.style_rounded,
                    iconColor: const Color(0xFF8B5CF6),
                    iconBg: const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                    title: 'Create Flashcards',
                    subtitle: 'Build active-recall decks for spaced repetition',
                    badge: 'Learn',
                    onTap: () => _openStudyGeneratorDialog(
                      context,
                      isQuiz: false,
                      defaultSubjectName: destName,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ],
      ),
    ),
  );

    return Transform.translate(
      offset: Offset(0, _dragOffset),
      child: ClipRRect(
        borderRadius: radius,
        child: sigma > 0
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: sheetInner,
              )
            : sheetInner,
      ),
    );
  }

  Future<void> _openStudyGeneratorDialog(
    BuildContext context, {
    required bool isQuiz,
    String? defaultSubjectName,
  }) async {
    final materials = ref.read(vaultProvider).materials;
    final scopedMaterials = _selectedSubjectId == null
        ? materials
        : materials.where((m) => m.subjectId == _selectedSubjectId).toList();
    final initialMaterial = scopedMaterials.isNotEmpty
        ? scopedMaterials.first
        : (materials.isNotEmpty ? materials.first : null);
    String? chosenMaterialId = initialMaterial?.id;
    final topicCtrl = TextEditingController(
      text: initialMaterial?.title ?? defaultSubjectName ?? '',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AppModal(
          title: isQuiz ? 'Create Practice Quiz' : 'Create Flashcards',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: topicCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Topic or Chapter',
                  hintText: isQuiz
                      ? 'e.g. Operating Systems Deadlocks'
                      : 'e.g. Organic Chemistry Mechanisms',
                ),
              ),
              if (materials.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Source Material (Optional)',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.adaptiveTextSecondary(ctx),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String?>(
                  initialValue: chosenMaterialId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Scoped Materials', overflow: TextOverflow.ellipsis),
                    ),
                    ...materials.take(25).map(
                          (m) => DropdownMenuItem<String?>(
                            value: m.id,
                            child: Text(m.title, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                  ],
                  onChanged: (val) {
                    setDialogState(() {
                      chosenMaterialId = val;
                      if (val != null && topicCtrl.text.trim().isEmpty) {
                        topicCtrl.text = materials.firstWhere((m) => m.id == val).title;
                      }
                    });
                  },
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(isQuiz ? 'Start Quiz' : 'Generate Deck'),
            ),
          ],
        ),
      ),
    );

    final topicText = topicCtrl.text.trim().isNotEmpty
        ? topicCtrl.text.trim()
        : (defaultSubjectName ?? 'Study Review');
    topicCtrl.dispose();

    if (confirmed != true || !context.mounted) return;
    Navigator.of(context).pop();
    final routePrefix = isQuiz ? '/study/quiz' : '/study/flashcards';
    context.push(
      '$routePrefix/${Uri.encodeComponent(topicText)}',
      extra: {
        'materialId': ?chosenMaterialId,
        'subjectId': ?_selectedSubjectId,
      },
    );
  }

  void _showAddLinkDialog(BuildContext context, MaterialUploadService uploadService) {
    final urlCtrl = TextEditingController();
    final titleCtrl = TextEditingController();

    AppModal.show<void>(
      context: context,
      title: 'Add Web Link',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: urlCtrl,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'URL (https://...)',
              hintText: 'https://example.com/study-notes',
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: titleCtrl,
            decoration: const InputDecoration(
              labelText: 'Title (Optional)',
              hintText: 'e.g. Unit 2 Reference Article',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () async {
            final url = urlCtrl.text.trim();
            if (url.isEmpty) return;
            Navigator.pop(context);
            await uploadService.addLinkMaterial(
              context: context,
              url: url,
              title: titleCtrl.text.trim().isNotEmpty ? titleCtrl.text.trim() : url,
              subjectId: _selectedSubjectId,
              folderId: _selectedFolderId,
              workspaceId: widget.workspaceId,
              academicPeriodId: widget.academicPeriodId,
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: const Text('Save Link'),
        ),
      ],
    ).whenComplete(() {
      urlCtrl.dispose();
      titleCtrl.dispose();
    });
  }

  Widget _buildActionTile({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required String badge,
    required VoidCallback onTap,
    IconData trailingIcon = Icons.chevron_right_rounded,
  }) {
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final isDark = AppColors.isDark(context);

    return AppGlassSurface(
      borderRadius: BorderRadius.circular(18),
      squircle: true,
      variant: AppGlassVariant.regular,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: iconColor.withValues(alpha: isDark ? 0.35 : 0.25),
                width: 0.75,
              ),
            ),
            child: Icon(icon, color: iconColor, size: 23),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Text(
                      title,
                      style: AppTypography.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : Colors.black.withValues(alpha: 0.08),
                          width: 0.6,
                        ),
                      ),
                      child: Text(
                        badge,
                        style: AppTypography.caption.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.caption.copyWith(color: textSecondary),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Icon(trailingIcon, color: textMuted, size: 20),
        ],
      ),
    );
  }

  Widget _buildContextQuickBanner(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final (String label, IconData icon, Color color, VoidCallback action) =
        switch (widget.routeContext) {
      AddSheetContext.planner => (
          'Quickly add a Timetable Class',
          Icons.schedule_rounded,
          AppColors.info,
          () {
            final parentCtx = Navigator.of(context, rootNavigator: true).context;
            Navigator.of(context).pop();
            TimetableEntryEditorSheet.show(parentCtx);
          },
        ),
      AddSheetContext.calendar => (
          'Quickly add a Calendar Event',
          Icons.event_rounded,
          AppColors.warning,
          () {
            final parentCtx = Navigator.of(context, rootNavigator: true).context;
            Navigator.of(context).pop();
            CalendarEventEditorSheet.show(parentCtx);
          },
        ),
      AddSheetContext.tasks => (
          'Quickly add a Task or Assignment',
          Icons.check_circle_rounded,
          AppColors.success,
          () {
            final parentCtx = Navigator.of(context, rootNavigator: true).context;
            Navigator.of(context).pop();
            TaskEditorSheet.show(parentCtx, initialSubjectId: _selectedSubjectId);
          },
        ),
      AddSheetContext.general => (
          '',
          Icons.add_rounded,
          AppColors.primaryLight,
          () {},
        ),
    };

    return AppGlassSurface(
      borderRadius: BorderRadius.circular(16),
      variant: AppGlassVariant.elevated,
      tintColor: color.withValues(alpha: isDark ? 0.18 : 0.12),
      borderColorOverride: color.withValues(alpha: isDark ? 0.48 : 0.36),
      borderWidth: 1.0,
      onTap: action,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.adaptiveTextPrimary(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Icon(Icons.arrow_forward_ios_rounded, size: 13, color: color),
        ],
      ),
    );
  }

  Widget _buildCompactPlannerButton({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
    bool isHighlighted = false,
  }) {
    final isDark = AppColors.isDark(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    return AppGlassSurface(
      borderRadius: BorderRadius.circular(14),
      variant: isHighlighted ? AppGlassVariant.elevated : AppGlassVariant.regular,
      tintColor: isHighlighted
          ? color.withValues(alpha: isDark ? 0.22 : 0.14)
          : null,
      borderColorOverride: isHighlighted
          ? color.withValues(alpha: isDark ? 0.52 : 0.40)
          : null,
      borderWidth: isHighlighted ? 1.1 : 0.8,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(
                color: textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
