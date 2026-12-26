import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault/core/ai/ai_config.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/claude_llm_service.dart';
import 'package:study_vault/core/ai/llm_service.dart';
import 'package:study_vault/core/ai/unified_smart_llm_service.dart';
import 'package:study_vault/core/services/connectivity_service.dart';
import 'package:study_vault/features/sync/data/services/sync_engine.dart';
import 'package:study_vault/features/sync/data/services/remote_sync_service.dart';
import 'package:study_vault/features/sync/data/repositories/outbox_repository.dart';
import 'package:study_vault/features/sync/domain/models/outbox_operation.dart';

class FakeRemoteSyncService implements RemoteSyncService {
  @override
  Future<void> pushEntity({
    required String entityType,
    required OutboxOperationType operation,
    required String entityId,
    required Map<String, dynamic> payload,
  }) async {}

  @override
  Future<({String storagePath, String? remoteUrl})> uploadMaterialFile({
    required String userId,
    required String materialId,
    required File file,
    required String fileName,
  }) async {
    return (storagePath: 'test/path', remoteUrl: 'https://example.com/test');
  }

  @override
  Future<List<int>> downloadMaterialFile({
    required String storagePath,
  }) async {
    return [];
  }

  @override
  Future<List<Map<String, dynamic>>> pullEntities({
    required String entityType,
    required String userId,
    DateTime? since,
  }) async {
    return [];
  }
}

class FakeConnectivityService implements ConnectivityService {
  final _controller = StreamController<NetworkStatus>.broadcast();

  @override
  Stream<NetworkStatus> get onStatusChanged => _controller.stream;

  @override
  Future<NetworkStatus> checkStatus() async => NetworkStatus.online;

  @override
  void setOverrideStatusForTesting(NetworkStatus? status) {}

  void emit(NetworkStatus status) => _controller.add(status);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Bug Fixes Verification Suite', () {
    test('AiConfig getSelectedModel defaults to autoModel for intelligent routing', () async {
      final selected = await AiConfig.getSelectedModel();
      expect(selected, equals('auto'));
    });

    test('UnifiedSmartLlmService resolveEngine respects saved model selection', () async {
      final unified = UnifiedSmartLlmService(
        geminiService: GeminiLlmService(),
        claudeService: ClaudeLlmService(),
      );

      await AiConfig.setApiKey('AIzaSyTest');
      await AiConfig.setClaudeApiKey('sk-ant-test');

      // Set explicit selection to Claude
      await AiConfig.setSelectedModel(AiConfig.claude35Sonnet);
      final resolvedClaude = await unified.resolveEngine(const AiRequest(
        mode: AiMode.tutor,
        userMessage: 'Regular study query',
      ));
      expect(resolvedClaude.provider, equals(LlmProvider.claude));
      expect(resolvedClaude.model, equals(AiConfig.claude35Sonnet));

      // Reset back to auto
      await AiConfig.setSelectedModel('auto');
      final resolvedAuto = await unified.resolveEngine(const AiRequest(
        mode: AiMode.tutor,
        userMessage: 'Regular study query',
      ));
      expect(resolvedAuto.provider, equals(LlmProvider.gemini));
    });

    test('SyncEngine triggers onNetworkReconnected when coming back online', () async {
      final fakeConn = FakeConnectivityService();
      final engine = SyncEngine(
        remoteService: FakeRemoteSyncService(),
        outboxRepo: OutboxRepository(),
        connectivityService: fakeConn,
      );

      bool reconnectedFired = false;
      engine.onNetworkReconnected = () {
        reconnectedFired = true;
      };

      // 1. Emit offline
      fakeConn.emit(NetworkStatus.offline);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(engine.state.isOnline, isFalse);
      expect(reconnectedFired, isFalse);

      // 2. Emit online -> should fire callback
      fakeConn.emit(NetworkStatus.online);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(engine.state.isOnline, isTrue);
      expect(reconnectedFired, isTrue);

      engine.dispose();
    });
  });
}
