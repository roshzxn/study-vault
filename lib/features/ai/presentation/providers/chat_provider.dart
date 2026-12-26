import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/llm_service.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/providers/ai_providers.dart';
import 'package:study_vault/features/ai/data/repositories/ai_conversation_repository.dart';

class ChatMessage {
  final String id;
  final String role;
  final String content;
  final List<AiSource>? sources;
  final String? imagePath;
  final DateTime createdAt;
  final bool isPartial;
  final int feedback; // -1: unhelpful, 0: neutral, 1: helpful

  bool get isUser => role == 'user';
  bool get isAssistant => role == 'assistant';

  ChatMessage({
    String? id,
    required this.role,
    required this.content,
    this.sources,
    this.imagePath,
    DateTime? createdAt,
    this.isPartial = false,
    this.feedback = 0,
  })  : id = id ?? 'msg_${DateTime.now().microsecondsSinceEpoch}',
        createdAt = createdAt ?? DateTime.now();

  bool get isAbstention =>
      isAssistant &&
      content.toLowerCase().contains("couldn't find this information in your uploaded study materials");

  ChatMessage copyWith({
    String? content,
    List<AiSource>? sources,
    String? imagePath,
    bool? isPartial,
    int? feedback,
  }) {
    return ChatMessage(
      id: id,
      role: role,
      content: content ?? this.content,
      sources: sources ?? this.sources,
      imagePath: imagePath ?? this.imagePath,
      createdAt: createdAt,
      isPartial: isPartial ?? this.isPartial,
      feedback: feedback ?? this.feedback,
    );
  }
}

class ChatState {
  final List<ChatMessage> messages;
  final bool isGenerating;
  final bool isThinking;
  final String currentMode;
  final String? activeSubject;
  final String? activeSubjectName;
  final String? activeWorkspace;
  final String? activeMaterialId;
  final String? activeMaterialTitle;
  final List<String> activeMaterialIds;
  final Map<String, String> activeMaterialTitles;
  final bool isStudyMode;
  final String? errorMessage;
  final String? lastUserPrompt;
  final String? conversationId;
  final String activeModel;
  final String? statusMessage;
  final List<AiConversationItem> conversations;
  final String historySearchQuery;
  final bool isLoadingHistory;

  ChatState({
    this.messages = const [],
    this.isGenerating = false,
    this.isThinking = false,
    this.currentMode = 'ask',
    this.activeSubject,
    this.activeSubjectName,
    this.activeWorkspace,
    this.activeMaterialId,
    this.activeMaterialTitle,
    this.activeMaterialIds = const [],
    this.activeMaterialTitles = const {},
    this.isStudyMode = true,
    this.errorMessage,
    this.lastUserPrompt,
    this.conversationId,
    this.activeModel = 'auto',
    this.statusMessage,
    this.conversations = const [],
    this.historySearchQuery = '',
    this.isLoadingHistory = false,
  });

  String? get activeSubjectLabel {
    if (activeSubjectName != null && activeSubjectName!.trim().isNotEmpty) {
      return activeSubjectName!.trim();
    }
    return activeSubject;
  }

  List<AiConversationItem> get filteredConversations {
    final q = historySearchQuery.trim().toLowerCase();
    if (q.isEmpty) return conversations;
    return conversations
        .where((c) => c.title.toLowerCase().contains(q))
        .toList();
  }

  int get selectedSourceCount => activeMaterialIds.isNotEmpty
      ? activeMaterialIds.length
      : (activeMaterialId != null ? 1 : 0);

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? isGenerating,
    bool? isThinking,
    String? currentMode,
    String? activeSubject,
    String? activeSubjectName,
    bool clearSubject = false,
    String? activeWorkspace,
    String? activeMaterialId,
    String? activeMaterialTitle,
    bool clearMaterialFields = false,
    List<String>? activeMaterialIds,
    Map<String, String>? activeMaterialTitles,
    bool? isStudyMode,
    String? errorMessage,
    bool clearError = false,
    String? lastUserPrompt,
    String? conversationId,
    bool clearConversation = false,
    String? activeModel,
    String? statusMessage,
    bool clearStatus = false,
    List<AiConversationItem>? conversations,
    String? historySearchQuery,
    bool? isLoadingHistory,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isGenerating: isGenerating ?? this.isGenerating,
      isThinking: isThinking ?? this.isThinking,
      currentMode: currentMode ?? this.currentMode,
      activeSubject: clearSubject ? null : (activeSubject ?? this.activeSubject),
      activeSubjectName: clearSubject ? null : (activeSubjectName ?? this.activeSubjectName),
      activeWorkspace: activeWorkspace ?? this.activeWorkspace,
      activeMaterialId:
          clearMaterialFields ? null : (activeMaterialId ?? this.activeMaterialId),
      activeMaterialTitle:
          clearMaterialFields ? null : (activeMaterialTitle ?? this.activeMaterialTitle),
      activeMaterialIds: clearMaterialFields
          ? const []
          : (activeMaterialIds ?? this.activeMaterialIds),
      activeMaterialTitles: clearMaterialFields
          ? const {}
          : (activeMaterialTitles ?? this.activeMaterialTitles),
      isStudyMode: isStudyMode ?? this.isStudyMode,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastUserPrompt: lastUserPrompt ?? this.lastUserPrompt,
      conversationId:
          clearConversation ? null : (conversationId ?? this.conversationId),
      activeModel: activeModel ?? this.activeModel,
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
      conversations: conversations ?? this.conversations,
      historySearchQuery: historySearchQuery ?? this.historySearchQuery,
      isLoadingHistory: isLoadingHistory ?? this.isLoadingHistory,
    );
  }
}

final chatProvider = StateNotifierProvider<ChatNotifier, ChatState>((ref) {
  return ChatNotifier(ref);
});

class ChatNotifier extends StateNotifier<ChatState> {
  final Ref ref;
  AiCancelToken? _currentCancelToken;
  StreamSubscription<AiChunk>? _currentStreamSub;
  late final AiConversationRepository _conversationRepo;

  ChatNotifier(this.ref) : super(ChatState()) {
    _conversationRepo = ref.read(aiConversationRepositoryProvider);
    loadHistory();
  }

  /// Loads list of user conversations for drawer history.
  Future<void> loadHistory() async {
    try {
      state = state.copyWith(isLoadingHistory: true);
      final list = await _conversationRepo.listConversations();
      if (!mounted) return;
      state = state.copyWith(conversations: list, isLoadingHistory: false);
    } catch (e) {
      debugPrint('ChatNotifier: loadHistory failed: $e');
      if (mounted) {
        state = state.copyWith(isLoadingHistory: false);
      }
    }
  }

  void setHistorySearchQuery(String query) {
    state = state.copyWith(historySearchQuery: query);
  }

  /// Sets context filters for workspace/subject/material.
  void setContext({
    String? subject,
    String? workspace,
    String? materialId,
    String? materialTitle,
  }) {
    final ids = materialId != null && materialId.isNotEmpty
        ? [materialId]
        : state.activeMaterialIds;
    final titles = materialId != null &&
            materialId.isNotEmpty &&
            materialTitle != null
        ? {materialId: materialTitle}
        : state.activeMaterialTitles;

    state = state.copyWith(
      activeSubject: subject ?? state.activeSubject,
      activeWorkspace: workspace ?? state.activeWorkspace,
      activeMaterialId: materialId ?? state.activeMaterialId,
      activeMaterialTitle: materialTitle ?? state.activeMaterialTitle,
      activeMaterialIds: ids,
      activeMaterialTitles: titles,
    );
  }

  void setSubject(String? subject, {String? displayName}) {
    if (subject == null || subject.trim().isEmpty) {
      state = state.copyWith(clearSubject: true);
    } else {
      state = state.copyWith(
        activeSubject: subject.trim(),
        activeSubjectName: displayName?.trim() ?? subject.trim(),
      );
    }
  }

  void setStudyMode(bool enabled) {
    state = state.copyWith(isStudyMode: enabled);
  }

  /// Attaches a single material (backward-compatible API).
  void setMaterial(String? materialId, String? materialTitle) {
    if (materialId == null || materialId.isEmpty) {
      clearMaterial();
      return;
    }
    state = state.copyWith(
      activeMaterialId: materialId,
      activeMaterialTitle: materialTitle ?? 'Selected Material',
      activeMaterialIds: [materialId],
      activeMaterialTitles: {materialId: materialTitle ?? 'Selected Material'},
    );
  }

  /// Sets multiple selected materials simultaneously.
  void setSelectedMaterials(Map<String, String> materials) {
    if (materials.isEmpty) {
      clearMaterial();
      return;
    }
    final ids = materials.keys.toList();
    final firstId = ids.first;
    final firstTitle = materials[firstId] ?? 'Material';
    final summaryTitle = ids.length == 1
        ? firstTitle
        : '$firstTitle (+${ids.length - 1} more)';

    state = state.copyWith(
      activeMaterialId: firstId,
      activeMaterialTitle: summaryTitle,
      activeMaterialIds: ids,
      activeMaterialTitles: Map<String, String>.from(materials),
    );
  }

  /// Toggles an individual material in multi-material selection.
  void toggleMaterialSelection(String materialId, String title) {
    final nextMap = Map<String, String>.from(state.activeMaterialTitles);
    if (nextMap.containsKey(materialId)) {
      nextMap.remove(materialId);
    } else {
      nextMap[materialId] = title;
    }
    setSelectedMaterials(nextMap);
  }

  /// Clears active material grounding (scopes queries to all materials / subject).
  void clearMaterial() {
    state = state.copyWith(clearMaterialFields: true);
  }

  /// Switches active model.
  void setModel(String model) {
    state = state.copyWith(activeModel: model);
  }

  /// Sets interaction mode ('ask', 'tutor', 'summarize', 'quiz', 'explain').
  void setMode(String mode) {
    state = state.copyWith(currentMode: mode);
  }

  /// Starts a fresh ChatGPT-style conversation session.
  void startNewChat({
    String? subject,
    String? workspace,
    String? materialId,
    String? materialTitle,
  }) {
    stopGeneration();
    final effectiveId = materialId ?? state.activeMaterialId;
    final effectiveTitle = materialTitle ?? state.activeMaterialTitle;
    final effectiveIds = materialId != null
        ? [materialId]
        : state.activeMaterialIds;
    final effectiveTitles = materialId != null && materialTitle != null
        ? {materialId: materialTitle}
        : state.activeMaterialTitles;

    state = ChatState(
      conversationId: null,
      messages: const [],
      activeSubject: subject ?? state.activeSubject,
      activeWorkspace: workspace ?? state.activeWorkspace,
      activeMaterialId: effectiveId,
      activeMaterialTitle: effectiveTitle,
      activeMaterialIds: effectiveIds,
      activeMaterialTitles: effectiveTitles,
      isStudyMode: state.isStudyMode,
      activeModel: state.activeModel,
      currentMode: state.currentMode,
      conversations: state.conversations,
      historySearchQuery: state.historySearchQuery,
    );
  }

  /// Loads an existing conversation session from the database.
  Future<void> loadConversation(String convId) async {
    if (state.conversationId == convId) return;
    stopGeneration();

    try {
      final msgs = await _conversationRepo.loadMessages(convId);
      if (!mounted) return;
      final conv = state.conversations.where((c) => c.id == convId).firstOrNull;

      state = state.copyWith(
        conversationId: convId,
        messages: msgs,
        activeMaterialId: conv?.materialId,
        activeMaterialIds: conv?.materialIds ?? const [],
        activeSubject: conv?.subjectId,
        currentMode: conv?.mode ?? state.currentMode,
        clearError: true,
      );
    } catch (e) {
      debugPrint('ChatNotifier: loadConversation failed: $e');
    }
  }

  /// Deletes a conversation session from the database.
  Future<void> deleteConversation(String convId) async {
    try {
      await _conversationRepo.deleteConversation(convId);
      if (state.conversationId == convId) {
        startNewChat();
      }
      await loadHistory();
    } catch (e) {
      debugPrint('ChatNotifier: deleteConversation failed: $e');
    }
  }

  /// Renames a conversation session in the database.
  Future<void> renameConversation(String convId, String newTitle) async {
    try {
      await _conversationRepo.renameConversation(convId, newTitle);
      await loadHistory();
    } catch (e) {
      debugPrint('ChatNotifier: renameConversation failed: $e');
    }
  }

  /// Records thumbs up (1) / down (-1) / neutral (0) feedback on a message.
  Future<void> setMessageFeedback(String messageId, int feedback) async {
    int? persistFeedback;
    final updated = state.messages.map((m) {
      if (m.id == messageId) {
        final nextFeedback = m.feedback == feedback ? 0 : feedback;
        persistFeedback = nextFeedback;
        return m.copyWith(feedback: nextFeedback);
      }
      return m;
    }).toList();
    state = state.copyWith(messages: updated);
    if (persistFeedback != null) {
      await _conversationRepo.saveMessageFeedback(messageId, persistFeedback!);
    }
  }

  /// Edits a user message in-place, discards responses after it, and regenerates.
  Future<void> editAndResendMessage(String userMessageId, String newText) async {
    final clean = newText.trim();
    if (clean.isEmpty) return;
    final idx = state.messages.indexWhere((m) => m.id == userMessageId && m.isUser);
    if (idx < 0) return;

    stopGeneration();
    final retained = state.messages.sublist(0, idx);
    state = state.copyWith(messages: retained);

    if (state.conversationId != null) {
      await _conversationRepo.replaceConversationMessages(
        state.conversationId!,
        retained,
      );
    }

    await sendMessage(clean);
  }

  /// Regenerates a specific assistant response from its preceding user prompt.
  Future<void> regenerateResponse(String assistantMessageId) async {
    final idx = state.messages.indexWhere(
      (m) => m.id == assistantMessageId && m.isAssistant,
    );
    if (idx < 0) {
      retryLast();
      return;
    }

    String? promptText;
    String? promptImage;
    int userIdx = idx - 1;
    while (userIdx >= 0) {
      if (state.messages[userIdx].isUser) {
        promptText = state.messages[userIdx].content;
        promptImage = state.messages[userIdx].imagePath;
        break;
      }
      userIdx--;
    }

    if (promptText == null || promptText.trim().isEmpty) return;

    stopGeneration();
    final retained = state.messages.sublist(0, userIdx);
    state = state.copyWith(messages: retained);

    if (state.conversationId != null) {
      await _conversationRepo.replaceConversationMessages(
        state.conversationId!,
        retained,
      );
    }

    await sendMessage(promptText, imagePath: promptImage);
  }

  /// Sends a message and streams the AI response with token buffering.
  Future<void> sendMessage(String text, {String? imagePath}) async {
    final clean = text.trim();
    if (clean.isEmpty) return;

    stopGeneration();

    String? convId = state.conversationId;
    if (convId == null) {
      try {
        final title = clean.length > 36 ? '${clean.substring(0, 36)}...' : clean;
        final newConv = await _conversationRepo.createConversation(
          title: title,
          workspaceId: state.activeWorkspace,
          subjectId: state.activeSubject,
          materialId: state.activeMaterialId,
          materialIds: state.activeMaterialIds,
          mode: state.currentMode,
        );
        convId = newConv.id;
        state = state.copyWith(conversationId: convId);
        loadHistory();
      } catch (e) {
        debugPrint('ChatNotifier: auto-create conversation failed: $e');
      }
    }

    final userMsg = ChatMessage(
      role: 'user',
      content: clean,
      imagePath: imagePath,
    );

    if (convId != null) {
      _conversationRepo.saveMessage(convId, userMsg);
    }

    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isGenerating: true,
      isThinking: true,
      clearError: true,
      lastUserPrompt: clean,
    );

    final cancelToken = AiCancelToken();
    _currentCancelToken = cancelToken;

    final attachments = <AiAttachment>[];
    if (imagePath != null && imagePath.isNotEmpty) {
      attachments.add(AiAttachment(
        filePath: imagePath,
        mimeType: imagePath.endsWith('.png') ? 'image/png' : 'image/jpeg',
      ));
    }

    AiMode mode = AiMode.documentQa;
    if (state.currentMode == 'tutor') mode = AiMode.tutor;
    if (state.currentMode == 'summarize') mode = AiMode.summary;
    if (state.currentMode == 'quiz') mode = AiMode.quiz;
    if (state.currentMode == 'explain') mode = AiMode.explain;

    final aiMsgId = 'ai_${DateTime.now().microsecondsSinceEpoch}';
    final aiPlaceholder = ChatMessage(
      id: aiMsgId,
      role: 'assistant',
      content: '',
      isPartial: true,
    );

    state = state.copyWith(
      messages: [...state.messages, aiPlaceholder],
    );

    try {
      final orchestrator = ref.read(aiOrchestratorProvider);

      // Auto-index unindexed single material so tapping the floating AI button
      // on a freshly uploaded PDF/note doesn't immediately abstain.
      final targetMatId = state.activeMaterialId;
      if (state.isStudyMode &&
          targetMatId != null &&
          targetMatId.isNotEmpty &&
          orchestrator.documentProcessor != null) {
        try {
          final db = await LocalDbService.instance.database;
          final chunkCount = Sqflite.firstIntValue(await db.rawQuery(
                'SELECT COUNT(*) FROM document_chunks WHERE material_id = ?',
                [targetMatId],
              )) ??
              0;
          if (chunkCount == 0 && !cancelToken.isCancelled) {
            state = state.copyWith(statusMessage: 'Preparing document for AI...');
            await orchestrator.indexMaterial(targetMatId);
            if (!cancelToken.isCancelled && mounted) {
              state = state.copyWith(clearStatus: true);
            }
          }
        } catch (indexErr) {
          debugPrint('ChatNotifier: auto-index skipped for $targetMatId: $indexErr');
          if (mounted) {
            state = state.copyWith(clearStatus: true);
          }
        }
      }

      if (cancelToken.isCancelled) return;

      final priorHistory = state.messages
          .where((m) => !m.isPartial && m.content.isNotEmpty && m.id != userMsg.id)
          .toList();
      final recentHistory = priorHistory.length > 6
          ? priorHistory.sublist(priorHistory.length - 6)
          : priorHistory;

      final stream = orchestrator.askStream(
        AiRequest(
          mode: mode,
          userMessage: clean,
          attachments: attachments,
          workspaceContext: state.activeWorkspace,
          subjectContext: state.activeSubject,
          academicContext:
              state.activeSubject != null ? 'Course: ${state.activeSubject}' : null,
          materialId: state.activeMaterialId,
          materialTitle: state.activeMaterialTitle,
          targetMaterialIds: state.activeMaterialIds.isNotEmpty
              ? state.activeMaterialIds
              : null,
          modelOverride: state.activeModel == 'auto' ? null : state.activeModel,
          isStrictGrounded: state.isStudyMode,
          conversationHistory: recentHistory
              .map((m) => AiChatMessage(
                    role: m.role,
                    content: m.content,
                  ))
              .toList(),
        ),
        cancelToken: cancelToken,
      );

      String currentAccumulated = '';
      List<AiSource>? finalSources;
      bool errorSeen = false;

      _currentStreamSub = stream.listen(
        (chunk) {
          if (cancelToken.isCancelled) return;

          currentAccumulated = chunk.accumulatedText;
          if (chunk.sources != null && chunk.sources!.isNotEmpty) {
            finalSources = chunk.sources;
          }

          final updated = state.messages.map((m) {
            if (m.id == aiMsgId) {
              return m.copyWith(
                content: currentAccumulated,
                sources: finalSources,
                isPartial: !chunk.isDone,
              );
            }
            return m;
          }).toList();

          state = state.copyWith(
            messages: updated,
            isThinking: false,
          );
        },
        onDone: () {
          // Guard: don't overwrite the error message set by onError
          if (!errorSeen) {
            _finalizeMessage(aiMsgId, currentAccumulated, finalSources);
          }
        },
        onError: (error) {
          errorSeen = true;
          _handleStreamError(aiMsgId, error);
        },
        cancelOnError: true,
      );
    } catch (e) {
      _handleStreamError(aiMsgId, e);
    }
  }

  /// Cancels active generation and preserves partial response safely.
  void stopGeneration() {
    if (_currentCancelToken != null && !_currentCancelToken!.isCancelled) {
      _currentCancelToken!.cancel();
    }
    _currentStreamSub?.cancel();
    _currentStreamSub = null;

    if (state.isGenerating) {
      final updated = state.messages.map((m) {
        if (m.isPartial) {
          final content = m.content.isEmpty
              ? 'Generation stopped by user.'
              : '${m.content}\n\n*[Generation stopped]*';
          return m.copyWith(content: content, isPartial: false);
        }
        return m;
      }).toList();

      state = state.copyWith(
        messages: updated,
        isGenerating: false,
        isThinking: false,
      );
    }
  }

  /// Retries generating the response for the last user prompt.
  void retryLast() {
    if (state.lastUserPrompt != null && state.lastUserPrompt!.isNotEmpty) {
      if (state.messages.isNotEmpty && state.messages.last.isAssistant) {
        final msgs = List<ChatMessage>.from(state.messages)..removeLast();
        state = state.copyWith(messages: msgs);
      }
      sendMessage(state.lastUserPrompt!);
    }
  }

  void _finalizeMessage(String msgId, String content, List<AiSource>? sources) {
    _currentCancelToken = null;
    _currentStreamSub = null;

    final finalContent = content.isEmpty
        ? "I couldn't generate a response. Please try again."
        : content;

    final updated = state.messages.map((m) {
      if (m.id == msgId) {
        return m.copyWith(
          content: finalContent,
          sources: sources,
          isPartial: false,
        );
      }
      return m;
    }).toList();

    state = state.copyWith(
      messages: updated,
      isGenerating: false,
      isThinking: false,
    );

    final convId = state.conversationId;
    if (convId != null) {
      final assistantMsg = ChatMessage(
        id: msgId,
        role: 'assistant',
        content: finalContent,
        sources: sources,
        createdAt: DateTime.now(),
      );
      _conversationRepo.saveMessage(convId, assistantMsg);
      loadHistory();
    }
  }

  void _handleStreamError(String msgId, Object error) {
    _currentCancelToken = null;
    _currentStreamSub = null;

    String errorText =
        'AI is temporarily unavailable. Your study materials remain accessible offline.';
    if (error is AiServiceException) {
      errorText = error.message;
    } else {
      errorText = error.toString();
    }

    final updated = state.messages.map((m) {
      if (m.id == msgId) {
        return m.copyWith(
          content: '⚠️ **Notice**: $errorText',
          isPartial: false,
        );
      }
      return m;
    }).toList();

    state = state.copyWith(
      messages: updated,
      isGenerating: false,
      isThinking: false,
      errorMessage: errorText,
    );
  }

  void clearChat() {
    startNewChat();
  }

  @override
  void dispose() {
    stopGeneration();
    super.dispose();
  }
}
