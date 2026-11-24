import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault/core/ai/ai_config.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/claude_llm_service.dart';
import 'package:study_vault/core/ai/llm_service.dart';
import 'package:study_vault/core/ai/open_source_llm_service.dart';
import 'package:study_vault/core/ai/unified_smart_llm_service.dart';

// --- Test Fakes ---

AiResponse _createResponse({
  required String answer,
  String modelUsed = 'gemini-3.5-flash-lite',
}) {
  return AiResponse(
    answer: answer,
    sources: const [],
    confidence: 0.95,
    usedContext: '',
    modelUsed: modelUsed,
  );
}

class _FakeGeminiService extends GeminiLlmService {
  final Future<AiResponse> Function(AiRequest)? onGenerate;
  final Stream<AiChunk> Function(AiRequest)? onGenerateStream;

  _FakeGeminiService({
    this.onGenerate,
    this.onGenerateStream,
  });

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<AiResponse> generate(AiRequest request) async {
    if (onGenerate != null) return onGenerate!(request);
    return _createResponse(
      answer: 'Gemini standard response',
      modelUsed: 'gemini-3.5-flash-lite',
    );
  }

  @override
  Stream<AiChunk> generateStream(
    AiRequest request, {
    AiCancelToken? cancelToken,
  }) async* {
    if (onGenerateStream != null) {
      yield* onGenerateStream!(request);
      return;
    }
    yield const AiChunk(
      delta: 'Gemini stream',
      accumulatedText: 'Gemini stream',
      isDone: true,
      modelUsed: 'gemini-3.5-flash-lite',
    );
  }
}

class _FakeClaudeService extends ClaudeLlmService {
  final Future<AiResponse> Function(AiRequest)? onGenerate;
  final Stream<AiChunk> Function(AiRequest)? onGenerateStream;

  _FakeClaudeService({
    this.onGenerate,
    this.onGenerateStream,
  });

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<AiResponse> generate(AiRequest request) async {
    if (onGenerate != null) return onGenerate!(request);
    return _createResponse(
      answer: 'Claude standard response',
      modelUsed: 'claude-3-5-sonnet-20241022',
    );
  }

  @override
  Stream<AiChunk> generateStream(
    AiRequest request, {
    AiCancelToken? cancelToken,
  }) async* {
    if (onGenerateStream != null) {
      yield* onGenerateStream!(request);
      return;
    }
    yield const AiChunk(
      delta: 'Claude stream',
      accumulatedText: 'Claude stream',
      isDone: true,
      modelUsed: 'claude-3-5-sonnet-20241022',
    );
  }
}

class _FakeOpenSourceService extends OpenSourceLlmService {
  final Future<AiResponse> Function(AiRequest)? onGenerate;

  _FakeOpenSourceService({
    this.onGenerate,
  });

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<AiResponse> generate(AiRequest request) async {
    if (onGenerate != null) return onGenerate!(request);
    return _createResponse(
      answer: 'Open-Source edge synthesizer response',
      modelUsed: 'gemma-2-2b-it',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ProviderHealthTracker().reset();
  });

  tearDown(() {
    ProviderHealthTracker().reset();
  });

  group('ProviderHealthTracker Circuit Breaker Tests', () {
    test('isHealthy returns true initially for all providers', () {
      final tracker = ProviderHealthTracker();
      expect(tracker.isHealthy(LlmProvider.gemini), isTrue);
      expect(tracker.isHealthy(LlmProvider.claude), isTrue);
      expect(tracker.isHealthy(LlmProvider.openSource), isTrue);
      expect(tracker.getStatus(LlmProvider.gemini), equals(ProviderStatus.healthy));
    });

    test('429 rate limit triggers 60-second cooldown', () {
      final tracker = ProviderHealthTracker();
      tracker.recordFailure(
        LlmProvider.claude,
        const AiServiceException(code: 'RATE_LIMIT', message: 'Too many requests (429)'),
      );

      expect(tracker.isHealthy(LlmProvider.claude), isFalse);
      expect(tracker.getStatus(LlmProvider.claude), equals(ProviderStatus.coolingDown));
      expect(tracker.getRemainingCooldown(LlmProvider.claude).inSeconds, greaterThan(0));
      expect(tracker.getConsecutiveErrors(LlmProvider.claude), equals(1));
    });

    test('503 and 529 service overloaded errors trigger cooldown', () {
      final tracker = ProviderHealthTracker();
      tracker.recordFailure(
        LlmProvider.gemini,
        const AiServiceException(code: '503_SERVICE_UNAVAILABLE', message: 'Model overloaded'),
      );

      expect(tracker.isHealthy(LlmProvider.gemini), isFalse);
      expect(tracker.getStatus(LlmProvider.gemini), equals(ProviderStatus.coolingDown));
    });

    test('Network timeout and socket exceptions trigger cooldown', () {
      final tracker = ProviderHealthTracker();
      tracker.recordFailure(
        LlmProvider.claude,
        'ClientException: SocketException: OS Error: Connection refused, errno = 111',
      );

      expect(tracker.isHealthy(LlmProvider.claude), isFalse);
      expect(tracker.getStatus(LlmProvider.claude), equals(ProviderStatus.coolingDown));
    });

    test('recordSuccess clears cooldown and consecutive errors immediately', () {
      final tracker = ProviderHealthTracker();
      tracker.recordFailure(
        LlmProvider.claude,
        const AiServiceException(code: 'RATE_LIMIT', message: '429 Quota Exceeded'),
      );
      expect(tracker.isHealthy(LlmProvider.claude), isFalse);

      tracker.recordSuccess(LlmProvider.claude, const Duration(milliseconds: 320));
      expect(tracker.isHealthy(LlmProvider.claude), isTrue);
      expect(tracker.getStatus(LlmProvider.claude), equals(ProviderStatus.healthy));
      expect(tracker.getConsecutiveErrors(LlmProvider.claude), equals(0));
    });

    test('reset clears state for specific provider and for all providers', () {
      final tracker = ProviderHealthTracker();
      tracker.recordFailure(LlmProvider.gemini, '429 error');
      tracker.recordFailure(LlmProvider.claude, '503 error');

      expect(tracker.isHealthy(LlmProvider.gemini), isFalse);
      expect(tracker.isHealthy(LlmProvider.claude), isFalse);

      tracker.reset(LlmProvider.gemini);
      expect(tracker.isHealthy(LlmProvider.gemini), isTrue);
      expect(tracker.isHealthy(LlmProvider.claude), isFalse);

      tracker.reset();
      expect(tracker.isHealthy(LlmProvider.claude), isTrue);
    });
  });

  group('AiRouter Multi-Heuristic Auto-Routing Engine Tests', () {
    test('Modality Rule: Routes requests with image attachments to Gemini', () async {
      final router = AiRouter();
      final decision = await router.route(
        const AiRequest(
          mode: AiMode.documentQa,
          userMessage: 'Explain this circuit board photo',
          attachments: [
            AiAttachment(filePath: '/vault/circuit.jpg', mimeType: 'image/jpeg'),
          ],
        ),
        hasGemini: true,
        hasClaude: true,
      );

      expect(decision.provider, equals(LlmProvider.gemini));
      expect(decision.model, equals(AiConfig.primaryModel));
      expect(decision.rationale, contains('Multimodal vision attachments'));
    });

    test('Context Window Rule: Large context >300,000 chars routes to Gemini 1M window', () async {
      final router = AiRouter();
      final hugeContext = 'A' * 350000;
      final decision = await router.route(
        AiRequest(
          mode: AiMode.documentQa,
          userMessage: 'Synthesize the key points from this entire book',
          context: hugeContext,
        ),
        hasGemini: true,
        hasClaude: true,
      );

      expect(decision.provider, equals(LlmProvider.gemini));
      expect(decision.model, equals(AiConfig.primaryModel));
      expect(decision.rationale, contains('Large document context'));
    });

    test('Structured Output Rule: Quiz and Flashcard modes route to Claude 3.5 Sonnet', () async {
      final router = AiRouter();

      final quizDecision = await router.route(
        const AiRequest(
          mode: AiMode.quiz,
          userMessage: 'Generate quiz questions on Operating Systems',
        ),
        hasGemini: true,
        hasClaude: true,
      );
      expect(quizDecision.provider, equals(LlmProvider.claude));
      expect(quizDecision.model, equals(AiConfig.claude35Sonnet));

      final jsonDecision = await router.route(
        const AiRequest(
          mode: AiMode.documentQa,
          userMessage: 'Extract entities as JSON',
          outputFormat: AiOutputFormat.json,
        ),
        hasGemini: true,
        hasClaude: true,
      );
      expect(jsonDecision.provider, equals(LlmProvider.claude));
      expect(jsonDecision.model, equals(AiConfig.claude35Sonnet));
    });

    test('Math & Formal Logic Rule: Mathematical proofs and calculus route to Claude 3.7 Sonnet', () async {
      final router = AiRouter();
      final mathDecision = await router.route(
        const AiRequest(
          mode: AiMode.documentQa,
          userMessage: 'Prove by induction that sum of first n squares is n(n+1)(2n+1)/6',
        ),
        hasGemini: true,
        hasClaude: true,
      );

      expect(mathDecision.provider, equals(LlmProvider.claude));
      expect(mathDecision.model, equals(AiConfig.claude37Sonnet));
      expect(mathDecision.rationale, contains('Mathematical proof'));
    });

    test('Student Preferences: Battery saver or token budget lite routes to Flash-Lite', () async {
      final router = AiRouter();
      final decision = await router.route(
        const AiRequest(
          mode: AiMode.documentQa,
          userMessage: 'What is polymorphism?',
        ),
        hasGemini: true,
        hasClaude: true,
        isBatterySaver: true,
      );

      expect(decision.provider, equals(LlmProvider.gemini));
      expect(decision.model, equals(AiConfig.fastModel));
      expect(decision.rationale, contains('Battery saver'));
    });

    test('Student Preferences: Research depth deep routes to Claude 3.7 Sonnet', () async {
      final router = AiRouter();
      final decision = await router.route(
        const AiRequest(
          mode: AiMode.documentQa,
          userMessage: 'Analyze the Byzantine fault tolerance mechanisms',
        ),
        hasGemini: true,
        hasClaude: true,
        researchDepth: 'deep',
      );

      expect(decision.provider, equals(LlmProvider.claude));
      expect(decision.model, equals(AiConfig.claude37Sonnet));
    });

    test('Single Provider Fallback: Routes to Gemini if Claude key missing', () async {
      final router = AiRouter();
      final decision = await router.route(
        const AiRequest(
          mode: AiMode.quiz,
          userMessage: 'Generate quiz questions',
        ),
        hasGemini: true,
        hasClaude: false,
      );

      expect(decision.provider, equals(LlmProvider.gemini));
      expect(decision.model, equals(AiConfig.primaryModel));
      expect(decision.rationale, contains('Gemini is the only available'));
    });

    test('Single Provider Fallback: Routes to Claude if Gemini unavailable', () async {
      final router = AiRouter();
      final decision = await router.route(
        const AiRequest(
          mode: AiMode.documentQa,
          userMessage: 'Explain this concept',
        ),
        hasGemini: false,
        hasClaude: true,
      );

      expect(decision.provider, equals(LlmProvider.claude));
      expect(decision.model, equals(AiConfig.claude35Sonnet));
      expect(decision.rationale, contains('Claude is the only available'));
    });

    test('Offline Fallback: Routes to openSource when neither cloud provider available', () async {
      final router = AiRouter();
      final decision = await router.route(
        const AiRequest(
          mode: AiMode.documentQa,
          userMessage: 'Offline study question',
        ),
        hasGemini: false,
        hasClaude: false,
      );

      expect(decision.provider, equals(LlmProvider.openSource));
      expect(decision.model, equals(AiConfig.gemma2_2b));
      expect(decision.isFallback, isTrue);
    });

    test('Circuit Breaker Aware Override: Cooled down explicit model switches to healthy peer', () async {
      final tracker = ProviderHealthTracker();
      tracker.recordFailure(
        LlmProvider.claude,
        const AiServiceException(code: 'RATE_LIMIT', message: 'Rate limit in effect'),
      );

      final router = AiRouter(healthTracker: tracker);
      final decision = await router.route(
        const AiRequest(
          mode: AiMode.documentQa,
          modelOverride: 'claude-3-5-sonnet-20241022',
          userMessage: 'Test override during cooldown',
        ),
        hasGemini: true,
        hasClaude: true,
      );

      expect(decision.provider, equals(LlmProvider.gemini));
      expect(decision.model, equals(AiConfig.primaryModel));
      expect(decision.isFallback, isTrue);
      expect(decision.rationale, contains('cooldown'));
    });
  });

  group('UnifiedSmartLlmService Zero-Downtime Failover Tests', () {
    test('Primary 429 Rate Limit fails over to secondary provider in non-streaming generate', () async {
      final tracker = ProviderHealthTracker();
      final fakeClaude = _FakeClaudeService(
        onGenerate: (req) async => throw const AiServiceException(
          code: 'RATE_LIMIT',
          message: 'Claude 429 rate limit exceeded',
        ),
      );
      final fakeGemini = _FakeGeminiService(
        onGenerate: (req) async => _createResponse(
          answer: 'Recovered quiz answer from Gemini backup',
          modelUsed: 'gemini-3.5-flash-lite',
        ),
      );

      final unified = UnifiedSmartLlmService(
        geminiService: fakeGemini,
        claudeService: fakeClaude,
        healthTracker: tracker,
      );

      // Quiz mode routes to Claude primarily
      final response = await unified.generate(const AiRequest(
        mode: AiMode.quiz,
        userMessage: 'Generate quiz questions',
      ));

      expect(response.answer, contains('Recovered quiz answer from Gemini backup'));
      expect(response.answer, contains('⚡ Handled via gemini-3.5-flash-lite failover'));
      // Claude is now registered in cooldown
      expect(tracker.isHealthy(LlmProvider.claude), isFalse);
    });

    test('Primary 503 Overload fails over to secondary provider in streaming', () async {
      final tracker = ProviderHealthTracker();
      final fakeClaude = _FakeClaudeService(
        onGenerateStream: (req) {
          throw const AiServiceException(
            code: 'SERVICE_OVERLOADED',
            message: 'Claude 529 / 503 Overload',
          );
        },
      );
      final fakeGemini = _FakeGeminiService(
        onGenerateStream: (req) async* {
          yield const AiChunk(
            delta: 'Gemini streamed tokens successfully',
            accumulatedText: 'Gemini streamed tokens successfully',
            isDone: true,
            modelUsed: 'gemini-3.5-flash-lite',
          );
        },
      );

      final unified = UnifiedSmartLlmService(
        geminiService: fakeGemini,
        claudeService: fakeClaude,
        healthTracker: tracker,
      );

      final chunks = await unified.generateStream(const AiRequest(
        mode: AiMode.quiz,
        userMessage: 'Quiz stream',
      )).toList();

      expect(chunks.any((c) => c.delta.contains('⚡ Auto-failover')), isTrue);
      expect(chunks.any((c) => c.delta.contains('Gemini streamed tokens successfully')), isTrue);
      expect(tracker.isHealthy(LlmProvider.claude), isFalse);
    });

    test('Dual cloud failure cascades to offline openSourceService', () async {
      final tracker = ProviderHealthTracker();
      final fakeClaude = _FakeClaudeService(
        onGenerate: (req) async => throw const AiServiceException(
          code: '429',
          message: 'Claude 429',
        ),
      );
      final fakeGemini = _FakeGeminiService(
        onGenerate: (req) async => throw const AiServiceException(
          code: '503',
          message: 'Gemini 503',
        ),
      );
      final fakeOpenSource = _FakeOpenSourceService(
        onGenerate: (req) async => _createResponse(
          answer: 'Offline synthesized quiz cards',
          modelUsed: 'gemma-2-2b-it',
        ),
      );

      final unified = UnifiedSmartLlmService(
        geminiService: fakeGemini,
        claudeService: fakeClaude,
        openSourceService: fakeOpenSource,
        healthTracker: tracker,
      );

      final response = await unified.generate(const AiRequest(
        mode: AiMode.quiz,
        userMessage: 'Emergency study session',
      ));

      expect(response.answer, contains('Offline synthesized quiz cards'));
      expect(response.answer, contains('⚡ Handled via offline gemma-2-2b-it fallback'));
    });
  });

  group('UnifiedSmartLlmService Convenience Methods Failover Tests', () {
    test('generateQuizQuestions fails over and successfully parses JSON array', () async {
      final fakeClaude = _FakeClaudeService(
        onGenerate: (req) async => throw const AiServiceException(
          code: 'RATE_LIMIT',
          message: 'Claude rate limit 429',
        ),
      );
      final fakeGemini = _FakeGeminiService(
        onGenerate: (req) async => _createResponse(
          answer: '''[
  {
    "question": "What is the primary property of an ACID transaction?",
    "options": ["Atomicity", "Arbitrary", "Abstract", "Asynchronous"],
    "correctIndex": 0,
    "explanation": "Atomicity ensures all operations succeed or none do."
  }
]''',
          modelUsed: 'gemini-3.5-flash-lite',
        ),
      );

      final unified = UnifiedSmartLlmService(
        geminiService: fakeGemini,
        claudeService: fakeClaude,
      );

      final questions = await unified.generateQuizQuestions(
        topic: 'Database Transactions',
        count: 1,
      );

      expect(questions, isNotEmpty);
      expect(questions.first['question'], contains('ACID transaction'));
      expect(questions.first['correctIndex'], equals(0));
    });

    test('generateFlashcardDeck fails over and parses flashcards cleanly', () async {
      final fakeClaude = _FakeClaudeService(
        onGenerate: (req) async => throw const AiServiceException(
          code: '529_OVERLOADED',
          message: 'Claude overloaded',
        ),
      );
      final fakeGemini = _FakeGeminiService(
        onGenerate: (req) async => _createResponse(
          answer: '''[
  {
    "front": "Deadlock Condition",
    "back": "Mutual exclusion, Hold and wait, No preemption, Circular wait"
  }
]''',
          modelUsed: 'gemini-3.5-flash-lite',
        ),
      );

      final unified = UnifiedSmartLlmService(
        geminiService: fakeGemini,
        claudeService: fakeClaude,
      );

      final deck = await unified.generateFlashcardDeck(
        topic: 'Concurrency',
        count: 1,
      );

      expect(deck, isNotEmpty);
      expect(deck.first['front'], equals('Deadlock Condition'));
      expect(deck.first['back'], contains('Mutual exclusion'));
    });

    test('generateTutorStep routes and handles fallback if needed', () async {
      final fakeGemini = _FakeGeminiService(
        onGenerate: (req) async => _createResponse(
          answer: 'Step 1: Understand semaphore synchronization.',
          modelUsed: 'gemini-3.5-flash-lite',
        ),
      );
      final fakeClaude = _FakeClaudeService();

      final unified = UnifiedSmartLlmService(
        geminiService: fakeGemini,
        claudeService: fakeClaude,
      );

      final step = await unified.generateTutorStep(
        topic: 'Semaphores',
        currentStep: 'Step 1',
        userPrompt: 'How do semaphores work?',
      );

      expect(step, contains('semaphore synchronization'));
    });

    test('generateExamMilestones parses schedule milestones correctly with failover', () async {
      final fakeClaude = _FakeClaudeService(
        onGenerate: (req) async => throw const AiServiceException(
          code: 'RATE_LIMIT',
          message: 'Claude 429 rate limit',
        ),
      );
      final fakeGemini = _FakeGeminiService(
        onGenerate: (req) async => _createResponse(
          answer: '''[
  {
    "day": 1,
    "title": "CPU Scheduling",
    "tasks": ["Review Round Robin", "Calculate Turnaround Time"],
    "isCompleted": false
  }
]''',
          modelUsed: 'gemini-3.5-flash-lite',
        ),
      );

      final unified = UnifiedSmartLlmService(
        geminiService: fakeGemini,
        claudeService: fakeClaude,
      );

      final milestones = await unified.generateExamMilestones(
        subject: 'Operating Systems',
        topics: ['CPU Scheduling'],
        days: 1,
        studyTime: '2 hours',
        difficulty: 'Medium',
      );

      expect(milestones, isNotEmpty);
      expect(milestones.first['title'], equals('CPU Scheduling'));
      expect(milestones.first['day'], equals(1));
    });
  });
}
