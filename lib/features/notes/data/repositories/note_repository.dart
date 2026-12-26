import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/services/connectivity_service.dart';
import 'package:uuid/uuid.dart';

class NoteRepository {
  final SupabaseClient? _injectedClient;
  final LocalDbService _localDb;
  final ConnectivityService _connectivity;

  NoteRepository({
    SupabaseClient? supabaseClient,
    LocalDbService? localDb,
    ConnectivityService? connectivity,
  })  : _injectedClient = supabaseClient,
        _localDb = localDb ?? LocalDbService.instance,
        _connectivity = connectivity ?? ConnectivityService();

  SupabaseClient? get _supabase {
    if (_injectedClient != null) return _injectedClient;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getNotes({String? folderId}) async {
    final db = await _localDb.database;

    // Try remote fetch if online and authenticated
    try {
      final user = _supabase?.auth.currentUser;
      if (_supabase != null && user != null && await _connectivity.checkStatus() == NetworkStatus.online) {
        var query = _supabase!.from('notes').select().eq('user_id', user.id);
        if (folderId != null) query = query.eq('folder_id', folderId);
        final remoteNotes = await query.order('updated_at');

        for (var note in remoteNotes) {
          await db.insert('notes', note, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    } catch (e) {
      debugPrint('Remote notes fetch skipped/failed, using local cache: $e');
    }

    if (folderId != null) {
      return await db.query('notes', where: 'folder_id = ?', whereArgs: [folderId], orderBy: 'updated_at DESC');
    }
    return await db.query('notes', orderBy: 'updated_at DESC');
  }

  Future<Map<String, dynamic>?> getNoteById(String id) async {
    final db = await _localDb.database;
    final results = await db.query('notes', where: 'id = ?', whereArgs: [id]);
    if (results.isNotEmpty) return results.first;

    // Fallback: Check unified materials table (Phase 6 Architecture)
    try {
      final matResults = await db.query('materials', where: 'id = ?', whereArgs: [id]);
      if (matResults.isNotEmpty) {
        final mat = matResults.first;
        return {
          'id': mat['id'],
          'title': mat['title'] ?? 'Untitled Note',
          'content': mat['content'] ?? mat['description'] ?? '',
          'folder_id': mat['folder_id'],
          'user_id': mat['user_id'],
          'created_at': mat['created_at'],
          'updated_at': mat['updated_at'],
        };
      }
    } catch (e) {
      debugPrint('Local materials fallback note query: $e');
    }

    try {
      final client = _supabase;
      final user = client?.auth.currentUser;
      if (client != null && user != null) {
        final note = await client.from('notes').select().eq('id', id).maybeSingle();
        if (note != null) return note;
        final mat = await client.from('materials').select().eq('id', id).maybeSingle();
        if (mat != null) {
          return {
            'id': mat['id'],
            'title': mat['title'] ?? 'Untitled Note',
            'content': mat['content'] ?? mat['description'] ?? '',
            'folder_id': mat['folder_id'],
            'user_id': mat['user_id'],
            'created_at': mat['created_at'],
            'updated_at': mat['updated_at'],
          };
        }
      }
    } catch (e) {
      debugPrint('Error getting note by id: $e');
    }
    return null;
  }

  Future<String> createNote({
    required String title,
    required String content,
    String? folderId,
    String? subjectId,
    String? workspaceId,
    String? academicPeriodId,
    String? userId,
  }) async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    final effectiveUserId = userId ?? user?.id ?? 'guest';
    final noteId = const Uuid().v4();
    final now = DateTime.now().toIso8601String();

    final noteData = {
      'id': noteId,
      'user_id': effectiveUserId,
      'folder_id': folderId,
      'title': title,
      'content': content,
      'created_at': now,
      'updated_at': now,
      'sync_status': user != null ? 'pending' : 'synced',
    };

    final db = await _localDb.database;
    await db.insert('notes', noteData);

    // Also mirror into materials table for unified personal vault
    try {
      String? effectiveSubjectId = subjectId;
      String? effectiveWorkspaceId = workspaceId;
      String? effectivePeriodId = academicPeriodId;

      if (folderId != null && (effectiveSubjectId == null || effectiveWorkspaceId == null)) {
        final folderRows = await db.query('folders', where: 'id = ?', whereArgs: [folderId], limit: 1);
        if (folderRows.isNotEmpty) {
          final f = folderRows.first;
          effectiveSubjectId ??= f['subject_id'] as String?;
          effectiveWorkspaceId ??= f['workspace_id'] as String?;
          effectivePeriodId ??= f['academic_period_id'] as String?;
        }
      }

      final cleanTitle = title.trim().isEmpty ? 'Untitled Note' : title.trim();
      final previewDesc = content.trim().length > 150
          ? '${content.trim().substring(0, 150)}...'
          : content.trim();

      await db.insert(
        'materials',
        {
          'id': noteId,
          'user_id': effectiveUserId,
          'workspace_id': effectiveWorkspaceId,
          'academic_period_id': effectivePeriodId,
          'subject_id': effectiveSubjectId,
          'folder_id': folderId,
          'title': cleanTitle,
          'description': previewDesc,
          'original_file_name': '$cleanTitle.md',
          'type': 'note',
          'content': content,
          'mime_type': 'text/markdown',
          'file_size': content.length,
          'source': 'Note',
          'is_favorite': 0,
          'is_archived': 0,
          'is_inbox': (effectiveSubjectId == null && folderId == null) ? 1 : 0,
          'created_at': now,
          'updated_at': now,
          'sync_status': user != null ? 'pending' : 'synced',
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('NoteRepository: mirror to materials note: $e');
    }

    if (client != null && user != null && await _connectivity.checkStatus() == NetworkStatus.online) {
      try {
        await client.from('notes').insert(noteData);
        await db.update('notes', {'sync_status': 'synced'}, where: 'id = ?', whereArgs: [noteId]);
      } catch (e) {
        debugPrint('Immediate note sync failed: $e');
      }
    }

    return noteId;
  }

  Future<void> updateNote(String id, {String? title, String? content}) async {
    final db = await _localDb.database;
    final Map<String, dynamic> updates = {};
    if (title != null) updates['title'] = title;
    if (content != null) updates['content'] = content;
    updates['updated_at'] = DateTime.now().toIso8601String();
    updates['sync_status'] = 'pending';

    await db.update('notes', updates, where: 'id = ?', whereArgs: [id]);

    // Mirror update into materials table
    try {
      final user = _supabase?.auth.currentUser;
      final matUpdates = <String, dynamic>{
        'updated_at': DateTime.now().toIso8601String(),
        'sync_status': user != null ? 'pending' : 'synced',
      };
      if (title != null) matUpdates['title'] = title.trim().isEmpty ? 'Untitled Note' : title.trim();
      if (content != null) {
        matUpdates['content'] = content;
        matUpdates['file_size'] = content.length;
        matUpdates['description'] = content.trim().length > 150
            ? '${content.trim().substring(0, 150)}...'
            : content.trim();
      }
      await db.update('materials', matUpdates, where: 'id = ?', whereArgs: [id]);
    } catch (e) {
      debugPrint('NoteRepository: mirror update to materials error: $e');
    }

    final client = _supabase;
    final user = client?.auth.currentUser;
    if (client != null && user != null && await _connectivity.checkStatus() == NetworkStatus.online) {
      try {
        await client.from('notes').update(updates).eq('id', id);
        await db.update('notes', {'sync_status': 'synced'}, where: 'id = ?', whereArgs: [id]);
      } catch (e) {
        debugPrint('Note sync update failed: $e');
      }
    }
  }

  Future<void> deleteNote(String id) async {
    final db = await _localDb.database;
    await db.delete('notes', where: 'id = ?', whereArgs: [id]);

    // Mirror delete in materials table
    try {
      await db.delete('materials', where: 'id = ?', whereArgs: [id]);
      await db.delete('material_labels', where: 'material_id = ?', whereArgs: [id]);
    } catch (e) {
      debugPrint('NoteRepository: mirror delete to materials error: $e');
    }

    final client = _supabase;
    final user = client?.auth.currentUser;
    if (client != null && user != null && await _connectivity.checkStatus() == NetworkStatus.online) {
      try {
        await client.from('notes').delete().eq('id', id);
      } catch (e) {
        debugPrint('Note delete sync failed: $e');
      }
    }
  }
}

