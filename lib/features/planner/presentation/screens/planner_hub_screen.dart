import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/planner/presentation/providers/planner_providers.dart';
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

    return Scaffold(
      backgroundColor: AppColors.adaptiveBackground(context),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppDimensions.contentMaxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppLargeHeader(
                  title: 'Planner',
                  subtitle: 'Schedule, roadmap, exams, focus & attendance',
                  actions: [
                    IconButton(
                      tooltip: 'Reminders',
                      onPressed: () => context.push('/reminders'),
                      icon: Badge(
                        isLabelVisible: unreadReminders > 0,
                        label: Text('$unreadReminders'),
                        child: const Icon(Icons.notifications_none_rounded),
                      ),
                    ),
                    Tooltip(
                      message: 'Profile & Study Spaces',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => context.push('/profile'),
                        child: const CircleAvatar(
                          radius: 17,
                          backgroundColor: AppColors.primary,
                          child: Icon(Icons.person_rounded, size: 19, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: List.generate(
                        _tabs.length,
                        (i) => ButtonSegment<int>(
                          value: i,
                          icon: Icon(_tabs[i].icon, size: 16),
                          label: Text(_tabs[i].label),
                        ),
                      ),
                      selected: {_tabIndex},
                      onSelectionChanged: (sel) {
                        if (sel.isNotEmpty) setState(() => _tabIndex = sel.first);
                      },
                    ),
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
