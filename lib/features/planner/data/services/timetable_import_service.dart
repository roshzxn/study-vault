import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:uuid/uuid.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/llm_service.dart';
import 'package:study_vault/core/services/image_processing_service.dart';
import '../../domain/models/timetable_entry.dart';

/// Parsed draft result returned before the user reviews and saves slots.
class TimetableImportResult {
  final List<TimetableEntry> entries;
  final String rawExtractedText;
  final bool usedAi;
  final String? warningMessage;

  const TimetableImportResult({
    required this.entries,
    required this.rawExtractedText,
    required this.usedAi,
    this.warningMessage,
  });
}

/// Extracts weekly timetable entries from PDFs, scanned images, and documents (with AI + offline fallback).
class TimetableImportService {
  final LlmService? _llmService;
  final ImageProcessingService _imageService;
  final Uuid _uuid = const Uuid();

  TimetableImportService({
    this._llmService,
    ImageProcessingService? imageService,
  }) : _imageService = imageService ?? ImageProcessingService();

  static String buildTimetableExtractionPrompt({String? rawText}) {
    return '''
Extract every class, lab, break, or study block from this student timetable into a JSON array.
Return ONLY valid JSON: an array of objects with fields:
- "title": string (course or break title, e.g., "Linear Algebra", "Lunch Break")
- "entry_type": "class" | "lab" | "break" | "study"
- "day_of_week": integer 1..7 where 1=Monday, 2=Tuesday, ..., 7=Sunday
- "start_time": "HH:mm" 24-hour format (e.g., "09:00")
- "end_time": "HH:mm" 24-hour format (e.g., "10:00")
- "teacher_name": optional string or null
- "room": optional string or null

${rawText != null && rawText.trim().isNotEmpty ? 'TIMETABLE TEXT:\n$rawText' : 'Analyze the attached timetable image carefully.'}
''';
  }

  /// Extracts draft timetable slots from an image (OCR + Vision AI + offline heuristic parser).
  Future<TimetableImportResult> extractFromImage({
    required String imagePath,
    required String userId,
    String? workspaceId,
    String? academicPeriodId,
  }) async {
    String ocrText = '';
    try {
      ocrText = await _imageService.extractText(imagePath);
    } catch (_) {}

    Uint8List? imageBytes;
    try {
      imageBytes = await File(imagePath).readAsBytes();
    } catch (_) {}

    final ext = imagePath.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';

    return _extractWithAiAndFallback(
      rawText: ocrText,
      attachment: imageBytes != null
          ? AiAttachment(filePath: imagePath, mimeType: ext, bytes: imageBytes)
          : null,
      userId: userId,
      workspaceId: workspaceId,
      academicPeriodId: academicPeriodId,
    );
  }

  /// Extracts draft timetable slots from a PDF file using Syncfusion PDF + AI + offline heuristic parser.
  Future<TimetableImportResult> extractFromPdf({
    required String filePath,
    required String userId,
    String? workspaceId,
    String? academicPeriodId,
  }) async {
    String extractedText = '';
    try {
      final bytes = await File(filePath).readAsBytes();
      final doc = PdfDocument(inputBytes: bytes);
      final buffer = StringBuffer();
      for (int i = 0; i < doc.pages.count; i++) {
        final pageText = PdfTextExtractor(doc).extractText(startPageIndex: i, endPageIndex: i);
        if (pageText.trim().isNotEmpty) {
          buffer.writeln(pageText);
        }
      }
      doc.dispose();
      extractedText = buffer.toString().trim();
    } catch (e) {
      return TimetableImportResult(
        entries: const [],
        rawExtractedText: '',
        usedAi: false,
        warningMessage: 'Could not read PDF text: $e',
      );
    }

    return _extractWithAiAndFallback(
      rawText: extractedText,
      userId: userId,
      workspaceId: workspaceId,
      academicPeriodId: academicPeriodId,
    );
  }

  /// Extracts draft timetable slots from plain text / CSV / Markdown / pasted schedule text.
  Future<TimetableImportResult> extractFromDocumentOrText({
    String? filePath,
    String? rawText,
    required String userId,
    String? workspaceId,
    String? academicPeriodId,
  }) async {
    var content = rawText?.trim() ?? '';
    if (content.isEmpty && filePath != null && filePath.isNotEmpty) {
      try {
        content = await File(filePath).readAsString();
      } catch (e) {
        return TimetableImportResult(
          entries: const [],
          rawExtractedText: '',
          usedAi: false,
          warningMessage: 'Could not read document: $e',
        );
      }
    }

    return _extractWithAiAndFallback(
      rawText: content,
      userId: userId,
      workspaceId: workspaceId,
      academicPeriodId: academicPeriodId,
    );
  }

  Future<TimetableImportResult> _extractWithAiAndFallback({
    required String rawText,
    AiAttachment? attachment,
    required String userId,
    String? workspaceId,
    String? academicPeriodId,
  }) async {
    if (_llmService != null) {
      try {
        final available = await _llmService.isAvailable();
        if (available && (rawText.trim().isNotEmpty || attachment != null)) {
          final response = await _llmService.generate(
            AiRequest(
              mode: AiMode.organize,
              userMessage: buildTimetableExtractionPrompt(rawText: rawText),
              attachments: attachment != null ? [attachment] : const [],
              isStrictGrounded: false,
              outputFormat: AiOutputFormat.json,
            ),
          );
          final parsed = parseJsonEntries(
            response.answer,
            userId: userId,
            workspaceId: workspaceId,
            academicPeriodId: academicPeriodId,
          );
          if (parsed.isNotEmpty) {
            return TimetableImportResult(
              entries: parsed,
              rawExtractedText: rawText,
              usedAi: true,
            );
          }
        }
      } catch (_) {
        // Fall through cleanly to deterministic regex parser below
      }
    }

    final fallback = parsePlainTextHeuristically(
      rawText,
      userId: userId,
      workspaceId: workspaceId,
      academicPeriodId: academicPeriodId,
    );

    return TimetableImportResult(
      entries: fallback,
      rawExtractedText: rawText,
      usedAi: false,
      warningMessage: fallback.isEmpty
          ? 'No structured class rows detected automatically. You can add or edit entries manually below.'
          : 'Parsed using offline pattern matching. Please verify times and days before saving.',
    );
  }

  /// Parses JSON array or wrapper object returned by an AI model into [TimetableEntry] drafts.
  List<TimetableEntry> parseJsonEntries(
    String rawJson, {
    required String userId,
    String? workspaceId,
    String? academicPeriodId,
  }) {
    final cleaned = _stripJsonFences(rawJson);
    if (cleaned.isEmpty) return const [];
    try {
      final decoded = jsonDecode(cleaned);
      final List rawList;
      if (decoded is List) {
        rawList = decoded;
      } else if (decoded is Map<String, dynamic>) {
        rawList = (decoded['entries'] ??
                decoded['timetable'] ??
                decoded['classes'] ??
                const []) as List;
      } else {
        return const [];
      }

      final now = DateTime.now();
      final results = <TimetableEntry>[];
      for (final item in rawList) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final title = map['title']?.toString().trim() ?? '';
        if (title.isEmpty) continue;
        final dow = _parseDayOfWeek(map['day_of_week']?.toString() ?? map['day']?.toString() ?? '1');
        final startMins = _parseTimeToMinutes(map['start_time']?.toString()) ?? 540;
        final endMins = _parseTimeToMinutes(map['end_time']?.toString()) ?? (startMins + 60);
        if (endMins <= startMins) continue;

        results.add(
          TimetableEntry(
            id: _uuid.v4(),
            userId: userId,
            workspaceId: workspaceId,
            academicPeriodId: academicPeriodId,
            title: title,
            entryType: TimetableEntryType.fromId(map['entry_type']?.toString()),
            dayOfWeek: dow,
            startMinutes: startMins,
            endMinutes: endMins,
            teacherName: map['teacher_name']?.toString().trim(),
            room: map['room']?.toString().trim(),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  /// Deterministic offline line-by-line parser supporting lines like:
  /// `Monday 09:00-10:00 Physics | Room 204 | Dr. Rao`
  /// `Tue, 10:30 AM - 11:30 AM, Calculus, B12`
  List<TimetableEntry> parsePlainTextHeuristically(
    String text, {
    required String userId,
    String? workspaceId,
    String? academicPeriodId,
  }) {
    if (text.trim().isEmpty) return const [];
    final now = DateTime.now();
    final results = <TimetableEntry>[];
    int currentDay = 1;

    final dayPattern = RegExp(
      r'\b(mon(?:day)?|tue(?:sday)?|wed(?:nesday)?|thu(?:rsday)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)\b',
      caseSensitive: false,
    );
    final timeRangePattern = RegExp(
      r'(\d{1,2}[:.]\d{2}\s*(?:am|pm)?)\s*(?:-|to|–|—)\s*(\d{1,2}[:.]\d{2}\s*(?:am|pm)?)',
      caseSensitive: false,
    );

    for (final rawLine in text.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      final dayMatch = dayPattern.firstMatch(line);
      if (dayMatch != null) {
        currentDay = _parseDayOfWeek(dayMatch.group(1)!);
      }

      final timeMatch = timeRangePattern.firstMatch(line);
      if (timeMatch == null) continue;

      final startMins = _parseTimeToMinutes(timeMatch.group(1)!.replaceAll('.', ':'));
      final endMins = _parseTimeToMinutes(timeMatch.group(2)!.replaceAll('.', ':'));
      if (startMins == null || endMins == null || endMins <= startMins) continue;

      var remainder = line
          .replaceFirst(dayMatch?.group(0) ?? '', '')
          .replaceFirst(timeMatch.group(0) ?? '', '')
          .replaceAll(RegExp(r'^[,;|\-\s]+|[,;|\-\s]+$'), '')
          .trim();

      final parts = remainder
          .split(RegExp(r'\s*[|,;]\s*'))
          .where((p) => p.trim().isNotEmpty)
          .toList();

      final title = parts.isNotEmpty
          ? parts.first.trim()
          : (remainder.isNotEmpty ? remainder : 'Scheduled Class');
      final lowerTitle = title.toLowerCase();
      final entryType = lowerTitle.contains('break') || lowerTitle.contains('lunch')
          ? TimetableEntryType.breakTime
          : (lowerTitle.contains('lab')
              ? TimetableEntryType.lab
              : TimetableEntryType.classSession);

      String? room;
      String? teacher;
      for (int i = 1; i < parts.length; i++) {
        final segment = parts[i].trim();
        final lower = segment.toLowerCase();
        if (lower.contains('room') ||
            lower.contains('hall') ||
            lower.contains('lab') ||
            RegExp(r'^[A-Z]?\d{2,4}$').hasMatch(segment)) {
          room ??= segment.replaceFirst(RegExp(r'^room\s*:?\s*', caseSensitive: false), '');
        } else {
          teacher ??= segment;
        }
      }

      results.add(
        TimetableEntry(
          id: _uuid.v4(),
          userId: userId,
          workspaceId: workspaceId,
          academicPeriodId: academicPeriodId,
          title: title,
          entryType: entryType,
          dayOfWeek: currentDay,
          startMinutes: startMins,
          endMinutes: endMins,
          room: room,
          teacherName: teacher,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    return results;
  }

  String _stripJsonFences(String raw) {
    final trimmed = raw.trim();
    final fenceMatch = RegExp(r'```(?:json)?\s*([\s\S]*?)\s*```', caseSensitive: false)
        .firstMatch(trimmed);
    if (fenceMatch != null) return fenceMatch.group(1)!.trim();
    final bracketStart = trimmed.indexOf('[');
    final bracketEnd = trimmed.lastIndexOf(']');
    if (bracketStart != -1 && bracketEnd > bracketStart) {
      return trimmed.substring(bracketStart, bracketEnd + 1);
    }
    final objStart = trimmed.indexOf('{');
    final objEnd = trimmed.lastIndexOf('}');
    if (objStart != -1 && objEnd > objStart) {
      return trimmed.substring(objStart, objEnd + 1);
    }
    return '';
  }

  int _parseDayOfWeek(String raw) {
    final trimmed = raw.trim().toLowerCase();
    final numVal = int.tryParse(trimmed);
    if (numVal != null && numVal >= 1 && numVal <= 7) return numVal;
    if (trimmed.startsWith('mon')) return 1;
    if (trimmed.startsWith('tue')) return 2;
    if (trimmed.startsWith('wed')) return 3;
    if (trimmed.startsWith('thu')) return 4;
    if (trimmed.startsWith('fri')) return 5;
    if (trimmed.startsWith('sat')) return 6;
    if (trimmed.startsWith('sun')) return 7;
    return 1;
  }

  int? _parseTimeToMinutes(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final match = RegExp(r'^(\d{1,2}):(\d{2})\s*(am|pm)?$', caseSensitive: false)
        .firstMatch(raw.trim());
    if (match == null) return null;
    var hour = int.tryParse(match.group(1)!) ?? 0;
    final minute = int.tryParse(match.group(2)!) ?? 0;
    final meridiem = match.group(3)?.toLowerCase();
    if (meridiem == 'pm' && hour < 12) hour += 12;
    if (meridiem == 'am' && hour == 12) hour = 0;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return hour * 60 + minute;
  }
}
