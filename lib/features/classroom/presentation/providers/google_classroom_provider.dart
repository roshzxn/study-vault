import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/config/google_classroom_config.dart';
import 'package:study_vault/core/providers/ai_providers.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:study_vault/features/classroom/data/services/google_classroom_auth_service.dart';
import 'package:study_vault/features/classroom/data/services/google_classroom_sync_service.dart';
import 'package:study_vault/features/classroom/domain/models/classroom_attachment.dart';
import 'package:study_vault/features/classroom/presentation/providers/classroom_providers.dart';
import 'package:study_vault/features/tasks/presentation/providers/tasks_provider.dart';
import 'package:study_vault/features/vault/presentation/providers/vault_provider.dart';

class GoogleClassroomState {
  final bool isConnected;
  final bool isConnecting;
  final bool isSyncing;
  final String? connectedEmail;
  final DateTime? lastSyncedAt;
  final bool hasDriveScope;
  final bool includeArchived;
  final bool autoCreateSubjects;
  final String webClientId;
  final String? lastSummary;
  final String? errorMessage;
  final List<String> warnings;
  final Set<String> downloadingAttachmentIds;

  const GoogleClassroomState({
    this.isConnected = false,
    this.isConnecting = false,
    this.isSyncing = false,
    this.connectedEmail,
    this.lastSyncedAt,
    this.hasDriveScope = false,
    this.includeArchived = false,
    this.autoCreateSubjects = true,
    this.webClientId = '',
    this.lastSummary,
    this.errorMessage,
    this.warnings = const [],
    this.downloadingAttachmentIds = const {},
  });

  bool isDownloading(String attachmentId) =>
      downloadingAttachmentIds.contains(attachmentId);

  GoogleClassroomState copyWith({
    bool? isConnected,
    bool? isConnecting,
    bool? isSyncing,
    String? connectedEmail,
    DateTime? lastSyncedAt,
    bool? hasDriveScope,
    bool? includeArchived,
    bool? autoCreateSubjects,
    String? webClientId,
    String? lastSummary,
    String? errorMessage,
    List<String>? warnings,
    Set<String>? downloadingAttachmentIds,
    bool clearConnected = false,
    bool clearError = false,
    bool clearSummary = false,
  }) {
    return GoogleClassroomState(
      isConnected: isConnected ?? this.isConnected,
      isConnecting: isConnecting ?? this.isConnecting,
      isSyncing: isSyncing ?? this.isSyncing,
      connectedEmail:
          clearConnected ? null : (connectedEmail ?? this.connectedEmail),
      lastSyncedAt: clearConnected ? null : (lastSyncedAt ?? this.lastSyncedAt),
      hasDriveScope:
          clearConnected ? false : (hasDriveScope ?? this.hasDriveScope),
      includeArchived: includeArchived ?? this.includeArchived,
      autoCreateSubjects: autoCreateSubjects ?? this.autoCreateSubjects,
      webClientId: webClientId ?? this.webClientId,
      lastSummary: clearSummary ? null : (lastSummary ?? this.lastSummary),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      warnings: warnings ?? this.warnings,
      downloadingAttachmentIds:
          downloadingAttachmentIds ?? this.downloadingAttachmentIds,
    );
  }
}

final googleClassroomAuthServiceProvider =
    Provider<GoogleClassroomAuthService>((ref) {
  return GoogleClassroomAuthService();
});

final googleClassroomSyncServiceProvider =
    Provider<GoogleClassroomSyncService>((ref) {
  final auth = ref.watch(googleClassroomAuthServiceProvider);
  return GoogleClassroomSyncService(
    authService: auth,
    onMaterialDownloaded: (materialId) async {
      try {
        final orchestrator = ref.read(aiOrchestratorProvider);
        await orchestrator.indexMaterial(materialId);
      } catch (e) {
        debugPrint('[GoogleClassroomProvider] Indexing deferred: $e');
      }
    },
  );
});

class GoogleClassroomController extends StateNotifier<GoogleClassroomState> {
  final GoogleClassroomAuthService _auth;
  final GoogleClassroomSyncService _sync;
  final Ref _ref;

  GoogleClassroomController(this._auth, this._sync, this._ref)
      : super(const GoogleClassroomState()) {
    loadState();
  }

  Future<void> loadState() async {
    final email = await _auth.getConnectedEmail();
    final lastSynced = await _auth.getLastSyncedAt();
    final hasDrive = await _auth.hasDriveAccess();
    final includeArchived = await GoogleClassroomConfig.getIncludeArchived();
    final autoCreate = await GoogleClassroomConfig.getAutoCreateSubjects();
    final clientId = await GoogleClassroomConfig.getWebClientId();

    if (!mounted) return;
    state = state.copyWith(
      isConnected: email != null && email.isNotEmpty,
      connectedEmail: email,
      lastSyncedAt: lastSynced,
      hasDriveScope: hasDrive,
      includeArchived: includeArchived,
      autoCreateSubjects: autoCreate,
      webClientId: clientId,
    );
  }

  Future<void> saveWebClientId(String clientId) async {
    await GoogleClassroomConfig.saveWebClientId(clientId);
    if (!mounted) return;
    state = state.copyWith(webClientId: clientId.trim(), clearError: true);
  }

  Future<void> setIncludeArchived(bool value) async {
    await GoogleClassroomConfig.setIncludeArchived(value);
    if (!mounted) return;
    state = state.copyWith(includeArchived: value);
  }

  Future<void> setAutoCreateSubjects(bool value) async {
    await GoogleClassroomConfig.setAutoCreateSubjects(value);
    if (!mounted) return;
    state = state.copyWith(autoCreateSubjects: value);
  }

  Future<bool> connectAndSync() async {
    state = state.copyWith(
      isConnecting: true,
      clearError: true,
      clearSummary: true,
    );
    try {
      final email = await _auth.connect();
      if (!mounted) return false;
      state = state.copyWith(
        isConnected: true,
        isConnecting: false,
        connectedEmail: email,
      );
      return await syncNow(promptIfNeeded: true);
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        isConnecting: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  Future<bool> syncNow({bool promptIfNeeded = true}) async {
    if (state.isSyncing) return false;
    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final userId =
          _ref.read(authControllerProvider.select((s) => s.userId ?? 'guest'));
      final ws = _ref.read(
        academicWorkspaceProvider.select((s) => s.activeWorkspace),
      );
      final period = _ref.read(
        academicWorkspaceProvider
            .select((s) => s.selectedPeriod ?? s.currentPeriod),
      );

      final result = await _sync.syncAll(
        userId: userId,
        workspaceId: ws?.id,
        academicPeriodId: period?.id,
        promptIfNeeded: promptIfNeeded,
      );

      _refreshDependentProviders();

      if (!mounted) return true;
      state = state.copyWith(
        isConnected: true,
        isSyncing: false,
        lastSyncedAt: result.syncedAt,
        lastSummary: result.toSummaryText(),
        warnings: result.warnings,
      );
      return true;
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        isSyncing: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  Future<String?> downloadAttachment({
    required ClassroomAttachment attachment,
    required String classroomId,
    String? itemId,
    String? announcementId,
    String? subjectId,
  }) async {
    if (state.isDownloading(attachment.id)) return null;
    final nextSet = {...state.downloadingAttachmentIds, attachment.id};
    state = state.copyWith(downloadingAttachmentIds: nextSet, clearError: true);

    try {
      final userId =
          _ref.read(authControllerProvider.select((s) => s.userId ?? 'guest'));
      final ws = _ref.read(
        academicWorkspaceProvider.select((s) => s.activeWorkspace),
      );
      final period = _ref.read(
        academicWorkspaceProvider
            .select((s) => s.selectedPeriod ?? s.currentPeriod),
      );

      final materialId = await _sync.downloadAttachmentToVault(
        attachment: attachment,
        userId: userId,
        classroomId: classroomId,
        itemId: itemId,
        announcementId: announcementId,
        workspaceId: ws?.id,
        academicPeriodId: period?.id,
        subjectId: subjectId,
      );

      final hasDrive = await _auth.hasDriveAccess();
      _ref.invalidate(classroomDetailProvider(classroomId));
      _ref.invalidate(vaultProvider);

      if (!mounted) return materialId;
      state = state.copyWith(
        hasDriveScope: hasDrive,
        downloadingAttachmentIds: {
          ...state.downloadingAttachmentIds,
        }..remove(attachment.id),
      );
      return materialId;
    } catch (e) {
      if (!mounted) return null;
      state = state.copyWith(
        errorMessage: e.toString(),
        downloadingAttachmentIds: {
          ...state.downloadingAttachmentIds,
        }..remove(attachment.id),
      );
      return null;
    }
  }

  Future<void> disconnect() async {
    await _auth.disconnect();
    if (!mounted) return;
    state = state.copyWith(
      isConnected: false,
      isConnecting: false,
      isSyncing: false,
      clearConnected: true,
      clearSummary: true,
      clearError: true,
      warnings: const [],
    );
  }

  void _refreshDependentProviders() {
    try {
      _ref.read(classroomListProvider.notifier).loadClassrooms();
      _ref.read(tasksProvider.notifier).loadTasks();
      _ref.invalidate(academicWorkspaceProvider);
      _ref.invalidate(vaultProvider);
    } catch (e) {
      debugPrint('[GoogleClassroomProvider] Provider refresh note: $e');
    }
  }
}

final googleClassroomProvider =
    StateNotifierProvider<GoogleClassroomController, GoogleClassroomState>(
        (ref) {
  final auth = ref.watch(googleClassroomAuthServiceProvider);
  final sync = ref.watch(googleClassroomSyncServiceProvider);
  return GoogleClassroomController(auth, sync, ref);
});
