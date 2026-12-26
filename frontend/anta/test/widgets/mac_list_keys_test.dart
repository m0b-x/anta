import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/folder_row.dart';
import 'package:anta/widgets/note_row.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';
import 'support/seated_list_harness.dart';
import 'support/shell_harness.dart';

/// The keys of the Mac's notes list: one stop of Tab whose ring goes from row
/// to row, and what the keys do to the row that has it.
void main() {
  final l10n = AppLocalizationsEn();
  const settle = SeatedListHarness.settle;
  const small = Size(700, 480);
  const down = LogicalKeyboardKey.arrowDown;
  const up = LogicalKeyboardKey.arrowUp;
  const enter = LogicalKeyboardKey.enter;
  const command = LogicalKeyboardKey.metaLeft;
  const control = LogicalKeyboardKey.controlLeft;
  const shift = LogicalKeyboardKey.shiftLeft;

  Future<SeatedListHarness> pump(
    WidgetTester tester, {
    void Function(NotesLibrary library)? library,
    Size surface = const Size(1280, 800),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    useMacLayout(tester, surface: surface);
    final seated = SeatedListHarness();
    library?.call(seated.library);
    await seated.pump(
      tester,
      surface: surface,
      textScale: textScale,
      brightness: brightness,
    );
    return seated;
  }

  void hers(NotesLibrary library) => library
    ..holdsShared = true
    ..addFolder('hers', 'Hers', fromPartner: true);

  void many(NotesLibrary library) {
    for (var i = 0; i < 500; i++) {
      library.addNote('x$i', 'Extra $i', folderId: 'week');
    }
  }

  group('Tab', () {
    testWidgets('reaches the list once, on its first row, and goes on to the '
        'detail', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final beside = await _openField(tester, seated, 's1');
      beside.requestFocus();
      await settle(tester);
      expect(_ringed(tester), isEmpty);
      await _tabInto(tester);
      expect(_ringed(tester), ['winter']);
      await _press(tester, LogicalKeyboardKey.tab);
      expect(_ringed(tester), isEmpty);
      expect(_listNode(tester).hasFocus, isFalse);
      expect(beside.hasFocus, isTrue);
    });

    testWidgets('comes to the open note\'s row, and to the one that had the '
        'keys last', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final beside = await _openField(tester, seated, 's43');
      beside.requestFocus();
      await settle(tester);
      await _tabInto(tester);
      expect(_ringed(tester), ['s43']);
      await _press(tester, down);
      expect(_ringed(tester), ['s42']);
      await _press(tester, LogicalKeyboardKey.tab);
      expect(beside.hasFocus, isTrue);
      await _tabInto(tester);
      expect(_ringed(tester), ['s42']);
    });

    testWidgets('does not stop at a list with no rows', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library.addFolder('bare', 'Bare'),
      );
      await seated.openFolder(tester, 'bare');
      expect(_listNode(tester).skipTraversal, isTrue);
    });

    testWidgets('has the row be the focused node, and no other', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await _press(tester, down);
      Tristate focusOf(String id) => tester
          .getSemantics(_row(id))
          .getSemanticsData()
          .flagsCollection
          .isFocused;
      expect(focusOf('s45'), Tristate.isTrue);
      expect(focusOf('s44'), Tristate.isFalse);
      expect(focusOf('winter'), Tristate.isFalse);

      tester.semantics.performAction(
        find.semantics.byPredicate(
          (node) => node.identifier == SemanticsIds.browserRow('s43'),
        ),
        SemanticsAction.focus,
      );
      await settle(tester);
      expect(focusOf('s43'), Tristate.isTrue);
      expect(focusOf('s45'), Tristate.isFalse);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
      handle.dispose();
    });
  });

  group('a click', () {
    testWidgets('leaves no ring until a key is pressed, and the arrows go on '
        'from its row', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's43');
      expect(_ringed(tester), isEmpty);
      await tester.sendKeyDownEvent(shift);
      await tester.sendKeyUpEvent(shift);
      await settle(tester);
      expect(_ringed(tester), isEmpty, reason: 'a modifier alone is no key');
      await _press(tester, down);
      expect(_ringed(tester), ['s42']);
      expect(_stack(seated, ShellColumn.detail), ['s43']);
      await _click(tester, 's45');
      expect(_ringed(tester), isEmpty);
    });

    testWidgets('on a row elsewhere has them on the note it opened', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's45');
      await _openField(tester, seated, 's42');
      await _press(tester, up);
      expect(_ringed(tester), ['s43']);
    });
  });

  group('the arrows', () {
    testWidgets('go over both groups and past their labels, and stay at an '
        'end', (tester) async {
      final seated = await pump(
        tester,
        library: (library) =>
            library.addFolder('autumn', 'Autumn', parentId: 'winter'),
      );
      await seated.openFolder(tester, 'winter');
      final walked = <String>[];
      for (var i = 0; i < 4; i++) {
        await _press(tester, down);
        walked.addAll(_ringed(tester));
      }
      expect(walked, ['autumn', 'week', 'w1', 'w1']);
      walked.clear();
      for (var i = 0; i < 3; i++) {
        await _press(tester, up);
        walked.addAll(_ringed(tester));
      }
      expect(walked, ['week', 'autumn', 'autumn']);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
    });

    testWidgets('walk a partner\'s folder like the others', (tester) async {
      final seated = await pump(tester, library: hers);
      await seated.openRoot(tester);
      await _press(tester, LogicalKeyboardKey.end);
      expect(_ringed(tester), ['hers']);
      await _press(tester, up);
      expect(_ringed(tester), isNot(contains('hers')));
      expect(_ringed(tester), hasLength(1));
    });

    testWidgets('bring the row into view with the one after it', (
      tester,
    ) async {
      final seated = await pump(tester, surface: small);
      await seated.openFolder(tester, 'training');
      Rect list() => tester.getRect(find.byType(CustomScrollView));
      void isInView(String id) {
        final row = tester.getRect(_row(id));
        expect(row.top, greaterThanOrEqualTo(list().top - 0.01), reason: id);
        expect(row.bottom, lessThanOrEqualTo(list().bottom + 0.01), reason: id);
      }

      await _press(tester, down);
      await _press(tester, down);
      for (var i = 44; i > 34; i--) {
        await _press(tester, down);
        expect(_ringed(tester), ['s$i']);
        isInView('s$i');
        isInView('s${i - 1}');
      }
      final reached = _offset(tester);
      expect(reached, greaterThan(0));
      await _press(tester, up);
      expect(_offset(tester), reached, reason: 'both are in view');
      for (var i = 37; i < 45; i++) {
        await _press(tester, up);
        expect(_ringed(tester), ['s$i']);
        isInView('s$i');
        isInView('s${i + 1}');
      }
      await _press(tester, up);
      await _press(tester, up);
      expect(_ringed(tester), ['winter']);
      expect(_offset(tester), 0, reason: 'the label over the first row too');
    });

    testWidgets('read the next page at the last row that is loaded, and go on '
        'into it', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final gate = seated.library.nextPageGate = Completer<void>();
      for (var i = 0; i < 21; i++) {
        await _press(tester, down);
      }
      expect(_ringed(tester), ['s26']);
      await _press(tester, down);
      expect(_ringed(tester), ['s26']);
      gate.complete();
      await settle(tester);
      expect(_ringed(tester), ['s25']);
      await _press(tester, down);
      expect(_ringed(tester), ['s24']);
    });

    testWidgets('give up what they waited for with another key, and ask again '
        'after a read that failed', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final gate = seated.library.nextPageGate = Completer<void>();
      for (var i = 0; i < 22; i++) {
        await _press(tester, down);
      }
      await _press(tester, up);
      gate.complete();
      await settle(tester);
      expect(_ringed(tester), ['s27']);

      seated.library
        ..nextPageGate = null
        ..failsNextPages = true;
      for (var i = 0; i < 22; i++) {
        await _press(tester, down);
      }
      expect(_ringed(tester), ['s6']);
      seated.library.failsNextPages = false;
      await _press(tester, down);
      expect(_ringed(tester), ['s5']);
    });

    testWidgets('held down go through 500 notes with the key, and build no '
        'more rows than the window shows', (tester) async {
      final seated = await pump(tester, library: many);
      await seated.openFolder(tester, 'week');
      await _press(tester, down);
      final page = tester.widget(find.byType(CustomScrollView));
      final shown = _built(tester);
      await tester.sendKeyDownEvent(down);
      for (var i = 0; i < 700; i++) {
        await tester.sendKeyRepeatEvent(down);
        await tester.pump(const Duration(milliseconds: 33));
        if (i == 5) {
          expect(
            tester.widget(find.byType(CustomScrollView)),
            same(page),
            reason: 'a step builds no page',
          );
        }
        expect(_built(tester), lessThan(shown + 12));
        expect(_ringed(tester), hasLength(1));
      }
      await tester.sendKeyUpEvent(down);
      await settle(tester);
      expect(_ringed(tester), ['d1']);
      expect(_row('d1'), findsOneWidget);
    });

    testWidgets('with Shift pick from where they began, as a Shift-click '
        'does', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await _press(tester, down);
      await _press(tester, down, held: shift);
      expect(_picked(tester), ['s45', 's44']);
      expect(_ringed(tester), ['s44']);
      await _press(tester, up, held: shift);
      expect(_picked(tester), ['s45']);
      await _press(tester, up, held: shift);
      expect(_picked(tester), ['winter', 's45']);

      await _press(tester, down);
      expect(_picked(tester), ['winter', 's45']);
      expect(_ringed(tester), ['s45']);
      await _press(tester, down);
      await _press(tester, down);
      await _press(tester, down, held: shift);
      expect(_picked(tester), ['winter', 's45', 's43', 's42']);
    });

    testWidgets('with Shift go on from a clicked row, the open one, over a '
        'partner\'s folder', (tester) async {
      final seated = await pump(tester, library: hers);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's44');
      await _press(tester, down, held: shift);
      expect(_picked(tester), ['s44', 's43']);

      await seated.openRoot(tester);
      await _press(tester, LogicalKeyboardKey.end);
      await _press(tester, up);
      final last = _ringed(tester).single;
      await _press(tester, down, held: shift);
      expect(_ringed(tester), ['hers']);
      expect(_picked(tester), [last]);
    });

    testWidgets('across do nothing, and take the keys to no other column', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _openField(tester, seated, 's1');
      await _press(tester, down);
      final ring = _ringed(tester);
      for (final key in [
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
      ]) {
        await _press(tester, key);
        expect(_ringed(tester), ring);
        expect(_listNode(tester).hasPrimaryFocus, isTrue);
      }
    });
  });

  group('Home and End', () {
    testWidgets('go to the first and the very last row, read or not', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _press(tester, LogicalKeyboardKey.end);
      await settle(tester);
      expect(_ringed(tester), ['s1']);
      final list = tester.getRect(find.byType(CustomScrollView));
      expect(
        tester.getRect(_row('s1')).bottom,
        lessThanOrEqualTo(list.bottom + 0.01),
      );
      await _press(tester, LogicalKeyboardKey.home);
      expect(_ringed(tester), ['winter']);
      expect(_offset(tester), 0);
    });
  });

  group('Return', () {
    testWidgets('opens the row and leaves the keys in the list', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await _press(tester, down);
      await _press(tester, enter);
      expect(_stack(seated, ShellColumn.detail), ['s45']);
      expect(_listNode(tester).hasPrimaryFocus, isTrue);
      expect(_ringed(tester), ['s45']);
      await _press(tester, down);
      await _press(tester, LogicalKeyboardKey.numpadEnter);
      expect(_stack(seated, ShellColumn.detail), ['s44']);
      expect(_ringed(tester), ['s44']);
    });

    testWidgets('on a folder leaves them in its list, ringed on the first row, '
        'and a way back on the folder', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      await _press(tester, down);
      expect(_ringed(tester), ['week']);
      await tester.sendKeyDownEvent(enter);
      await settle(tester);
      await tester.sendKeyUpEvent(enter);
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      expect(_ringed(tester), ['d1']);
      await AppNavigator.goBack();
      await settle(tester);
      expect(_ringed(tester), ['week']);
    });

    testWidgets('ends a selection, and opens the row alone', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await _press(tester, down);
      await _press(tester, down, held: shift);
      await _press(tester, enter);
      expect(_count(tester), isNull);
      expect(_stack(seated, ShellColumn.detail), ['s44']);
    });

    testWidgets('with Control opens the row\'s menu at the row, and the keys '
        'are back after it', (tester) async {
      final seated = await pump(tester, library: hers);
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await _press(tester, down);
      await _press(tester, enter, held: control);
      final entry = _id(SemanticsIds.rowActionRename);
      expect(entry, findsOneWidget);
      expect(_ringed(tester), ['s45']);
      expect(
        tester.getRect(entry).left,
        greaterThanOrEqualTo(tester.getRect(_row('s45')).left),
      );
      await _press(tester, LogicalKeyboardKey.escape);
      expect(entry, findsNothing);
      expect(_ringed(tester), ['s45']);
      expect(_listNode(tester).hasPrimaryFocus, isTrue);

      await _press(tester, down, held: shift);
      await _press(tester, enter, held: control);
      expect(entry, findsNothing, reason: 'the selection\'s menu');
      expect(_id(SemanticsIds.rowActionMove), findsOneWidget);
      await _press(tester, LogicalKeyboardKey.escape);
      expect(_picked(tester), ['s45', 's44']);

      await seated.openRoot(tester);
      await _press(tester, LogicalKeyboardKey.end);
      await _press(tester, enter, held: control);
      expect(_id(SemanticsIds.rowActionReason), findsOneWidget);
    });

    testWidgets('with Control finds a row that was scrolled away', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await _press(tester, down);
      for (var i = 0; i < 4; i++) {
        await _wheel(tester, 500);
      }
      expect(_row('s45'), findsNothing);
      await _press(tester, enter, held: control);
      await settle(tester);
      expect(_row('s45'), findsOneWidget);
      expect(_id(SemanticsIds.rowActionRename), findsOneWidget);
    });
  });

  group('delete with Command', () {
    Future<void> delete(WidgetTester tester) =>
        _press(tester, LogicalKeyboardKey.backspace, held: command);

    testWidgets('asks and deletes the row, and the ring is on the one in its '
        'place', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await _press(tester, down);
      await _press(tester, down);
      await delete(tester);
      expect(find.text(l10n.deleteNote), findsOneWidget);
      await _press(tester, down);
      await tester.tap(find.widgetWithText(TextButton, l10n.cancel).last);
      await settle(tester);
      expect(seated.library.acts, isEmpty);

      await delete(tester);
      await tester.tap(_id(SemanticsIds.sheetConfirm));
      await settle(tester);
      expect(seated.library.acts, ['delete s44']);
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      expect(_ringed(tester), ['s43']);
      expect(_listNode(tester).hasPrimaryFocus, isTrue);
    });

    testWidgets('asks nothing where the setting says so, and deletes what is '
        'picked before the row', (tester) async {
      final seated = await pump(tester);
      seated.settings[SettingsKeys.confirmDelete] = 'false';
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await _press(tester, down);
      await _press(tester, down, held: shift);
      await _press(tester, down);
      expect(_ringed(tester), ['s43']);
      await delete(tester);
      expect(seated.library.acts, ['delete s45', 'delete s44']);
      expect(_count(tester), isNull);
      expect(_ringed(tester), ['s43']);
      await delete(tester);
      expect(seated.library.acts.last, 'delete s43');
      expect(_ringed(tester), ['s42']);
      await _press(tester, up);
      expect(_ringed(tester), ['winter']);
      await delete(tester);
      expect(seated.library.acts.last, 'delete winter');
      expect(_ringed(tester), ['s42']);
    });

    testWidgets('goes up from the last row, and says nothing to a partner\'s '
        'folder', (tester) async {
      final seated = await pump(tester, library: hers);
      seated.settings[SettingsKeys.confirmDelete] = 'false';
      await seated.openFolder(tester, 'winter');
      await _press(tester, LogicalKeyboardKey.end);
      expect(_ringed(tester), ['w1']);
      await delete(tester);
      expect(_ringed(tester), ['week']);

      await seated.openRoot(tester);
      await _press(tester, LogicalKeyboardKey.end);
      seated.library.acts.clear();
      await delete(tester);
      expect(_ringed(tester), ['hers']);
      expect(seated.library.acts, isEmpty);
    });
  });

  group('Select All', () {
    testWidgets('picks every row of the folder, those not loaded as well, and '
        'builds no more of them', (tester) async {
      final seated = await pump(tester, library: many);
      await seated.openFolder(tester, 'week');
      final built = _built(tester);
      final reads = seated.library.noteReads.length;
      await _press(tester, LogicalKeyboardKey.keyA, held: command);
      expect(_count(tester), 501);
      expect(_built(tester), built);
      expect(seated.library.noteReads.length, reads);
      expect(seated.library.wholeReads, ['week']);
      await _press(tester, LogicalKeyboardKey.escape);
      expect(_count(tester), isNull);
    });

    testWidgets('leaves out a partner\'s folder, and picks nothing once '
        'something else was picked meanwhile', (tester) async {
      final seated = await pump(tester, library: hers);
      await seated.openRoot(tester);
      await _press(tester, LogicalKeyboardKey.keyA, held: command);
      expect(_picked(tester), isNot(contains('hers')));
      expect(_count(tester), greaterThan(1));

      await seated.openFolder(tester, 'training');
      final gate = seated.library.wholeReadGate = Completer<void>();
      await _press(tester, LogicalKeyboardKey.keyA, held: command);
      await _click(tester, 's44');
      gate.complete();
      await settle(tester);
      expect(_count(tester), isNull);
      expect(_stack(seated, ShellColumn.detail), ['s44']);
    });

    testWidgets('is the menu bar\'s while the list has the keys, and only '
        'then', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final beside = await _openField(tester, seated, 's1');
      bool isEnabled() =>
          AppCommands.instance
              .bindingOf(AppCommandId.selectAll)
              ?.read()
              .isEnabled ??
          false;
      _listNode(tester).requestFocus();
      await settle(tester);
      expect(isEnabled(), isTrue);
      AppCommands.instance.invoke(AppCommandId.selectAll);
      await settle(tester);
      expect(_count(tester), 46);
      await _press(tester, LogicalKeyboardKey.escape);

      beside.requestFocus();
      await settle(tester);
      expect(beside.hasPrimaryFocus, isTrue);
      AppCommands.instance.invoke(AppCommandId.selectAll);
      await settle(tester);
      expect(_count(tester), isNull, reason: 'the field answers for itself');

      await seated.openAllNotes(tester);
      _listNode(tester).requestFocus();
      await settle(tester);
      expect(isEnabled(), isFalse);
    });
  });

  group('the keys do nothing', () {
    testWidgets('that the list has no use for, and leave them to others', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      final ring = _ringed(tester);
      for (final (key, held) in [
        (LogicalKeyboardKey.keyJ, null),
        (LogicalKeyboardKey.space, null),
        (LogicalKeyboardKey.escape, null),
        (LogicalKeyboardKey.backspace, null),
        (down, command),
        (LogicalKeyboardKey.keyA, control),
      ]) {
        if (held != null) await tester.sendKeyDownEvent(held);
        expect(await tester.sendKeyDownEvent(key), isFalse, reason: '$key');
        await tester.sendKeyUpEvent(key);
        if (held != null) await tester.sendKeyUpEvent(held);
      }
      await settle(tester);
      expect(_ringed(tester), ring);
      expect(_count(tester), isNull);
      expect(seated.library.acts, isEmpty);
    });

    testWidgets('while the search field has them', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await SeatedListHarness.openSearch(tester);
      await settle(tester);
      expect(_listNode(tester).hasPrimaryFocus, isFalse);
      expect(_listNode(tester).hasFocus, isTrue);
      await _press(tester, down);
      await _press(tester, enter);
      await _press(tester, LogicalKeyboardKey.backspace, held: command);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
      expect(seated.library.acts, isEmpty);
      expect(find.text(l10n.deleteFolder), findsNothing);
    });

    testWidgets('under a menu and under a dialog', (tester) async {
      final seated = await pump(tester);
      seated.settings[SettingsKeys.confirmDelete] = 'false';
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await _press(tester, enter, held: control);
      await _press(tester, LogicalKeyboardKey.backspace, held: command);
      await _press(tester, LogicalKeyboardKey.keyA, held: command);
      await _press(tester, LogicalKeyboardKey.escape);
      expect(_ringed(tester), ['winter']);

      await _press(tester, enter, held: control);
      await tester.tap(_id(SemanticsIds.rowActionRename));
      await settle(tester);
      await _press(tester, LogicalKeyboardKey.end);
      await _press(tester, LogicalKeyboardKey.keyA, held: command);
      expect(seated.library.acts, isEmpty);
      expect(_count(tester), isNull);
    });

    testWidgets('in the detail, and in a list under another page', (
      tester,
    ) async {
      final seated = await pump(tester);
      seated.settings[SettingsKeys.confirmDelete] = 'false';
      await seated.openFolder(tester, 'training');
      final beside = await _openField(tester, seated, 's44');
      beside.requestFocus();
      await settle(tester);
      await _press(tester, down);
      await _press(tester, LogicalKeyboardKey.backspace, held: command);
      expect(_ringed(tester), isEmpty);

      _listNode(tester).requestFocus();
      await _press(tester, down);
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      await _press(tester, down);
      await _press(tester, LogicalKeyboardKey.backspace, held: command);
      expect(seated.library.acts, isEmpty);
    });
  });

  group('in All notes and in Recent', () {
    testWidgets('the same keys do the same, but for those that pick', (
      tester,
    ) async {
      final seated = await pump(tester);
      seated.settings[SettingsKeys.confirmDelete] = 'false';
      for (final open in [seated.openAllNotes, seated.openRecent]) {
        seated.library.acts.clear();
        await open(tester);
        final [first, second, third, ...] = _rows(tester);
        await _press(tester, down);
        expect(_ringed(tester), [first]);
        await _press(tester, down);
        await _press(tester, enter);
        expect(_stack(seated, ShellColumn.detail), [second]);
        await _press(tester, down, held: shift);
        await _press(tester, LogicalKeyboardKey.keyA, held: command);
        expect(_count(tester), isNull);
        expect(_ringed(tester), [second]);
        await _press(tester, enter, held: control);
        expect(_id(SemanticsIds.rowActionRename), findsOneWidget);
        await _press(tester, LogicalKeyboardKey.escape);
        await _press(tester, up);
        await _press(tester, LogicalKeyboardKey.backspace, held: command);
        expect(seated.library.acts, ['delete $first']);
        expect(_ringed(tester), [second]);
        await _press(tester, LogicalKeyboardKey.end);
        await settle(tester);
        expect(_ringed(tester), [_rows(tester).last]);
        await _press(tester, LogicalKeyboardKey.home);
        expect(_ringed(tester), [second]);
        await _click(tester, third);
        await _press(tester, up);
        expect(_ringed(tester), [second]);
      }
    });
  });

  group('a list read again', () {
    testWidgets('leaves the ring on its row, by a save, a rename, a move of '
        'others and a sort', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's42');
      await _press(tester, up);
      expect(_ringed(tester), ['s43']);
      final offset = _offset(tester);
      seated.library
        ..saveNote('s42')
        ..retitle('s43', 'Renamed')
        ..moveNote('s45', to: 'money');
      await settle(tester);
      expect(_ringed(tester), ['s43']);
      expect(_offset(tester), offset);
      expect(_listNode(tester).hasPrimaryFocus, isTrue);
      await _press(tester, up);
      expect(_ringed(tester), ['s44']);
    });

    testWidgets('has the ring on the nearest row as its own leaves', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await _press(tester, down);
      seated.library
        ..removeNote('s45')
        ..moveNote('s44', to: 'money');
      await settle(tester);
      expect(_ringed(tester), ['s43']);
      seated.library.moveFolder('winter', to: 'money');
      await settle(tester);
      expect(_ringed(tester), ['s43']);
      await _press(tester, up);
      expect(_ringed(tester), ['s43']);
    });

    testWidgets('has it follow its row through another device\'s order', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) => library.sortByHand('training'),
      );
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await _press(tester, down);
      expect(_ringed(tester), ['s45']);
      seated.library.placeNote('s45', 2600);
      await settle(tester);
      expect(_rows(tester).indexOf('s45'), greaterThan(1));
      expect(_ringed(tester), ['s45']);
    });
  });

  for (final surface in [const Size(1280, 800), small]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final brightness in Brightness.values) {
        testWidgets('the ring takes no room at a zoom of $scale, '
            '${surface.width.toInt()} wide, in ${brightness.name}', (
          tester,
        ) async {
          final errors = await layoutErrorsDuring(() async {
            final seated = await pump(
              tester,
              surface: surface,
              textScale: scale,
              brightness: brightness,
            );
            await seated.openFolder(tester, 'training');
            final before = tester.getRect(_row('winter'));
            await _press(tester, down);
            expect(_ringed(tester), ['winter']);
            expect(tester.getRect(_row('winter')), before);
            for (var i = 0; i < 24; i++) {
              await _press(tester, down);
            }
            final list = tester.getRect(find.byType(CustomScrollView));
            final row = tester.getRect(_row(_ringed(tester).single));
            expect(row.top, greaterThanOrEqualTo(list.top - 0.01));
            expect(row.bottom, lessThanOrEqualTo(list.bottom + 0.01));
          });
          expect(errors.map((error) => error.exceptionAsString()), isEmpty);
        });
      }
    }
  }
}

Finder _id(String identifier) => find.bySemanticsIdentifier(identifier);

Finder _row(String id) => _id(SemanticsIds.browserRow(id));

FocusNode _listNode(WidgetTester tester) =>
    Focus.of(tester.element(find.byType(CustomScrollView)));

List<String> _rows(WidgetTester tester) => [
  for (final shell in tester.widgetList<ContentRowShell>(
    find.byType(ContentRowShell),
  ))
    shell.flat!.id,
];

int _built(WidgetTester tester) =>
    find.byType(NoteRow).evaluate().length +
    find.byType(FolderRow).evaluate().length;

List<String> _stack(SeatedListHarness seated, ShellColumn column) => [
  for (final entry in seated.controller.stackOf(column))
    entry.destination?.noteId ?? entry.destination?.folderId ?? 'root',
];

int? _count(WidgetTester tester) => SeatedListHarness.pickedCount(tester);

List<String> _picked(WidgetTester tester) => [
  for (final shell in tester.widgetList<ContentRowShell>(
    find.byType(ContentRowShell),
  ))
    if (shell.isSelected) shell.flat!.id,
];

/// The rows that draw a ring, whoever it is of.
List<String> _ringed(WidgetTester tester) => [
  for (final id in _rows(tester))
    if (find
        .descendant(
          of: _row(id),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.position == DecorationPosition.foreground &&
                (widget.decoration as BoxDecoration).border?.top.width ==
                    ShellMetrics.focusRingWidth,
          ),
        )
        .evaluate()
        .isNotEmpty)
      id,
];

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

/// Presses Shift and Tab from the detail until the list has the keys, once.
Future<void> _tabInto(WidgetTester tester) =>
    _press(tester, LogicalKeyboardKey.tab, held: LogicalKeyboardKey.shiftLeft);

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

/// Opens the note [id] beside the list as a page with a field, and answers
/// what has its keys.
Future<FocusNode> _openField(
  WidgetTester tester,
  SeatedListHarness seated,
  String id,
) async {
  final keys = FocusNode();
  addTearDown(keys.dispose);
  unawaited(
    seated.shell.open(
      SeatedListHarness.notePlace(id, folderId: 'training'),
      page: Scaffold(body: TextField(focusNode: keys, maxLines: null)),
    ),
  );
  await SeatedListHarness.settle(tester);
  return keys;
}
