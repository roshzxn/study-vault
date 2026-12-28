import 'dart:convert';

/// Attachment type imported from Google Classroom (`driveFile`, `youtubeVideo`, `link`, `form`).
enum ClassroomAttachmentKind { driveFile, youtubeVideo, link, form }

/// Structured attachment metadata attached to a Classroom assignment, material, or announcement.
class ClassroomAttachment {
  final ClassroomAttachmentKind kind;
  final String id; // Drive fileId, YouTube videoId, or deterministic hash/url key
  final String title;
  final String url;
  final String? thumbnailUrl;
  final String? mimeType;
  final String? localMaterialId; // Set once saved/downloaded into Vault `materials`

  const ClassroomAttachment({
    required this.kind,
    required this.id,
    required this.title,
    required this.url,
    this.thumbnailUrl,
    this.mimeType,
    this.localMaterialId,
  });

  bool get isDriveFile => kind == ClassroomAttachmentKind.driveFile;
  bool get isDownloadable => isDriveFile && id.isNotEmpty;

  ClassroomAttachment copyWith({
    ClassroomAttachmentKind? kind,
    String? id,
    String? title,
    String? url,
    String? thumbnailUrl,
    String? mimeType,
    String? localMaterialId,
  }) {
    return ClassroomAttachment(
      kind: kind ?? this.kind,
      id: id ?? this.id,
      title: title ?? this.title,
      url: url ?? this.url,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      mimeType: mimeType ?? this.mimeType,
      localMaterialId: localMaterialId ?? this.localMaterialId,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'kind': kind.name,
      'id': id,
      'title': title,
      'url': url,
      if (thumbnailUrl != null) 'thumbnail_url': thumbnailUrl,
      if (mimeType != null) 'mime_type': mimeType,
      if (localMaterialId != null) 'local_material_id': localMaterialId,
    };
  }

  factory ClassroomAttachment.fromMap(Map<String, dynamic> map) {
    final kindStr = map['kind'] as String? ?? 'link';
    final kind = ClassroomAttachmentKind.values.firstWhere(
      (k) => k.name == kindStr,
      orElse: () => ClassroomAttachmentKind.link,
    );
    return ClassroomAttachment(
      kind: kind,
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? 'Attachment',
      url: map['url'] as String? ?? '',
      thumbnailUrl: map['thumbnail_url'] as String?,
      mimeType: map['mime_type'] as String?,
      localMaterialId: map['local_material_id'] as String?,
    );
  }

  /// Parses Google Classroom REST API `materials[]` entries into structured attachments.
  static List<ClassroomAttachment> parseApiMaterials(dynamic rawMaterials) {
    if (rawMaterials is! List) return const [];
    final results = <ClassroomAttachment>[];

    for (final entry in rawMaterials) {
      if (entry is! Map) continue;
      final m = Map<String, dynamic>.from(entry);

      if (m['driveFile'] is Map) {
        final wrapper = Map<String, dynamic>.from(m['driveFile'] as Map);
        final df = wrapper['driveFile'] is Map
            ? Map<String, dynamic>.from(wrapper['driveFile'] as Map)
            : wrapper;
        final id = df['id']?.toString() ?? '';
        final url = df['alternateLink']?.toString() ??
            (id.isNotEmpty ? 'https://drive.google.com/file/d/$id/view' : '');
        results.add(
          ClassroomAttachment(
            kind: ClassroomAttachmentKind.driveFile,
            id: id,
            title: df['title']?.toString() ?? 'Drive File',
            url: url,
            thumbnailUrl: df['thumbnailUrl']?.toString(),
          ),
        );
      } else if (m['youtubeVideo'] is Map) {
        final yt = Map<String, dynamic>.from(m['youtubeVideo'] as Map);
        final id = yt['id']?.toString() ?? '';
        final url = yt['alternateLink']?.toString() ??
            (id.isNotEmpty ? 'https://www.youtube.com/watch?v=$id' : '');
        results.add(
          ClassroomAttachment(
            kind: ClassroomAttachmentKind.youtubeVideo,
            id: id,
            title: yt['title']?.toString() ?? 'YouTube Video',
            url: url,
            thumbnailUrl: yt['thumbnailUrl']?.toString(),
          ),
        );
      } else if (m['link'] is Map) {
        final link = Map<String, dynamic>.from(m['link'] as Map);
        final url = link['url']?.toString() ?? '';
        if (url.isNotEmpty) {
          results.add(
            ClassroomAttachment(
              kind: ClassroomAttachmentKind.link,
              id: url,
              title: link['title']?.toString() ?? url,
              url: url,
              thumbnailUrl: link['thumbnailUrl']?.toString(),
            ),
          );
        }
      } else if (m['form'] is Map) {
        final form = Map<String, dynamic>.from(m['form'] as Map);
        final url = form['formUrl']?.toString() ?? '';
        if (url.isNotEmpty) {
          results.add(
            ClassroomAttachment(
              kind: ClassroomAttachmentKind.form,
              id: url,
              title: form['title']?.toString() ?? 'Google Form',
              url: url,
              thumbnailUrl: form['thumbnailUrl']?.toString(),
            ),
          );
        }
      }
    }
    return results;
  }

  static String encodeList(List<ClassroomAttachment> attachments) {
    return jsonEncode(attachments.map((a) => a.toMap()).toList());
  }

  static List<ClassroomAttachment> decodeList(dynamic raw) {
    if (raw == null || raw is! String || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((m) => ClassroomAttachment.fromMap(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
