import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
import 'package:study_vault/features/profile/presentation/providers/profile_provider.dart';
import '../widgets/attendance_tab_view.dart';
import '../widgets/exams_tab_view.dart';
import '../widgets/focus_study_tab_view.dart';
import '../widgets/roadmap_tab_view.dart';
import '../widgets/timetable_tab_view.dart';

/// Unified Apple HIG Student Academic Planner Hub combining:
/// 0: Timetable  |  1: Academic Roadmap  |  2: Exams  |  3: Focus & Study  |  4: Attendance
class PlannerHubScreen extends ConsumerStatefulWidget {
  final int initialTab;
  final bool openCreate;
  final String? initialSubjectId;

  const PlannerHubScreen({
    super.key,
    this.initialTab = 0,
    this.openCreate = false,
    this.initialSubjectId,
  });

  @override
  ConsumerState<PlannerHubScreen> createState() => _PlannerHubScreenState();
}

class _PlannerHubScreenState extends ConsumerState<PlannerHubScreen> {
  late int _tabIndex;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab.clamp(0, 4);
  }

  @override
  void didUpdateWidget(covariant PlannerHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _tabIndex = widget.initialTab.clamp(0, 4);
    }
  }

  static const _tabs = [
    (label: 'Timetable', icon: Icons.schedule_rounded),
    (label: 'Roadmap', icon: Icons.account_tree_outlined),
    (label: 'Exams', icon: Icons.event_note_rounded),
    (label: 'Focus', icon: Icons.timer_outlined),
    (label: 'Attendance', icon: Icons.fact_check_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final unreadReminders = ref.watch(unreadReminderCountProvider);
    final prefs = PersonalizationScope.of(context);
    final profile = ref.watch(profileDataProvider).valueOrNull;
    final fullName = profile?['full_name']?.toString().trim();
    final initial = (fullName != null && fullName.isNotEmpty)
        ? fullName[0].toUpperCase()
        : 'S';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppDimensions.contentMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                AppLargeHeader(
                  title: 'Planner',
                  subtitle: 'Classes, exams, focus & attendance',
                  actions: [
                    AppGlassIconButton(
                      icon: Icons.notifications_none_rounded,
                      tooltip: 'Reminders',
                      badgeCount: unreadReminders,
                      onPressed: () => context.push('/reminders'),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Profile & Study Spaces',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => context.push('/profile'),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: prefs.accent.gradient,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.42),
                              width: 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: prefs.accent.primary.withValues(alpha: 0.28),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              initial,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: AppSegmentedControl.scrollable<int>(
                    groupValue: _tabIndex,
                    items: List.generate(
                      _tabs.length,
                      (i) => (
                        value: i,
                        label: _tabs[i].label,
                        icon: _tabs[i].icon,
                      ),
                    ),
                    onValueChanged: (idx) => setState(() => _tabIndex = idx),
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: AppAnimations.fast,
                    child: KeyedSubtree(
                      key: ValueKey(_tabIndex),
                      child: _buildActiveTab(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
          const AppStatusBarScrim(),
        ],
      ),
    );
  }

  Widget _buildActiveTab() {
    switch (_tabIndex) {
      case 0:
        return TimetableTabView(openCreateImmediately: widget.openCreate);
      case 1:
        return const RoadmapTabView();
      case 2:
        return const ExamsTabView();
      case 3:
        return FocusStudyTabView(initialSubjectId: widget.initialSubjectId);
      case 4:
        return const AttendanceTabView();
      default:
        return const TimetableTabView();
    }
  }
}
