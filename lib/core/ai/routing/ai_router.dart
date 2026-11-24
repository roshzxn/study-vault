import 'package:study_vault/core/ai/ai_config.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/routing/provider_health_tracker.dart';
import 'package:study_vault/core/ai/routing/routing_decision.dart';

/// Multi-Heuristic Auto-Router that intelligently routes study tasks across
/// Google Gemini, Anthropic Claude, and Open-Source / Local LLMs.
class AiRouter {
  final ProviderHealthTracker healthTracker;

  AiRouter({
    ProviderHealthTracker? healthTracker,
  }) : healthTracker = healthTracker ?? ProviderHealthTracker();

  /// Resolves the optimal provider and model for a given AI request by evaluating
  /// a multi-tier routing policy.
  Future<RoutingDecision> route(
    AiRequest request, {
    bool? hasGemini,
    bool? hasClaude,
    bool? hasOpenSource,
    bool? isBatterySaver,
    String? tokenBudget,
    String? researchDepth,
  }) async {
    final explicitModel =
        request.modelOverride ?? await AiConfig.getSelectedModel();

    // ------------------------------------------------------------------------
    // Tier 1: Explicit Model Override
    // ------------------------------------------------------------------------
    if (explicitModel.isNotEmpty && explicitModel != 'auto') {
      final targetProvider = _providerForModel(explicitModel);

      // Check if the explicitly requested provider is cooling down
      if (!healthTracker.isHealthy(targetProvider)) {
        final geminiOk = (hasGemini ?? (await AiConfig.getApiKey()).isNotEmpty) &&
            healthTracker.isHealthy(LlmProvider.gemini);
        final claudeOk =
            (hasClaude ?? (await AiConfig.getClaudeApiKey()).isNotEmpty) &&
                healthTracker.isHealthy(LlmProvider.claude);

        if (targetProvider == LlmProvider.claude && geminiOk) {
          return RoutingDecision(
            provider: LlmProvider.gemini,
            model: AiConfig.primaryModel,
            rationale:
                'Requested model ($explicitModel) is currently in cooldown; routed to healthy Gemini fallback.',
            isFallback: true,
          );
        } else if (targetProvider == LlmProvider.gemini && claudeOk) {
          return RoutingDecision(
            provider: LlmProvider.claude,
            model: AiConfig.claude35Sonnet,
            rationale:
                'Requested model ($explicitModel) is currently in cooldown; routed to healthy Claude fallback.',
            isFallback: true,
          );
        } else if (targetProvider != LlmProvider.openSource) {
          return RoutingDecision(
            provider: LlmProvider.openSource,
            model: AiConfig.gemma2_2b,
            rationale:
                'Requested cloud model ($explicitModel) is currently in cooldown and no alternative cloud provider is healthy; routed to open-source edge engine.',
            isFallback: true,
          );
        }
      }

      return RoutingDecision(
        provider: targetProvider,
        model: explicitModel,
        rationale: 'Honoring explicit user model selection: $explicitModel',
      );
    }

    // ------------------------------------------------------------------------
    // Tier 2: Credential & Health Pre-flight
    // ------------------------------------------------------------------------
    final geminiAvailable =
        hasGemini ?? (await AiConfig.getApiKey()).isNotEmpty;
    final claudeAvailable =
        hasClaude ?? (await AiConfig.getClaudeApiKey()).isNotEmpty;

    final geminiReady =
        geminiAvailable && healthTracker.isHealthy(LlmProvider.gemini);
    final claudeReady =
        claudeAvailable && healthTracker.isHealthy(LlmProvider.claude);

    // If only Claude is available & healthy
    if (claudeReady && !geminiReady) {
      return RoutingDecision(
        provider: LlmProvider.claude,
        model: AiConfig.claude35Sonnet,
        rationale:
            'Claude is the only available and healthy cloud provider (Gemini ${!geminiAvailable ? "no key" : "cooling down"}).',
        isFallback: geminiAvailable,
      );
    }

    // If only Gemini is available & healthy
    if (geminiReady && !claudeReady) {
      return RoutingDecision(
        provider: LlmProvider.gemini,
        model: AiConfig.primaryModel,
        rationale:
            'Gemini is the only available and healthy cloud provider (Claude ${!claudeAvailable ? "no key" : "cooling down"}).',
        isFallback: claudeAvailable,
      );
    }

    // If neither cloud provider is available & healthy -> Open-Source
    if (!geminiReady && !claudeReady) {
      return const RoutingDecision(
        provider: LlmProvider.openSource,
        model: AiConfig.gemma2_2b,
        rationale:
            'No cloud AI providers are currently available or healthy; falling back to offline open-source edge engine.',
        isFallback: true,
      );
    }

    // Both Gemini and Claude are available and healthy.
    // Apply multi-heuristic routing rules:

    // ------------------------------------------------------------------------
    // Tier 3: Modality Rule (Vision & Media)
    // ------------------------------------------------------------------------
    if (request.attachments.isNotEmpty) {
      return const RoutingDecision(
        provider: LlmProvider.gemini,
        model: AiConfig.primaryModel,
        rationale:
            'Multimodal vision attachments detected; routing to native Gemini vision engine.',
      );
    }

    // ------------------------------------------------------------------------
    // Tier 4: Context Token / Character Window Rule
    // ------------------------------------------------------------------------
    final contextLength = request.context?.length ?? 0;
    if (contextLength > 300000) {
      // ~75,000+ tokens; requires Gemini 1M+ token context window
      return const RoutingDecision(
        provider: LlmProvider.gemini,
        model: AiConfig.primaryModel,
        rationale:
            'Large document context (>300,000 characters / ~75k tokens); routing to Gemini 1M token window.',
      );
    }

    // ------------------------------------------------------------------------
    // Tier 5: Output Format & Task Intent Rule
    // ------------------------------------------------------------------------
    final isStructuredOutput =
        request.outputFormat == AiOutputFormat.json ||
        request.mode == AiMode.quiz ||
        request.mode == AiMode.flashcards ||
        request.mode == AiMode.classify;

    if (isStructuredOutput) {
      return const RoutingDecision(
        provider: LlmProvider.claude,
        model: AiConfig.claude35Sonnet,
        rationale:
            'Structured JSON, quiz generation, flashcards, or classification; routing to Claude 3.5 Sonnet for schema precision.',
      );
    }

    final userMsg = request.userMessage.toLowerCase();
    final isMathOrLogic = _isMathOrFormalLogic(userMsg);

    if (isMathOrLogic) {
      return const RoutingDecision(
        provider: LlmProvider.claude,
        model: AiConfig.claude37Sonnet,
        rationale:
            'Mathematical proof, calculus, or formal logic reasoning; routing to Claude 3.7 Sonnet hybrid reasoning.',
      );
    }

    // ------------------------------------------------------------------------
    // Tier 6: Student Preferences & Token Budget
    // ------------------------------------------------------------------------
    final batterySaver =
        isBatterySaver ?? await AiConfig.isBatterySaverEnabled();
    final budget = tokenBudget ?? await AiConfig.getTokenBudget();
    final depth = researchDepth ?? await AiConfig.getResearchDepth();

    if (batterySaver || budget == 'lite') {
      return const RoutingDecision(
        provider: LlmProvider.gemini,
        model: AiConfig.fastModel,
        rationale:
            'Battery saver or lite token budget active; routing to ultra-light Gemini Flash-Lite.',
      );
    }

    if (depth == 'deep') {
      return const RoutingDecision(
        provider: LlmProvider.claude,
        model: AiConfig.claude37Sonnet,
        rationale:
            'Deep academic research rigor enabled; routing to Claude 3.7 Sonnet deep reasoning.',
      );
    }

    // ------------------------------------------------------------------------
    // Tier 7: Default Conversational Study
    // ------------------------------------------------------------------------
    return const RoutingDecision(
      provider: LlmProvider.gemini,
      model: AiConfig.primaryModel,
      rationale:
          'Standard conversational study query; routing to low-latency Gemini Flash-Lite.',
    );
  }

  /// Maps a model identifier to its owning provider.
  LlmProvider _providerForModel(String model) {
    if (AiConfig.isOpenSourceModel(model)) {
      return LlmProvider.openSource;
    } else if (AiConfig.isClaudeModel(model)) {
      return LlmProvider.claude;
    } else {
      return LlmProvider.gemini;
    }
  }

  /// Detects mathematical proofs, calculus, algorithms, or formal logic.
  bool _isMathOrFormalLogic(String query) {
    return query.contains('proof') ||
        query.contains('prove') ||
        query.contains('calculus') ||
        query.contains('induction') ||
        query.contains('theorem') ||
        query.contains('algorithm') ||
        query.contains('complexity') ||
        query.contains('formal logic') ||
        query.contains('derivative') ||
        query.contains('integral') ||
        query.contains('equation') ||
        query.contains('derive');
  }
}
