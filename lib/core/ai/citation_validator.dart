import 'package:flutter/foundation.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/retriever.dart';

/// Validates citations emitted by the LLM against retrieved ground-truth chunks
/// to prevent fabricated source documents, non-existent pages, or hallucinated references.
class CitationValidator {
  const CitationValidator();

  /// Regex pattern matching bracketed document citations:
  /// Examples:
  /// - [Doc: Lecture_Notes.pdf, Page: 4]
  /// - [Doc: Biology Chapter 1, Page: 12]
  /// - [Source 1, Page 4]
  /// - [Source 2]
  static final RegExp _citationRegex = RegExp(
    r'\[(?:Doc:\s*([^,\]]+?)(?:,\s*Page:?\s*(\d+))?|Source\s*(\d+)(?:,\s*Page:?\s*(\d+))?|Source:\s*([^,\]]+))\]',
    caseSensitive: false,
  );

  bool _titlesMatch(String a, String b) {
    if (a == b) return true;
    if (a.length >= 4 && b.contains(a)) return true;
    if (b.length >= 4 && a.contains(b)) return true;
    return false;
  }

  /// Sanitizes text emitted by the LLM by removing or correcting fabricated citations.
  String sanitizeAnswer(
    String rawAnswer,
    List<AiSource> candidateSources, {
    List<RetrievedChunk>? candidateChunks,
  }) {
    if (rawAnswer.trim().isEmpty || candidateSources.isEmpty) {
      // If there are no candidate sources, any bracketed citation in the answer is a fabrication!
      return rawAnswer.replaceAllMapped(_citationRegex, (match) => '');
    }

    final validTitles = candidateSources
        .map((s) => s.fileName.toLowerCase().trim())
        .where((t) => t.isNotEmpty)
        .toSet();
    final validPageMap = <String, Set<int>>{};

    // Map document titles to verified page numbers
    if (candidateChunks != null) {
      for (final chunk in candidateChunks) {
        final docKey = chunk.materialTitle.toLowerCase().trim();
        validPageMap.putIfAbsent(docKey, () => <int>{}).add(chunk.pageNumber);
      }
    }
    for (final src in candidateSources) {
      final docKey = src.fileName.toLowerCase().trim();
      validPageMap.putIfAbsent(docKey, () => <int>{}).add(src.pageNumber);
    }

    return rawAnswer.replaceAllMapped(_citationRegex, (match) {
      final fullMatch = match.group(0)!;

      // Type 1: [Doc: Title, Page: N]
      final docTitle = match.group(1);
      final docPage = match.group(2);

      if (docTitle != null) {
        final cleanTitle = docTitle.toLowerCase().trim();
        final matchesKnownDoc = validTitles.any(
          (t) => _titlesMatch(t, cleanTitle),
        );

        if (!matchesKnownDoc) {
          debugPrint('CitationValidator: Suppressing fabricated document title: "$docTitle"');
          return ''; // Strip fabricated document citation
        }

        if (docPage != null) {
          final pageNum = int.tryParse(docPage);
          if (pageNum != null) {
            final verifiedPages = validPageMap[cleanTitle] ??
                validPageMap.entries
                    .firstWhere(
                      (e) => _titlesMatch(e.key, cleanTitle),
                      orElse: () => MapEntry('', <int>{}),
                    )
                    .value;

            if (verifiedPages.isNotEmpty && !verifiedPages.contains(pageNum)) {
              debugPrint('CitationValidator: Suppressing fabricated page number $pageNum for "$docTitle" (Verified: $verifiedPages)');
              // Strip invalid page number instead of rewriting to an arbitrary page
              return '[Doc: $docTitle]';
            }
          }
        }
        return fullMatch;
      }

      // Type 2: [Source N, Page P] or [Source N]
      final sourceIndexStr = match.group(3);
      final sourcePageStr = match.group(4);

      if (sourceIndexStr != null) {
        final idx = int.tryParse(sourceIndexStr);
        if (idx == null || idx < 1 || idx > candidateSources.length) {
          debugPrint('CitationValidator: Suppressing out-of-bounds source index: $sourceIndexStr');
          return '';
        }

        final source = candidateSources[idx - 1];
        if (sourcePageStr != null) {
          final pageNum = int.tryParse(sourcePageStr);
          if (pageNum != null && source.pageNumber > 0 && source.pageNumber != pageNum) {
            debugPrint('CitationValidator: Suppressing fabricated page number $pageNum for Source $idx (Verified: ${source.pageNumber})');
            return '[Source $idx]';
          }
        }
        return fullMatch;
      }

      // Type 3: [Source: Title]
      final altTitle = match.group(5);
      if (altTitle != null) {
        final cleanTitle = altTitle.toLowerCase().trim();
        final exists = validTitles.any((t) => _titlesMatch(t, cleanTitle));
        if (!exists) {
          debugPrint('CitationValidator: Suppressing fabricated title: "$altTitle"');
          return '';
        }
      }

      return fullMatch;
    }).replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  }

  /// Validates candidate `AiSource` items against retrieved chunks, removing phantom sources.
  List<AiSource> validateSources(
    List<AiSource> candidateSources,
    List<RetrievedChunk> retrievedChunks,
  ) {
    if (retrievedChunks.isEmpty) return const [];

    final validMaterialIds = retrievedChunks.map((c) => c.materialId).toSet();
    return candidateSources.where((s) => validMaterialIds.contains(s.fileId)).toList();
  }

  /// Determines whether raw LLM text contained any fabricated citations.
  bool hasFabrications(
    String rawAnswer,
    List<AiSource> candidateSources, {
    List<RetrievedChunk>? candidateChunks,
  }) {
    final sanitized = sanitizeAnswer(
      rawAnswer,
      candidateSources,
      candidateChunks: candidateChunks,
    );
    String normalizeWhitespace(String input) =>
        input.replaceAll(RegExp(r'\s+'), ' ').trim();
    return normalizeWhitespace(sanitized) != normalizeWhitespace(rawAnswer);
  }
}
