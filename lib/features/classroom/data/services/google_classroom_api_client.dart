import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:study_vault/core/config/google_classroom_config.dart';

class GoogleClassroomApiException implements Exception {
  final int statusCode;
  final String message;
  final String? reason;

  const GoogleClassroomApiException({
    required this.statusCode,
    required this.message,
    this.reason,
  });

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;

  @override
  String toString() => 'Google API error ($statusCode): $message';
}

/// Downloaded Google Drive attachment bytes plus normalized file metadata.
class DriveDownloadResult {
  final List<int> bytes;
  final String fileName;
  final String mimeType;
  final String extension;

  const DriveDownloadResult({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
    required this.extension,
  });
}

/// Lightweight REST client for Google Classroom API v1 and Google Drive API v3.
/// Uses `package:http` directly to stay minimal and cleanly unit-testable.
class GoogleClassroomApiClient {
  GoogleClassroomApiClient({
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final http.Client _http;

  Future<Map<String, dynamic>> _getJson(
    Uri uri,
    String accessToken, {
    Future<String> Function(String expiredToken)? onUnauthorizedRetry,
  }) async {
    Future<http.Response> send(String token) => _http.get(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        );

    var response = await send(accessToken);
    if (response.statusCode == 401 && onUnauthorizedRetry != null) {
      final refreshed = await onUnauthorizedRetry(accessToken);
      response = await send(refreshed);
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return const {};
      final decoded = jsonDecode(response.body);
      return decoded is Map<String, dynamic>
          ? decoded
          : Map<String, dynamic>.from(decoded as Map);
    }

    throw _parseError(response);
  }

  Future<List<Map<String, dynamic>>> _getPaginatedList({
    required String baseUrl,
    required String collectionKey,
    required String accessToken,
    Map<String, String> queryParams = const {},
    Future<String> Function(String expiredToken)? onUnauthorizedRetry,
    int maxPages = 10,
  }) async {
    final items = <Map<String, dynamic>>[];
    String? pageToken;
    String currentToken = accessToken;

    for (var page = 0; page < maxPages; page++) {
      final params = <String, String>{
        'pageSize': '100',
        ...queryParams,
        if (pageToken != null && pageToken.isNotEmpty) 'pageToken': pageToken,
      };
      final uri = Uri.parse(baseUrl).replace(queryParameters: params);
      final json = await _getJson(
        uri,
        currentToken,
        onUnauthorizedRetry: onUnauthorizedRetry == null
            ? null
            : (expired) async {
                currentToken = await onUnauthorizedRetry(expired);
                return currentToken;
              },
      );

      final rawList = json[collectionKey];
      if (rawList is List) {
        for (final entry in rawList) {
          if (entry is Map) {
            items.add(Map<String, dynamic>.from(entry));
          }
        }
      }

      final next = json['nextPageToken']?.toString();
      if (next == null || next.isEmpty) break;
      pageToken = next;
    }

    return items;
  }

  Future<List<Map<String, dynamic>>> listCourses({
    required String accessToken,
    bool includeArchived = false,
    Future<String> Function(String expiredToken)? onUnauthorizedRetry,
  }) async {
    final active = await _getPaginatedList(
      baseUrl: '${GoogleClassroomConfig.classroomApiBase}/courses',
      collectionKey: 'courses',
      accessToken: accessToken,
      queryParams: {'courseStates': 'ACTIVE'},
      onUnauthorizedRetry: onUnauthorizedRetry,
    );
    if (!includeArchived) return active;

    final archived = await _getPaginatedList(
      baseUrl: '${GoogleClassroomConfig.classroomApiBase}/courses',
      collectionKey: 'courses',
      accessToken: accessToken,
      queryParams: {'courseStates': 'ARCHIVED'},
      onUnauthorizedRetry: onUnauthorizedRetry,
    );
    return [...active, ...archived];
  }

  Future<List<Map<String, dynamic>>> listTopics({
    required String courseId,
    required String accessToken,
    Future<String> Function(String expiredToken)? onUnauthorizedRetry,
  }) {
    return _getPaginatedList(
      baseUrl: '${GoogleClassroomConfig.classroomApiBase}/courses/$courseId/topics',
      collectionKey: 'topic',
      accessToken: accessToken,
      onUnauthorizedRetry: onUnauthorizedRetry,
    );
  }

  Future<List<Map<String, dynamic>>> listCourseWork({
    required String courseId,
    required String accessToken,
    Future<String> Function(String expiredToken)? onUnauthorizedRetry,
  }) {
    return _getPaginatedList(
      baseUrl: '${GoogleClassroomConfig.classroomApiBase}/courses/$courseId/courseWork',
      collectionKey: 'courseWork',
      accessToken: accessToken,
      queryParams: {'courseWorkStates': 'PUBLISHED'},
      onUnauthorizedRetry: onUnauthorizedRetry,
    );
  }

  Future<List<Map<String, dynamic>>> listCourseWorkMaterials({
    required String courseId,
    required String accessToken,
    Future<String> Function(String expiredToken)? onUnauthorizedRetry,
  }) {
    return _getPaginatedList(
      baseUrl:
          '${GoogleClassroomConfig.classroomApiBase}/courses/$courseId/courseWorkMaterials',
      collectionKey: 'courseWorkMaterial',
      accessToken: accessToken,
      queryParams: {'materialStates': 'PUBLISHED'},
      onUnauthorizedRetry: onUnauthorizedRetry,
    );
  }

  Future<List<Map<String, dynamic>>> listAnnouncements({
    required String courseId,
    required String accessToken,
    Future<String> Function(String expiredToken)? onUnauthorizedRetry,
  }) {
    return _getPaginatedList(
      baseUrl:
          '${GoogleClassroomConfig.classroomApiBase}/courses/$courseId/announcements',
      collectionKey: 'announcements',
      accessToken: accessToken,
      queryParams: {'announcementStates': 'PUBLISHED'},
      onUnauthorizedRetry: onUnauthorizedRetry,
    );
  }

  /// Fetches all of the current student's submissions across every coursework item
  /// in a single paginated request using Google Classroom's `-` wildcard.
  Future<List<Map<String, dynamic>>> listMySubmissions({
    required String courseId,
    required String accessToken,
    Future<String> Function(String expiredToken)? onUnauthorizedRetry,
  }) {
    return _getPaginatedList(
      baseUrl:
          '${GoogleClassroomConfig.classroomApiBase}/courses/$courseId/courseWork/-/studentSubmissions',
      collectionKey: 'studentSubmissions',
      accessToken: accessToken,
      queryParams: {'userId': 'me'},
      onUnauthorizedRetry: onUnauthorizedRetry,
    );
  }

  Future<Map<String, dynamic>> getDriveFileMetadata({
    required String fileId,
    required String accessToken,
    Future<String> Function(String expiredToken)? onUnauthorizedRetry,
  }) {
    final uri = Uri.parse('${GoogleClassroomConfig.driveApiBase}/files/$fileId').replace(
      queryParameters: {
        'fields': 'id,name,mimeType,size',
        'supportsAllDrives': 'true',
      },
    );
    return _getJson(uri, accessToken, onUnauthorizedRetry: onUnauthorizedRetry);
  }

  /// Downloads a Google Drive file as bytes. Google Docs/Slides/Sheets are
  /// automatically exported as PDF so Study Vault can view and RAG-index them.
  Future<DriveDownloadResult> downloadDriveFile({
    required String fileId,
    required String accessToken,
    String? fallbackTitle,
    Future<String> Function(String expiredToken)? onUnauthorizedRetry,
  }) async {
    String currentToken = accessToken;
    Future<String> refresh(String expired) async {
      currentToken = await onUnauthorizedRetry!(expired);
      return currentToken;
    }

    final meta = await getDriveFileMetadata(
      fileId: fileId,
      accessToken: currentToken,
      onUnauthorizedRetry: onUnauthorizedRetry == null ? null : refresh,
    );

    final rawName = (meta['name']?.toString().trim().isNotEmpty ?? false)
        ? meta['name'].toString().trim()
        : (fallbackTitle?.trim().isNotEmpty == true ? fallbackTitle!.trim() : 'classroom_file');
    final rawMime = meta['mimeType']?.toString() ?? 'application/octet-stream';

    final isGoogleWorkspaceDoc = rawMime == 'application/vnd.google-apps.document' ||
        rawMime == 'application/vnd.google-apps.presentation' ||
        rawMime == 'application/vnd.google-apps.spreadsheet' ||
        rawMime == 'application/vnd.google-apps.drawing';

    final Uri downloadUri;
    final String effectiveMime;
    final String extension;
    if (isGoogleWorkspaceDoc) {
      downloadUri = Uri.parse(
        '${GoogleClassroomConfig.driveApiBase}/files/$fileId/export',
      ).replace(queryParameters: {'mimeType': 'application/pdf'});
      effectiveMime = 'application/pdf';
      extension = 'pdf';
    } else {
      downloadUri = Uri.parse(
        '${GoogleClassroomConfig.driveApiBase}/files/$fileId',
      ).replace(queryParameters: {'alt': 'media', 'supportsAllDrives': 'true'});
      effectiveMime = rawMime;
      extension = _extensionForMime(rawMime, rawName);
    }

    Future<http.Response> fetchBytes(String token) => _http.get(
          downloadUri,
          headers: {'Authorization': 'Bearer $token'},
        );

    var response = await fetchBytes(currentToken);
    if (response.statusCode == 401 && onUnauthorizedRetry != null) {
      currentToken = await refresh(currentToken);
      response = await fetchBytes(currentToken);
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _parseError(response);
    }

    final safeBase = rawName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final fileName = safeBase.toLowerCase().endsWith('.$extension')
        ? safeBase
        : '$safeBase.$extension';

    return DriveDownloadResult(
      bytes: response.bodyBytes,
      fileName: fileName,
      mimeType: effectiveMime,
      extension: extension,
    );
  }

  GoogleClassroomApiException _parseError(http.Response response) {
    String message = response.reasonPhrase ?? 'Request failed';
    String? reason;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['error'] is Map) {
        final err = decoded['error'] as Map;
        message = err['message']?.toString() ?? message;
        final errors = err['errors'];
        if (errors is List && errors.isNotEmpty && errors.first is Map) {
          reason = (errors.first as Map)['reason']?.toString();
        }
      }
    } catch (_) {
      if (response.body.isNotEmpty && response.body.length < 300) {
        message = response.body;
      }
    }
    return GoogleClassroomApiException(
      statusCode: response.statusCode,
      message: message,
      reason: reason,
    );
  }

  static String _extensionForMime(String mimeType, String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot > 0 && dot < fileName.length - 1) {
      final ext = fileName.substring(dot + 1).toLowerCase();
      if (ext.length <= 5 && RegExp(r'^[a-z0-9]+$').hasMatch(ext)) return ext;
    }
    switch (mimeType.toLowerCase()) {
      case 'application/pdf':
        return 'pdf';
      case 'image/png':
        return 'png';
      case 'image/jpeg':
        return 'jpg';
      case 'image/webp':
        return 'webp';
      case 'text/plain':
        return 'txt';
      case 'text/markdown':
        return 'md';
      case 'application/vnd.openxmlformats-officedocument.wordprocessingml.document':
        return 'docx';
      case 'application/vnd.openxmlformats-officedocument.presentationml.presentation':
        return 'pptx';
      case 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet':
        return 'xlsx';
      default:
        return 'bin';
    }
  }

  /// Parses Google Classroom's `dueDate` (`{year, month, day}`) and optional
  /// `dueTime` (`{hours, minutes, seconds}`) UTC objects into local `DateTime`.
  static DateTime? parseDueDate(dynamic dueDateRaw, dynamic dueTimeRaw) {
    if (dueDateRaw is! Map) return null;
    final year = (dueDateRaw['year'] as num?)?.toInt();
    final month = (dueDateRaw['month'] as num?)?.toInt();
    final day = (dueDateRaw['day'] as num?)?.toInt();
    if (year == null || month == null || day == null) return null;

    if (dueTimeRaw is Map) {
      final hours = (dueTimeRaw['hours'] as num?)?.toInt() ?? 23;
      final minutes = (dueTimeRaw['minutes'] as num?)?.toInt() ?? 59;
      final seconds = (dueTimeRaw['seconds'] as num?)?.toInt() ?? 0;
      return DateTime.utc(year, month, day, hours, minutes, seconds).toLocal();
    }
    return DateTime(year, month, day, 23, 59);
  }
}
