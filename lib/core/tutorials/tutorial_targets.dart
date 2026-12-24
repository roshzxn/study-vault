import 'package:flutter/widgets.dart';

/// Shared GlobalKey anchors attached to real interactive controls so the
/// operated spotlight tutorial can highlight and pass real taps through to them.
class TutorialTargets {
  TutorialTargets._();

  // Floating bottom navigation capsule
  static final GlobalKey navHome = GlobalKey(debugLabel: 'tour_nav_home');
  static final GlobalKey navPlanner = GlobalKey(debugLabel: 'tour_nav_planner');
  static final GlobalKey navAddOrb = GlobalKey(debugLabel: 'tour_nav_add_orb');
  static final GlobalKey navCalendar = GlobalKey(debugLabel: 'tour_nav_calendar');
  static final GlobalKey navTasks = GlobalKey(debugLabel: 'tour_nav_tasks');

  // Home Dashboard controls
  static final GlobalKey homePeriodPill = GlobalKey(debugLabel: 'tour_home_period_pill');
  static final GlobalKey homeCustomizeBtn = GlobalKey(debugLabel: 'tour_home_customize_btn');
  static final GlobalKey homeAvatarBtn = GlobalKey(debugLabel: 'tour_home_avatar_btn');
}
