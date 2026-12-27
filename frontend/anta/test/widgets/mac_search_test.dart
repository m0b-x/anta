import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/pages/search_results_page.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/folder_search_service.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/column_empty_state.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/label_dot.dart';
import 'package:anta/widgets/note_row.dart';
import 'package:anta/widgets/search_hit_row.dart';
import 'package:anta/widgets/search_scope_strip.dart';
import 'package:anta/widgets/search_surface.dart';
import 'package:anta/widgets/shell_search_field.dart';
import 'package:anta/widgets/toolbar_title.dart';
import 'package:anta/widgets/unified_app_bars.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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

    testWidgets('is narrower while the sidebar is away', (tester) async {
      await pump(tester, surface: small);
      final place = tester.getRect(_field);
      expect(place.size, const Size(140, 28));
      expect(place.right, small.width - 12);
    });

    testWidgets('says what it is for, and has a button that empties it once '
        'there is something in it', (tester) async {
      await pump(tester);
      expect(find.text(l10n.search), findsOneWidget);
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
      expect(seated.controller.picked, isNull);
      await _press(tester, escape);
      expect(SeatedListHarness.pickedCount(tester), isNull);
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
      final seated = await pump(tester);
      await seated.openFolder(tester, 'week');
      await search(tester, 'session 4');
      final title = tester.widget<ToolbarTitle>(find.byType(ToolbarTitle));
      expect(title.title, l10n.search);
      expect(title.subtitle, l10n.noteCountLabel(7));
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
      await search(tester, 'plate d');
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
      expect(seated.library.searches, ['quick plate d', 'quick plate']);
    });

    testWidgets('has the folder\'s name on half the line at the most', (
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
        closeTo((tester.getSize(_row('m1')).width - 2 * 18) / 2, 1),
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
        if (scale == 2) expect(_height(tester, 'm1'), closeTo(117, 2));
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
      final seated = await pump(tester);
      await search(tester, 'session 4');
      final hits = _hits(tester);
      await _click(tester, 's44');
      expect(_shown(seated, ShellColumn.detail), ['s44']);
      expect(_hits(tester), hits);
      expect(_filled(tester), ['s44']);
      expect(hasKeys(tester), isFalse);

      // The one after it, over the first.
      await _click(tester, 's41');
      expect(_shown(seated, ShellColumn.detail), ['s41']);
      expect(_filled(tester), ['s41']);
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
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      expect(
        tester.getRect(find.text(l10n.searchStillIndexing)).left -
            tester.getRect(_id(SemanticsIds.shellList)).left,
        18,
      );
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
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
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

  group('the excerpt', () {
    MarkedText of(String text, String hit) {
      final at = text.indexOf(hit);
      return MarkedText.excerpt(
        SearchMatch(
          text: text,
          startIndex: at,
          endIndex: at + hit.length,
          type: SearchMatchType.content,
        ),
      );
    }

    test('starts at most twelve characters before the hit, and says that it '
        'was cut', () {
      for (final (text, shown) in [
        ('hit first', 'hit first'),
        ('123456789 1 hit', '123456789 1 hit'),
        ('123456789 12 hit', '…23456789 12 hit'),
        ('a word 123456789 1 hit', '…123456789 1 hit'),
        ('a\nline and\r\n\tone hit', '…e and   one hit'),
        // A character of two code units is whole or not there.
        ('ab\u{1F3CB}123456789 1hit', '…123456789 1hit'),
      ]) {
        final marked = of(text, 'hit');
        expect(marked.text, shown);
        expect(marked.text.substring(marked.start, marked.end), 'hit');
      }
    });

    test('of a title is the whole of it, wherever the hit is', () {
      const title = 'A title that goes on for quite a while before its hit';
      final at = title.indexOf('hit');
      final marked = MarkedText.title(
        title,
        SearchMatch(
          text: title.substring(at - 30),
          startIndex: 30,
          endIndex: 33,
          type: SearchMatchType.title,
        ),
      );
      expect(marked.text, title);
      expect(marked.start, at);
      expect(marked.end, title.length);
    });
  });

  group('the scope', () {
    testWidgets('is all notes, narrowed to the folder the search began in and '
        'let go again', (tester) async {
      final seated = await pump(
        tester,
        library: (library) {
          for (final id in ['d1', 'm1', 'w1']) {
            library.saveNote(id, preview: 'planned');
          }
        },
      );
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

    testWidgets('has a chip of two thirds of the strip at the most, and dots '
        'that are scrolled to', (tester) async {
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
      expect(chip.width, closeTo((strip.width - 36) * 2 / 3, 1));
      expect(strip.height, greaterThanOrEqualTo(36));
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

    testWidgets('leaves no page over the window', (tester) async {
      final seated = await pump(tester, library: tagged, seatsNotes: false);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's45');
      expect(_pagesOverWindow(), 1);
      await tap(tester, tester.element(find.byType(Scaffold).last), '#legs');
      await tester.pump(const Duration(seconds: 1));
      expect(_pagesOverWindow(), 0);
      expect(_hits(tester), ['d1']);
    });
  });

  group('the keys', () {
    testWidgets('go from the field to the first of what was found, and over it '
        'back to the field', (tester) async {
      final seated = await pump(tester);
      await search(tester, 'session 4');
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
      final seated = await pump(tester);
      await search(tester, 'session 4');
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
        library: (library) => library.texts['m1'] = 'Paid the plumber',
      );
      await search(tester, 'plumber');
      expect(_hits(tester), isEmpty);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      expect(seated.library.searches, ['quick plumber', 'full plumber']);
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
      await _press(tester, LogicalKeyboardKey.tab);
      expect(isIn(_id(SemanticsIds.searchScopeFolder)), isTrue);
      await _press(tester, LogicalKeyboardKey.tab);
      expect(isIn(_tooltip(l10n.labelRed)), isTrue);
      await _press(tester, LogicalKeyboardKey.tab);
      expect(_ringed(tester), ['w1']);

      await seated.openFolder(tester, 'money');
      await tester.tap(SeatedListHarness.searchField);
      await settle(tester);
      await _press(tester, LogicalKeyboardKey.tab);
      expect(hasKeys(tester), isFalse);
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
    void planned(NotesLibrary library) {
      for (final id in ['d1', 'm1', 'w1']) {
        library.saveNote(id, preview: 'planned');
      }
    }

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
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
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
  });

  group('to a screen reader', () {
    testWidgets('the field is a text field called Search, with a query in it '
        'too', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);
      for (final query in ['', 'warm']) {
        await search(tester, query);
        final node = tester
            .getSemantics(_id(SemanticsIds.searchField))
            .getSemanticsData();
        expect(node.label, l10n.search);
        expect(node.value, query);
        expect(node.flagsCollection.isTextField, isTrue);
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
    });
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
              await search(tester, 'a');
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
