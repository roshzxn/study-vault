import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/add_material_sheet.dart';
import 'package:study_vault/core/design/widgets/app_loading_state.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/academic/presentation/widgets/personal_topic_edit_dialog.dart';
import 'package:study_vault/features/academic/presentation/widgets/subject_edit_dialog.dart';
import 'package:study_vault/features/dashboard/domain/models/home_layout_config.dart';
import 'package:study_vault/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:study_vault/features/dashboard/presentation/providers/home_customization_provider.dart';
import 'package:study_vault/features/gamification/presentation/providers/gamification_provider.dart';
import 'package:study_vault/features/planner/domain/models/timetable_entry.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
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

/// Redesigned Apple HIG Student Academic Planner Dashboard.
/// Customizable modular Bento layout with presets, visibility toggles, and drag ordering.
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

    return Scaffold(
      backgroundColor: AppColors.adaptiveBackground(context),
      body: RefreshIndicator(
        onRefresh: () => _refreshAll(ref),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverSafeArea(
              bottom: false,
              sliver: SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  104,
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
                          const SizedBox(height: AppSpacing.md),

                          if (state.isViewingHistoricalPeriod) ...[
                            HistoricalPeriodBanner(
                              periodName: state.selectedPeriodName,
                              currentPeriodName: state.currentPeriodName,
                              onSwitchToCurrent: () => notifier.selectPeriod(
                                state.currentPeriod?.id ?? '',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],

                          const DashboardSearchBar(),
                          const SizedBox(height: AppSpacing.md),

                          if (state.isLoading && state.subjects.isEmpty) ...[
                            const AppLoadingState(
                              message: 'Loading your academic planner...',
                            ),
                          ] else ...[
                            _buildCustomizableFeed(context, ref, state, config),
                            const SizedBox(height: AppSpacing.md),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final isWide = constraints.maxWidth >= 720;
                                final recentWidget = RecentMaterialsSection(
                                  materials: state.recentMaterials,
                                );
                                final inboxWidget = InboxPreviewSection(
                                  items: state.inboxItems,
                                  totalCount: state.inboxTotalCount,
                                  onAddMaterial: () => AddMaterialSheet.show(context),
                                );
                                if (isWide) {
                                  return Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: recentWidget),
                                      const SizedBox(width: AppSpacing.md),
                                      Expanded(child: inboxWidget),
                                    ],
                                  );
                                }
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    recentWidget,
                                    const SizedBox(height: AppSpacing.md),
                                    inboxWidget,
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            const DailyDueCardsSection(),
                            const SizedBox(height: AppSpacing.md),
                            const RecentConversationsSection(),
                            const SizedBox(height: AppSpacing.lg),
                            Center(
                              child: TextButton.icon(
                                onPressed: () => CustomizeHomeSheet.show(context),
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
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < visible.length; i++) ...[
                _buildSectionWidget(context, ref, state, visible[i], isCompact),
                if (i < visible.length - 1) const SizedBox(height: AppSpacing.md),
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
        };
        int idx = 0;
        while (idx < visible.length) {
          final current = visible[idx];
          if (!fullWidthSet.contains(current) &&
              idx + 1 < visible.length &&
              !fullWidthSet.contains(visible[idx + 1])) {
            final next = visible[idx + 1];
            children.add(
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildSectionWidget(
                      context,
                      ref,
                      state,
                      current,
                      isCompact,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: _buildSectionWidget(
                      context,
                      ref,
                      state,
                      next,
                      isCompact,
                    ),
                  ),
                ],
              ),
            );
            idx += 2;
          } else {
            children.add(
              _buildSectionWidget(context, ref, state, current, isCompact),
            );
            idx += 1;
          }
          if (idx < visible.length) {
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

  Widget _buildSectionWidget(
    BuildContext context,
    WidgetRef ref,
    DashboardState state,
    HomeWidgetId id,
    bool isCompact,
  ) {
    switch (id) {
      case HomeWidgetId.overviewStats:
        final now = DateTime.now();
        final timetable = ref.watch(timetableProvider).valueOrNull ?? const [];
        final todayClasses = timetable
            .where((e) =>
                e.dayOfWeek == now.weekday &&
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
        return UpcomingExamsStrip(isCompact: isCompact);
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
        return const DashboardClassroomsCard();
    }
  }
}
