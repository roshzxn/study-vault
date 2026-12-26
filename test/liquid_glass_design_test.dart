import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/core/design/widgets/add_material_sheet.dart';
import 'package:study_vault/features/dashboard/domain/models/home_layout_config.dart';
import 'package:study_vault/features/auth/domain/entities/auth_user.dart';
import 'package:study_vault/features/auth/domain/repositories/auth_repository.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';

class _TestAuthRepo implements AuthRepository {
  @override
  AuthUser? getCurrentUser() => null;
  @override
  Future<void> signIn({required String email, required String password}) async {}
  @override
  Future<void> signUp({required String email, required String password, required String fullName}) async {}
  @override
  Future<void> signOut() async {}
  @override
  Future<void> resetPassword({required String email}) async {}
  @override
  Future<void> signInWithGoogle({String? redirectTo}) async {}
  @override
  Future<void> exchangeCodeOrUrl(String urlOrCode) async {}
}

void main() {
  group('Liquid Glass Tokens & Scope', () {
    testWidgets('GlassQualityScope defaults safely to GlassQuality.liquid without ProviderScope', (tester) async {
      late GlassQuality observed;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              observed = GlassQualityScope.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(observed, GlassQuality.liquid);
    });

    testWidgets('AppGlassBackdrop renders in liquid, frosted, and solid modes (Dark & Light)', (tester) async {
      for (final theme in [AppTheme.darkTheme, AppTheme.lightTheme]) {
        for (final quality in GlassQuality.values) {
          await tester.pumpWidget(
            GlassQualityScope(
              quality: quality,
              child: MaterialApp(
                theme: theme,
                home: const AppGlassBackdrop(
                  accentHint: Color(0xFF0A84FF),
                  child: Scaffold(
                    backgroundColor: Colors.transparent,
                    body: Center(child: Text('Glass Body')),
                  ),
                ),
              ),
            ),
          );
          expect(find.text('Glass Body'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('AppGlassSurface disables BackdropFilter under GlassQuality.solid', (tester) async {
      await tester.pumpWidget(
        GlassQualityScope(
          quality: GlassQuality.liquid,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              body: AppGlassSurface(
                useBlur: true,
                pill: true,
                child: Text('Blurred Pill'),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);

      await tester.pumpWidget(
        GlassQualityScope(
          quality: GlassQuality.solid,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              body: AppGlassSurface(
                useBlur: true,
                pill: true,
                child: Text('Solid Pill'),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('AppGlassCheckCircle toggles and exposes semantics', (tester) async {
      bool checked = false;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: Center(
                child: AppGlassCheckCircle(
                  value: checked,
                  semanticLabel: 'Complete lab',
                  onChanged: (v) => setState(() => checked = v),
                ),
              ),
            ),
          ),
        ),
      );

      expect(checked, isFalse);
      await tester.tap(find.byType(AppGlassCheckCircle));
      await tester.pumpAndSettle();
      expect(checked, isTrue);
    });
  });

  group('Floating Liquid Glass Capsule & AppScaffold', () {
    testWidgets('AppBottomNavigation floats inset with flush centered + orb and hides on keyboard', (tester) async {
      tester.view.physicalSize = const Size(400, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      int? activeIndex = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            extendBody: true,
            body: const SizedBox.expand(),
            bottomNavigationBar: AppBottomNavigation(
              items: AppNavigationItem.primaryMobileItems,
              currentIndex: activeIndex,
              onTap: (i) => activeIndex = i,
              onAddTap: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final capsuleSurface = tester.getRect(find.byType(AppGlassSurface).first);
      expect(capsuleSurface.left, greaterThan(0));
      expect(capsuleSurface.right, lessThan(400));
      expect(capsuleSurface.bottom, lessThan(820));

      final plusCenter = tester.getCenter(find.byIcon(Icons.add_rounded));
      expect(plusCenter.dx, closeTo(200.0, 2.0));
      expect(plusCenter.dy, greaterThanOrEqualTo(capsuleSurface.top));
      expect(plusCenter.dy, lessThanOrEqualTo(capsuleSurface.bottom));

      // Verify keyboard hides floating capsule cleanly
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      expect(find.byType(AppGlassSurface), findsNothing);
    });

    testWidgets('AppScaffold hides mobile floating capsule when showMobileBottomNav is false', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: AppScaffold(
            navigationIndex: null,
            showMobileBottomNav: false,
            onNavigationChanged: (_) {},
            body: const Center(child: Text('Full Height AI Screen')),
          ),
        ),
      );
      expect(find.text('Full Height AI Screen'), findsOneWidget);
      expect(find.byType(AppBottomNavigation), findsNothing);
    });

    testWidgets('AddMaterialSheet shows contextual quick banner for Planner, Calendar, and Tasks', (tester) async {
      tester.view.physicalSize = const Size(360, 772);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final expectations = {
        AddSheetContext.planner: 'Quickly add a Timetable Class',
        AddSheetContext.calendar: 'Quickly add a Calendar Event',
        AddSheetContext.tasks: 'Quickly add a Task or Assignment',
      };

      for (final entry in expectations.entries) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [authRepositoryProvider.overrideWithValue(_TestAuthRepo())],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: AddMaterialSheet(routeContext: entry.key),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(entry.value), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('Round 2 Personalization, Status Bar Scrim & Header Hierarchy', () {
    testWidgets('PersonalizationScope defaults safely without ProviderScope', (tester) async {
      late AppPersonalization observed;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              observed = PersonalizationScope.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(observed.accent, AppAccentPreset.indigo);
      expect(observed.mood, AppWallpaperMood.aurora);
      expect(observed.textScale, AppTextScalePreset.normal);
      expect(observed.navLabels, NavBarLabelMode.iconsAndLabels);
      expect(observed.createAction, CreateButtonAction.openMenu);
      expect(observed.startTab, StartTabOption.home);
    });

    testWidgets('AppGlassBackdrop renders all 5 wallpaper moods in Dark & Light', (tester) async {
      for (final theme in [AppTheme.darkTheme, AppTheme.lightTheme]) {
        for (final mood in AppWallpaperMood.values) {
          await tester.pumpWidget(
            PersonalizationScope(
              personalization: AppPersonalization(mood: mood),
              child: MaterialApp(
                theme: theme,
                home: const AppGlassBackdrop(
                  child: Scaffold(
                    backgroundColor: Colors.transparent,
                    body: Text('Mood OK'),
                  ),
                ),
              ),
            ),
          );
          expect(find.text('Mood OK'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('AppStatusBarScrim disables BackdropFilter under GlassQuality.solid', (tester) async {
      await tester.pumpWidget(
        GlassQualityScope(
          quality: GlassQuality.liquid,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const MediaQuery(
              data: MediaQueryData(padding: EdgeInsets.only(top: 32)),
              child: Scaffold(body: Stack(children: [AppStatusBarScrim()])),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);

      await tester.pumpWidget(
        GlassQualityScope(
          quality: GlassQuality.solid,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const MediaQuery(
              data: MediaQueryData(padding: EdgeInsets.only(top: 32)),
              child: Scaffold(body: Stack(children: [AppStatusBarScrim()])),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('AppLargeHeader renders title strictly above subtitle', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: AppLargeHeader(
              title: 'Planner',
              subtitle: 'Classes, exams, focus & attendance',
            ),
          ),
        ),
      );
      final titleTop = tester.getTopLeft(find.text('Planner')).dy;
      final subtitleTop = tester.getTopLeft(find.text('Classes, exams, focus & attendance')).dy;
      expect(titleTop, lessThan(subtitleTop));
    });

    testWidgets('AppBottomNavigation supports iconsOnly mode with centered + orb', (tester) async {
      tester.view.physicalSize = const Size(400, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        PersonalizationScope(
          personalization: const AppPersonalization(
            accent: AppAccentPreset.ocean,
            navLabels: NavBarLabelMode.iconsOnly,
          ),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              bottomNavigationBar: AppBottomNavigation(
                items: AppNavigationItem.primaryMobileItems,
                currentIndex: 0,
                onTap: (_) {},
                onAddTap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsNothing);
      expect(find.text('Planner'), findsNothing);
      expect(tester.getCenter(find.byIcon(Icons.add_rounded)).dx, closeTo(200.0, 2.0));
    });

    test('HomeLayoutConfig round-trips new customization fields & upgrades legacy JSON', () {
      const config = HomeLayoutConfig(
        headerStyle: HomeHeaderStyle.minimal,
        showGreeting: false,
        showSyncDot: false,
        showWorkspacePill: false,
        autoHideEmpty: true,
        pinnedQuickActions: [QuickActionId.vault, QuickActionId.exams],
      );
      final restored = HomeLayoutConfig.fromJsonString(config.toJsonString());
      expect(restored.headerStyle, HomeHeaderStyle.minimal);
      expect(restored.showGreeting, isFalse);
      expect(restored.showSyncDot, isFalse);
      expect(restored.showWorkspacePill, isFalse);
      expect(restored.autoHideEmpty, isTrue);
      expect(restored.pinnedQuickActions, [QuickActionId.vault, QuickActionId.exams]);
      expect(restored.orderedWidgets.length, HomeWidgetId.values.length);

      // Legacy JSON without new keys defaults safely & appends newly added widgets
      final legacy = HomeLayoutConfig.fromJsonString(
        '{"preset":"college","density":"compact","orderedWidgets":["overview_stats"],"hiddenWidgets":[]}',
      );
      expect(legacy.headerStyle, HomeHeaderStyle.simple);
      expect(legacy.showGreeting, isTrue);
      expect(legacy.autoHideEmpty, isFalse);
      expect(legacy.orderedWidgets.first, HomeWidgetId.overviewStats);
      expect(legacy.orderedWidgets.length, HomeWidgetId.values.length);
    });
  });
}
