import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/features/auth/domain/entities/auth_user.dart';
import 'package:study_vault/features/auth/domain/repositories/auth_repository.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:study_vault/features/profile/account_settings_screen.dart';
import 'package:study_vault/features/profile/presentation/providers/profile_provider.dart';
import 'package:study_vault/features/dashboard/presentation/widgets/dashboard_academic_header.dart';
import 'package:study_vault/features/dashboard/presentation/providers/dashboard_state.dart';

class MockAuthRepository implements AuthRepository {
  AuthUser? _currentUser = AuthUser(
    id: 'user-scholar-123',
    email: 'scholar@university.edu',
    fullName: 'Alex Scholar',
  );
  bool signedOut = false;

  @override
  AuthUser? getCurrentUser() => _currentUser;

  @override
  Future<void> signIn({required String email, required String password}) async {}

  @override
  Future<void> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {}

  @override
  Future<void> signOut() async {
    signedOut = true;
    _currentUser = null;
  }

  @override
  Future<void> resetPassword({required String email}) async {}

  @override
  Future<void> signInWithGoogle({String? redirectTo}) async {}

  @override
  Future<void> exchangeCodeOrUrl(String urlOrCode) async {}
}

Widget _wrap(Widget child, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: [
      profileDataProvider.overrideWith((ref) => Future.value({'full_name': 'Alex Scholar'})),
      ...overrides,
    ],
    child: MaterialApp(
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    LocalDbService.instance.setCustomPathForTesting(inMemoryDatabasePath);
  });

  tearDownAll(() async {
    await LocalDbService.instance.closeForTesting();
  });

  group('Logout & Session Management Tests', () {
    late MockAuthRepository mockAuthRepo;

    setUp(() {
      mockAuthRepo = MockAuthRepository();
    });

    test('AuthController signOut resets status and guest mode flag', () async {
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockAuthRepo),
        ],
      );

      final controller = container.read(authControllerProvider.notifier);

      // Start in guest mode
      controller.signInAsGuest();
      expect(container.read(guestModeProvider), true);
      expect(container.read(authControllerProvider).isAuthenticated, true);

      // Sign out
      await controller.signOut();

      expect(container.read(guestModeProvider), false);
      expect(container.read(authControllerProvider).isAuthenticated, false);
      expect(container.read(authControllerProvider).status, AuthStatus.unauthenticated);
      expect(mockAuthRepo.signedOut, true);
    });

    testWidgets('LogoutConfirmationDialog displays header, user identity, safety notice and buttons', (tester) async {
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => LogoutConfirmationDialog.show(ctx),
                  child: const Text('Open Dialog'),
                ),
              ),
            ),
          ),
          overrides: [
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
          ],
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      // Verify Title & Subtitle
      expect(find.text('Log Out of Study Vault'), findsOneWidget);
      expect(find.text('Are you sure you want to end your session?'), findsOneWidget);

      // Verify Safety Reassurance Box
      expect(
        find.text('Your study vault materials, notes, and academic structure remain safely preserved on this device.'),
        findsOneWidget,
      );

      // Verify Action Buttons
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Log Out'), findsOneWidget);

      // Tap Cancel -> Dialog dismisses cleanly
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Log Out of Study Vault'), findsNothing);
    });

    testWidgets('AccountSettingsScreen renders AppBar and full-width Log Out buttons', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const AccountSettingsScreen(),
          overrides: [
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Verify AppBar logout button
      expect(find.byTooltip('Log Out'), findsOneWidget);

      // Verify Log Out tile in Account section
      expect(find.text('Log Out of Study Vault'), findsOneWidget);

      // Tap AppBar Logout button to verify dialog opens
      await tester.tap(find.byTooltip('Log Out'));
      await tester.pumpAndSettle();
      expect(find.text('Are you sure you want to end your session?'), findsOneWidget);
    });

    testWidgets('DashboardAcademicHeader 1-tap avatar opens Profile Hub containing Log Out', (tester) async {
      const state = DashboardState(
        userFullName: 'Alex Scholar',
        workspaces: [],
      );

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Scaffold(
              body: DashboardAcademicHeader(
                state: state,
                onWorkspaceSelected: (_) {},
                onPeriodSelected: (_) {},
              ),
            ),
          ),
          GoRoute(
            path: '/profile',
            builder: (_, _) => const Scaffold(
              body: Center(child: Text('Profile Hub')),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profileDataProvider.overrideWith((ref) => Future.value({'full_name': 'Alex Scholar'})),
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      final avatarButton = find.byTooltip('Profile & Study Spaces');
      expect(avatarButton, findsOneWidget);

      await tester.tap(avatarButton);
      await tester.pumpAndSettle();

      expect(find.text('Profile Hub'), findsOneWidget);
    });
  });
}
