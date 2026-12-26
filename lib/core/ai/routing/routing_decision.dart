enum LlmProvider { gemini, claude, openSource }

/// Represents an auto-routing engine decision for an incoming AI request.
class RoutingDecision {
  final LlmProvider provider;
  final String model;
  final String rationale;
  final bool isFallback;

  const RoutingDecision({
    required this.provider,
    required this.model,
    required this.rationale,
    this.isFallback = false,
  });

  RoutingDecision copyWith({
    LlmProvider? provider,
    String? model,
    String? rationale,
    bool? isFallback,
  }) {
    return RoutingDecision(
      provider: provider ?? this.provider,
      model: model ?? this.model,
      rationale: rationale ?? this.rationale,
      isFallback: isFallback ?? this.isFallback,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoutingDecision &&
          runtimeType == other.runtimeType &&
          provider == other.provider &&
          model == other.model &&
          rationale == other.rationale &&
          isFallback == other.isFallback;

  @override
  int get hashCode =>
      provider.hashCode ^
      model.hashCode ^
      rationale.hashCode ^
      isFallback.hashCode;

  @override
  String toString() =>
      'RoutingDecision(provider: $provider, model: $model, rationale: "$rationale", isFallback: $isFallback)';
}
