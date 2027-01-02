import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/pages/search_results_page.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/column_empty_state.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/label_dot.dart';
import 'package:anta/widgets/note_row.dart';
import 'package:anta/widgets/search_hit_row.dart';
import 'package:anta/widgets/search_scope_strip.dart';
import 'package:anta/widgets/search_surface.dart';
import 'package:anta/widgets/shell_search_field.dart';
import 'package:anta/widgets/toolbar_ends.dart';
import 'package:anta/widgets/toolbar_title.dart';
import 'package:anta/widgets/unified_app_bars.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/layout_errors.dart';
import 'support/seated_list_harness.dart';
import 'support/shell_harness.dart';

/// The search of the Mac's window: one field at the end of its toolbar line,
/// and what it finds in the place of the notes list it began in.
void main() {
  final l10n = AppLocalizationsEn();
  const settle = SeatedListHarness.settle;
  const search = SeatedListHarness.search;
  const hasKeys = SeatedListHarness.searchHasKeys;
  const wide = Size(1280, 800);
  const small = Size(700, 480);
  const down = LogicalKeyboardKey.arrowDown;
  const up = LogicalKeyboardKey.arrowUp;
  const enter = LogicalKeyboardKey.enter;
  const escape = LogicalKeyboardKey.escape;
  const command = LogicalKeyboardKey.metaLeft;

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  Future<SeatedListHarness> pump(
    WidgetTester tester, {
    Size surface = wide,
    Locale locale = const Locale('en'),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    bool seatsNotes = true,
    void Function(NotesLibrary library)? library,
  }) async {
    final seated = SeatedListHarness(seatsNotes: seatsNotes);
    library?.call(seated.library);
    await seated.pump(
      tester,
      surface: surface,
      locale: locale,
      textScale: textScale,
      brightness: brightness,
    );
    return seated;
  }

  /// A word that three notes have, each in another folder, and no other has.
  void planned(NotesLibrary library) {
    for (final id in ['d1', 'm1', 'w1']) {
      library.saveNote(id, preview: 'planned');
    }
  }

  /// A Return in the search field.
  Future<void> searchInFull(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
  }

  /// Every note's place in the list, and the row that has the keys.
  Future<({double offset, String ring})> goSomewhere(
    WidgetTester tester,
  ) async {
    for (var i = 0; i < 14; i++) {
      await _press(tester, down);
    }
    final ring = _ringed(tester).single;
    expect(_offset(tester), greaterThan(0));
    return (offset: _offset(tester), ring: ring);
  }

  group('the field', () {
    testWidgets('is there over each notes list from its first frame and in '
        'one place, and over no other section', (tester) async {
      final seated = await pump(tester);
      final place = tester.getRect(_field);
      expect(place.size, const Size(200, 28));
      expect(place.right, wide.width - 12);
      expect(place.center.dy, AppBarMetrics.toolbarHeight / 2);

      for (final (section, page) in [
        (
          SeatedListHarness.folderPlace('training'),
          seated.folderPage('training'),
        ),
        (allNotesPlace, null),
        (recentPlace, null),
        (SeatedListHarness.folderPlace('money'), seated.folderPage('money')),
      ]) {
        unawaited(seated.shell.open(section, page: page));
        await tester.pump();
        expect(tester.getRect(_field), place, reason: '$section');
        await settle(tester);
        expect(tester.getRect(_field), place, reason: '$section');
      }
      await search(tester, 'warm');
      expect(tester.getRect(_field), place);

      unawaited(seated.shell.open(calendarPlace));
      await tester.pump();
      expect(_field, findsNothing);
      await settle(tester);
      await seated.openRoot(tester);
      expect(tester.getRect(_field), place);
    });

    testWidgets('is as wide as the detail can spare, with the sidebar or '
        'without', (tester) async {
      await pump(tester, surface: small);
      final place = tester.getRect(_field);
      expect(place.size, const Size(140, 28));
      expect(place.right, small.width - 12);

      Future<double> widthAt(double window, {bool isFolded = false}) async {
        tester.view.physicalSize = Size(window, 800);
        AppNavigator.shell!.isSidebarHidden.value = isFolded;
        await settle(tester);
        final width = tester.getSize(_field).width;
        final kept = tester.widgetList<ToolbarEnds>(find.byType(ToolbarEnds));
        expect(kept.last.trailing, width + 20);
        return width;
      }

      // The list beside it is 300 and the sidebar's zone 240, each with a line.
      expect(await widthAt(801), 140);
      expect(await widthAt(802), 141);
      expect(await widthAt(831), 170);
      expect(await widthAt(860), 199);
      expect(await widthAt(861), 200);
      expect(await widthAt(999), 200);
      expect(await widthAt(1000), 140);
      expect(await widthAt(1000, isFolded: true), 200);
      expect(await widthAt(1042), 140);
      expect(await widthAt(1043), 141);
      expect(await widthAt(1101), 199);
      expect(await widthAt(1102), 200);
      expect(await widthAt(1280, isFolded: true), 200);
    });

    testWidgets('keeps the keys and what is typed while its width changes', (
      tester,
    ) async {
      await pump(tester);
      await search(tester, 'warm');
      expect(hasKeys(tester), isTrue);
      for (final width in [1102.0, 1070.0, 1000.0, 999.0, 830.0, 700.0]) {
        tester.view.physicalSize = Size(width, 800);
        await settle(tester);
        expect(hasKeys(tester), isTrue, reason: '$width');
        final field = tester.widget<EditableText>(
          SeatedListHarness.searchField,
        );
        expect(field.controller.text, 'warm', reason: '$width');
      }
    });

    for (final textScale in [1.0, 2.0]) {
      for (final surface in [wide, small]) {
        for (final locale in AppLocalizations.supportedLocales) {
          testWidgets('says what it looks through, or one word where that has '
              'no room, uncut at ${surface.width.toInt()}, $textScale, '
              '${locale.languageCode}', (tester) async {
            await pump(
              tester,
              surface: surface,
              locale: locale,
              textScale: textScale,
            );
            final words = lookupAppLocalizations(locale);
            // At its narrowest it has 100 for a text, too little for any of
            // these in the larger size.
            final isWhole = surface == wide || textScale == 1;
            final hint = find.descendant(
              of: _field,
              matching: find.text(isWhole ? words.searchNotes : words.search),
            );
            final text = tester.renderObject<RenderParagraph>(
              find.descendant(of: hint, matching: find.byType(RichText)),
            );
            expect(
              text.getMaxIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(text.constraints.maxWidth),
            );
          });
        }
      }
    }

    testWidgets('has a button that empties it once there is something in it', (
      tester,
    ) async {
      await pump(tester);
      expect(_id(SemanticsIds.searchClear), findsNothing);
      await search(tester, 'warm');
      final button = tester.getRect(_id(SemanticsIds.searchClear));
      expect(button.size, const Size.square(28));
      expect(button.right, tester.getRect(_field).right);
      expect(find.byTooltip(l10n.clearSearch), findsOneWidget);
    });

    testWidgets('has a ring inside its edge while it has the keys', (
      tester,
    ) async {
      await pump(tester);
      bool isRinged() => tester
          .widgetList<DecoratedBox>(
            find.descendant(of: _field, matching: find.byType(DecoratedBox)),
          )
          .any(
            (box) =>
                box.position == DecorationPosition.foreground &&
                (box.decoration as BoxDecoration).border?.top.width ==
                    ShellMetrics.focusRingWidth,
          );
      expect(isRinged(), isFalse);
      await tester.tap(SeatedListHarness.searchField);
      await settle(tester);
      expect(isRinged(), isTrue);
    });

    testWidgets('has a caret that keeps clear of that ring at any zoom', (
      tester,
    ) async {
      await pump(tester, textScale: 2);
      await tester.tap(SeatedListHarness.searchField);
      await settle(tester);
      final text = tester
          .state<EditableTextState>(SeatedListHarness.searchField)
          .renderEditable;
      final caret = MatrixUtils.transformRect(
        text.getTransformTo(null),
        text.getLocalRectForCaret(const TextPosition(offset: 0)),
      );
      final inside = tester
          .getRect(_field)
          .deflate(ShellMetrics.focusRingWidth + 1);
      expect(caret.top, greaterThan(inside.top));
      expect(caret.bottom, lessThan(inside.bottom));
      expect(caret.height, greaterThan(20), reason: 'it grows with the text');
    });

    for (final surface in [wide, small]) {
      testWidgets('is kept clear of by the bar of whatever page is beneath it, '
          '${surface.width.toInt()} wide', (tester) async {
        final seated = await pump(tester, surface: surface);
        await seated.openFolder(tester, 'training');
        unawaited(
          seated.shell.open(
            SeatedListHarness.notePlace('s1', folderId: 'training'),
            page: _Barred('A note of a very long name indeed, ' * 4),
          ),
        );
        await settle(tester);
        seated.shell.cover(
          _Barred('A page over it of a long name, ' * 4),
          from: ShellColumn.detail,
        );
        await settle(tester);
        final field = tester.getRect(_field);
        for (final shown in ['the page over it', 'the note']) {
          final action = tester.getRect(find.byIcon(Icons.star));
          expect(action.right, lessThanOrEqualTo(field.left), reason: shown);
          await _goBack(tester);
        }
      });
    }
  });

  group('typing', () {
    testWidgets('leaves the list as it is until the answer is there, and what '
        'was found comes in one frame', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final gate = seated.library.searchGate = Completer<void>();
      await search(tester, 'warm');
      expect(_title(tester), 'Training');
      expect(find.byType(NoteRow), findsWidgets);

      gate.complete();
      // One frame at a time from the answer on: there is always one of them.
      for (var i = 0; i < 5; i++) {
        await tester.pump();
        final isFound = _results.evaluate().isNotEmpty;
        expect(find.byType(NoteRow).evaluate().isNotEmpty, !isFound);
        if (isFound) expect(_hits(tester), ['w1']);
      }
      expect(_hits(tester), ['w1']);
    });

    testWidgets('keeps what was found until the next answer is there', (
      tester,
    ) async {
      final seated = await pump(tester);
      await search(tester, 'warm');
      expect(_hits(tester), ['w1']);
      final gate = seated.library.searchGate = Completer<void>();
      await search(tester, 'january');
      expect(_hits(tester), ['w1']);
      gate.complete();
      await settle(tester);
      expect(_hits(tester), ['m1']);
    });

    testWidgets('keeps the keys in the field, whatever page comes or goes', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await tester.tap(SeatedListHarness.searchField);
      await settle(tester);
      expect(hasKeys(tester), isTrue);
      await search(tester, 'session');
      expect(hasKeys(tester), isTrue);
      // By no click of a row, which would take them to the list.
      unawaited(
        AppNavigator.toNoteEditor(
          tester.element(_results),
          folderId: 'training',
          noteId: 's45',
        ),
      );
      await settle(tester);
      expect(_shown(seated, ShellColumn.detail), ['s45']);
      expect(hasKeys(tester), isTrue);
      seated.shell.cover(const StubPage('over'), from: ShellColumn.detail);
      await settle(tester);
      expect(hasKeys(tester), isTrue);
      await seated.controller.leaveTop(ShellColumn.detail);
      await settle(tester);
      expect(hasKeys(tester), isTrue);
      await search(tester, 'nothing of the kind');
      expect(hasKeys(tester), isTrue);
    });

    testWidgets('ends a selection', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await SeatedListHarness.selectRow(tester, _row('s45'));
      expect(SeatedListHarness.pickedCount(tester), 1);
      await search(tester, 'w');
      expect(SeatedListHarness.pickedCount(tester), 1);
      await search(tester, 'wa');
      expect(seated.controller.picked, isNull);
      await _press(tester, escape);
      expect(SeatedListHarness.pickedCount(tester), isNull);
    });

    testWidgets('looks for nothing by a single letter, which leaves what is '
        'there; a Return does', (tester) async {
      final seated = await pump(tester, library: planned);
      await seated.openFolder(tester, 'training');
      await search(tester, 'p');
      expect(_results, findsNothing);
      expect(_title(tester), 'Training');

      await search(tester, 'planned');
      final hits = _hits(tester);
      expect(hits, hasLength(3));
      await search(tester, 'p');
      expect(_hits(tester), hits);
      expect(_text(tester), 'p');
      expect(seated.library.searches, ['quick planned']);

      await searchInFull(tester);
      expect(seated.library.searches.last, 'full p');
      expect(find.text(l10n.noSearchResults), findsOneWidget);

      await search(tester, '');
      expect(_results, findsNothing);
      await search(tester, 'p');
      await searchInFull(tester);
      expect(find.text(l10n.noSearchResults), findsOneWidget);
    });

    testWidgets('leaves what was there where the search comes to nothing', (
      tester,
    ) async {
      final seated = await pump(tester, library: planned);
      await seated.openFolder(tester, 'training');
      seated.library.failsSearches = true;
      await search(tester, 'planned');
      expect(_results, findsNothing);
      expect(_title(tester), 'Training');

      seated.library.failsSearches = false;
      await searchInFull(tester);
      final hits = _hits(tester);
      expect(hits, hasLength(3));

      seated.library.failsSearches = true;
      for (final ask in [
        () => search(tester, 'january'),
        () => searchInFull(tester),
      ]) {
        await ask();
        expect(_hits(tester), hits);
        expect(_marked(tester, hits.first), ['planned']);
      }

      seated.library.failsSearches = false;
      await search(tester, 'januar');
      expect(_hits(tester), ['m1']);
    });

    testWidgets('is answered by nothing once it was emptied again', (
      tester,
    ) async {
      final seated = await pump(tester);
      final gate = seated.library.searchGate = Completer<void>();
      await search(tester, 'warm');
      await search(tester, '');
      gate.complete();
      await settle(tester);
      expect(_results, findsNothing);
    });
  });

  group('what was found', () {
    testWidgets('has a bar with the number of it, and no button, way back or '
        'path', (tester) async {
      final seated = await pump(tester, library: planned);
      await seated.openFolder(tester, 'week');
      await search(tester, 'planned');
      expect(_title(tester), l10n.search);
      expect(_count(tester), '3 notes in all folders');
      final bar = find.descendant(of: _results, matching: find.byType(AppBar));
      expect(
        find.descendant(of: bar, matching: find.byType(IconButton)),
        findsNothing,
      );
      expect(_id(SemanticsIds.shellListBack), findsNothing);
      expect(_id(SemanticsIds.shellListPath), findsNothing);
      expect(
        tester.getRect(find.byType(ToolbarTitle)).left -
            tester.getRect(_id(SemanticsIds.shellList)).left,
        18,
      );
    });

    testWidgets('is said to be of all folders beside the one it is not '
        'narrowed to', (tester) async {
      final seated = await pump(tester, library: planned);
      await seated.openAllNotes(tester);
      await search(tester, 'planned');
      expect(_count(tester), '3 notes');

      await seated.openFolder(tester, 'winter');
      await search(tester, 'planned');
      expect(_count(tester), '3 notes in all folders');
      await tester.tap(_id(SemanticsIds.searchScopeFolder));
      await settle(tester);
      expect(_count(tester), '2 notes');
      await tester.tap(_id(SemanticsIds.searchScopeFolder));
      await settle(tester);
      expect(_count(tester), '3 notes in all folders');
      await search(tester, 'nothing of the kind');
      expect(_count(tester), l10n.noteCountLabel(0));
    });

    testWidgets('is a hundred notes at the most, and then said to be more', (
      tester,
    ) async {
      void add(NotesLibrary library, int i) => library
        ..addNote('n$i', 'Note $i', folderId: 'money')
        ..saveNote('n$i', preview: 'planned');
      final seated = await pump(
        tester,
        library: (library) {
          for (var i = 1; i < 100; i++) {
            add(library, i);
          }
        },
      );
      await search(tester, 'planned');
      expect(_count(tester), '99 notes');
      for (final last in [100, 101]) {
        add(seated.library, last);
        await searchInFull(tester);
        expect(_count(tester), '100+ notes');
      }
      await search(tester, 'planne');
      expect(_count(tester), '100+ notes');
      await _press(tester, down);
      await _press(tester, LogicalKeyboardKey.end);
      expect(_ringed(tester), ['n100']);
    });

    testWidgets('is a row of two lines a note, by where it was found', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..addNote('t1', 'Plate day', folderId: 'winter')
          ..saveNote('t1', preview: 'heavy singles')
          ..saveNote('m1', preview: 'A new place for the plate by the door'),
      );
      await search(tester, 'plate day');
      expect(_hits(tester), ['t1']);
      expect(find.byType(ContentSectionHeader), findsNothing);
      expect(_lines(tester, 't1'), [
        'Plate day',
        'Winter block',
        ' · heavy singles',
      ]);

      await search(tester, 'plate');
      expect(
        tester
            .widgetList<ContentSectionHeader>(find.byType(ContentSectionHeader))
            .map((header) => header.label),
        [l10n.titlesSection, l10n.inTextSection],
      );
      expect(
        tester.getRect(find.text(l10n.titlesSection.toUpperCase())).left -
            tester.getRect(_id(SemanticsIds.shellList)).left,
        18,
      );
      final lines = _lines(tester, 'm1');
      expect(lines, ['January', 'Money', ' · …ace for the plate by the door']);
      expect(_height(tester, 'm1'), 50);
      expect(seated.library.searches, ['quick plate day', 'quick plate']);
    });

    testWidgets('has each word marked wherever it is, and where that is past '
        'what a list has of a note its text is read for it', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..saveNote('w1', title: 'Sunday run', preview: 'With a meal, meals')
          ..saveNote('d1', preview: 'A meal on the first Sunday')
          ..saveNote('m1', preview: 'Milk and eggs')
          ..texts['m1'] =
              '${'Milk and eggs. ' * 20}Now for the meal of Sunday evening',
      );
      for (final ask in [
        () => search(tester, 'sunday meal'),
        () => searchInFull(tester),
      ]) {
        seated.library.textReads.clear();
        await ask();
        expect(_hits(tester), ['d1', 'w1', 'm1']);
        expect(_marked(tester, 'd1'), ['meal', 'Sunday']);
        expect(_marked(tester, 'w1'), ['Sunday', 'meal', 'meal']);
        expect(_marked(tester, 'm1'), ['meal', 'Sunday']);
        expect(
          _lines(tester, 'm1').last,
          startsWith(' · …Now for the meal of Sunday'),
        );
      }
    });

    testWidgets('says why the first were found while the texts of the last are '
        'still read', (tester) async {
      final gate = Completer<void>();
      final seated = await pump(
        tester,
        library: (library) {
          for (var i = 10; i < 30; i++) {
            library
              ..addNote('n$i', 'Note $i', folderId: 'money')
              ..texts['n$i'] = '${'row, ' * 50}then the plumber';
          }
          library.textGates['n20'] = gate;
        },
      );
      await search(tester, 'plumber');
      expect(seated.library.textReads, [for (var i = 10; i <= 20; i++) 'n$i']);
      expect(_marked(tester, 'n10'), ['plumber']);
      expect(_marked(tester, 'n19'), ['plumber']);
      expect(_marked(tester, 'n20'), isEmpty);
      gate.complete();
      await settle(tester);
      expect(_marked(tester, 'n20'), ['plumber']);
      expect(seated.library.textReads, hasLength(20));
    });

    testWidgets('has all but what cannot be read of a note, which is tried '
        'again with the next that is', (tester) async {
      final seated = await pump(
        tester,
        library: (library) {
          for (final id in ['d1', 'm1', 'w1']) {
            library.texts[id] = '${'row, ' * 50}then the plumber';
          }
          library.unreadableNotes.add('d1');
        },
      );
      await search(tester, 'plumber');
      expect(_hits(tester), ['d1', 'w1', 'm1']);
      expect(_marked(tester, 'd1'), isEmpty);
      expect(_lines(tester, 'd1').last, ' · squat, bench, row');
      expect(_marked(tester, 'w1'), ['plumber']);
      expect(_marked(tester, 'm1'), ['plumber']);

      seated.library.saveNote('d1', title: 'Rest');
      await settle(tester);
      expect(_lines(tester, 'd1').first, 'Deload');
      seated.library.unreadableNotes.clear();
      seated.library.retitle('m1', 'February');
      await settle(tester);
      expect(_lines(tester, 'm1').first, 'February');
      expect(_lines(tester, 'd1').first, 'Rest');
      expect(_marked(tester, 'd1'), ['plumber']);
    });

    testWidgets(
      'has a long title cut at its start where the word would be past '
      'its end',
      (tester) async {
        const long = 'A title that goes on for quite a while before its word';
        const short =
            'A word, and what else a title of some length may say of it';
        final semantics = tester.ensureSemantics();
        await pump(
          tester,
          library: (library) => library
            ..retitle('w1', long)
            ..retitle('m1', short),
        );
        await search(tester, 'word');
        expect(_lines(tester, 'w1').first, '…before its word');
        expect(_marked(tester, 'w1'), ['word']);
        expect(_drawn(tester, 'w1', 'word').didExceedMaxLines, isFalse);
        expect(_lines(tester, 'm1').first, short);
        expect(_marked(tester, 'm1'), ['word']);

        // The whole of it for a pointer and for a screen reader.
        expect(_tooltip(long), findsOneWidget);
        expect(_tooltip(short), findsNothing);
        expect(
          tester.getSemantics(_row('w1')).getSemanticsData().label,
          contains(long),
        );
        semantics.dispose();
      },
    );

    testWidgets('has the word of a long title in view at any zoom', (
      tester,
    ) async {
      await pump(
        tester,
        textScale: 2,
        library: (library) => library.retitle(
          'w1',
          'A title that goes on for quite a while, it is extraordinarily long',
        ),
      );
      await search(tester, 'extraordinarily');
      final title = _drawn(tester, 'w1', 'extraordinarily');
      final shown = title.text.toPlainText();
      expect(shown, startsWith('…'));
      final end = shown.indexOf('extraordinarily') + 'extraordinarily'.length;
      final last = title.getBoxesForSelection(
        TextSelection(baseOffset: end - 1, extentOffset: end),
      );
      expect(last.single.right, lessThanOrEqualTo(title.size.width));
    });

    testWidgets('has the folder\'s name on a third of the line at the most', (
      tester,
    ) async {
      await pump(
        tester,
        library: (library) => library.renameFolder(
          'money',
          'A folder of a name that has no end to it',
        ),
      );
      await search(tester, 'january');
      final folder = tester.getRect(
        find.descendant(
          of: _row('m1'),
          matching: find.textContaining('A folder of a name'),
        ),
      );
      final text = tester.getRect(
        find.descendant(of: _row('m1'), matching: find.textContaining('bench')),
      );
      expect(text.left, folder.right);
      expect(
        folder.width,
        closeTo((tester.getSize(_row('m1')).width - 2 * 18) / 3, 1),
      );
    });

    for (final scale in [1.4, 1.5, 2.0]) {
      testWidgets('has ${scale < 1.5 ? 'two' : 'three'} lines a row at a zoom '
          'of $scale', (tester) async {
        await pump(tester, textScale: scale);
        await search(tester, 'january');
        final row = _row('m1');
        final folder = tester.getRect(
          find.descendant(of: row, matching: find.text('Money')),
        );
        final text = tester.getRect(
          find.descendant(of: row, matching: find.textContaining('bench')),
        );
        if (scale < 1.5) {
          expect(text.left, folder.right);
        } else {
          expect(text.top, greaterThanOrEqualTo(folder.bottom));
          expect(text.left, folder.left);
        }
        if (scale == 2) expect(_height(tester, 'm1'), closeTo(119, 1));
      });
    }

    for (final brightness in Brightness.values) {
      testWidgets('has the hit marked in ${brightness.name}, on the open '
          'note\'s row too', (tester) async {
        await pump(tester, brightness: brightness);
        final colors = SeatedListHarness.themeOf(brightness).colorScheme;
        TextStyle hit() {
          late TextStyle style;
          tester
              .widget<Text>(
                find.descendant(
                  of: _row('w1'),
                  matching: find.textContaining('Warm-up'),
                ),
              )
              .textSpan!
              .visitChildren((span) {
                if (span is TextSpan && span.text == 'Warm') {
                  style = span.style!;
                }
                return true;
              });
          return style;
        }

        await search(tester, 'warm');
        final ground = colors.primary.withValues(alpha: 0.20);
        expect(hit().backgroundColor, ground);
        expect(hit().color, colors.onSurface);
        await _click(tester, 'w1');
        expect(hit().backgroundColor, ground);
        expect(hit().color, colors.onSecondaryContainer);
      });
    }

    testWidgets('stays as a note of it opens beside it, whose row is marked', (
      tester,
    ) async {
      final seated = await pump(tester, library: planned);
      await search(tester, 'planned');
      final hits = _hits(tester);
      await _click(tester, 'm1');
      expect(_shown(seated, ShellColumn.detail), ['m1']);
      expect(_hits(tester), hits);
      expect(_filled(tester), ['m1']);
      expect(hasKeys(tester), isFalse);

      // The one after it, over the first.
      await _click(tester, 'w1');
      expect(_shown(seated, ShellColumn.detail), ['w1']);
      expect(_filled(tester), ['w1']);
    });

    testWidgets('has the menu of a note\'s row, but nothing that picks', (
      tester,
    ) async {
      final seated = await pump(tester);
      await search(tester, 'january');
      await SeatedListHarness.openRowMenu(tester, _row('m1'));
      expect(_id(SemanticsIds.rowActionSelect), findsNothing);
      await tester.tap(_id(SemanticsIds.rowActionDelete));
      await settle(tester);
      await tester.tap(find.text(l10n.delete).last);
      await settle(tester);
      expect(seated.library.acts, ['delete m1']);
    });

    testWidgets('is said to be nothing, with the strip above it', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await search(tester, 'nothing of the kind');
      final form = tester.widget<ColumnEmptyState>(
        find.descendant(of: _results, matching: find.byType(ColumnEmptyState)),
      );
      expect(form.icon, Icons.search_off_rounded);
      expect(form.text, l10n.noSearchResults);
      expect(find.byType(SearchScopeStrip), findsOneWidget);
    });

    testWidgets('says that the index is behind for as long as it is', (
      tester,
    ) async {
      final seated = await pump(tester);
      final gate = seated.library.indexGate = Completer<void>();
      await search(tester, 'warm');
      expect(find.byType(SearchIndexingNotice), findsNothing);
      await searchInFull(tester);
      final list = tester.getRect(find.byType(CustomScrollView));
      final notice = tester.getRect(find.text(l10n.searchStillIndexing));
      expect(notice.left - list.left, 18);
      // As far from the bar as a first row would be, and a group's room from
      // the row that is.
      expect(notice.top - list.top, ShellMetrics.listTopPadding);
      expect(
        tester.getRect(_row('w1')).top - notice.bottom,
        RowMetrics.groupGap,
      );
      await search(tester, 'nothing of the kind');
      await searchInFull(tester);
      expect(
        tester.getRect(find.text(l10n.searchStillIndexing)).top,
        notice.top,
      );
      await search(tester, 'warm');
      await searchInFull(tester);
      seated.library.indexGate = null;
      gate.complete();
      await settle(tester);
      expect(find.byType(SearchIndexingNotice), findsNothing);
      expect(_hits(tester), ['w1']);
    });

    testWidgets('is from its top for another query, and where it was for more '
        'of the same', (tester) async {
      final seated = await pump(tester);
      final gate = seated.library.indexGate = Completer<void>();
      await search(tester, 'session');
      await searchInFull(tester);
      await _wheel(tester, 200);
      expect(_offset(tester), 200);
      seated.library.indexGate = null;
      gate.complete();
      await settle(tester);
      expect(seated.library.searches.last, 'full session');
      expect(_offset(tester), 200);
      await search(tester, 'session ');
      await search(tester, 'sessio');
      expect(_offset(tester), 0);
    });
  });

  group('the scope', () {
    testWidgets('is all notes, narrowed to the folder the search began in and '
        'let go again', (tester) async {
      final seated = await pump(tester, library: planned);
      await seated.openFolder(tester, 'training');
      await search(tester, 'planned');
      expect(_hits(tester).toSet(), {'d1', 'm1', 'w1'});

      final chip = _id(SemanticsIds.searchScopeFolder);
      final width = tester.getSize(chip).width;
      expect(
        find.descendant(of: chip, matching: find.text('Training')),
        findsOneWidget,
      );
      expect(_tooltip('${l10n.searchInFolder}: Training'), findsOne);
      await tester.tap(chip);
      await settle(tester);
      // With the ones in the folders below it.
      expect(_hits(tester).toSet(), {'d1', 'w1'});
      expect(tester.getSize(chip).width, width);

      // For as long as the search lasts.
      await search(tester, 'january');
      expect(_hits(tester), isEmpty);
      await tester.tap(chip);
      await settle(tester);
      expect(_hits(tester), ['m1']);
      await tester.tap(chip);
      await settle(tester);
      expect(_hits(tester), isEmpty);

      await search(tester, '');
      await search(tester, 'january');
      expect(_hits(tester), ['m1']);
    });

    testWidgets('has no chip where the search began in no folder', (
      tester,
    ) async {
      final seated = await pump(tester);
      for (final open in [
        seated.openRoot,
        seated.openAllNotes,
        seated.openRecent,
      ]) {
        await open(tester);
        await search(tester, 'warm');
        expect(_hits(tester), ['w1']);
        expect(find.byType(SearchScopeStrip), findsNothing);
      }
    });

    testWidgets('is filtered by the colours there are', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..saveNote('d1', preview: 'planned')
          ..saveNote('m1', preview: 'planned', label: ItemLabel.red)
          ..saveNote('w1', preview: 'planned', label: ItemLabel.blue),
      );
      await seated.openAllNotes(tester);
      await search(tester, 'planned');
      expect(_id(SemanticsIds.searchScopeFolder), findsNothing);
      final dots = find.descendant(
        of: find.byType(SearchScopeStrip),
        matching: find.byType(SearchLabelDot),
      );
      expect(dots, findsNWidgets(2));
      Finder dot(ItemLabel label) => _tooltip(label.displayName(l10n));
      expect(tester.getSize(dot(ItemLabel.red)), const Size.square(28));
      // Under the text of the bar, by the air that its target has round it.
      expect(
        tester.getRect(_dot(ItemLabel.red)).left,
        tester.getRect(find.byType(ToolbarTitle)).left,
      );
      await tester.tap(dot(ItemLabel.red));
      await settle(tester);
      expect(_hits(tester), ['m1']);
      await tester.tap(dot(ItemLabel.blue));
      await settle(tester);
      expect(_hits(tester).toSet(), {'m1', 'w1'});
      await tester.tap(dot(ItemLabel.red));
      await settle(tester);
      expect(_hits(tester), ['w1']);
    });

    testWidgets('has a chip of half the strip at the most, and dots that a '
        'wheel scrolls to', (tester) async {
      final seated = await pump(
        tester,
        surface: small,
        textScale: 2,
        library: (library) {
          library.renameFolder('money', 'A folder of a name with no end');
          for (final (i, label) in ItemLabel.assignable.indexed) {
            library
              ..addNote('c$i', 'Colour $i', folderId: 'money')
              ..saveNote('c$i', label: label);
          }
        },
      );
      await seated.openFolder(tester, 'money');
      await search(tester, 'colour');
      final strip = tester.getRect(find.byType(SearchScopeStrip));
      final chip = tester.getRect(_id(SemanticsIds.searchScopeFolder));
      expect(chip.left - strip.left, 18);
      expect(chip.width, closeTo((strip.width - 36) / 2, 1));
      expect(strip.height, greaterThanOrEqualTo(36));

      // It turns up and down, and has no other way to them.
      final last = _dot(ItemLabel.assignable.last);
      expect(tester.getRect(last).left, greaterThan(strip.right));
      for (final (by, isAtEnd) in [(400.0, true), (-400.0, false)]) {
        await tester.sendEventToBinding(
          PointerScrollEvent(
            position: strip.center,
            scrollDelta: Offset(0, by),
          ),
        );
        await settle(tester);
        expect(tester.getRect(last).right < strip.right, isAtEnd);
        expect(_offset(tester), 0);
      }
      expect(tester.getRect(_id(SemanticsIds.searchScopeFolder)), chip);
    });
  });

  group('the end', () {
    final ends =
        <String, ({Future<void> Function(WidgetTester) end, bool keys})>{
          'Escape in the field': (
            end: (tester) => _press(tester, escape),
            keys: false,
          ),
          'Escape in what was found': (
            end: (tester) async {
              await _click(tester, 'w1');
              await _press(tester, escape);
            },
            keys: false,
          ),
          'the way back': (end: _goBack, keys: false),
          'the clear button': (
            end: (tester) async {
              await tester.tap(_id(SemanticsIds.searchClear));
              await settle(tester);
            },
            keys: true,
          ),
          'the field emptied by hand': (
            end: (tester) async {
              await tester.enterText(SeatedListHarness.searchField, '');
              await settle(tester);
            },
            keys: true,
          ),
        };
    for (final MapEntry(key: name, value: (:end, :keys)) in ends.entries) {
      testWidgets('by $name has the list back as it was, with the keys '
          '${keys ? 'still in the field' : 'in it'}', (tester) async {
        final seated = await pump(tester);
        await seated.openFolder(tester, 'training');
        final (:offset, :ring) = await goSomewhere(tester);
        seated.library.forgetReads();
        await search(tester, 'warm');
        expect(_hits(tester), ['w1']);
        await end(tester);

        expect(_results, findsNothing);
        expect(_title(tester), 'Training');
        expect(_text(tester), isEmpty);
        expect(_offset(tester), offset);
        expect(seated.library.folderReads, isEmpty);
        expect(seated.library.noteReads.where((r) => r.folderId != null), []);
        expect(hasKeys(tester), keys);
        if (keys) return;
        await _press(tester, LogicalKeyboardKey.arrowLeft);
        expect(_ringed(tester), [ring]);
        expect(_offset(tester), offset);
      });
    }

    testWidgets('by a section picked in the sidebar or a folder opened from '
        'anywhere empties the field', (tester) async {
      final seated = await pump(tester);
      final ends = <String, Future<void> Function(Element page)>{
        'another section': (_) => seated.openFolder(tester, 'money'),
        'its own section again': (_) async => unawaited(
          seated.shell.open(SeatedListHarness.folderPlace('training')),
        ),
        'the calendar': (_) async =>
            unawaited(seated.shell.open(calendarPlace)),
        'a folder over it': (page) async => unawaited(
          AppNavigator.toFolder(page, folderId: 'week', title: 'Week 1'),
        ),
      };
      for (final MapEntry(key: name, value: end) in ends.entries) {
        final page = await seated.openFolder(tester, 'training');
        await search(tester, 'warm');
        expect(_results, findsOneWidget, reason: name);
        await end(page);
        await settle(tester);
        expect(_results, findsNothing, reason: name);
        await seated.openRoot(tester);
        expect(_text(tester), isEmpty, reason: name);
      }
    });

    testWidgets('by a section picked before the first answer is one too', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final gate = seated.library.searchGate = Completer<void>();
      await search(tester, 'warm');
      await seated.openFolder(tester, 'money');
      gate.complete();
      await settle(tester);
      expect(_results, findsNothing);
      expect(_text(tester), isEmpty);
      expect(_title(tester), 'Money');
    });

    testWidgets('by the folder that is there already asked for once more '
        'before the first answer is one too', (tester) async {
      final seated = await pump(tester);
      final page = await seated.openFolder(tester, 'training');
      Future<void> openWeek(Element from) async {
        unawaited(
          AppNavigator.toFolder(from, folderId: 'week', title: 'Week 1'),
        );
        await settle(tester);
      }

      await openWeek(page);
      expect(_title(tester), 'Week 1');
      final gate = seated.library.searchGate = Completer<void>();
      await search(tester, 'warm');
      await openWeek(tester.element(find.text('Deload')));
      gate.complete();
      await settle(tester);
      expect(_results, findsNothing);
      expect(_text(tester), isEmpty);
      expect(_title(tester), 'Week 1');
    });

    testWidgets('by the folder it began in going leaves what was found, and '
        'the next search begins in the one beneath', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..addFolder('hers', 'Hers', parentId: 'winter', fromPartner: true)
          ..addNote('h1', 'Her note', folderId: 'hers', fromPartner: true)
          ..texts['m1'] = 'Paid. #rent for the month',
      );
      final page = await seated.openFolder(tester, 'winter');
      unawaited(AppNavigator.toFolder(page, folderId: 'hers', title: 'Hers'));
      await settle(tester);
      await search(tester, 'warm');
      seated.library.partnerTakesBack('hers');
      await settle(tester);
      expect(_hits(tester), ['w1']);
      expect(find.byType(SearchScopeStrip), findsNothing);

      unawaited(
        AppNavigator.toSearch(tester.element(_results), query: '#rent'),
      );
      await settle(tester);
      expect(_hits(tester), ['m1']);
      final chip = _id(SemanticsIds.searchScopeFolder);
      expect(
        find.descendant(of: chip, matching: find.text('Winter block')),
        findsOneWidget,
      );
      await _press(tester, escape);
      expect(_title(tester), 'Winter block');
    });

    testWidgets('was there already for an Escape in an empty field, which '
        'gives the keys to the list', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final (:offset, :ring) = await goSomewhere(tester);
      await tester.tap(SeatedListHarness.searchField);
      await settle(tester);
      expect(hasKeys(tester), isTrue);
      await _press(tester, escape);
      expect(hasKeys(tester), isFalse);
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      expect(_ringed(tester), [ring]);
      expect(_offset(tester), offset);
    });
  });

  group('a tag tapped in a note', () {
    void tagged(NotesLibrary library) => library
      ..texts['m1'] = 'Paid. #rent for the month'
      ..texts['d1'] = 'Light. #legs only';

    Future<void> tap(WidgetTester tester, Element from, String tag) async {
      unawaited(AppNavigator.toSearch(from, query: tag));
      await settle(tester);
    }

    testWidgets('is searched for in full and in all notes, beside the note', (
      tester,
    ) async {
      final seated = await pump(tester, library: tagged);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's45');
      final note = tester.element(
        find.byWidget(
          seated.controller.stackOf(ShellColumn.detail).single.page,
        ),
      );
      await tap(tester, note, '#rent');
      expect(_text(tester), '#rent');
      expect(seated.library.searches, ['full #rent']);
      expect(_hits(tester), ['m1']);
      expect(_shown(seated, ShellColumn.detail), ['s45']);
      expect(_pagesOverWindow(), 0);

      // The second in the place of the first, whatever that was narrowed to.
      await tester.tap(_id(SemanticsIds.searchScopeFolder));
      await settle(tester);
      expect(_hits(tester), isEmpty);
      await tap(tester, note, '#legs');
      expect(_text(tester), '#legs');
      expect(_hits(tester), ['d1']);
      await tap(tester, note, '#rent');
      expect(_hits(tester), ['m1']);
    });

    testWidgets('has All notes open where there is no list', (tester) async {
      final seated = await pump(tester, library: tagged);
      unawaited(
        seated.shell.open(calendarPlace, page: const StubPage('calendar')),
      );
      await settle(tester);
      expect(_field, findsNothing);
      await tap(tester, tester.element(find.text('page calendar')), '#legs');
      expect(seated.controller.section, allNotesPlace);
      expect(_text(tester), '#legs');
      expect(_hits(tester), ['d1']);
      expect(hasKeys(tester), isTrue);
      expect(_pagesOverWindow(), 0);
    });

    testWidgets('leaves the keys in the note, which stays beside what is '
        'found', (tester) async {
      final seated = await pump(tester, library: tagged);
      await seated.openFolder(tester, 'training');
      unawaited(
        seated.shell.open(
          SeatedListHarness.notePlace('s1', folderId: 'training'),
          page: const _Barred('A note'),
        ),
      );
      await settle(tester);
      final star = tester.element(find.byIcon(Icons.star));
      final keys = Focus.of(star)..requestFocus();
      for (final (tag, hit) in [('#rent', 'm1'), ('#legs', 'd1')]) {
        await tap(tester, star, tag);
        expect(_hits(tester), [hit]);
        expect(keys.hasPrimaryFocus, isTrue);
      }
    });

    group('in one that lies over the window', () {
      /// Opens a note there, from the training folder or from a section that
      /// has no list, and answers a place in it.
      Future<Element> openOver(
        WidgetTester tester,
        SeatedListHarness seated, {
        bool hasList = true,
      }) async {
        final Element from;
        if (hasList) {
          from = await seated.openFolder(tester, 'training');
        } else {
          unawaited(
            seated.shell.open(calendarPlace, page: const StubPage('calendar')),
          );
          await settle(tester);
          from = tester.element(find.text('page calendar'));
        }
        unawaited(
          AppNavigator.toNoteEditor(from, folderId: 'training', noteId: 's45'),
        );
        await settle(tester);
        expect(_pagesOverWindow(), 1);
        return tester.element(find.byType(Scaffold).last);
      }

      for (final hasList in [true, false]) {
        testWidgets('has that go, and the keys in the field, over a section '
            '${hasList ? 'with a list' : 'without one'}', (tester) async {
          final seated = await pump(tester, library: tagged, seatsNotes: false);
          final note = await openOver(tester, seated, hasList: hasList);
          await tap(tester, note, '#legs');
          await settle(tester);
          expect(_pagesOverWindow(), 0);
          expect(
            seated.controller.section,
            hasList ? SeatedListHarness.folderPlace('training') : allNotesPlace,
          );
          expect(_hits(tester), ['d1']);
          expect(hasKeys(tester), isTrue);
        });
      }

      testWidgets('has what was typed there last written before it goes', (
        tester,
      ) async {
        final seated = await pump(tester, library: tagged, seatsNotes: false);
        final note = await openOver(tester, seated);
        final written = Completer<void>();
        GetIt.I<UnsavedWorkRegistry>().register(() => written.future);
        await tap(tester, note, '#legs');
        expect(_pagesOverWindow(), 1);
        expect(seated.library.searches, isEmpty);
        written.complete();
        await settle(tester);
        await settle(tester);
        expect(_pagesOverWindow(), 0);
        expect(_hits(tester), ['d1']);
      });

      testWidgets('is searched for no more once something lies over the note', (
        tester,
      ) async {
        final seated = await pump(tester, library: tagged, seatsNotes: false);
        final note = await openOver(tester, seated);
        final written = Completer<void>();
        GetIt.I<UnsavedWorkRegistry>().register(() => written.future);
        await tap(tester, note, '#legs');
        unawaited(
          showDialog<void>(
            context: note,
            builder: (_) => const Dialog(child: Text('a question')),
          ),
        );
        await settle(tester);
        written.complete();
        await settle(tester);
        expect(find.text('a question'), findsOneWidget);
        expect(_pagesOverWindow(), 1);
        expect(seated.library.searches, isEmpty);
      });
    });
  });

  group('the keys', () {
    testWidgets('go from the field to the first of what was found, and over it '
        'back to the field', (tester) async {
      final seated = await pump(tester, library: planned);
      await search(tester, 'planned');
      final hits = _hits(tester);
      await _press(tester, down);
      expect(hasKeys(tester), isFalse);
      expect(_ringed(tester), [hits.first]);
      await _press(tester, down);
      expect(_ringed(tester), [hits[1]]);
      await _press(tester, up);
      expect(_ringed(tester), [hits.first]);

      // Held down it stops there.
      await tester.sendKeyRepeatEvent(up);
      await settle(tester);
      expect(_ringed(tester), [hits.first]);
      await _press(tester, up);
      expect(hasKeys(tester), isTrue);
      expect(_ringed(tester), isEmpty);
      expect(_hits(tester), hits);
      expect(_shown(seated, ShellColumn.detail), isEmpty);
    });

    testWidgets('stay in the field where nothing is to go to', (tester) async {
      await pump(tester);
      await tester.tap(SeatedListHarness.searchField);
      await settle(tester);
      await _press(tester, down);
      expect(hasKeys(tester), isTrue);
      await search(tester, 'nothing of the kind');
      await _press(tester, down);
      expect(hasKeys(tester), isTrue);
    });

    testWidgets('are the list\'s in what was found, but for those that pick', (
      tester,
    ) async {
      final seated = await pump(tester, library: planned);
      await search(tester, 'planned');
      final hits = _hits(tester);
      await _press(tester, down);
      await _press(tester, LogicalKeyboardKey.end);
      expect(_ringed(tester), [hits.last]);
      await _press(tester, LogicalKeyboardKey.home);
      expect(_ringed(tester), [hits.first]);

      await _press(tester, enter);
      expect(_shown(seated, ShellColumn.detail), [hits.first]);
      expect(_filled(tester), [hits.first]);
      await _press(tester, down);
      expect(_ringed(tester), [hits[1]]);

      await _press(tester, down, held: LogicalKeyboardKey.shiftLeft);
      await _press(tester, LogicalKeyboardKey.keyA, held: command);
      expect(seated.controller.picked, isNull);
      expect(_ringed(tester), [hits[1]]);

      await _press(tester, enter, held: LogicalKeyboardKey.controlLeft);
      expect(_id(SemanticsIds.rowActionDelete), findsOneWidget);
      await _press(tester, escape);
      expect(_results, findsOneWidget);

      await _press(tester, LogicalKeyboardKey.backspace, held: command);
      expect(seated.library.acts, isEmpty);
      await tester.tap(find.text(l10n.delete).last);
      await settle(tester);
      expect(seated.library.acts, ['delete ${hits[1]}']);
      expect(_hits(tester), hits.where((id) => id != hits[1]));
      // The click on Delete took the ring away, and no key goes on from it.
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      expect(_ringed(tester), [hits[2]]);

      await _press(tester, escape);
      expect(_results, findsNothing);
      expect(hasKeys(tester), isFalse);
    });

    testWidgets('search in full by a Return, and stay in the field', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) => library.texts['m1'] = 'Lifted 90 kg',
      );
      // Two letters find a word of a title alone until then.
      await search(tester, 'kg');
      expect(_hits(tester), isEmpty);
      await searchInFull(tester);
      expect(seated.library.searches, ['quick kg', 'full kg']);
      expect(_hits(tester), ['m1']);
      expect(hasKeys(tester), isTrue);
    });

    testWidgets('go by a Tab to the first stop of what was found, and on', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) => library.saveNote('w1', label: ItemLabel.red),
      );
      bool isIn(Finder of) {
        final at = FocusManager.instance.primaryFocus?.context;
        final element = tester.element(of);
        var isBelow = false;
        at?.visitAncestorElements((above) {
          isBelow = isBelow || identical(above, element);
          return !isBelow;
        });
        return isBelow;
      }

      await seated.openFolder(tester, 'training');
      await search(tester, 'warm');
      for (final control in [
        _id(SemanticsIds.searchScopeFolder),
        _tooltip(l10n.labelRed),
      ]) {
        await _press(tester, LogicalKeyboardKey.tab);
        expect(isIn(control), isTrue);
        // Said by the ring alone, for a fill says that it is on.
        final ink = find.descendant(
          of: control,
          matching: find.byType(InkWell),
        );
        expect(tester.widget<InkWell>(ink).focusColor, Colors.transparent);
      }
      await _press(tester, LogicalKeyboardKey.tab);
      expect(_ringed(tester), ['w1']);

      // With no search on it is the last stop of the window.
      await seated.openFolder(tester, 'money');
      await tester.tap(SeatedListHarness.searchField);
      await settle(tester);
      await _press(tester, LogicalKeyboardKey.tab);
      expect(isIn(find.byType(AppSidebar)), isTrue);
    });
  });

  group('Search All Notes', () {
    bool isOn() =>
        AppCommands.instance
            .bindingOf(AppCommandId.searchAllNotes)
            ?.read()
            .isEnabled ??
        false;

    Future<void> ask(WidgetTester tester) async {
      AppCommands.instance.invoke(AppCommandId.searchAllNotes);
      await settle(tester);
    }

    TextSelection selected(WidgetTester tester) => tester
        .widget<EditableText>(SeatedListHarness.searchField)
        .controller
        .selection;

    testWidgets('has the keys in the field with its text selected, and the '
        'section as it is', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await search(tester, 'warm');
      const all = TextSelection(baseOffset: 0, extentOffset: 4);
      await ask(tester);
      expect(selected(tester), all);
      await _click(tester, 'w1');
      expect(hasKeys(tester), isFalse);
      await ask(tester);
      expect(hasKeys(tester), isTrue);
      expect(selected(tester), all);
      expect(_hits(tester), ['w1']);
      await _press(tester, escape);
      expect(_title(tester), 'Training');
    });

    testWidgets('opens All notes from a section without a list, once the page '
        'there lets go', (tester) async {
      final seated = await pump(tester);
      for (final mayGo in [false, true]) {
        unawaited(
          seated.shell.open(calendarPlace, page: const StubPage('calendar')),
        );
        await settle(tester);
        var isClean = false;
        final answer = Completer<bool>();
        PageSeat.of(
          tester.element(find.text('page calendar')),
        )!.guard(isClean: () => isClean, ask: (_) => answer.future);
        await ask(tester);
        expect(_field, findsNothing);
        isClean = mayGo;
        answer.complete(mayGo);
        await settle(tester);
        if (!mayGo) {
          expect(_field, findsNothing);
          // What was not opened then is not owed to the list opened next.
          isClean = true;
          await seated.openRoot(tester);
          expect(hasKeys(tester), isFalse);
        }
      }
      expect(_title(tester), l10n.allNotes);
      expect(hasKeys(tester), isTrue);
    });

    testWidgets('has a page over a list of notes go, and does nothing where '
        'that stays', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      for (final mayGo in [false, true]) {
        unawaited(
          AppNavigator.rootPush<void>(
            const StubPage('over'),
            kind: UnstampedPage.occurrence,
            from: ShellColumn.detail,
          ),
        );
        await settle(tester);
        expect(_field, findsNothing);
        var isClean = false;
        final release = PageSeat.of(
          tester.element(find.text('page over')),
        )!.guard(isClean: () => isClean, ask: (_) async => isClean = mayGo);
        await ask(tester);
        expect(_field, mayGo ? findsOneWidget : findsNothing);
        release();
        if (!mayGo) {
          // What was not asked for then is not owed to the field's return.
          expect(await AppNavigator.goBack(), isTrue);
          await settle(tester);
        }
        expect(_field, findsOneWidget);
        expect(hasKeys(tester), mayGo);
      }
      expect(_title(tester), 'Training');
    });

    testWidgets('is off under a dialog and under a page over the window', (
      tester,
    ) async {
      final seated = await pump(tester, seatsNotes: false);
      await seated.openFolder(tester, 'training');
      expect(isOn(), isTrue);
      await tester.tap(_id(SemanticsIds.createFolder));
      await settle(tester);
      expect(isOn(), isFalse);
      await tester.tap(find.text(l10n.cancel));
      await settle(tester);
      expect(isOn(), isTrue);
      await _click(tester, 's45');
      expect(_pagesOverWindow(), 1);
      expect(isOn(), isFalse);
    });

    testWidgets('has a sidebar that lies over the content go', (tester) async {
      await pump(tester, surface: small);
      await tester.tap(_id(SemanticsIds.shellSidebarShow));
      await settle(tester);
      await ask(tester);
      expect(hasKeys(tester), isTrue);
      // The field's, where the sidebar would have had it first.
      await _press(tester, escape);
      expect(hasKeys(tester), isFalse);
    });
  });

  group('a hit', () {
    testWidgets('follows its note, and no other row moves', (tester) async {
      final seated = await pump(tester, library: planned);
      final library = seated.library;
      await search(tester, 'planned');
      final hits = _hits(tester);
      expect(hits.toSet(), {'d1', 'm1', 'w1'});
      expect(library.singleReads, isEmpty);

      library.saveNote('d1', title: 'Rest', preview: 'nothing left of it');
      await settle(tester);
      expect(_lines(tester, 'd1'), ['Rest', 'Week 1', ' · nothing left of it']);
      library.retitle('m1', 'February');
      await settle(tester);
      expect(_lines(tester, 'm1').first, 'February');
      library.saveNote('w1', label: ItemLabel.red);
      await settle(tester);
      expect(
        tester
            .widget<SearchHitRow>(
              find.ancestor(
                of: _row('w1'),
                matching: find.byType(SearchHitRow),
              ),
            )
            .hit
            .metadata
            .label,
        ItemLabel.red,
      );
      library.moveNote('w1', to: 'money');
      await settle(tester);
      expect(_lines(tester, 'w1')[1], 'Money');
      // One that it would find now does not come.
      library.saveNote('s1', preview: 'planned');
      await settle(tester);
      expect(_hits(tester), hits);
      expect(library.singleReads, ['d1', 'm1', 'w1', 'w1']);
      expect(library.searches, ['quick planned']);
    });

    testWidgets('has what was found in the whole of a note from there again', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) => library.texts['m1'] = 'Paid the plumber',
      );
      await search(tester, 'plumber');
      await searchInFull(tester);
      expect(_lines(tester, 'm1').last, ' · Paid the plumber');
      seated.library
        ..texts['m1'] = 'Paid nobody. The plumber is late'
        ..saveNote('m1');
      await settle(tester);
      expect(_lines(tester, 'm1').last, ' · …nobody. The plumber is late');
    });

    testWidgets('goes with its note at once, and the row after it has the '
        'keys', (tester) async {
      final seated = await pump(tester, library: planned);
      await search(tester, 'planned');
      final hits = _hits(tester);
      await _press(tester, down);
      expect(_ringed(tester), [hits.first]);
      seated.library.removeNote(hits.first);
      // The word of it, and the frame.
      await tester.pump();
      await tester.pump();
      expect(_hits(tester), hits.skip(1));
      expect(
        tester.widget<ToolbarTitle>(find.byType(ToolbarTitle)).subtitle,
        l10n.noteCountLabel(2),
      );
      await tester.pump();
      expect(_ringed(tester), [hits[1]]);
    });

    testWidgets('that has left is deleted by nothing that was asked of it', (
      tester,
    ) async {
      final seated = await pump(tester, library: planned);
      await search(tester, 'planned');
      final hits = _hits(tester);
      await _press(tester, down);
      await _press(tester, LogicalKeyboardKey.backspace, held: command);
      seated.library.removeNote(hits.first);
      await settle(tester);
      await tester.tap(find.text(l10n.delete).last);
      await settle(tester);
      expect(seated.library.acts, isEmpty);
      expect(_hits(tester), hits.skip(1));
    });

    testWidgets('is as its note is now where that was written while the answer '
        'was on its way', (tester) async {
      final seated = await pump(tester, library: planned);
      final gate = seated.library.searchGate = Completer<void>();
      await search(tester, 'planned');
      seated.library
        ..retitle('m1', 'February')
        ..removeNote('d1');
      await settle(tester);
      gate.complete();
      await settle(tester);
      expect(_hits(tester).toSet(), {'m1', 'w1'});
      expect(_lines(tester, 'm1').first, 'February');
    });

    testWidgets('is as its note is now where that was written while the search '
        'ran again by itself, the index being there', (tester) async {
      final seated = await pump(tester, library: planned);
      final library = seated.library;
      final index = library.indexGate = Completer<void>();
      await search(tester, 'planned');
      await searchInFull(tester);
      expect(find.byType(SearchIndexingNotice), findsOneWidget);

      final gate = library.searchGate = Completer<void>();
      library.indexGate = null;
      index.complete();
      await settle(tester);
      expect(library.searches.skip(2), everyElement('full planned'));
      expect(library.searches.length, greaterThan(2));
      library.retitle('m1', 'February');
      await settle(tester);
      expect(_lines(tester, 'm1').first, 'February');
      gate.complete();
      await settle(tester);
      expect(find.byType(SearchIndexingNotice), findsNothing);
      expect(_lines(tester, 'm1').first, 'February');
    });

    testWidgets('has its folder by the name that one has now, and so has the '
        'chip', (tester) async {
      final seated = await pump(tester, library: planned);
      await seated.openFolder(tester, 'winter');
      await search(tester, 'planned');
      seated.library.renameFolder('winter', 'Summer');
      await settle(tester);
      expect(_lines(tester, 'w1')[1], 'Summer');
      final chip = _id(SemanticsIds.searchScopeFolder);
      expect(
        find.descendant(of: chip, matching: find.text('Summer')),
        findsOneWidget,
      );
      await tester.tap(chip);
      await settle(tester);
      expect(_hits(tester).toSet(), {'d1', 'w1'});
    });

    testWidgets('is found anew once another note is open', (tester) async {
      final seated = await pump(tester, library: planned);
      await search(tester, 'planned');
      final hits = _hits(tester);
      seated.library
        ..saveNote(hits[0], preview: 'done')
        ..saveNote('s1', preview: 'planned');
      await settle(tester);
      expect(_hits(tester), hits);
      await _click(tester, hits[1]);
      expect(seated.library.searches, ['quick planned', 'quick planned']);
      expect(_hits(tester).toSet(), {hits[1], hits[2], 's1'});
      expect(_filled(tester), [hits[1]]);
    });

    testWidgets('is found anew by what was asked last, and as that was asked', (
      tester,
    ) async {
      final seated = await pump(tester, library: planned);
      final library = seated.library;
      await search(tester, 'planned');
      final gate = library.searchGate = Completer<void>();
      await searchInFull(tester);
      await _click(tester, 'm1');
      gate.complete();
      library.searchGate = null;
      await settle(tester);
      expect(library.searches, [
        'quick planned',
        'full planned',
        'full planned',
      ]);

      // What is typed is asked for once nothing more is, for a moment.
      await tester.enterText(SeatedListHarness.searchField, 'january');
      await tester.pump(const Duration(milliseconds: 50));
      await _click(tester, 'w1');
      expect(library.searches.last, 'quick january');
      expect(_hits(tester), ['m1']);
    });

    testWidgets('keeps what was read of its text as it is found anew', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) {
          for (final id in ['d1', 'm1', 'w1']) {
            library.texts[id] = '${'row, ' * 50}then the plumber';
          }
        },
      );
      final library = seated.library;
      await search(tester, 'plumber');
      expect(library.textReads, ['d1', 'w1', 'm1']);

      library.textReads.clear();
      library.texts['m1'] = '${'row, ' * 50}now the plumber';
      library.saveNote('m1');
      await tester.tap(_row('w1'), kind: PointerDeviceKind.mouse);
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        for (final id in ['d1', 'm1', 'w1']) {
          expect(_marked(tester, id), ['plumber']);
        }
      }
      expect(library.searches, ['quick plumber', 'quick plumber']);
      expect(_lines(tester, 'm1').last, contains('now the plumber'));
      expect(library.textReads.toSet(), {'m1'});
    });
  });

  group('to a screen reader', () {
    testWidgets('the field is a text field with one name, whatever its hint '
        'has room for and with a query in it too', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, textScale: 2);
      for (final (surface, hint) in [
        (wide, l10n.searchNotes),
        (small, l10n.search),
      ]) {
        tester.view.physicalSize = surface;
        await settle(tester);
        for (final query in ['', 'warm']) {
          await search(tester, query);
          expect(
            find.descendant(of: _field, matching: find.text(hint)),
            findsOneWidget,
          );
          final node = tester
              .getSemantics(_id(SemanticsIds.searchField))
              .getSemanticsData();
          expect(node.label, l10n.searchNotes);
          expect(node.value, query);
          expect(node.flagsCollection.isTextField, isTrue);
        }
      }
      semantics.dispose();
    });

    testWidgets('the chip is a switch with the folder\'s name', (tester) async {
      final semantics = tester.ensureSemantics();
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      await search(tester, 'warm');
      final chip = _id(SemanticsIds.searchScopeFolder);
      for (final isOn in [Tristate.isFalse, Tristate.isTrue]) {
        final node = tester.getSemantics(chip).getSemanticsData();
        expect(node.label, '${l10n.searchInFolder}: Winter block');
        expect(node.flagsCollection.isToggled, isOn);
        await tester.tap(chip);
        await settle(tester);
      }
      semantics.dispose();
    });

    testWidgets('the count is said once an answer', (tester) async {
      final said = <String>[];
      tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
        SystemChannels.accessibility,
        (message) async {
          if (message case {
            'type': 'announce',
            'data': {'message': String it},
          }) {
            said.add(it);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(
              SystemChannels.accessibility,
              null,
            ),
      );
      final seated = await pump(tester);
      await search(tester, 'warm');
      expect(said, [l10n.noteCountLabel(1)]);
      await _click(tester, 'w1');
      seated.library.saveNote('w1', title: 'Warm-up, long');
      await settle(tester);
      expect(said, hasLength(1));
      await search(tester, 'nothing of the kind');
      expect(said.last, l10n.noSearchResults);
      expect(said, hasLength(2));

      await seated.openFolder(tester, 'money');
      await search(tester, 'warm');
      expect(said.last, '1 note in all folders');
      await tester.tap(_id(SemanticsIds.searchScopeFolder));
      await settle(tester);
      expect(said.last, l10n.noSearchResults);
      expect(said, hasLength(4));
    });

    for (final brightness in Brightness.values) {
      testWidgets('and to the eye all of it is named and can be read, '
          '${brightness.name}', (tester) async {
        final semantics = tester.ensureSemantics();
        final seated = await pump(
          tester,
          brightness: brightness,
          library: (library) {
            planned(library);
            library
              ..saveNote('d1', label: ItemLabel.red)
              ..saveNote('w1', title: 'A planned warm-up');
          },
        );
        await seated.openFolder(tester, 'winter');
        Future<void> expectClear(String state) async {
          for (final guideline in [
            labeledTapTargetGuideline,
            textContrastGuideline,
          ]) {
            await expectLater(tester, meetsGuideline(guideline), reason: state);
          }
        }

        await search(tester, 'planned');
        await expectClear('found');
        await _click(tester, 'w1');
        await expectClear('one of it open');
        await tester.tap(_id(SemanticsIds.searchScopeFolder));
        await settle(tester);
        await tester.tap(_tooltip(l10n.labelRed));
        await settle(tester);
        expect(_hits(tester), ['d1']);
        await expectClear('narrowed');
        await search(tester, 'nothing of the kind');
        expect(find.text(l10n.noSearchResults), findsOneWidget);
        await expectClear('nothing found');
        semantics.dispose();
      });
    }
  });

  for (final surface in [wide, small]) {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final brightness in Brightness.values) {
          testWidgets('overflows nowhere at a zoom of $scale, '
              '${surface.width.toInt()} wide, in $locale and '
              '${brightness.name}', (tester) async {
            final errors = await layoutErrorsDuring(() async {
              final seated = await pump(
                tester,
                surface: surface,
                locale: locale,
                textScale: scale,
                brightness: brightness,
                library: (library) => library
                  ..saveNote('m1', label: ItemLabel.red)
                  ..renameFolder('winter', 'A winter block with a long name'),
              );
              await seated.openFolder(tester, 'winter');
              await search(tester, 'bench');
              void look() {
                expect(_hits(tester), isNotEmpty);
                final field = tester.getRect(_field);
                expect(field.height, 28);
                final text = tester.getRect(SeatedListHarness.searchField);
                expect(text.top, greaterThanOrEqualTo(field.top));
                expect(text.bottom, lessThanOrEqualTo(field.bottom));
              }

              look();
              unawaited(
                seated.shell.open(
                  SeatedListHarness.notePlace('m1', folderId: 'money'),
                  page: const _Barred('A note with a name of some length'),
                ),
              );
              await settle(tester);
              look();
              expect(
                tester.getRect(find.byIcon(Icons.star)).right,
                lessThanOrEqualTo(tester.getRect(_field).left),
              );
              await search(tester, 'nothing of the kind');
              expect(_hits(tester), isEmpty);
            });
            expect(errors.map((error) => error.exceptionAsString()), isEmpty);
          });
        }
      }
    }
  }
}

/// A page with the bar of a note's, one action at its end.
class _Barred extends StatelessWidget {
  const _Barred(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: UnifiedAppBar.main(
      title: Text(title),
      actions: [IconButton(icon: const Icon(Icons.star), onPressed: () {})],
    ),
  );
}

Finder _id(String identifier) => find.bySemanticsIdentifier(identifier);

Finder _row(String id) => _id(SemanticsIds.browserRow(id));

/// `byTooltip` finds none whose words are left to the control under it to say.
Finder _tooltip(String message) =>
    find.byWidgetPredicate((w) => w is Tooltip && w.message == message);

final Finder _field = find.byType(ShellSearchField);
final Finder _results = find.byType(SearchResultsPage);

String _text(WidgetTester tester) =>
    tester.widget<EditableText>(SeatedListHarness.searchField).controller.text;

String _title(WidgetTester tester) =>
    tester.widget<ToolbarTitle>(find.byType(ToolbarTitle)).title;

/// What the bar says of how many there are.
String? _count(WidgetTester tester) =>
    tester.widget<ToolbarTitle>(find.byType(ToolbarTitle)).subtitle;

/// The dot of a colour as it is drawn in the strip.
Finder _dot(ItemLabel label) => find.descendant(
  of: find.byType(SearchScopeStrip),
  matching: find.byWidgetPredicate((w) => w is LabelDot && w.label == label),
);

/// The notes that were found and are built, in their order.
List<String> _hits(WidgetTester tester) => [
  for (final row in tester.widgetList<SearchHitRow>(find.byType(SearchHitRow)))
    row.hit.metadata.id,
];

/// Without the line under the row, or its group's room below the last.
double _height(WidgetTester tester, String id) => tester
    .getSize(find.descendant(of: _row(id), matching: find.byType(InkWell)))
    .height;

/// The texts in the row [id], top to bottom and start to end.
List<String> _lines(WidgetTester tester, String id) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: _row(id), matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// The first text with [word] in the row [id], as it is laid out.
RenderParagraph _drawn(WidgetTester tester, String id, String word) =>
    tester.renderObject(
      find
          .descendant(
            of: _row(id),
            matching: find.byWidgetPredicate(
              (w) => w is RichText && w.text.toPlainText().contains(word),
            ),
          )
          .first,
    );

/// Each piece that is marked in the row [id], in the order of its texts.
List<String> _marked(WidgetTester tester, String id) {
  final marked = <String>[];
  for (final text in tester.widgetList<Text>(
    find.descendant(of: _row(id), matching: find.byType(Text)),
  )) {
    text.textSpan?.visitChildren((span) {
      if (span is TextSpan && span.style?.backgroundColor != null) {
        marked.add(span.text!);
      }
      return true;
    });
  }
  return marked;
}

List<String> _filled(WidgetTester tester) => [
  for (final shell in tester.widgetList<ContentRowShell>(
    find.byType(ContentRowShell),
  ))
    if (shell.isSelected) shell.flat!.id,
];

/// The rows that draw a ring, whoever it is of.
List<String> _ringed(WidgetTester tester) => [
  for (final shell in tester.widgetList<ContentRowShell>(
    find.byType(ContentRowShell),
  ))
    if (shell.flat!.rings.isRinged(shell.flat!.id)) shell.flat!.id,
];

/// The pages of [column], bottom first, by the note or folder of each.
List<String> _shown(SeatedListHarness seated, ShellColumn column) => [
  for (final entry in seated.controller.stackOf(column))
    entry.destination?.noteId ?? entry.destination?.folderId ?? 'root',
];

/// The page routes over the window, which is one itself.
int _pagesOverWindow() => AppNavigator.routeObserver.pageRoutes.length - 1;

double _offset(WidgetTester tester) => tester
    .widget<CustomScrollView>(find.byType(CustomScrollView))
    .controller!
    .offset;

Future<void> _press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  LogicalKeyboardKey? held,
}) async {
  if (held != null) await tester.sendKeyDownEvent(held);
  await tester.sendKeyEvent(key);
  if (held != null) await tester.sendKeyUpEvent(held);
  await SeatedListHarness.settle(tester);
}

Future<void> _click(WidgetTester tester, String id) async {
  await tester.tap(_row(id), kind: PointerDeviceKind.mouse);
  await SeatedListHarness.settle(tester);
}

Future<void> _wheel(WidgetTester tester, double by) async {
  await tester.sendEventToBinding(
    PointerScrollEvent(
      position: tester.getCenter(find.byType(CustomScrollView)),
      scrollDelta: Offset(0, by),
    ),
  );
  await SeatedListHarness.settle(tester);
}

Future<void> _goBack(WidgetTester tester) async {
  await AppNavigator.goBack();
  await SeatedListHarness.settle(tester);
}
