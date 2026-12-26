import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/features/ai/presentation/providers/chat_provider.dart';

class AiConversationItem {
  final String id;
  final String userId;
  final String? workspaceId;
  final String? subjectId;
  final String? materialId;
  final List<String> materialIds;
  final String title;
  final String mode;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AiConversationItem({
    required this.id,
    required this.userId,
    this.workspaceId,
    this.subjectId,
    this.materialId,
    this.materialIds = const [],
    required this.title,
    required this.mode,
    required this.createdAt,
    required this.updatedAt,
  });

  factory AiConversationItem.fromMap(Map<String, dynamic> map) {
    final singleId = map['material_id'] as String?;
    List<String> multiIds = [];
    final rawMulti = map['material_ids_json'] as String?;
    if (rawMulti != null && rawMulti.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawMulti);
        if (decoded is List) {
          multiIds = decoded.map((e) => e.toString()).toList();
        }
      } catch (e) {
        debugPrint('AiConversationItem.fromMap: failed to decode material_ids_json: $e');
      }
    }
    if (multiIds.isEmpty && singleId != null && singleId.isNotEmpty) {
      multiIds = [singleId];
    }

    return AiConversationItem(
      id: map['id'] as String,
      userId: map['user_id'] as String? ?? 'guest',
      workspaceId: map['workspace_id'] as String?,
      subjectId: map['subject_id'] as String?,
      materialId: singleId,
      materialIds: multiIds,
      title: (map['title'] as String?) ?? 'Study Session',
      mode: (map['mode'] as String?) ?? 'ask',
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap({bool includeMultiMaterial = false}) => {
        'id': id,
        'user_id': userId,
        'workspace_id': workspaceId,
        'subject_id': subjectId,
        'material_id': materialId,
        if (includeMultiMaterial) 'material_ids_json': jsonEncode(materialIds),
        'title': title,
        'mode': mode,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };
}

final aiConversationRepositoryProvider = Provider<AiConversationRepository>((ref) {
  return AiConversationRepository();
});

class AiConversationRepository {
  final LocalDbService _localDb;

  AiConversationRepository({LocalDbService? localDb})
      : _localDb = localDb ?? LocalDbService.instance;

  String get _currentUserId {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) return user.id;
    } catch (e) {
      debugPrint('AiConversationRepository: Supabase client unavailable, defaulting to guest: $e');
    }
    return 'guest';
  }

  Future<bool> _hasColumn(String table, String column) async {
    try {
      final db = await _localDb.database;
      final rows = await db.rawQuery('PRAGMA table_info($table)');
      return rows.any((r) => r['name'] == column);
    } catch (e) {
      debugPrint('AiConversationRepository._hasColumn($table.$column) failed: $e');
      return false;
    }
  }

  /// Creates a new persistent conversation session.
  Future<AiConversationItem> createConversation({
    required String title,
    String? workspaceId,
    String? subjectId,
    String? materialId,
    List<String> materialIds = const [],
    String mode = 'ask',
    String? userId,
  }) async {
    final db = await _localDb.database;
    final now = DateTime.now();
    final effectiveMulti = materialIds.isNotEmpty
        ? materialIds
        : (materialId != null && materialId.isNotEmpty ? [materialId] : <String>[]);
    final effectiveSingle =
        materialId ?? (effectiveMulti.isNotEmpty ? effectiveMulti.first : null);

    final item = AiConversationItem(
      id: 'conv_${now.microsecondsSinceEpoch}',
      userId: userId ?? _currentUserId,
      workspaceId: workspaceId,
      subjectId: subjectId,
      materialId: effectiveSingle,
      materialIds: effectiveMulti,
      title: title.trim().isEmpty ? 'New Study Chat' : title.trim(),
      mode: mode,
      createdAt: now,
      updatedAt: now,
    );

    final hasMultiCol = await _hasColumn('ai_conversations', 'material_ids_json');
    await db.insert(
      'ai_conversations',
      item.toMap(includeMultiMaterial: hasMultiCol),
    );

    if (!hasMultiCol && effectiveMulti.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList('conv_mats_${item.id}', effectiveMulti);
      } catch (e) {
        debugPrint('AiConversationRepository.createConversation: failed to save materialIds fallback: $e');
      }
    }

    return item;
  }

  /// Lists all conversations belonging to the user, sorted most recent first.
  Future<List<AiConversationItem>> listConversations({
    String? userId,
    String? searchQuery,
  }) async {
    final db = await _localDb.database;
    final uId = userId ?? _currentUserId;
    final cleanQuery = searchQuery?.trim() ?? '';

    final rows = cleanQuery.isEmpty
        ? await db.query(
            'ai_conversations',
            where: 'user_id = ?',
            whereArgs: [uId],
            orderBy: 'updated_at DESC',
          )
        : await db.query(
            'ai_conversations',
            where: 'user_id = ? AND LOWER(title) LIKE ?',
            whereArgs: [uId, '%${cleanQuery.toLowerCase()}%'],
            orderBy: 'updated_at DESC',
          );

    final items = rows.map((r) => AiConversationItem.fromMap(r)).toList();

    // Hydrate multi-material fallback if DB is still on v6
    final hasMultiCol = await _hasColumn('ai_conversations', 'material_ids_json');
    if (!hasMultiCol && items.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        return items.map((c) {
          final saved = prefs.getStringList('conv_mats_${c.id}');
          if (saved != null && saved.isNotEmpty) {
            return AiConversationItem(
              id: c.id,
              userId: c.userId,
              workspaceId: c.workspaceId,
              subjectId: c.subjectId,
              materialId: c.materialId,
              materialIds: saved,
              title: c.title,
              mode: c.mode,
              createdAt: c.createdAt,
              updatedAt: c.updatedAt,
            );
          }
          return c;
        }).toList();
      } catch (e) {
        debugPrint('AiConversationRepository.listConversations: failed to read materialIds fallback: $e');
      }
    }

    return items;
  }

  /// Retrieves all messages for a given conversation.
  Future<List<ChatMessage>> loadMessages(String conversationId) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'ai_messages',
      where: 'conversation_id = ?',
      whereArgs: [conversationId],
      orderBy: 'created_at ASC',
    );

    SharedPreferences? prefs;
    final hasFeedbackCol = await _hasColumn('ai_messages', 'feedback');
    if (!hasFeedbackCol) {
      try {
        prefs = await SharedPreferences.getInstance();
      } catch (e) {
        debugPrint('AiConversationRepository.loadMessages: failed to open SharedPreferences for feedback fallback: $e');
      }
    }

    return rows.map((r) {
      List<AiSource>? sources;
      final rawSources = r['sources'] as String?;
      if (rawSources != null && rawSources.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawSources);
          if (decoded is List) {
            sources = decoded.map((s) => AiSource.fromMap(Map<String, dynamic>.from(s))).toList();
          }
        } catch (e) {
          debugPrint('Error decoding sources for message ${r['id']}: $e');
        }
      }

      final msgId = r['id'] as String;
      final feedback = hasFeedbackCol
          ? ((r['feedback'] as num?)?.toInt() ?? 0)
          : (prefs?.getInt('msg_feedback_$msgId') ?? 0);

      return ChatMessage(
        id: msgId,
        role: r['role'] as String,
        content: r['content'] as String,
        sources: sources,
        imagePath: r['image_path'] as String?,
        createdAt: DateTime.tryParse(r['created_at'] as String? ?? '') ?? DateTime.now(),
        feedback: feedback,
      );
    }).toList();
  }

  /// Persists an individual message to the database and touches conversation updated_at.
  Future<void> saveMessage(
    String conversationId,
    ChatMessage message, {
    String? userId,
  }) async {
    final db = await _localDb.database;
    final now = DateTime.now().toIso8601String();
    final uId = userId ?? _currentUserId;

    String? encodedSources;
    if (message.sources != null && message.sources!.isNotEmpty) {
      encodedSources = jsonEncode(message.sources!.map((s) => s.toMap()).toList());
    }

    final hasFeedbackCol = await _hasColumn('ai_messages', 'feedback');

    await db.insert('ai_messages', {
      'id': message.id,
      'conversation_id': conversationId,
      'user_id': uId,
      'role': message.role,
      'content': message.content,
      'sources': encodedSources,
      'image_path': message.imagePath,
      if (hasFeedbackCol) 'feedback': message.feedback,
      'created_at': message.createdAt.toIso8601String(),
    });

    await db.update(
      'ai_conversations',
      {'updated_at': now},
      where: 'id = ?',
      whereArgs: [conversationId],
    );
  }

  /// Persists thumbs up (1) / down (-1) / neutral (0) feedback on an assistant message.
  Future<void> saveMessageFeedback(String messageId, int feedback) async {
    try {
      final hasFeedbackCol = await _hasColumn('ai_messages', 'feedback');
      if (hasFeedbackCol) {
        final db = await _localDb.database;
        await db.update(
          'ai_messages',
          {'feedback': feedback},
          where: 'id = ?',
          whereArgs: [messageId],
        );
      } else {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('msg_feedback_$messageId', feedback);
      }
    } catch (e) {
      debugPrint('AiConversationRepository: saveMessageFeedback failed: $e');
    }
  }

  /// Updates an edited message's content and removes subsequent messages in the session.
  Future<void> replaceConversationMessages(
    String conversationId,
    List<ChatMessage> messages, {
    String? userId,
  }) async {
    final db = await _localDb.database;
    final uId = userId ?? _currentUserId;
    final hasFeedbackCol = await _hasColumn('ai_messages', 'feedback');

    await db.transaction((txn) async {
      await txn.delete(
        'ai_messages',
        where: 'conversation_id = ?',
        whereArgs: [conversationId],
      );
      for (final msg in messages) {
        String? encodedSources;
        if (msg.sources != null && msg.sources!.isNotEmpty) {
          encodedSources = jsonEncode(msg.sources!.map((s) => s.toMap()).toList());
        }
        await txn.insert('ai_messages', {
          'id': msg.id,
          'conversation_id': conversationId,
          'user_id': uId,
          'role': msg.role,
          'content': msg.content,
          'sources': encodedSources,
          'image_path': msg.imagePath,
          if (hasFeedbackCol) 'feedback': msg.feedback,
          'created_at': msg.createdAt.toIso8601String(),
        });
      }
      await txn.update(
        'ai_conversations',
        {'updated_at': DateTime.now().toIso8601String()},
        where: 'id = ?',
        whereArgs: [conversationId],
      );
    });
  }

  /// Updates conversation title.
  Future<void> renameConversation(String conversationId, String newTitle) async {
    final db = await _localDb.database;
    await db.update(
      'ai_conversations',
      {'title': newTitle.trim(), 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [conversationId],
    );
  }

  /// Deletes conversation and all child messages safely.
  Future<void> deleteConversation(String conversationId) async {
    final db = await _localDb.database;
    await db.transaction((txn) async {
      await txn.delete('ai_messages', where: 'conversation_id = ?', whereArgs: [conversationId]);
      await txn.delete('ai_conversations', where: 'id = ?', whereArgs: [conversationId]);
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('conv_mats_$conversationId');
    } catch (e) {
      debugPrint('AiConversationRepository.deleteConversation: failed to remove materialIds fallback: $e');
    }
  }
}
