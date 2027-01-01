import 'dart:async';

import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/pages/optimized_folder_content_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/utils/dragged_order.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/folder_overflow_menu.dart';
import 'package:anta/widgets/folder_row.dart';
import 'package:anta/widgets/note_row.dart';
import 'package:anta/widgets/selection_action_bar.dart';
import 'package:anta/widgets/selection_app_bar.dart';
import 'package:anta/widgets/toolbar_title.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';
import 'support/seated_list_harness.dart';

/// Rows of the Mac's notes list picked with the pointer (§5 of
/// `docs/macos-notes-spec.md`): the clicks, the toolbar, what the column beside
/// the list says meanwhile, and the drag.
void main() {
  final l10n = AppLocalizationsEn();
  const settle = SeatedListHarness.settle;
  const small = Size(700, 480);
  const command = LogicalKeyboardKey.metaLeft;
  const shift = LogicalKeyboardKey.shiftLeft;

  Future<SeatedListHarness> pump(
    WidgetTester tester, {
    void Function(NotesLibrary library)? library,
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    useMacLayout(tester, surface: surface);
    // What the window's own buttons take: the way of the real one.
    final inset = ValueNotifier(79.0);
    addTearDown(inset.dispose);
    final seated = SeatedListHarness();
    library?.call(seated.library);
    await seated.pump(
      tester,
      surface: surface,
      locale: locale,
      textScale: textScale,
      brightness: brightness,
      leadingInset: inset,
    );
    return seated;
  }

  Future<void> pick(WidgetTester tester, String id) =>
      SeatedListHarness.clickWith(tester, command, _row(id));
  Future<void> stretch(WidgetTester tester, String id) =>
      SeatedListHarness.clickWith(tester, shift, _row(id));

  group('a click', () {
    testWidgets('with Command picks a row and lets it go, and the last one '
        'ends the selection', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await pick(tester, 's44');
      expect(_picked(tester), ['s44']);
      await pick(tester, 'winter');
      expect(_picked(tester), ['winter', 's44']);
      expect(_count(tester), 2);
      await pick(tester, 's44');
      expect(_picked(tester), ['winter']);
      await pick(tester, 'winter');
      expect(_count(tester), isNull);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
      expect(_stack(seated, ShellColumn.list), ['training']);
    });

    testWidgets('with Shift picks from the row clicked last to this one, over '
        'both groups, and is shortened by a nearer one', (tester) async {
      final seated = await pump(
        tester,
        library: (library) =>
            library.addFolder('autumn', 'Autumn', parentId: 'training'),
      );
      await seated.openFolder(tester, 'training');
      await pick(tester, 's44');
      await stretch(tester, 'autumn');
      expect(_picked(tester), ['autumn', 'winter', 's45', 's44']);
      await stretch(tester, 's45');
      expect(_picked(tester), ['s45', 's44']);
      await stretch(tester, 's42');
      expect(_picked(tester), ['s44', 's43', 's42']);
    });

    testWidgets('without a key ends the selection and opens the row', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await pick(tester, 's44');
      await pick(tester, 's42');
      await _click(tester, 's43');
      expect(_count(tester), isNull);
      expect(_stack(seated, ShellColumn.detail), ['s43']);
      expect(_filled(tester), ['s43']);

      await pick(tester, 's44');
      await _click(tester, 'winter');
      expect(_stack(seated, ShellColumn.list), ['winter']);
    });

    testWidgets('that begins a selection takes the open note with it, and on '
        'that one alone it alone', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's44');
      await pick(tester, 's42');
      expect(_picked(tester), ['s44', 's42']);
      await _escape(tester);
      expect(_filled(tester), ['s44']);

      await pick(tester, 's44');
      expect(_picked(tester), ['s44']);
      await pick(tester, 's43');
      expect(_picked(tester), ['s44', 's43']);
      await _escape(tester);

      await stretch(tester, 's42');
      expect(_picked(tester), ['s44', 's43', 's42']);
    });

    testWidgets('leaves a partner\'s folder alone, whatever key is held', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..holdsShared = true
          ..addFolder('hers', 'Hers', fromPartner: true),
      );
      await seated.openRoot(tester);
      expect(_row('hers'), findsOneWidget);
      await pick(tester, 'hers');
      await stretch(tester, 'hers');
      expect(_count(tester), isNull);
      expect(_stack(seated, ShellColumn.list), ['root']);

      await pick(tester, 'money');
      await pick(tester, 'hers');
      await stretch(tester, 'hers');
      expect(_picked(tester), ['money']);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('that begins a selection has a partner\'s folder look off, but '
        'for its ring, and builds no row of theirs anew', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..holdsShared = true
          ..addFolder('hers', 'Hers', fromPartner: true),
      );
      await seated.openRoot(tester);
      double drawn(Finder of) => tester
          .widgetList<Opacity>(
            find.ancestor(of: of, matching: find.byType(Opacity)),
          )
          .fold(1, (all, over) => all * over.opacity);
      final name = find.text('Hers').first;
      final before = _elements(tester);
      expect(drawn(name), 1);

      await pick(tester, 'money');
      expect(drawn(name), FormMetrics.disabledOpacity);
      expect(drawn(find.text('Money').first), 1);
      expect(_elements(tester), before);
      await tester.sendKeyDownEvent(shift);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyUpEvent(shift);
      await settle(tester);
      final ring = _inRow(
        'hers',
        find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.position == DecorationPosition.foreground &&
              (widget.decoration as BoxDecoration).border?.top.width ==
                  ShellMetrics.focusRingWidth,
        ),
      );
      expect(drawn(ring), 1);
      expect(drawn(name), FormMetrics.disabledOpacity);

      await _escape(tester);
      expect(drawn(name), 1);
      expect(_elements(tester), before);
    });

    testWidgets('with a key is a plain one in All notes and in Recent', (
      tester,
    ) async {
      final seated = await pump(tester);
      for (final (open, key, id) in [
        (seated.openAllNotes, command, 'm1'),
        (seated.openRecent, shift, 'w1'),
      ]) {
        await open(tester);
        await SeatedListHarness.clickWith(tester, key, _row(id));
        expect(_count(tester), isNull);
        expect(_stack(seated, ShellColumn.detail), [id]);
      }
    });

    testWidgets('picks and lets go in the mode of More, which outlives the '
        'last row', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await tester.tap(find.byType(FolderOverflowMenu));
      await settle(tester);
      await tester.tap(find.text(l10n.select));
      await settle(tester);
      expect(_count(tester), 0);
      await _click(tester, 's44');
      await _click(tester, 'winter');
      expect(_picked(tester), ['winter', 's44']);
      await _click(tester, 's44');
      await _click(tester, 'winter');
      expect(_count(tester), 0);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
      await _escape(tester);
      expect(_count(tester), isNull);
    });

    testWidgets('goes on opening after Select in a row\'s menu added to what '
        'Command picked', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await pick(tester, 's44');
      await SeatedListHarness.selectRow(tester, _row('s42'));
      expect(_picked(tester), ['s44', 's42']);
      await _click(tester, 's43');
      expect(_stack(seated, ShellColumn.detail), ['s43']);
    });

    testWidgets('with Shift goes on from the row clicked last, though a way '
        'back beside the list led to another note since', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's38');
      unawaited(
        AppNavigator.rootPush<void>(
          const SizedBox(),
          destination: SeatedListHarness.notePlace('s37', folderId: 'training'),
          from: ShellColumn.detail,
        ),
      );
      await settle(tester);
      expect(_stack(seated, ShellColumn.detail), ['s38', 's37']);
      await pick(tester, 's45');
      expect(_picked(tester), ['s45', 's37']);
      await seated.controller.leaveTop(ShellColumn.detail);
      await settle(tester);
      expect(_stack(seated, ShellColumn.detail), ['s38']);
      await stretch(tester, 's43');
      expect(_picked(tester), ['s45', 's44', 's43', 's37']);
    });

    testWidgets('with Shift keeps what Select in a row\'s menu added, and goes '
        'on from there', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await pick(tester, 's45');
      await stretch(tester, 's43');
      await SeatedListHarness.selectRow(tester, _row('s40'));
      await stretch(tester, 's38');
      expect(_picked(tester), ['s45', 's44', 's43', 's40', 's39', 's38']);
    });
  });

  group('the toolbar', () {
    List<String> buttons(WidgetTester tester) => [
      for (final button in tester.widgetList<IconButton>(
        find.descendant(of: _bar, matching: find.byType(IconButton)),
      ))
        button.onPressed == null ? '(${button.tooltip})' : button.tooltip!,
    ];

    testWidgets('keeps the name and the path, says how many, and has the four '
        'actions in place of what makes a thing', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await seated.openFolder(tester, 'winter');
      await _click(tester, 'week');
      final path = find.bySemanticsIdentifier(SemanticsIds.shellListPath);
      expect(path, findsOneWidget);
      final list = tester.getRect(find.byType(CustomScrollView));
      await pick(tester, 'd1');

      final title = tester.widget<ToolbarTitle>(find.byType(ToolbarTitle));
      expect((title.title, title.subtitle), ('Week 1', '1 selected'));
      expect(path, findsOneWidget);
      expect(tester.getRect(find.byType(CustomScrollView)), list);
      expect(buttons(tester), [
        l10n.moveSelected,
        l10n.labelSelected,
        l10n.shareSelected,
        l10n.deleteSelected,
      ]);
      expect(
        tester.widget<IconButton>(_button(SemanticsIds.selectionDelete)).color,
        Theme.of(tester.element(_bar)).colorScheme.error,
      );
      expect(find.byType(SelectionAppBar), findsNothing);
      expect(find.byType(SelectionActionBar), findsNothing);
    });

    testWidgets(
      'has them off while nothing is picked, and the way back stays',
      (tester) async {
        final seated = await pump(tester, surface: small);
        await seated.openFolder(tester, 'winter');
        await _click(tester, 'week');
        final back = find.byIcon(Icons.arrow_back_ios_new_rounded);
        final backs = back.evaluate().length;
        await tester.tap(find.byType(FolderOverflowMenu));
        await settle(tester);
        await tester.tap(find.text(l10n.select));
        await settle(tester);
        expect(buttons(tester), [
          '(${l10n.moveSelected})',
          '(${l10n.options})',
        ]);
        expect(back.evaluate().length, backs);
      },
    );

    testWidgets('folds the delete too beside a way back, which asks from there '
        'as from the bar', (tester) async {
      final seated = await pump(tester, surface: small);
      await seated.openFolder(tester, 'winter');
      await _click(tester, 'week');
      await pick(tester, 'd1');
      expect(buttons(tester), [l10n.moveSelected, l10n.options]);
      await tester.tap(_id(SemanticsIds.folderMore));
      await settle(tester);
      expect(_id(SemanticsIds.selectionLabel), findsOneWidget);
      expect(_id(SemanticsIds.selectionSendCopy), findsOneWidget);
      await tester.tap(_id(SemanticsIds.selectionDelete));
      await settle(tester);
      expect(find.text(l10n.deleteSelectedConfirm(1)), findsOneWidget);
      await tester.tap(_id(SemanticsIds.sheetConfirm));
      await settle(tester);
      expect(seated.library.acts, ['delete d1']);
    });

    testWidgets('folds Label and Send a copy into More while the sidebar is '
        'away', (tester) async {
      final seated = await pump(tester, surface: small);
      await seated.openFolder(tester, 'training');
      await pick(tester, 's45');
      expect(buttons(tester), [
        l10n.moveSelected,
        l10n.deleteSelected,
        l10n.options,
      ]);
      await tester.tap(_id(SemanticsIds.folderMore));
      await settle(tester);
      expect(_id(SemanticsIds.selectionSendCopy), findsOneWidget);
      await tester.tap(_id(SemanticsIds.selectionLabel));
      await settle(tester);
      expect(_id(SemanticsIds.labelSwatch('blue')), findsOneWidget);
      await tester.tap(_id(SemanticsIds.labelSwatch('blue')));
      await settle(tester);
      expect(seated.library.acts, ['label s45 blue']);
      expect(_count(tester), isNull);
    });

    testWidgets('moves what is picked, which ends the selection and can be '
        'undone, and keeps it where the picker is called off', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await pick(tester, 's45');
      await pick(tester, 's44');
      await tester.tap(_id(SemanticsIds.selectionMove));
      await settle(tester);
      await tester.tap(_id(SemanticsIds.folderPickerCancel));
      await settle(tester);
      expect(_picked(tester), ['s45', 's44']);
      expect(seated.library.acts, isEmpty);

      await tester.tap(_id(SemanticsIds.selectionMove));
      await settle(tester);
      while (_id(SemanticsIds.folderPickerRow('money')).evaluate().isEmpty) {
        await tester.tap(_id(SemanticsIds.folderPickerUp));
        await settle(tester);
      }
      await tester.tap(_id(SemanticsIds.folderPickerRow('money')));
      await settle(tester);
      await tester.tap(_id(SemanticsIds.folderPickerConfirm));
      await settle(tester);
      expect(seated.library.acts, ['move s45 money', 'move s44 money']);
      expect(_count(tester), isNull);
      expect(find.text(l10n.undo), findsOneWidget);
    });

    testWidgets('deletes what is picked, once that was answered with yes', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await pick(tester, 's45');
      await stretch(tester, 's43');
      await tester.tap(_id(SemanticsIds.selectionDelete));
      await settle(tester);
      expect(find.text(l10n.deleteSelectedConfirm(3)), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, l10n.cancel).last);
      await settle(tester);
      expect(_count(tester), 3);
      expect(seated.library.acts, isEmpty);

      final gate = seated.library.deleteGate = Completer<void>();
      await tester.tap(_id(SemanticsIds.selectionDelete));
      await settle(tester);
      await tester.tap(_id(SemanticsIds.sheetConfirm));
      await settle(tester);
      expect(_count(tester), 3, reason: 'each is let go of as it leaves');
      gate.complete();
      await settle(tester);
      expect(seated.library.acts, ['delete s45', 'delete s44', 'delete s43']);
      expect(_count(tester), isNull);
    });

    testWidgets('sends what is picked as one copy', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await pick(tester, 'winter');
      await pick(tester, 's45');
      await tester.tap(_id(SemanticsIds.selectionSendCopy));
      await settle(tester);
      await tester.tap(find.text(l10n.exportAsText));
      await settle(tester);
      expect(seated.library.acts, ['send winter+s45 text']);
      expect(_count(tester), isNull);
    });

    testWidgets('does each of the four to what is still picked once it was '
        'answered, and to nothing once none of it is', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final library = seated.library;
      Future<void> tap(String id) async {
        await tester.tap(_id(id));
        await settle(tester);
      }

      Future<void> move() async {
        while (_id(SemanticsIds.folderPickerRow('money')).evaluate().isEmpty) {
          await tap(SemanticsIds.folderPickerUp);
        }
        await tap(SemanticsIds.folderPickerRow('money'));
        await tap(SemanticsIds.folderPickerConfirm);
      }

      Future<void> send() async {
        await tester.tap(find.text(l10n.exportAsText));
        await settle(tester);
      }

      // Each has the two newest that are left, and the newest goes.
      var next = 45;
      for (final (action, answer, done) in [
        (
          SemanticsIds.selectionLabel,
          () => tap(SemanticsIds.labelSwatch('blue')),
          (String id) => 'label $id blue',
        ),
        (SemanticsIds.selectionSendCopy, send, (String id) => 'send $id text'),
        (SemanticsIds.selectionMove, move, (String id) => 'move $id money'),
        (
          SemanticsIds.selectionDelete,
          () => tap(SemanticsIds.sheetConfirm),
          (String id) => 'delete $id',
        ),
      ]) {
        for (final isAnyLeft in [true, false]) {
          final gone = 's${next--}';
          final other = 's${next--}';
          await pick(tester, gone);
          await pick(tester, other);
          library.acts.clear();
          await tap(action);
          library.moveNote(gone, to: 'week');
          if (!isAnyLeft) library.moveNote(other, to: 'week');
          await settle(tester);
          await answer();
          expect(library.acts, [if (isAnyLeft) done(other)], reason: action);
          if (_count(tester) != null) await _escape(tester);
        }
      }
    });
  });

  group('the column beside the list', () {
    testWidgets('says how many are picked, in the look of an empty one', (
      tester,
    ) async {
      final seated = await pump(tester);
      final page = await seated.openFolder(tester, 'training');
      expect(find.text(l10n.noNoteOpen), findsOneWidget);
      final emptyGlyph = tester.getRect(
        find.byIcon(Icons.description_outlined),
      );
      final emptyWords = tester.getRect(find.text(l10n.noNoteOpen));
      await pick(tester, 's45');
      await stretch(tester, 's43');
      expect(find.text(l10n.noNoteOpen), findsNothing);

      final colors = Theme.of(page).colorScheme;
      final said = _inDetail(find.text('3 selected'));
      final style = tester.widget<Text>(said).style!;
      expect(
        (style.fontSize, style.fontWeight, style.color, style.letterSpacing),
        (AppBarMetrics.titleFontSize, FontWeight.w600, colors.onSurface, 0),
      );
      final glyph = find.byIcon(Icons.library_books_outlined);
      final icon = tester.widget<Icon>(glyph);
      expect(
        (icon.size, icon.color),
        (ShellMetrics.emptyGlyphSize, colors.outline),
      );
      // Where those of the empty column were, the button under them.
      expect(tester.getRect(glyph), emptyGlyph);
      final words = tester.getRect(said);
      expect((words.top, words.bottom), (emptyWords.top, emptyWords.bottom));
      expect(words.center.dx, closeTo(emptyWords.center.dx, 0.5));
      final button = _id(SemanticsIds.selectionCancel);
      expect(
        find.descendant(of: button, matching: find.text(l10n.clearSelection)),
        findsOneWidget,
      );
      expect(tester.getRect(button).top - words.bottom, greaterThan(0));

      await tester.tap(button);
      await settle(tester);
      expect(_count(tester), isNull);
      expect(find.text(l10n.noNoteOpen), findsOneWidget);
    });

    testWidgets('in the mode of More says how to pick a row until one is, and '
        'has a way out', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final empty = tester.getRect(find.byIcon(Icons.description_outlined));
      await tester.tap(find.byType(FolderOverflowMenu));
      await settle(tester);
      await tester.tap(find.text(l10n.select));
      await settle(tester);
      final glyph = find.byIcon(Icons.library_books_outlined);
      expect(_inDetail(find.text(l10n.clickRowsToSelect)), findsOneWidget);
      expect(_inDetail(find.text(l10n.selectedCount(0))), findsNothing);
      expect(tester.getRect(glyph), empty);
      expect(_count(tester), 0, reason: 'the bar says it as before');
      final button = _id(SemanticsIds.selectionCancel);
      Finder word(String word) =>
          find.descendant(of: button, matching: find.text(word));
      expect(word(l10n.cancel), findsOneWidget);

      await _click(tester, 's44');
      expect(_inDetail(find.text(l10n.clickRowsToSelect)), findsNothing);
      expect(_inDetail(find.text('1 selected')), findsOneWidget);
      expect(word(l10n.clearSelection), findsOneWidget);
      expect(tester.getRect(glyph), empty);
      await _click(tester, 's44');
      await tester.tap(button);
      await settle(tester);
      expect(_count(tester), isNull);
    });

    testWidgets('has a screen reader say the count as it changes, which the '
        'bar does not say a second time', (tester) async {
      final handle = tester.ensureSemantics();
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await pick(tester, 's45');
      await stretch(tester, 's44');
      List<String> live() => [
        for (final node
            in find.semantics
                .byPredicate(
                  (node) =>
                      node.getSemanticsData().flagsCollection.isLiveRegion,
                )
                .evaluate())
          node.label,
      ];
      expect(live(), ['2 selected']);
      expect(find.text('2 selected'), findsNWidgets(2));
      handle.dispose();
    });

    testWidgets('keeps the open note beneath as it was: covered and not left, '
        'asked nothing, and no other place', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final note = GlobalKey<_DraftPageState>();
      unawaited(
        seated.shell.open(
          SeatedListHarness.notePlace('s44', folderId: 'training'),
          page: _DraftPage(key: note),
        ),
      );
      await settle(tester);
      final draft = note.currentState!;
      draft.text.value = const TextEditingValue(
        text: 'half a thought',
        selection: TextSelection.collapsed(offset: 4),
      );
      draft.scroll.jumpTo(120);
      draft.keys.requestFocus();
      await settle(tester);
      final path = seated.controller.path;
      final revision = seated.controller.revision;

      await pick(tester, 's42');
      expect(_picked(tester), ['s44', 's42']);
      expect(draft.mounted, isTrue);
      expect(draft.told, ['push', 'covered']);
      expect(draft.asked, 0);
      expect(find.byType(_DraftPage), findsNothing);
      expect(draft.keys.hasFocus, isFalse);
      expect(seated.controller.path, path);
      expect(seated.controller.revision, revision);
      expect(
        ColumnSeat(
          seated.controller,
          ShellColumn.detail,
          seated.controller.stackOf(ShellColumn.detail).last,
        ).isShown,
        isFalse,
      );

      expect(seated.controller.canGoBack, isTrue);
      await AppNavigator.goBack();
      await settle(tester);
      expect(_count(tester), isNull);
      expect(note.currentState, same(draft));
      expect(draft.told, ['push', 'covered', 'shown']);
      expect(draft.asked, 0);
      expect(draft.text.text, 'half a thought');
      expect(draft.text.selection.baseOffset, 4);
      expect(draft.scroll.offset, 120);
      expect(_filled(tester), ['s44']);
      expect(seated.controller.canGoBack, isFalse);
    });

    testWidgets('says it no longer under a page that is opened there, nor '
        'under one that lies on the list', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      await pick(tester, 'week');
      final row = find.byType(FolderRow);
      tester.widget<FolderRow>(row).open(tester.element(row));
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      expect(seated.controller.picked, isNull);
      expect(find.text(l10n.noNoteOpen), findsOneWidget);
      await AppNavigator.goBack();
      await settle(tester);
      expect(seated.controller.picked?.count, 1);
      expect(_picked(tester), ['week']);

      unawaited(
        seated.shell.open(
          SeatedListHarness.notePlace('w1', folderId: 'winter'),
          page: const _DraftPage(),
        ),
      );
      await settle(tester);
      expect(find.byType(_DraftPage), findsOneWidget);
      expect(_count(tester), isNull);
      expect(_filled(tester), ['w1']);
    });

    testWidgets('says of each list its own, and the way back ends one after '
        'the other', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      await pick(tester, 'week');
      await pick(tester, 'w1');
      final row = find.byType(FolderRow);
      tester.widget<FolderRow>(row).open(tester.element(row));
      await settle(tester);
      await pick(tester, 'd1');
      expect(_inDetail(find.text('1 selected')), findsOneWidget);
      await AppNavigator.goBack();
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      expect(seated.controller.picked, isNull);

      await AppNavigator.goBack();
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['winter']);
      expect(_inDetail(find.text('2 selected')), findsOneWidget);
      expect(_picked(tester), ['week', 'w1']);
      await AppNavigator.goBack();
      await settle(tester);
      expect(_count(tester), isNull);
      expect(seated.controller.canGoBack, isFalse);
    });
  });

  group('the list', () {
    testWidgets('is one list: no row is built anew as a selection begins and '
        'ends, and it stays where it was scrolled', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _wheel(tester, 300);
      final offset = _offset(tester);
      final before = _elements(tester);
      expect(before, isNotEmpty);
      final first = _shownNotes(tester)[2];
      await pick(tester, first);
      expect(_elements(tester), before);
      expect(_offset(tester), offset);
      await _click(tester, _shownNotes(tester)[4]);
      expect(_elements(tester), before);
      await _dragMenuSelect(tester, first);
      expect(_elements(tester), before);
      await _escape(tester);
      expect(_elements(tester), before);
      expect(_offset(tester), offset);
    });

    testWidgets('reads its further pages while rows are picked', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await pick(tester, 's45');
      for (var i = 0; i < 8; i++) {
        await _wheel(tester, 400);
      }
      expect(_row('s1'), findsOneWidget);
      expect(_count(tester), 1);
      await stretch(tester, 's1');
      expect(_count(tester), 45);
    });

    testWidgets('of 500 notes builds no more rows for a selection than the '
        'window shows', (tester) async {
      final seated = await pump(
        tester,
        library: (library) {
          for (var i = 0; i < 500; i++) {
            library.addNote('x$i', 'Extra $i', folderId: 'week');
          }
        },
      );
      await seated.openFolder(tester, 'week');
      for (var i = 0; i < 6; i++) {
        await _wheel(tester, 2000);
      }
      final built = _elements(tester).length;
      expect(built, lessThan(40));
      final rows = _shownNotes(tester);
      await pick(tester, rows[3]);
      await stretch(tester, rows[6]);
      expect(_count(tester), 4);
      expect(_elements(tester).length, built);
    });

    testWidgets('has the handle on every row of a group in the person\'s own '
        'order, picked or not, and in no other', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library.sortByHand('training', foldersToo: false),
      );
      await seated.openFolder(tester, 'training');
      Finder handleOf(String id) => _inRow(id, find.byIcon(Icons.drag_handle));
      final rects = _notes(tester).map((id) => tester.getRect(_row(id)));
      final before = rects.toList();
      for (final picks in [false, true]) {
        if (picks) {
          await pick(tester, 'winter');
          await pick(tester, 's45');
        }
        expect(handleOf('winter'), findsNothing);
        for (final id in _notes(tester)) {
          expect(handleOf(id), findsOneWidget, reason: '$id, $picks');
        }
        expect(rects.toList(), before);
      }
    });

    testWidgets('has no handle on a row of the partner\'s, in that order too', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..addFolder('hers', 'Hers', fromPartner: true)
          ..addFolder('plan', 'Plan', parentId: 'hers', fromPartner: true)
          ..addNote('h1', 'Hers', folderId: 'hers', fromPartner: true)
          ..sortByHand('hers'),
      );
      await seated.openFolder(tester, 'hers');
      expect([..._folders(tester), ..._notes(tester)], ['plan', 'h1']);
      expect(find.byIcon(Icons.drag_handle), findsNothing);
    });

    testWidgets('a drag by the handle leaves the other group\'s picks as they '
        'stand', (tester) async {
      final seated = await pump(
        tester,
        library: (library) {
          library
            ..addFolder('autumn', 'Autumn', parentId: 'training')
            ..addFolder('zone', 'Zone', parentId: 'training')
            ..sortByHand('training');
        },
      );
      await seated.openFolder(tester, 'training');
      await pick(tester, 'autumn');
      await pick(tester, 'zone');
      await pick(tester, 's45');
      await _dragHandle(tester, 's45');
      expect(seated.library.reorders.written.single.take(3), [
        's44',
        's43',
        's45',
      ]);
      expect(_folders(tester), ['autumn', 'winter', 'zone']);
      expect(_picked(tester), ['autumn', 'zone', 's45']);
    });

    /// Training by hand, with a folder and two notes of it picked.
    Future<SeatedListHarness> pickThree(
      WidgetTester tester, {
      double textScale = 1,
    }) async {
      final seated = await pump(
        tester,
        textScale: textScale,
        library: (library) => library
          ..addFolder('autumn', 'Autumn', parentId: 'training')
          ..sortByHand('training'),
      );
      await seated.openFolder(tester, 'training');
      await pick(tester, 'autumn');
      await pick(tester, 's45');
      await pick(tester, 's43');
      return seated;
    }

    List<double> dimmed(WidgetTester tester) => [
      for (final id in ['autumn', 'winter', 's45', 's44', 's43'])
        _opacity(tester, id),
    ];

    /// On from [_liftHandle], to where the lifted row alone would stand under
    /// the next two.
    Future<void> pastTwo(WidgetTester tester, TestGesture drag) async {
      for (var i = 0; i < 6; i++) {
        await drag.moveBy(const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    testWidgets('a drag by the handle takes the picked rows of its group: it '
        'says how many at the lifted one\'s start, and dims the others', (
      tester,
    ) async {
      final seated = await pickThree(tester);
      final drag = await _liftHandle(tester, 's45');
      expect(dimmed(tester), [1, 1, 1, 1, 0.4]);
      final lifted = find.byType(DraggedCountBadge);
      final badge = find.ancestor(
        of: find.descendant(of: lifted, matching: find.text('2')),
        matching: find.byType(Container),
      );
      expect(
        tester.getTopLeft(badge.first) - tester.getTopLeft(lifted),
        ShellMetrics.dragBadgeOffset,
      );
      await pastTwo(tester, drag);
      await drag.up();
      await settle(tester);
      expect(dimmed(tester), everyElement(1));
      expect(_notes(tester).take(4), ['s44', 's45', 's43', 's42']);
      expect(seated.library.reorders.written, hasLength(1));
      expect(_picked(tester), ['autumn', 's45', 's43']);
    });

    testWidgets('a drag by the handle has a number that grows with the zoom '
        'only as the toolbar\'s text does, or it would lie on the title', (
      tester,
    ) async {
      await pickThree(tester, textScale: 2);
      final drag = await _liftHandle(tester, 's45');
      final number = tester.widget<Text>(
        find.descendant(
          of: find.byType(DraggedCountBadge),
          matching: find.text('2'),
        ),
      );
      expect(number.textScaler!.scale(1), ShellMetrics.toolbarMaxTextScale);
      await drag.up();
      await settle(tester);
    });

    testWidgets('a drag by the handle of a row that is not picked takes it '
        'alone, and leaves what is picked', (tester) async {
      final seated = await pickThree(tester);
      final drag = await _liftHandle(tester, 's44');
      expect(dimmed(tester), everyElement(1));
      final lifted = find.byType(DraggedCountBadge);
      expect(tester.widget<DraggedCountBadge>(lifted).count, 1);
      expect(
        find.descendant(of: lifted, matching: find.byType(Positioned)),
        findsNothing,
      );
      await drag.moveBy(const Offset(0, 100));
      await tester.pump(const Duration(milliseconds: 50));
      await drag.up();
      await settle(tester);
      expect(_notes(tester).take(4), ['s45', 's43', 's44', 's42']);
      expect(seated.library.reorders.written, hasLength(1));
      expect(_picked(tester), ['autumn', 's45', 's43']);
    });

    testWidgets('a drag by the handle is given up with Escape, and the next '
        'one ends the selection', (tester) async {
      final seated = await pickThree(tester);
      final drag = await _liftHandle(tester, 's45');
      await drag.moveBy(const Offset(0, 100));
      await tester.pump(const Duration(milliseconds: 50));
      await _escape(tester);
      expect(find.byType(DraggedCountBadge), findsNothing);
      expect(dimmed(tester), everyElement(1));
      await drag.moveBy(const Offset(0, 40));
      await drag.up();
      await settle(tester);
      expect(seated.library.reorders.written, isEmpty);
      expect(_notes(tester).take(3), ['s45', 's44', 's43']);
      expect(_picked(tester), ['autumn', 's45', 's43']);
      await _escape(tester);
      expect(_count(tester), isNull);
    });

    testWidgets('a drag by the handle moves the rows it took, though the '
        'selection ends before they have come to rest', (tester) async {
      final seated = await pickThree(tester);
      final drag = await _liftHandle(tester, 's45');
      await pastTwo(tester, drag);
      await drag.up();
      await _escape(tester);
      expect(_count(tester), isNull);
      expect(_notes(tester).take(4), ['s44', 's45', 's43', 's42']);
      expect(seated.library.reorders.written, hasLength(1));
    });

    testWidgets('outlives a drag by the handle of its very last row, once that '
        'leaves', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..addNote('w2', 'Hills', folderId: 'winter')
          ..sortByHand('winter'),
      );
      await seated.openFolder(tester, 'winter');
      final [first, last] = _notes(tester);
      final drag = await _liftHandle(tester, last);
      await drag.up();
      await settle(tester);
      seated.library.removeNote(last);
      await settle(tester);
      await pick(tester, first);
      expect(_picked(tester), [first]);
    });

    testWidgets(
      'a drag by the handle goes on as a row under it leaves, and is '
      'called off as one above it does: the list is as it was, and reads on',
      (tester) async {
        final seated = await pickThree(tester);
        final drag = await _liftHandle(tester, 's43');
        // Another of the notes yet to be read comes in for each that leaves.
        final rows = _notes(tester).length;
        seated.library.removeNote('s41');
        await settle(tester);
        expect(_opacity(tester, 's45'), 0.4);
        seated.library.removeNote('s44');
        await settle(tester);
        expect(_notes(tester), hasLength(rows));
        expect(find.byType(DraggedCountBadge), findsNothing);
        for (final id in ['autumn', 'winter', 's45', 's43']) {
          expect(_opacity(tester, id), 1, reason: id);
        }
        await drag.up();
        await settle(tester);
        expect(seated.library.reorders.written, isEmpty);
        expect(_picked(tester), ['autumn', 's45', 's43']);
        for (var i = 0; i < 8; i++) {
          await _wheel(tester, 400);
        }
        expect(_row('s1'), findsOneWidget);
      },
    );
  });

  group('a selection ends', () {
    Future<SeatedListHarness> open(WidgetTester tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      await pick(tester, 'week');
      await pick(tester, 'w1');
      expect(_count(tester), 2);
      return seated;
    }

    testWidgets('by Escape, whatever had the keys before it', (tester) async {
      await open(tester);
      await _escape(tester);
      expect(_count(tester), isNull);
    });

    testWidgets('by Escape from the button beside the list and from the '
        'sidebar, and by Return on that button, which gives the list the keys '
        'again', (tester) async {
      final seated = await open(tester);
      for (final (id, key) in [
        (SemanticsIds.sidebarRoot, LogicalKeyboardKey.escape),
        (SemanticsIds.selectionCancel, LogicalKeyboardKey.escape),
        (SemanticsIds.selectionCancel, LogicalKeyboardKey.enter),
      ]) {
        if (_count(tester) == null) await pick(tester, 'w1');
        final keys = Focus.of(
          tester.element(
            find.descendant(of: _id(id), matching: find.byType(Text)).first,
          ),
        )..requestFocus();
        await settle(tester);
        expect(keys.hasPrimaryFocus, isTrue, reason: id);
        await tester.sendKeyEvent(key);
        await settle(tester);
        expect(_count(tester), isNull, reason: '$id, ${key.keyLabel}');
        expect(_stack(seated, ShellColumn.list), ['winter']);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
    });

    testWidgets('by the second Escape from a sidebar over the list, which the '
        'first one closes', (tester) async {
      final seated = await pump(tester, surface: small);
      await seated.openFolder(tester, 'winter');
      await pick(tester, 'w1');
      await tester.tap(_id(SemanticsIds.shellSidebarShow));
      await settle(tester);
      final folders = _id(SemanticsIds.sidebarRoot);
      Focus.of(
        tester.element(
          find.descendant(of: folders, matching: find.byType(Text)).first,
        ),
      ).requestFocus();
      await settle(tester);
      expect(folders.hitTestable(), findsOneWidget);
      await _escape(tester);
      expect(folders.hitTestable(), findsNothing);
      expect(_count(tester), 1);
      await _escape(tester);
      expect(_count(tester), isNull);
    });

    final ways = <String, Future<void> Function(WidgetTester tester)>{
      'the button beside the list': (tester) =>
          tester.tap(_id(SemanticsIds.selectionCancel)),
      'the way back': (_) => AppNavigator.goBack(),
      'a label': (tester) async {
        await tester.tap(_id(SemanticsIds.selectionLabel));
        await settle(tester);
        await tester.tap(_id(SemanticsIds.labelSwatch('blue')));
      },
      'a copy': (tester) async {
        await tester.tap(_id(SemanticsIds.selectionSendCopy));
        await settle(tester);
        await tester.tap(find.text(l10n.exportAsText));
      },
    };
    for (final MapEntry(key: name, value: end) in ways.entries) {
      testWidgets('by $name, though all of the rows are being read for it', (
        tester,
      ) async {
        final seated = await open(tester);
        final gate = seated.library.wholeReadGate = Completer<void>();
        await tester.sendKeyDownEvent(command);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await tester.sendKeyUpEvent(command);
        await settle(tester);
        expect(seated.library.wholeReads, ['winter']);
        await end(tester);
        await settle(tester);
        expect(_count(tester), isNull);
        gate.complete();
        await settle(tester);
        expect(_count(tester), isNull);
      });
    }

    testWidgets('by the first Escape under a tooltip of the picked row', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) => library.addNote(
          'long',
          'Everything I want to remember about the last long run of spring',
          folderId: 'winter',
        ),
      );
      await seated.openFolder(tester, 'winter');
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(_row('long')));
      addTearDown(mouse.removePointer);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      await tester.sendKeyDownEvent(command);
      await mouse.down(tester.getCenter(_row('long')));
      await mouse.up();
      await tester.sendKeyUpEvent(command);
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(_count(tester), 1);
      await _escape(tester);
      expect(_count(tester), isNull);
    });

    testWidgets('by a click on the empty ground, unless a key is held', (
      tester,
    ) async {
      await open(tester);
      final list = tester.getRect(find.byType(CustomScrollView));
      final ground = Offset(list.center.dx, list.bottom - 40);
      await tester.sendKeyDownEvent(command);
      await tester.tapAt(ground, kind: PointerDeviceKind.mouse);
      await tester.sendKeyUpEvent(command);
      await settle(tester);
      expect(_count(tester), 2);
      await tester.tapAt(ground, kind: PointerDeviceKind.mouse);
      await settle(tester);
      expect(_count(tester), isNull);
    });

    testWidgets('with another section', (tester) async {
      final seated = await open(tester);
      await seated.openAllNotes(tester);
      expect(seated.controller.picked, isNull);
      expect(find.text(l10n.noNoteOpen), findsOneWidget);
      await seated.openFolder(tester, 'winter');
      expect(_count(tester), isNull);
    });

    testWidgets('with the last of its rows that leaves, and not with one that '
        'is renamed', (tester) async {
      final seated = await open(tester);
      seated.library
        ..renameFolder('week', 'Week one')
        ..retitle('w1', 'Warm');
      await settle(tester);
      expect(_count(tester), 2);
      seated.library.moveFolder('week', to: 'money');
      await settle(tester);
      expect(_picked(tester), ['w1']);
      seated.library.removeNote('w1');
      await settle(tester);
      expect(_count(tester), isNull);
      expect(seated.controller.picked, isNull);
    });
  });

  group('a row that has left and is drawn still', () {
    /// Training from which s44 was moved, and which is not read since.
    Future<(SeatedListHarness, Completer<void>)> left(
      WidgetTester tester,
    ) async {
      final seated = await pump(tester);
      seated.settings[SettingsKeys.confirmDelete] = 'false';
      await seated.openFolder(tester, 'training');
      final read = seated.library.notesGate = Completer<void>();
      seated.library.moveNote('s44', to: 'week');
      await settle(tester);
      expect(_notes(tester).take(3), ['s45', 's44', 's43']);
      return (seated, read);
    }

    testWidgets('is picked by no click, and not deleted with what a stretch '
        'over it picks', (tester) async {
      final (seated, read) = await left(tester);
      await pick(tester, 's44');
      expect(_count(tester), isNull);
      await pick(tester, 's45');
      await stretch(tester, 's43');
      expect(_picked(tester), ['s45', 's43']);
      read.complete();
      await settle(tester);
      expect(_picked(tester), ['s45', 's43']);
      await tester.tap(_id(SemanticsIds.selectionDelete));
      await settle(tester);
      expect(seated.library.acts, ['delete s45', 'delete s43']);
    });

    testWidgets('is picked again once it is back', (tester) async {
      final (seated, _) = await left(tester);
      seated.library.moveNote('s44', to: 'training');
      await settle(tester);
      await pick(tester, 's44');
      expect(_picked(tester), ['s44']);
    });

    testWidgets('is picked again where the list was read without it and then '
        'with it, and nothing was said', (tester) async {
      final (seated, read) = await left(tester);
      read.complete();
      await settle(tester);
      expect(_notes(tester).take(2), ['s45', 's43']);
      seated.library.notes.update(
        's44',
        (note) => note.copyWith(folderId: 'training'),
      );
      seated.library.retitle('s45', 'Hills');
      await settle(tester);
      expect(_notes(tester).take(3), ['s45', 's44', 's43']);
      await pick(tester, 's44');
      expect(_picked(tester), ['s44']);
    });
  });

  group('a drag of what is picked', () {
    Finder chip() => find.byType(DragFeedbackChip);

    testWidgets('begins as the pointer moves, dims all of it and only it, and '
        'moves it onto a folder', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await pick(tester, 's45');
      await pick(tester, 's43');
      final before = _elements(tester);
      final drag = await tester.startGesture(
        tester.getCenter(find.text('Session 45')),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(milliseconds: 20));
      await drag.moveBy(const Offset(0, -6));
      await tester.pump(const Duration(milliseconds: 20));
      expect(chip(), findsOneWidget);
      await tester.pump();
      final pointer = tester
          .getCenter(find.text('Session 45'))
          .translate(0, -6);
      final painted = tester.getRect(
        find.descendant(of: chip(), matching: find.byType(Material)).first,
      );
      expect(painted.topLeft - pointer, ShellMetrics.dragChipOffset);
      expect(painted.height, lessThan(RowMetrics.singleLineMinHeight));
      expect(
        [
          for (final id in ['s45', 's44', 's43']) _opacity(tester, id),
        ],
        [0.4, 1, 0.4],
      );
      expect(_elements(tester), before);

      await drag.moveTo(tester.getCenter(_row('winter')));
      await settle(tester);
      await drag.up();
      await settle(tester);
      expect(seated.library.acts, ['move s45 winter', 'move s43 winter']);
      expect(_count(tester), isNull);
      expect(find.text(l10n.undo), findsOneWidget);
    });

    testWidgets('leaves picked what the folder did not take, and moves nothing '
        'that left the list meanwhile', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      for (final id in ['s45', 's44', 's43']) {
        await pick(tester, id);
      }
      seated.library.nameTaken.add('s44');
      final drag = await tester.startGesture(
        tester.getCenter(find.text('Session 45')),
        kind: PointerDeviceKind.mouse,
      );
      await drag.moveBy(const Offset(0, -6));
      await settle(tester);
      seated.library.moveNote('s43', to: 'money');
      await settle(tester);
      await drag.moveTo(tester.getCenter(_row('winter')));
      await settle(tester);
      await drag.up();
      await settle(tester);
      expect(seated.library.acts, ['move s45 winter']);
      expect(_picked(tester), ['s44']);
    });

    testWidgets('is given up with Escape: nothing is moved, nothing is dimmed, '
        'and the next one ends the selection', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await pick(tester, 's45');
      await pick(tester, 's43');
      final drag = await tester.startGesture(
        tester.getCenter(find.text('Session 45')),
        kind: PointerDeviceKind.mouse,
      );
      await drag.moveBy(const Offset(0, -6));
      await drag.moveTo(tester.getCenter(_row('winter')));
      await settle(tester);
      expect(chip(), findsOneWidget);
      expect(_opacity(tester, 's43'), 0.4);
      await _escape(tester);
      expect(chip(), findsNothing);
      expect(_opacity(tester, 's43'), 1);
      expect(_picked(tester), ['s45', 's43']);
      await drag.up();
      await settle(tester);
      expect(seated.library.acts, isEmpty);
      expect(_picked(tester), ['s45', 's43']);
      await _escape(tester);
      expect(_count(tester), isNull);
    });

    testWidgets('let go beside a folder leaves it picked and undimmed', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await pick(tester, 's45');
      final drag = await tester.startGesture(
        tester.getCenter(find.text('Session 45')),
        kind: PointerDeviceKind.mouse,
      );
      await drag.moveBy(const Offset(200, 40));
      await settle(tester);
      expect(_opacity(tester, 's45'), 0.4);
      await drag.up();
      await settle(tester);
      expect(_opacity(tester, 's45'), 1);
      expect(_picked(tester), ['s45']);
      expect(seated.library.acts, isEmpty);
    });

    testWidgets('is not begun by a click that slips, nor on a row that is not '
        'picked', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await pick(tester, 's45');
      await pick(tester, 's44');
      await tester.sendKeyDownEvent(command);
      final slip = await tester.startGesture(
        tester.getCenter(find.text('Session 45')),
        kind: PointerDeviceKind.mouse,
      );
      await slip.moveBy(const Offset(1, 1));
      await slip.moveBy(const Offset(1, 0));
      await tester.pump();
      expect(chip(), findsNothing);
      await slip.up();
      await tester.sendKeyUpEvent(command);
      await settle(tester);
      expect(_picked(tester), ['s44']);

      final other = await tester.startGesture(
        tester.getCenter(find.text('Session 42')),
        kind: PointerDeviceKind.mouse,
      );
      await other.moveBy(const Offset(0, 60));
      await tester.pump();
      expect(chip(), findsNothing);
      await other.up();
      await settle(tester);
      expect(_picked(tester), ['s44']);
    });
  });

  group('a drag that waits to be written', () {
    Future<(SeatedListHarness, Completer<void>)> dragged(
      WidgetTester tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..addFolder('autumn', 'Autumn', parentId: 'training')
          ..sortByHand('training'),
      );
      await seated.openFolder(tester, 'training');
      await pick(tester, 's45');
      final gate = seated.library.reorders.gate = Completer<void>();
      await _dragHandle(tester, 's45');
      expect(_notes(tester).take(3), ['s44', 's43', 's45']);
      return (seated, gate);
    }

    testWidgets('outlasts the end of its selection and a change of the other '
        'group, and ends with its own order', (tester) async {
      final (seated, gate) = await dragged(tester);
      await _escape(tester);
      seated.library.placeFolder('winter', -5000);
      await settle(tester);
      expect(_folders(tester), ['winter', 'autumn']);
      expect(_notes(tester).take(3), ['s44', 's43', 's45']);
      gate.complete();
      await settle(tester);
      expect(_notes(tester).take(3), ['s44', 's43', 's45']);

      seated.library.placeNote('s45', -5000);
      await settle(tester);
      expect(_notes(tester).take(3), ['s45', 's44', 's43']);
    });

    testWidgets('gives way to the order of another device that is read in '
        'place of its own', (tester) async {
      final (seated, gate) = await dragged(tester);
      final read = seated.library.notesGate = Completer<void>();
      gate.complete();
      await settle(tester);
      seated.library.placeNote('s43', -5000);
      await settle(tester);
      expect(_notes(tester).take(3), ['s44', 's43', 's45']);
      read.complete();
      await settle(tester);
      expect(_notes(tester).take(3), ['s43', 's44', 's45']);
    });

    /// The drag is written, and what is read after it has the order from before
    /// it: another device put that back meanwhile.
    Future<SeatedListHarness> putBack(WidgetTester tester) async {
      final (seated, gate) = await dragged(tester);
      final read = seated.library.notesGate = Completer<void>();
      gate.complete();
      await tester.pump();
      seated.library.placeNote('s45', -5000);
      read.complete();
      await settle(tester);
      expect(_notes(tester).take(3), ['s44', 's43', 's45']);
      return seated;
    }

    testWidgets('is let go of with the list', (tester) async {
      final seated = await putBack(tester);
      await seated.openFolder(tester, 'winter');
      expect(
        find.byType(OptimizedFolderContentPage, skipOffstage: false),
        findsOneWidget,
      );
      await tester.pump(DraggedOrder.lateness);
    });

    testWidgets('gives way to the order from before it, where that stands a '
        'while after its write', (tester) async {
      await putBack(tester);
      await tester.pump(DraggedOrder.lateness);
      expect(_notes(tester).take(3), ['s45', 's44', 's43']);
    });

    testWidgets('gives way to that order at once where the person has the list '
        'read again', (tester) async {
      await putBack(tester);
      await _escape(tester);
      await tester.tap(
        find.descendant(of: _bar, matching: find.byIcon(Icons.more_vert)),
      );
      await settle(tester);
      await tester.tap(_id(SemanticsIds.listMenuRefresh));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_notes(tester).take(3), ['s45', 's44', 's43']);
    });

    testWidgets('takes further rows at its end', (tester) async {
      final (_, gate) = await dragged(tester);
      final before = _notes(tester).take(3).toList();
      for (var i = 0; i < 3; i++) {
        await _wheel(tester, 400);
      }
      expect(_row('s20'), findsOneWidget);
      await _wheel(tester, -2000);
      expect(_notes(tester).take(3), before);
      gate.complete();
      await settle(tester);
      expect(_notes(tester).take(3), before);
    });
  });

  for (final surface in [const Size(1280, 800), small]) {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final brightness in Brightness.values) {
          testWidgets(
            'a selection overflows nowhere at a zoom of $scale, '
            '${surface.width.toInt()} wide, in $locale and ${brightness.name}',
            (tester) async {
              final errors = await layoutErrorsDuring(() async {
                final seated = await pump(
                  tester,
                  surface: surface,
                  locale: locale,
                  textScale: scale,
                  brightness: brightness,
                  library: (library) => library
                    ..addFolder(
                      'long',
                      'Preparation for the spring half marathon and after',
                      parentId: 'winter',
                    )
                    ..sortByHand('winter'),
                );
                await seated.openFolder(tester, 'winter');
                await pick(tester, 'long');
                await pick(tester, 'week');
                expect(_filled(tester), ['long', 'week']);
                expect(_id(SemanticsIds.selectionCancel), findsOneWidget);
              });
              expect(errors.map((error) => error.exceptionAsString()), isEmpty);
            },
          );
        }
      }
    }
  }
}

/// A page beside the list with something typed in it, which would ask before
/// it goes.
class _DraftPage extends StatefulWidget {
  const _DraftPage({super.key});

  @override
  State<_DraftPage> createState() => _DraftPageState();
}

class _DraftPageState extends State<_DraftPage> with RouteAware {
  final text = TextEditingController();
  final scroll = ScrollController();
  final keys = FocusNode();
  final told = <String>[];
  int asked = 0;
  VoidCallback? _release;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AppNavigator.listen(this, context);
    _release ??= ShellSeat.of(context)!.seat.guard(
      isClean: () => text.text.isEmpty,
      ask: (_) async {
        asked++;
        return false;
      },
    );
  }

  @override
  void didPush() => told.add('push');

  @override
  void didPushNext() => told.add('covered');

  @override
  void didPopNext() => told.add('shown');

  @override
  void dispose() {
    AppNavigator.unlisten(this);
    _release?.call();
    text.dispose();
    scroll.dispose();
    keys.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListView(
      controller: scroll,
      children: [
        // Of several lines, as a note is: a field of one takes all its text
        // as it gets the keys. Any has its caret brought into view then, so it
        // is where the scrolled page shows it.
        const SizedBox(height: 200),
        TextField(controller: text, focusNode: keys, maxLines: null),
        const SizedBox(height: 3000),
      ],
    ),
  );
}

Finder _id(String identifier) => find.bySemanticsIdentifier(identifier);

Finder _row(String id) => _id(SemanticsIds.browserRow(id));

Finder _inRow(String id, Finder of) =>
    find.descendant(of: _row(id), matching: of);

Finder _inDetail(Finder of) =>
    find.descendant(of: _id(SemanticsIds.shellDetail), matching: of);

/// The list's, the first of the two bars there can be.
final Finder _bar = find.byType(AppBar).first;

Finder _button(String id) =>
    find.descendant(of: _id(id), matching: find.byType(IconButton)).first;

List<String> _stack(SeatedListHarness seated, ShellColumn column) => [
  for (final entry in seated.controller.stackOf(column))
    entry.destination?.noteId ?? entry.destination?.folderId ?? 'root',
];

int? _count(WidgetTester tester) => SeatedListHarness.pickedCount(tester);

/// The rows with the fill, first to last: the picked ones, or the open note's.
List<String> _filled(WidgetTester tester) => [
  for (final shell in tester.widgetList<ContentRowShell>(
    find.byType(ContentRowShell),
  ))
    if (shell.isSelected) shell.flat!.id,
];

/// The picked rows, of which the bar says the number.
List<String> _picked(WidgetTester tester) {
  final filled = _filled(tester);
  expect(_count(tester), filled.length);
  return filled;
}

List<String> _notes(WidgetTester tester) => [
  for (final row in tester.widgetList<NoteRow>(find.byType(NoteRow)))
    row.metadata.id,
];

/// The notes whose rows stand whole in the list.
List<String> _shownNotes(WidgetTester tester) {
  final list = tester.getRect(find.byType(CustomScrollView));
  return [
    for (final id in _notes(tester))
      if (tester.getRect(_row(id)) case final row
          when row.top >= list.top && row.bottom <= list.bottom)
        id,
  ];
}

List<String> _folders(WidgetTester tester) => [
  for (final row in tester.widgetList<FolderRow>(find.byType(FolderRow)))
    row.folder.id,
];

/// What has a row's hover and its focus, told from one built anew.
List<Element> _elements(WidgetTester tester) =>
    find.byType(InkWell).evaluate().where((element) {
      var isInRow = false;
      element.visitAncestorElements((above) {
        isInRow = above.widget is ContentRowShell;
        return !isInRow;
      });
      return isInRow;
    }).toList();

double _opacity(WidgetTester tester, String id) =>
    tester.widget<Opacity>(_inRow(id, find.byType(Opacity)).first).opacity;

double _offset(WidgetTester tester) => tester
    .widget<CustomScrollView>(find.byType(CustomScrollView))
    .controller!
    .offset;

Future<void> _click(WidgetTester tester, String id) async {
  await tester.tap(_row(id), kind: PointerDeviceKind.mouse);
  await SeatedListHarness.settle(tester);
}

/// The phone's mode, by a row's menu.
Future<void> _dragMenuSelect(WidgetTester tester, String id) =>
    SeatedListHarness.selectRow(tester, _row(id));

Future<void> _escape(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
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

/// Lifts the row [id] by its handle.
Future<TestGesture> _liftHandle(WidgetTester tester, String id) async {
  final drag = await tester.startGesture(
    tester.getCenter(_inRow(id, find.byIcon(Icons.drag_handle))),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump(const Duration(milliseconds: 50));
  await drag.moveBy(const Offset(0, 6));
  await tester.pump(const Duration(milliseconds: 50));
  return drag;
}

/// Drags the picked row [id] down past two others.
Future<void> _dragHandle(WidgetTester tester, String id) async {
  final drag = await tester.startGesture(
    tester.getCenter(_inRow(id, find.byIcon(Icons.drag_handle))),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump(const Duration(milliseconds: 50));
  for (var i = 0; i < 6; i++) {
    await drag.moveBy(const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await drag.up();
  await SeatedListHarness.settle(tester);
}
