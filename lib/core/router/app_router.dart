import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/dashboard/presentation/screens/subject_detail_screen.dart';
import '../../features/inbox/presentation/screens/inbox_screen.dart';
import '../../features/dashboard/presentation/screens/shared_screen.dart';
import '../../core/design/theme/app_personalization_provider.dart';
import '../../core/design/tokens/tokens.dart';
import '../../core/design/widgets/app_scaffold.dart';
import '../../core/design/widgets/app_bottom_navigation.dart';
import '../../core/design/widgets/add_material_sheet.dart';
import '../../features/calendar/presentation/widgets/calendar_event_editor_sheet.dart';
import '../../features/tasks/presentation/widgets/task_editor_sheet.dart';
import '../../features/search/search_screen.dart';
import '../../features/ai/ai_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/profile/account_settings_screen.dart';
import '../../features/profile/ai_settings_screen.dart';
import '../../features/profile/appearance_studio_screen.dart';
import '../../features/profile/tutorials_hub_screen.dart';
import '../../features/progress/presentation/screens/progress_screen.dart';
import '../../features/vault/presentation/screens/vault_screen.dart';
import '../../features/vault/presentation/screens/material_detail_screen.dart';
import '../../features/import/presentation/screens/import_screen.dart';
import '../../features/folders/folder_details_screen.dart';
import '../../features/notes/create_note_screen.dart';
import '../../features/notes/note_viewer_screen.dart';
import '../../features/files/file_view_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/welcome_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/signup_screen.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../core/design/preview/design_system_preview_screen.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/academic/presentation/screens/academic_workspace_screen.dart';
import '../../features/academic/presentation/screens/academic_history_screen.dart';
import '../../features/academic/presentation/screens/academic_settings_screen.dart';
import '../../features/exam/presentation/screens/exam_setup_screen.dart';
import '../../features/exam/presentation/screens/exam_plan_screen.dart';
import '../../features/study/presentation/screens/study_topic_screen.dart';
import '../../features/study/presentation/screens/study_tutor_screen.dart';
import '../../features/study/presentation/screens/study_tools_screen.dart';
import '../../features/planner/presentation/screens/planner_hub_screen.dart';
import '../../features/planner/presentation/screens/reminders_screen.dart';
import '../../features/planner/presentation/screens/timetable_import_screen.dart';
import '../../features/planner/domain/models/exam_goal_item.dart';
import '../../features/calendar/presentation/screens/calendar_screen.dart';
import '../../features/tasks/presentation/screens/tasks_screen.dart';
import '../../features/quiz/presentation/screens/quiz_player_screen.dart';
import '../../features/flashcards/presentation/screens/flashcard_screen.dart';
import '../../features/scan/presentation/screens/scan_screen.dart';
import '../../features/scan/presentation/screens/ocr_review_screen.dart';
import '../../features/onboarding/presentation/providers/onboarding_provider.dart';
import '../../features/privacy/presentation/screens/privacy_center_screen.dart';
import '../../features/sync/presentation/screens/storage_sync_screen.dart';
import '../../features/profile/storage_management_screen.dart';
import '../../features/classroom/presentation/screens/classroom_list_screen.dart';
import '../../features/classroom/presentation/screens/classroom_detail_screen.dart';
import '../../features/classroom/presentation/screens/assignment_detail_screen.dart';

class AppRouterNotifier extends ChangeNotifier {
  final Ref _ref;

  AppRouterNotifier(this._ref) {
    _ref.listen(authStateProvider, (prev, next) => notifyListeners());
    _ref.listen(onboardingProvider, (prev, next) => notifyListeners());
    _ref.listen(guestModeProvider, (prev, next) => notifyListeners());
  }
}

Map<String, dynamic>? _asStringMap(Object? extra) {
  return extra is Map<String, dynamic> ? extra : null;
}

List<String>? _asStringList(Object? value) {
  return value is List ? value.whereType<String>().toList() : null;
}

String _safeDecodeComponent(String raw) {
  try {
    return Uri.decodeComponent(raw);
  } catch (_) {
    return raw;
  }
}

final appRouterNotifierProvider = Provider<AppRouterNotifier>((ref) {
  return AppRouterNotifier(ref);
});

final appRouterProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(appRouterNotifierProvider);

  return GoRouter(
    refreshListenable: notifier,
    initialLocation: '/splash',
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Page Not Found')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 16),
              Text(
                'We could not open "${state.uri.path}".',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => context.go('/home'),
                child: const Text('Go Home'),
              ),
            ],
          ),
        ),
      ),
    ),
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      final onboardingState = ref.read(onboardingProvider);
      final isGuest = ref.read(guestModeProvider);

      Session? currentSession;
      try {
        currentSession = Supabase.instance.client.auth.currentSession;
      } catch (_) {}
      final AuthStatus status = authState.value?.status ?? 
          (currentSession != null ? AuthStatus.authenticated : AuthStatus.unauthenticated);
      
      final bool isAuthenticated = (status == AuthStatus.authenticated) || isGuest;
      final bool isSplash = state.matchedLocation == '/splash';
      final bool isDevPage = state.matchedLocation == '/design-preview';
      final bool isAuthPage = state.matchedLocation == '/welcome' ||
                             state.matchedLocation == '/login' || 
                             state.matchedLocation == '/signup' || 
                             state.matchedLocation == '/forgot-password';
      
      // Protect dev preview routes in production
      if (!kDebugMode && isDevPage) {
        return isAuthenticated ? '/home' : '/welcome';
      }

      // Let splash and dev preview screens (debug only) run uninterrupted
      if (isSplash || isDevPage) return null;

      if (!isAuthenticated && !isAuthPage) return '/welcome';
      if (isAuthenticated && isAuthPage && !isGuest) {
        return ref.read(appPersonalizationProvider).startTab.route;
      }
      
      // Check onboarding status
      final bool isOnboardingPage = state.matchedLocation.startsWith('/onboarding');
      if (isAuthenticated && !isGuest && onboardingState.isLoaded) {
        if (!onboardingState.hasCompletedOnboarding && !isOnboardingPage) {
          return '/onboarding';
        }
        if (onboardingState.hasCompletedOnboarding && isOnboardingPage) {
          return '/home';
        }
      }
      
      return null;
    },

    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (context, state) => const WelcomeScreen()),
      GoRoute(path: '/design-preview', builder: (context, state) => const DesignSystemPreviewScreen()),
      GoRoute(path: '/onboarding', builder: (context, state) => const OnboardingScreen()),
      GoRoute(path: '/onboarding/setup', builder: (context, state) => const OnboardingScreen()),
      GoRoute(path: '/onboarding/subjects', builder: (context, state) => const OnboardingScreen()),
      GoRoute(path: '/onboarding/complete', builder: (context, state) => const OnboardingScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/signup', builder: (context, state) => const SignupScreen()),
      GoRoute(path: '/forgot-password', builder: (context, state) => const ForgotPasswordScreen()),
      ShellRoute(
        builder: (context, state, child) => MainNavigationShell(child: child),
        routes: [
          GoRoute(path: '/home', builder: (context, state) => const DashboardScreen()),
          GoRoute(path: '/library', builder: (context, state) => const VaultScreen()),
          GoRoute(path: '/vault', redirect: (_, _) => '/library'),
          GoRoute(path: '/folders', redirect: (_, _) => '/library'),
          GoRoute(path: '/tools', builder: (context, state) => const StudyToolsScreen()),
          GoRoute(
            path: '/planner',
            builder: (context, state) {
              final tab = int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0;
              final openAdd = state.uri.queryParameters['action'] == 'add';
              final subjectId = state.uri.queryParameters['subjectId'];
              return PlannerHubScreen(
                initialTab: tab,
                openCreate: openAdd,
                initialSubjectId: subjectId,
              );
            },
          ),
          GoRoute(
            path: '/calendar',
            builder: (context, state) => CalendarScreen(
              openCreateOnLoad: state.uri.queryParameters['action'] == 'add',
            ),
          ),
          GoRoute(
            path: '/tasks',
            builder: (context, state) => TasksScreen(
              openCreateOnLoad: state.uri.queryParameters['action'] == 'add',
              initialSubjectId: state.uri.queryParameters['subjectId'],
            ),
          ),
          GoRoute(path: '/inbox', builder: (context, state) => const InboxScreen()),
          GoRoute(path: '/shared', builder: (context, state) => const SharedScreen()),
          GoRoute(path: '/profile', builder: (context, state) => const ProfileScreen()),
          GoRoute(path: '/search', builder: (context, state) => const SearchScreen()),
          GoRoute(path: '/privacy', builder: (context, state) => const PrivacyCenterScreen()),
          GoRoute(
            path: '/ai',
            builder: (context, state) {
              final queryParams = state.uri.queryParameters;
              final extra = _asStringMap(state.extra);
              final folderName = queryParams['folderName'] ?? extra?['folderName'] as String?;
              String? query = queryParams['query'] ?? extra?['query'] as String?;
              if (query == null && folderName != null && folderName.trim().isNotEmpty) {
                query = 'Help me review the study materials in the "$folderName" folder.';
              }
              return AIScreen(
                initialSubject: queryParams['subject'] ?? extra?['subject'] as String?,
                initialMaterialId: queryParams['materialId'] ?? extra?['materialId'] as String?,
                initialMaterialTitle: queryParams['materialTitle'] ?? extra?['materialTitle'] as String?,
                initialMode: queryParams['mode'] ?? extra?['mode'] as String?,
                initialQuery: query,
              );
            },
          ),
        ],
      ),
      GoRoute(
        path: '/academic',
        builder: (context, state) => const AcademicWorkspaceScreen(),
      ),
      GoRoute(
        path: '/academic/subjects',
        builder: (context, state) => const AcademicWorkspaceScreen(),
      ),
      GoRoute(
        path: '/subject/:id',
        builder: (context, state) => SubjectDetailScreen(
          subjectId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/subjects/:id',
        redirect: (context, state) => '/subject/${state.pathParameters['id']}',
      ),
      GoRoute(
        path: '/library/material/:id',
        builder: (context, state) => MaterialDetailScreen(
          materialId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/vault/material/:id',
        redirect: (context, state) => '/material/${state.pathParameters['id']}',
      ),
      GoRoute(
        path: '/material/:id',
        builder: (context, state) => MaterialDetailScreen(
          materialId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/ai/context',
        builder: (context, state) {
          final queryParams = state.uri.queryParameters;
          final extra = _asStringMap(state.extra);
          final folderName = queryParams['folderName'] ?? extra?['folderName'] as String?;
          String? query = queryParams['query'] ?? extra?['query'] as String?;
          if (query == null && folderName != null && folderName.trim().isNotEmpty) {
            query = 'Help me review the study materials in the "$folderName" folder.';
          }
          final startFresh = (extra?['startFreshSession'] as bool?) ?? true;
          return AIScreen(
            initialSubject: queryParams['subject'] ?? extra?['subject'] as String?,
            initialMaterialId: queryParams['materialId'] ?? extra?['materialId'] as String?,
            initialMaterialTitle: queryParams['materialTitle'] ?? extra?['materialTitle'] as String?,
            initialMode: queryParams['mode'] ?? extra?['mode'] as String?,
            initialQuery: query,
            startFreshSession: startFresh,
          );
        },
      ),
      GoRoute(path: '/import', builder: (context, state) => const ImportScreen()),
      GoRoute(path: '/add', redirect: (_, _) => '/library'),
      GoRoute(path: '/scan', builder: (context, state) => const ScanScreen()),
      GoRoute(path: '/scan/review', builder: (context, state) => const OCRReviewScreen()),
      GoRoute(path: '/folder/:id', builder: (context, state) => FolderDetailsScreen(id: state.pathParameters['id']!)),
      GoRoute(
        path: '/notes/create',
        builder: (context, state) {
          final extra = _asStringMap(state.extra);
          return CreateNoteScreen(
            initialFolderId: extra?['folderId'] as String?,
            initialSubjectId: extra?['subjectId'] as String?,
            initialWorkspaceId: extra?['workspaceId'] as String?,
            initialPeriodId: extra?['academicPeriodId'] as String?,
          );
        },
      ),
      GoRoute(path: '/notes/:id', builder: (context, state) => NoteViewerScreen(id: state.pathParameters['id']!)),
      GoRoute(
        path: '/files/:id',
        builder: (context, state) {
          final pageStr = state.uri.queryParameters['page'];
          final initialPage = pageStr != null ? int.tryParse(pageStr) : null;
          final highlightQuery = state.uri.queryParameters['query'] ??
              state.uri.queryParameters['highlight'];
          return FileViewScreen(
            id: state.pathParameters['id']!,
            initialPage: initialPage,
            highlightQuery: highlightQuery,
          );
        },
      ),
      GoRoute(path: '/settings', builder: (context, state) => const AccountSettingsScreen()),
      GoRoute(path: '/settings/appearance', builder: (context, state) => const AppearanceStudioScreen()),
      GoRoute(path: '/settings/tutorials', builder: (context, state) => const TutorialsHubScreen()),
      GoRoute(path: '/ai/settings', builder: (context, state) => const AiSettingsScreen()),
      GoRoute(path: '/settings/storage-sync', builder: (context, state) => const StorageSyncScreen()),
      GoRoute(path: '/profile/storage', builder: (context, state) => const StorageManagementScreen()),
      GoRoute(path: '/classrooms', builder: (context, state) => const ClassroomListScreen()),
      GoRoute(
        path: '/classroom/:id',
        builder: (context, state) => ClassroomDetailScreen(
          classroomId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/classroom/:id/assignment/:itemId',
        builder: (context, state) => AssignmentDetailScreen(
          classroomId: state.pathParameters['id']!,
          itemId: state.pathParameters['itemId']!,
        ),
      ),
      GoRoute(path: '/progress', builder: (context, state) => const ProgressScreen()),
      GoRoute(path: '/gamification', redirect: (_, _) => '/progress'),
      GoRoute(path: '/academic/history', builder: (context, state) => const AcademicHistoryScreen()),
      GoRoute(path: '/academic/profile', redirect: (_, _) => '/academic/settings'),
      GoRoute(path: '/academic/settings', builder: (context, state) => const AcademicSettingsScreen()),
      
      // Exam, Study & Flashcards (specific nested topic routes first)
      GoRoute(path: '/exam/setup', builder: (context, state) => const ExamSetupScreen()),
      GoRoute(
        path: '/exam/plan',
        builder: (context, state) => ExamPlanScreen(
          exam: state.extra is ExamGoalItem ? state.extra as ExamGoalItem : null,
        ),
      ),
      GoRoute(
        path: '/reminders',
        builder: (context, state) => const RemindersScreen(),
      ),
      GoRoute(
        path: '/timetables/import',
        builder: (context, state) => const TimetableImportScreen(),
      ),
      GoRoute(
        path: '/study/learn/:topic',
        builder: (context, state) => StudyTutorScreen(
          topic: _safeDecodeComponent(state.pathParameters['topic']!),
        ),
      ),
      GoRoute(
        path: '/study/quiz/:topic',
        builder: (context, state) {
          final extra = _asStringMap(state.extra);
          return QuizPlayerScreen(
            topic: _safeDecodeComponent(state.pathParameters['topic']!),
            materialId: extra?['materialId'] as String?,
            materialIds: _asStringList(extra?['materialIds']),
            subjectId: extra?['subjectId'] as String?,
          );
        },
      ),
      GoRoute(
        path: '/study/flashcards/:topic',
        builder: (context, state) {
          final extra = _asStringMap(state.extra);
          return FlashcardScreen(
            topic: _safeDecodeComponent(state.pathParameters['topic']!),
            materialId: extra?['materialId'] as String?,
            materialIds: _asStringList(extra?['materialIds']),
            subjectId: extra?['subjectId'] as String?,
          );
        },
      ),
      GoRoute(
        path: '/study/:topic',
        builder: (context, state) => StudyTopicScreen(
          topic: _safeDecodeComponent(state.pathParameters['topic']!),
        ),
      ),
    ],
  );
});

class MainNavigationShell extends StatelessWidget {
  final Widget child;
  const MainNavigationShell({super.key, required this.child});

  bool _isPrimaryMobileTab(String location) {
    return location.startsWith('/home') ||
        location.startsWith('/planner') ||
        location.startsWith('/calendar') ||
        location.startsWith('/tasks');
  }

  AddSheetContext _addSheetContext(String location) {
    if (location.startsWith('/planner')) return AddSheetContext.planner;
    if (location.startsWith('/calendar')) return AddSheetContext.calendar;
    if (location.startsWith('/tasks')) return AddSheetContext.tasks;
    return AddSheetContext.general;
  }

  Color? _ambientAccentHint(String location) {
    if (location.startsWith('/calendar')) return const Color(0xFF0A84FF);
    if (location.startsWith('/tasks')) return const Color(0xFF30D158);
    if (location.startsWith('/ai')) return const Color(0xFF10B981);
    if (location.startsWith('/tools')) return const Color(0xFF8B5CF6);
    if (location.startsWith('/planner')) return const Color(0xFF5E5CE6);
    return null;
  }

  int? _calculateSelectedIndex(String location, bool isMobile) {
    if (location.startsWith('/search')) return null;

    if (isMobile) {
      if (location.startsWith('/home')) return 0;
      if (location.startsWith('/planner')) return 1;
      if (location.startsWith('/calendar')) return 3;
      if (location.startsWith('/tasks')) return 4;
      // Secondary hubs hide the mobile floating capsule completely.
      return null;
    }

    // Tablet & Desktop 8-destination floating glass Rail / Sidebar
    if (location.startsWith('/home')) return 0;
    if (location.startsWith('/planner')) return 1;
    if (location.startsWith('/calendar')) return 2;
    if (location.startsWith('/tasks')) return 3;
    if (location.startsWith('/library') ||
        location.startsWith('/vault') ||
        location.startsWith('/folders') ||
        location.startsWith('/inbox')) {
      return 4;
    }
    if (location.startsWith('/ai')) return 5;
    if (location.startsWith('/tools')) return 6;
    if (location.startsWith('/profile') ||
        location.startsWith('/privacy') ||
        location.startsWith('/settings')) {
      return 7;
    }
    return 0;
  }

  void _handleCreateAction(
    BuildContext context,
    String location,
    CreateButtonAction action,
  ) {
    switch (action) {
      case CreateButtonAction.openMenu:
        AddMaterialSheet.show(
          context,
          routeContext: _addSheetContext(location),
        );
        break;
      case CreateButtonAction.quickNote:
        context.push('/notes/create');
        break;
      case CreateButtonAction.newTask:
        TaskEditorSheet.show(context);
        break;
      case CreateButtonAction.newEvent:
        CalendarEventEditorSheet.show(context, initialDate: DateTime.now());
        break;
      case CreateButtonAction.scanDoc:
        context.push('/scan');
        break;
      case CreateButtonAction.askAi:
        context.push('/ai');
        break;
    }
  }

  void _onNavigationChanged(
    BuildContext context,
    String location,
    int index,
    bool isMobile,
    CreateButtonAction createAction,
  ) {
    if (isMobile) {
      switch (index) {
        case 0:
          context.go('/home');
          break;
        case 1:
          context.go('/planner');
          break;
        case 2:
          _handleCreateAction(context, location, createAction);
          break;
        case 3:
          context.go('/calendar');
          break;
        case 4:
          context.go('/tasks');
          break;
      }
      return;
    }

    switch (index) {
      case 0:
        context.go('/home');
        break;
      case 1:
        context.go('/planner');
        break;
      case 2:
        context.go('/calendar');
        break;
      case 3:
        context.go('/tasks');
        break;
      case 4:
        context.go('/library');
        break;
      case 5:
        context.go('/ai');
        break;
      case 6:
        context.go('/tools');
        break;
      case 7:
        context.go('/profile');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = AppBreakpoints.isMobile(context);
    final router = GoRouter.of(context);
    final fallbackLocation = GoRouterState.of(context).matchedLocation;
    final createAction = PersonalizationScope.of(context).createAction;

    return ListenableBuilder(
      listenable: router.routerDelegate,
      builder: (context, _) {
        final config = router.routerDelegate.currentConfiguration;
        final location = config.isNotEmpty
            ? config.last.matchedLocation
            : fallbackLocation;
        final isPrimaryMobile = _isPrimaryMobileTab(location);
        final selectedIndex = _calculateSelectedIndex(location, isMobile);
        final items = isMobile
            ? AppNavigationItem.primaryMobileItems
            : AppNavigationItem.primaryDesktopItems;

        return AppScaffold(
          body: child,
          navigationItems: items,
          navigationIndex: selectedIndex,
          showMobileBottomNav: !isMobile || isPrimaryMobile,
          ambientAccentHint: _ambientAccentHint(location),
          onNavigationChanged: selectedIndex != null
              ? (index) => _onNavigationChanged(
                    context,
                    location,
                    index,
                    isMobile,
                    createAction,
                  )
              : null,
          onAddTap: () => _handleCreateAction(context, location, createAction),
          onAddLongPress: () => AddMaterialSheet.show(
            context,
            routeContext: _addSheetContext(location),
          ),
          onAiTap: () => context.push('/ai'),
        );
      },
    );
  }
}

