import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import '../../data/repositories/home_layout_repository.dart';
import '../../domain/models/home_layout_config.dart';

final homeLayoutRepositoryProvider = Provider<HomeLayoutRepository>((ref) {
  return HomeLayoutRepository();
});

class HomeCustomizationNotifier extends StateNotifier<HomeLayoutConfig> {
  final HomeLayoutRepository _repo;
  final String _userId;
  final String? _workspaceId;
  final String? _educationLevel;

  HomeCustomizationNotifier({
    required this._repo,
    required this._userId,
    this._workspaceId,
    this._educationLevel,
  }) : super(const HomeLayoutConfig()) {
    _load();
  }

  Future<void> _load() async {
    final loaded = await _repo.loadConfig(
      userId: _userId,
      workspaceId: _workspaceId,
      fallbackEducationLevel: _educationLevel,
    );
    if (mounted) state = loaded;
  }

  Future<void> _save(HomeLayoutConfig next) async {
    state = next;
    await _repo.saveConfig(
      userId: _userId,
      workspaceId: _workspaceId,
      config: next,
    );
  }

  Future<void> applyPreset(HomePreset preset) async {
    final next = HomeLayoutConfig.forPreset(
      preset,
      pinnedSubjectIds: state.pinnedSubjectIds,
    );
    await _save(next);
  }

  Future<void> setDensity(HomeCardDensity density) async {
    await _save(state.copyWith(density: density));
  }

  Future<void> setHeaderStyle(HomeHeaderStyle style) async {
    await _save(state.copyWith(headerStyle: style));
  }

  Future<void> setShowGreeting(bool show) async {
    await _save(state.copyWith(showGreeting: show));
  }

  Future<void> setShowSyncDot(bool show) async {
    await _save(state.copyWith(showSyncDot: show));
  }

  Future<void> setShowWorkspacePill(bool show) async {
    await _save(state.copyWith(showWorkspacePill: show));
  }

  Future<void> setAutoHideEmpty(bool autoHide) async {
    await _save(state.copyWith(autoHideEmpty: autoHide));
  }

  Future<void> toggleWidgetVisibility(HomeWidgetId widgetId) async {
    final hidden = Set<HomeWidgetId>.from(state.hiddenWidgets);
    if (hidden.contains(widgetId)) {
      hidden.remove(widgetId);
    } else {
      hidden.add(widgetId);
    }
    await _save(state.copyWith(
      preset: HomePreset.custom,
      hiddenWidgets: hidden,
    ));
  }

  Future<void> reorderWidgets(int oldIndex, int newIndex) async {
    final list = List<HomeWidgetId>.from(state.orderedWidgets);
    if (oldIndex < 0 || oldIndex >= list.length || newIndex < 0 || newIndex >= list.length) {
      return;
    }
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);
    await _save(state.copyWith(
      preset: HomePreset.custom,
      orderedWidgets: list,
    ));
  }

  Future<void> togglePinnedSubject(String subjectId) async {
    final pinned = List<String>.from(state.pinnedSubjectIds);
    if (pinned.contains(subjectId)) {
      pinned.remove(subjectId);
    } else {
      pinned.add(subjectId);
    }
    await _save(state.copyWith(pinnedSubjectIds: pinned));
  }

  Future<void> toggleQuickAction(QuickActionId actionId) async {
    final list = List<QuickActionId>.from(state.pinnedQuickActions);
    if (list.contains(actionId)) {
      if (list.length <= 1) return; // Keep at least one action visible
      list.remove(actionId);
    } else {
      list.add(actionId);
    }
    await _save(state.copyWith(
      preset: HomePreset.custom,
      pinnedQuickActions: list,
    ));
  }

  Future<void> reorderQuickActions(int oldIndex, int newIndex) async {
    final list = List<QuickActionId>.from(state.pinnedQuickActions);
    if (oldIndex < 0 || oldIndex >= list.length || newIndex < 0 || newIndex >= list.length) {
      return;
    }
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);
    await _save(state.copyWith(
      preset: HomePreset.custom,
      pinnedQuickActions: list,
    ));
  }

  Future<void> resetToDefault() async {
    await _repo.resetToPreset(
      userId: _userId,
      workspaceId: _workspaceId,
      preset: HomePreset.college,
    );
    await _load();
  }
}

final homeCustomizationProvider =
    StateNotifierProvider<HomeCustomizationNotifier, HomeLayoutConfig>((ref) {
  final repo = ref.watch(homeLayoutRepositoryProvider);
  final userId = ref.watch(authControllerProvider.select((s) => s.userId ?? 'guest'));
  final ws = ref.watch(academicWorkspaceProvider.select((s) => s.activeWorkspace));
  final profile = ref.watch(academicWorkspaceProvider.select((s) => s.academicProfile));
  final level = (profile?['education_level'] as String?) ?? ws?.purpose.id;
  return HomeCustomizationNotifier(
    repo: repo,
    userId: userId,
    workspaceId: ws?.id,
    educationLevel: level,
  );
});
