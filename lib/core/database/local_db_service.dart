import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LocalDbService {
  static final LocalDbService _instance = LocalDbService._internal();
  static LocalDbService get instance => _instance;

  LocalDbService._internal();

  Database? _database;
  String? _customPath;

  @visibleForTesting
  void setCustomPathForTesting(String? path) {
    _customPath = path;
    _database = null;
  }

  @visibleForTesting
  Future<void> closeForTesting() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    _database = await _initDb();
    return _database!;
  }

  Future<Database> _initDb() async {
    String path = _customPath ?? join(await getDatabasesPath(), 'study_vault_local.db');
    return await openDatabase(
      path,
      version: 11,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onOpen: _onOpen,
    );
  }

  static final RegExp _alterAddColumnPattern = RegExp(
    r'^\s*ALTER\s+TABLE\s+([^\s(]+)\s+ADD\s+COLUMN\s+([^\s(]+)',
    caseSensitive: false,
  );

  /// Safely executes an idempotent schema command, skipping already-present columns
  /// before touching SQLite to avoid native duplicate-column log noise.
  Future<void> _safeExecute(Database db, String sql) async {
    try {
      final match = _alterAddColumnPattern.firstMatch(sql);
      if (match != null) {
        final table = match.group(1)!;
        final column = match.group(2)!.toLowerCase();
        final cols = await db.rawQuery('PRAGMA table_info($table)');
        if (cols.any((row) => (row['name'] as String?)?.toLowerCase() == column)) {
          return;
        }
      }
      await db.execute(sql);
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (!msg.contains('duplicate column name')) {
        debugPrint('LocalDB schema update note: $e (query: $sql)');
      }
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    // Folders
    await db.execute('''
      CREATE TABLE folders (
        id TEXT PRIMARY KEY,
        user_id TEXT,
        name TEXT,
        parent_id TEXT,
        created_at TEXT,
        updated_at TEXT,
        sync_status TEXT DEFAULT 'synced'
      )
    ''');

    // Notes
    await db.execute('''
      CREATE TABLE notes (
        id TEXT PRIMARY KEY,
        user_id TEXT,
        folder_id TEXT,
        title TEXT,
        content TEXT,
        created_at TEXT,
        updated_at TEXT,
        sync_status TEXT DEFAULT 'synced'
      )
    ''');

    // File Metadata
    await db.execute('''
      CREATE TABLE files (
        id TEXT PRIMARY KEY,
        user_id TEXT,
        folder_id TEXT,
        name TEXT,
        storage_path TEXT,
        mime_type TEXT,
        file_size INTEGER DEFAULT 0,
        file_type TEXT DEFAULT 'PDF',
        created_at TEXT,
        updated_at TEXT,
        sync_status TEXT DEFAULT 'synced'
      )
    ''');

    // Flashcards
    await db.execute('''
      CREATE TABLE IF NOT EXISTS flashcards (
        id TEXT PRIMARY KEY,
        user_id TEXT DEFAULT 'guest',
        folder_id TEXT,
        topic TEXT,
        front TEXT,
        back TEXT,
        mastery_level INTEGER DEFAULT 0,
        created_at TEXT,
        last_reviewed TEXT
      )
    ''');

    // Study Activity & Stats
    await db.execute('''
      CREATE TABLE IF NOT EXISTS study_stats (
        key TEXT PRIMARY KEY,
        value_int INTEGER DEFAULT 0,
        value_text TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS topic_progress (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        topic TEXT NOT NULL,
        attempts INTEGER DEFAULT 0,
        correct INTEGER DEFAULT 0,
        incorrect INTEGER DEFAULT 0,
        updated_at TEXT NOT NULL,
        UNIQUE(user_id, topic)
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_topic_progress_user ON topic_progress(user_id, topic)');

    // Quick Scratchpad / Sticky Notes
    await db.execute('''
      CREATE TABLE IF NOT EXISTS scratchpad (
        id TEXT PRIMARY KEY,
        title TEXT,
        content TEXT,
        updated_at TEXT
      )
    ''');

    // Exam Goals
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exam_goals (
        id TEXT PRIMARY KEY,
        title TEXT,
        subject TEXT,
        target_date TEXT,
        syllabus_percent INTEGER DEFAULT 0,
        created_at TEXT
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS flashcards (
          id TEXT PRIMARY KEY,
          user_id TEXT DEFAULT 'guest',
          folder_id TEXT,
          topic TEXT,
          front TEXT,
          back TEXT,
          mastery_level INTEGER DEFAULT 0,
          created_at TEXT,
          last_reviewed TEXT
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS study_stats (
          key TEXT PRIMARY KEY,
          value_int INTEGER DEFAULT 0,
          value_text TEXT,
          updated_at TEXT
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS scratchpad (
          id TEXT PRIMARY KEY,
          title TEXT,
          content TEXT,
          updated_at TEXT
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS exam_goals (
          id TEXT PRIMARY KEY,
          title TEXT,
          subject TEXT,
          target_date TEXT,
          syllabus_percent INTEGER DEFAULT 0,
          created_at TEXT
        )
      ''');
    }

    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS outbox_operations (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          entity_type TEXT NOT NULL,
          entity_id TEXT NOT NULL,
          operation TEXT NOT NULL,
          payload TEXT,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          attempt_count INTEGER DEFAULT 0,
          status TEXT NOT NULL DEFAULT 'pending',
          last_error TEXT,
          next_retry_at TEXT
        )
      ''');
      await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_outbox_user_status ON outbox_operations(user_id, status)');
      await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_outbox_retry ON outbox_operations(status, next_retry_at)');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS sync_metadata (
          key TEXT PRIMARY KEY,
          value TEXT,
          updated_at TEXT NOT NULL
        )
      ''');

      const tables = [
        'workspaces',
        'academic_years',
        'academic_periods',
        'academic_subjects',
        'folders',
        'materials',
        'labels',
        'material_labels',
        'personal_topics',
      ];
      for (final tbl in tables) {
        await _safeExecute(db, 'ALTER TABLE $tbl ADD COLUMN deleted_at TEXT');
        await _safeExecute(db, 'ALTER TABLE $tbl ADD COLUMN remote_updated_at TEXT');
      }
    }

    if (oldVersion < 4) {
      await _createPhase9Tables(db);
    }

    if (oldVersion < 5) {
      await _createPhase11Tables(db);
    }

    if (oldVersion < 6) {
      await _createClassroomTables(db);
    }

    if (oldVersion < 7) {
      await _upgradeToVersion7(db);
    }

    if (oldVersion < 8) {
      await _upgradeToVersion8(db);
    }

    if (oldVersion < 9) {
      await _upgradeToVersion9(db);
    }

    if (oldVersion < 10) {
      await _upgradeToVersion10(db);
    }

    if (oldVersion < 11) {
      await _upgradeToVersion11(db);
    }
  }

  Future<void> _upgradeToVersion9(Database db) async {
    // Align academic_years with Supabase LWW timestamp column
    await _safeExecute(db, 'ALTER TABLE academic_years ADD COLUMN updated_at TEXT');
  }

  Future<void> _upgradeToVersion10(Database db) async {
    // Real Google Classroom sync metadata (backwards-compatible additive columns)
    await _safeExecute(db, "ALTER TABLE classrooms ADD COLUMN source TEXT DEFAULT 'local'");
    await _safeExecute(db, 'ALTER TABLE classrooms ADD COLUMN external_id TEXT');
    await _safeExecute(db, 'ALTER TABLE classrooms ADD COLUMN external_url TEXT');
    await _safeExecute(db, 'ALTER TABLE classrooms ADD COLUMN google_account_email TEXT');
    await _safeExecute(db, 'ALTER TABLE classrooms ADD COLUMN last_synced_at TEXT');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_classrooms_external ON classrooms(source, external_id)');

    await _safeExecute(db, 'ALTER TABLE classroom_topics ADD COLUMN external_id TEXT');

    await _safeExecute(db, 'ALTER TABLE classroom_items ADD COLUMN external_id TEXT');
    await _safeExecute(db, 'ALTER TABLE classroom_items ADD COLUMN external_url TEXT');
    await _safeExecute(db, 'ALTER TABLE classroom_items ADD COLUMN attachments_json TEXT');
    await _safeExecute(db, "ALTER TABLE classroom_items ADD COLUMN state TEXT DEFAULT 'PUBLISHED'");

    await _safeExecute(db, 'ALTER TABLE classroom_submissions ADD COLUMN external_id TEXT');
    await _safeExecute(db, 'ALTER TABLE classroom_submissions ADD COLUMN external_state TEXT');
    await _safeExecute(db, 'ALTER TABLE classroom_submissions ADD COLUMN late INTEGER DEFAULT 0');
    await _safeExecute(db, 'ALTER TABLE classroom_submissions ADD COLUMN alternate_link TEXT');

    await _safeExecute(db, 'ALTER TABLE classroom_announcements ADD COLUMN external_id TEXT');
    await _safeExecute(db, 'ALTER TABLE classroom_announcements ADD COLUMN external_url TEXT');
    await _safeExecute(db, 'ALTER TABLE classroom_announcements ADD COLUMN attachments_json TEXT');

    await _safeExecute(db, 'ALTER TABLE academic_events ADD COLUMN external_id TEXT');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_events_external ON academic_events(external_id)');

    await _safeExecute(db, 'ALTER TABLE materials ADD COLUMN external_id TEXT');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_materials_external ON materials(external_id)');
  }

  Future<void> _upgradeToVersion11(Database db) async {
    // Cloud sync columns for Tasks, Calendar Events, and Classrooms
    await _safeExecute(db, 'ALTER TABLE academic_events ADD COLUMN remote_updated_at TEXT');
    await _safeExecute(db, "ALTER TABLE academic_events ADD COLUMN sync_status TEXT DEFAULT 'pending'");

    const classroomTables = [
      'classrooms',
      'classroom_topics',
      'classroom_items',
      'classroom_submissions',
      'classroom_announcements',
    ];
    for (final table in classroomTables) {
      await _safeExecute(db, "ALTER TABLE $table ADD COLUMN user_id TEXT DEFAULT 'guest'");
      await _safeExecute(db, 'ALTER TABLE $table ADD COLUMN updated_at TEXT');
      await _safeExecute(db, 'ALTER TABLE $table ADD COLUMN deleted_at TEXT');
      await _safeExecute(db, 'ALTER TABLE $table ADD COLUMN remote_updated_at TEXT');
      await _safeExecute(db, "ALTER TABLE $table ADD COLUMN sync_status TEXT DEFAULT 'pending'");
      await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_${table}_user_id ON $table(user_id)');
    }
    // Backfill missing user_id on existing local classrooms from creator/student/author
    await _safeExecute(
      db,
      "UPDATE classrooms SET user_id = creator_id WHERE (user_id IS NULL OR user_id = 'guest') AND creator_id IS NOT NULL AND creator_id != 'google_classroom'",
    );
    await _safeExecute(
      db,
      "UPDATE classroom_items SET user_id = creator_id WHERE (user_id IS NULL OR user_id = 'guest') AND creator_id IS NOT NULL AND creator_id != 'google_classroom'",
    );
    await _safeExecute(
      db,
      "UPDATE classroom_submissions SET user_id = student_id WHERE (user_id IS NULL OR user_id = 'guest') AND student_id IS NOT NULL",
    );
    await _safeExecute(
      db,
      "UPDATE classroom_announcements SET user_id = author_id WHERE (user_id IS NULL OR user_id = 'guest') AND author_id IS NOT NULL AND author_id != 'google_classroom'",
    );
    await _safeExecute(
      db,
      "UPDATE classrooms SET updated_at = COALESCE(updated_at, created_at) WHERE updated_at IS NULL",
    );
    await _safeExecute(
      db,
      "UPDATE classroom_topics SET updated_at = COALESCE(updated_at, created_at) WHERE updated_at IS NULL",
    );
    await _safeExecute(
      db,
      "UPDATE classroom_items SET updated_at = COALESCE(updated_at, created_at) WHERE updated_at IS NULL",
    );
    await _safeExecute(
      db,
      "UPDATE classroom_submissions SET updated_at = COALESCE(updated_at, submitted_at, graded_at) WHERE updated_at IS NULL",
    );
    await _safeExecute(
      db,
      "UPDATE classroom_announcements SET updated_at = COALESCE(updated_at, created_at) WHERE updated_at IS NULL",
    );
  }

  Future<void> _upgradeToVersion7(Database db) async {
    // Phase 11 AI Multi-material and feedback schema upgrades
    await _safeExecute(db, 'ALTER TABLE ai_conversations ADD COLUMN material_ids_json TEXT');
    await _safeExecute(db, 'ALTER TABLE ai_messages ADD COLUMN feedback INTEGER DEFAULT 0');
  }

  Future<void> _upgradeToVersion8(Database db) async {
    await _createPlannerV8Tables(db);
  }

  Future<void> _createPlannerV8Tables(Database db) async {
    // Safe additive upgrades to existing core tables
    await _safeExecute(db, 'ALTER TABLE academic_structures ADD COLUMN education_level TEXT');
    await _safeExecute(db, 'ALTER TABLE academic_structures ADD COLUMN daily_study_goal_minutes INTEGER DEFAULT 120');
    await _safeExecute(db, 'ALTER TABLE academic_structures ADD COLUMN study_preferences_json TEXT');

    await _safeExecute(db, 'ALTER TABLE academic_subjects ADD COLUMN teacher_name TEXT');
    await _safeExecute(db, 'ALTER TABLE academic_subjects ADD COLUMN room TEXT');
    await _safeExecute(db, 'ALTER TABLE academic_subjects ADD COLUMN color_hex TEXT');
    await _safeExecute(db, 'ALTER TABLE academic_subjects ADD COLUMN target_attendance_percent INTEGER DEFAULT 75');
    await _safeExecute(db, 'ALTER TABLE academic_subjects ADD COLUMN credits INTEGER DEFAULT 0');

    await _safeExecute(db, "ALTER TABLE exam_goals ADD COLUMN user_id TEXT DEFAULT 'guest'");
    await _safeExecute(db, 'ALTER TABLE exam_goals ADD COLUMN workspace_id TEXT');
    await _safeExecute(db, 'ALTER TABLE exam_goals ADD COLUMN academic_period_id TEXT');
    await _safeExecute(db, 'ALTER TABLE exam_goals ADD COLUMN subject_id TEXT');
    await _safeExecute(db, 'ALTER TABLE exam_goals ADD COLUMN exam_time TEXT');
    await _safeExecute(db, 'ALTER TABLE exam_goals ADD COLUMN room TEXT');
    await _safeExecute(db, 'ALTER TABLE exam_goals ADD COLUMN difficulty TEXT');
    await _safeExecute(db, 'ALTER TABLE exam_goals ADD COLUMN daily_study_time TEXT');
    await _safeExecute(db, 'ALTER TABLE exam_goals ADD COLUMN topics_json TEXT');
    await _safeExecute(db, 'ALTER TABLE exam_goals ADD COLUMN is_completed INTEGER DEFAULT 0');
    await _safeExecute(db, 'ALTER TABLE exam_goals ADD COLUMN completed_at TEXT');
    await _safeExecute(db, 'ALTER TABLE exam_goals ADD COLUMN reminder_days_before INTEGER DEFAULT 3');
    await _safeExecute(db, 'ALTER TABLE exam_goals ADD COLUMN notes TEXT');

    await _safeExecute(db, 'ALTER TABLE flashcards ADD COLUMN next_review_date TEXT');
    await _safeExecute(db, 'ALTER TABLE flashcards ADD COLUMN interval_days INTEGER DEFAULT 0');
    await _safeExecute(db, 'ALTER TABLE flashcards ADD COLUMN repetitions INTEGER DEFAULT 0');
    await _safeExecute(db, 'ALTER TABLE flashcards ADD COLUMN ease_factor REAL DEFAULT 2.5');

    // New Student Academic Planner tables
    await db.execute('''
      CREATE TABLE IF NOT EXISTS academic_tasks (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        workspace_id TEXT,
        academic_period_id TEXT,
        subject_id TEXT,
        classroom_item_id TEXT,
        title TEXT NOT NULL,
        description TEXT,
        task_type TEXT NOT NULL DEFAULT 'task',
        priority INTEGER DEFAULT 1,
        due_date TEXT,
        reminder_at TEXT,
        is_completed INTEGER DEFAULT 0,
        completed_at TEXT,
        checklist_json TEXT,
        estimated_minutes INTEGER DEFAULT 30,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        remote_updated_at TEXT,
        sync_status TEXT DEFAULT 'synced'
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_tasks_user_due ON academic_tasks(user_id, due_date)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_tasks_user_subj ON academic_tasks(user_id, subject_id)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS timetable_entries (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        workspace_id TEXT,
        academic_period_id TEXT,
        subject_id TEXT,
        title TEXT NOT NULL,
        entry_type TEXT NOT NULL DEFAULT 'class',
        day_of_week INTEGER NOT NULL,
        start_minutes INTEGER NOT NULL,
        end_minutes INTEGER NOT NULL,
        teacher_name TEXT,
        room TEXT,
        is_recurring INTEGER DEFAULT 1,
        specific_date TEXT,
        color_hex TEXT,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_timetable_user_day ON timetable_entries(user_id, day_of_week)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS academic_events (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        workspace_id TEXT,
        academic_period_id TEXT,
        subject_id TEXT,
        title TEXT NOT NULL,
        event_type TEXT NOT NULL DEFAULT 'event',
        start_date TEXT NOT NULL,
        end_date TEXT,
        is_all_day INTEGER DEFAULT 1,
        reminder_at TEXT,
        color_hex TEXT,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_events_user_date ON academic_events(user_id, start_date)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS study_sessions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        workspace_id TEXT,
        academic_period_id TEXT,
        subject_id TEXT,
        task_id TEXT,
        title TEXT NOT NULL,
        session_type TEXT NOT NULL DEFAULT 'pomodoro',
        planned_minutes INTEGER DEFAULT 25,
        actual_minutes INTEGER DEFAULT 0,
        started_at TEXT NOT NULL,
        ended_at TEXT,
        is_completed INTEGER DEFAULT 0,
        notes TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_sessions_user_start ON study_sessions(user_id, started_at)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS attendance_records (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        workspace_id TEXT,
        academic_period_id TEXT,
        subject_id TEXT NOT NULL,
        timetable_entry_id TEXT,
        session_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'present',
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_attendance_user_subj ON attendance_records(user_id, subject_id)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS in_app_reminders (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        trigger_at TEXT NOT NULL,
        is_read INTEGER DEFAULT 0,
        is_dismissed INTEGER DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_reminders_user_read ON in_app_reminders(user_id, is_read, is_dismissed)');
  }

  Future<void> _createPhase9Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS student_profiles (
        id TEXT PRIMARY KEY,
        username TEXT UNIQUE,
        full_name TEXT,
        avatar_url TEXT,
        institution TEXT,
        degree TEXT,
        branch TEXT,
        semester TEXT,
        is_searchable INTEGER DEFAULT 1,
        allow_group_invites TEXT DEFAULT 'anyone',
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_student_profiles_username ON student_profiles(username)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS shares (
        id TEXT PRIMARY KEY,
        owner_id TEXT NOT NULL,
        recipient_id TEXT,
        resource_type TEXT NOT NULL DEFAULT 'material',
        resource_id TEXT NOT NULL,
        permission TEXT NOT NULL DEFAULT 'view',
        status TEXT NOT NULL DEFAULT 'active',
        message TEXT,
        owner_username TEXT,
        owner_name TEXT,
        recipient_username TEXT,
        resource_title TEXT,
        created_at TEXT NOT NULL,
        expires_at TEXT,
        revoked_at TEXT,
        sync_status TEXT DEFAULT 'synced'
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_shares_owner ON shares(owner_id)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_shares_recipient ON shares(recipient_id)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_shares_resource ON shares(resource_id)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS study_groups (
        id TEXT PRIMARY KEY,
        owner_id TEXT NOT NULL,
        name TEXT NOT NULL,
        description TEXT,
        member_count INTEGER DEFAULT 1,
        owner_username TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_study_groups_owner ON study_groups(owner_id)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS group_members (
        id TEXT PRIMARY KEY,
        group_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        username TEXT,
        full_name TEXT,
        role TEXT NOT NULL DEFAULT 'member',
        status TEXT NOT NULL DEFAULT 'invited',
        created_at TEXT NOT NULL,
        joined_at TEXT,
        UNIQUE(group_id, user_id)
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_group_members_group_user ON group_members(group_id, user_id)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS group_resources (
        id TEXT PRIMARY KEY,
        group_id TEXT NOT NULL,
        resource_id TEXT NOT NULL,
        resource_type TEXT NOT NULL DEFAULT 'material',
        shared_by TEXT NOT NULL,
        shared_by_username TEXT,
        resource_title TEXT,
        permission TEXT NOT NULL DEFAULT 'view',
        created_at TEXT NOT NULL,
        expires_at TEXT,
        UNIQUE(group_id, resource_id)
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_group_resources_group ON group_resources(group_id)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS study_packs (
        id TEXT PRIMARY KEY,
        owner_id TEXT NOT NULL,
        owner_username TEXT,
        name TEXT NOT NULL,
        description TEXT,
        item_count INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_study_packs_owner ON study_packs(owner_id)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS study_pack_items (
        id TEXT PRIMARY KEY,
        study_pack_id TEXT NOT NULL,
        material_id TEXT NOT NULL,
        material_title TEXT,
        material_type TEXT,
        order_index INTEGER DEFAULT 0,
        UNIQUE(study_pack_id, material_id)
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_study_pack_items_pack ON study_pack_items(study_pack_id)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS share_notifications (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        type TEXT NOT NULL,
        title TEXT NOT NULL,
        message TEXT NOT NULL,
        reference_id TEXT,
        reference_type TEXT,
        is_read INTEGER DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_share_notifications_user_read ON share_notifications(user_id, is_read)');
  }

  Future<void> _createPhase11Tables(Database db) async {
    // Document Chunks for Local Vector & Hybrid RAG Retrieval
    await db.execute('''
      CREATE TABLE IF NOT EXISTS document_chunks (
        id TEXT PRIMARY KEY,
        material_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        workspace_id TEXT,
        academic_period_id TEXT,
        subject_id TEXT,
        folder_id TEXT,
        page_number INTEGER DEFAULT 1,
        chunk_index INTEGER DEFAULT 0,
        text TEXT NOT NULL,
        embedding TEXT,
        token_count INTEGER DEFAULT 0,
        metadata TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_doc_chunks_user_material ON document_chunks(user_id, material_id)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_doc_chunks_user_ws ON document_chunks(user_id, workspace_id)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_doc_chunks_user_subj ON document_chunks(user_id, subject_id)');

    // Phase 11 AI Conversation Sessions
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ai_conversations (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        workspace_id TEXT,
        subject_id TEXT,
        material_id TEXT,
        material_ids_json TEXT,
        title TEXT NOT NULL,
        mode TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_ai_conversations_user ON ai_conversations(user_id)');
    await _safeExecute(db, 'ALTER TABLE ai_conversations ADD COLUMN material_ids_json TEXT');

    // Phase 11 AI Messages
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ai_messages (
        id TEXT PRIMARY KEY,
        conversation_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        role TEXT NOT NULL,
        content TEXT NOT NULL,
        sources TEXT,
        image_path TEXT,
        feedback INTEGER DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_ai_messages_conv ON ai_messages(conversation_id)');
    await _safeExecute(db, 'ALTER TABLE ai_messages ADD COLUMN image_path TEXT');
    await _safeExecute(db, 'ALTER TABLE ai_messages ADD COLUMN feedback INTEGER DEFAULT 0');

    // Material indexing status columns
    await _safeExecute(db, "ALTER TABLE materials ADD COLUMN indexing_status TEXT DEFAULT 'NOT_INDEXED'");
    await _safeExecute(db, 'ALTER TABLE materials ADD COLUMN indexing_error TEXT');
    await _safeExecute(db, 'ALTER TABLE materials ADD COLUMN indexed_at TEXT');

    // AI Study Artifacts: Study Plans & Quizzes
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ai_study_plans (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        workspace_id TEXT,
        subject_id TEXT,
        title TEXT NOT NULL,
        plan_data TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ai_quizzes (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        workspace_id TEXT,
        subject_id TEXT,
        material_id TEXT,
        title TEXT NOT NULL,
        questions_data TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createClassroomTables(Database db) async {
    // 1. Classrooms
    await db.execute('''
      CREATE TABLE IF NOT EXISTS classrooms (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        section TEXT,
        subject TEXT,
        room TEXT,
        code TEXT NOT NULL UNIQUE,
        description TEXT,
        banner_theme TEXT DEFAULT 'indigo',
        creator_id TEXT NOT NULL,
        creator_name TEXT NOT NULL,
        creator_avatar TEXT,
        academic_subject_id TEXT,
        student_count INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_classrooms_code ON classrooms(code)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_classrooms_creator ON classrooms(creator_id)');

    // 2. Classroom Topics (Syllabus modules)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS classroom_topics (
        id TEXT PRIMARY KEY,
        classroom_id TEXT NOT NULL,
        title TEXT NOT NULL,
        order_index INTEGER DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_classroom_topics_class ON classroom_topics(classroom_id)');

    // 3. Classroom Items (Assignments, Materials, Quizzes, Questions)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS classroom_items (
        id TEXT PRIMARY KEY,
        classroom_id TEXT NOT NULL,
        topic_id TEXT,
        type TEXT NOT NULL DEFAULT 'assignment',
        title TEXT NOT NULL,
        description TEXT,
        due_date TEXT,
        max_points INTEGER DEFAULT 100,
        rubric_json TEXT,
        attachment_ids TEXT,
        creator_id TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_classroom_items_class ON classroom_items(classroom_id)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_classroom_items_topic ON classroom_items(topic_id)');

    // 4. Classroom Submissions (Turn-in, AI review, teacher grade)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS classroom_submissions (
        id TEXT PRIMARY KEY,
        classroom_id TEXT NOT NULL,
        item_id TEXT NOT NULL,
        student_id TEXT NOT NULL,
        student_name TEXT NOT NULL,
        student_email TEXT,
        status TEXT NOT NULL DEFAULT 'assigned',
        submitted_at TEXT,
        content TEXT,
        attached_material_ids TEXT,
        grade REAL,
        teacher_feedback TEXT,
        ai_suggested_score REAL,
        ai_feedback_draft TEXT,
        rubric_scores_json TEXT,
        graded_at TEXT,
        UNIQUE(classroom_id, item_id, student_id)
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_submissions_item ON classroom_submissions(item_id)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_submissions_student ON classroom_submissions(student_id)');

    // 5. Classroom Stream Announcements
    await db.execute('''
      CREATE TABLE IF NOT EXISTS classroom_announcements (
        id TEXT PRIMARY KEY,
        classroom_id TEXT NOT NULL,
        author_id TEXT NOT NULL,
        author_name TEXT NOT NULL,
        author_role TEXT DEFAULT 'teacher',
        content TEXT NOT NULL,
        is_pinned INTEGER DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_announcements_class ON classroom_announcements(classroom_id)');

    // 6. Classroom Members (Roster)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS classroom_members (
        id TEXT PRIMARY KEY,
        classroom_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT 'student',
        name TEXT NOT NULL,
        email TEXT,
        joined_at TEXT NOT NULL,
        UNIQUE(classroom_id, user_id)
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_members_class_user ON classroom_members(classroom_id, user_id)');

    // Note: Do not auto-seed demo classrooms for real user accounts.
    // Users join or create their own classrooms from the Classrooms screen.
  }

  Future<void> _onOpen(Database db) async {
    // Ensure Phase 9 collaboration tables exist
    await _createPhase9Tables(db);
    // Ensure all tables exist
    await db.execute('''
      CREATE TABLE IF NOT EXISTS flashcards (
        id TEXT PRIMARY KEY,
        user_id TEXT DEFAULT 'guest',
        folder_id TEXT,
        topic TEXT,
        front TEXT,
        back TEXT,
        mastery_level INTEGER DEFAULT 0,
        created_at TEXT,
        last_reviewed TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS study_stats (
        key TEXT PRIMARY KEY,
        value_int INTEGER DEFAULT 0,
        value_text TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS topic_progress (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        topic TEXT NOT NULL,
        attempts INTEGER DEFAULT 0,
        correct INTEGER DEFAULT 0,
        incorrect INTEGER DEFAULT 0,
        updated_at TEXT NOT NULL,
        UNIQUE(user_id, topic)
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_topic_progress_user ON topic_progress(user_id, topic)');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS scratchpad (
        id TEXT PRIMARY KEY,
        title TEXT,
        content TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exam_goals (
        id TEXT PRIMARY KEY,
        title TEXT,
        subject TEXT,
        target_date TEXT,
        syllabus_percent INTEGER DEFAULT 0,
        created_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS workspaces (
        id TEXT PRIMARY KEY,
        user_id TEXT,
        name TEXT,
        purpose TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await _safeExecute(db, 'ALTER TABLE workspaces ADD COLUMN purpose TEXT');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS academic_structures (
        id TEXT PRIMARY KEY,
        workspace_id TEXT,
        user_id TEXT,
        purpose TEXT,
        institution_name TEXT,
        degree TEXT,
        branch TEXT,
        academic_year TEXT,
        semester_or_class TEXT,
        stream TEXT,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS academic_years (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        year_name TEXT NOT NULL,
        is_current INTEGER DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS academic_periods (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        academic_year_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        period_type TEXT NOT NULL,
        is_current INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS academic_subjects (
        id TEXT PRIMARY KEY,
        academic_structure_id TEXT,
        academic_period_id TEXT,
        user_id TEXT,
        name TEXT,
        code TEXT,
        description TEXT,
        order_index INTEGER DEFAULT 0,
        is_archived INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await _safeExecute(db, 'ALTER TABLE academic_subjects ADD COLUMN academic_period_id TEXT');
    await _safeExecute(db, 'ALTER TABLE academic_subjects ADD COLUMN code TEXT');
    await _safeExecute(db, 'ALTER TABLE academic_subjects ADD COLUMN description TEXT');
    await _safeExecute(db, 'ALTER TABLE academic_subjects ADD COLUMN is_archived INTEGER DEFAULT 0');
    await _safeExecute(db, 'ALTER TABLE academic_subjects ADD COLUMN updated_at TEXT');
    await _safeExecute(db, 'ALTER TABLE files ADD COLUMN subject_id TEXT');
    await _safeExecute(db, 'ALTER TABLE notes ADD COLUMN subject_id TEXT');

    // Phase 6: Folders enhancements
    await _safeExecute(db, 'ALTER TABLE folders ADD COLUMN workspace_id TEXT');
    await _safeExecute(db, 'ALTER TABLE folders ADD COLUMN academic_period_id TEXT');
    await _safeExecute(db, 'ALTER TABLE folders ADD COLUMN subject_id TEXT');
    await _safeExecute(db, 'ALTER TABLE folders ADD COLUMN order_index INTEGER DEFAULT 0');
    await _safeExecute(db, 'ALTER TABLE folders ADD COLUMN is_archived INTEGER DEFAULT 0');

    // Phase 6: Materials library
    await db.execute('''
      CREATE TABLE IF NOT EXISTS materials (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        workspace_id TEXT,
        academic_period_id TEXT,
        subject_id TEXT,
        folder_id TEXT,
        title TEXT NOT NULL,
        description TEXT,
        original_file_name TEXT,
        type TEXT NOT NULL,
        content TEXT,
        file_path TEXT,
        storage_path TEXT,
        mime_type TEXT,
        file_size INTEGER DEFAULT 0,
        remote_url TEXT,
        is_favorite INTEGER DEFAULT 0,
        is_archived INTEGER DEFAULT 0,
        is_inbox INTEGER DEFAULT 0,
        source TEXT,
        import_status TEXT DEFAULT 'imported',
        content_hash TEXT,
        indexing_status TEXT DEFAULT 'NOT_INDEXED',
        indexing_error TEXT,
        indexed_at TEXT,
        last_opened_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT DEFAULT 'synced'
      )
    ''');

    // Phase 6: Labels & Many-to-Many Material-Label associations
    await db.execute('''
      CREATE TABLE IF NOT EXISTS labels (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        workspace_id TEXT,
        name TEXT NOT NULL,
        color_hex TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS material_labels (
        material_id TEXT NOT NULL,
        label_id TEXT NOT NULL,
        created_at TEXT NOT NULL,
        PRIMARY KEY (material_id, label_id)
      )
    ''');

    // Phase 7: Universal Import & Inbox support
    await _safeExecute(db, 'ALTER TABLE materials ADD COLUMN is_inbox INTEGER DEFAULT 0');
    await _safeExecute(db, 'ALTER TABLE materials ADD COLUMN source TEXT');
    await _safeExecute(db, 'ALTER TABLE materials ADD COLUMN import_status TEXT DEFAULT "imported"');
    await _safeExecute(db, 'ALTER TABLE materials ADD COLUMN content_hash TEXT');
    await _safeExecute(db, "ALTER TABLE materials ADD COLUMN indexing_status TEXT DEFAULT 'NOT_INDEXED'");
    await _safeExecute(db, 'ALTER TABLE materials ADD COLUMN indexing_error TEXT');
    await _safeExecute(db, 'ALTER TABLE materials ADD COLUMN indexed_at TEXT');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_materials_user_inbox ON materials(user_id, is_inbox)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_materials_hash ON materials(content_hash)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_materials_user_ws ON materials(user_id, workspace_id)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_materials_user_subj ON materials(user_id, subject_id)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_materials_user_folder ON materials(user_id, folder_id)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_materials_user_period ON materials(user_id, academic_period_id)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_folders_user_parent ON folders(user_id, parent_id)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_subjects_user_period ON academic_subjects(user_id, academic_period_id)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_periods_user_year ON academic_periods(user_id, academic_year_id)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS personal_topics (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        description TEXT,
        order_index INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // Safe migration from legacy files and notes into materials if not already present
    await _safeExecute(db, '''
      INSERT OR IGNORE INTO materials (
        id, user_id, subject_id, folder_id, title, original_file_name, type, storage_path, mime_type, file_size, created_at, updated_at, sync_status
      )
      SELECT id, user_id, subject_id, folder_id, name, name, 'PDF', storage_path, mime_type, file_size, created_at, updated_at, sync_status FROM files;
    ''');
    await _safeExecute(db, '''
      INSERT OR IGNORE INTO materials (
        id, user_id, subject_id, folder_id, title, original_file_name, type, content, created_at, updated_at, sync_status
      )
      SELECT id, user_id, subject_id, folder_id, title, title, 'NOTE', content, created_at, updated_at, sync_status FROM notes;
    ''');

    // Phase 8: Outbox pattern for reliable offline-first sync
    await db.execute('''
      CREATE TABLE IF NOT EXISTS outbox_operations (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        operation TEXT NOT NULL,
        payload TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        attempt_count INTEGER DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'pending',
        last_error TEXT,
        next_retry_at TEXT
      )
    ''');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_outbox_user_status ON outbox_operations(user_id, status)');
    await _safeExecute(db, 'CREATE INDEX IF NOT EXISTS idx_outbox_retry ON outbox_operations(status, next_retry_at)');

    // Phase 8: Sync Metadata
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_metadata (
        key TEXT PRIMARY KEY,
        value TEXT,
        updated_at TEXT NOT NULL
      )
    ''');

    const synchronizableTables = [
      'workspaces',
      'academic_years',
      'academic_periods',
      'academic_subjects',
      'folders',
      'materials',
      'labels',
      'material_labels',
      'personal_topics',
    ];
    for (final tbl in synchronizableTables) {
      await _safeExecute(db, 'ALTER TABLE $tbl ADD COLUMN deleted_at TEXT');
      await _safeExecute(db, 'ALTER TABLE $tbl ADD COLUMN remote_updated_at TEXT');
    }

    // Ensure Phase 11 AI & RAG tables exist
    await _createPhase11Tables(db);

    // Ensure Google Classroom tables exist and are seeded
    await _createClassroomTables(db);

    // Ensure Phase 13 Student Academic Planner v8 tables & columns exist
    await _createPlannerV8Tables(db);

    // Ensure Google Classroom v10 additive columns exist on older & freshly created DB files
    await _upgradeToVersion10(db);

    // Ensure v11 cloud sync columns exist on planner & classroom tables
    await _upgradeToVersion11(db);

    // Clean up any legacy preseeded items or pre-fix prompt-leaked caches
    try {
      await db.delete('folders', where: "id IN ('folder_dbms', 'folder_os', 'folder_cn', 'folder_ai')");
      await db.delete('files', where: "id IN ('file_dbms_1', 'file_dbms_2', 'file_os_1', 'file_cn_1')");
      await db.delete('notes', where: "id IN ('note_acid', 'note_deadlock', 'note_tcp')");
      await db.delete('materials', where: "id IN ('file_dbms_1', 'file_dbms_2', 'file_os_1', 'file_cn_1', 'note_acid', 'note_deadlock', 'note_tcp')");
      await db.delete(
        'flashcards',
        where: "front LIKE '%Spaced Repetition Specialist%' OR front LIKE '%REFERENCE VAULT MATERIAL%'",
      );
      await db.delete(
        'ai_quizzes',
        where: "questions_data LIKE '%Chief Examination Assessor%' OR questions_data LIKE '%REFERENCE VAULT MATERIAL%'",
      );
    } catch (e) {
      debugPrint('Legacy cleanup note: $e');
    }
  }

  /// Securely purges all user-scoped records from local storage on logout/account switch.
  Future<void> clearUserData(String userId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('outbox_operations', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('material_labels', where: 'material_id IN (SELECT id FROM materials WHERE user_id = ?)', whereArgs: [userId]);
      await txn.delete('materials', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('folders', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('labels', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('notes', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('files', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('flashcards', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('academic_subjects', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('academic_periods', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('academic_years', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('academic_structures', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('workspaces', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('personal_topics', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('shares', where: 'owner_id = ? OR recipient_id = ?', whereArgs: [userId, userId]);
      await txn.delete('study_pack_items', where: 'study_pack_id IN (SELECT id FROM study_packs WHERE owner_id = ?)', whereArgs: [userId]);
      await txn.delete('study_packs', where: 'owner_id = ?', whereArgs: [userId]);
      await txn.delete('group_resources', where: 'shared_by = ? OR group_id IN (SELECT id FROM study_groups WHERE owner_id = ?)', whereArgs: [userId, userId]);
      await txn.delete('group_members', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('study_groups', where: 'owner_id = ?', whereArgs: [userId]);
      await txn.delete('share_notifications', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('document_chunks', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('ai_conversations', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('ai_messages', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('ai_study_plans', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('ai_quizzes', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('academic_tasks', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('timetable_entries', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('academic_events', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('study_sessions', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('attendance_records', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('in_app_reminders', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('exam_goals', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('topic_progress', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('student_profiles', where: 'id = ?', whereArgs: [userId]);
      await txn.delete('sync_metadata', where: 'key LIKE ?', whereArgs: ['%_$userId']);
      await txn.delete(
        'classroom_submissions',
        where: 'student_id = ? OR classroom_id IN (SELECT id FROM classrooms WHERE creator_id = ?)',
        whereArgs: [userId, userId],
      );
      await txn.delete(
        'classroom_announcements',
        where: 'author_id = ? OR classroom_id IN (SELECT id FROM classrooms WHERE creator_id = ?)',
        whereArgs: [userId, userId],
      );
      await txn.delete(
        'classroom_items',
        where: 'creator_id = ? OR classroom_id IN (SELECT id FROM classrooms WHERE creator_id = ?)',
        whereArgs: [userId, userId],
      );
      await txn.delete(
        'classroom_topics',
        where: 'classroom_id IN (SELECT id FROM classrooms WHERE creator_id = ?)',
        whereArgs: [userId],
      );
      await txn.delete(
        'classroom_members',
        where: 'user_id = ? OR classroom_id IN (SELECT id FROM classrooms WHERE creator_id = ?)',
        whereArgs: [userId, userId],
      );
      await txn.delete('classrooms', where: 'creator_id = ?', whereArgs: [userId]);
      // Global tables without a user_id column — wipe on logout to prevent cross-account bleed.
      await txn.delete('scratchpad');
      await txn.delete('study_stats');
    });
  }

  /// Safely migrates offline/guest records to the newly authenticated user UID,
  /// preventing data loss and queueing records for cloud sync.
  Future<void> migrateUserData(String fromUserId, String toUserId) async {
    if (fromUserId == toUserId) return;
    final db = await database;
    await db.transaction((txn) async {
      const userTables = [
        'workspaces',
        'academic_years',
        'academic_periods',
        'academic_subjects',
        'academic_structures',
        'folders',
        'materials',
        'labels',
        'notes',
        'files',
        'flashcards',
        'personal_topics',
        'topic_progress',
        'exam_goals',
        'academic_tasks',
        'timetable_entries',
        'academic_events',
        'study_sessions',
        'attendance_records',
        'in_app_reminders',
        'ai_conversations',
        'ai_messages',
        'ai_study_plans',
        'ai_quizzes',
        'document_chunks',
        'classrooms',
        'classroom_topics',
        'classroom_items',
        'classroom_submissions',
        'classroom_announcements',
        'outbox_operations',
      ];

      for (final table in userTables) {
        try {
          await txn.update(
            table,
            {'user_id': toUserId},
            where: 'user_id = ?',
            whereArgs: [fromUserId],
          );
        } catch (e) {
          debugPrint('Migration update note for $table: $e');
        }
      }

      // Migrate classroom ownership/membership/submissions (non-uniform user columns).
      const classroomUserColumns = [
        ('classrooms', 'creator_id'),
        ('classroom_items', 'creator_id'),
        ('classroom_submissions', 'student_id'),
        ('classroom_announcements', 'author_id'),
        ('classroom_members', 'user_id'),
      ];
      for (final (table, column) in classroomUserColumns) {
        try {
          await txn.update(
            table,
            {column: toUserId},
            where: '$column = ?',
            whereArgs: [fromUserId],
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
          // Remove any leftover guest rows that conflicted with existing destination rows
          await txn.delete(
            table,
            where: '$column = ?',
            whereArgs: [fromUserId],
          );
        } catch (e) {
          debugPrint('Migration update note for $table.$column: $e');
        }
      }

      // Ensure outbox operations exist for ALL migrated entities in dependency order
      // so the entire workspace hierarchy syncs to Supabase (not just materials).
      const syncableEntities = [
        ('workspaces', 'workspace'),
        ('academic_years', 'academic_year'),
        ('academic_periods', 'academic_period'),
        ('academic_subjects', 'subject'),
        ('folders', 'folder'),
        ('labels', 'label'),
        ('personal_topics', 'personal_topic'),
        ('materials', 'material'),
        ('classrooms', 'classroom'),
        ('classroom_topics', 'classroom_topic'),
        ('classroom_items', 'classroom_item'),
        ('classroom_submissions', 'classroom_submission'),
        ('classroom_announcements', 'classroom_announcement'),
        ('academic_tasks', 'academic_task'),
        ('academic_events', 'academic_event'),
      ];

      final now = DateTime.now().toIso8601String();

      for (final (table, entityType) in syncableEntities) {
        try {
          final rows = await txn.query(
            table,
            where: 'user_id = ? AND deleted_at IS NULL',
            whereArgs: [toUserId],
          );

          for (final row in rows) {
            final entityId = row['id'] as String;
            final existingOp = await txn.query(
              'outbox_operations',
              where: 'entity_id = ? AND user_id = ?',
              whereArgs: [entityId, toUserId],
            );
            if (existingOp.isEmpty) {
              await txn.insert('outbox_operations', {
                'id': 'mig_${DateTime.now().microsecondsSinceEpoch}_$entityId',
                'user_id': toUserId,
                'entity_type': entityType,
                'entity_id': entityId,
                'operation': 'CREATE',
                'payload': jsonEncode(Map<String, dynamic>.from(row)..remove('sync_status')),
                'created_at': now,
                'updated_at': now,
                'attempt_count': 0,
                'status': 'pending',
              });
            }
          }
        } catch (e) {
          debugPrint('Migration outbox error for $table: $e');
          rethrow;
        }
      }
    });
  }

  /// Clears only downloaded local file caches and temporary files without deleting any cloud metadata.
  Future<void> clearLocalCache(String userId) async {
    final db = await database;
    await db.rawUpdate('''
      UPDATE materials 
      SET file_path = NULL 
      WHERE user_id = ? AND storage_path IS NOT NULL AND storage_path != ''
    ''', [userId]);
  }

  /// Exports all local user data in a portable structured map, ensuring zero credentials or secrets are leaked.
  Future<Map<String, dynamic>> exportUserData(String userId) async {
    final db = await database;
    final workspaces = await db.query('workspaces', where: 'user_id = ?', whereArgs: [userId]);
    final years = await db.query('academic_years', where: 'user_id = ?', whereArgs: [userId]);
    final periods = await db.query('academic_periods', where: 'user_id = ?', whereArgs: [userId]);
    final subjects = await db.query('academic_subjects', where: 'user_id = ?', whereArgs: [userId]);
    final folders = await db.query('folders', where: 'user_id = ?', whereArgs: [userId]);
    final materials = await db.query('materials', where: 'user_id = ?', whereArgs: [userId]);
    final labels = await db.query('labels', where: 'user_id = ?', whereArgs: [userId]);
    final notes = await db.query('notes', where: 'user_id = ?', whereArgs: [userId]);
    final files = await db.query('files', where: 'user_id = ?', whereArgs: [userId]);
    final flashcards = await db.query('flashcards', where: 'user_id = ?', whereArgs: [userId]);
    final studyPacks = await db.query('study_packs', where: 'owner_id = ?', whereArgs: [userId]);
    final studyPlans = await db.query('ai_study_plans', where: 'user_id = ?', whereArgs: [userId]);
    final quizzes = await db.query('ai_quizzes', where: 'user_id = ?', whereArgs: [userId]);
    final examGoals = await db.query('exam_goals', where: 'user_id = ?', whereArgs: [userId]);
    final tasks = await db.query('academic_tasks', where: 'user_id = ?', whereArgs: [userId]);
    final timetable = await db.query('timetable_entries', where: 'user_id = ?', whereArgs: [userId]);
    final events = await db.query('academic_events', where: 'user_id = ?', whereArgs: [userId]);
    final studySessions = await db.query('study_sessions', where: 'user_id = ?', whereArgs: [userId]);
    final attendance = await db.query('attendance_records', where: 'user_id = ?', whereArgs: [userId]);

    return {
      'user_id': userId,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'version': '2.0.0',
      'workspaces': workspaces,
      'academic_years': years,
      'academic_periods': periods,
      'academic_subjects': subjects,
      'folders': folders,
      'materials': materials,
      'labels': labels,
      'notes': notes,
      'files': files,
      'flashcards': flashcards,
      'study_packs': studyPacks,
      'study_plans': studyPlans,
      'quizzes': quizzes,
      'exam_goals': examGoals,
      'academic_tasks': tasks,
      'timetable_entries': timetable,
      'academic_events': events,
      'study_sessions': studySessions,
      'attendance_records': attendance,
    };
  }

  // --- STATS & METRICS ---
  Future<Map<String, dynamic>> getVaultStats() async {
    final db = await database;
    final folderCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM folders')) ?? 0;
    final noteCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM notes')) ?? 0;
    final fileCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM files')) ?? 0;
    final cardCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM flashcards')) ?? 0;

    final streakRow = await db.query('study_stats', where: 'key = ?', whereArgs: ['streak_days']);
    final streak = streakRow.isNotEmpty ? (streakRow.first['value_int'] as int? ?? 1) : 1;

    final dailyDoneRow = await db.query('study_stats', where: 'key = ?', whereArgs: ['today_actions']);
    final dailyDone = dailyDoneRow.isNotEmpty ? (dailyDoneRow.first['value_int'] as int? ?? 0) : 0;

    return {
      'folderCount': folderCount,
      'noteCount': noteCount,
      'fileCount': fileCount,
      'cardCount': cardCount,
      'streak': streak < 1 ? 1 : streak,
      'dailyProgress': (dailyDone / 5.0).clamp(0.0, 1.0),
      'dailyActions': dailyDone,
    };
  }

  Future<void> recordStudyAction(String actionType) async {
    final db = await database;
    final nowDt = DateTime.now();
    final now = nowDt.toIso8601String();
    final todayKey =
        '${nowDt.year}-${nowDt.month.toString().padLeft(2, '0')}-${nowDt.day.toString().padLeft(2, '0')}';

    await db.rawInsert('''
      INSERT INTO study_stats (key, value_int, updated_at)
      VALUES ('today_actions', 1, ?)
      ON CONFLICT(key) DO UPDATE SET value_int = value_int + 1, updated_at = ?
    ''', [now, now]);

    await db.rawInsert('''
      INSERT INTO study_stats (key, value_int, updated_at)
      VALUES ('total_study_actions', 1, ?)
      ON CONFLICT(key) DO UPDATE SET value_int = value_int + 1, updated_at = ?
    ''', [now, now]);

    // Maintain daily study streak
    final lastDateRows = await db.query('study_stats', where: 'key = ?', whereArgs: ['last_study_date']);
    final lastDate = lastDateRows.isNotEmpty ? (lastDateRows.first['value_text'] as String?) : null;
    if (lastDate != todayKey) {
      final yesterdayDt = nowDt.subtract(const Duration(days: 1));
      final yesterdayKey =
          '${yesterdayDt.year}-${yesterdayDt.month.toString().padLeft(2, '0')}-${yesterdayDt.day.toString().padLeft(2, '0')}';
      final streakRows = await db.query('study_stats', where: 'key = ?', whereArgs: ['streak_days']);
      final currentStreak = streakRows.isNotEmpty ? (streakRows.first['value_int'] as int? ?? 0) : 0;
      final nextStreak = (lastDate == yesterdayKey) ? (currentStreak + 1) : 1;

      await db.insert(
        'study_stats',
        {'key': 'streak_days', 'value_int': nextStreak, 'updated_at': now},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await db.insert(
        'study_stats',
        {'key': 'last_study_date', 'value_int': 0, 'value_text': todayKey, 'updated_at': now},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  /// Records a completed quiz attempt with topic, total questions, and correct answers.
  /// Updates local study stats, action counters, and topic mastery.
  Future<void> recordQuizResult({
    required String topic,
    required int totalQuestions,
    required int correctAnswers,
    String? userId,
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final uid = userId ?? 'guest';
    final incorrect = (totalQuestions - correctAnswers).clamp(0, totalQuestions);

    // 1. Record general study action
    await recordStudyAction('quiz_complete');

    // 2. Insert or update topic progress in local database
    await db.rawInsert('''
      INSERT INTO topic_progress (id, user_id, topic, attempts, correct, incorrect, updated_at)
      VALUES (?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(user_id, topic) DO UPDATE SET
        attempts = attempts + ?,
        correct = correct + ?,
        incorrect = incorrect + ?,
        updated_at = ?
    ''', [
      'tp_${DateTime.now().millisecondsSinceEpoch}_${topic.hashCode}',
      uid,
      topic,
      totalQuestions,
      correctAnswers,
      incorrect,
      now,
      totalQuestions,
      correctAnswers,
      incorrect,
      now,
    ]);

    // 3. Sync to Supabase topic_progress if authenticated and online
    try {
      final supabase = Supabase.instance.client;
      final authUser = supabase.auth.currentUser;
      if (authUser != null && authUser.id == uid) {
        final rows = await db.query(
          'topic_progress',
          where: 'user_id = ? AND topic = ?',
          whereArgs: [uid, topic],
          limit: 1,
        );
        final cumulative = rows.isNotEmpty ? rows.first : null;
        await supabase.from('topic_progress').upsert({
          'user_id': uid,
          'topic': topic,
          'attempts': (cumulative?['attempts'] as num?)?.toInt() ?? totalQuestions,
          'correct': (cumulative?['correct'] as num?)?.toInt() ?? correctAnswers,
          'incorrect': (cumulative?['incorrect'] as num?)?.toInt() ?? incorrect,
          'updated_at': now,
        }, onConflict: 'user_id,topic');
      }
    } catch (e) {
      debugPrint('Remote topic_progress sync skipped/note: $e');
    }
  }

  // --- FLASHCARDS ---
  Future<List<Map<String, dynamic>>> getFlashcards({String? topic, String? userId}) async {
    final db = await database;
    final whereClauses = <String>[];
    final whereArgs = <dynamic>[];
    if (userId != null && userId.isNotEmpty) {
      whereClauses.add('user_id = ?');
      whereArgs.add(userId);
    }
    if (topic != null && topic.isNotEmpty) {
      whereClauses.add('topic = ?');
      whereArgs.add(topic);
    }
    return await db.query(
      'flashcards',
      where: whereClauses.isNotEmpty ? whereClauses.join(' AND ') : null,
      whereArgs: whereArgs.isNotEmpty ? whereArgs : null,
      orderBy: 'created_at DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getDueFlashcards({String? topic, String? userId}) async {
    final db = await database;
    final nowIso = DateTime.now().toIso8601String();
    final whereClauses = <String>[
      '(next_review_date <= ? OR (next_review_date IS NULL AND (mastery_level < 2 OR last_reviewed IS NULL)))',
    ];
    final whereArgs = <dynamic>[nowIso];
    if (userId != null && userId.isNotEmpty) {
      whereClauses.add('user_id = ?');
      whereArgs.add(userId);
    }
    if (topic != null && topic.isNotEmpty) {
      whereClauses.add('topic = ?');
      whereArgs.add(topic);
    }
    return await db.query(
      'flashcards',
      where: whereClauses.join(' AND '),
      whereArgs: whereArgs,
      orderBy: 'mastery_level ASC, created_at DESC',
    );
  }

  Future<void> saveMaterial(Map<String, dynamic> material) async {
    final db = await database;
    await db.insert('materials', material, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> saveFlashcards(List<Map<String, dynamic>> cards) async {
    final db = await database;
    final batch = db.batch();
    for (final c in cards) {
      batch.insert('flashcards', c, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> updateFlashcardMastery(String id, int masteryLevel) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'flashcards',
      {
        'mastery_level': masteryLevel,
        'last_reviewed': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateFlashcardSm2({
    required String id,
    required int masteryLevel,
    required int intervalDays,
    required int repetitions,
    required double easeFactor,
    required DateTime nextReviewDate,
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'flashcards',
      {
        'mastery_level': masteryLevel,
        'interval_days': intervalDays,
        'repetitions': repetitions,
        'ease_factor': easeFactor,
        'next_review_date': nextReviewDate.toIso8601String(),
        'last_reviewed': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // --- AI QUIZZES ---
  Future<List<Map<String, dynamic>>> getAiQuizzes({String? topic, String? userId}) async {
    final db = await database;
    final whereClauses = <String>[];
    final whereArgs = <dynamic>[];
    if (userId != null && userId.isNotEmpty) {
      whereClauses.add('user_id = ?');
      whereArgs.add(userId);
    }
    if (topic != null && topic.isNotEmpty) {
      whereClauses.add('(title = ? OR title LIKE ?)');
      whereArgs.addAll([topic, '%$topic%']);
    }
    return await db.query(
      'ai_quizzes',
      where: whereClauses.isNotEmpty ? whereClauses.join(' AND ') : null,
      whereArgs: whereArgs.isNotEmpty ? whereArgs : null,
      orderBy: 'created_at DESC',
    );
  }

  Future<void> saveAiQuiz({
    required String id,
    required String userId,
    required String title,
    required String questionsJson,
    String? workspaceId,
    String? subjectId,
    String? materialId,
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.insert(
      'ai_quizzes',
      {
        'id': id,
        'user_id': userId,
        'workspace_id': workspaceId,
        'subject_id': subjectId,
        'material_id': materialId,
        'title': title,
        'questions_data': questionsJson,
        'created_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- SCRATCHPAD ---
  Future<String> getScratchpadContent() async {
    final db = await database;
    final rows = await db.query('scratchpad', where: 'id = ?', whereArgs: ['main_scratchpad']);
    if (rows.isNotEmpty) {
      return rows.first['content'] as String? ?? '';
    }
    return '';
  }

  Future<void> saveScratchpadContent(String content) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.insert('scratchpad', {
      'id': 'main_scratchpad',
      'title': 'Quick Scratchpad',
      'content': content,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // --- EXAM GOALS ---
  Future<List<Map<String, dynamic>>> getExamGoals({String? userId}) async {
    final db = await database;
    if (userId != null && userId.isNotEmpty) {
      return await db.query(
        'exam_goals',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'target_date ASC',
      );
    }
    return await db.query('exam_goals', orderBy: 'target_date ASC');
  }

  Future<void> saveExamGoal({
    required String id,
    required String title,
    required String subject,
    required String targetDate,
    int syllabusPercent = 0,
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.insert('exam_goals', {
      'id': id,
      'title': title,
      'subject': subject,
      'target_date': targetDate,
      'syllabus_percent': syllabusPercent,
      'created_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteExamGoal(String id) async {
    final db = await database;
    await db.delete('exam_goals', where: 'id = ?', whereArgs: [id]);
  }

  /// Updates v8 student academic preferences (education level, daily goal, JSON settings).
  Future<void> updateAcademicPreferences({
    required String structureId,
    String? educationLevel,
    int? dailyStudyGoalMinutes,
    String? studyPreferencesJson,
  }) async {
    final db = await database;
    final updates = <String, dynamic>{};
    if (educationLevel != null) updates['education_level'] = educationLevel.trim();
    if (dailyStudyGoalMinutes != null) {
      updates['daily_study_goal_minutes'] = dailyStudyGoalMinutes;
    }
    if (studyPreferencesJson != null) {
      updates['study_preferences_json'] = studyPreferencesJson;
    }
    if (updates.isNotEmpty) {
      await db.update(
        'academic_structures',
        updates,
        where: 'id = ?',
        whereArgs: [structureId],
      );
    }
  }

  /// Updates v8 planner metadata (teacher, room, color, target attendance, credits) on a subject.
  Future<void> updateSubjectMetadata({
    required String subjectId,
    String? teacherName,
    String? room,
    String? colorHex,
    int? targetAttendancePercent,
    int? credits,
  }) async {
    final db = await database;
    final nowIso = DateTime.now().toIso8601String();
    final updates = <String, dynamic>{'updated_at': nowIso};
    if (teacherName != null) {
      updates['teacher_name'] = teacherName.trim().isEmpty ? null : teacherName.trim();
    }
    if (room != null) {
      updates['room'] = room.trim().isEmpty ? null : room.trim();
    }
    if (colorHex != null) {
      updates['color_hex'] = colorHex.trim().isEmpty ? null : colorHex.trim();
    }
    if (targetAttendancePercent != null) {
      updates['target_attendance_percent'] = targetAttendancePercent;
    }
    if (credits != null) {
      updates['credits'] = credits;
    }
    await db.update(
      'academic_subjects',
      updates,
      where: 'id = ?',
      whereArgs: [subjectId],
    );
  }

  // --- CLEAR ALL DATA ---
  Future<void> clearAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('folders');
      await txn.delete('notes');
      await txn.delete('files');
      await txn.delete('flashcards');
      await txn.delete('study_stats');
      await txn.delete('scratchpad');
      await txn.delete('exam_goals');
      await txn.delete('outbox_operations');
      await txn.delete('material_labels');
      await txn.delete('materials');
      await txn.delete('labels');
      await txn.delete('academic_subjects');
      await txn.delete('academic_periods');
      await txn.delete('academic_years');
      await txn.delete('academic_structures');
      await txn.delete('workspaces');
      await txn.delete('personal_topics');
      await txn.delete('sync_metadata');
      await txn.delete('student_profiles');
      await txn.delete('shares');
      await txn.delete('study_groups');
      await txn.delete('group_members');
      await txn.delete('group_resources');
      await txn.delete('study_packs');
      await txn.delete('study_pack_items');
      await txn.delete('share_notifications');
      await txn.delete('document_chunks');
      await txn.delete('ai_conversations');
      await txn.delete('ai_messages');
      await txn.delete('ai_study_plans');
      await txn.delete('ai_quizzes');
      await txn.delete('classrooms');
      await txn.delete('classroom_topics');
      await txn.delete('classroom_items');
      await txn.delete('classroom_submissions');
      await txn.delete('classroom_announcements');
      await txn.delete('classroom_members');
      await txn.delete('academic_tasks');
      await txn.delete('timetable_entries');
      await txn.delete('academic_events');
      await txn.delete('study_sessions');
      await txn.delete('attendance_records');
      await txn.delete('in_app_reminders');
      await txn.delete('topic_progress');
    });
  }

  // ==========================================
  // GOOGLE CLASSROOM OPERATIONS
  // ==========================================

  Future<List<Map<String, dynamic>>> getClassrooms({String? userId}) async {
    final db = await database;
    if (userId != null && userId.isNotEmpty) {
      // Find classes created by user OR where user is a member
      return await db.rawQuery('''
        SELECT DISTINCT c.* FROM classrooms c
        LEFT JOIN classroom_members m ON c.id = m.classroom_id
        WHERE c.creator_id = ? OR m.user_id = ?
        ORDER BY c.created_at DESC
      ''', [userId, userId]);
    }
    return await db.query('classrooms', orderBy: 'created_at DESC');
  }

  Future<Map<String, dynamic>?> getClassroomById(String id) async {
    final db = await database;
    final res = await db.query('classrooms', where: 'id = ?', whereArgs: [id], limit: 1);
    return res.isNotEmpty ? res.first : null;
  }

  Future<Map<String, dynamic>?> getClassroomByCode(String code) async {
    final db = await database;
    final res = await db.query(
      'classrooms',
      where: 'UPPER(code) = ?',
      whereArgs: [code.trim().toUpperCase()],
      limit: 1,
    );
    return res.isNotEmpty ? res.first : null;
  }

  Future<Map<String, dynamic>?> getClassroomByExternalId(
    String externalId, {
    String source = 'google_classroom',
  }) async {
    final db = await database;
    final res = await db.query(
      'classrooms',
      where: 'source = ? AND external_id = ?',
      whereArgs: [source, externalId],
      limit: 1,
    );
    return res.isNotEmpty ? res.first : null;
  }

  Future<void> insertClassroom(Map<String, dynamic> data) async {
    final db = await database;
    await db.insert('classrooms', data, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateClassroom(String id, Map<String, dynamic> data) async {
    final db = await database;
    await db.update('classrooms', data, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteClassroom(String id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('classrooms', where: 'id = ?', whereArgs: [id]);
      await txn.delete('classroom_topics', where: 'classroom_id = ?', whereArgs: [id]);
      await txn.delete('classroom_items', where: 'classroom_id = ?', whereArgs: [id]);
      await txn.delete('classroom_submissions', where: 'classroom_id = ?', whereArgs: [id]);
      await txn.delete('classroom_announcements', where: 'classroom_id = ?', whereArgs: [id]);
      await txn.delete('classroom_members', where: 'classroom_id = ?', whereArgs: [id]);
    });
  }

  Future<List<Map<String, dynamic>>> getClassroomMembers(String classroomId) async {
    final db = await database;
    return await db.query(
      'classroom_members',
      where: 'classroom_id = ?',
      whereArgs: [classroomId],
      orderBy: 'role ASC, name ASC',
    );
  }

  Future<void> insertClassroomMember(Map<String, dynamic> data) async {
    final db = await database;
    await db.insert('classroom_members', data, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> getClassroomTopics(String classroomId) async {
    final db = await database;
    return await db.query(
      'classroom_topics',
      where: 'classroom_id = ?',
      whereArgs: [classroomId],
      orderBy: 'order_index ASC',
    );
  }

  Future<void> insertClassroomTopic(Map<String, dynamic> data) async {
    final db = await database;
    await db.insert('classroom_topics', data, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> getClassroomItems(
    String classroomId, {
    String? topicId,
    String? type,
  }) async {
    final db = await database;
    String where = 'classroom_id = ?';
    List<dynamic> whereArgs = [classroomId];

    if (topicId != null) {
      where += ' AND topic_id = ?';
      whereArgs.add(topicId);
    }
    if (type != null) {
      where += ' AND type = ?';
      whereArgs.add(type);
    }

    return await db.query(
      'classroom_items',
      where: where,
      whereArgs: whereArgs,
      orderBy: 'created_at DESC',
    );
  }

  Future<Map<String, dynamic>?> getClassroomItemById(String id) async {
    final db = await database;
    final res = await db.query('classroom_items', where: 'id = ?', whereArgs: [id], limit: 1);
    return res.isNotEmpty ? res.first : null;
  }

  Future<void> insertClassroomItem(Map<String, dynamic> data) async {
    final db = await database;
    await db.insert('classroom_items', data, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateClassroomItem(String id, Map<String, dynamic> data) async {
    final db = await database;
    await db.update('classroom_items', data, where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, dynamic>>> getClassroomSubmissions(
    String classroomId, {
    String? itemId,
    String? studentId,
  }) async {
    final db = await database;
    String where = 'classroom_id = ?';
    List<dynamic> whereArgs = [classroomId];

    if (itemId != null) {
      where += ' AND item_id = ?';
      whereArgs.add(itemId);
    }
    if (studentId != null) {
      where += ' AND student_id = ?';
      whereArgs.add(studentId);
    }

    return await db.query(
      'classroom_submissions',
      where: where,
      whereArgs: whereArgs,
      orderBy: 'submitted_at DESC',
    );
  }

  Future<Map<String, dynamic>?> getSubmissionById(String id) async {
    final db = await database;
    final res = await db.query('classroom_submissions', where: 'id = ?', whereArgs: [id], limit: 1);
    return res.isNotEmpty ? res.first : null;
  }

  Future<void> insertOrUpdateSubmission(Map<String, dynamic> data) async {
    final db = await database;
    await db.insert('classroom_submissions', data, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> getClassroomAnnouncements(String classroomId) async {
    final db = await database;
    return await db.query(
      'classroom_announcements',
      where: 'classroom_id = ?',
      whereArgs: [classroomId],
      orderBy: 'is_pinned DESC, created_at DESC',
    );
  }

  Future<void> insertClassroomAnnouncement(Map<String, dynamic> data) async {
    final db = await database;
    await db.insert('classroom_announcements', data, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
