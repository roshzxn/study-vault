import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/core/tutorials/interactive_tour_controller.dart';
import 'package:study_vault/core/tutorials/interactive_tour_overlay.dart';
import 'package:study_vault/core/tutorials/tutorial_models.dart';
import 'package:study_vault/core/tutorials/tutorial_provider.dart';
import 'package:study_vault/core/tutorials/tutorial_targets.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:study_vault/features/auth/presentation/screens/welcome_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WelcomeScreen (ask before login)', () {
    testWidgets('shows Sign in, Create Account, and Continue Offline as Guest', (tester) async {
      final router = GoRouter(
        initialLocation: '/welcome',
        routes: [
          GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
          GoRoute(path: '/login', builder: (_, _) => const Scaffold(body: Text('Login Page'))),
          GoRoute(path: '/signup', builder: (_, _) => const Scaffold(body: Text('Signup Page'))),
          GoRoute(path: '/home', builder: (_, _) => const Scaffold(body: Text('Home Page'))),
        ],
      );

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.darkTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Study Vault'), findsOneWidget);
      expect(find.text('Sign in to Sync'), findsOneWidget);
      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Continue Offline as Guest'), findsOneWidget);

      await tester.tap(find.text('Continue Offline as Guest'));
      await tester.pumpAndSettle();

      expect(container.read(guestModeProvider), isTrue);
      expect(find.text('Home Page'), findsOneWidget);
    });
  });

  group('Operated InteractiveTourOverlay (tap-through spotlight)', () {
    testWidgets('highlights real control, passes real tap through, and advances', (tester) async {
      var realButtonTapped = 0;
      final navigated = <String>[];

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Builder(
              builder: (context) => InteractiveTourOverlay(
                onNavigate: navigated.add,
                child: Scaffold(
                  body: Column(
                    children: [
                      const SizedBox(height: 120),
                      ElevatedButton(
                        key: TutorialTargets.navAddOrb,
                        onPressed: () => realButtonTapped++,
                        child: const Text('Real + Button'),
                      ),
                      Consumer(
                        builder: (ctx, ref, _) => ElevatedButton(
                          onPressed: () => ref
                              .read(interactiveTourProvider.notifier)
                              .startTour(
                                TutorialId.createSheet,
                                navigate: navigated.add,
                              ),
                          child: const Text('Start Operated Tour'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Start Operated Tour'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('1/1'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Skip All'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);

      // Tap the REAL button directly through the spotlight hole!
      await tester.tap(find.text('Real + Button'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(realButtonTapped, 1);
      // Tour completes automatically after the final operated step
      expect(find.text('Done'), findsNothing);
    });

    testWidgets('Skip All stops active tour and suppresses future tours', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: InteractiveTourOverlay(
              onNavigate: (_) {},
              child: const Scaffold(body: SizedBox.expand()),
            ),
          ),
        ),
      );

      container.read(interactiveTourProvider.notifier).startTour(TutorialId.home);
      await tester.pump();
      expect(find.text('Skip All'), findsOneWidget);

      await tester.tap(find.text('Skip All'));
      await tester.pump();

      expect(container.read(interactiveTourProvider).isActive, isFalse);
      expect(container.read(tutorialProvider).skipAllTutorials, isTrue);
    });
  });
}
