import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault/core/config/google_classroom_config.dart';

class GoogleClassroomAuthException implements Exception {
  final String message;
  final String? code;

  const GoogleClassroomAuthException(this.message, {this.code});

  @override
  String toString() => message;
}

/// Manages a standalone Google Classroom OAuth identity, intentionally decoupled
/// from Study Vault's primary Supabase Auth session so students can connect a
/// separate college Workspace Google account (or use Google Classroom as a guest).
class GoogleClassroomAuthService {
  GoogleClassroomAuthService({
    FlutterSecureStorage? secureStorage,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _secureStorage;

  static const String _prefConnectedEmailKey = 'gc_connected_email';
  static const String _prefConnectedNameKey = 'gc_connected_name';
  static const String _prefLastSyncedKey = 'gc_last_synced_at';
  static const String _prefHasDriveScopeKey = 'gc_has_drive_scope';
  static const String _secDesktopRefreshTokenKey = 'gc_desktop_refresh_token';
  static const String _secDesktopAccessTokenKey = 'gc_desktop_access_token';

  static bool _googleSignInInitialized = false;
  static String? _initializedServerClientId;

  GoogleSignInAccount? _currentAccount;

  bool get _isNativeGoogleSignInSupported =>
      kIsWeb || Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  Future<bool> isConnected() async {
    final email = await getConnectedEmail();
    return email != null && email.isNotEmpty;
  }

  Future<String?> getConnectedEmail() async {
    if (_currentAccount != null) return _currentAccount!.email;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefConnectedEmailKey);
  }

  Future<String?> getConnectedDisplayName() async {
    if (_currentAccount?.displayName != null &&
        _currentAccount!.displayName!.trim().isNotEmpty) {
      return _currentAccount!.displayName!.trim();
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefConnectedNameKey);
  }

  Future<DateTime?> getLastSyncedAt() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefLastSyncedKey);
    return raw != null ? DateTime.tryParse(raw) : null;
  }

  Future<void> setLastSyncedAt(DateTime dt) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefLastSyncedKey, dt.toIso8601String());
  }

  Future<bool> hasDriveAccess() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefHasDriveScopeKey) ?? false;
  }

  /// Ensures `GoogleSignIn.instance.initialize(...)` is called exactly once on native platforms.
  Future<void> _ensureInitialized() async {
    if (!_isNativeGoogleSignInSupported) {
      throw const GoogleClassroomAuthException(
        'Direct Google Classroom sign-in is currently available on Android and iOS. '
        'Connect on your Android phone first, and synced subjects, tasks, and materials will be saved in your vault.',
        code: 'unsupported_platform',
      );
    }

    final webClientId = await GoogleClassroomConfig.getWebClientId();
    if (Platform.isAndroid && webClientId.isEmpty) {
      throw const GoogleClassroomAuthException(
        'Google Web Client ID is not configured yet. Tap "Setup Guide & Client ID" and paste your Web Application Client ID from Google Cloud Console.',
        code: 'missing_web_client_id',
      );
    }

    if (!_googleSignInInitialized) {
      await GoogleSignIn.instance.initialize(
        clientId: Platform.isIOS && GoogleClassroomConfig.envIosClientId.isNotEmpty
            ? GoogleClassroomConfig.envIosClientId
            : null,
        serverClientId: webClientId.isNotEmpty ? webClientId : null,
      );
      _googleSignInInitialized = true;
      _initializedServerClientId = webClientId;
    } else if (Platform.isAndroid &&
        webClientId.isNotEmpty &&
        _initializedServerClientId != null &&
        _initializedServerClientId != webClientId) {
      throw const GoogleClassroomAuthException(
        'Web Client ID was updated. Please close and reopen Study Vault to apply the new Google OAuth client.',
        code: 'restart_required',
      );
    }
  }

  /// Interactive sign-in + Classroom read-only scope authorization.
  Future<String> connect() async {
    await _ensureInitialized();

    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw const GoogleClassroomAuthException(
        'Interactive Google Sign-In is not supported on this platform.',
        code: 'unsupported_platform',
      );
    }

    try {
      // Authenticate picks the user's Google/Workspace account (separate from Supabase).
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: GoogleClassroomConfig.classroomReadScopes,
      );
      _currentAccount = account;

      // Request read-only Classroom OAuth scopes via authorizationClient (v7 API).
      GoogleSignInClientAuthorization? authz = await account.authorizationClient
          .authorizationForScopes(GoogleClassroomConfig.classroomReadScopes);
      authz ??= await account.authorizationClient
          .authorizeScopes(GoogleClassroomConfig.classroomReadScopes);

      if (authz.accessToken.isEmpty) {
        throw const GoogleClassroomAuthException(
          'Google did not return a Classroom access token. Please try connecting again.',
          code: 'empty_token',
        );
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefConnectedEmailKey, account.email);
      if (account.displayName != null && account.displayName!.trim().isNotEmpty) {
        await prefs.setString(_prefConnectedNameKey, account.displayName!.trim());
      }

      // Check silently whether Drive read access was already granted earlier
      // (skipped in public builds where drive.readonly is disabled).
      if (GoogleClassroomConfig.enableDriveDownload) {
        try {
          final driveAuth = await account.authorizationClient
              .authorizationForScopes(GoogleClassroomConfig.driveReadScopes);
          await prefs.setBool(_prefHasDriveScopeKey, driveAuth != null);
        } catch (_) {}
      } else {
        await prefs.setBool(_prefHasDriveScopeKey, false);
      }

      return account.email;
    } on GoogleSignInException catch (e) {
      throw _mapGoogleSignInException(e);
    }
  }

  /// Restores the Google account handle if possible without interrupting the user.
  Future<GoogleSignInAccount?> _restoreAccount() async {
    if (_currentAccount != null) return _currentAccount;
    if (!_isNativeGoogleSignInSupported) return null;
    try {
      await _ensureInitialized();
      final lightweight = await GoogleSignIn.instance.attemptLightweightAuthentication();
      if (lightweight != null) {
        _currentAccount = lightweight;
      }
      return _currentAccount;
    } catch (e) {
      debugPrint('[GoogleClassroomAuth] Lightweight restore skipped: $e');
      return null;
    }
  }

  /// Returns a valid OAuth access token for Google Classroom API v1 calls.
  Future<String> getClassroomAccessToken({bool promptIfNeeded = false}) async {
    final account = await _restoreAccount();
    if (account == null) {
      if (!promptIfNeeded) {
        throw const GoogleClassroomAuthException(
          'Google Classroom session expired. Please reconnect your Google account.',
          code: 'not_connected',
        );
      }
      await connect();
      return getClassroomAccessToken(promptIfNeeded: false);
    }

    try {
      GoogleSignInClientAuthorization? authz = await account.authorizationClient
          .authorizationForScopes(GoogleClassroomConfig.classroomReadScopes);
      if (authz == null && promptIfNeeded) {
        authz = await account.authorizationClient
            .authorizeScopes(GoogleClassroomConfig.classroomReadScopes);
      }
      if (authz == null || authz.accessToken.isEmpty) {
        throw const GoogleClassroomAuthException(
          'Google Classroom permission is required. Please tap Connect / Sync to authorize access.',
          code: 'scope_required',
        );
      }
      return authz.accessToken;
    } on GoogleSignInException catch (e) {
      throw _mapGoogleSignInException(e);
    }
  }

  /// Requests optional incremental `drive.readonly` permission only when the user
  /// downloads a Google Drive attachment offline into Study Vault.
  Future<String> getDriveAccessToken({bool promptIfNeeded = true}) async {
    if (!GoogleClassroomConfig.enableDriveDownload) {
      throw const GoogleClassroomAuthException(
        'Direct Google Drive downloads are disabled in this public build. '
        'Tap Open externally to view the file in Google Drive.',
        code: 'drive_download_disabled',
      );
    }

    final account = await _restoreAccount();
    if (account == null) {
      if (!promptIfNeeded) {
        throw const GoogleClassroomAuthException(
          'Connect Google Classroom first before downloading Drive attachments.',
          code: 'not_connected',
        );
      }
      await connect();
      return getDriveAccessToken(promptIfNeeded: true);
    }

    final combinedScopes = [
      ...GoogleClassroomConfig.classroomReadScopes,
      ...GoogleClassroomConfig.driveReadScopes,
    ];

    try {
      GoogleSignInClientAuthorization? authz =
          await account.authorizationClient.authorizationForScopes(
        GoogleClassroomConfig.driveReadScopes,
      );
      if (authz == null && promptIfNeeded) {
        authz = await account.authorizationClient.authorizeScopes(combinedScopes);
      }
      if (authz == null || authz.accessToken.isEmpty) {
        throw const GoogleClassroomAuthException(
          'Google Drive read permission is needed to download attachments offline.',
          code: 'drive_scope_required',
        );
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefHasDriveScopeKey, true);
      return authz.accessToken;
    } on GoogleSignInException catch (e) {
      throw _mapGoogleSignInException(e);
    }
  }

  /// Clears a stale cached OAuth token (called after HTTP 401 before retrying once).
  Future<void> clearAccessToken(String accessToken) async {
    final account = _currentAccount;
    if (account == null || accessToken.isEmpty) return;
    try {
      await account.authorizationClient.clearAuthorizationToken(
        accessToken: accessToken,
      );
    } catch (e) {
      debugPrint('[GoogleClassroomAuth] clearAuthorizationToken note: $e');
    }
  }

  /// Disconnects only Google Classroom; never signs the user out of Study Vault / Supabase.
  Future<void> disconnect() async {
    try {
      if (_isNativeGoogleSignInSupported && _googleSignInInitialized) {
        await GoogleSignIn.instance.disconnect();
      }
    } catch (e) {
      debugPrint('[GoogleClassroomAuth] disconnect note: $e');
    }
    _currentAccount = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefConnectedEmailKey);
    await prefs.remove(_prefConnectedNameKey);
    await prefs.remove(_prefLastSyncedKey);
    await prefs.remove(_prefHasDriveScopeKey);
    await _secureStorage.delete(key: _secDesktopRefreshTokenKey);
    await _secureStorage.delete(key: _secDesktopAccessTokenKey);
  }

  GoogleClassroomAuthException _mapGoogleSignInException(GoogleSignInException e) {
    final desc = (e.description ?? '').trim();
    switch (e.code) {
      case GoogleSignInExceptionCode.canceled:
        return const GoogleClassroomAuthException(
          'Google Classroom sign-in was canceled.',
          code: 'canceled',
        );
      case GoogleSignInExceptionCode.clientConfigurationError:
        return GoogleClassroomAuthException(
          'Google OAuth configuration error. Check your Web Client ID, Android package name (com.mif.studyvault), and SHA-1 fingerprint in Google Cloud Console. ${desc.isNotEmpty ? "($desc)" : ""}',
          code: 'client_config_error',
        );
      case GoogleSignInExceptionCode.providerConfigurationError:
        return GoogleClassroomAuthException(
          'Google Sign-In is unavailable on this device or Google Play Services is outdated. ${desc.isNotEmpty ? "($desc)" : ""}',
          code: 'provider_config_error',
        );
      case GoogleSignInExceptionCode.interrupted:
        return const GoogleClassroomAuthException(
          'Sign-in was interrupted. Please try again.',
          code: 'interrupted',
        );
      default:
        return GoogleClassroomAuthException(
          desc.isNotEmpty
              ? 'Google Classroom auth failed: $desc'
              : 'Google Classroom authentication failed (${e.code.name}).',
          code: e.code.name,
        );
    }
  }
}
