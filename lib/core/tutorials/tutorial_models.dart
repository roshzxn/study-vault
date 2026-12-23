import 'package:flutter/material.dart';

/// Identifiers for every guided in-app feature tour in Study Vault.
enum TutorialId {
  home('Home & Workspaces', Icons.home_rounded, '/home'),
  nextSemester('Next Semester & Archive', Icons.school_rounded, '/academic'),
  vault('My Vault & Files', Icons.folder_copy_rounded, '/library'),
  createSheet('Quick Create (+)', Icons.add_circle_rounded, '/home'),
  aiAssistant('AI Study Assistant', Icons.auto_awesome_rounded, '/ai'),
  planner('Planner & Day Order', Icons.schedule_rounded, '/planner'),
  calendarTasks('Calendar & Tasks', Icons.calendar_month_rounded, '/calendar'),
  syncAndAppearance(
    'Sync, Security & Themes',
    Icons.cloud_done_rounded,
    '/settings/appearance',
  );

  final String title;
  final IconData icon;
  final String route;

  const TutorialId(this.title, this.icon, this.route);
}

/// Single step inside a [TutorialTour].
class TutorialStep {
  final String title;
  final String description;
  final IconData icon;
  final String? tip;

  const TutorialStep({
    required this.title,
    required this.description,
    required this.icon,
    this.tip,
  });
}

/// Collection of ordered steps for one feature tour.
class TutorialTour {
  final TutorialId id;
  final String subtitle;
  final List<TutorialStep> steps;

  const TutorialTour({
    required this.id,
    required this.subtitle,
    required this.steps,
  });
}

/// Canonical registry of all 8 feature tours in Study Vault.
class TutorialRegistry {
  TutorialRegistry._();

  static const List<TutorialTour> allTours = [
    TutorialTour(
      id: TutorialId.home,
      subtitle: 'Dashboard, search & switching semesters',
      steps: [
        TutorialStep(
          title: 'Your Academic Home',
          description:
              'Home surfaces today’s classes, active tasks, upcoming exams, subjects, and recent study materials in one place.',
          icon: Icons.dashboard_customize_rounded,
          tip: 'Tap the sliders icon (top-right) to reorder or hide Home cards.',
        ),
        TutorialStep(
          title: 'Switch Workspace or Semester',
          description:
              'Tap the semester pill inside the search bar to browse previous semesters or launch a new one without losing old notes.',
          icon: Icons.swap_horiz_rounded,
        ),
        TutorialStep(
          title: 'Compact Liquid Glass Bar',
          description:
              'Move between Home, Planner, Calendar, and Tasks from the bottom capsule. Tap (+) to create anything from anywhere.',
          icon: Icons.touch_app_rounded,
        ),
      ],
    ),
    TutorialTour(
      id: TutorialId.nextSemester,
      subtitle: 'Safely archive & transition to a new term',
      steps: [
        TutorialStep(
          title: 'Open Start Next Semester',
          description:
              'Tap your semester pill on Home and choose “Start Next Semester”, or open Settings → Manage Subjects → Start Next.',
          icon: Icons.add_circle_outline_rounded,
        ),
        TutorialStep(
          title: 'Name Your Term & Year',
          description:
              'Enter the next semester name (e.g. Semester 5) and optional Academic Year. Matching years are automatically reused to prevent duplicates.',
          icon: Icons.event_repeat_rounded,
        ),
        TutorialStep(
          title: 'Previous Data Stays Safe',
          description:
              'Your old semester is archived automatically—nothing is deleted or moved. Optionally copy subjects over as brand-new records.',
          icon: Icons.shield_outlined,
          tip: 'Switch back anytime via Academic History to revise past notes.',
        ),
      ],
    ),
    TutorialTour(
      id: TutorialId.vault,
      subtitle: 'Organize PDFs, folders, tags & layouts',
      steps: [
        TutorialStep(
          title: 'Your Central Academic Library',
          description:
              'Keep lecture PDFs, scanned notes, Word/PPT slides, Markdown notes, and web links organized by subject and nested folders.',
          icon: Icons.folder_copy_rounded,
        ),
        TutorialStep(
          title: 'Views, Filters & AI Badges',
          description:
              'Switch between List, Grid, and Compact layouts via the customize icon. Materials showing an “AI” badge are indexed for Study Mode Q&A.',
          icon: Icons.tune_rounded,
        ),
        TutorialStep(
          title: 'Bulk Actions & Search',
          description:
              'Tap Select to move, label, archive, or delete multiple items at once. Use the search bar to find titles, subjects, or content.',
          icon: Icons.checklist_rounded,
        ),
      ],
    ),
    TutorialTour(
      id: TutorialId.createSheet,
      subtitle: 'Capture notes, PDFs, tasks & classes fast',
      steps: [
        TutorialStep(
          title: 'Universal (+) Create Button',
          description:
              'Tap (+) anywhere to add a Task, Class, Exam/Event, Markdown Note, Folder, PDF, Scan, Audio Lecture, Quiz, or Flashcards.',
          icon: Icons.add_rounded,
          tip: 'Long-press (+) when using a custom single-tap shortcut to open the full menu.',
        ),
        TutorialStep(
          title: 'Swipe Down to Dismiss',
          description:
              'Pull down smoothly from the drag handle, header, or top of the list to exit the create sheet anytime.',
          icon: Icons.keyboard_arrow_down_rounded,
        ),
      ],
    ),
    TutorialTour(
      id: TutorialId.aiAssistant,
      subtitle: 'Grounded Study Mode with page citations',
      steps: [
        TutorialStep(
          title: 'Study Mode (Anti-Hallucination)',
          description:
              'When Study Mode is active, answers come strictly from your uploaded materials with verifiable page citations—no made-up facts.',
          icon: Icons.verified_user_outlined,
        ),
        TutorialStep(
          title: 'Auto-Router & Multi-Provider AI',
          description:
              'Auto-Router picks between Gemini, Claude, and local Ollama models automatically with failover if a provider is offline or rate-limited.',
          icon: Icons.auto_awesome_rounded,
          tip: 'API keys are stored encrypted in OS keystore storage (flutter_secure_storage).',
        ),
        TutorialStep(
          title: 'Voice, Quizzes & Attachments',
          description:
              'Scope chats to specific subjects or PDFs, ask by voice, or switch modes to Socratic Tutor, Summarize, or Practice Quiz.',
          icon: Icons.mic_none_rounded,
        ),
      ],
    ),
    TutorialTour(
      id: TutorialId.planner,
      subtitle: 'Weekdays, Day Order cycle, exams & focus',
      steps: [
        TutorialStep(
          title: 'Weekdays or Day Order Mode',
          description:
              'Colleges with rotating Day 1–Day N schedules can switch to Day Order mode, rename days, add/remove slots, and tap “Next Day”.',
          icon: Icons.repeat_rounded,
        ),
        TutorialStep(
          title: 'Import PDF / Photo Timetables',
          description:
              'Tap Import to extract your timetable automatically from a PDF or image and review entries before saving.',
          icon: Icons.upload_file_rounded,
        ),
        TutorialStep(
          title: 'Roadmap, Exams, Focus & Attendance',
          description:
              'Use the top segmented bar to track syllabus milestones, exam countdowns, Pomodoro focus sessions, and attendance percentages.',
          icon: Icons.insights_rounded,
        ),
      ],
    ),
    TutorialTour(
      id: TutorialId.calendarTasks,
      subtitle: 'Agenda views, deadlines & priority filters',
      steps: [
        TutorialStep(
          title: 'Unified Calendar Views',
          description:
              'Switch between Month, Week, and Day views to see classes, exams, holidays, and task deadlines together. Tap Today to jump back.',
          icon: Icons.calendar_month_rounded,
        ),
        TutorialStep(
          title: 'Tasks & Assignments',
          description:
              'Filter by Today, Upcoming, Assignments, Subject, or Priority. Tap the play icon on any task to launch a Focus Timer.',
          icon: Icons.task_alt_rounded,
        ),
      ],
    ),
    TutorialTour(
      id: TutorialId.syncAndAppearance,
      subtitle: 'Cloud backup, privacy & Liquid Glass themes',
      steps: [
        TutorialStep(
          title: 'Offline-First Cloud Sync',
          description:
              'Every change saves immediately to local SQLite and queues in the outbox for Supabase sync when online. View status in Cloud Sync & Backup.',
          icon: Icons.cloud_sync_rounded,
          tip: 'If a schema banner appears, run migrations/fix_missing_academic_sync_schema.sql in Supabase once.',
        ),
        TutorialStep(
          title: 'Appearance Studio',
          description:
              'Customize your Accent color, Ambient Wallpaper mood, Glass Quality (Liquid / Frosted / Solid), text scale, and nav bar labels.',
          icon: Icons.palette_rounded,
        ),
        TutorialStep(
          title: 'Skip or Replay Tutorials Anytime',
          description:
              'Tap Skip All on any tour to turn off auto-tips permanently. You can replay any guide anytime under Settings → Help & Tutorials.',
          icon: Icons.help_outline_rounded,
        ),
      ],
    ),
  ];

  static TutorialTour byId(TutorialId id) =>
      allTours.firstWhere((t) => t.id == id);
}
