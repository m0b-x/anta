@Tags(['golden'])
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/controllers/partner_look_reader.dart';
import 'package:anta/models/app_user.dart';
import 'package:anta/models/folder.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/pages/search_results_page.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/flat_row.dart';
import 'package:anta/widgets/search_hit_row.dart';
import 'package:anta/widgets/unified_app_bars.dart';

import '../support/fake_share_service.dart';
import '../widgets/support/layout_errors.dart';
import '../widgets/support/seated_list_harness.dart';
import 'support/golden_matrix.dart';

/// The Mac's notes list in its column, beside the sidebar and a note: as it
/// is, with rows picked, and with what the window's search found.
///
/// The notes are of June 2025: a date of a year that is over is written out
/// and is the same on any day the golden is drawn.
void main() {
  const settle = SeatedListHarness.settle;

  setUp(() {
    final openService = PartnerLookReader.openService;
    addTearDown(() => PartnerLookReader.openService = openService);
    PartnerLookReader.openService = () async => FakeShareService(
      availability: const ShareReady(
        ShareAudience(
          id: 'pair',
          displayName: 'Maria',
          members: [AppUser(uid: 'maria', displayName: 'Maria')],
        ),
      ),
    );
  });

  /// Mounts the shell for [cell] on the folder, a note of it open, with what
  /// was reported meanwhile.
  Future<List<Object>> pump(WidgetTester tester, GoldenCell cell) async {
    setGoldenSurface(tester, cell);
    final seated = SeatedListHarness();
    _fill(seated.library);
    return layoutErrorsDuring(() async {
      await tester.pumpWidget(
        seated.underBlocs(goldenShellApp(cell, seated.shell)),
      );
      await settle(tester);
      await seated.openFolder(tester, _training);
      unawaited(
        seated.shell.open(
          SeatedListHarness.notePlace(_open, folderId: _training),
          page: const _NoteStandIn(),
        ),
      );
      await settle(tester);
    });
  }

  for (final cell in macGoldenCells) {
    testWidgets('notes list on the Mac, ${cell.label}', (tester) async {
      expect(await pump(tester, cell), isEmpty);
      final hasRoom = cell.size.width >= ShellMetrics.foldWidth;
      expect(find.byType(AppSidebar), hasRoom ? findsOneWidget : findsNothing);
      expect(_flat(tester, _open).isCurrent, isTrue);
      await expectGolden('notes_list_mac', cell);
    });

    testWidgets('rows of it picked, ${cell.label}', (tester) async {
      final errors = await pump(tester, cell);
      errors.addAll(
        await layoutErrorsDuring(() async {
          await SeatedListHarness.clickWith(
            tester,
            LogicalKeyboardKey.metaLeft,
            _row(_winter),
          );
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await settle(tester);
        }),
      );
      expect(errors, isEmpty);
      expect(find.byIcon(Icons.library_books_outlined), findsOneWidget);
      expect(_flat(tester, _long).rings.isRinged(_long), isTrue);
      await expectGolden('notes_list_mac_picked', cell);
    });

    testWidgets('what a search from it found, ${cell.label}', (tester) async {
      final errors = await pump(tester, cell);
      errors.addAll(
        await layoutErrorsDuring(
          () => SeatedListHarness.search(tester, 'squat bench'),
        ),
      );
      expect(errors, isEmpty);
      expect(find.byType(SearchResultsPage), findsOneWidget);
      expect(find.byType(SearchHitRow), findsNWidgets(5));
      await expectGolden('notes_list_mac_found', cell);
    });
  }
}

const _training = 'training';
const _shared = 'summer';
const _winter = 'winter';
const _open = 'open';
const _long = 'long';

/// Two folders, one of them shared, over notes that have among them what a row
/// can look like, and two notes elsewhere that the search finds too.
void _fill(NotesLibrary library) {
  library
    ..folders.clear()
    ..notes.clear()
    ..holdsShared = true
    ..addFolder(_training, 'Training')
    ..addFolder('money', 'Money')
    ..addFolder(_winter, 'Winter block', parentId: _training)
    ..addFolder(_shared, 'Summer block', parentId: _training);
  library.folders
    ..update(_shared, (folder) => folder.copyWith(share: FolderShare.byMark))
    ..update(_winter, (folder) => folder.copyWith(label: ItemLabel.blue));

  var day = 30;
  void note(
    String id,
    String title,
    String preview, {
    String folderId = _training,
    ItemLabel label = ItemLabel.none,
  }) {
    final at = DateTime(2025, 6, day--, 12);
    library.notes[id] = library
        .addNote(id, title, folderId: folderId)
        .copyWith(preview: preview, label: label, createdAt: at, updatedAt: at);
  }

  note(_open, 'Squat and bench day', 'Squat 5 × 5 at 100, bench 5 × 5 at 70');
  note(
    _long,
    'What the physiotherapist said about the left shoulder',
    'No overhead work for two weeks',
  );
  note(
    'labelled',
    'Session 12',
    'Squat 3 × 5 at 110, bench 3 × 5 at 75',
    label: ItemLabel.teal,
  );
  note('untitled', '', 'Belt, shoes, chalk');
  note('plan', 'Plan for July', 'Four days a week', label: ItemLabel.orange);
  note(
    'week',
    'Week 1',
    'Warm-up on the bike, then the squat and the bench as last week',
    folderId: _winter,
  );
  note('deload', 'Deload', 'Half of everything');
  note(
    'gym',
    'Gym fees',
    'The new gym has a squat rack and one bench',
    folderId: 'money',
  );
  note('session11', 'Session 11', 'Row, press, squat, bench');
  for (var i = 10; i > 0; i--) {
    note('session$i', 'Session $i', 'Row, press, pull-ups');
  }
}

Finder _row(String id) =>
    find.bySemanticsIdentifier(SemanticsIds.browserRow(id));

FlatRow _flat(WidgetTester tester, String id) => tester
    .widget<FlatRowNode>(
      find.byWidgetPredicate(
        (widget) => widget is FlatRowNode && widget.flat.id == id,
      ),
    )
    .flat;

/// A note's place in the detail column, with a bar and one line: the golden is
/// the list's, and a change to the editor is not to redraw it.
class _NoteStandIn extends StatelessWidget {
  const _NoteStandIn();

  @override
  Widget build(BuildContext context) {
    final ground = Theme.of(context).colorScheme.surface;
    return Scaffold(
      backgroundColor: ground,
      appBar: UnifiedAppBar(
        backgroundColor: ground,
        title: const Text('Squat and bench day'),
      ),
      body: const Center(child: Text('Squat 5 × 5 at 100')),
    );
  }
}
