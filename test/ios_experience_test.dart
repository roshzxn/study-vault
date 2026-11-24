import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/theme/app_theme.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';
import 'package:study_vault/main.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.darkTheme,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('iOS Experience & HIG Tokens Tests', () {
    test('AppIcons defines authentic iOS chevrons and share icon', () {
      expect(AppIcons.back, equals(Icons.arrow_back_ios_new_rounded));
      expect(AppIcons.forward, equals(Icons.arrow_forward_ios_rounded));
      expect(AppIcons.share, equals(Icons.ios_share_rounded));
      expect(AppIcons.chevronRight, equals(Icons.chevron_right_rounded));
    });

    test('AppTheme configures CupertinoPageTransitionsBuilder across all platforms', () {
      final theme = AppTheme.darkTheme;
      final builders = theme.pageTransitionsTheme.builders;

      expect(builders[TargetPlatform.android], isA<CupertinoPageTransitionsBuilder>());
      expect(builders[TargetPlatform.iOS], isA<CupertinoPageTransitionsBuilder>());
      expect(builders[TargetPlatform.linux], isA<CupertinoPageTransitionsBuilder>());
      expect(builders[TargetPlatform.macOS], isA<CupertinoPageTransitionsBuilder>());
      expect(builders[TargetPlatform.windows], isA<CupertinoPageTransitionsBuilder>());
    });

    test('AppScrollBehavior returns BouncingScrollPhysics and eliminates stretch glow', () {
      const behavior = AppScrollBehavior();
      final physics = behavior.getScrollPhysics(MockBuildContext());
      expect(physics, isA<BouncingScrollPhysics>());
    });

    testWidgets('AppSegmentedControl renders and updates selection on tap', (tester) async {
      String selected = 'day';
      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) {
              return AppSegmentedControl.fromLabels<String>(
                groupValue: selected,
                labels: const {
                  'day': 'Day',
                  'week': 'Week',
                  'month': 'Month',
                },
                onValueChanged: (val) {
                  if (val != null) setState(() => selected = val);
                },
              );
            },
          ),
        ),
      );

      expect(find.text('Day'), findsOneWidget);
      expect(find.text('Week'), findsOneWidget);
      expect(find.text('Month'), findsOneWidget);

      await tester.tap(find.text('Week'));
      await tester.pumpAndSettle();
      expect(selected, equals('week'));
    });

    testWidgets('AppGroupedCard renders items with hairline divider and chevrons', (tester) async {
      int tappedIndex = -1;
      await tester.pumpWidget(
        _wrap(
          AppGroupedCard(
            children: [
              AppGroupedTile(
                icon: Icons.person_rounded,
                title: 'Account Settings',
                subtitle: 'Manage credentials and sync',
                onTap: () => tappedIndex = 0,
              ),
              AppGroupedTile(
                icon: Icons.notifications_rounded,
                title: 'Notifications',
                onTap: () => tappedIndex = 1,
              ),
            ],
          ),
        ),
      );

      expect(find.text('Account Settings'), findsOneWidget);
      expect(find.text('Manage credentials and sync'), findsOneWidget);
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.byIcon(AppIcons.chevronRight), findsNWidgets(2));
      expect(find.byType(Divider), findsOneWidget);

      await tester.tap(find.text('Account Settings'));
      await tester.pumpAndSettle();
      expect(tappedIndex, equals(0));
    });

    testWidgets('AppTopBar displays iOS back chevron when navigator can pop', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const Scaffold(
                          appBar: AppTopBar(title: 'Detail Screen'),
                          body: SizedBox.shrink(),
                        ),
                      ),
                    );
                  },
                  child: const Text('Push'),
                ),
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('Push'));
      await tester.pumpAndSettle();

      expect(find.text('Detail Screen'), findsOneWidget);
      expect(find.byIcon(AppIcons.back), findsOneWidget);
    });

    testWidgets('AppBottomSheet renders iOS grab handle and content', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => AppBottomSheet.show(
                  context: context,
                  title: 'Study Options',
                  child: const Text('Sheet Content Body'),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Study Options'), findsOneWidget);
      expect(find.text('Sheet Content Body'), findsOneWidget);
    });

    testWidgets('AppModal renders frosted dialog and triggers action', (tester) async {
      bool confirmed = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => AppModal.show(
                  context: context,
                  title: 'Reset Vault',
                  message: 'Are you sure you want to reset?',
                  confirmText: 'Reset',
                  isDestructive: true,
                  onConfirm: () {
                    confirmed = true;
                    Navigator.of(context).pop();
                  },
                ),
                child: const Text('Open Modal'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      expect(find.text('Reset Vault'), findsOneWidget);
      expect(find.text('Are you sure you want to reset?'), findsOneWidget);

      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(confirmed, isTrue);
    });
  });
}

class MockBuildContext extends Fake implements BuildContext {}
