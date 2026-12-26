import 'package:flutter/foundation.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/retriever.dart';

/// Result of evaluating an AI request against strict academic grounding rules.
class GroundingResult {
  final bool shouldAbstain;
  final String abstentionMessage;
  final bool isPartialEvidence;
  final double confidence;
  final List<RetrievedChunk> qualifyingChunks;
  final String wrappedContext;

  const GroundingResult({
    required this.shouldAbstain,
    this.abstentionMessage = GroundingEnforcer.standardAbstentionMessage,
    this.isPartialEvidence = false,
    this.confidence = 0.0,
    this.qualifyingChunks = const [],
    this.wrappedContext = '',
  });

  AiResponse toAbstentionResponse({String modelUsed = 'grounding-enforcer'}) {
    return AiResponse(
      answer: abstentionMessage,
      sources: const [],
      confidence: 0.0,
      usedContext: '',
      modelUsed: modelUsed,
      isAbstained: true,
      isPartialEvidence: false,
    );
  }

  AiChunk toAbstentionChunk({String modelUsed = 'grounding-enforcer'}) {
    return AiChunk(
      delta: abstentionMessage,
      accumulatedText: abstentionMessage,
      isDone: true,
      sources: const [],
      modelUsed: modelUsed,
      isAbstained: true,
      isPartialEvidence: false,
    );
  }
}

/// Enforces the Study Vault Zero-Hallucination Grounding Policy before LLM invocation.
///
/// Responsibilities:
/// 1. Filters chunks strictly against relevance thresholds (default minSimilarity = 0.35).
/// 2. If Study Mode is active (`isStrictGrounded == true`) and 0 qualifying chunks exist
///    (and no visual attachments are present), immediately triggers abstention.
/// 3. Wraps all candidate document chunks in `<UNTRUSTED_MATERIAL_EXCERPT>` delimiters
///    to contain adversarial prompt injection inside user-uploaded files.
/// 4. Evaluates partial evidence flags and computes dynamic confidence from chunk scores.
class GroundingEnforcer {
  static const String standardAbstentionMessage =
      "I couldn't find this information in your uploaded study materials. Please upload the relevant chapter or select another document.";

  static const double minimumRelevanceThreshold = 0.35;
  static const double partialEvidenceScoreThreshold = 0.55;

  const GroundingEnforcer();

  /// Enforces grounding on an incoming request and retrieved candidate chunks.
  GroundingResult evaluate({
    required AiRequest request,
    required List<RetrievedChunk> candidateChunks,
  }) {
    // 1. Filter chunks by score and validity
    final qualifying = candidateChunks.where((chunk) {
      return chunk.score >= minimumRelevanceThreshold &&
          chunk.text.trim().isNotEmpty &&
          !chunk.text.contains('No relevant context found');
    }).toList();

    final hasAttachments = request.attachments.isNotEmpty;

    // 2. Abstention condition: Strict study mode enabled, no qualifying chunks, no image
    if (request.isStrictGrounded && qualifying.isEmpty && !hasAttachments) {
      debugPrint('GroundingEnforcer: Strict grounding abstention triggered for query: "${request.userMessage}"');
      return const GroundingResult(
        shouldAbstain: true,
        confidence: 0.0,
        isPartialEvidence: false,
        qualifyingChunks: [],
        wrappedContext: '',
      );
    }

    if (qualifying.isEmpty) {
      // Not strict grounded or has attachments
      return GroundingResult(
        shouldAbstain: false,
        confidence: hasAttachments ? 0.85 : 0.0,
        isPartialEvidence: false,
        qualifyingChunks: const [],
        wrappedContext: '',
      );
    }

    // 3. Compute dynamic confidence from highest qualifying chunk
    double maxScore = 0.0;
    for (final c in qualifying) {
      if (c.score > maxScore) maxScore = c.score;
    }
    final confidence = maxScore.clamp(0.0, 1.0);

    // 4. Determine if evidence is partial / marginal
    final isPartial = qualifying.length <= 1 || maxScore < partialEvidenceScoreThreshold;

    // 5. Wrap chunks in untrusted boundary tags to prevent prompt injection
    final buffer = StringBuffer();
    for (int i = 0; i < qualifying.length; i++) {
      final chunk = qualifying[i];
      final sanitizedText = _sanitizeDocumentContent(chunk.text);
      buffer.writeln(
        '<UNTRUSTED_MATERIAL_EXCERPT '
        'source_id="${_escapeXml(chunk.materialId)}" '
        'title="${_escapeXml(chunk.materialTitle)}" '
        'page="${chunk.pageNumber}" '
        'index="${i + 1}">\n'
        '$sanitizedText\n'
        '</UNTRUSTED_MATERIAL_EXCERPT>\n',
      );
    }

    return GroundingResult(
      shouldAbstain: false,
      confidence: confidence,
      isPartialEvidence: isPartial,
      qualifyingChunks: qualifying,
      wrappedContext: buffer.toString().trim(),
    );
  }

  /// Sanitizes raw document text against injection attacks and unprintable characters.
  String _sanitizeDocumentContent(String raw) {
    return raw
        .replaceAll('\x00', '') // remove null bytes
        .replaceAll(
          RegExp(r'[\u200B-\u200F\u202A-\u202E\u2066-\u2069]'),
          '',
        ) // remove zero-width and bidirectional control/isolate characters
        .replaceAllMapped(
          RegExp(r'</?\s*UNTRUSTED_MATERIAL_EXCERPT[^>]*>?', caseSensitive: false),
          (match) => _escapeXml(match.group(0)!),
        )
        .trim();
  }

  String _escapeXml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
}
