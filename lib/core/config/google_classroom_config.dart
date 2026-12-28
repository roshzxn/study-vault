import 'package:shared_preferences/shared_preferences.dart';

/// Configuration and OAuth scopes for the Google Classroom & Drive integration.
///
/// Notice:
/// - No client secret is ever embedded in public builds.
/// - On Android (`google_sign_in` 7.x Credential Manager), only the public
///   **Web Application Client ID** (`serverClientId`) is required in code;
///   your Android package name (`com.mif.studyvault`) + SHA-1 fingerprint are
///   registered in Google Cloud Console.
/// - Override via `--dart-define=GOOGLE_CLASSROOM_WEB_CLIENT_ID=...` or set it
///   directly inside the Google Classroom connection sheet (saved locally).
class GoogleClassroomConfig {
  static const String envWebClientId = String.fromEnvironment(
    'GOOGLE_CLASSROOM_WEB_CLIENT_ID',
    defaultValue: '',
  );
  static const String envIosClientId = String.fromEnvironment(
    'GOOGLE_CLASSROOM_IOS_CLIENT_ID',
    defaultValue: '',
  );
  static const String envDesktopClientId = String.fromEnvironment(
    'GOOGLE_CLASSROOM_DESKTOP_CLIENT_ID',
    defaultValue: '',
  );

  /// Feature flag gating the restricted `drive.readonly` OAuth scope.
  ///
  /// Defaults to `false` so public builds only request the 6 **Sensitive**
  /// Google Classroom `.readonly` scopes (free Google OAuth verification,
  /// no CASA security assessment). Pass
  /// `--dart-define=ENABLE_GOOGLE_DRIVE_DOWNLOAD=true` in private/testing builds
  /// to unlock direct offline Google Drive PDF downloads.
  static const bool enableDriveDownload = bool.fromEnvironment(
    'ENABLE_GOOGLE_DRIVE_DOWNLOAD',
    defaultValue: false,
  );

  static const String _prefWebClientIdKey = 'gc_web_client_id';
  static const String _prefDesktopClientIdKey = 'gc_desktop_client_id';
  static const String _prefIncludeArchivedKey = 'gc_include_archived';
  static const String _prefAutoCreateSubjectsKey = 'gc_auto_create_subjects';

  /// Core read-only scopes requested when connecting Google Classroom.
  /// Intentionally excludes `drive.readonly` so basic Classroom sync works
  /// without requiring the restricted Google Drive scope up front.
  static const List<String> classroomReadScopes = [
    'https://www.googleapis.com/auth/classroom.courses.readonly',
    'https://www.googleapis.com/auth/classroom.topics.readonly',
    'https://www.googleapis.com/auth/classroom.coursework.me.readonly',
    'https://www.googleapis.com/auth/classroom.courseworkmaterials.readonly',
    'https://www.googleapis.com/auth/classroom.announcements.readonly',
    'https://www.googleapis.com/auth/classroom.student-submissions.me.readonly',
  ];

  /// Optional incremental scope requested only when a user chooses to download
  /// a Google Drive attachment offline into Study Vault for PDF viewing and AI indexing.
  static const List<String> driveReadScopes = [
    'https://www.googleapis.com/auth/drive.readonly',
  ];

  /// Full Google Classroom API v1 base URL.
  static const String classroomApiBase = 'https://classroom.googleapis.com/v1';

  /// Google Drive API v3 base URL.
  static const String driveApiBase = 'https://www.googleapis.com/drive/v3';

  /// Resolves the effective Web Application Client ID (`serverClientId` on Android).
  static Future<String> getWebClientId() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefWebClientIdKey)?.trim() ?? '';
    if (saved.isNotEmpty) return saved;
    return envWebClientId.trim();
  }

  static Future<void> saveWebClientId(String clientId) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = clientId.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(_prefWebClientIdKey);
    } else {
      await prefs.setString(_prefWebClientIdKey, trimmed);
    }
  }

  /// Resolves the effective Desktop OAuth Client ID (Linux/macOS/Windows loopback).
  static Future<String> getDesktopClientId() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefDesktopClientIdKey)?.trim() ?? '';
    if (saved.isNotEmpty) return saved;
    return envDesktopClientId.trim();
  }

  static Future<void> saveDesktopClientId(String clientId) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = clientId.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(_prefDesktopClientIdKey);
    } else {
      await prefs.setString(_prefDesktopClientIdKey, trimmed);
    }
  }

  static Future<bool> getIncludeArchived() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefIncludeArchivedKey) ?? false;
  }

  static Future<void> setIncludeArchived(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefIncludeArchivedKey, value);
  }

  static Future<bool> getAutoCreateSubjects() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefAutoCreateSubjectsKey) ?? true;
  }

  static Future<void> setAutoCreateSubjects(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefAutoCreateSubjectsKey, value);
  }
}
