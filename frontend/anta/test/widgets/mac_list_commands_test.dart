import 'dart:async';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/label_dot.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/seated_list_harness.dart';
import 'support/shell_harness.dart';

/// What the Mac's notes lists answer the menu bar with (N6 of
/// `docs/macos-notes.md`): of which rows each command is, where it is on, and
/// that the menu bar hears of it. What the bar draws of an answer is
/// `app_menu_bar_test.dart`'s to say.
void main() {
  final l10n = AppLocalizationsEn();
  const settle = SeatedListHarness.settle;
  const down = LogicalKeyboardKey.arrowDown;
  const command = LogicalKeyboardKey.metaLeft;
  const shift = LogicalKeyboardKey.shiftLeft;

  // By the names of the menu's lines, in its order.
  const ofRows = ['rename', 'moveToFolder', 'setLabel', 'sendCopy', 'delete'];
  const ofPicked = ['moveToFolder', 'setLabel', 'sendCopy', 'delete'];
  const withoutKeys = ['rename', 'moveToFolder', 'setLabel', 'sendCopy'];

  Future<SeatedListHarness> pump(
    WidgetTester tester, {
    void Function(NotesLibrary library)? library,
    Size surface = const Size(1280, 800),
  }) async {
    final seated = SeatedListHarness();
    library?.call(seated.library);
    await seated.pump(tester, surface: surface);
    return seated;
  }

  void hers(NotesLibrary library) => library
    ..holdsShared = true
    ..addFolder('hers', 'Hers', fromPartner: true)
    ..addNote('h1', 'Hers', folderId: 'hers', fromPartner: true);

  Future<void> pick(WidgetTester tester, String id) =>
      SeatedListHarness.clickWith(tester, command, _row(id));

  group('what is picked', () {
    testWidgets('is nothing while no row shows that it is, and never the '
        'folder of the list', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      expect(_onOf(ofRows), isEmpty);
      // The keys are on it by a click, and nothing says so.
      await _click(tester, 'week');
      await AppNavigator.goBack();
      await settle(tester);
      expect(_ringed(tester), isEmpty);
      expect(_onOf(ofRows), isEmpty);
    });

    testWidgets('is the row with the ring before the open note, and only '
        'while the ring is in view', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's45');
      expect(_onOf(ofRows), ofRows);
      await _label(tester, ItemLabel.red);
      expect(seated.library.acts, ['label s45 red']);
      expect(_check(AppCommandId.setLabel), ItemLabel.red.displayName(l10n));

      await _press(tester, down);
      expect(_ringed(tester), ['s44']);
      expect(_check(AppCommandId.setLabel), l10n.labelNone);
      await _label(tester, ItemLabel.teal);
      expect(seated.library.acts.last, 'label s44 teal');

      for (var i = 0; i < 4; i++) {
        await _wheel(tester, 500);
      }
      expect(_check(AppCommandId.setLabel), ItemLabel.red.displayName(l10n));
      await _label(tester, ItemLabel.blue);
      expect(seated.library.acts.last, 'label s45 blue');
    });

    testWidgets('is nothing once the ring of the only row marked is scrolled '
        'out of view, and that row again as it is back', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      expect(_onOf(ofRows), ofRows);
      for (var i = 0; i < 4; i++) {
        await _wheel(tester, 500);
      }
      expect(_onOf(ofRows), isEmpty);
      for (var i = 0; i < 4; i++) {
        await _wheel(tester, -500);
      }
      expect(_onOf(ofRows), ofRows);
    });

    testWidgets('is nothing while the list goes to a row or reads on to its '
        'last, whatever is open, and the row it came to once it is there', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) {
          for (var i = 0; i < 500; i++) {
            library.addNote('x$i', 'Extra $i', folderId: 'week');
          }
        },
      );
      await seated.openFolder(tester, 'week');
      await _click(tester, 'x499');
      expect(_onOf(ofRows), ofRows);

      // Its rows are read a page at a time.
      final page = seated.library.notesGate = Completer<void>();
      await _press(tester, LogicalKeyboardKey.end);
      expect(_onOf(ofRows), isEmpty);
      final heard = <List<String>>[];
      void hear() => heard.add(_onOf(ofRows));
      AppCommands.instance.addListener(hear);
      seated.library.notesGate = null;
      page.complete();
      for (var i = 0; i < 5; i++) {
        await settle(tester);
      }
      AppCommands.instance.removeListener(hear);
      expect(_ringed(tester), ['d1']);
      expect(_onOf(ofRows), ofRows);
      final there = heard.indexWhere((on) => on.isNotEmpty);
      expect(there, greaterThan(10));
      expect(heard.skip(there), everyElement(ofRows), reason: 'on just once');

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump(const Duration(milliseconds: 16));
      expect(_onOf(ofRows), isEmpty);
      await settle(tester);
      expect(_ringed(tester), ['x499']);
      expect(_onOf(ofRows), ofRows);

      await seated.openAllNotes(tester);
      await _press(tester, down);
      expect(_onOf(ofRows), ofRows);
      seated.library.notesGate = Completer<void>();
      await _press(tester, LogicalKeyboardKey.end);
      expect(_onOf(ofRows), isEmpty);
    });

    testWidgets('is nothing while the window is too low to show the ring, and '
        'that row again once it is not', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      for (var i = 0; i < 9; i++) {
        await _press(tester, down);
      }
      final list = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      expect(list.controller!.offset, 0);
      expect(_onOf(ofRows), ofRows);
      tester.view.physicalSize = const Size(1280, 480);
      await settle(tester);
      expect(list.controller!.offset, 0);
      expect(_onOf(ofRows), isEmpty);
      tester.view.physicalSize = const Size(1280, 800);
      await settle(tester);
      expect(_onOf(ofRows), ofRows);
    });

    testWidgets('is nothing while there are no rows, by a sort that is read or '
        'could not be, and that row again once they are back', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      await _press(tester, down);
      await _press(tester, down);
      expect(_ringed(tester), ['w1']);
      final marked = _onOf([...ofRows, 'selectAll']);
      expect(marked, [...ofRows, 'selectAll']);

      final reads = seated.library.notesGate = Completer<void>();
      await _runLine(
        tester,
        AppCommandId.sortNotes,
        '${l10n.sortByTitle} (A-Z)',
      );
      expect(find.byType(ContentRowShell), findsNothing);
      expect(_onOf(marked), isEmpty);
      seated.library.notesGate = null;
      reads.complete();
      await settle(tester);
      expect(_ringed(tester), ['w1']);
      expect(_onOf(marked), marked);

      final fails = seated.library.subfoldersGate = Completer<void>();
      await _runLine(
        tester,
        AppCommandId.sortFolders,
        '${l10n.sortByName} (Z-A)',
      );
      seated.library.subfoldersGate = null;
      fails.completeError(StateError('not read'));
      await settle(tester);
      expect(find.textContaining('not read'), findsOneWidget);
      expect(_onOf(marked), isEmpty);
      // Its key is the list's own, its line off or not.
      await _press(tester, LogicalKeyboardKey.keyA, held: command);
      expect(SeatedListHarness.pickedCount(tester), isNull);
      await _run(tester, AppCommandId.refreshList);
      expect(_ringed(tester), ['w1']);
      expect(_onOf(marked), marked);

      // What is picked stays meant, whose number the toolbar says.
      await pick(tester, 'week');
      await pick(tester, 'w1');
      expect(_picked(tester), ['week', 'w1']);
      final again = seated.library.subfoldersGate = Completer<void>();
      await _runLine(
        tester,
        AppCommandId.sortFolders,
        '${l10n.sortByName} (A-Z)',
      );
      expect(find.byType(ContentRowShell), findsNothing);
      expect(SeatedListHarness.pickedCount(tester), 2);
      expect(_onOf(ofRows), ofPicked);
      seated.library.subfoldersGate = null;
      again.completeError(StateError('not read'));
      await settle(tester);
      expect(find.textContaining('not read'), findsOneWidget);
      expect(SeatedListHarness.pickedCount(tester), 2);
      expect(_onOf(ofRows), ofPicked);
    });

    testWidgets('is the open note while the keys are in it, and nothing in a '
        'list that has it not', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final keys = await _openField(tester, seated, 's44');
      keys.requestFocus();
      await settle(tester);
      expect(_onOf(ofRows), withoutKeys);
      await _label(tester, ItemLabel.green);
      expect(seated.library.acts, ['label s44 green']);

      unawaited(
        seated.shell.open(
          SeatedListHarness.notePlace('m1', folderId: 'money'),
          page: const StubPage('m1'),
        ),
      );
      await settle(tester);
      expect(_onOf(ofRows), isEmpty);
    });

    testWidgets('is nothing while the keys are in the sidebar, whose folders '
        'have no command of these, but for what is picked', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's45');
      expect(_onOf(ofRows), ofRows);
      var heard = _all();
      void hear() => heard = _all();
      AppCommands.instance.addListener(hear);
      addTearDown(() => AppCommands.instance.removeListener(hear));

      final folder = Focus.of(
        tester.element(
          find.descendant(
            of: _id(SemanticsIds.sidebarFolder('money')),
            matching: find.byIcon(Icons.folder_outlined),
          ),
        ),
      );
      folder.requestFocus();
      await settle(tester);
      expect(folder.hasPrimaryFocus, isTrue);
      expect(_onOf(ofRows), isEmpty);
      expect(heard, _all());
      // What is no row's does not ask where the keys are.
      const ofTheList = ['newNote', 'newFolder', 'sortNotes', 'refreshList'];
      expect(_onOf(ofTheList), ofTheList);

      // Neither the sidebar nor the search field is on a page.
      tester
          .widget<EditableText>(SeatedListHarness.searchField)
          .focusNode
          .requestFocus();
      await settle(tester);
      expect(SeatedListHarness.searchHasKeys(tester), isTrue);
      expect(_onOf(ofRows), withoutKeys);
      expect(heard, _all());
      _listNode(tester).requestFocus();
      await settle(tester);
      expect(_onOf(ofRows), ofRows);

      await pick(tester, 's44');
      expect(_picked(tester), ['s45', 's44']);
      folder.requestFocus();
      await settle(tester);
      expect(folder.hasPrimaryFocus, isTrue);
      expect(_onOf(ofRows), ['moveToFolder', 'setLabel', 'sendCopy']);
      expect(heard, _all());
    });

    testWidgets('is the open note after a click in the sidebar, which leaves '
        'the keys where they are', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's45');
      await tester.tap(
        _id(SemanticsIds.sidebarFolder('training')),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      expect(_onOf(ofRows), ofRows);
    });

    testWidgets('is the selection where one stands, whatever is open, and '
        'none while its mode has none', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's45');
      await pick(tester, 's43');
      expect(_picked(tester), ['s45', 's43']);
      expect(_onOf(ofRows), ofPicked);
      await pick(tester, 's45');
      expect(_picked(tester), ['s43']);
      expect(_onOf(ofRows), ofRows);
      await _label(tester, ItemLabel.pink);
      expect(seated.library.acts, ['label s43 pink']);
      expect(SeatedListHarness.pickedCount(tester), isNull);

      await SeatedListHarness.selectRow(tester, _row('s42'));
      await _click(tester, 's42');
      expect(SeatedListHarness.pickedCount(tester), 0);
      expect(_onOf(ofRows), isEmpty);
    });

    testWidgets('is no row of the partner\'s, nor another instead of it', (
      tester,
    ) async {
      final seated = await pump(tester, library: hers);
      await seated.openRoot(tester);
      await _press(tester, LogicalKeyboardKey.end);
      expect(_ringed(tester), ['hers']);
      expect(_onOf(ofRows), isEmpty);

      await seated.openAllNotes(tester);
      await _click(tester, 'm1');
      await _press(tester, LogicalKeyboardKey.home);
      expect(_ringed(tester), ['h1']);
      expect(_onOf(ofRows), isEmpty);
      await _press(tester, down);
      expect(_ringed(tester), ['m1']);
      expect(_onOf(ofRows), ofRows);
    });

    testWidgets('is no row that has left and is drawn still', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await _press(tester, down);
      expect(_ringed(tester), ['s45']);
      expect(_onOf(ofRows), ofRows);
      final read = seated.library.notesGate = Completer<void>();
      seated.library.moveNote('s45', to: 'week');
      await settle(tester);
      expect(_ringed(tester), ['s45']);
      expect(_onOf(ofRows), isEmpty);
      read.complete();
      await settle(tester);

      await seated.openAllNotes(tester);
      await _press(tester, down);
      final [first, ...] = _ringed(tester);
      expect(_onOf(ofRows), ofRows);
      seated.library.notesGate = Completer<void>();
      seated.library.removeNote(first);
      await settle(tester);
      expect(_ringed(tester), [first]);
      expect(_onOf(ofRows), isEmpty);
    });
  });

  group('a command does what the row\'s menu does', () {
    for (final (kind, id, title, sent) in [
      ('folder', 'week', 'Week 1', 'send week json'),
      ('note', 'w1', 'Warm-up', 'send w1 markdown'),
    ]) {
      Future<SeatedListHarness> onRow(WidgetTester tester) async {
        final seated = await pump(tester);
        await seated.openFolder(tester, 'winter');
        await _press(tester, down);
        if (kind == 'note') await _press(tester, down);
        expect(_ringed(tester), [id]);
        return seated;
      }

      testWidgets('Rename, to a $kind', (tester) async {
        final seated = await onRow(tester);
        await _run(tester, AppCommandId.rename);
        expect(find.widgetWithText(TextField, title), findsOneWidget);
        await _type(tester, 'Peak');
        expect(seated.library.acts, ['rename $id Peak']);
      });

      testWidgets('Move, to a $kind, with an Undo', (tester) async {
        final seated = await onRow(tester);
        await _run(tester, AppCommandId.moveToFolder);
        await _pickMoney(tester);
        expect(seated.library.acts, ['move $id money']);
        expect(find.text(l10n.undo), findsOneWidget);
      });

      testWidgets('Label, to a $kind, with the one it has checked', (
        tester,
      ) async {
        final seated = await onRow(tester);
        expect(_lines(AppCommandId.setLabel), [
          for (final label in ItemLabel.values) label.displayName(l10n),
        ]);
        expect(_check(AppCommandId.setLabel), l10n.labelNone);
        await _label(tester, ItemLabel.teal);
        expect(seated.library.acts, ['label $id teal']);
        expect(_check(AppCommandId.setLabel), ItemLabel.teal.displayName(l10n));
      });

      testWidgets('Send a Copy, of a $kind', (tester) async {
        final seated = await onRow(tester);
        await _run(tester, AppCommandId.sendCopy);
        if (kind == 'note') {
          await tester.tap(find.text(l10n.exportAsMarkdown));
          await settle(tester);
        }
        expect(seated.library.acts, [sent]);
      });

      testWidgets('Delete, to a $kind, after it was asked', (tester) async {
        final seated = await onRow(tester);
        await _run(tester, AppCommandId.delete);
        expect(seated.library.acts, isEmpty);
        await _choose(tester, SemanticsIds.sheetConfirm);
        expect(seated.library.acts, ['delete $id']);
      });
    }
  });

  group('a command does what the toolbar does to all that is picked:', () {
    Future<SeatedListHarness> pickTwo(WidgetTester tester) async {
      final seated = await pump(
        tester,
        library: (library) => library.notes['s45'] = library.notes['s45']!
            .copyWith(label: ItemLabel.red),
      );
      await seated.openFolder(tester, 'training');
      await pick(tester, 'winter');
      await pick(tester, 's45');
      expect(_onOf(ofRows), ofPicked);
      return seated;
    }

    testWidgets('Move, with an Undo', (tester) async {
      final seated = await pickTwo(tester);
      await _run(tester, AppCommandId.moveToFolder);
      await _pickMoney(tester);
      expect(seated.library.acts, ['move winter money', 'move s45 money']);
      expect(SeatedListHarness.pickedCount(tester), isNull);
      expect(find.text(l10n.undo), findsOneWidget);
    });

    testWidgets('Label, with a check only where all have the one', (
      tester,
    ) async {
      final seated = await pickTwo(tester);
      expect(_check(AppCommandId.setLabel), isNull);
      await pick(tester, 'winter');
      expect(_check(AppCommandId.setLabel), ItemLabel.red.displayName(l10n));
      await pick(tester, 'winter');
      await _label(tester, ItemLabel.blue);
      expect(seated.library.acts, ['label winter blue', 'label s45 blue']);
      expect(SeatedListHarness.pickedCount(tester), isNull);
      await pick(tester, 'winter');
      await pick(tester, 's45');
      expect(_check(AppCommandId.setLabel), ItemLabel.blue.displayName(l10n));
    });

    testWidgets('Label, with the check of a whole folder that is not all '
        'listed yet', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _run(tester, AppCommandId.selectAll);
      expect(_row('s1'), findsNothing);
      expect(_check(AppCommandId.setLabel), l10n.labelNone);
      await _press(tester, LogicalKeyboardKey.escape);
      expect(SeatedListHarness.pickedCount(tester), isNull);

      seated.library.notes['s1'] = seated.library.notes['s1']!.copyWith(
        label: ItemLabel.red,
      );
      await _run(tester, AppCommandId.selectAll);
      expect(_check(AppCommandId.setLabel), isNull);
    });

    testWidgets('Send a Copy', (tester) async {
      final seated = await pickTwo(tester);
      await _run(tester, AppCommandId.sendCopy);
      await tester.tap(find.text(l10n.exportAsText));
      await settle(tester);
      expect(seated.library.acts, ['send winter+s45 text']);
    });

    testWidgets('Delete', (tester) async {
      final seated = await pickTwo(tester);
      await _run(tester, AppCommandId.delete);
      expect(find.text(l10n.deleteSelectedConfirm(2)), findsOneWidget);
      await _choose(tester, SemanticsIds.sheetConfirm);
      expect(seated.library.acts, ['delete winter', 'delete s45']);
    });

    testWidgets('and Rename to the one, which ends the selection once it has '
        'another name', (tester) async {
      final seated = await pickTwo(tester);
      await pick(tester, 'winter');
      expect(_onOf(ofRows), ofRows);
      await _run(tester, AppCommandId.rename);
      await tester.tap(find.widgetWithText(TextButton, l10n.cancel).last);
      await settle(tester);
      expect(_picked(tester), ['s45']);
      await _run(tester, AppCommandId.rename);
      await _type(tester, 'Peak');
      expect(seated.library.acts, ['rename s45 Peak']);
      expect(SeatedListHarness.pickedCount(tester), isNull);
    });
  });

  group('Delete', () {
    testWidgets('is on only while the list has the keys: not in the note, and '
        'not in the search field', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final keys = await _openField(tester, seated, 's45');
      _listNode(tester).requestFocus();
      await settle(tester);
      expect(_onOf(ofRows), ofRows);

      keys.requestFocus();
      await settle(tester);
      expect(_onOf(ofRows), withoutKeys);

      await tester.tap(
        SeatedListHarness.searchField,
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      expect(SeatedListHarness.searchHasKeys(tester), isTrue);
      expect(_onOf(ofRows), withoutKeys);

      await pick(tester, 's44');
      expect(_onOf(ofRows), ofPicked);
      await tester.tap(
        SeatedListHarness.searchField,
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      expect(_picked(tester), ['s45', 's44']);
      expect(_onOf(ofRows), ['moveToFolder', 'setLabel', 'sendCopy']);
    });

    Future<void> choose(WidgetTester tester) =>
        _run(tester, AppCommandId.delete);
    for (final (way, delete) in [
      ('its key', _pressDelete),
      ('the menu', choose),
    ]) {
      testWidgets('by $way takes the row that is marked, by its ring or as the '
          'open note, asked nothing where the setting says so', (tester) async {
        final seated = await pump(tester);
        seated.settings[SettingsKeys.confirmDelete] = 'false';
        await seated.openFolder(tester, 'training');
        await _press(tester, down);
        await _press(tester, down);
        await delete(tester);
        expect(seated.library.acts, ['delete s45']);
        expect(_ringed(tester), ['s44']);
        await delete(tester);
        expect(seated.library.acts, ['delete s45', 'delete s44']);
        await _click(tester, 's43');
        expect(_ringed(tester), isEmpty);
        await delete(tester);
        expect(seated.library.acts.last, 'delete s43');
      });

      testWidgets('by $way only shows a row out of view, the open note marked '
          'or not, and takes it the next time', (tester) async {
        final seated = await pump(tester);
        seated.settings[SettingsKeys.confirmDelete] = 'false';
        await seated.openFolder(tester, 'training');
        await _click(tester, 's45');
        await _press(tester, down);
        for (var i = 0; i < 4; i++) {
          await _wheel(tester, 500);
        }
        await delete(tester);
        expect(seated.library.acts, isEmpty);
        expect(_ringed(tester), ['s44']);
        await delete(tester);
        expect(seated.library.acts, ['delete s44']);
      });
    }

    testWidgets('is off while nothing is marked, where its key shows the row '
        'and the next press takes it, each of them once however long it is '
        'held', (tester) async {
      final seated = await pump(tester);
      seated.settings[SettingsKeys.confirmDelete] = 'false';
      await seated.openFolder(tester, 'winter');
      await _click(tester, 'week');
      await AppNavigator.goBack();
      await settle(tester);
      expect(_onOf(ofRows), isEmpty);
      await _pressDelete(tester, repeats: 12);
      expect(seated.library.acts, isEmpty);
      expect(_ringed(tester), ['week']);
      expect(_onOf(ofRows), ofRows);
      await _pressDelete(tester, repeats: 12);
      expect(seated.library.acts, ['delete week']);
      expect(_ringed(tester), hasLength(1));
    });

    testWidgets('and Label, chosen while the window is closed, do nothing '
        'before that can be seen, to what is picked either', (tester) async {
      final seated = await pump(tester);
      seated.settings[SettingsKeys.confirmDelete] = 'false';
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      await _press(tester, down);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      expect(_onOf(ofRows), ofRows);
      AppCommands.instance.invoke(AppCommandId.delete);
      await _label(tester, ItemLabel.red);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      expect(seated.library.acts, isEmpty);
      expect(_ringed(tester), ['s45']);
      await choose(tester);
      expect(seated.library.acts, ['delete s45']);

      await pick(tester, 's44');
      await pick(tester, 's43');
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await _label(tester, ItemLabel.red);
      AppCommands.instance.invoke(AppCommandId.delete);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      expect(seated.library.acts, ['delete s45']);
      await _label(tester, ItemLabel.red);
      expect(seated.library.acts, hasLength(greaterThan(1)));
    });
  });

  group('what is no row\'s', () {
    const all = [
      'newNote',
      'newFolder',
      'importFile',
      'sortNotes',
      'sortFolders',
      'refreshList',
    ];

    testWidgets('is on where the toolbar and More have it on', (tester) async {
      final seated = await pump(tester, library: hers);
      await seated.openRoot(tester);
      expect(_onOf(all), [
        'newFolder',
        'importFile',
        'sortFolders',
        'refreshList',
      ]);
      await seated.openFolder(tester, 'training');
      expect(_onOf(all), all);
      // An empty folder is one to put a note in.
      seated.library.addFolder('empty', 'Empty');
      await seated.openFolder(tester, 'empty');
      expect(_onOf(all), all);
      await seated.openFolder(tester, 'hers');
      expect(_onOf(all), ['sortNotes', 'sortFolders', 'refreshList']);
      await seated.openAllNotes(tester);
      expect(_onOf(all), ['refreshList']);
      await seated.openRecent(tester);
      expect(_onOf(all), ['refreshList']);
    });

    testWidgets('makes a note and a folder in the folder shown', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      await _run(tester, AppCommandId.newFolder);
      await _type(tester, 'Week 2');
      expect(
        seated.library.folders.values.map((f) => (f.name, f.parentId)),
        contains(('Week 2', 'winter')),
      );
      await _run(tester, AppCommandId.newNote);
      final editor = tester.widget<OptimizedNoteEditorPage>(
        find.byType(OptimizedNoteEditorPage),
      );
      expect((editor.folderId, editor.noteId), ('winter', null));
    });

    testWidgets('sorts by the orders of the sheets, with the one in use '
        'checked and Custom Order the last', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      for (final (id, open) in [
        (AppCommandId.sortNotes, SemanticsIds.browserSortOpenNotes),
        (AppCommandId.sortFolders, SemanticsIds.browserSortOpenFolders),
      ]) {
        await _choose(tester, SemanticsIds.folderMore);
        await _choose(tester, SemanticsIds.folderMenuSort);
        await _choose(tester, open);
        final tiles = tester.widgetList<ListTile>(find.byType(ListTile));
        final offered = [for (final tile in tiles) (tile.title! as Text).data];
        final inUse = [
          for (final tile in tiles)
            if (tile.trailing != null) (tile.title! as Text).data,
        ];
        await _press(tester, LogicalKeyboardKey.escape);
        expect(_lines(id), offered);
        expect(_lines(id).last, l10n.sortByCustom);
        expect([_check(id)], inUse);
      }

      final byTitle = '${l10n.sortByTitle} (A-Z)';
      await _runLine(tester, AppCommandId.sortNotes, byTitle);
      expect(seated.library.noteReads.last.sort, NotesSortOrder.titleAsc);
      expect(_check(AppCommandId.sortNotes), byTitle);
      final byName = '${l10n.sortByName} (Z-A)';
      await _runLine(tester, AppCommandId.sortFolders, byName);
      expect(seated.library.folderSorts.last, FoldersSortOrder.nameDesc);
      expect(_check(AppCommandId.sortFolders), byName);

      await _runLine(tester, AppCommandId.sortNotes, l10n.sortByCustom);
      expect(_check(AppCommandId.sortNotes), l10n.sortByCustom);
      final reads = seated.library.noteReads.length;
      await _runLine(tester, AppCommandId.sortNotes, l10n.sortByCustom);
      expect(seated.library.noteReads, hasLength(reads));
    });

    testWidgets('reads each list again by Refresh', (tester) async {
      final seated = await pump(tester);
      for (final open in [
        () => seated.openFolder(tester, 'training'),
        () => seated.openAllNotes(tester),
        () => seated.openRecent(tester),
      ]) {
        await open();
        final reads = seated.library.noteReads.length;
        await _run(tester, AppCommandId.refreshList);
        expect(seated.library.noteReads.length, greaterThan(reads));
      }
      await SeatedListHarness.search(tester, 'warm');
      final searches = seated.library.searches.length;
      await _run(tester, AppCommandId.refreshList);
      expect(seated.library.searches.length, greaterThan(searches));
    });
  });

  group('the answers are', () {
    testWidgets('the same with the sidebar away', (tester) async {
      final seated = await pump(tester, surface: const Size(700, 480));
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      expect(_onOf(ofRows), ofRows);
      expect(_onOf(['newNote', 'refreshList']), ['newNote', 'refreshList']);
      await _press(tester, down, held: shift);
      expect(_onOf(ofRows), ofPicked);
    });

    testWidgets('those of the list that is seen, not of one beneath it', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openRoot(tester);
      await _press(tester, down);
      expect(_onOf(ofRows), ofRows);
      expect(_onOf(['newNote']), isEmpty);
      unawaited(
        seated.shell.open(
          SeatedListHarness.folderPlace('winter'),
          page: seated.folderPage('winter'),
        ),
      );
      await settle(tester);
      expect(_onOf(['newNote']), ['newNote']);
      await _press(tester, down);
      await _press(tester, down);
      await _label(tester, ItemLabel.red);
      expect(seated.library.acts, ['label w1 red']);
    });

    testWidgets('over a results\' list those for a hit and Refresh, and none '
        'of the list beneath', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await SeatedListHarness.search(tester, 'session 4');
      expect(_on(), isNot(contains('newNote')));
      expect(
        _onOf([
          ...ofRows,
          'selectAll',
          'newNote',
          'newFolder',
          'importFile',
          'sortNotes',
          'sortFolders',
          'refreshList',
        ]),
        // The field's own.
        ['selectAll', 'refreshList'],
      );
      await _press(tester, down);
      final [hit] = _ringed(tester);
      expect(_onOf([...ofRows, 'selectAll']), ofRows);
      await _label(tester, ItemLabel.red);
      expect(seated.library.acts, ['label $hit red']);
      expect(_check(AppCommandId.setLabel), ItemLabel.red.displayName(l10n));
      await _pressDelete(tester);
      await _choose(tester, SemanticsIds.sheetConfirm);
      expect(seated.library.acts.last, 'delete $hit');
    });

    testWidgets('off under a dialog, a panel and a menu', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _press(tester, down);
      final open = _on();
      expect(open, containsAll([...ofRows, 'newNote', 'refreshList']));
      Future<void> expectOff() async {
        expect(
          _onOf([...ofRows, 'newNote', 'sortNotes', 'refreshList']),
          isEmpty,
        );
        await _press(tester, LogicalKeyboardKey.escape);
        expect(_on(), open);
      }

      await _run(tester, AppCommandId.rename);
      await expectOff();
      await _choose(tester, SemanticsIds.folderMore);
      expect(
        _onOf([...ofRows, 'newNote', 'sortNotes', 'refreshList']),
        isEmpty,
      );
      await _choose(tester, SemanticsIds.folderMenuSort);
      expect(
        _onOf([...ofRows, 'newNote', 'sortNotes', 'refreshList']),
        isEmpty,
      );
    });
  });

  testWidgets('the menu bar hears of every change of them', (tester) async {
    final seated = await pump(tester, library: hers);
    seated.settings[SettingsKeys.confirmDelete] = 'false';
    final registry = AppCommands.instance;
    var heard = _all();
    void hear() => heard = _all();
    registry.addListener(hear);
    addTearDown(() => registry.removeListener(hear));
    void expectHeard(String what) =>
        expect(heard, _all(), reason: 'after $what');

    await seated.openFolder(tester, 'training');
    expectHeard('a folder');
    await _press(tester, down);
    await _press(tester, down);
    expectHeard('the ring');
    for (var i = 0; i < 4; i++) {
      await _wheel(tester, 500);
    }
    expect(_onOf(ofRows), isEmpty);
    expectHeard('a scroll that takes the ring away');
    await _press(tester, LogicalKeyboardKey.home);
    await _press(tester, down);
    expect(_ringed(tester), ['s45']);
    // Nothing the person did, and no page is built for any of these.
    seated.library.notes['s45'] = seated.library.notes['s45']!.copyWith(
      label: ItemLabel.red,
    );
    seated.library.saveNote('s45');
    await settle(tester);
    expect(_check(AppCommandId.setLabel), ItemLabel.red.displayName(l10n));
    expectHeard('a label by another device');
    final read = seated.library.notesGate = Completer<void>();
    seated.library.moveNote('s45', to: 'week');
    // At once, and not with the page that is built for the new counts.
    await tester.pump();
    expect(_onOf(ofRows), isEmpty);
    expectHeard('a row that left');
    await settle(tester);
    read.complete();
    await settle(tester);
    expect(_onOf(ofRows), ofRows);
    expectHeard('the read after it');
    await tester.tapAt(
      tester.getRect(find.byType(CustomScrollView)).topCenter +
          const Offset(0, 1),
      kind: PointerDeviceKind.mouse,
    );
    await settle(tester);
    expect(_onOf(ofRows), isEmpty);
    expectHeard('a click that takes the ring away');
    await pick(tester, 's43');
    await pick(tester, 's42');
    expectHeard('a pick');
    await _runLine(tester, AppCommandId.sortNotes, '${l10n.sortByTitle} (A-Z)');
    expectHeard('a sort');
    await seated.openAllNotes(tester);
    await _press(tester, down);
    await _press(tester, down);
    expectHeard('All notes');
    final [there] = _ringed(tester);
    seated.library.notesGate = Completer<void>();
    seated.library.removeNote(there);
    await tester.pump();
    expect(_onOf(ofRows), isEmpty);
    expectHeard('a note deleted elsewhere');
  });
}

Finder _id(String identifier) => find.bySemanticsIdentifier(identifier);

Finder _row(String id) => _id(SemanticsIds.browserRow(id));

FocusNode _listNode(WidgetTester tester) =>
    Focus.of(tester.element(find.byType(CustomScrollView)));

Map<AppCommandId, AppCommandState> _states() => {
  for (final MapEntry(:key, :value) in AppCommands.instance.read().entries)
    key: value.read(),
};

/// All that the menu bar draws of the answers, to be compared.
Map<String, Object?> _all() => {
  for (final MapEntry(:key, :value) in _states().entries)
    key.name:
        '${value.isEnabled} ${value.checkedChild} '
        '${value.children.map((line) => line.label)}',
};

/// The commands that are on, in the order of the menus.
List<String> _on() {
  final states = _states();
  return [
    for (final id in AppCommandId.values)
      if (states[id]?.isEnabled ?? false) id.name,
  ];
}

/// Those of [names] that are on.
List<String> _onOf(List<String> names) {
  final on = _on().toSet();
  return [
    for (final name in names)
      if (on.contains(name)) name,
  ];
}

AppCommandState _state(AppCommandId id) =>
    AppCommands.instance.bindingOf(id)!.read();

List<String> _lines(AppCommandId id) => [
  for (final line in _state(id).children) line.label,
];

/// The line of the submenu [id] that is checked, null for none.
String? _check(AppCommandId id) => switch (_state(id)) {
  (checkedChild: final at?, :final children, isEnabled: _, isChecked: _) =>
    children[at].label,
  _ => null,
};

/// Chooses [id] in the menu bar.
Future<void> _run(WidgetTester tester, AppCommandId id) async {
  expect(_state(id).isEnabled, isTrue, reason: '$id is on');
  AppCommands.instance.invoke(id);
  await SeatedListHarness.settle(tester);
}

Future<void> _runLine(
  WidgetTester tester,
  AppCommandId id,
  String label,
) async {
  _state(id).children.singleWhere((line) => line.label == label).invoke();
  await SeatedListHarness.settle(tester);
}

Future<void> _label(WidgetTester tester, ItemLabel label) => _runLine(
  tester,
  AppCommandId.setLabel,
  label.displayName(AppLocalizationsEn()),
);

/// Presses ⌘⌫, and holds it down for as many [repeats]. On the Mac it comes to
/// Flutter before the menu bar has it, its item on or off.
Future<void> _pressDelete(WidgetTester tester, {int repeats = 0}) async {
  const backspace = LogicalKeyboardKey.backspace;
  await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
  await tester.sendKeyDownEvent(backspace);
  for (var i = 0; i < repeats; i++) {
    await tester.pump(const Duration(milliseconds: 90));
    await tester.sendKeyRepeatEvent(backspace);
  }
  await tester.sendKeyUpEvent(backspace);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
  await SeatedListHarness.settle(tester);
}

List<String> _picked(WidgetTester tester) => [
  for (final shell in tester.widgetList<ContentRowShell>(
    find.byType(ContentRowShell),
  ))
    if (shell.isSelected) shell.flat!.id,
];

List<String> _ringed(WidgetTester tester) => [
  for (final shell in tester.widgetList<ContentRowShell>(
    find.byType(ContentRowShell),
  ))
    if (shell.flat!.rings.isRinged(shell.flat!.id)) shell.flat!.id,
];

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

Future<void> _choose(WidgetTester tester, String id) async {
  await tester.tap(_id(id), kind: PointerDeviceKind.mouse);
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

/// Answers a dialog that asks for a name.
Future<void> _type(WidgetTester tester, String name) async {
  await tester.enterText(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    ),
    name,
  );
  await tester.pump();
  await _choose(tester, SemanticsIds.sheetConfirm);
}

/// Picks Root's folder Money in the open picker.
Future<void> _pickMoney(WidgetTester tester) async {
  while (_id(SemanticsIds.folderPickerRow('money')).evaluate().isEmpty) {
    await _choose(tester, SemanticsIds.folderPickerUp);
  }
  await _choose(tester, SemanticsIds.folderPickerRow('money'));
  await _choose(tester, SemanticsIds.folderPickerConfirm);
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
