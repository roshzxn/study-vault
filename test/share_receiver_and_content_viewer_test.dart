import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/core/design/widgets/full_content_viewer_sheet.dart';
import 'package:study_vault/features/import/data/services/import_storage_service.dart';
import 'package:study_vault/features/import/data/services/incoming_share_service.dart';
import 'package:study_vault/features/import/domain/models/import_item.dart';
import 'package:study_vault/features/import/presentation/providers/import_provider.dart';
import 'package:study_vault/features/import/presentation/screens/import_screen.dart';
import 'package:study_vault/features/vault/domain/models/models.dart';

class _PreloadedImportNotifier extends ImportNotifier {
  _PreloadedImportNotifier(ImportState initial, Ref ref)
      : super(ref.read(importRepositoryProvider), ref) {
    state = initial;
  }
}

void main() {
  group('ImportStorageService expanded file support', () {
    final storage = ImportStorageService();

    test('accepts markdown, audio, pdf, office, and image formats', () {
      for (final name in [
        'lecture.pdf',
        'notes.md',
        'chapter.markdown',
        'voice_note.mp3',
        'recording.m4a',
        'clip.wav',
        'memo.ogg',
        'slides.pptx',
        'sheet.csv',
        'photo.png',
      ]) {
        expect(storage.isSupportedFile(fileName: name), isTrue, reason: 'Expected $name to be supported');
      }
    });

    test('rejects executables and archives', () {
      for (final name in ['malware.exe', 'app.apk', 'script.sh', 'archive.zip']) {
        expect(storage.isSupportedFile(fileName: name), isFalse, reason: 'Expected $name to be rejected');
      }
    });
  });

  group('IncomingShareService payload parsing', () {
    final service = IncomingShareService();

    test('parses Open With file payload preserving source and caption', () async {
      final items = await service.parseSharedData({
        'type': 'files',
        'source': 'Open With',
        'caption': 'Exam revision PDF',
        'files': [
          {
            'fileName': 'OS_Unit_3.pdf',
            'filePath': '/tmp/OS_Unit_3.pdf',
            'fileSize': 2048,
            'mimeType': 'application/pdf',
          }
        ],
      });

      expect(items, hasLength(1));
      expect(items.first.title, 'OS Unit 3');
      expect(items.first.type, VaultMaterialType.pdf);
      expect(items.first.source, 'Open With');
      expect(items.first.content, 'Exam revision PDF');
    });

    test('parses shared URL payload with custom source', () async {
      final items = await service.parseSharedData({
        'type': 'url',
        'url': 'https://example.edu/notes/tcp',
        'subject': 'TCP Notes',
        'source': 'Shared Link',
      });

      expect(items, hasLength(1));
      expect(items.first.title, 'TCP Notes');
      expect(items.first.type, VaultMaterialType.link);
      expect(items.first.content, 'https://example.edu/notes/tcp');
      expect(items.first.source, 'Shared Link');
    });

    test('parses shared multi-line text into note', () async {
      final items = await service.parseSharedData({
        'type': 'text',
        'text': 'Consensus Algorithms\nRaft elects a leader using randomized timeouts.',
        'source': 'Shared Text',
      });

      expect(items, hasLength(1));
      expect(items.first.title, 'Consensus Algorithms');
      expect(items.first.type, VaultMaterialType.note);
      expect(items.first.content, contains('Raft elects a leader'));
      expect(items.first.source, 'Shared Text');
    });
  });

  group('FullContentViewerSheet', () {
    test('counts words and formats reading time', () {
      expect(FullContentViewerSheet.countWords(''), 0);
      expect(FullContentViewerSheet.countWords('  one   two\nthree '), 3);
      expect(FullContentViewerSheet.readingTimeLabel(0), 'Empty');
      expect(FullContentViewerSheet.readingTimeLabel(50), '~1 min read');
      expect(FullContentViewerSheet.readingTimeLabel(401), '~3 min read');
    });

    test('detects readable text files accurately', () {
      expect(FullContentViewerSheet.isReadableTextFile(fileName: 'notes.md'), isTrue);
      expect(FullContentViewerSheet.isReadableTextFile(fileName: 'data.csv'), isTrue);
      expect(FullContentViewerSheet.isReadableTextFile(fileName: 'raw.txt'), isTrue);
      expect(FullContentViewerSheet.isReadableTextFile(fileName: 'book.pdf'), isFalse);
      expect(FullContentViewerSheet.isReadableTextFile(mimeType: 'text/plain'), isTrue);
    });

    testWidgets('renders formatted markdown and toggles to plain text', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkThemeWith(AppAccentPreset.emerald),
          home: const Scaffold(
            body: FullContentViewerSheet(
              title: 'Computer Networks Summary',
              content: '## TCP Handshake\n\n- **SYN**\n- **SYN-ACK**\n- **ACK**',
              typeLabel: 'Note',
              sourceLabel: 'Shared Text',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Computer Networks Summary'), findsOneWidget);
      expect(find.text('Note'), findsOneWidget);
      expect(find.text('Shared Text'), findsOneWidget);
      expect(find.textContaining('words'), findsOneWidget);
      expect(find.text('Formatted'), findsOneWidget);
      expect(find.text('Plain'), findsOneWidget);

      await tester.tap(find.text('Plain'));
      await tester.pumpAndSettle();

      expect(find.textContaining('## TCP Handshake'), findsOneWidget);
    });

    testWidgets('ImportScreen shows preview and View Full Content button opens sheet', (tester) async {
      final item = ImportItem(
        id: 'imp_1',
        title: 'Shared Lecture Summary',
        type: VaultMaterialType.note,
        content: '# Unit 2\n\nImportant formula: E = mc^2\n\nSecond paragraph for reading.',
        source: 'Shared Text',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            importProvider.overrideWith(
              (ref) => _PreloadedImportNotifier(ImportState(items: [item]), ref),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkThemeWith(AppAccentPreset.emerald),
            home: const ImportScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('View Full Content'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('view_full_content_imp_1')));
      await tester.pumpAndSettle();

      expect(find.text('Formatted'), findsOneWidget);
      expect(find.text('Plain'), findsOneWidget);
      expect(find.text('Shared Lecture Summary'), findsWidgets);
    });
  });
}
