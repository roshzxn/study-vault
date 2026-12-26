import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/core/utils/permission_utils.dart';
import 'package:study_vault/features/vault/domain/models/models.dart';
import 'package:study_vault/features/vault/domain/models/vault_preferences.dart';
import 'package:study_vault/features/vault/presentation/providers/vault_preferences_provider.dart';
import 'package:study_vault/features/vault/presentation/providers/vault_provider.dart';
import 'package:study_vault/features/vault/presentation/screens/vault_screen.dart';
import 'package:study_vault/features/vault/presentation/widgets/customize_vault_sheet.dart';
import 'package:study_vault/features/vault/presentation/widgets/folder_card.dart';
import 'package:study_vault/features/vault/presentation/widgets/material_card.dart';
import 'package:study_vault/features/vault/presentation/widgets/material_list_row.dart';

class _FakeVaultNotifier extends StateNotifier<VaultState>
    implements VaultNotifier {
  _FakeVaultNotifier(super.state, Ref ref) {
    ref.listen<VaultPreferences>(vaultPreferencesProvider, (previous, next) {
      if (mounted && previous?.layout != next.layout) {
        state = state.copyWith(
          isGridView: next.layout == VaultViewLayout.grid,
          viewLayout: next.layout,
        );
      }
    });
  }

  @override
  void setTab(VaultTab tab) {
    state = state.copyWith(activeTab: tab);
  }

  @override
  void setSort(MaterialSortOption sort) {
    state = state.copyWith(sortOption: sort);
  }

  @override
  void setGridMode(bool isGrid) {
    final nextLayout = isGrid
        ? VaultViewLayout.grid
        : (state.viewLayout == VaultViewLayout.compact
            ? VaultViewLayout.compact
            : VaultViewLayout.list);
    state = state.copyWith(isGridView: isGrid, viewLayout: nextLayout);
  }

  @override
  void setViewLayout(VaultViewLayout layout) {
    state = state.copyWith(
      isGridView: layout == VaultViewLayout.grid,
      viewLayout: layout,
    );
  }

  @override
  void toggleViewMode() {
    final nextLayout = switch (state.viewLayout) {
      VaultViewLayout.list => VaultViewLayout.grid,
      VaultViewLayout.grid => VaultViewLayout.compact,
      VaultViewLayout.compact => VaultViewLayout.list,
    };
    setViewLayout(nextLayout);
  }

  @override
  Future<void> loadData() async {}

  @override
  Future<void> markOpened(String id) async {}

  @override
  void toggleBulkMode() {
    state = state.copyWith(isBulkSelectionMode: !state.isBulkSelectionMode);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleTime = DateTime.now().subtract(const Duration(hours: 2));
  final sampleMaterial = MaterialItem(
    id: 'mat_custom_1',
    userId: 'user_1',
    title: 'Operating Systems Unit 3 Notes',
    type: VaultMaterialType.pdf,
    subjectName: 'Operating Systems',
    fileSize: 2 * 1024 * 1024,
    indexingStatus: 'INDEXED',
    labels: [
      VaultLabel(
        id: 'lbl_1',
        userId: 'user_1',
        name: 'Exam Prep',
        colorHex: '#5B5BD6',
        createdAt: sampleTime,
      ),
    ],
    createdAt: sampleTime,
    updatedAt: sampleTime,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('VaultPreferences model & notifier', () {
    test('defaults match expected initial configuration', () {
      const prefs = VaultPreferences();
      expect(prefs.layout, VaultViewLayout.list);
      expect(prefs.gridColumns, 2);
      expect(prefs.defaultTab, VaultTab.all);
      expect(prefs.defaultSort, MaterialSortOption.recentlyUpdated);
      expect(prefs.showSubjectMeta, isTrue);
      expect(prefs.showFileSize, isTrue);
      expect(prefs.showModifiedDate, isTrue);
      expect(prefs.showTags, isTrue);
      expect(prefs.showFilterChips, isTrue);
      expect(prefs.orderedVisibleTabs, VaultTab.values);
    });

    test('JSON round-trip preserves every preference field', () {
      const original = VaultPreferences(
        layout: VaultViewLayout.compact,
        gridColumns: 3,
        defaultTab: VaultTab.favorites,
        visibleTabs: {VaultTab.all, VaultTab.favorites, VaultTab.folders},
        defaultSort: MaterialSortOption.nameAsc,
        showSubjectMeta: false,
        showFileSize: false,
        showModifiedDate: true,
        showTags: false,
        showFilterChips: false,
      );

      final restored = VaultPreferences.fromJsonString(original.toJsonString());
      expect(restored.layout, VaultViewLayout.compact);
      expect(restored.gridColumns, 3);
      expect(restored.defaultTab, VaultTab.favorites);
      expect(
        restored.orderedVisibleTabs,
        [VaultTab.all, VaultTab.folders, VaultTab.favorites],
      );
      expect(restored.defaultSort, MaterialSortOption.nameAsc);
      expect(restored.showSubjectMeta, isFalse);
      expect(restored.showFileSize, isFalse);
      expect(restored.showModifiedDate, isTrue);
      expect(restored.showTags, isFalse);
      expect(restored.showFilterChips, isFalse);
    });

    test('clamps gridColumns, keeps All tab visible, and handles malformed JSON', () {
      final clampedHigh = VaultPreferences.fromJsonString(
        '{"layout":"grid","gridColumns":9,"visibleTabs":["favorites"]}',
      );
      expect(clampedHigh.gridColumns, 3);
      expect(clampedHigh.orderedVisibleTabs, contains(VaultTab.all));
      expect(clampedHigh.orderedVisibleTabs, contains(VaultTab.favorites));

      final clampedLow = const VaultPreferences().copyWith(gridColumns: 0);
      expect(clampedLow.gridColumns, 1);

      final fallback = VaultPreferences.fromJsonString('not-valid-json');
      expect(fallback.layout, VaultViewLayout.list);
      expect(fallback.gridColumns, 2);
      expect(fallback.defaultTab, VaultTab.all);
    });

    test('VaultPreferencesNotifier persists updates and resets cleanly', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(vaultPreferencesProvider.notifier);
      await notifier.setLayout(VaultViewLayout.grid);
      await notifier.setGridColumns(3);
      await notifier.setShowTags(false);
      await notifier.toggleTabVisibility(VaultTab.downloads);

      final stored = await SharedPreferences.getInstance();
      final raw = stored.getString('sv_vault_prefs_v1');
      expect(raw, isNotNull);

      final reloaded = VaultPreferences.fromJsonString(raw);
      expect(reloaded.layout, VaultViewLayout.grid);
      expect(reloaded.gridColumns, 3);
      expect(reloaded.showTags, isFalse);
      expect(reloaded.visibleTabs, isNot(contains(VaultTab.downloads)));

      await notifier.resetAll();
      final afterReset = container.read(vaultPreferencesProvider);
      expect(afterReset.layout, VaultViewLayout.list);
      expect(afterReset.showTags, isTrue);
      expect(stored.getString('sv_vault_prefs_v1'), isNull);
    });
  });

  group('CustomizeVaultSheet', () {
    testWidgets('renders sections, reveals Grid Columns in Grid mode, and resets', (tester) async {
      tester.view.physicalSize = const Size(360, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final container = ProviderContainer(
        overrides: [
          vaultProvider.overrideWith(
            (ref) => _FakeVaultNotifier(VaultState(materials: [sampleMaterial]), ref),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () => CustomizeVaultSheet.show(ctx),
                    child: const Text('Open Sheet'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      expect(find.text('Customize Vault'), findsOneWidget);
      expect(find.text('VIEW LAYOUT'), findsOneWidget);
      expect(find.text('GRID COLUMNS'), findsNothing);
      expect(find.text('DEFAULT TAB'), findsOneWidget);
      expect(find.text('DEFAULT SORT ORDER'), findsOneWidget);
      expect(find.text('VISIBLE TABS'), findsOneWidget);
      expect(find.text('CARD DETAILS'), findsOneWidget);

      await tester.tap(find.text('Grid'));
      await tester.pumpAndSettle();
      expect(find.text('GRID COLUMNS'), findsOneWidget);
      expect(container.read(vaultPreferencesProvider).layout, VaultViewLayout.grid);
      expect(container.read(vaultProvider).isGridView, isTrue);

      await tester.tap(find.text('3 Cols'));
      await tester.pumpAndSettle();
      expect(container.read(vaultPreferencesProvider).gridColumns, 3);

      await tester.tap(find.text('Compact'));
      await tester.pumpAndSettle();
      expect(find.text('GRID COLUMNS'), findsNothing);
      expect(container.read(vaultPreferencesProvider).layout, VaultViewLayout.compact);
      expect(container.read(vaultProvider).viewLayout, VaultViewLayout.compact);

      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(container.read(vaultPreferencesProvider).layout, VaultViewLayout.list);
      expect(container.read(vaultPreferencesProvider).gridColumns, 2);
      expect(tester.takeException(), isNull);
    });
  });

  group('VaultScreen layout toggling & customization wiring', () {
    testWidgets('cycles List -> Grid -> Compact and honors CustomizeVaultSheet toggles', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final container = ProviderContainer(
        overrides: [
          vaultProvider.overrideWith(
            (ref) => _FakeVaultNotifier(
              VaultState(
                materials: [sampleMaterial],
                isGridView: false,
                viewLayout: VaultViewLayout.list,
              ),
              ref,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      for (final theme in [AppTheme.darkTheme, AppTheme.lightTheme]) {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: PersonalizationScope(
              personalization: const AppPersonalization(accent: AppAccentPreset.emerald),
              child: MaterialApp(
                theme: theme,
                home: const AppGlassBackdrop(child: VaultScreen()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Starts in List mode
        expect(find.byType(MaterialListRow), findsOneWidget);
        expect(tester.widget<MaterialListRow>(find.byType(MaterialListRow)).isCompact, isFalse);
        expect(find.byType(MaterialCard), findsNothing);

        // Tap view pill: List -> Grid
        await tester.tap(find.byTooltip('Switch to Grid view'));
        await tester.pumpAndSettle();
        expect(find.byType(MaterialCard), findsOneWidget);
        expect(find.byType(MaterialListRow), findsNothing);

        // Tap view pill: Grid -> Compact
        await tester.tap(find.byTooltip('Switch to Compact view'));
        await tester.pumpAndSettle();
        expect(find.byType(MaterialListRow), findsOneWidget);
        expect(tester.widget<MaterialListRow>(find.byType(MaterialListRow)).isCompact, isTrue);

        // Cycle back to List for next theme pass
        await tester.tap(find.byTooltip('Switch to List view'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // Open CustomizeVaultSheet from tune button in header
      await tester.tap(find.byTooltip('Customize Vault'));
      await tester.pumpAndSettle();
      expect(find.text('Customize Vault'), findsOneWidget);

      // Hide filter bar & dismiss
      final filterSwitch = find.widgetWithText(SwitchListTile, 'Show Filter & Sort Bar');
      await tester.ensureVisible(filterSwitch);
      await tester.tap(filterSwitch);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Done Customizing'));
      await tester.pumpAndSettle();
      expect(find.text('Filter'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('FolderCard, MaterialCard, MaterialListRow & PermissionUtils', () {
    testWidgets('FolderCard uses AppCard without flat black shadow', (tester) async {
      final folder = VaultFolder(
        id: 'f_1',
        userId: 'user_1',
        name: 'Distributed Systems',
        materialCount: 4,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await tester.pumpWidget(
        PersonalizationScope(
          personalization: const AppPersonalization(accent: AppAccentPreset.rose),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(body: FolderCard(folder: folder, onTap: () {})),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppCard), findsOneWidget);
      expect(find.text('Distributed Systems'), findsOneWidget);
      expect(find.text('4 materials'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('MaterialCard & MaterialListRow respect metadata visibility toggles', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  height: 200,
                  child: MaterialCard(
                    material: sampleMaterial,
                    showSubjectMeta: false,
                    showFileSize: false,
                    showModifiedDate: false,
                    showTags: false,
                  ),
                ),
                MaterialListRow(
                  material: sampleMaterial,
                  showSubjectMeta: false,
                  showFileSize: false,
                  showModifiedDate: false,
                  showTags: false,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Exam Prep'), findsNothing);
      expect(find.textContaining('2.0 MB'), findsNothing);
      expect(find.textContaining('Operating Systems ·'), findsNothing);
      expect(find.textContaining('Updated '), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PermissionUtils rationale dialog renders AppModal instead of AlertDialog', (tester) async {
      var openedSettings = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => PermissionUtils.showPermissionRationaleDialog(
                  context: ctx,
                  title: 'Storage Permission',
                  message: 'Needed to import PDFs.',
                  onOpenSettings: () => openedSettings = true,
                ),
                child: const Text('Show Rationale'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Rationale'));
      await tester.pumpAndSettle();

      expect(find.byType(AppModal), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);

      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();
      expect(openedSettings, isTrue);
    });
  });
}
