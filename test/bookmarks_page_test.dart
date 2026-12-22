import 'dart:io';

import 'package:arxiv/components/each_paper_card.dart';
import 'package:arxiv/components/loading_indicator.dart';
import 'package:arxiv/models/paper.dart';
import 'package:arxiv/models/paper_note.dart';
import 'package:arxiv/pages/bookmarks_page.dart';
import 'package:arxiv/services/citation_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory tempDirectory;
  final papers = [
    Paper('2401.00001v1', 'First paper', '', '2024-01-01', 'Ada Lovelace'),
    Paper('2401.00002v1', 'Second paper', '', '2024-01-02', 'Alan Turing'),
  ];

  setUpAll(() {
    tempDirectory = Directory.systemTemp.createTempSync('bookmarks_page_test_');
    Hive.init(tempDirectory.path);
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(PaperAdapter());
    if (!Hive.isAdapterRegistered(5)) Hive.registerAdapter(PaperNoteAdapter());
  });

  tearDownAll(() async {
    await Hive.close();
    tempDirectory.deleteSync(recursive: true);
  });

  // Hive uses real file access, which only finishes inside runAsync.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openPage(WidgetTester tester, List<Paper> bookmarks) async {
    await tester.runAsync(() async {
      final box = await Hive.openBox('bookmarks');
      await box.put('bookmarks', bookmarks);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: BookmarksPage(
          downloadPaper: () {},
          parseAndLaunchURL: () {},
          onSearchQuerySelected: (_) async {},
        ),
      ),
    );
    for (var i = 0; i < 20; i++) {
      if (find.byType(LoadingIndicator).evaluate().isEmpty) break;
      await settle(tester);
    }
    expect(find.byType(LoadingIndicator), findsNothing);
  }

  testWidgets('copies bookmarks as BibTeX and confirms before deleting', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await openPage(tester, papers);

    await tester.tap(find.byTooltip('Copy all as BibTeX'));
    await settle(tester);
    expect(copied, CitationFormatter.bibtexAll(papers));
    expect(find.text('2 BibTeX citations copied'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete all bookmarks'));
    await settle(tester);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(find.byType(EachPaperCard), findsNWidgets(2));

    await tester.tap(find.byTooltip('Delete all bookmarks'));
    await settle(tester);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(find.text('No Bookmarks Yet!'), findsOneWidget);

    for (final icon in [
      Icons.format_quote_outlined,
      Icons.delete_forever_outlined,
    ]) {
      final button = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, icon),
      );
      expect(button.onPressed, isNull);
    }
  });
}
