import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/core/tutorials/tutorial_models.dart';
import 'package:study_vault/core/tutorials/tutorial_overlay_sheet.dart';
import 'package:study_vault/features/academic/domain/models/models.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/academic/presentation/widgets/semester_transition_dialog.dart';
import 'package:study_vault/features/academic/presentation/widgets/subject_edit_dialog.dart';
import 'package:study_vault/features/academic/presentation/widgets/personal_topic_edit_dialog.dart';

/// Primary Academic Workspace screen (/academic).
/// Displays active academic context, current/archived period switcher,
/// subject management with reordering, and personal learning topics.
class AcademicWorkspaceScreen extends ConsumerWidget {
  const AcademicWorkspaceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(academicWorkspaceProvider);
    final notifier = ref.read(academicWorkspaceProvider.notifier);
    final accent = PersonalizationScope.of(context).accent.adaptive(context);

    return AppGlassBackdrop(
      accentHint: accent,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        AppGlassIconButton(
                          icon: AppIcons.back,
                          size: 38,
                          iconSize: 18,
                          tooltip: 'Back',
                          onPressed: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/academic/settings');
                            }
                          },
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Academic Workspace',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.title.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.adaptiveTextPrimary(context),
                            ),
                          ),
                        ),
                        AppGlassIconButton(
                          icon: Icons.history_edu_outlined,
                          size: 38,
                          iconSize: 19,
                          iconColor: AppColors.adaptiveTextSecondary(context),
                          tooltip: 'Academic History',
                          onPressed: () => context.push('/academic/history'),
                        ),
                        const SizedBox(width: 8),
                        AppGlassIconButton(
                          icon: Icons.settings_outlined,
                          size: 38,
                          iconSize: 19,
                          iconColor: AppColors.adaptiveTextSecondary(context),
                          tooltip: 'Academic Settings',
                          onPressed: () => context.push('/academic/settings'),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: state.isLoading
                        ? const Center(child: AppLoadingState(message: 'Loading academic workspace...'))
                        : RefreshIndicator(
                            onRefresh: () => notifier.init(),
                            color: accent,
                            child: SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: EdgeInsets.fromLTRB(
                                AppSpacing.lg,
                                AppSpacing.md,
                                AppSpacing.lg,
                                MediaQuery.paddingOf(context).bottom + AppSpacing.xxl,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                    // Error banner
                    if (state.errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.destructiveSubtle,
                          borderRadius: AppRadius.brMd,
                          border: Border.all(
                            color: AppColors.destructive.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline,
                                color: AppColors.destructiveLight, size: 20),
                            AppSpacing.h12,
                            Expanded(
                              child: Text(
                                state.errorMessage!,
                                style: AppTypography.bodySmall.copyWith(
                                  color: AppColors.destructiveLight,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.close,
                                  color: AppColors.adaptiveTextMuted(context), size: 16),
                              onPressed: () => notifier.clearError(),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // 1. Workspace Switcher (if multiple workspaces exist)
                    const TutorialInlineBanner(
                      tourId: TutorialId.nextSemester,
                      promptLabel: 'Guide: Starting the next semester safely',
                    ),
                    if (state.workspaces.length > 1) ...[
                      _buildWorkspaceSwitcher(context, ref, state),
                      AppSpacing.v16,
                    ],

                    // 2. Main Context Card
                    if (state.isPersonalLearning)
                      _buildPersonalLearningHeader(context, ref, state)
                    else
                      _buildAcademicPeriodHeader(context, ref, state),

                    AppSpacing.v20,

                    // 3. Archive Notice Banner (if viewing previous period)
                    if (!state.isPersonalLearning && !state.isViewingCurrentPeriod) ...[
                      _buildArchiveBanner(context, ref, state),
                      AppSpacing.v20,
                    ],

                    // 4. Subjects / Topics Header & Action Bar
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isNarrow = constraints.maxWidth < 420;
                        final titleWidget = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.isPersonalLearning ? 'Topics & Skills' : 'Subjects',
                              style: AppTypography.title,
                            ),
                            Text(
                              state.isPersonalLearning
                                  ? '${state.personalTopics.length} topics tracked'
                                  : '${state.subjects.length} subjects in ${state.selectedPeriod?.name ?? "semester"}',
                              style: AppTypography.caption.copyWith(
                                color: AppColors.adaptiveTextMuted(context),
                              ),
                            ),
                          ],
                        );

                        final actionsWidget = Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (!state.isPersonalLearning)
                              AppSecondaryButton(
                                text: 'Start Next',
                                icon: const Icon(Icons.arrow_forward, size: 14),
                                size: AppButtonSize.sm,
                                onPressed: () => _handleStartNextSemester(context, ref, state),
                              ),
                            AppButton.primary(
                              text: state.isPersonalLearning ? 'Add Topic' : 'Add Subject',
                              icon: const Icon(Icons.add, size: 14),
                              size: AppButtonSize.sm,
                              onPressed: () {
                                if (state.isPersonalLearning) {
                                  PersonalTopicEditDialog.show(context: context);
                                } else {
                                  SubjectEditDialog.show(context: context);
                                }
                              },
                            ),
                          ],
                        );

                        if (isNarrow) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              titleWidget,
                              const SizedBox(height: 10),
                              actionsWidget,
                            ],
                          );
                        }

                        return Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(child: titleWidget),
                            actionsWidget,
                          ],
                        );
                      },
                    ),

                    AppSpacing.v16,

                    // 5. Subjects / Topics List
                    if (state.isPersonalLearning)
                      _buildPersonalTopicsList(context, ref, state)
                    else
                      _buildSubjectsList(context, ref, state),

                    AppSpacing.v32,

                    // 6. Navigation Footer Actions
                    _buildFooterNavigation(context, state),

                    AppSpacing.v24,
                                ],
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: AppStatusBarScrim(),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // WIDGET HELPERS
  // ===========================================================================

  Widget _buildWorkspaceSwitcher(
    BuildContext context,
    WidgetRef ref,
    AcademicWorkspaceState state,
  ) {
    final accent = PersonalizationScope.of(context).accent.adaptive(context);
    return AppCard.standard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Icon(
                  state.isCollege
                      ? Icons.school_outlined
                      : (state.isSchool
                          ? Icons.auto_stories_outlined
                          : Icons.lightbulb_outline_rounded),
                  size: 18,
                  color: accent,
                ),
                AppSpacing.h8,
                Text('Workspace:', style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(context))),
                AppSpacing.h8,
                Expanded(
                  child: Text(
                    state.activeWorkspace?.name ?? 'Workspace',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Switch Workspace',
            color: AppColors.adaptiveSurfaceElevated(context),
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.brMd,
              side: BorderSide(
                color: AppColors.adaptiveBorder(context),
                width: AppBorders.subtleWidth,
              ),
            ),
            icon: Icon(Icons.unfold_more, size: 18, color: AppColors.adaptiveTextSecondary(context)),
            onSelected: (wsId) {
              ref.read(academicWorkspaceProvider.notifier).selectWorkspace(wsId);
            },
            itemBuilder: (ctx) => state.workspaces.map((ws) {
              final isSelected = ws.id == state.activeWorkspace?.id;
              return PopupMenuItem<String>(
                value: ws.id,
                child: Row(
                  children: [
                    Icon(
                      ws.purpose.id == 'college'
                          ? Icons.school_outlined
                          : (ws.purpose.id == 'school'
                              ? Icons.auto_stories_outlined
                              : Icons.lightbulb_outline_rounded),
                      size: 16,
                      color: isSelected ? accent : AppColors.adaptiveTextMuted(ctx),
                    ),
                    AppSpacing.h8,
                    Expanded(
                      child: Text(
                        ws.name,
                        style: AppTypography.bodySmall.copyWith(
                          color: isSelected ? accent : AppColors.adaptiveTextPrimary(ctx),
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ),
                    if (isSelected)
                      Icon(Icons.check, size: 16, color: accent),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildAcademicPeriodHeader(
    BuildContext context,
    WidgetRef ref,
    AcademicWorkspaceState state,
  ) {
    final isCurrent = state.isViewingCurrentPeriod;
    final periodName = state.selectedPeriod?.name ?? 'Semester 1';
    final yearName = state.academicYears.isNotEmpty
        ? state.academicYears.first.yearName
        : '2026–27';
    final accent = PersonalizationScope.of(context).accent.adaptive(context);

    return AppCard.standard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Institution & Degree
          if (state.institutionName.isNotEmpty) ...[
            Text(
              state.institutionName,
              style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(context)),
            ),
            AppSpacing.v4,
          ],
          Text(
            state.degreeOrClassTitle,
            style: AppTypography.headline.copyWith(fontSize: 22),
          ),
          AppSpacing.v12,

          // Period Switcher Bar
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Period Dropdown Selector
              AppGlassSurface(
                pill: true,
                variant: AppGlassVariant.subtle,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                onTap: () => _showPeriodSelectorMenu(context, ref, state),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      periodName,
                      style: AppTypography.bodySmall.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.adaptiveTextPrimary(context),
                      ),
                    ),
                    AppSpacing.h4,
                    Icon(Icons.arrow_drop_down, size: 18, color: AppColors.adaptiveTextSecondary(context)),
                  ],
                ),
              ),

              // Status Badge (Current vs Previous / Archive)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isCurrent
                      ? accent.withValues(alpha: 0.14)
                      : AppColors.adaptiveSurfaceSecondary(context),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isCurrent
                        ? accent.withValues(alpha: 0.35)
                        : AppColors.adaptiveBorder(context),
                    width: AppBorders.subtleWidth,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isCurrent ? Icons.fiber_manual_record : Icons.archive_outlined,
                      size: 10,
                      color: isCurrent ? accent : AppColors.adaptiveTextMuted(context),
                    ),
                    AppSpacing.h4,
                    Text(
                      isCurrent ? 'CURRENT' : 'PREVIOUS / ARCHIVE',
                      style: AppTypography.caption.copyWith(
                        fontSize: 10,
                        color: isCurrent ? accent : AppColors.adaptiveTextMuted(context),
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              // Academic Year
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  yearName,
                  style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(context)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalLearningHeader(
    BuildContext context,
    WidgetRef ref,
    AcademicWorkspaceState state,
  ) {
    final accent = PersonalizationScope.of(context).accent.adaptive(context);
    return AppCard.standard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: AppRadius.brMd,
                  border: Border.all(
                    color: accent.withValues(alpha: 0.28),
                    width: AppBorders.subtleWidth,
                  ),
                ),
                child: Icon(Icons.lightbulb_outline_rounded, size: 18, color: accent),
              ),
              AppSpacing.h12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Personal Learning', style: AppTypography.title),
                    Text(
                      'Independent study, courses, and programming roadmaps',
                      style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildArchiveBanner(
    BuildContext context,
    WidgetRef ref,
    AcademicWorkspaceState state,
  ) {
    final currentPeriod = state.currentPeriod;
    return AppCard.subtle(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          const Icon(Icons.history_outlined, size: 20, color: AppColors.info),
          AppSpacing.h12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Viewing Archived ${state.selectedPeriod?.name ?? "Semester"}',
                  style: AppTypography.label.copyWith(color: AppColors.adaptiveTextPrimary(context)),
                ),
                Text(
                  'This semester is preserved in your academic history. Contents are historical.',
                  style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextSecondary(context)),
                ),
              ],
            ),
          ),
          if (currentPeriod != null) ...[
            AppSpacing.h8,
            AppButton.tertiary(
              text: 'Return to ${currentPeriod.name}',
              size: AppButtonSize.sm,
              onPressed: () {
                ref.read(academicWorkspaceProvider.notifier).selectPeriod(currentPeriod.id);
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSubjectsList(
    BuildContext context,
    WidgetRef ref,
    AcademicWorkspaceState state,
  ) {
    if (state.subjects.isEmpty) {
      return AppEmptyState(
        icon: Icons.book_outlined,
        title: 'No subjects yet',
        description:
            'Add subjects to build your ${state.selectedPeriod?.name ?? "academic"} workspace.',
        actionText: 'Add Subject',
        onAction: () => SubjectEditDialog.show(context: context),
      );
    }

    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: state.subjects.length,
      onReorderItem: (oldIndex, newIndex) {
        ref.read(academicWorkspaceProvider.notifier).reorderSubjects(oldIndex, newIndex);
      },
      itemBuilder: (ctx, index) {
        final subject = state.subjects[index];
        return Padding(
          key: ValueKey('academic_subject_${subject.id}'),
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: AppCard.standard(
            padding: EdgeInsets.zero,
            borderRadius: AppRadius.brMd,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 2),
              onTap: () => context.push('/subject/${subject.id}'),
              leading: const AppFileTypeIcon(type: AppFileType.folder, size: 32),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      subject.name,
                      style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (subject.code != null && subject.code!.isNotEmpty) ...[
                    AppSpacing.h8,
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.adaptiveSurfaceSecondary(ctx),
                        borderRadius: AppRadius.brSm,
                        border: Border.all(
                          color: AppColors.adaptiveBorder(ctx),
                          width: AppBorders.subtleWidth,
                        ),
                      ),
                      child: Text(
                        subject.code!,
                        style: AppTypography.caption.copyWith(
                          color: AppColors.adaptiveTextMuted(ctx),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              subtitle: subject.description != null && subject.description!.isNotEmpty
                  ? Text(
                      subject.description!,
                      style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(ctx)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  : null,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.edit_outlined, size: 18, color: AppColors.adaptiveTextMuted(ctx)),
                    tooltip: 'Rename Subject',
                    onPressed: () {
                      SubjectEditDialog.show(context: context, existingSubject: subject);
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline, size: 18, color: AppColors.adaptiveTextMuted(ctx)),
                    tooltip: 'Archive Subject',
                    onPressed: () => _confirmRemoveSubject(context, ref, subject),
                  ),
                  ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(Icons.drag_indicator, size: 20, color: AppColors.adaptiveTextMuted(ctx)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPersonalTopicsList(
    BuildContext context,
    WidgetRef ref,
    AcademicWorkspaceState state,
  ) {
    if (state.personalTopics.isEmpty) {
      return AppEmptyState(
        icon: Icons.lightbulb_outline_rounded,
        title: 'No topics added yet',
        description: 'Add topics and skills you are learning independently.',
        actionText: 'Add Topic',
        onAction: () => PersonalTopicEditDialog.show(context: context),
      );
    }

    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: state.personalTopics.length,
      onReorderItem: (oldIndex, newIndex) {
        ref.read(academicWorkspaceProvider.notifier).reorderPersonalTopics(oldIndex, newIndex);
      },
      itemBuilder: (ctx, index) {
        final topic = state.personalTopics[index];
        final accent = PersonalizationScope.of(ctx).accent.adaptive(ctx);
        return Padding(
          key: ValueKey('personal_topic_${topic.id}'),
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: AppCard.standard(
            padding: EdgeInsets.zero,
            borderRadius: AppRadius.brMd,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 2),
              onTap: () => context.push('/subject/${topic.id}'),
              leading: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: AppRadius.brSm,
                ),
                child: Icon(Icons.tag, size: 16, color: accent),
              ),
              title: Text(
                topic.name,
                style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600),
              ),
              subtitle: topic.description != null && topic.description!.isNotEmpty
                  ? Text(
                      topic.description!,
                      style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(ctx)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  : null,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.edit_outlined, size: 18, color: AppColors.adaptiveTextMuted(ctx)),
                    tooltip: 'Rename Topic',
                    onPressed: () {
                      PersonalTopicEditDialog.show(context: context, existingTopic: topic);
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline, size: 18, color: AppColors.adaptiveTextMuted(ctx)),
                    tooltip: 'Remove Topic',
                    onPressed: () {
                      ref.read(academicWorkspaceProvider.notifier).removePersonalTopic(topic.id);
                    },
                  ),
                  ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(Icons.drag_indicator, size: 20, color: AppColors.adaptiveTextMuted(ctx)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFooterNavigation(BuildContext context, AcademicWorkspaceState state) {
    return AppCard.standard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.history_edu_outlined, size: 18, color: AppColors.adaptiveTextSecondary(context)),
              AppSpacing.h8,
              Expanded(child: Text('Academic History & Archive', style: AppTypography.label)),
              TextButton(
                onPressed: () => context.push('/academic/history'),
                child: const Text('View All'),
              ),
            ],
          ),
          AppSpacing.v8,
          Text(
            'Access previous semesters and past subject records without losing your learning history.',
            style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(context)),
          ),
          AppSpacing.v12,
          AppSecondaryButton(
            text: 'Manage Academic Profile & Settings',
            icon: const Icon(Icons.tune, size: 14),
            onPressed: () => context.push('/academic/settings'),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // INTERACTION FLOWS
  // ===========================================================================

  void _showPeriodSelectorMenu(
    BuildContext context,
    WidgetRef ref,
    AcademicWorkspaceState state,
  ) {
    final allPeriods = <AcademicPeriodEntity>[];
    for (final year in state.history) {
      for (final p in year.periods) {
        allPeriods.add(p.period);
      }
    }

    if (allPeriods.isEmpty) return;

    AppBottomSheet.show<void>(
      context: context,
      isScrollable: false,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Builder(
        builder: (ctx) {
          return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Select Academic Period', style: AppTypography.title),
                AppSpacing.v4,
                Text(
                  'Switch the active context to view current or archived semester subjects.',
                  style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(ctx)),
                ),
                AppSpacing.v16,
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: allPeriods.length,
                    itemBuilder: (c, i) {
                      final period = allPeriods[i];
                      final isSelected = period.id == state.selectedPeriod?.id;
                      final isCurrentPeriod = period.isCurrent;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.brMd,
                          border: Border.all(
                            color: isSelected ? AppColors.primaryLight : AppColors.adaptiveBorder(c),
                          ),
                        ),
                        child: Material(
                          color: isSelected
                              ? AppColors.primarySubtle
                              : AppColors.adaptiveSurfaceSecondary(c),
                          borderRadius: AppRadius.brMd,
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                          title: Text(
                            period.name,
                            style: AppTypography.bodySmall.copyWith(
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          subtitle: Text(
                            isCurrentPeriod ? 'Current Active Semester' : 'Archived Semester',
                            style: AppTypography.caption.copyWith(
                              color: isCurrentPeriod
                                  ? AppColors.primaryLight
                                  : AppColors.adaptiveTextMuted(c),
                            ),
                          ),
                          trailing: isCurrentPeriod
                              ? Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.primarySubtle,
                                    borderRadius: AppRadius.brSm,
                                  ),
                                  child: Text(
                                    'CURRENT',
                                    style: AppTypography.caption.copyWith(
                                      fontSize: 10,
                                      color: AppColors.primaryLight,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                )
                              : null,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            ref.read(academicWorkspaceProvider.notifier).selectPeriod(period.id);
                          },
                        ),
                      ),
                    );
                    },
                  ),
                ),
              ],
            );
      },
      ),
    );
  }

  void _handleStartNextSemester(
    BuildContext context,
    WidgetRef ref,
    AcademicWorkspaceState state,
  ) {
    final currentPeriod = state.currentPeriod;
    final currentName = currentPeriod?.name ?? 'Semester 1';

    // Guess next semester name
    String suggested = 'Semester 2';
    final match = RegExp(r'(\d+)').firstMatch(currentName);
    if (match != null) {
      final num = int.tryParse(match.group(1)!) ?? 1;
      suggested = currentName.replaceAll(match.group(1)!, '${num + 1}');
    }

    final previousSubjects = state.subjects.map((s) => s.name).toList();

    SemesterTransitionDialog.show(
      context: context,
      currentPeriodName: currentName,
      suggestedNextPeriodName: suggested,
      previousSubjectNames: previousSubjects,
    );
  }

  void _confirmRemoveSubject(
    BuildContext context,
    WidgetRef ref,
    AcademicSubjectEntity subject,
  ) {
    AppModal.show(
      context: context,
      title: 'Archive Subject?',
      message:
          'Archiving "${subject.name}" will remove it from the active semester view. Future attached notes and materials will remain safe in your vault.',
      confirmText: 'Archive',
      isDestructive: true,
      onConfirm: () {
        ref.read(academicWorkspaceProvider.notifier).removeSubject(subject.id);
        Navigator.of(context).pop();
      },
    );
  }
}
