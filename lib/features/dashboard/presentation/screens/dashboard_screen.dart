import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/add_material_sheet.dart';
import 'package:study_vault/core/design/widgets/app_loading_state.dart';
import 'package:study_vault/core/design/widgets/app_status_bar_scrim.dart';
import 'package:study_vault/core/tutorials/tutorial_models.dart';
import 'package:study_vault/core/tutorials/tutorial_overlay_sheet.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/academic/presentation/widgets/personal_topic_edit_dialog.dart';
import 'package:study_vault/features/academic/presentation/widgets/subject_edit_dialog.dart';
import 'package:study_vault/features/dashboard/domain/models/home_layout_config.dart';
import 'package:study_vault/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:study_vault/features/dashboard/presentation/providers/home_customization_provider.dart';
import 'package:study_vault/features/gamification/presentation/providers/gamification_provider.dart';
import 'package:study_vault/features/planner/domain/models/timetable_entry.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
import 'package:study_vault/features/planner/presentation/providers/timetable_schedule_provider.dart';
import 'package:study_vault/features/tasks/presentation/providers/tasks_provider.dart';
import 'package:study_vault/features/vault/presentation/providers/vault_provider.dart';
import '../widgets/ai_insights_card.dart';
import '../widgets/customize_home_sheet.dart';
import '../widgets/daily_due_cards_section.dart';
import '../widgets/dashboard_academic_header.dart';
import '../widgets/dashboard_classrooms_card.dart';
import '../widgets/dashboard_quick_actions.dart';
import '../widgets/dashboard_search_bar.dart';
import '../widgets/focus_goal_card.dart';
import '../widgets/historical_period_banner.dart';
import '../widgets/inbox_preview_section.dart';
import '../widgets/overview_bento_card.dart';
import '../widgets/pinned_subjects_section.dart';
import '../widgets/recent_conversations_section.dart';
import '../widgets/recent_materials_section.dart';
import '../widgets/today_tasks_card.dart';
import '../widgets/up_next_class_card.dart';
import '../widgets/upcoming_exams_strip.dart';

/// Ultra-clean Apple HIG Student Academic Planner Dashboard.
/// Customizable modular Bento layout with 2-row header, status-bar scrim,
/// 13 reorderable sections, presets, and auto-hide empty cards.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Future<void> _handleAddSubject(
    BuildContext context,
    WidgetRef ref,
    bool isPersonal,
  ) async {
    final added = isPersonal
        ? await PersonalTopicEditDialog.show(context: context)
        : await SubjectEditDialog.show(context: context);
    if (added == true) {
      await ref.read(dashboardProvider.notifier).refresh();
    }
  }

  Future<void> _refreshAll(WidgetRef ref) async {
    await Future.wait([
      ref.read(dashboardProvider.notifier).refresh(),
      ref.read(vaultProvider.notifier).loadData(),
      ref.read(tasksProvider.notifier).loadTasks(),
      ref.read(timetableProvider.notifier).refresh(),
      ref.read(examsProvider.notifier).refresh(),
      ref.read(academicEventsProvider.notifier).refresh(),
      ref.read(studySessionsProvider.notifier).refresh(),
      ref.read(attendanceProvider.notifier).refresh(),
      ref.read(gamificationProvider.notifier).refreshFromDb(),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(dashboardProvider);
    final notifier = ref.read(dashboardProvider.notifier);
    final config = ref.watch(homeCustomizationProvider);

    final hasMultipleWorkspaces = state.workspaces.length > 1;
    final hasPeriods = !state.isPersonalLearning && state.history.isNotEmpty;
    final showInlineContextPill = config.showWorkspacePill &&
        config.headerStyle != HomeHeaderStyle.classic &&
        (hasMultipleWorkspaces || hasPeriods);
    final inlineContextLabel = hasPeriods
        ? state.selectedPeriodName
        : (hasMultipleWorkspaces ? state.activeWorkspace?.name : null);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: () => _refreshAll(ref),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverSafeArea(
                  bottom: false,
                  sliver: SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppDimensions.bottomNavClearance(context),
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: AppDimensions.contentMaxWidth,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              DashboardAcademicHeader(
                                state: state,
                                onWorkspaceSelected: notifier.selectWorkspace,
                                onPeriodSelected: notifier.selectPeriod,
                              ),
                              const SizedBox(height: 12),

                              if (state.isViewingHistoricalPeriod) ...[
                                HistoricalPeriodBanner(
                                  periodName: state.selectedPeriodName,
                                  currentPeriodName: state.currentPeriodName,
                                  onSwitchToCurrent: () => notifier.selectPeriod(
                                    state.currentPeriod?.id ?? '',
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],

                              DashboardSearchBar(
                                contextLabel:
                                    showInlineContextPill ? inlineContextLabel : null,
                                isHistorical: state.isViewingHistoricalPeriod,
                                onContextTap: showInlineContextPill
                                    ? () => showWorkspaceAndPeriodSheet(
                                          context: context,
                                          state: state,
                                          onWorkspaceSelected:
                                              notifier.selectWorkspace,
                                          onPeriodSelected: notifier.selectPeriod,
                                        )
                                    : null,
                              ),
                              const SizedBox(height: AppSpacing.md),

                              const TutorialInlineBanner(
                                tourId: TutorialId.home,
                                promptLabel: 'Welcome! Quick guide to Home & Semesters',
                              ),

                              if (state.isLoading && state.subjects.isEmpty) ...[
                                const AppLoadingState(
                                  message: 'Loading your academic planner...',
                                ),
                              ] else ...[
                                _buildCustomizableFeed(
                                  context,
                                  ref,
                                  state,
                                  config,
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                Center(
                                  child: TextButton.icon(
                                    onPressed: () =>
                                        CustomizeHomeSheet.show(context),
                                    icon: const Icon(Icons.tune_rounded, size: 17),
                                    label: const Text('Customize Home Layout'),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const AppStatusBarScrim(),
        ],
      ),
    );
  }

  Widget _buildCustomizableFeed(
    BuildContext context,
    WidgetRef ref,
    DashboardState state,
    HomeLayoutConfig config,
  ) {
    final visible = config.visibleWidgets;
    final isCompact = config.density == HomeCardDensity.compact;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 820;
        if (!isWide) {
          final items = <Widget>[];
          for (final id in visible) {
            final widget = _buildSectionWidget(
              context,
              ref,
              state,
              id,
              isCompact,
              config.autoHideEmpty,
            );
            if (widget != null) {
              items.add(widget);
            }
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < items.length; i++) ...[
                items[i],
                if (i < items.length - 1) const SizedBox(height: AppSpacing.md),
              ],
            ],
          );
        }

        // Responsive 2-column Bento layout pairing adjacent medium cards on wide screens.
        final children = <Widget>[];
        final fullWidthSet = {
          HomeWidgetId.overviewStats,
          HomeWidgetId.quickActions,
          HomeWidgetId.pinnedSubjects,
          HomeWidgetId.upcomingExams,
          HomeWidgetId.dueFlashcards,
        };
        final resolved = <(HomeWidgetId, Widget)>[];
        for (final id in visible) {
          final w = _buildSectionWidget(
            context,
            ref,
            state,
            id,
            isCompact,
            config.autoHideEmpty,
          );
          if (w != null) resolved.add((id, w));
        }

        int idx = 0;
        while (idx < resolved.length) {
          final (currentId, currentWidget) = resolved[idx];
          if (!fullWidthSet.contains(currentId) &&
              idx + 1 < resolved.length &&
              !fullWidthSet.contains(resolved[idx + 1].$1)) {
            children.add(
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: currentWidget),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: resolved[idx + 1].$2),
                ],
              ),
            );
            idx += 2;
          } else {
            children.add(currentWidget);
            idx += 1;
          }
          if (idx < resolved.length) {
            children.add(const SizedBox(height: AppSpacing.md));
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      },
    );
  }

  Widget? _buildSectionWidget(
    BuildContext context,
    WidgetRef ref,
    DashboardState state,
    HomeWidgetId id,
    bool isCompact,
    bool autoHideEmpty,
  ) {
    switch (id) {
      case HomeWidgetId.overviewStats:
        final now = DateTime.now();
        final timetable = ref.watch(timetableProvider).valueOrNull ?? const [];
        final scheduleConfig = ref.watch(timetableScheduleProvider);
        final todaySlot = scheduleConfig.effectiveTodaySlot(now);
        final todayClasses = timetable
            .where((e) =>
                e.dayOfWeek == todaySlot &&
                e.entryType != TimetableEntryType.breakTime)
            .length;
        final tasks = ref.watch(tasksProvider).pendingTasks;
        final overdue = tasks.where((t) => t.isOverdue).length;
        final exams = (ref.watch(examsProvider).valueOrNull ?? const [])
            .where((e) => !e.isCompleted && e.daysRemaining >= 0)
            .toList()
          ..sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
        final nearest = exams.isNotEmpty ? exams.first : null;
        final todayMinutes = ref.watch(todayStudyMinutesProvider);
        final goalMinutes = ref.watch(
          academicWorkspaceProvider.select((s) => s.dailyStudyGoalMinutes),
        );
        final streak = ref.watch(gamificationProvider.select((s) => s.currentStreak));
        return OverviewBentoCard(
          todayClassesCount: todayClasses,
          pendingTasksCount: tasks.length,
          overdueTasksCount: overdue,
          nearestExamDays: nearest?.daysRemaining,
          nearestExamTitle: nearest?.subject,
          todayFocusMinutes: todayMinutes,
          dailyGoalMinutes: goalMinutes,
          streakDays: streak,
          isCompact: isCompact,
        );
      case HomeWidgetId.upNextClass:
        return UpNextClassCard(isCompact: isCompact);
      case HomeWidgetId.todayTasks:
        return TodayTasksCard(isCompact: isCompact);
      case HomeWidgetId.upcomingExams:
        return UpcomingExamsStrip(
          isCompact: isCompact,
          autoHideEmpty: autoHideEmpty,
        );
      case HomeWidgetId.focusGoal:
        return FocusGoalCard(isCompact: isCompact);
      case HomeWidgetId.quickActions:
        return DashboardQuickActions(
          isPersonalLearning: state.isPersonalLearning,
          onAddSubject: () =>
              _handleAddSubject(context, ref, state.isPersonalLearning),
        );
      case HomeWidgetId.pinnedSubjects:
        return PinnedSubjectsSection(
          isCompact: isCompact,
          dashboardSubjects: state.subjects,
          onAddSubject: () =>
              _handleAddSubject(context, ref, state.isPersonalLearning),
        );
      case HomeWidgetId.aiTutorPrompt:
        return AiInsightsCard(isCompact: isCompact);
      case HomeWidgetId.classrooms:
        return DashboardClassroomsCard(
          autoHideEmpty: autoHideEmpty,
          isCompact: isCompact,
        );
      case HomeWidgetId.recentMaterials:
        if (autoHideEmpty && state.recentMaterials.isEmpty) return null;
        return RecentMaterialsSection(materials: state.recentMaterials);
      case HomeWidgetId.inboxPreview:
        if (autoHideEmpty && state.inboxItems.isEmpty) return null;
        return InboxPreviewSection(
          items: state.inboxItems,
          totalCount: state.inboxTotalCount,
          onAddMaterial: () => AddMaterialSheet.show(context),
        );
      case HomeWidgetId.dueFlashcards:
        return const DailyDueCardsSection();
      case HomeWidgetId.recentChats:
        return const RecentConversationsSection();
    }
  }
}
