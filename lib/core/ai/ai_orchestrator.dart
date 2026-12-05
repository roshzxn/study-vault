import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:study_vault/core/ai/ai_config.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/citation_builder.dart';
import 'package:study_vault/core/ai/citation_validator.dart';
import 'package:study_vault/core/ai/context_builder.dart';
import 'package:study_vault/core/ai/grounding_enforcer.dart';
import 'package:study_vault/core/ai/llm_service.dart';
import 'package:study_vault/core/ai/prompt_engine.dart';
import 'package:study_vault/core/ai/retriever.dart';
import 'package:study_vault/core/ai/semantic_search_service.dart';
import 'package:study_vault/features/documents/domain/services/document_processor.dart';

/// Central AI Orchestrator coordinating Retrieval (RAG), Context Assembly,
/// Prompt Engineering, LLM Generation, and Source Grounding.
class AiOrchestrator {
  final LlmService _llm;
  final Retriever _retriever;
  final DocumentProcessor? documentProcessor;
  final SemanticSearchService? searchService;

  AiOrchestrator(
    this._llm,
    this._retriever, {
    this.documentProcessor,
    this.searchService,
  });

  /// Progressively streams answers with RAG context and page citations.
  Stream<AiChunk> askStream(
    AiRequest request, {
    AiCancelToken? cancelToken,
    String? currentUserId,
  }) async* {
    final aiEnabled = await AiConfig.isAiEnabled();
    if (!aiEnabled) {
      yield const AiChunk(
        delta: "AI study features are currently disabled in Settings.",
        accumulatedText: "AI study features are currently disabled in Settings.",
        isDone: true,
      );
      return;
    }

    final userId = currentUserId ?? _resolveCurrentUserId();
    final vaultContextAllowed = await AiConfig.isVaultContextEnabled();
    const enforcer = GroundingEnforcer();
    const validator = CitationValidator();

    List<RetrievedChunk> retrievedChunks = [];
    List<AiSource> sources = [];
    String contextText = request.context ?? '';
    final effectiveMaterialIds = request.targetMaterialIds ??
        (request.materialId != null ? [request.materialId!] : null);

    // Step 1: Perform RAG retrieval if vault context is enabled and no explicit context was forced
    if (vaultContextAllowed && (request.context == null || request.context!.isEmpty)) {
      try {
        await _ensureMaterialsIndexed(effectiveMaterialIds);

        final dynamicTopK = effectiveMaterialIds != null && effectiveMaterialIds.length > 1
            ? (effectiveMaterialIds.length * 3).clamp(5, 12)
            : 5;

        retrievedChunks = await _retriever.retrieve(RetrievalQuery(
          queryText: request.userMessage,
          userId: userId,
          workspaceId: request.workspaceContext,
          subjectId: request.subjectContext,
          materialId: request.materialId,
          materialIds: effectiveMaterialIds,
          topK: dynamicTopK,
        ));

        final groundingResult = enforcer.evaluate(
          request: request,
          candidateChunks: retrievedChunks,
        );

        if (groundingResult.shouldAbstain) {
          yield groundingResult.toAbstentionChunk();
          return;
        }

        if (groundingResult.qualifyingChunks.isNotEmpty) {
          contextText = groundingResult.wrappedContext;
          sources = CitationBuilder.buildCitations(groundingResult.qualifyingChunks);
        }
      } catch (e) {
        debugPrint('RAG retrieval failed during stream orchestration: $e');
      }
    }

    // Step 2: Build mode-specific prompt using PromptEngine
    final systemPrompt = await _buildSystemPromptForMode(request.mode, contextText, sources.isNotEmpty);
    final enrichedRequest = request.copyWith(
      context: contextText,
      systemInstruction: systemPrompt,
    );

    // Step 3: Stream tokens from LLM and attach verified citations to the final chunk
    final stream = _llm.generateStream(enrichedRequest, cancelToken: cancelToken);

    await for (final chunk in stream) {
      if (chunk.isDone) {
        final sanitized = validator.sanitizeAnswer(
          chunk.accumulatedText,
          sources,
          candidateChunks: retrievedChunks,
        );
        final validatedSources = validator.validateSources(sources, retrievedChunks);
        yield AiChunk(
          delta: chunk.delta,
          accumulatedText: sanitized,
          isDone: true,
          sources: validatedSources,
          modelUsed: chunk.modelUsed,
          isAbstained: false,
          isPartialEvidence: retrievedChunks.length <= 1,
        );
      } else {
        yield chunk;
      }
    }
  }

  /// Synchronously processes an AI request with full RAG pipeline.
  Future<AiResponse> ask(AiRequest request, {String? currentUserId}) async {
    final aiEnabled = await AiConfig.isAiEnabled();
    if (!aiEnabled) {
      return AiResponse(
        answer: "AI study features are currently disabled in Settings.",
        sources: [],
        confidence: 0.0,
        usedContext: '',
      );
    }

    final userId = currentUserId ?? _resolveCurrentUserId();
    final vaultContextAllowed = await AiConfig.isVaultContextEnabled();
    const enforcer = GroundingEnforcer();
    const validator = CitationValidator();

    List<RetrievedChunk> retrievedChunks = [];
    List<AiSource> sources = [];
    String contextText = request.context ?? '';
    final effectiveMaterialIds = request.targetMaterialIds ??
        (request.materialId != null ? [request.materialId!] : null);

    if (vaultContextAllowed && (request.context == null || request.context!.isEmpty)) {
      try {
        await _ensureMaterialsIndexed(effectiveMaterialIds);

        final dynamicTopK = effectiveMaterialIds != null && effectiveMaterialIds.length > 1
            ? (effectiveMaterialIds.length * 3).clamp(5, 12)
            : 5;

        retrievedChunks = await _retriever.retrieve(RetrievalQuery(
          queryText: request.userMessage,
          userId: userId,
          workspaceId: request.workspaceContext,
          subjectId: request.subjectContext,
          materialId: request.materialId,
          materialIds: effectiveMaterialIds,
          topK: dynamicTopK,
        ));

        final groundingResult = enforcer.evaluate(
          request: request,
          candidateChunks: retrievedChunks,
        );

        if (groundingResult.shouldAbstain) {
          return groundingResult.toAbstentionResponse();
        }

        if (groundingResult.qualifyingChunks.isNotEmpty) {
          contextText = groundingResult.wrappedContext;
          sources = CitationBuilder.buildCitations(groundingResult.qualifyingChunks);
        }
      } catch (e) {
        debugPrint('RAG retrieval failed during synchronous orchestration: $e');
      }
    }

    final systemPrompt = await _buildSystemPromptForMode(request.mode, contextText, sources.isNotEmpty);
    final enrichedRequest = request.copyWith(
      context: contextText,
      systemInstruction: systemPrompt,
    );

    final rawResponse = await _llm.generate(enrichedRequest);

    final sanitizedAnswer = validator.sanitizeAnswer(
      rawResponse.answer,
      sources,
      candidateChunks: retrievedChunks,
    );
    final validatedSources = validator.validateSources(sources, retrievedChunks);

    final double computedConfidence = sources.isNotEmpty
        ? sources.map((s) => s.similarity).reduce((a, b) => a > b ? a : b)
        : (request.attachments.isNotEmpty ? 0.85 : 0.0);

    return AiResponse(
      answer: sanitizedAnswer,
      sources: validatedSources,
      confidence: computedConfidence,
      usedContext: contextText,
      modelUsed: rawResponse.modelUsed,
      finishReason: rawResponse.finishReason,
      isAbstained: false,
      isPartialEvidence: retrievedChunks.length <= 1,
    );
  }

  /// Generates a structured multiple-choice quiz on a topic or material.
  Future<void> _ensureMaterialsIndexed(List<String>? materialIds) async {
    if (documentProcessor == null || materialIds == null || materialIds.isEmpty) {
      return;
    }
    for (final id in materialIds.toSet()) {
      if (id.trim().isEmpty) continue;
      try {
        await documentProcessor!.ensureIndexed(id);
      } catch (e) {
        debugPrint('Auto-index check note ($id): $e');
      }
    }
  }

  /// Generates a strictly grounded quiz set matching syllabus/notes context.
  Future<QuizSet> generateQuiz(
    String topic, {
    String? materialId,
    List<String>? materialIds,
    String? subjectId,
    int count = 5,
    String difficulty = 'medium',
    bool isStrictGrounded = true,
  }) async {
    final userId = _resolveCurrentUserId();
    final effectiveMaterialIds = materialIds ?? (materialId != null ? [materialId] : null);
    String context = '';
    final sources = <String>[];

    List<RetrievedChunk> chunks = [];
    try {
      await _ensureMaterialsIndexed(effectiveMaterialIds);
      chunks = await _retriever.retrieve(RetrievalQuery(
        queryText: topic,
        userId: userId,
        materialId: materialId,
        materialIds: effectiveMaterialIds,
        subjectId: subjectId,
        topK: 4,
      ));
      if (chunks.isNotEmpty) {
        context = ContextBuilder.buildContextFromChunks(chunks);
        sources.addAll(chunks.map((c) => '${c.materialTitle} (p. ${c.pageNumber})'));
      }
    } catch (e) {
      debugPrint('AiOrchestrator: Failed to retrieve context for quiz ($topic): $e');
    }

    if (isStrictGrounded && chunks.isEmpty) {
      return QuizSet(
        id: 'quiz_${DateTime.now().millisecondsSinceEpoch}',
        topic: topic,
        title: 'Practice Quiz: $topic',
        questions: const [],
        sources: const [],
      );
    }

    final prompt = PromptEngine.buildQuizPrompt(
      topic: topic,
      context: context,
      count: count,
      difficulty: difficulty,
    );

    final response = await _llm.generate(AiRequest(
      mode: AiMode.quiz,
      userMessage: prompt,
      context: context,
      targetMaterialIds: effectiveMaterialIds,
      isStrictGrounded: isStrictGrounded,
      outputFormat: AiOutputFormat.json,
    ));

    final questions = _parseQuizJsonSafely(response.answer, difficulty);

    return QuizSet(
      id: 'quiz_${DateTime.now().millisecondsSinceEpoch}',
      topic: topic,
      title: 'Practice Quiz: $topic',
      questions: questions,
      sources: sources.toSet().toList(),
    );
  }

  /// Generates an editable active-recall flashcard deck.
  Future<List<FlashcardItem>> generateFlashcards(
    String topic, {
    String? materialId,
    List<String>? materialIds,
    int count = 5,
    String difficulty = 'medium',
    bool isStrictGrounded = true,
  }) async {
    final userId = _resolveCurrentUserId();
    final effectiveMaterialIds = materialIds ?? (materialId != null ? [materialId] : null);
    String context = '';

    List<RetrievedChunk> chunks = [];
    try {
      await _ensureMaterialsIndexed(effectiveMaterialIds);
      chunks = await _retriever.retrieve(RetrievalQuery(
        queryText: topic,
        userId: userId,
        materialId: materialId,
        materialIds: effectiveMaterialIds,
        topK: 4,
      ));
      if (chunks.isNotEmpty) {
        context = ContextBuilder.buildContextFromChunks(chunks);
      }
    } catch (e) {
      debugPrint('AiOrchestrator: Failed to retrieve context for flashcards ($topic): $e');
    }

    if (isStrictGrounded && chunks.isEmpty) {
      return const [];
    }

    final prompt = PromptEngine.buildFlashcardsPrompt(
      topic: topic,
      context: context,
      count: count,
      difficulty: difficulty,
    );

    final response = await _llm.generate(AiRequest(
      mode: AiMode.flashcards,
      userMessage: prompt,
      context: context,
      targetMaterialIds: effectiveMaterialIds,
      isStrictGrounded: isStrictGrounded,
      outputFormat: AiOutputFormat.json,
    ));

    return _parseFlashcardsJsonSafely(response.answer, topic, difficulty);
  }

  /// Generates a strictly grounded examination summary of study materials.
  Future<AiResponse> generateSummary({
    required String topic,
    String? materialId,
    List<String>? materialIds,
    String? subjectId,
    SummaryDepth depth = SummaryDepth.detailed,
    bool isStrictGrounded = true,
  }) async {
    final userId = _resolveCurrentUserId();
    final effectiveMaterialIds = materialIds ?? (materialId != null ? [materialId] : null);

    List<RetrievedChunk> retrievedChunks = [];
    try {
      await _ensureMaterialsIndexed(effectiveMaterialIds);
      retrievedChunks = await _retriever.retrieve(RetrievalQuery(
        queryText: topic,
        userId: userId,
        materialId: materialId,
        materialIds: effectiveMaterialIds,
        subjectId: subjectId,
        topK: 6,
      ));
    } catch (e) {
      debugPrint('AiOrchestrator: Failed to retrieve context for summary ($topic): $e');
    }

    const enforcer = GroundingEnforcer();
    final groundingResult = enforcer.evaluate(
      request: AiRequest(
        mode: AiMode.summary,
        userMessage: topic,
        materialId: materialId,
        targetMaterialIds: effectiveMaterialIds,
        isStrictGrounded: isStrictGrounded,
      ),
      candidateChunks: retrievedChunks,
    );

    if (groundingResult.shouldAbstain) {
      return groundingResult.toAbstentionResponse();
    }

    final prompt = PromptEngine.buildSummaryPrompt(
      context: groundingResult.wrappedContext,
      title: topic,
      depth: depth,
    );

    final rawResponse = await _llm.generate(AiRequest(
      mode: AiMode.summary,
      userMessage: prompt,
      context: groundingResult.wrappedContext,
      targetMaterialIds: effectiveMaterialIds,
      isStrictGrounded: isStrictGrounded,
    ));

    final sources = CitationBuilder.buildCitations(groundingResult.qualifyingChunks);
    const validator = CitationValidator();
    final sanitized = validator.sanitizeAnswer(
      rawResponse.answer,
      sources,
      candidateChunks: groundingResult.qualifyingChunks,
    );
    final validatedSources = validator.validateSources(sources, groundingResult.qualifyingChunks);

    return AiResponse(
      answer: sanitized,
      sources: validatedSources,
      confidence: groundingResult.confidence,
      usedContext: groundingResult.wrappedContext,
      modelUsed: rawResponse.modelUsed,
      finishReason: rawResponse.finishReason,
      isAbstained: false,
      isPartialEvidence: groundingResult.isPartialEvidence,
    );
  }

  /// Generates an exam study plan roadmap.
  Future<StudyPlan> generateStudyPlan({
    required String subject,
    required List<String> topics,
    required int days,
    required String dailyStudyTime,
    String? difficulty,
  }) async {
    final prompt = PromptEngine.buildStudyPlanPrompt(
      subject: subject,
      topics: topics,
      days: days,
      dailyStudyTime: dailyStudyTime,
      difficulty: difficulty,
    );

    final response = await _llm.generate(AiRequest(
      mode: AiMode.studyPlan,
      userMessage: prompt,
      outputFormat: AiOutputFormat.json,
    ));

    final items = _parseStudyPlanJsonSafely(response.answer, days, topics);

    return StudyPlan(
      id: 'plan_${DateTime.now().millisecondsSinceEpoch}',
      title: '$days-Day Revision Plan: $subject',
      subject: subject,
      items: items,
      totalDays: days,
    );
  }

  /// Suggests organizational metadata for an imported file or note.
  Future<SmartOrganizationSuggestion> suggestOrganization(
    String documentContent, {
    String? rawFileName,
    List<String> existingSubjects = const [],
    List<String> existingFolders = const [],
    List<String> existingLabels = const [],
  }) async {
    final prompt = PromptEngine.buildOrganizationPrompt(
      documentContent: documentContent,
      rawFileName: rawFileName,
      existingSubjects: existingSubjects,
      existingFolders: existingFolders,
      existingLabels: existingLabels,
    );

    try {
      final response = await _llm.generate(AiRequest(
        mode: AiMode.classify,
        userMessage: prompt,
        outputFormat: AiOutputFormat.json,
      ));

      final cleaned = response.answer.replaceAll('```json', '').replaceAll('```', '').trim();
      final decoded = jsonDecode(cleaned);
      if (decoded is Map) {
        return SmartOrganizationSuggestion.fromMap(Map<String, dynamic>.from(decoded));
      }
    } catch (e) {
      debugPrint('AI organization suggestion parsing fallback: $e');
    }

    // Heuristic Fallback if offline or parsing failed
    final title = rawFileName != null && rawFileName.isNotEmpty
        ? rawFileName.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '').replaceAll('_', ' ')
        : 'Study Note';

    return SmartOrganizationSuggestion(
      suggestedTitle: title,
      suggestedSubject: existingSubjects.isNotEmpty ? existingSubjects.first : 'General Studies',
      suggestedFolder: existingFolders.isNotEmpty ? existingFolders.first : null,
      suggestedLabels: ['Notes'],
      confidence: 0.7,
      rationale: 'Generated from document naming and structure.',
    );
  }

  /// Triggers background document indexing via [DocumentProcessor].
  Future<void> indexMaterial(String materialId) async {
    if (documentProcessor != null) {
      await documentProcessor!.processDocument(materialId);
    }
  }

  // --- Legacy Interface Compatibility ---

  Future<AiResponse> askQuestion({
    required String query,
    required String mode,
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

    final chatHistory = history?.map((h) => AiChatMessage(role: 'user', content: h)).toList() ?? [];

    AiMode aiMode = AiMode.documentQa;
    if (mode == 'summarize') aiMode = AiMode.summary;
    if (mode == 'tutor') aiMode = AiMode.tutor;
    if (mode == 'quiz') aiMode = AiMode.quiz;
    if (mode == 'explain') aiMode = AiMode.explain;

    return ask(AiRequest(
      mode: aiMode,
      userMessage: query,
      attachments: attachments,
      conversationHistory: chatHistory,
    ));
  }

  /// Direct streaming Q&A against a specific uploaded material.
  Stream<AiChunk> askMaterialStream({
    required String materialId,
    required String question,
    String? materialTitle,
    AiCancelToken? cancelToken,
  }) {
    return askStream(
      AiRequest(
        mode: AiMode.documentQa,
        userMessage: question,
        materialId: materialId,
        materialTitle: materialTitle,
      ),
      cancelToken: cancelToken,
    );
  }

  /// Direct synchronous Q&A against a specific uploaded material.
  Future<AiResponse> askMaterial({
    required String materialId,
    required String question,
    String? materialTitle,
  }) {
    return ask(
      AiRequest(
        mode: AiMode.documentQa,
        userMessage: question,
        materialId: materialId,
        materialTitle: materialTitle,
      ),
    );
  }

  // --- Helper Methods ---

  String _resolveCurrentUserId() {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) return user.id;
    } catch (_) {}
    return 'guest';
  }

  Future<String> _buildSystemPromptForMode(AiMode mode, String context, bool hasGroundedSources) async {
    return AiConfig.getAcademicSystemPrompt(
      isSocratic: mode == AiMode.tutor,
      isGrounded: mode == AiMode.documentQa || hasGroundedSources,
    );
  }

  List<QuizQuestion> _parseQuizJsonSafely(String raw, String defaultDifficulty) {
    try {
      final cleaned = raw.replaceAll('```json', '').replaceAll('```', '').trim();
      final decoded = jsonDecode(cleaned);
      if (decoded is List) {
        final list = <QuizQuestion>[];
        for (final item in decoded) {
          if (item is Map) {
            final q = QuizQuestion.fromMap(Map<String, dynamic>.from(item));
            if (q.isValid) {
              list.add(q);
            }
          }
        }
        if (list.isNotEmpty) return list;
      }
    } catch (e) {
      debugPrint('AiOrchestrator: JSON parsing failed for quiz: $e');
    }

    return const [];
  }

  List<FlashcardItem> _parseFlashcardsJsonSafely(String raw, String topic, String difficulty) {
    try {
      final cleaned = raw.replaceAll('```json', '').replaceAll('```', '').trim();
      final decoded = jsonDecode(cleaned);
      if (decoded is List) {
        final list = <FlashcardItem>[];
        for (final item in decoded) {
          if (item is Map) {
            final card = FlashcardItem.fromMap(Map<String, dynamic>.from(item));
            if (card.isValid) {
              list.add(card);
            }
          }
        }
        if (list.isNotEmpty) return list;
      }
    } catch (e) {
      debugPrint('AiOrchestrator: JSON parsing failed for flashcards: $e');
    }

    return const [];
  }

  List<StudyPlanItem> _parseStudyPlanJsonSafely(String raw, int totalDays, List<String> topics) {
    try {
      final cleaned = raw.replaceAll('```json', '').replaceAll('```', '').trim();
      final decoded = jsonDecode(cleaned);
      if (decoded is List) {
        final list = <StudyPlanItem>[];
        for (final item in decoded) {
          if (item is Map) {
            list.add(StudyPlanItem.fromMap(Map<String, dynamic>.from(item)));
          }
        }
        if (list.isNotEmpty) return list;
      }
    } catch (e) {
      debugPrint('AiOrchestrator: JSON parsing failed for study plan: $e');
    }

    final list = <StudyPlanItem>[];
    for (int i = 1; i <= totalDays; i++) {
      final topic = topics.isNotEmpty ? topics[(i - 1) % topics.length] : 'Core Principles';
      list.add(StudyPlanItem(
        day: i,
        topic: topic,
        goal: 'Review $topic lecture notes and formulas',
        suggestedActivity: 'Solve 3 practice problems and review edge cases',
        revisionCheckpoint: 'Active recall check on $topic invariants',
        isCompleted: i == 1,
      ));
    }
    return list;
  }
}
