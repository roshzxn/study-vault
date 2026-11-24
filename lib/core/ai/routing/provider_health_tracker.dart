import 'package:study_vault/core/ai/llm_service.dart';
import 'package:study_vault/core/ai/routing/routing_decision.dart';

enum ProviderStatus {
  healthy,
  degraded,
  coolingDown,
}

class ProviderHealthInfo {
  final LlmProvider provider;
  ProviderStatus status;
  DateTime? cooldownUntil;
  int consecutiveErrors;
  Duration? lastLatency;
  DateTime? lastSuccessAt;
  DateTime? lastFailureAt;
  String? lastError;

  ProviderHealthInfo({
    required this.provider,
    this.status = ProviderStatus.healthy,
    this.cooldownUntil,
    this.consecutiveErrors = 0,
    this.lastLatency,
    this.lastSuccessAt,
    this.lastFailureAt,
    this.lastError,
  });

  bool get isCoolingDown {
    if (cooldownUntil == null) return false;
    return DateTime.now().isBefore(cooldownUntil!);
  }
}

/// In-memory circuit breaker and health tracker for AI providers.
/// Automatically places failing or rate-limited providers into a 60-second cooldown
/// to eliminate repeated failure roundtrips for subsequent requests.
class ProviderHealthTracker {
  static final ProviderHealthTracker _instance = ProviderHealthTracker._internal();
  factory ProviderHealthTracker() => _instance;
  ProviderHealthTracker._internal();

  final Map<LlmProvider, ProviderHealthInfo> _healthMap = {};
  Duration defaultCooldown = const Duration(seconds: 60);

  ProviderHealthInfo _getOrCreate(LlmProvider provider) {
    return _healthMap.putIfAbsent(
      provider,
      () => ProviderHealthInfo(provider: provider),
    );
  }

  /// Returns true if the provider is currently healthy and not in cooldown.
  bool isHealthy(LlmProvider provider) {
    final info = _healthMap[provider];
    if (info == null) return true;
    if (info.isCoolingDown) {
      return false;
    }
    // Cooldown expired; return status to healthy if previously cooling down
    if (info.status == ProviderStatus.coolingDown) {
      info.status = ProviderStatus.healthy;
      info.cooldownUntil = null;
    }
    return true;
  }

  /// Records a successful LLM invocation, resetting error counters and clearing cooldowns.
  void recordSuccess(LlmProvider provider, Duration latency) {
    final info = _getOrCreate(provider);
    info.status = ProviderStatus.healthy;
    info.cooldownUntil = null;
    info.consecutiveErrors = 0;
    info.lastLatency = latency;
    info.lastSuccessAt = DateTime.now();
  }

  /// Records a provider failure. If the error is a rate limit (429), overload (503/529),
  /// timeout, or network error, puts the provider into a 60-second cooldown.
  void recordFailure(LlmProvider provider, Object error) {
    final info = _getOrCreate(provider);
    info.consecutiveErrors++;
    info.lastFailureAt = DateTime.now();
    info.lastError = error.toString();

    if (_shouldTriggerCircuitBreaker(error)) {
      info.status = ProviderStatus.coolingDown;
      info.cooldownUntil = DateTime.now().add(defaultCooldown);
    } else {
      info.status = ProviderStatus.degraded;
    }
  }

  /// Determines if an error triggers a circuit breaker cooldown.
  bool _shouldTriggerCircuitBreaker(Object error) {
    if (error is AiServiceException) {
      final code = error.code.toUpperCase();
      return code.contains('RATE_LIMIT') ||
          code.contains('QUOTA') ||
          code.contains('OVERLOAD') ||
          code.contains('TIMEOUT') ||
          code.contains('NETWORK_ERROR') ||
          code.contains('500') ||
          code.contains('502') ||
          code.contains('503') ||
          code.contains('504') ||
          code.contains('529') ||
          code.contains('429');
    }

    final str = error.toString().toLowerCase();
    return str.contains('429') ||
        str.contains('rate limit') ||
        str.contains('rate_limit') ||
        str.contains('quota') ||
        str.contains('overload') ||
        str.contains('timeout') ||
        str.contains('network') ||
        str.contains('socket') ||
        str.contains('connection refused') ||
        str.contains('500') ||
        str.contains('502') ||
        str.contains('503') ||
        str.contains('504') ||
        str.contains('529');
  }

  /// Resets health metrics for a specific provider, or all providers if null.
  void reset([LlmProvider? provider]) {
    if (provider != null) {
      _healthMap.remove(provider);
    } else {
      _healthMap.clear();
    }
  }

  /// Returns the remaining cooldown duration, or Duration.zero if not cooling down.
  Duration getRemainingCooldown(LlmProvider provider) {
    final info = _healthMap[provider];
    if (info == null || !info.isCoolingDown || info.cooldownUntil == null) {
      return Duration.zero;
    }
    final remaining = info.cooldownUntil!.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// Returns current status for inspection.
  ProviderStatus getStatus(LlmProvider provider) {
    if (!isHealthy(provider)) return ProviderStatus.coolingDown;
    return _healthMap[provider]?.status ?? ProviderStatus.healthy;
  }

  /// Returns consecutive error count.
  int getConsecutiveErrors(LlmProvider provider) {
    return _healthMap[provider]?.consecutiveErrors ?? 0;
  }
}
