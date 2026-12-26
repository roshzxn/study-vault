import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/features/onboarding/domain/models/onboarding_models.dart';
import 'package:study_vault/features/onboarding/domain/models/onboarding_state.dart';
import 'package:uuid/uuid.dart';

/// Repository managing onboarding persistence, resume state, and workspace creation.
class OnboardingRepository {
  final LocalDbService _localDb;
  static const String _keyStatus = 'onboarding_status';
  static const String _keyDraft = 'onboarding_draft_data';
  static const String _keyLegacyCompleted = 'onboarding_completed';

  OnboardingRepository({LocalDbService? localDb})
      : _localDb = localDb ?? LocalDbService.instance;

  /// Loads the persisted onboarding state from disk.
  Future<OnboardingState> loadOnboardingState() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Check explicit status or legacy boolean fallback
      final rawStatus = prefs.getString(_keyStatus);
      final legacyCompleted = prefs.getBool(_keyLegacyCompleted) ?? false;

      OnboardingStatus status;
      if (rawStatus != null) {
        status = OnboardingStatus.fromString(rawStatus);
      } else if (legacyCompleted) {
        status = OnboardingStatus.completed;
      } else {
        status = OnboardingStatus.notStarted;
      }

      // If in progress, restore draft state
      if (status == OnboardingStatus.inProgress) {
        final draftJsonStr = prefs.getString(_keyDraft);
        if (draftJsonStr != null && draftJsonStr.isNotEmpty) {
          try {
            final Map<String, dynamic> draftMap = jsonDecode(draftJsonStr);
            final restored = OnboardingState.fromJson(draftMap).copyWith(
              status: OnboardingStatus.inProgress,
              isLoaded: true,
            );
            return restored;
          } catch (e) {
            debugPrint('Failed to parse onboarding draft: $e');
          }
        }
      }

      return OnboardingState(
        status: status,
        isLoaded: true,
      );
    } catch (e) {
      debugPrint('Error reading onboarding status from preferences: $e');
      return const OnboardingState(
        status: OnboardingStatus.notStarted,
        isLoaded: true,
      );
    }
  }

  /// Saves the current in-progress onboarding state to support resuming.
  Future<void> saveDraft(OnboardingState state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyStatus, OnboardingStatus.inProgress.toSerializedString());
      await prefs.setString(_keyDraft, jsonEncode(state.toJson()));
    } catch (e) {
      debugPrint('Error saving onboarding draft: $e');
    }
  }

  /// Clears any cached draft upon restart or reset.
  Future<void> clearDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyDraft);
      await prefs.setString(_keyStatus, OnboardingStatus.notStarted.toSerializedString());
      await prefs.setBool(_keyLegacyCompleted, false);
    } catch (e) {
      debugPrint('Error clearing onboarding draft: $e');
    }
  }

  /// Completes onboarding, marks state as completed, and provisions academic workspaces.
  Future<void> completeOnboarding({
    required String userId,
    required OnboardingState state,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyStatus, OnboardingStatus.completed.toSerializedString());
    await prefs.setBool(_keyLegacyCompleted, true);
    await prefs.remove(_keyDraft);

    try {
      final db = await _localDb.database;
      final now = DateTime.now().toIso8601String();
      final prefsJson = jsonEncode({
        'preferred_focus_minutes': state.preferredFocusMinutes,
        'preferred_study_window': state.preferredStudyWindow,
        'track_attendance': state.trackAttendance,
      });

      // 1. Ensure user has an active workspace
      final existingWorkspaces = await db.query(
        'workspaces',
        where: 'user_id = ? AND deleted_at IS NULL',
        whereArgs: [userId],
        orderBy: 'created_at ASC',
      );

      final String workspaceId;
      if (existingWorkspaces.isNotEmpty) {
        workspaceId = existingWorkspaces.first['id'] as String;
      } else {
        workspaceId = const Uuid().v4();
        final primaryPurpose = state.selectedPurposes.isNotEmpty
            ? state.selectedPurposes.first.id
            : 'college';
        await db.insert('workspaces', {
          'id': workspaceId,
          'user_id': userId,
          'name': 'My Study Vault',
          'purpose': primaryPurpose,
          'created_at': now,
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }

      Future<void> upsertTrack({
        required String purposeId,
        String? institutionName,
        String? degree,
        String? branch,
        String? academicYear,
        String? semesterOrClass,
        String? stream,
        required List<String> itemNames,
      }) async {
        final existingRows = await db.query(
          'academic_structures',
          where: 'workspace_id = ? AND purpose = ?',
          whereArgs: [workspaceId, purposeId],
        );
        final String structureId;
        final fields = <String, dynamic>{
          'institution_name': institutionName,
          'degree': degree,
          'branch': branch,
          'academic_year': academicYear,
          'semester_or_class': semesterOrClass,
          'stream': stream,
          'education_level': purposeId,
          'daily_study_goal_minutes': state.dailyStudyGoalMinutes,
          'study_preferences_json': prefsJson,
        };
        if (existingRows.isNotEmpty) {
          structureId = existingRows.first['id'] as String;
          await db.update(
            'academic_structures',
            fields,
            where: 'id = ?',
            whereArgs: [structureId],
          );
        } else {
          structureId = const Uuid().v4();
          await db.insert('academic_structures', {
            'id': structureId,
            'workspace_id': workspaceId,
            'user_id': userId,
            'purpose': purposeId,
            ...fields,
            'created_at': now,
          });
        }

        for (int i = 0; i < itemNames.length; i++) {
          final itemName = itemNames[i].trim();
          if (itemName.isEmpty) continue;

          final existingSubject = await db.query(
            'academic_subjects',
            where: 'academic_structure_id = ? AND LOWER(name) = ?',
            whereArgs: [structureId, itemName.toLowerCase()],
          );
          if (existingSubject.isEmpty) {
            await db.insert('academic_subjects', {
              'id': const Uuid().v4(),
              'academic_structure_id': structureId,
              'user_id': userId,
              'name': itemName,
              'order_index': i,
              'created_at': now,
            });
          }

          final existingFolder = await db.query(
            'folders',
            where: 'user_id = ? AND LOWER(name) = ?',
            whereArgs: [userId, itemName.toLowerCase()],
          );
          if (existingFolder.isEmpty) {
            await db.insert('folders', {
              'id': const Uuid().v4(),
              'user_id': userId,
              'name': itemName,
              'parent_id': null,
              'created_at': now,
              'updated_at': now,
              'sync_status': 'synced',
            });
          }
        }
      }

      if (state.isCollegeSelected && state.collegeData != null) {
        final c = state.collegeData!;
        await upsertTrack(
          purposeId: 'college',
          institutionName: c.institutionName,
          degree: c.degree,
          branch: c.branch,
          academicYear: c.academicYear,
          semesterOrClass: c.semester,
          itemNames: c.subjects,
        );
      }

      if (state.isUniversitySelected && state.universityData != null) {
        final u = state.universityData!;
        await upsertTrack(
          purposeId: 'university',
          institutionName: u.institutionName,
          degree: u.degree,
          branch: u.branch,
          academicYear: u.academicYear,
          semesterOrClass: u.semester,
          itemNames: u.subjects,
        );
      }

      if (state.isSchoolSelected && state.schoolData != null) {
        final s = state.schoolData!;
        await upsertTrack(
          purposeId: 'school',
          institutionName: s.schoolName,
          academicYear: s.academicYear,
          semesterOrClass: s.grade,
          stream: s.stream,
          itemNames: s.subjects,
        );
      }

      if (state.isPersonalLearningSelected && state.personalLearningData != null) {
        await upsertTrack(
          purposeId: 'personal_learning',
          itemNames: state.personalLearningData!.topics,
        );
      }

      if (state.isOtherSelected && state.otherData != null) {
        await upsertTrack(
          purposeId: 'other',
          itemNames: state.otherData!.topics,
        );
      }
    } catch (e) {
      debugPrint('LocalDb error during onboarding complete: $e');
      // Do not rethrow raw exception; onboarding completion status is already marked in prefs.
    }
  }
}
