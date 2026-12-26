import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:study_vault/core/ai/ai_config.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/claude_llm_service.dart';
import 'package:study_vault/core/ai/open_source_llm_service.dart';
import 'package:study_vault/core/ai/llm_service.dart';
import 'package:study_vault/core/ai/routing/ai_router.dart';
import 'package:study_vault/core/ai/routing/provider_health_tracker.dart';
import 'package:study_vault/core/ai/routing/routing_decision.dart';

export 'package:study_vault/core/ai/routing/routing_decision.dart';
export 'package:study_vault/core/ai/routing/provider_health_tracker.dart';
export 'package:study_vault/core/ai/routing/ai_router.dart';

/// Unified AI Engine that combines Google Gemini, Anthropic Claude, and Open-Source / Local Ollama models.
///
/// Features:
/// 1. Manual Model Selection: Honors explicit user model choices (Gemini 3.5, Claude 3.7/3.5, Gemma 2, Llama 3.2, Qwen 2.5, DeepSeek-R1, Ollama Local).
/// 2. Smart Multi-Heuristic Auto-Routing: Intelligently routes vision/large context to Gemini, math/code/quizzes to Claude, and offline tasks to Open-Source.
/// 3. In-Memory Circuit Breaker: Tracks provider cooldowns and latency to skip dead providers in <1ms.
/// 4. Zero-Downtime Failover: Automatically switches between cloud providers on rate limits (429), overloads (503/529), timeouts, and network drops, cascading to offline edge models.
class UnifiedSmartLlmService implements LlmService {
  final GeminiLlmService geminiService;
  final ClaudeLlmService claudeService;
  final OpenSourceLlmService openSourceService;
  final AiRouter router;
  final ProviderHealthTracker healthTracker;

  UnifiedSmartLlmService({
    required this.geminiService,
    required this.claudeService,
    OpenSourceLlmService? openSourceService,
    AiRouter? router,
    ProviderHealthTracker? healthTracker,
  })  : openSourceService = openSourceService ?? OpenSourceLlmService(),
        healthTracker = healthTracker ?? ProviderHealthTracker(),
        router = router ??
            AiRouter(
              healthTracker: healthTracker ?? ProviderHealthTracker(),
            );

  @override
  Future<bool> isAvailable() async {
    final hasGemini = await geminiService.isAvailable();
    final hasClaude = await claudeService.isAvailable();
    final hasOpenSource = await openSourceService.isAvailable();
    return hasGemini || hasClaude || hasOpenSource;
  }

  LlmService _serviceFor(LlmProvider provider) => switch (provider) {
        LlmProvider.claude => claudeService,
        LlmProvider.openSource => openSourceService,
        LlmProvider.gemini => geminiService,
      };

  Future<({RoutingDecision decision, bool hasAnyProvider})> _resolveWithAvailability(
    AiRequest request,
  ) async {
    final hasGemini = await geminiService.isAvailable();
    final hasClaude = await claudeService.isAvailable();
    final hasOpenSource = await openSourceService.isAvailable();

    final decision = await router.route(
      request,
      hasGemini: hasGemini,
      hasClaude: hasClaude,
      hasOpenSource: hasOpenSource,
    );
    return (
      decision: decision,
      hasAnyProvider: hasGemini || hasClaude || hasOpenSource,
    );
  }

  /// Selects the optimal provider and model for a given request.
  Future<RoutingDecision> resolveEngine(AiRequest request) async {
    final res = await _resolveWithAvailability(request);
    return res.decision;
  }

  /// Determines the backup provider and model when the primary fails.
  Future<({LlmService service, LlmProvider provider, String model})>
      _getBackupCandidate(LlmProvider primaryProvider) async {
    if (primaryProvider == LlmProvider.claude) {
      if (await geminiService.isAvailable() &&
          healthTracker.isHealthy(LlmProvider.gemini)) {
        return (
          service: geminiService,
          provider: LlmProvider.gemini,
          model: AiConfig.primaryModel
        );
      }
      return (
        service: openSourceService,
        provider: LlmProvider.openSource,
        model: AiConfig.gemma2_2b
      );
    } else if (primaryProvider == LlmProvider.gemini) {
      if (await claudeService.isAvailable() &&
          healthTracker.isHealthy(LlmProvider.claude)) {
        return (
          service: claudeService,
          provider: LlmProvider.claude,
          model: AiConfig.claude35Sonnet
        );
      }
      return (
        service: openSourceService,
        provider: LlmProvider.openSource,
        model: AiConfig.gemma2_2b
      );
    } else {
      if (await geminiService.isAvailable() &&
          healthTracker.isHealthy(LlmProvider.gemini)) {
        return (
          service: geminiService,
          provider: LlmProvider.gemini,
          model: AiConfig.primaryModel
        );
      }
      if (await claudeService.isAvailable() &&
          healthTracker.isHealthy(LlmProvider.claude)) {
        return (
          service: claudeService,
          provider: LlmProvider.claude,
          model: AiConfig.claude35Sonnet
        );
      }
      return (
        service: openSourceService,
        provider: LlmProvider.openSource,
        model: AiConfig.gemma2_2b
      );
    }
  }

  @override
  Stream<AiChunk> generateStream(
    AiRequest request, {
    AiCancelToken? cancelToken,
  }) async* {
    final resolution = await _resolveWithAvailability(request);
    final resolved = resolution.decision;

    // Fast-fail in Study Mode when no cloud key or reachable Ollama node exists
    // instead of waiting 12s on emulator-only host http://10.0.2.2:11434.
    if (resolved.isFallback &&
        resolved.provider == LlmProvider.openSource &&
        !resolution.hasAnyProvider &&
        request.isStrictGrounded) {
      throw const AiServiceException(
        code: 'NO_PROVIDER_CONFIGURED',
        message:
            'No AI provider is configured yet. Tap Configure AI Provider to add a Gemini key, Claude key, or local LAN Ollama server.',
      );
    }

    final primaryProvider = resolved.provider;
    final primaryModel = resolved.model;
    final primaryService = _serviceFor(primaryProvider);

    final backupCandidate = await _getBackupCandidate(primaryProvider);
    final backupService = backupCandidate.service;
    final backupModel = backupCandidate.model;
    final backupProvider = backupCandidate.provider;

    final primaryReq = request.copyWith(modelOverride: primaryModel);
    bool receivedAnyChunk = false;
    final stopwatch = Stopwatch()..start();

    Stream<AiChunk>? primaryStream;
    try {
      primaryStream =
          primaryService.generateStream(primaryReq, cancelToken: cancelToken);
    } catch (e) {
      debugPrint(
          'UnifiedSmartLlmService: Primary provider ($primaryProvider) immediate failure: $e');
      healthTracker.recordFailure(primaryProvider, e);
    }

    if (primaryStream != null) {
      bool failoverEngaged = false;
      final iterator = StreamIterator(primaryStream);

      try {
        while (await iterator.moveNext()) {
          if (cancelToken?.isCancelled == true) return;
          receivedAnyChunk = true;
          yield iterator.current;
        }
        stopwatch.stop();
        healthTracker.recordSuccess(primaryProvider, stopwatch.elapsed);
      } catch (e) {
        stopwatch.stop();
        debugPrint(
            'UnifiedSmartLlmService: Primary provider ($primaryProvider) error during stream: $e');
        healthTracker.recordFailure(primaryProvider, e);

        if (!receivedAnyChunk && _isFailoverCandidate(e)) {
          failoverEngaged = true;
        } else {
          rethrow;
        }
      } finally {
        await iterator.cancel();
      }

      if (!failoverEngaged) return;
    }

    // Attempt automatic failover if no chunks have been emitted yet
    final canBackup = await backupService.isAvailable();
    if (canBackup) {
      debugPrint(
          'UnifiedSmartLlmService: Engaging auto-failover to backup ($backupModel)...');
      final failoverNotice =
          '[⚡ Auto-failover: Switched to $backupModel backup due to provider rate limit]\n\n';
      yield AiChunk(
        delta: failoverNotice,
        accumulatedText: failoverNotice,
        isDone: false,
        modelUsed: backupModel,
      );

      final backupReq = request.copyWith(modelOverride: backupModel);
      final backupStopwatch = Stopwatch()..start();

      try {
        final backupStream =
            backupService.generateStream(backupReq, cancelToken: cancelToken);
        await for (final chunk in backupStream) {
          if (cancelToken?.isCancelled == true) return;
          yield AiChunk(
            delta: chunk.delta,
            accumulatedText: failoverNotice + chunk.accumulatedText,
            isDone: chunk.isDone,
            modelUsed: backupModel,
          );
        }
        backupStopwatch.stop();
        healthTracker.recordSuccess(backupProvider, backupStopwatch.elapsed);
        return;
      } catch (backupError) {
        backupStopwatch.stop();
        debugPrint(
            'UnifiedSmartLlmService: Backup provider ($backupProvider) streaming failed: $backupError');
        healthTracker.recordFailure(backupProvider, backupError);

        // Tertiary fallback to openSourceService if secondary wasn't openSource
        if (backupProvider != LlmProvider.openSource) {
          final tertiaryNotice =
              '[⚡ Offline fallback: Switched to ${AiConfig.gemma2_2b}]\n\n';
          yield AiChunk(
            delta: tertiaryNotice,
            accumulatedText: tertiaryNotice,
            isDone: false,
            modelUsed: AiConfig.gemma2_2b,
          );
          final tertiaryReq =
              request.copyWith(modelOverride: AiConfig.gemma2_2b);
          final tertiaryStream = openSourceService.generateStream(
              tertiaryReq,
              cancelToken: cancelToken);
          await for (final chunk in tertiaryStream) {
            if (cancelToken?.isCancelled == true) return;
            yield AiChunk(
              delta: chunk.delta,
              accumulatedText: tertiaryNotice + chunk.accumulatedText,
              isDone: chunk.isDone,
              modelUsed: AiConfig.gemma2_2b,
            );
          }
          return;
        }
        rethrow;
      }
    }

    // If backup unavailable, rethrow original error
    throw const AiServiceException(
      code: 'PROVIDER_ERROR',
      message:
          'Primary AI provider encountered an issue and no secondary provider is available.',
    );
  }

  @override
  Future<AiResponse> generate(AiRequest request) async {
    final resolution = await _resolveWithAvailability(request);
    final resolved = resolution.decision;

    if (resolved.isFallback &&
        resolved.provider == LlmProvider.openSource &&
        !resolution.hasAnyProvider &&
        request.isStrictGrounded) {
      throw const AiServiceException(
        code: 'NO_PROVIDER_CONFIGURED',
        message:
            'No AI provider is configured yet. Tap Configure AI Provider to add a Gemini key, Claude key, or local LAN Ollama server.',
      );
    }

    final primaryProvider = resolved.provider;
    final primaryModel = resolved.model;
    final primaryService = _serviceFor(primaryProvider);

    final stopwatch = Stopwatch()..start();

    try {
      final primaryReq = request.copyWith(modelOverride: primaryModel);
      final response = await primaryService.generate(primaryReq);
      stopwatch.stop();
      healthTracker.recordSuccess(primaryProvider, stopwatch.elapsed);
      return response;
    } catch (primaryError) {
      stopwatch.stop();
      debugPrint(
          'UnifiedSmartLlmService: Primary provider ($primaryProvider) generate error: $primaryError');
      healthTracker.recordFailure(primaryProvider, primaryError);

      if (_isFailoverCandidate(primaryError)) {
        final backup = await _getBackupCandidate(primaryProvider);
        if (await backup.service.isAvailable()) {
          debugPrint(
              'UnifiedSmartLlmService: Engaging failover to ${backup.provider} (${backup.model})...');
          final backupStopwatch = Stopwatch()..start();
          try {
            final backupReq = request.copyWith(modelOverride: backup.model);
            final backupRes = await backup.service.generate(backupReq);
            backupStopwatch.stop();
            healthTracker.recordSuccess(
                backup.provider, backupStopwatch.elapsed);
            return AiResponse(
              answer:
                  '[⚡ Handled via ${backup.model} failover]\n\n${backupRes.answer}',
              sources: backupRes.sources,
              confidence: backupRes.confidence,
              usedContext: backupRes.usedContext,
              modelUsed: backup.model,
              finishReason: backupRes.finishReason,
            );
          } catch (secondaryError) {
            backupStopwatch.stop();
            debugPrint(
                'UnifiedSmartLlmService: Secondary provider (${backup.provider}) failed: $secondaryError');
            healthTracker.recordFailure(backup.provider, secondaryError);

            // Tertiary fallback: If secondary was cloud, try openSourceService
            if (backup.provider != LlmProvider.openSource) {
              debugPrint(
                  'UnifiedSmartLlmService: Engaging tertiary offline fallback to openSourceService...');
              try {
                final tertiaryReq =
                    request.copyWith(modelOverride: AiConfig.gemma2_2b);
                final tertiaryRes =
                    await openSourceService.generate(tertiaryReq);
                return AiResponse(
                  answer:
                      '[⚡ Handled via offline ${AiConfig.gemma2_2b} fallback]\n\n${tertiaryRes.answer}',
                  sources: tertiaryRes.sources,
                  confidence: tertiaryRes.confidence,
                  usedContext: tertiaryRes.usedContext,
                  modelUsed: AiConfig.gemma2_2b,
                  finishReason: tertiaryRes.finishReason,
                );
              } catch (tertiaryError) {
                debugPrint(
                    'UnifiedSmartLlmService: Tertiary fallback failed: $tertiaryError');
              }
            }
          }
        }
      }
      rethrow;
    }
  }

  bool _isFailoverCandidate(Object error) {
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

  // --- Convenience Implementations Routed Through Unified Failover ---

  @override
  Future<String> generateAnswer({
    required String query,
    required String context,
    List<String>? history,
    String? imagePath,
  }) async {
    final attachments = <AiAttachment>[];
    if (imagePath != null && imagePath.isNotEmpty) {
      attachments.add(AiAttachment(
        filePath: imagePath,
        mimeType: imagePath.endsWith('.png') ? 'image/png' : 'image/jpeg',
      ));
    }
    final chatHistory =
        history?.map((h) => AiChatMessage(role: 'user', content: h)).toList() ??
            [];

    try {
      final res = await generate(AiRequest(
        mode: AiMode.documentQa,
        userMessage: query,
        context: context,
        attachments: attachments,
        conversationHistory: chatHistory,
      ));
      return res.answer;
    } catch (e) {
      debugPrint(
          'UnifiedSmartLlmService.generateAnswer failover exhausted: $e');
      return openSourceService.generateAnswer(
        query: query,
        context: context,
        history: history,
        imagePath: imagePath,
      );
    }
  }

  @override
  Future<String> generateSummary({required String context}) async {
    final prompt = '''
Please provide a comprehensive, structured examination summary of the following study material.
Include:
1. Executive Overview & Core Purpose
2. Key Principles, Invariants & Definitions (use tables or bullet points)
3. Mathematical / Algorithmic Rules
4. High-Yield Exam Review Takeaways & Edge Cases

Study Material:
$context
''';
    try {
      final res = await generate(AiRequest(
        mode: AiMode.summary,
        userMessage: prompt,
        context: context,
      ));
      return res.answer;
    } catch (e) {
      debugPrint(
          'UnifiedSmartLlmService.generateSummary failover exhausted: $e');
      return openSourceService.generateSummary(context: context);
    }
  }

  @override
  Future<String> generateQuestions({
    required String context,
    int count = 3,
  }) async {
    final prompt =
        'Generate $count critical, conceptual examination questions with brief model answers based on this text:\n$context';
    try {
      final res = await generate(AiRequest(
        mode: AiMode.quiz,
        userMessage: prompt,
        context: context,
      ));
      return res.answer;
    } catch (e) {
      debugPrint(
          'UnifiedSmartLlmService.generateQuestions failover exhausted: $e');
      return openSourceService.generateQuestions(
          context: context, count: count);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> generateQuizQuestions({
    required String topic,
    String? context,
    int count = 5,
  }) async {
    final prompt = '''
Generate exactly $count challenging multiple-choice questions for the topic "$topic".
${context != null && context.isNotEmpty ? "Based on this context:\n$context\n" : ""}
Return ONLY a valid JSON array matching this exact format with NO markdown fences:
[
  {
    "question": "Question text here",
    "options": ["Option A", "Option B", "Option C", "Option D"],
    "correctIndex": 0,
    "explanation": "Detailed explanation of why option A is correct and why other options are distractors."
  }
]
''';
    try {
      final res = await generate(AiRequest(
        mode: AiMode.quiz,
        userMessage: prompt,
        context: context,
        outputFormat: AiOutputFormat.json,
      ));
      final cleaned = _cleanJson(res.answer);
      final decoded = jsonDecode(cleaned);
      if (decoded is List) {
        final parsed = decoded
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        if (parsed.isNotEmpty) return parsed;
      }
    } catch (e) {
      debugPrint(
          'UnifiedSmartLlmService.generateQuizQuestions failover: $e');
    }

    return openSourceService.generateQuizQuestions(
      topic: topic,
      context: context,
      count: count,
    );
  }

  @override
  Future<List<Map<String, String>>> generateFlashcardDeck({
    required String topic,
    String? context,
    int count = 5,
  }) async {
    final prompt = '''
Generate $count high-yield flashcards for the topic "$topic".
${context != null && context.isNotEmpty ? "Based on this context:\n$context\n" : ""}
Return ONLY a valid JSON array matching this format with NO markdown fences:
[
  {
    "front": "Clear question or term",
    "back": "Concise answer with key principle"
  }
]
''';
    try {
      final res = await generate(AiRequest(
        mode: AiMode.flashcards,
        userMessage: prompt,
        context: context,
        outputFormat: AiOutputFormat.json,
      ));
      final cleaned = _cleanJson(res.answer);
      final decoded = jsonDecode(cleaned);
      if (decoded is List) {
        final parsed = decoded
            .map((e) {
              final m = Map<String, dynamic>.from(e as Map);
              return {
                'front': m['front']?.toString() ?? '',
                'back': m['back']?.toString() ?? '',
                'topic': topic,
              };
            })
            .where((card) =>
                card['front']!.isNotEmpty && card['back']!.isNotEmpty)
            .toList();
        if (parsed.isNotEmpty) return parsed;
      }
    } catch (e) {
      debugPrint(
          'UnifiedSmartLlmService.generateFlashcardDeck failover: $e');
    }

    return openSourceService.generateFlashcardDeck(
      topic: topic,
      context: context,
      count: count,
    );
  }

  @override
  Future<String> generateTutorStep({
    required String topic,
    required String currentStep,
    required String userPrompt,
  }) async {
    final prompt = '''
Topic: $topic
Current Lesson Progression: $currentStep
User Question/Action: $userPrompt

Teach this step interactively in engaging Markdown with analogies, technical definitions, and a check question.
''';
    try {
      final res = await generate(AiRequest(
        mode: AiMode.tutor,
        userMessage: prompt,
        systemInstruction: AiConfig.socraticTutorInstruction,
      ));
      return res.answer;
    } catch (e) {
      debugPrint('UnifiedSmartLlmService.generateTutorStep failover: $e');
      return openSourceService.generateTutorStep(
        topic: topic,
        currentStep: currentStep,
        userPrompt: userPrompt,
      );
    }
  }

  @override
  Future<List<Map<String, dynamic>>> generateExamMilestones({
    required String subject,
    required List<String> topics,
    required int days,
    required String studyTime,
    required String difficulty,
  }) async {
    final prompt = '''
Create a realistic $days-day exam preparation schedule for "$subject".
Topics to cover: ${topics.join(', ')}
Study Time: $studyTime per day
Difficulty: $difficulty

Return ONLY a valid JSON array formatted like:
[
  {
    "day": 1,
    "title": "Topic Name or Core Focus",
    "tasks": ["Task 1", "Task 2"],
    "isCompleted": false
  }
]
''';
    try {
      final res = await generate(AiRequest(
        mode: AiMode.studyPlan,
        userMessage: prompt,
        outputFormat: AiOutputFormat.json,
      ));
      final cleaned = _cleanJson(res.answer);
      final decoded = jsonDecode(cleaned);
      if (decoded is List) {
        final parsed = decoded
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        if (parsed.isNotEmpty) return parsed;
      }
    } catch (e) {
      debugPrint(
          'UnifiedSmartLlmService.generateExamMilestones failover: $e');
    }

    return openSourceService.generateExamMilestones(
      subject: subject,
      topics: topics,
      days: days,
      studyTime: studyTime,
      difficulty: difficulty,
    );
  }

  String _cleanJson(String raw) {
    var text = raw.trim();

    // Strip failover notice prefix if present (e.g. "[⚡ Handled via ...]\n\n")
    if (text.startsWith('[⚡')) {
      final endNotice = text.indexOf(']\n\n');
      if (endNotice != -1) {
        text = text.substring(endNotice + 3).trim();
      } else {
        final singleEnd = text.indexOf(']');
        if (singleEnd != -1) {
          text = text.substring(singleEnd + 1).trim();
        }
      }
    }

    if (text.startsWith('```json')) {
      text = text.substring(7);
    } else if (text.startsWith('```')) {
      text = text.substring(3);
    }
    if (text.endsWith('```')) {
      text = text.substring(0, text.length - 3);
    }
    text = text.trim();

    final arrayStart = text.indexOf('[');
    final objStart = text.indexOf('{');

    if (arrayStart != -1 && (objStart == -1 || arrayStart < objStart)) {
      final arrayEnd = text.lastIndexOf(']');
      if (arrayEnd != -1 && arrayEnd > arrayStart) {
        return text.substring(arrayStart, arrayEnd + 1);
      }
    } else if (objStart != -1) {
      final objEnd = text.lastIndexOf('}');
      if (objEnd != -1 && objEnd > objStart) {
        return text.substring(objStart, objEnd + 1);
      }
    }
    return text;
  }
}
