import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import '../../domain/entities/achievement.dart';

class GamificationState {
  final int currentStreak;
  final int longestStreak;
  final int todayActions;
  final int totalActions;
  final int totalStudyMinutes;
  final List<Achievement> achievements;

  const GamificationState({
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.todayActions = 0,
    this.totalActions = 0,
    this.totalStudyMinutes = 0,
    this.achievements = const [],
  });

  GamificationState copyWith({
    int? currentStreak,
    int? longestStreak,
    int? todayActions,
    int? totalActions,
    int? totalStudyMinutes,
    List<Achievement>? achievements,
  }) {
    return GamificationState(
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      todayActions: todayActions ?? this.todayActions,
      totalActions: totalActions ?? this.totalActions,
      totalStudyMinutes: totalStudyMinutes ?? this.totalStudyMinutes,
      achievements: achievements ?? this.achievements,
    );
  }
}

class GamificationNotifier extends StateNotifier<GamificationState> {
  final LocalDbService _db;

  GamificationNotifier({LocalDbService? db})
      : _db = db ?? LocalDbService.instance,
        super(
          GamificationState(
            achievements: _buildAchievements(
              notesCount: 0,
              filesCount: 0,
              aiChatsCount: 0,
              streakDays: 0,
              completedSessions: 0,
            ),
          ),
        );

  static List<Achievement> _buildAchievements({
    required int notesCount,
    required int filesCount,
    required int aiChatsCount,
    required int streakDays,
    required int completedSessions,
  }) {
    return [
      Achievement(
        id: 'first_note',
        title: 'First Note',
        description: 'Created your first note',
        icon: Icons.edit_note,
        isUnlocked: notesCount > 0,
      ),
      Achievement(
        id: 'first_upload',
        title: 'Vault Starter',
        description: 'Uploaded your first study resource',
        icon: Icons.upload_file,
        isUnlocked: filesCount > 0,
      ),
      Achievement(
        id: 'ai_explorer',
        title: 'AI Explorer',
        description: 'Started your first AI study session',
        icon: Icons.auto_awesome,
        isUnlocked: aiChatsCount > 0,
      ),
      Achievement(
        id: 'focus_starter',
        title: 'Deep Focus',
        description: 'Completed a timed study session',
        icon: Icons.timer_outlined,
        isUnlocked: completedSessions > 0,
      ),
      Achievement(
        id: 'streak_7',
        title: 'Dedicated',
        description: '7-day study streak',
        icon: Icons.local_fire_department,
        isUnlocked: streakDays >= 7,
      ),
    ];
  }

  Future<void> refreshFromDb({String? userId}) async {
    try {
      final db = await _db.database;
      final stats = await _db.getVaultStats();
      final streak = (stats['streak'] as num?)?.toInt() ?? 0;
      final todayActions = (stats['dailyActions'] as num?)?.toInt() ?? 0;
      final totalRows = await db.query('study_stats', where: 'key = ?', whereArgs: ['total_study_actions']);
      final totalActions = totalRows.isNotEmpty
          ? (totalRows.first['value_int'] as num?)?.toInt() ?? todayActions
          : todayActions;

      final notesRows = await db.rawQuery(
        'SELECT COUNT(*) AS cnt FROM materials WHERE material_type = ? AND deleted_at IS NULL',
        ['note'],
      );
      final filesRows = await db.rawQuery(
        'SELECT COUNT(*) AS cnt FROM materials WHERE material_type != ? AND deleted_at IS NULL',
        ['note'],
      );
      final aiRows = await db.rawQuery('SELECT COUNT(*) AS cnt FROM ai_conversations');
      final sessionRows = await db.rawQuery(
        'SELECT COALESCE(SUM(actual_minutes), 0) AS mins, COUNT(*) AS cnt FROM study_sessions WHERE is_completed = 1',
      );

      final notesCount = (notesRows.first['cnt'] as num?)?.toInt() ?? 0;
      final filesCount = (filesRows.first['cnt'] as num?)?.toInt() ?? 0;
      final aiChatsCount = (aiRows.first['cnt'] as num?)?.toInt() ?? 0;
      final completedSessions = (sessionRows.first['cnt'] as num?)?.toInt() ?? 0;
      final totalMinutes = (sessionRows.first['mins'] as num?)?.toInt() ?? 0;

      final longest = streak > state.longestStreak ? streak : state.longestStreak;

      if (!mounted) return;
      state = state.copyWith(
        currentStreak: streak,
        longestStreak: longest,
        todayActions: todayActions,
        totalActions: totalActions,
        totalStudyMinutes: totalMinutes,
        achievements: _buildAchievements(
          notesCount: notesCount,
          filesCount: filesCount,
          aiChatsCount: aiChatsCount,
          streakDays: streak,
          completedSessions: completedSessions,
        ),
      );
    } catch (_) {
      // Safe no-op in tests where local DB is not initialized yet.
    }
  }

  Future<void> recordStudyAction(String actionType) async {
    try {
      await _db.recordStudyAction(actionType);
      await refreshFromDb();
    } catch (_) {
      incrementStreak();
    }
  }

  void incrementStreak() {
    final next = state.currentStreak + 1;
    state = state.copyWith(
      currentStreak: next,
      longestStreak: next > state.longestStreak ? next : state.longestStreak,
    );
  }

  void unlockAchievement(String id) {
    final updated = state.achievements.map((a) {
      if (a.id == id) {
        return Achievement(
          id: a.id,
          title: a.title,
          description: a.description,
          icon: a.icon,
          isUnlocked: true,
          unlockedAt: DateTime.now(),
        );
      }
      return a;
    }).toList();
    state = state.copyWith(achievements: updated);
  }
}

final gamificationProvider =
    StateNotifierProvider<GamificationNotifier, GamificationState>((ref) {
  final notifier = GamificationNotifier();
  notifier.refreshFromDb();
  return notifier;
});
