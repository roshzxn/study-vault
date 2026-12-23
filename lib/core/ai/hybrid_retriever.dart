import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:study_vault/core/ai/embedding_service.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/retriever.dart';
import 'package:study_vault/core/database/local_db_service.dart';

/// Secure Hybrid Retriever combining semantic vector similarity and keyword search.
///
/// Multi-Tenant Security & Ownership Guarantees:
/// 1. Queries strictly verify that chunks belong to the authenticated `user_id` OR to a material
///    where the user has an active, unexpired, unrevoked share grant.
/// 2. Chunks from unauthorized users or private workspaces are strictly excluded before ranking.
class HybridRetriever implements Retriever {
  final EmbeddingService embeddingService;
  final LocalDbService _localDb;

  HybridRetriever({
    required this.embeddingService,
    LocalDbService? localDb,
  })  : _localDb = localDb ?? LocalDbService.instance;

  static const Set<String> _stopwords = {
    'the', 'and', 'for', 'are', 'but', 'not', 'you', 'all', 'can', 'had', 'her',
    'was', 'one', 'our', 'out', 'day', 'get', 'has', 'him', 'his', 'how', 'its',
    'may', 'new', 'now', 'old', 'see', 'two', 'who', 'did', 'let', 'put', 'say',
    'she', 'too', 'use', 'what', 'when', 'where', 'which', 'while', 'with',
    'from', 'that', 'this', 'they', 'them', 'then', 'than', 'into', 'over',
    'your', 'will', 'would', 'could', 'should', 'about', 'after', 'again',
    'also', 'because', 'been', 'before', 'being', 'between', 'both', 'does',
    'done', 'each', 'even', 'here', 'just', 'like', 'make', 'many', 'more',
    'most', 'much', 'must', 'only', 'other', 'same', 'some', 'such', 'take',
    'their', 'there', 'these', 'those', 'very', 'want', 'well', 'were', 'why',
  };

  /// Tokenizes text into whole-word term frequency counts (case-insensitive).
  Map<String, int> _computeTermCounts(String text) {
    final counts = <String, int>{};
    if (text.isEmpty) return counts;
    for (final token in text.toLowerCase().split(RegExp(r'[^\w]+'))) {
      if (token.length >= 3) {
        counts[token] = (counts[token] ?? 0) + 1;
      }
    }
    return counts;
  }

  /// Computes a normalized BM25-inspired keyword score in [0.0, 0.95].
  double _computeBm25Score({
    required Set<String> queryTokens,
    required Map<String, int> textTermCounts,
    required Map<String, int> titleTermCounts,
    required int textLength,
  }) {
    if (queryTokens.isEmpty || textLength == 0) return 0.0;
    double termFrequencyScore = 0.0;
    const double k1 = 1.2;
    const double b = 0.75;
    final double lenNorm = (1.0 - b) + (b * (textLength / 400.0).clamp(0.5, 3.0));

    for (final token in queryTokens) {
      final bodyTf = textTermCounts[token] ?? 0;
      final titleTf = titleTermCounts[token] ?? 0;
      final tf = bodyTf + (titleTf * 2);

      if (tf > 0) {
        final double bm25Tf = (tf * (k1 + 1.0)) / (tf + (k1 * lenNorm));
        termFrequencyScore += bm25Tf;
      }
    }

    if (termFrequencyScore <= 0.0) return 0.0;
    return (termFrequencyScore / (queryTokens.length * 2.2)).clamp(0.0, 0.95);
  }

  @override
  Future<List<RetrievedChunk>> retrieve(RetrievalQuery query) async {
    final cleanQuery = query.queryText.trim();
    if (cleanQuery.isEmpty) return [];

    try {
      // 1. Resolve authorized material IDs for the active user
      final authorizedMaterials = await _resolveAuthorizedMaterials(query);
      if (authorizedMaterials.isEmpty) {
        return [];
      }

      final materialIdList = authorizedMaterials.keys.toList();

      // 2. Compute query embedding for semantic vector search
      List<double> queryVector = [];
      try {
        queryVector = await embeddingService.embed(
          AiEmbeddingInput(
            text: cleanQuery,
            taskType: AiEmbeddingTaskType.retrievalQuery,
          ),
        );
      } catch (e) {
        debugPrint('Query embedding generation error: $e');
      }

      // 3. Perform local vector retrieval & keyword retrieval on document_chunks
      final db = await _localDb.database;
      final placeholders = List.filled(materialIdList.length, '?').join(',');

      final chunkRows = await db.rawQuery(
        '''
        SELECT dc.*, m.title as material_title
        FROM document_chunks dc
        JOIN materials m ON dc.material_id = m.id
        WHERE dc.material_id IN ($placeholders)
        ORDER BY dc.page_number ASC, dc.chunk_index ASC
        ''',
        materialIdList,
      );

      final Map<String, RetrievedChunk> vectorMatches = {};
      final Map<String, RetrievedChunk> keywordMatches = {};

      // Tokenize query for keyword matching (filter common English stopwords)
      final queryTokens = cleanQuery
          .toLowerCase()
          .split(RegExp(r'[^\w]+'))
          .where((t) => t.length >= 3 && !_stopwords.contains(t))
          .toSet();

      // Evaluate chunks
      for (final row in chunkRows) {
        final chunkId = row['id'] as String;
        final materialId = row['material_id'] as String;
        final title = (row['material_title'] as String?) ?? authorizedMaterials[materialId] ?? 'Material';
        final pageNum = (row['page_number'] as num?)?.toInt() ?? 1;
        final chunkIdx = (row['chunk_index'] as num?)?.toInt() ?? 0;
        final text = (row['text'] as String?) ?? '';
        final embStr = row['embedding'] as String?;

        // Semantic Vector Scoring
        if (queryVector.isNotEmpty && embStr != null && embStr.isNotEmpty) {
          try {
            final List<dynamic> rawList = jsonDecode(embStr);
            final List<double> chunkVector = rawList.map((e) => (e as num).toDouble()).toList();
            final sim = embeddingService.calculateCosineSimilarity(queryVector, chunkVector);
            if (sim >= query.minSimilarity) {
              vectorMatches[chunkId] = RetrievedChunk(
                chunkId: chunkId,
                materialId: materialId,
                materialTitle: title,
                pageNumber: pageNum,
                chunkIndex: chunkIdx,
                text: text,
                score: sim,
                matchType: 'semantic',
              );
            }
          } catch (e) {
            debugPrint('HybridRetriever: Error computing cosine similarity for chunk $chunkId: $e');
          }
        }

        // Keyword / BM25 Term Frequency with Length Normalization
        if (queryTokens.isNotEmpty && text.isNotEmpty) {
          final textTermCounts = _computeTermCounts(text);
          final titleTermCounts = _computeTermCounts(title);
          final bm25Score = _computeBm25Score(
            queryTokens: queryTokens,
            textTermCounts: textTermCounts,
            titleTermCounts: titleTermCounts,
            textLength: text.length,
          );

          if (bm25Score > 0.0) {
            keywordMatches[chunkId] = RetrievedChunk(
              chunkId: chunkId,
              materialId: materialId,
              materialTitle: title,
              pageNumber: pageNum,
              chunkIndex: chunkIdx,
              text: text,
              score: bm25Score,
              matchType: queryVector.isEmpty ? 'bm25_offline' : 'keyword',
            );
          }
        }
      }

      // If document_chunks had no hits, search material full text / notes as fallback
      if (vectorMatches.isEmpty && keywordMatches.isEmpty) {
        final fallbackHits = await _searchMaterialsContentFallback(
          query,
          authorizedMaterials,
          queryTokens,
        );
        if (fallbackHits.isNotEmpty) {
          return fallbackHits.take(query.topK).toList();
        }

        // If user explicitly scoped specific materials (e.g. "Summarize", "Explain simply",
        // "Compare documents", "Create quiz") or used a broad study task prompt on a scoped
        // subject, inject representative chunks in reading order instead of falsely abstaining.
        final hasExplicitMaterialScope =
            (query.materialId != null && query.materialId!.trim().isNotEmpty) ||
            (query.materialIds != null && query.materialIds!.any((id) => id.trim().isNotEmpty));
        final hasBroadIntentWithSubjectScope =
            (query.subjectId != null && query.subjectId!.trim().isNotEmpty) &&
            _isBroadStudyTaskQuery(cleanQuery);

        if (hasExplicitMaterialScope || hasBroadIntentWithSubjectScope) {
          if (chunkRows.isNotEmpty) {
            return _selectRepresentativeChunks(
              chunkRows: chunkRows,
              authorizedMaterials: authorizedMaterials,
              topK: query.topK,
            );
          }
          final broadFallbackHits = await _searchMaterialsContentFallback(
            query,
            authorizedMaterials,
            queryTokens,
            allowBroadSelectedFallback: true,
          );
          if (broadFallbackHits.isNotEmpty) {
            return broadFallbackHits.take(query.topK).toList();
          }
        }
      }

      // 4. Hybrid Merge & Reciprocal Rank Fusion
      final allChunkIds = {...vectorMatches.keys, ...keywordMatches.keys};
      final scoredChunks = <RetrievedChunk>[];

      for (final id in allChunkIds) {
        final v = vectorMatches[id];
        final k = keywordMatches[id];

        final double vScore = v?.score ?? 0.0;
        final double kScore = k?.score ?? 0.0;

        double finalScore;
        String matchType;

        if (v != null && k != null) {
          finalScore = (vScore * 0.7) + (kScore * 0.3);
          matchType = 'hybrid';
        } else if (v != null) {
          finalScore = vScore;
          matchType = 'semantic';
        } else {
          finalScore = kScore;
          matchType = queryVector.isEmpty ? 'bm25_offline' : 'keyword';
        }

        final base = v ?? k!;
        scoredChunks.add(RetrievedChunk(
          chunkId: base.chunkId,
          materialId: base.materialId,
          materialTitle: base.materialTitle,
          pageNumber: base.pageNumber,
          chunkIndex: base.chunkIndex,
          text: base.text,
          score: finalScore,
          matchType: matchType,
          metadata: base.metadata,
        ));
      }

      // 5. Rank by score descending and deduplicate redundant chunks
      scoredChunks.sort((a, b) => b.score.compareTo(a.score));
      final uniqueChunks = <RetrievedChunk>[];
      final seenKeys = <String>{};

      for (final chunk in scoredChunks) {
        final snippet = chunk.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        final prefix = snippet.length > 80 ? snippet.substring(0, 80) : snippet;
        final key = '${chunk.materialId}_${chunk.pageNumber}_$prefix';
        if (!seenKeys.contains(key)) {
          seenKeys.add(key);
          uniqueChunks.add(chunk);
        }
        if (uniqueChunks.length >= query.topK) break;
      }
      return uniqueChunks;
    } catch (e) {
      debugPrint('Hybrid retrieval failed: $e');
      return [];
    }
  }

  /// Securely discovers all material IDs that the current user is authorized to read.
  Future<Map<String, String>> _resolveAuthorizedMaterials(RetrievalQuery query) async {
    final db = await _localDb.database;
    final Map<String, String> materials = {}; // materialId -> title

    // 1. User's own active materials
    final whereClauses = <String>['user_id = ?', 'is_archived = 0', 'deleted_at IS NULL'];
    final whereArgs = <dynamic>[query.userId];
    Set<String>? subjectFilterIds;

    if (query.materialIds != null && query.materialIds!.isNotEmpty) {
      final placeholders = List.filled(query.materialIds!.length, '?').join(',');
      whereClauses.add('id IN ($placeholders)');
      whereArgs.addAll(query.materialIds!);
    } else if (query.materialId != null && query.materialId!.isNotEmpty) {
      whereClauses.add('id = ?');
      whereArgs.add(query.materialId);
    }
    if (query.subjectId != null && query.subjectId!.isNotEmpty) {
      final rawSubj = query.subjectId!.trim();
      final resolvedIds = <String>{rawSubj};
      try {
        final subjectRows = await db.query(
          'academic_subjects',
          columns: ['id'],
          where:
              'user_id = ? AND deleted_at IS NULL AND (LOWER(id) = LOWER(?) OR LOWER(name) = LOWER(?) OR LOWER(code) = LOWER(?))',
          whereArgs: [query.userId, rawSubj, rawSubj, rawSubj],
        );
        for (final sr in subjectRows) {
          final sid = sr['id'] as String?;
          if (sid != null && sid.isNotEmpty) resolvedIds.add(sid);
        }
      } catch (e) {
        debugPrint('HybridRetriever: Error resolving subject filter "$rawSubj": $e');
      }
      subjectFilterIds = resolvedIds;
      final subjPlaceholders = List.filled(resolvedIds.length, '?').join(',');
      whereClauses.add('subject_id IN ($subjPlaceholders)');
      whereArgs.addAll(resolvedIds);
    }
    if (query.workspaceId != null && query.workspaceId!.isNotEmpty) {
      whereClauses.add('workspace_id = ?');
      whereArgs.add(query.workspaceId);
    }
    if (query.academicPeriodId != null && query.academicPeriodId!.isNotEmpty) {
      whereClauses.add('academic_period_id = ?');
      whereArgs.add(query.academicPeriodId);
    }

    final ownRows = await db.query(
      'materials',
      columns: ['id', 'title'],
      where: whereClauses.join(' AND '),
      whereArgs: whereArgs,
    );

    for (final r in ownRows) {
      materials[r['id'] as String] = (r['title'] as String?) ?? 'Study Material';
    }

    // 2. Active shared materials (if includeShared is true and specific single material is not isolated)
    if (query.includeShared && query.materialId == null) {
      try {
        final shareWhereClauses = <String>[
          's.recipient_id = ?',
          "s.status = 'active'",
          's.revoked_at IS NULL',
          "(s.expires_at IS NULL OR datetime(s.expires_at) > datetime('now'))",
          'm.deleted_at IS NULL',
          'm.is_archived = 0',
        ];
        final shareWhereArgs = <dynamic>[query.userId];

        if (query.materialIds != null && query.materialIds!.isNotEmpty) {
          final placeholders = List.filled(query.materialIds!.length, '?').join(',');
          shareWhereClauses.add('s.resource_id IN ($placeholders)');
          shareWhereArgs.addAll(query.materialIds!);
        }
        if (subjectFilterIds != null && subjectFilterIds.isNotEmpty) {
          final subjPlaceholders = List.filled(subjectFilterIds.length, '?').join(',');
          shareWhereClauses.add('m.subject_id IN ($subjPlaceholders)');
          shareWhereArgs.addAll(subjectFilterIds);
        }
        if (query.workspaceId != null && query.workspaceId!.isNotEmpty) {
          shareWhereClauses.add('m.workspace_id = ?');
          shareWhereArgs.add(query.workspaceId);
        }
        if (query.academicPeriodId != null && query.academicPeriodId!.isNotEmpty) {
          shareWhereClauses.add('m.academic_period_id = ?');
          shareWhereArgs.add(query.academicPeriodId);
        }

        final shareRows = await db.rawQuery(
          '''
          SELECT s.resource_id, m.title
          FROM shares s
          JOIN materials m ON s.resource_id = m.id
          WHERE ${shareWhereClauses.join(' AND ')}
          ''',
          shareWhereArgs,
        );

        for (final r in shareRows) {
          materials[r['resource_id'] as String] = (r['title'] as String?) ?? 'Shared Material';
        }
      } catch (e) {
        debugPrint('HybridRetriever: Error querying shared materials for user ${query.userId}: $e');
      }
    }

    return materials;
  }

  /// Returns true when the prompt is a generic study directive (e.g. "Summarize", "Explain simply")
  /// rather than a specific factual lookup that should abstain if missing.
  bool _isBroadStudyTaskQuery(String queryText) {
    final lower = queryText.toLowerCase();
    const broadPhrases = [
      'summarize',
      'summary',
      'explain',
      'overview',
      'review',
      'key points',
      'takeaways',
      'flashcards',
      'quiz',
      'compare',
      'notes',
      'study guide',
    ];
    return broadPhrases.any((p) => lower.contains(p));
  }

  /// Distributes representative chunks evenly across all selected/authorized materials
  /// in ascending page/chunk order so multi-document selection and broad prompts receive
  /// balanced context from every chosen source.
  List<RetrievedChunk> _selectRepresentativeChunks({
    required List<Map<String, Object?>> chunkRows,
    required Map<String, String> authorizedMaterials,
    required int topK,
  }) {
    final byMaterial = <String, List<RetrievedChunk>>{};
    for (final row in chunkRows) {
      final text = (row['text'] as String?) ?? '';
      if (text.trim().isEmpty) continue;
      final materialId = row['material_id'] as String;
      final title = (row['material_title'] as String?) ??
          authorizedMaterials[materialId] ??
          'Material';
      final chunk = RetrievedChunk(
        chunkId: row['id'] as String,
        materialId: materialId,
        materialTitle: title,
        pageNumber: (row['page_number'] as num?)?.toInt() ?? 1,
        chunkIndex: (row['chunk_index'] as num?)?.toInt() ?? 0,
        text: text,
        score: 0.78,
        matchType: 'selected_material_context',
      );
      byMaterial.putIfAbsent(materialId, () => []).add(chunk);
    }

    final selected = <RetrievedChunk>[];
    final queues = byMaterial.values.toList();
    int round = 0;
    while (selected.length < topK) {
      bool addedAny = false;
      for (final list in queues) {
        if (round < list.length) {
          selected.add(list[round]);
          addedAny = true;
          if (selected.length >= topK) break;
        }
      }
      if (!addedAny) break;
      round++;
    }
    return selected;
  }

  /// Fallback search into raw material text/notes when document_chunks have not been generated.
  Future<List<RetrievedChunk>> _searchMaterialsContentFallback(
    RetrievalQuery query,
    Map<String, String> authorizedMaterials,
    Set<String> queryTokens, {
    bool allowBroadSelectedFallback = false,
  }) async {
    final db = await _localDb.database;
    final idList = authorizedMaterials.keys.toList();
    final placeholders = List.filled(idList.length, '?').join(',');

    final rows = await db.rawQuery(
      '''
      SELECT id, title, content, description
      FROM materials
      WHERE id IN ($placeholders)
      ''',
      idList,
    );

    final results = <RetrievedChunk>[];

    for (final row in rows) {
      final id = row['id'] as String;
      final title = (row['title'] as String?) ?? 'Note';
      final content = (row['content'] as String?) ?? (row['description'] as String?) ?? '';
      if (content.trim().isEmpty) continue;

      // Break long content into paragraphs or sliding windows of ~700 chars
      final paragraphs = content.split(RegExp(r'\n\s*\n')).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
      final windows = <Map<String, dynamic>>[];

      if (paragraphs.isEmpty || (paragraphs.length == 1 && paragraphs.first.length <= 800)) {
        windows.add({'text': content.trim(), 'page': 1, 'index': 0});
      } else {
        int windowIdx = 0;
        int currentEstimatedPage = 1;
        int accumulatedCharsOnPage = 0;

        for (final para in paragraphs) {
          accumulatedCharsOnPage += para.length;
          if (accumulatedCharsOnPage > 2000) {
            currentEstimatedPage++;
            accumulatedCharsOnPage = 0;
          }

          if (para.length <= 800) {
            windows.add({'text': para, 'page': currentEstimatedPage, 'index': windowIdx++});
          } else {
            // Split huge paragraphs into 700-char sub-windows
            for (int i = 0; i < para.length; i += 600) {
              final end = (i + 700 < para.length) ? i + 700 : para.length;
              windows.add({
                'text': para.substring(i, end).trim(),
                'page': currentEstimatedPage,
                'index': windowIdx++,
              });
            }
          }
        }
      }

      final titleTermCounts = _computeTermCounts(title);

      // Score each window against query tokens
      for (final win in windows) {
        final winText = win['text'] as String;
        if (winText.isEmpty) continue;

        final bm25Score = queryTokens.isNotEmpty
            ? _computeBm25Score(
                queryTokens: queryTokens,
                textTermCounts: _computeTermCounts(winText),
                titleTermCounts: titleTermCounts,
                textLength: winText.length,
              )
            : 0.0;

        if (bm25Score > 0.0 || allowBroadSelectedFallback) {
          final double score;
          if (bm25Score > 0.0) {
            score = allowBroadSelectedFallback && bm25Score < 0.72 ? 0.72 : bm25Score;
          } else {
            score = 0.72;
          }

          results.add(RetrievedChunk(
            chunkId: 'content_${id}_${win['index']}',
            materialId: id,
            materialTitle: title,
            pageNumber: win['page'] as int,
            chunkIndex: win['index'] as int,
            text: winText,
            score: score,
            matchType: allowBroadSelectedFallback && bm25Score == 0.0
                ? 'selected_material_context'
                : 'keyword',
          ));
        }
      }
    }

    results.sort((a, b) => b.score.compareTo(a.score));
    return results;
  }
}
