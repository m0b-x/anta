import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/generator_config.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/note_change.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/auto_save_service.dart';
import 'package:anta/services/folder_name_index.dart';
import 'package:anta/services/late_note_writer.dart';
import 'package:anta/services/note_position_service.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/recent_destinations_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/sync/open_note_registry.dart';
import 'package:anta/widgets/generator_sheet.dart';
import 'package:anta/widgets/overlay_snackbar.dart';

import '../support/fake_share_service.dart';
import 'support/seated_editor_harness.dart';
import 'support/shell_harness.dart';

/// The real note editor in the detail column of the Mac's shell: what it does
/// there, and above all what reaches storage when it goes straight after
/// typing, which is everything on every way out.
///
/// `docs/macos-seam.md` has the seat's contract the page is held to, and
/// `docs/macos-editor.md` where a note lands.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SeatedEditorHarness app;

  setUpAll(() async => app = await SeatedEditorHarness.open());
  tearDownAll(() => app.close());
  setUp(() => app.begin(notes: {'a': 'alpha', 'b': 'beta'}));

  final l10n = AppLocalizationsEn();
  const settle = SeatedEditorHarness.settle;
  const settleUntil = SeatedEditorHarness.settleUntil;
  const outlastAutoSave = SeatedEditorHarness.outlastAutoSave;

  /// [testWidgets] with the app unmounted however [body] ends. A page that a
  /// failed case left standing would keep its note open into the next one, and
  /// hand its text to the writer there.
  void testInShell(String name, WidgetTesterCallback body) =>
      testWidgets(name, (tester) async {
        try {
          await body(tester);
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });

  /// The lines printed while [body] runs.
  Future<List<String>> printedBy(Future<void> Function() body) async {
    final lines = <String>[];
    final printed = debugPrint;
    debugPrint = (message, {wrapWidth}) => lines.add('$message');
    try {
      await body();
    } finally {
      debugPrint = printed;
    }
    return lines;
  }

  /// Waits for the page to say that it stays, which it does once its reading
  /// position is stored too: real time, and more of it on a busy machine.
  Future<void> untilKeptOpen(WidgetTester tester) => settleUntil(
    tester,
    () => find.text(l10n.noteKeptOpenUnsaved).evaluate().isNotEmpty,
  );

  Finder detailPage() => find.byType(OptimizedNoteEditorPage).first;

  /// A dialog over the window, which is nobody's page.
  Future<void> openDialog(WidgetTester tester) async {
    unawaited(
      showDialog<void>(
        context: app.shell.navigator.context,
        builder: (_) => const AlertDialog(content: Text('dialog')),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final surface in const [
    Size(1280, 800),
    Size(ShellMetrics.windowMinWidth, ShellMetrics.windowMinHeight),
  ]) {
    group('${surface.width.toInt()} x ${surface.height.toInt()}:', () {
      Future<void> pump(
        WidgetTester tester, {
        bool seated = true,
        Widget list = const StubPage('list'),
      }) => app.pump(tester, surface: surface, seated: seated, list: list);

      group('a seated editor', () {
        testInShell('mounts beside a list with an existing note', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');

          expect(editor.text, 'alpha');
          expect(PageSeat.of(editor.page), isA<ColumnSeat>());
          expect(find.text('page list'), findsOneWidget);
          expect(
            find.descendant(
              of: find.bySemanticsIdentifier(SemanticsIds.shellDetail),
              matching: find.byType(OptimizedNoteEditorPage),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        });

        testInShell('mounts beside a list with a new note', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: null);

          expect(editor.text, isEmpty);
          expect(PageSeat.of(editor.page), isA<ColumnSeat>());
          expect(app.shelf.created, isEmpty);
          expect(tester.takeException(), isNull);
        });

        testInShell('writes what was typed once the debounce has run out, and '
            'not before', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');

          await tester.pump(const Duration(milliseconds: 4900));
          expect(app.shelf.writes, isEmpty);
          await tester.pump(const Duration(milliseconds: 200));
          expect(app.shelf.writes, ['alpha typed']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
        });

        testInShell('creates a new note at the first letter, and writes the '
            'rest under its id after the debounce', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: null);
          await editor.type(tester, 'one');
          expect(app.shelf.createdBodies, ['one']);

          await editor.type(tester, ' two');
          expect(app.shelf.createdBodies, ['one']);
          await tester.pump(const Duration(milliseconds: 5100));
          expect(app.shelf.createdBodies, ['one two']);
        });
      });

      group('a note lands', () {
        List<ColumnEntry> detail() =>
            app.shell.controller.stackOf(ShellColumn.detail);

        Future<void> back(WidgetTester tester) async {
          expect(await AppNavigator.goBack(), isTrue);
          await settle(tester);
        }

        testInShell('beside the list its row is in, which keeps its scroll and '
            'the keys', (tester) async {
          final list = _NoteList();
          addTearDown(list.dispose);
          await pump(tester, list: list);
          list.scroll.jumpTo(120);
          await tester.pump();
          await tester.tap(find.text('row a'));
          await settleUntil(tester, () => detail().isNotEmpty);
          await settle(tester);

          expect(detail().single.destination?.noteId, 'a');
          expect(find.byType(OptimizedNoteEditorPage), findsOneWidget);
          expect(app.shell.controller.section, allNotesPlace);
          expect(app.shell.controller.stackOf(ShellColumn.list), hasLength(1));
          expect(list.scroll.offset, 120);
          expect(list.keys.hasPrimaryFocus, isTrue);
          expect(AppNavigator.routeObserver.pageRoutes, hasLength(1));

          await tester.tap(find.text('row b'));
          await settle(tester);
          expect(detail().single.destination?.noteId, 'b');
          expect(list.scroll.offset, 120);
          expect(list.keys.hasPrimaryFocus, isTrue);
        });

        testInShell('nowhere new where it is open already: the click leaves '
            'the page, its caret, its undo and its unsaved text', (
          tester,
        ) async {
          final list = _NoteList();
          addTearDown(list.dispose);
          await pump(tester, list: list);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          await editor.moveCaret(tester, 2);
          list.scroll.jumpTo(120);
          await tester.pump();
          await tester.tap(find.text('row a'));
          await settle(tester);

          expect(editor.isMounted, isTrue);
          expect(detail(), hasLength(1));
          expect(editor.text, 'alpha typed');
          expect(editor.caret, 2);
          expect(editor.canUndo, isTrue);
          expect(app.shelf.writes, isEmpty);
          expect(list.keys.hasPrimaryFocus, isTrue);
        });

        testInShell('back at its page where that lies under others, as it was '
            'left', (tester) async {
          final list = _NoteList();
          addTearDown(list.dispose);
          await pump(tester, list: list);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          await editor.moveCaret(tester, 2);
          final over = await app.openNote(tester, id: 'b', from: detailPage());
          await over.type(tester, ' typed');
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await settle(tester);
          expect(detail(), hasLength(3));

          app.shelf.failsUpdates = true;
          await over.type(tester, ' more');
          await app.pickNote(tester, id: 'a');
          await untilKeptOpen(tester);
          expect(detail(), hasLength(3), reason: 'b could not be written');

          app.shelf.failsUpdates = false;
          await app.pickNote(tester, id: 'a');
          await settleUntil(tester, () => !over.isMounted);
          expect(detail(), hasLength(1));
          expect(editor.isMounted, isTrue);
          expect(PageSeat.of(editor.page)!.isShown, isTrue);
          expect(editor.text, 'alpha typed');
          expect(editor.caret, 2);
          expect(editor.canUndo, isTrue);
          expect(app.shelf.bodyOf('b'), 'beta typed more');
          expect(list.keys.hasPrimaryFocus, isTrue);
        });

        testInShell('over the note that links to it, and back is that one '
            'with its text and caret', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          await editor.moveCaret(tester, 2);
          editor.tapWikiLink('Title of b');
          await settle(tester);
          expect([for (final page in detail()) page.destination?.noteId], [
            'a',
            'b',
          ]);
          expect(PageSeat.of(editor.page)!.isShown, isFalse);

          await back(tester);
          expect(detail(), hasLength(1));
          expect(PageSeat.of(editor.page)!.isShown, isTrue);
          expect(editor.text, 'alpha typed');
          expect(editor.caret, 2);
        });

        testInShell('in no second editor: a link to it from itself stays, one '
            'from a note over it goes back', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          editor.tapWikiLink('Title of a');
          await settle(tester);
          expect(detail(), hasLength(1));

          final over = await app.openNote(tester, id: 'b', from: detailPage());
          await over.type(tester, ' typed');
          over.tapWikiLink('Title of a');
          await settleUntil(tester, () => !over.isMounted);
          expect(detail(), hasLength(1));
          expect(editor.isMounted, isTrue);
          expect(app.shelf.bodyOf('b'), 'beta typed');
        });

        testInShell('once for two taps on a link, and not at all from a page '
            'covered meanwhile', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          editor
            ..tapWikiLink('Title of b')
            ..tapWikiLink('Title of b');
          await settle(tester);
          expect(detail(), hasLength(2));
          await back(tester);

          editor.tapWikiLink('Title of b');
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await settle(tester);
          expect(detail().map((page) => page.destination?.noteId), ['a', null]);
        });

        testInShell('new beside the list, and a second one asked for at once '
            'in its place, both whole', (tester) async {
          await pump(tester);
          final first = await app.openNote(tester, id: null);
          await first.type(tester, 'one');
          await first.type(tester, ' two');
          await app.pickNote(tester, id: null);
          await settleUntil(tester, () => !first.isMounted);
          await settle(tester);

          expect(detail(), hasLength(1));
          expect(find.byType(OptimizedNoteEditorPage), findsOneWidget);
          expect(app.shelf.createdBodies, ['one two']);
        });

        testInShell('new, and from its create on is the page its own row and '
            'the next launch find', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: null);
          expect(app.shell.history.stack, [allNotesPlace]);
          await editor.type(tester, 'one');
          await settle(tester);
          await editor.type(tester, ' two');
          await app.pickNote(tester, id: 'new-1');
          await settle(tester);

          expect(editor.isMounted, isTrue);
          expect(editor.text, 'one two');
          expect(app.shell.history.stack.last.noteId, 'new-1');
        });

        testInShell('kept as a new one where it is deleted elsewhere, and its '
            'page is that one\'s from then on', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          app.shelf.mergeDelete('a');
          await settle(tester);
          expect(app.shelf.createdBodies, ['alpha typed']);
          await app.pickNote(tester, id: 'new-1');
          await settle(tester);

          expect(editor.isMounted, isTrue);
          expect(detail().single.destination?.noteId, 'new-1');
        });

        testInShell('and what was typed in the one it leaves is announced '
            'before the detail shows what follows', (tester) async {
          await pump(tester);
          for (final (way, leave) in <(String, Future<void> Function())>[
            (
              'a section',
              () async => unawaited(app.shell.open(calendarPlace)),
            ),
            ('the way back', () async => unawaited(AppNavigator.goBack())),
            ('a pick', () => app.pickNote(tester, id: 'b')),
          ]) {
            unawaited(
              app.shell.open(allNotesPlace, page: const StubPage('list')),
            );
            await settle(tester);
            final below = way == 'the way back';
            if (below) await app.openNote(tester, id: 'b');
            final editor = await app.openNote(
              tester,
              id: 'a',
              from: below ? detailPage() : null,
            );
            await editor.type(tester, ' $way');
            final heard = <(String, String?)>[];
            final changes = app.shelf.changes.listen(
              (change) => heard.add((
                change.noteId,
                detail().lastOrNull?.destination?.noteId,
              )),
            );
            await leave();
            await settleUntil(tester, () => !editor.isMounted);
            expect(heard, [('a', 'a')], reason: way);
            await outlastAutoSave(tester);
            expect(heard, hasLength(1), reason: way);
            unawaited(changes.cancel());
          }
        });
      });

      group('straight after typing, a seated editor', () {
        Future<Editor> typed(WidgetTester tester, {Finder? from}) async {
          final editor = await app.openNote(tester, id: 'a', from: from);
          await editor.type(tester, ' typed');
          expect(app.shelf.writes, isEmpty);
          expect(AutoSaveService.hasAnyPendingChanges(), isTrue);
          return editor;
        }

        testInShell('replaced by another note is written before it goes', (
          tester,
        ) async {
          await pump(tester);
          final editor = await typed(tester);
          app.shelf.updateGate = Completer<void>();
          await app.pickNote(tester, id: 'b');
          await settle(tester);
          expect(editor.isMounted, isTrue);
          expect(find.byType(OptimizedNoteEditorPage), findsOneWidget);

          app.shelf.updateGate!.complete();
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.writes, ['alpha typed']);
          expect(find.byType(OptimizedNoteEditorPage), findsOneWidget);
          await outlastAutoSave(tester);
          expect(app.shelf.writes, ['alpha typed']);
          expect(tester.takeException(), isNull);
        });

        testInShell('whose section changes is written before it goes', (
          tester,
        ) async {
          await pump(tester);
          final editor = await typed(tester);
          unawaited(app.shell.open(calendarPlace));
          await settleUntil(tester, () => !editor.isMounted);

          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('left for Root by the sidebar is written before it goes', (
          tester,
        ) async {
          await pump(tester);
          final editor = await typed(tester);
          final show = find.bySemanticsIdentifier(
            SemanticsIds.shellSidebarShow,
          );
          if (show.evaluate().isNotEmpty) {
            await tester.tap(show);
            await tester.pump();
            await tester.pump(ShellMetrics.sidebarSlide);
          }
          // In the least window the row starts under the sync row.
          final root = find.bySemanticsIdentifier(SemanticsIds.sidebarRoot);
          await tester.ensureVisible(root);
          await tester.pump();
          await tester.tap(root);
          await settleUntil(tester, () => !editor.isMounted);

          expect(find.text('page root'), findsOneWidget);
          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('is asked for a page, and typed in while its write is out: '
            'that is written too', (tester) async {
          await pump(tester);
          final editor = await typed(tester);
          final first = app.shelf.updateGate = Completer<void>();
          await app.pickNote(tester, id: 'b');
          await settle(tester);
          await editor.type(tester, ' more');
          app.shelf.updateGate = null;
          first.complete();
          await settleUntil(tester, () => !editor.isMounted);

          expect(app.shelf.writes, ['alpha typed', 'alpha typed more']);
        });

        testInShell('taken away without being asked is written all the same', (
          tester,
        ) async {
          await pump(tester);
          final editor = await typed(tester);
          PageSeat.of(editor.page)!.leave();
          await tester.pump();
          expect(editor.isMounted, isFalse);

          await settle(tester);
          expect(app.shelf.writes, ['alpha typed']);
          expect(app.shelf.created, isEmpty);
        });

        /// The menu names the folder once the page knows it ([named]).
        Future<void> openFolder(WidgetTester tester, {String? named}) async {
          app.folders.refusesListeners = true;
          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.editorMore));
          await tester.pumpAndSettle();
          await tester.tap(find.text(named ?? l10n.folders).last);
          await tester.pumpAndSettle();
        }

        testInShell('leaves for Root, its folder gone, once it is written', (
          tester,
        ) async {
          app.folders.nearest = '';
          await pump(tester);
          final editor = await typed(tester);
          app.shelf.failsUpdates = true;
          await openFolder(tester);
          await untilKeptOpen(tester);
          expect(editor.isMounted, isTrue);
          expect(find.text('page root'), findsNothing);

          app.shelf.failsUpdates = false;
          await openFolder(tester);
          await settleUntil(tester, () => !editor.isMounted);
          expect(find.text('page root'), findsOneWidget);
          expect(app.shelf.writes, ['alpha typed']);
        });

        // A folder is a page of the list column and never one over the window
        // (N15 of `docs/macos-notes.md`). Its real page finds no services
        // here: whatever it throws as it builds is not these cases'.
        testInShell('gives way to its folder, a section of the sidebar, once '
            'it is written', (tester) async {
          app.folders.known = FolderShelf.folder(editorFolder);
          await pump(tester);
          final editor = await typed(tester);
          await openFolder(tester, named: app.folders.known!.name);
          await settleUntil(tester, () => !editor.isMounted);
          tester.takeException();

          expect(app.shelf.writes, ['alpha typed']);
          expect(app.shell.controller.isInFront, isTrue);
          expect(app.shell.controller.section?.folderId, editorFolder);
          expect(app.shell.controller.stackOf(ShellColumn.detail), isEmpty);
        });

        testInShell('stays beside its folder where that lies over the list, '
            'and is not asked', (tester) async {
          app.folders
            ..known = FolderShelf.folder(editorFolder)
            ..above = [FolderShelf.folder('top'), FolderShelf.folder('mid')];
          await pump(tester);
          final editor = await typed(tester);
          await openFolder(tester, named: app.folders.known!.name);
          await settle(tester);
          tester.takeException();

          expect(editor.isMounted, isTrue);
          expect(app.shelf.writes, isEmpty);
          expect(app.shell.controller.isInFront, isTrue);
          expect(app.shell.controller.section, allNotesPlace);
          expect(app.shell.controller.stackOf(ShellColumn.list), hasLength(2));
          expect(
            app.shell.controller.stackOf(ShellColumn.detail),
            hasLength(1),
          );
        });

        testInShell('stays as it is beside its folder where that is the '
            'section already, the pages over which go', (tester) async {
          app.folders.known = FolderShelf.folder(editorFolder);
          await pump(tester);
          final section = NavDestination.folder(
            folderId: editorFolder,
            title: app.folders.known!.name,
          );
          unawaited(app.shell.open(section, page: const StubPage('list')));
          await settle(tester);
          final editor = await typed(tester);
          app.shell.cover(const StubPage('over'), from: ShellColumn.list);
          await settle(tester);
          expect(app.shell.controller.stackOf(ShellColumn.list), hasLength(2));
          await openFolder(tester, named: app.folders.known!.name);
          await settle(tester);

          expect(app.shell.controller.section, section);
          expect(app.shell.controller.stackOf(ShellColumn.list), hasLength(1));
          expect(find.text('page list'), findsOneWidget);
          expect(editor.isMounted, isTrue);
          expect(editor.text, 'alpha typed');
          expect(app.shelf.writes, isEmpty);
        });

        testInShell('whose own section is picked again stays, unwritten', (
          tester,
        ) async {
          await pump(tester);
          final editor = await typed(tester);
          app.shell.controller.showSection();
          await settle(tester);

          expect(editor.isMounted, isTrue);
          expect(app.shelf.writes, isEmpty);
          await tester.pump(const Duration(seconds: 5));
          expect(app.shelf.bodyOf('a'), 'alpha typed');
        });

        testInShell('covered by a page in its column writes at once', (
          tester,
        ) async {
          await pump(tester);
          final editor = await typed(tester);
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await tester.pump();

          expect(editor.isMounted, isTrue);
          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('one level deeper is written by the way back, and goes', (
          tester,
        ) async {
          await pump(tester);
          await app.openNote(tester, id: 'b');
          final editor = await typed(tester, from: detailPage());
          expect(
            app.shell.controller.stackOf(ShellColumn.detail),
            hasLength(2),
          );

          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.shellDetailBack),
          );
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.writes, ['alpha typed']);
          expect(
            app.shell.controller.stackOf(ShellColumn.detail),
            hasLength(1),
          );
        });

        testInShell('one level deeper is written by the Back command too', (
          tester,
        ) async {
          await pump(tester);
          await app.openNote(tester, id: 'b');
          final editor = await typed(tester, from: detailPage());

          unawaited(AppNavigator.goBack());
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('alone beside the list has no way back', (tester) async {
          await pump(tester);
          final editor = await typed(tester);

          expect(app.shell.controller.canGoBack, isFalse);
          expect(
            find.bySemanticsIdentifier(SemanticsIds.shellDetailBack),
            findsNothing,
          );
          expect(await AppNavigator.goBack(), isFalse);
          expect(editor.isMounted, isTrue);
        });

        testInShell('writes when the window loses the keys', (tester) async {
          await pump(tester);
          await typed(tester);
          app.windowLosesKeys(tester);
          await settle(tester);

          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('writes once when the window hides', (tester) async {
          await pump(tester);
          await typed(tester);
          await app.hideWindow(tester);

          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('is written before a quit is answered', (tester) async {
          await pump(tester);
          final editor = await typed(tester);

          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.writes, ['alpha typed']);
          expect(editor.isMounted, isTrue);
        });

        testInShell('covered in its column and typed in since is still '
            'written before a quit', (tester) async {
          await pump(tester);
          final editor = await typed(tester);
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await tester.pump();
          await editor.type(tester, ' more');

          await app.askToQuit(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed more');
        });
      });

      group('with a write under way or failing, a seated editor', () {
        /// ' one' is in a write that hangs; ' two' was typed since.
        Future<Editor> writing(WidgetTester tester, {Finder? from}) async {
          final editor = await app.openNote(tester, id: 'a', from: from);
          app.shelf.updateGate = Completer<void>();
          await editor.type(tester, ' one');
          await tester.pump(const Duration(milliseconds: 5100));
          await editor.type(tester, ' two');
          expect(app.shelf.writes, isEmpty);
          return editor;
        }

        testInShell('replaced waits for it, and writes the rest', (
          tester,
        ) async {
          await pump(tester);
          final editor = await writing(tester);
          await app.pickNote(tester, id: 'b');
          await settle(tester);
          expect(editor.isMounted, isTrue);

          app.shelf.updateGate!.complete();
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.writes, ['alpha one', 'alpha one two']);
          expect(tester.takeException(), isNull);
        });

        testInShell('taken away without being asked has the rest written '
            'behind it', (tester) async {
          await pump(tester);
          final editor = await writing(tester);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);
          expect(app.shelf.writes, isEmpty);

          app.shelf.updateGate!.complete();
          await settle(tester);
          expect(app.shelf.writes, ['alpha one', 'alpha one two']);
        });

        for (final (which, goes) in const [
          ('there', false),
          ('there by a page that goes the same way', true),
        ]) {
          testInShell('taken away, and its note opened again before that has '
              'landed, has its text kept beside what is typed $which', (
            tester,
          ) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            final write = app.shelf.updateGate = Completer<void>();
            await outlastAutoSave(tester);
            PageSeat.of(editor.page)!.leave();
            await settle(tester);
            final again = await app.openNote(tester, id: 'a');
            expect(again.text, 'alpha');
            if (goes) {
              await again.type(tester, ' anew');
              await outlastAutoSave(tester);
              PageSeat.of(again.page)!.leave();
              await settle(tester);
            }

            app.shelf.updateGate = null;
            write.complete();
            await settle(tester);
            if (!goes) {
              expect(app.shelf.bodyOf('a'), 'alpha typed');
              await again.type(tester, ' anew');
              await outlastAutoSave(tester);
            }
            expect(app.shelf.bodyOf('a'), 'alpha anew');
            expect(app.shelf.createdBodies, ['alpha typed']);
            expect(app.unsavedWork.hasUnwritten, isFalse);
          });
        }

        testInShell('taken away in the middle of a quit is waited for', (
          tester,
        ) async {
          await pump(tester);
          final editor = await writing(tester);
          final answer = await app.askToQuit(
            tester,
            meanwhile: () async {
              PageSeat.of(editor.page)!.leave();
              await settleUntil(tester, () => !editor.isMounted);
              expect(app.shelf.writes, isEmpty);
              app.shelf.updateGate!.complete();
            },
          );

          expect(answer, AppExitResponse.exit);
          expect(editor.isMounted, isFalse);
          expect(app.shelf.writes, ['alpha one', 'alpha one two']);
        });

        testInShell('taken away where no writer stands behind it logs that, '
            'once and without the text', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          GetIt.I.unregister<LateNoteWriter>();
          final log = await printedBy(() async {
            PageSeat.of(editor.page)!.leave();
            await settle(tester);
          });

          expect(editor.isMounted, isFalse);
          expect(app.shelf.writes, isEmpty);
          expect(log.where((line) => line.contains('unwritten')), hasLength(1));
          expect(log.where((line) => line.contains('alpha')), isEmpty);
        });

        testInShell('waits for it on the way back, and writes the rest', (
          tester,
        ) async {
          await pump(tester);
          await app.openNote(tester, id: 'b');
          final editor = await writing(tester, from: detailPage());
          unawaited(AppNavigator.goBack());
          await settle(tester);
          expect(editor.isMounted, isTrue);

          app.shelf.updateGate!.complete();
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.writes, ['alpha one', 'alpha one two']);
        });

        testInShell('stays when the write it was replaced over failed, and '
            'goes at the next pick once one lands', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.failsUpdates = true;
          await editor.type(tester, ' typed');
          await app.pickNote(tester, id: 'b');
          await untilKeptOpen(tester);

          expect(editor.isMounted, isTrue);
          expect(editor.text, 'alpha typed');
          expect(find.byType(OptimizedNoteEditorPage), findsOneWidget);
          expect(tester.takeException(), isNull);

          app.shelf.failsUpdates = false;
          await app.openNote(tester, id: 'b');
          expect(editor.isMounted, isFalse);
          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('whose writes keep failing has a quit ask, which Quit '
            'anyway lets go, and so has its text once the page is gone', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.failsUpdates = true;
          await editor.type(tester, ' typed');
          expect(
            await app.askToQuit(tester, anyway: false),
            AppExitResponse.cancel,
          );
          expect(
            await app.askToQuit(tester, anyway: true),
            AppExitResponse.exit,
          );

          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);
          expect(
            await app.askToQuit(tester, anyway: true),
            AppExitResponse.exit,
          );

          app.shelf.failsUpdates = false;
          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('renamed before its text was loaded, and taken away, is '
            'the same note under its new name', (tester) async {
          await pump(tester);
          app.shelf.loadGate = Completer<void>();
          final editor = await app.openNote(tester, id: 'a', loaded: false);
          await editor.rename(tester, 'Groceries');
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          app.shelf.loadGate!.complete();
          await settle(tester);

          expect((await app.shelf.getNoteMetadata('a'))!.title, 'Groceries');
          expect(app.shelf.bodyOf('a'), 'alpha');
          expect(app.shelf.created, isEmpty);
        });

        testInShell('renamed before its text was loaded, and staying, is '
            'written under its new name', (tester) async {
          await pump(tester);
          app.shelf.loadGate = Completer<void>();
          final editor = await app.openNote(tester, id: 'a', loaded: false);
          await editor.rename(tester, 'Groceries');
          app.shelf.loadGate!.complete();
          await settleUntil(tester, () => editor.isReady);
          expect(editor.saveStatus, SaveStatus.unsaved);
          await outlastAutoSave(tester);

          expect(editor.title, 'Groceries');
          expect(editor.saveStatus, SaveStatus.saved);
          expect((await app.shelf.getNoteMetadata('a'))!.title, 'Groceries');
          expect(app.shelf.bodyOf('a'), 'alpha');
          expect(app.shelf.writes, hasLength(1));
        });

        testInShell('of an imported note, whose lines end another way, taken '
            'away is written over it', (tester) async {
          await pump(tester);
          app.shelf.put('a', 'alpha\r\nbeta', title: 'Title of a');
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          PageSeat.of(editor.page)!.leave();
          await settle(tester);

          expect(app.shelf.bodyOf('a'), 'alpha\nbeta typed');
          expect(app.shelf.created, isEmpty);
        });

        testInShell('renamed, its text changed elsewhere meanwhile, and taken '
            'away, renames the note and copies nothing', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.rename(tester, 'Groceries');
          app.shelf.put('a', 'theirs', title: 'Title of a');
          PageSeat.of(editor.page)!.leave();
          await settle(tester);

          expect((await app.shelf.getNoteMetadata('a'))!.title, 'Groceries');
          expect(app.shelf.bodyOf('a'), 'theirs');
          expect(app.shelf.created, isEmpty);
        });

        testInShell('whose database closes and opens again, as for a rename, '
            'writes on, and its bar tells the truth throughout', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' before');
          app.closeDatabase();
          await tester.pump(const Duration(milliseconds: 5100));
          await settle(tester);
          expect(editor.saveStatus, SaveStatus.error);

          app.reopenDatabase();
          await editor.type(tester, ' after');
          expect(editor.saveStatus, isNot(SaveStatus.saved));
          await outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'alpha before after');
          expect(editor.saveStatus, SaveStatus.saved);
          expect(await app.askToQuit(tester), AppExitResponse.exit);
        });

        testInShell('taken away while its database is closed for a rename is '
            'written once it is open again', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          app.closeDatabase();
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);
          expect(app.shelf.writes, isEmpty);

          app.reopenDatabase();
          await outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          expect(app.shelf.created, isEmpty);
        });

        testInShell('left standing over another database writes nothing there, '
            'never reads saved, and is in nobody\'s way', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          expect(editor.saveStatus, SaveStatus.saved);
          final log = await printedBy(() async {
            app.switchDatabase();
            await tester.pump();
            expect(editor.saveStatus, SaveStatus.error);
            expect(await app.askToQuit(tester), AppExitResponse.exit);

            await editor.type(tester, ' typed');
            await outlastAutoSave(tester);
            expect(editor.saveStatus, SaveStatus.error);
            await app.hideWindow(tester);
            app.windowComesBack(tester);
            app.shelf.mergeDelete('a');
            await settle(tester);
            expect(
              await app.askToQuit(tester, anyway: false),
              AppExitResponse.cancel,
            );
            await app.pickNote(tester, id: 'b');
            await settleUntil(tester, () => !editor.isMounted);
            await outlastAutoSave(tester);
          });
          expect(tester.takeException(), isNull);
          expect(app.shelf.writes, isEmpty);
          expect(app.shelf.created, isEmpty);
          expect(
            log.where((line) => line.contains('its database is not open,')),
            hasLength(1),
          );
        });

        testInShell('whose label is picked over another database labels no '
            'note there', (tester) async {
          await pump(tester);
          await app.openNote(tester, id: 'a');
          Future<void> pickLabel({VoidCallback? meanwhile}) async {
            await tester.tap(
              find.bySemanticsIdentifier(SemanticsIds.editorMore),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text(l10n.labelAction));
            final red = find.bySemanticsLabel(l10n.labelRed);
            await settleUntil(tester, () => red.evaluate().isNotEmpty);
            await tester.pumpAndSettle();
            meanwhile?.call();
            await tester.tap(red);
            await tester.pumpAndSettle();
            await settle(tester);
          }

          await pickLabel();
          expect(app.shelf.labelled, ['a']);
          await pickLabel(meanwhile: app.switchDatabase);
          expect(app.shelf.labelled, ['a']);
        });

        testInShell('whose folder picker closes over another database takes no '
            'folder over from the note there', (tester) async {
          GetIt.I
            ..registerSingleton<RecentDestinationsService>(
              RecentDestinationsService(),
            )
            ..registerSingleton<FolderNameIndex>(_NoFolderNames());
          await pump(tester);
          await app.openNote(tester, id: 'a');
          final menu = find.bySemanticsIdentifier(SemanticsIds.editorMore);
          await tester.tap(menu);
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.moveToFolder));
          final cancel = find.text(l10n.cancel);
          await settleUntil(tester, () => cancel.evaluate().isNotEmpty);
          await tester.pumpAndSettle();

          app.switchDatabase();
          app.shelf.put('a', 'alpha', folderId: 'elsewhere');
          app.folders.known = FolderShelf.folder('elsewhere');
          await tester.tap(cancel);
          await tester.pumpAndSettle();
          await settle(tester);
          await tester.tap(menu);
          await tester.pumpAndSettle();
          expect(find.text(l10n.moveToFolder), findsOneWidget);
          expect(find.text(app.folders.known!.name), findsNothing);
        });

        testInShell('taken away over another database hands nothing on', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          app.switchDatabase();
          PageSeat.of(editor.page)!.leave();
          await outlastAutoSave(tester);
          expect(app.shelf.writes, isEmpty);
          expect(app.shelf.created, isEmpty);
        });

        group('away in another database and back in its own,', () {
          /// The note [id] of a database of its own, which [switchTo] leaves
          /// for one that has another note under that id.
          Future<Editor> openOwn(WidgetTester tester, String? id) async {
            await app.switchTo(tester, 'mine');
            await pump(tester);
            return app.openNote(tester, id: id);
          }

          Future<void> leaveOwn(WidgetTester tester) async {
            await app.switchTo(tester, 'other');
            app.shelf.put('a', 'another alpha');
          }

          for (final times in const [1, 2]) {
            testInShell('${times == 1 ? 'once' : 'twice'}, writes nothing '
                'there and all of it here, unasked', (tester) async {
              final editor = await openOwn(tester, 'a');
              var text = 'alpha';
              for (var time = 0; time < times; time++) {
                await editor.type(tester, ' before');
                await leaveOwn(tester);
                expect(editor.saveStatus, SaveStatus.error);
                await editor.type(tester, ' away');
                await outlastAutoSave(tester);
                expect(editor.saveStatus, SaveStatus.error);
                expect(app.unsavedWork.hasUnwritten, isTrue);
                expect(app.shelf.bodyOf('a'), 'another alpha');

                await app.switchTo(tester, 'mine');
                text = '$text before away';
                expect(app.shelf.bodyOf('a'), text);
                expect(editor.saveStatus, SaveStatus.saved);
                expect(app.unsavedWork.hasUnwritten, isFalse);
              }
              await editor.type(tester, ' after');
              expect(editor.saveStatus, SaveStatus.unsaved);
              await outlastAutoSave(tester);
              expect(app.shelf.bodyOf('a'), '$text after');
              expect(editor.saveStatus, SaveStatus.saved);
              expect(editor.text, '$text after');
              expect(app.shelf.created, isEmpty);
            });
          }

          testInShell('with nothing typed reads saved again, and neither '
              'shows nor writes the other note', (tester) async {
            final editor = await openOwn(tester, 'a');
            await leaveOwn(tester);
            // The way back to a page has it read its note again.
            final over = await app.openNote(
              tester,
              id: 'b',
              from: detailPage(),
              loaded: false,
            );
            unawaited(AppNavigator.goBack());
            await settleUntil(tester, () => !over.isMounted);
            await settle(tester);
            expect(editor.text, 'alpha');

            await app.switchTo(tester, 'mine');
            expect(editor.saveStatus, SaveStatus.saved);
            await outlastAutoSave(tester);
            expect(app.shelf.writes, isEmpty);
          });

          testInShell('a new note begun there is created here', (tester) async {
            final editor = await openOwn(tester, null);
            await leaveOwn(tester);
            await editor.type(tester, 'typed');
            await outlastAutoSave(tester);
            expect(app.shelf.created, isEmpty);

            await app.switchTo(tester, 'mine');
            expect(app.shelf.createdBodies, ['typed']);
            await editor.type(tester, ' on');
            await outlastAutoSave(tester);
            expect(app.shelf.createdBodies, ['typed on']);
          });

          testInShell('gone in between has its text written behind it', (
            tester,
          ) async {
            final editor = await openOwn(tester, 'a');
            await leaveOwn(tester);
            await editor.type(tester, ' typed');
            PageSeat.of(editor.page)!.leave();
            await settle(tester);
            expect(editor.isMounted, isFalse);
            await app.hideWindow(tester);
            app.windowComesBack(tester);
            await outlastAutoSave(tester);
            expect(app.shelf.bodyOf('a'), 'another alpha');
            expect(app.shelf.created, isEmpty);
            expect(app.unsavedWork.hasUnwritten, isTrue);

            await app.switchTo(tester, 'mine');
            expect(app.shelf.bodyOf('a'), 'alpha typed');
            expect(app.shelf.created, isEmpty);
            expect(app.unsavedWork.hasUnwritten, isFalse);
          });

          for (final merges in const [true, false]) {
            testInShell('its claim is settled by the note, the merge '
                '${merges ? 'committed' : 'rolled back'} and announced to '
                'nobody', (tester) async {
              final editor = await openOwn(tester, 'a');
              await editor.type(tester, ' typed');
              expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
              if (merges) app.shelf.commitMerge('a', 'theirs');
              await leaveOwn(tester);
              expect(OpenNoteRegistry.claimsConflictFiling('a'), isFalse);

              await app.switchTo(tester, 'mine');
              await outlastAutoSave(tester);
              expect(app.shelf.bodyOf('a'), 'alpha typed');
              expect(app.shelf.createdBodies, merges ? ['theirs'] : isEmpty);
              expect(editor.text, 'alpha typed');
              expect(await app.askToQuit(tester), AppExitResponse.exit);
            });
          }

          testInShell('its claim outlasts a release there, where the merge is '
              'let go because its note is not found', (tester) async {
            final editor = await openOwn(tester, 'a');
            await editor.type(tester, ' typed');
            expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
            await editor.replaceAll(tester, 'alpha');
            app.shelf.commitMerge('a', 'theirs');
            await leaveOwn(tester);
            OpenNoteRegistry.release('a');

            await app.switchTo(tester, 'mine');
            await outlastAutoSave(tester);
            expect(editor.text, 'alpha');
            expect(app.shelf.createdBodies, ['theirs']);
          });

          testInShell('its claim ends with the way back from a page above, '
              'where its row could not be read before', (tester) async {
            final editor = await openOwn(tester, 'a');
            await editor.type(tester, ' typed');
            expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
            app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
            await settle(tester);
            await leaveOwn(tester);
            app.shelf.failsReads = true;
            await app.switchTo(tester, 'mine');
            expect(app.shelf.bodyOf('a'), 'alpha typed');

            app.shelf.failsReads = false;
            expect(await AppNavigator.goBack(), isTrue);
            await settle(tester);
            app.shelf.merge('a', 'theirs');
            await settle(tester);
            expect(editor.text, 'theirs');
            expect(app.shelf.created, isEmpty);
          });

          testInShell('writes nothing over a row it cannot read at first, where '
              'a merge left its text as the page went', (tester) async {
            final editor = await openOwn(tester, 'a');
            app.shelf.commitMerge('a', 'theirs');
            await leaveOwn(tester);
            await editor.type(tester, ' typed');
            app.shelf.failsReads = true;
            await app.switchTo(tester, 'mine');
            await outlastAutoSave(tester);
            expect(app.shelf.bodyOf('a'), 'theirs');
            expect(editor.saveStatus, SaveStatus.unsaved);

            app.shelf.failsReads = false;
            await outlastAutoSave(tester);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
            expect(app.shelf.createdBodies, ['theirs']);
            expect(editor.saveStatus, SaveStatus.saved);
          });

          testInShell('has a quit wait for no announcement of its claim, but '
              'for the row, and ask while that cannot be read', (tester) async {
            final editor = await openOwn(tester, 'a');
            await editor.type(tester, ' typed');
            expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
            app.shelf.commitMerge('a', 'theirs');
            await leaveOwn(tester);
            app.shelf.failsReads = true;
            await app.switchTo(tester, 'mine');
            expect(
              await app.askToQuit(tester, anyway: false),
              AppExitResponse.cancel,
            );
            expect(app.shelf.bodyOf('a'), 'theirs');

            app.shelf.failsReads = false;
            expect(await app.askToQuit(tester), AppExitResponse.exit);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
            expect(app.shelf.createdBodies, ['theirs']);
          });

          testInShell('gone before its row has been read has the text of its '
              'claim kept, which the merge wrote over', (tester) async {
            final editor = await openOwn(tester, 'a');
            await editor.type(tester, ' typed');
            expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
            await outlastAutoSave(tester);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
            app.shelf.commitMerge('a', 'theirs');
            await leaveOwn(tester);

            final gate = app.shelf.loadGate = Completer<void>();
            await app.switchTo(tester, 'mine');
            PageSeat.of(editor.page)!.leave();
            await settle(tester);
            expect(editor.isMounted, isFalse);
            expect(app.shelf.created, isEmpty);
            app.shelf.loadGate = null;
            gate.complete();
            await settle(tester);
            expect(app.shelf.bodyOf('a'), 'theirs');
            expect(app.shelf.createdBodies, ['alpha typed']);
            expect(app.unsavedWork.hasUnwritten, isFalse);
          });

          /// A page back at a note that a merge deleted under its claim, its
          /// text written before that and so stored nowhere now. That the note
          /// is gone it is told at once, and what is left of it only with
          /// [answer].
          Future<Editor> deletedUnderClaim(WidgetTester tester) async {
            final editor = await openOwn(tester, 'a');
            await editor.type(tester, ' typed');
            expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
            await outlastAutoSave(tester);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
            app.shelf.buryUnannounced('a');
            await leaveOwn(tester);
            app.shelf.loadGate = Completer<void>();
            await app.switchTo(tester, 'mine');
            expect(app.shelf.created, isEmpty);
            return editor;
          }

          Future<void> answer(WidgetTester tester) async {
            final gate = app.shelf.loadGate!;
            app.shelf.loadGate = null;
            gate.complete();
            await settle(tester);
          }

          testInShell('its note deleted under its claim, keeps the text once '
              'that can be done, and has a quit wait for it', (tester) async {
            final editor = await deletedUnderClaim(tester);
            app.shelf.failsReads = true;
            await answer(tester);
            expect(app.shelf.created, isEmpty);
            expect(editor.isMounted, isTrue);
            expect(app.unsavedWork.hasUnwritten, isTrue);

            app.shelf.failsReads = false;
            expect(await app.askToQuit(tester), AppExitResponse.exit);
            expect(app.shelf.createdBodies, ['alpha typed']);
            expect(editor.text, 'alpha typed');
          });

          testInShell('its note deleted under its claim, has the text kept '
              'where it goes before that is done', (tester) async {
            final editor = await deletedUnderClaim(tester);
            PageSeat.of(editor.page)!.leave();
            await settle(tester);
            expect(editor.isMounted, isFalse);
            await answer(tester);
            expect(app.shelf.createdBodies, ['alpha typed']);
            expect(app.unsavedWork.hasUnwritten, isFalse);
          });

          testInShell('its note deleted under its claim, keeps the text in its '
              'own folder though the other one opens meanwhile', (
            tester,
          ) async {
            final editor = await deletedUnderClaim(tester);
            await app.switchTo(tester, 'other');
            app.shelf.put('a', 'another alpha', folderId: 'elsewhere');
            // The gate is of the first one's notes and the second one's alike.
            await answer(tester);
            await app.switchTo(tester, 'mine');
            expect(editor.isMounted, isTrue);
            expect(app.shelf.createdBodies, ['alpha typed']);
            final kept = await app.shelf.getNoteMetadata('new-1');
            expect(kept!.folderId, editorFolder);
          });

          testInShell('asked to go at once reads its row before it writes', (
            tester,
          ) async {
            final editor = await openOwn(tester, 'a');
            app.shelf.commitMerge('a', 'theirs');
            await leaveOwn(tester);
            await editor.type(tester, ' typed');
            final gate = app.shelf.loadGate = Completer<void>();
            await app.switchTo(tester, 'mine');
            await app.pickNote(tester, id: 'b');
            await settle(tester);
            expect(editor.isMounted, isTrue);
            expect(app.shelf.bodyOf('a'), 'theirs');

            app.shelf.loadGate = null;
            gate.complete();
            await settle(tester);
            expect(editor.isMounted, isFalse);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
            expect(app.shelf.createdBodies, ['theirs']);
          });

          testInShell('whose first text is from before the merge shows the '
              'merged one, once its row can be read', (tester) async {
            await app.switchTo(tester, 'mine');
            await pump(tester);
            final read = app.shelf.heldReads = Completer<void>();
            final editor = await app.openNote(tester, id: 'a', loaded: false);
            app.shelf.commitMerge('a', 'theirs');
            await leaveOwn(tester);
            await app.switchTo(tester, 'mine');
            read.complete();
            await settleUntil(tester, () => editor.isReady);
            app.shelf.heldReads = null;
            await settle(tester);
            expect(editor.text, 'theirs');

            await editor.type(tester, ' typed');
            await outlastAutoSave(tester);
            expect(app.shelf.bodyOf('a'), 'theirs typed');
            expect(app.shelf.created, isEmpty);
          });

          testInShell('renamed before any text is loaded can go when it is '
              'asked, under its new name', (tester) async {
            await app.switchTo(tester, 'mine');
            await pump(tester);
            app.shelf.loadGate = Completer<void>();
            final editor = await app.openNote(tester, id: 'a', loaded: false);
            await leaveOwn(tester);
            await app.switchTo(tester, 'mine');
            await editor.rename(tester, 'Groceries');
            await app.pickNote(tester, id: 'b');
            await settleUntil(tester, () => !editor.isMounted);
            expect(
              (await app.shelf.getNoteMetadata('a'))!.title,
              'Groceries',
            );
            expect(app.shelf.bodyOf('a'), 'alpha');
            app.shelf.loadGate!.complete();
            await settle(tester);
          });

          testInShell('closes where its note was deleted as it was left, with '
              'nothing typed', (tester) async {
            final editor = await openOwn(tester, 'a');
            app.shelf.buryUnannounced('a');
            await leaveOwn(tester);
            expect(editor.isMounted, isTrue);

            await app.switchTo(tester, 'mine');
            expect(editor.isMounted, isFalse);
            expect(find.text(l10n.noteNotFound), findsOneWidget);
            expect(app.shelf.created, isEmpty);
          });

          testInShell('shows what a merge brought as it was left', (
            tester,
          ) async {
            final editor = await openOwn(tester, 'a');
            app.shelf.commitMerge('a', 'theirs');
            await leaveOwn(tester);
            app.shelf.merge('a', 'another still');
            await settle(tester);
            expect(editor.text, 'alpha');

            await app.switchTo(tester, 'mine');
            expect(editor.text, 'theirs');
            await outlastAutoSave(tester);
            expect(app.shelf.bodyOf('a'), 'theirs');
            expect(app.shelf.created, isEmpty);
          });

          testInShell('keeps a title typed over one that a merge brought as it '
              'was left, moved in the list before it is written', (
            tester,
          ) async {
            final editor = await openOwn(tester, 'a');
            app.shelf.commitMerge('a', 'alpha', title: 'Theirs');
            await leaveOwn(tester);
            await editor.rename(tester, 'Mine');
            app.shelf.updateGate = Completer<void>();
            await app.switchTo(tester, 'mine');
            app.shelf.moveInList('a', 'other');
            app.shelf.updateGate!.complete();
            await outlastAutoSave(tester);
            expect(editor.title, 'Mine');
            expect(app.shelf.titleWrites, ['Mine']);
          });

          testInShell('has a change it was handling as it was left handled '
              'then', (tester) async {
            final editor = await openOwn(tester, 'a');
            await editor.type(tester, ' typed');
            final gate = app.shelf.createGate = Completer<void>();
            app.shelf.merge('a', 'theirs');
            await settle(tester);
            app.shelf.merge('a', 'theirs again');
            await leaveOwn(tester);
            app.shelf.isClosed = true;
            gate.complete();
            await settle(tester);
            app.shelf.isClosed = false;
            await outlastAutoSave(tester);
            expect(app.shelf.created, isEmpty);

            await app.switchTo(tester, 'mine');
            await outlastAutoSave(tester);
            expect(
              app.shelf.createdBodies,
              unorderedEquals(['theirs', 'theirs again']),
            );
            expect(app.shelf.bodyOf('a'), 'alpha typed');
          });

          testInShell('its text being kept after a delete as it was left, says '
              'nothing there and keeps it here', (tester) async {
            final editor = await openOwn(tester, 'a');
            await editor.type(tester, ' typed');
            // Its place is read here, and answered over the next one.
            final gate = app.shelf.heldReads = Completer<void>();
            app.shelf.mergeDelete('a');
            await settle(tester);
            await leaveOwn(tester);
            app.shelf.heldReads = null;
            gate.complete();
            await settle(tester);
            expect(find.text(l10n.syncNoteKeptAsNewFailed), findsNothing);
            expect(app.shelf.created, isEmpty);

            await app.switchTo(tester, 'mine');
            await settle(tester);
            expect(app.shelf.createdBodies, ['alpha typed']);
            expect(find.text(l10n.syncNoteKeptAsNew), findsOneWidget);
          });

          testInShell('stays over a new database under the old name, its own '
              'deleted: nothing of it lands there', (tester) async {
            final editor = await openOwn(tester, 'a');
            await editor.type(tester, ' typed');
            await leaveOwn(tester);
            await app.deleteDatabase(tester, 'mine');
            await app.switchTo(tester, 'mine');
            app.shelf.put('a', 'alpha');
            await outlastAutoSave(tester);
            expect(editor.saveStatus, SaveStatus.error);
            PageSeat.of(editor.page)!.leave();
            await outlastAutoSave(tester);
            expect(app.shelf.bodyOf('a'), 'alpha');
            expect(app.shelf.created, isEmpty);
            expect(app.unsavedWork.hasUnwritten, isFalse);
          });
        });

        testInShell('deleted on this device under it keeps its text as a new '
            'note, and goes', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          app.shelf.buryUnannounced('a');
          await app.openNote(tester, id: 'b');

          expect(editor.isMounted, isFalse);
          expect(app.shelf.createdBodies, ['alpha typed']);
        });

        testInShell('stays on the way back whose write failed, which works '
            'again once one lands', (tester) async {
          await pump(tester);
          await app.openNote(tester, id: 'b');
          final editor = await app.openNote(
            tester,
            id: 'a',
            from: detailPage(),
          );
          app.shelf.failsUpdates = true;
          await editor.type(tester, ' typed');
          unawaited(AppNavigator.goBack());
          await untilKeptOpen(tester);
          expect(editor.isMounted, isTrue);

          app.shelf.failsUpdates = false;
          unawaited(AppNavigator.goBack());
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.writes, ['alpha typed']);
        });
      });

      group('with its create not back yet, a seated new note', () {
        /// 'one' has gone out with the create, which hangs; ' two' has not.
        Future<Editor> creating(WidgetTester tester, {Finder? from}) async {
          app.shelf.createGate = Completer<void>();
          final editor = await app.openNote(tester, id: null, from: from);
          await editor.type(tester, 'one');
          await editor.type(tester, ' two');
          expect(app.shelf.writes, isEmpty);
          return editor;
        }

        Future<void> letCreateLand(WidgetTester tester) async {
          app.shelf.createGate!.complete();
          app.shelf.createGate = null;
          await settle(tester);
        }

        testInShell('replaced by another note waits for the create, and is '
            'written whole', (tester) async {
          await pump(tester);
          final editor = await creating(tester);
          await app.pickNote(tester, id: 'b');
          await settle(tester);
          expect(editor.isMounted, isTrue);

          await letCreateLand(tester);
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.createdBodies, ['one two']);
          await outlastAutoSave(tester);
          expect(app.shelf.writes, ['one', 'one two']);
          expect(tester.takeException(), isNull);
        });

        testInShell('whose section changes waits for the create, and is '
            'written whole', (tester) async {
          await pump(tester);
          final editor = await creating(tester);
          unawaited(app.shell.open(calendarPlace));
          await settle(tester);
          expect(editor.isMounted, isTrue);

          await letCreateLand(tester);
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.createdBodies, ['one two']);
        });

        testInShell('stays while its create fails, and says so', (
          tester,
        ) async {
          await pump(tester);
          app.shelf.failsCreates = true;
          final editor = await app.openNote(tester, id: null);
          await editor.type(tester, 'one');
          await app.pickNote(tester, id: 'b');
          await untilKeptOpen(tester);
          expect(editor.isMounted, isTrue);
          expect(editor.text, 'one');

          app.shelf.failsCreates = false;
          await app.openNote(tester, id: 'b');
          expect(editor.isMounted, isFalse);
          expect(app.shelf.createdBodies, ['one']);
        });

        testInShell('taken away without being asked is one note, whole', (
          tester,
        ) async {
          await pump(tester);
          final editor = await creating(tester);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);

          await letCreateLand(tester);
          expect(app.shelf.createdBodies, ['one two']);
        });

        testInShell('left by the way back waits for the create, and is '
            'written whole', (tester) async {
          await pump(tester);
          await app.openNote(tester, id: 'b');
          final editor = await creating(tester, from: detailPage());
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.shellDetailBack),
          );
          await settle(tester);
          expect(editor.isMounted, isTrue);
          expect(app.shelf.writes, isEmpty);

          await letCreateLand(tester);
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.createdBodies, ['one two']);
        });

        testInShell('is whole in storage once the create lands behind a '
            'hidden window', (tester) async {
          await pump(tester);
          await creating(tester);
          await app.hideWindow(tester);
          expect(app.shelf.writes, isEmpty);

          await letCreateLand(tester);
          expect(app.shelf.writes, ['one', 'one two']);
        });

        testInShell('has a quit wait for the create and the rest', (
          tester,
        ) async {
          await pump(tester);
          await creating(tester);
          final answer = await app.askToQuit(
            tester,
            meanwhile: () => letCreateLand(tester),
          );
          expect(answer, AppExitResponse.exit);
          expect(app.shelf.createdBodies, ['one two']);
        });

        testInShell('whose title is still being looked up, replaced, waits '
            'for it and is written whole', (tester) async {
          await pump(tester);
          app.shelf.titleGate = Completer<void>();
          final editor = await app.openNote(tester, id: null);
          await editor.rename(tester, 'Groceries');
          await editor.type(tester, 'milk');
          await app.pickNote(tester, id: 'b');
          await settle(tester);
          expect(editor.isMounted, isTrue);

          app.shelf.titleGate!.complete();
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.createdBodies, ['milk']);
          final note = await app.shelf.getNoteMetadata('new-1');
          expect(note!.title, 'Groceries');
        });

        testInShell('whose title is still being looked up, taken away without '
            'being asked, is written all the same', (tester) async {
          await pump(tester);
          app.shelf.titleGate = Completer<void>();
          final editor = await app.openNote(tester, id: null);
          await editor.rename(tester, 'Groceries');
          await editor.type(tester, 'milk');
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);

          app.shelf.titleGate!.complete();
          await settle(tester);
          expect(app.shelf.createdBodies, ['milk']);
          final note = await app.shelf.getNoteMetadata('new-1');
          expect(note!.title, 'Groceries');
        });
      });

      // A note asked for while a page lies over the window is a route there.
      group('over a page over the window, an editor', () {
        Future<Editor> typed(WidgetTester tester) async {
          final editor = await app.openNote(tester, id: 'a');
          expect(PageSeat.of(editor.page), isA<RouteSeat>());
          await editor.type(tester, ' typed');
          expect(app.shelf.writes, isEmpty);
          return editor;
        }

        testInShell('is written by its back arrow, and goes', (tester) async {
          await pump(tester, seated: false);
          final editor = await typed(tester);
          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.navBack));
          await settleUntil(tester, () => app.shelf.writes.isNotEmpty);
          await tester.pumpAndSettle();

          expect(app.shelf.writes, ['alpha typed']);
          expect(editor.isMounted, isFalse);
          expect(find.text('page over it all'), findsOneWidget);
        });

        testInShell('is written by the Back command, and goes', (tester) async {
          await pump(tester, seated: false);
          final editor = await typed(tester);
          unawaited(app.shell.navigator.maybePop());
          await settleUntil(tester, () => app.shelf.writes.isNotEmpty);
          await tester.pumpAndSettle();

          expect(app.shelf.writes, ['alpha typed']);
          expect(editor.isMounted, isFalse);
        });

        testInShell('is written when another note opens over it', (
          tester,
        ) async {
          await pump(tester, seated: false);
          final editor = await typed(tester);
          await app.openNote(tester, id: 'b', from: detailPage());

          expect(editor.isMounted, isTrue);
          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('cannot be left for a section: the pick opens over it, '
            'and it is written', (tester) async {
          await pump(tester, seated: false);
          final editor = await typed(tester);
          unawaited(app.shell.open(calendarPlace));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));

          expect(editor.isMounted, isTrue);
          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('writes when the window hides', (tester) async {
          await pump(tester, seated: false);
          await typed(tester);
          await app.hideWindow(tester);

          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('is written before a quit is answered', (tester) async {
          await pump(tester, seated: false);
          await typed(tester);

          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('left by the way back with its create not back yet waits '
            'for it, and is written whole', (tester) async {
          await pump(tester, seated: false);
          app.shelf.createGate = Completer<void>();
          final editor = await app.openNote(tester, id: null);
          await editor.type(tester, 'one');
          await editor.type(tester, ' two');
          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.navBack));
          await settle(tester);
          await tester.pumpAndSettle();
          expect(editor.isMounted, isTrue);

          app.shelf.createGate!.complete();
          await settleUntil(tester, () => app.shelf.writes.length > 1);
          expect(app.shelf.createdBodies, ['one two']);
          await tester.pumpAndSettle();
          await settleUntil(tester, () => !editor.isMounted);
        });

        testInShell('left by the way back though its write failed goes, and '
            'the write is tried again behind it', (tester) async {
          await pump(tester, seated: false);
          final editor = await typed(tester);
          app.shelf.failsUpdates = true;
          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.navBack));
          await settle(tester);
          await tester.pumpAndSettle();
          expect(editor.isMounted, isFalse);
          expect(app.shelf.writes, isEmpty);

          app.shelf.failsUpdates = false;
          await outlastAutoSave(tester);
          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('left though its write failed, and opened again before the '
            'next try, is not written under: the text is a note beside it, and '
            'said to be one', (tester) async {
          await pump(tester, seated: false);
          final left = await typed(tester);
          app.shelf.failsUpdates = true;
          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.navBack));
          await settle(tester);
          await tester.pumpAndSettle();
          expect(left.isMounted, isFalse);
          app.shelf.failsUpdates = false;

          final editor = await app.openNote(tester, id: 'a');
          expect(editor.text, 'alpha');
          expect(app.shelf.created, isEmpty, reason: 'the next try is ahead');
          await tester.pump(const Duration(seconds: 2));
          await settle(tester);
          expect(find.text(l10n.noteTextKeptAsNew), findsOneWidget);
          await outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'alpha');
          expect(app.shelf.createdBodies, ['alpha typed']);

          await editor.type(tester, ' again');
          await tester.pump(const Duration(milliseconds: 5100));
          expect(app.shelf.bodyOf('a'), 'alpha again');
        });

        testInShell('whose note was deleted beside it, left by the way back, '
            'says that its text is a new note', (tester) async {
          await pump(tester, seated: false);
          final editor = await typed(tester);
          await app.shelf.deleteNote('a');
          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.navBack));
          await settle(tester);
          await tester.pumpAndSettle();
          expect(editor.isMounted, isFalse);
          expect(app.shelf.createdBodies, ['alpha typed']);
          expect(find.text(l10n.noteTextKeptAsNew), findsOneWidget);
        });

        testInShell('covered and deleted elsewhere, whose text then became a '
            'new note, stays open once it is in front', (tester) async {
          await pump(tester, seated: false);
          final editor = await app.openNote(tester, id: 'a');
          final over = await app.openNote(tester, id: 'b', from: detailPage());
          app.shelf.mergeDelete('a');
          await settle(tester);
          expect(editor.isMounted, isTrue);
          await editor.type(tester, ' typed');
          await app.hideWindow(tester);
          expect(app.shelf.createdBodies, ['alpha typed']);

          // Nothing is drawn, so nothing goes, until the window is back.
          app.windowComesBack(tester);
          PageSeat.of(over.page)!.leave();
          await settle(tester);
          await tester.pump(const Duration(milliseconds: 500));
          await settle(tester);
          expect(over.isMounted, isFalse);
          expect(editor.isMounted, isTrue);
          expect(find.text(l10n.syncNoteDeletedElsewhere), findsNothing);
          expect(app.shelf.createdBodies, ['alpha typed']);
        });

        testInShell('whose route is removed without a pop is written all the '
            'same', (tester) async {
          await pump(tester, seated: false);
          final editor = await typed(tester);
          PageSeat.of(editor.page)!.leave();
          await tester.pumpAndSettle();
          await settle(tester);

          expect(editor.isMounted, isFalse);
          expect(app.shelf.writes, ['alpha typed']);
        });

        testInShell('two new ones, each with its create out, each take their '
            'own answer', (tester) async {
          await pump(tester, seated: false);
          final firstGate = app.shelf.createGate = Completer<void>();
          final first = await app.openNote(tester, id: null);
          await first.type(tester, 'first');
          final secondGate = app.shelf.createGate = Completer<void>();
          final second = await app.openNote(
            tester,
            id: null,
            from: detailPage(),
          );
          await second.type(tester, 'second');

          secondGate.complete();
          await settle(tester);
          firstGate.complete();
          await settle(tester);
          await first.type(tester, ' more');
          await tester.pump(const Duration(milliseconds: 5100));
          expect(app.shelf.createdBodies, ['second', 'first more']);
        });

        testInShell('with its create not back yet is whole in storage once '
            'the create lands behind a hidden window', (tester) async {
          await pump(tester, seated: false);
          app.shelf.createGate = Completer<void>();
          final editor = await app.openNote(tester, id: null);
          await editor.type(tester, 'one');
          await editor.type(tester, ' two');
          await app.hideWindow(tester);
          expect(app.shelf.writes, isEmpty);

          app.shelf.createGate!.complete();
          await settle(tester);
          expect(app.shelf.writes, ['one', 'one two']);
        });

        testInShell('with its create not back yet is whole in storage before '
            'a quit is answered', (tester) async {
          await pump(tester, seated: false);
          app.shelf.createGate = Completer<void>();
          final editor = await app.openNote(tester, id: null);
          await editor.type(tester, 'one');
          await editor.type(tester, ' two');
          final answer = await app.askToQuit(
            tester,
            meanwhile: () async => app.shelf.createGate!.complete(),
          );
          expect(answer, AppExitResponse.exit);
          expect(app.shelf.createdBodies, ['one two']);
        });
      });

      group('a synced change reaches', () {
        testInShell('a seated editor in front: the text is taken over, with '
            'a message', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.merge('a', 'from the other device');
          await settle(tester);

          expect(editor.text, 'from the other device');
          expect(find.text(l10n.syncNoteUpdatedElsewhere), findsOneWidget);
        });

        testInShell('a seated editor covered in its column: it takes the text '
            'over in silence', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await settle(tester);

          app.shelf.merge('a', 'from the other device');
          await settle(tester);
          expect(editor.text, 'from the other device');
          expect(find.text(l10n.syncNoteUpdatedElsewhere), findsNothing);
        });

        testInShell('a seated editor under a dialog, which hides no page: the '
            'text is taken over, with a message', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await openDialog(tester);

          app.shelf.merge('a', 'from the other device');
          await settle(tester);
          expect(editor.text, 'from the other device');
          expect(find.text(l10n.syncNoteUpdatedElsewhere), findsOneWidget);
        });

        testInShell('no covered editor whose note cannot be read as it is '
            'shown again: it stays as it was', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await settle(tester);

          app.shelf.failsReads = true;
          expect(await AppNavigator.goBack(), isTrue);
          await settle(tester);
          expect(editor.text, 'alpha');
        });

        testInShell('an editor covered on a route: it takes the text over in '
            'silence', (tester) async {
          await pump(tester, seated: false);
          final editor = await app.openNote(tester, id: 'a');
          await app.openNote(tester, id: 'b', from: detailPage());

          app.shelf.merge('a', 'from the other device');
          await settle(tester);
          expect(editor.text, 'from the other device');
          expect(find.text(l10n.syncNoteUpdatedElsewhere), findsNothing);
        });

        testInShell('no editor of a section that is not shown: it went with '
            'its section', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          unawaited(app.shell.open(calendarPlace));
          await settle(tester);
          expect(editor.isMounted, isFalse);

          app.shelf.merge('a', 'from the other device');
          await settle(tester);
          expect(find.text(l10n.syncNoteUpdatedElsewhere), findsNothing);
          expect(app.shelf.writes, isEmpty);
        });
      });

      group('a synced change under a seated editor with unsaved text', () {
        Future<Editor> merged(WidgetTester tester) async {
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          app.shelf.merge('a', 'theirs');
          await settle(tester);
          return editor;
        }

        testInShell('lets the page that is picked over go with its own text '
            'written, and has its copy filed behind it', (tester) async {
          await pump(tester);
          app.shelf.createGate = Completer<void>();
          final editor = await merged(tester);
          await app.pickNote(tester, id: 'b');
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          expect(app.shelf.created, isEmpty);

          app.shelf.createGate!.complete();
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
        });

        testInShell('lets it go though that copy cannot be filed yet, and '
            'has it filed once it can', (tester) async {
          await pump(tester);
          app.shelf.failsCreates = true;
          final editor = await merged(tester);
          await app.pickNote(tester, id: 'b');
          await settleUntil(tester, () => !editor.isMounted);
          expect(find.text(l10n.noteKeptOpenUnsaved), findsNothing);
          expect(app.shelf.bodyOf('a'), 'alpha typed');

          app.shelf.failsCreates = false;
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
        });

        testInShell('that renamed the note too has its copy under that name', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          app.shelf.merge('a', 'theirs', title: 'Renamed elsewhere');
          await settle(tester);
          expect(app.shelf.createdBodies, ['theirs']);
          final copy = await app.shelf.getNoteMetadata('new-1');
          expect(copy!.title, startsWith('Renamed elsewhere'));
        });

        testInShell('that only renamed the note has the text of a page taken '
            'away land there, under the new name', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          app.shelf.merge('a', 'alpha', title: 'Renamed elsewhere');
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          final note = await app.shelf.getNoteMetadata('a');
          expect(note!.title, 'Renamed elsewhere');
          expect(app.shelf.created, isEmpty);
        });

        testInShell('has a quit ask while its copy cannot be filed', (
          tester,
        ) async {
          await pump(tester);
          app.shelf.failsCreates = true;
          await merged(tester);
          expect(
            await app.askToQuit(tester, anyway: false),
            AppExitResponse.cancel,
          );

          app.shelf.failsCreates = false;
          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
        });

        testInShell('makes no copy of what the note holds when the page is '
            'taken away with its copy unfiled: its own text goes beside it', (
          tester,
        ) async {
          await pump(tester);
          app.shelf.failsCreates = true;
          final editor = await merged(tester);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);
          expect(app.shelf.created, isEmpty);

          app.shelf.failsCreates = false;
          await outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'theirs');
          expect(app.shelf.createdBodies, ['alpha typed']);
        });

        testInShell('not handled yet when the page is taken away is not '
            'written over, and nothing of it is lost', (tester) async {
          await pump(tester);
          app.shelf.createGate = Completer<void>();
          final editor = await merged(tester);
          // Its handler waits for the one that is filing.
          app.shelf.merge('a', 'theirs again');
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);

          app.shelf.createGate!.complete();
          await settle(tester);
          expect(app.shelf.bodyOf('a'), 'theirs again');
          expect(
            app.shelf.createdBodies,
            unorderedEquals(['theirs', 'alpha typed']),
          );
        });

        testInShell('that the page wrote over before it was announced is '
            'filed', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          final tell = app.mergeUntold(tester, 'a', 'theirs');
          await app.hideWindow(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');

          await tell();
          expect(app.shelf.createdBodies, ['theirs']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          expect(editor.text, 'alpha typed');
        });

        testInShell('of an editor covered in its column is filed in silence, '
            'and not told of after either', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await settle(tester);
          await editor.type(tester, ' typed');
          app.shelf.merge('a', 'theirs');
          await settle(tester);
          expect(app.shelf.createdBodies, ['theirs']);
          final filed = find.text(l10n.syncNoteConflictCopyFiled);
          expect(filed, findsNothing);

          expect(await AppNavigator.goBack(), isTrue);
          await settle(tester);
          expect(filed, findsNothing);
          expect(editor.text, 'alpha typed');
        });

        testInShell('that the page wrote over before it was announced is '
            'filed and not shown with a title still to be written', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          final tell = app.mergeUntold(tester, 'a', 'theirs');
          await app.hideWindow(tester);
          app.windowComesBack(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          await editor.rename(tester, 'Groceries');

          await tell();
          expect(app.shelf.createdBodies, ['theirs']);
          expect(editor.text, 'alpha typed');
          await outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          final row = await app.shelf.getNoteMetadata('a');
          expect(row!.title, 'Groceries');
        });

        testInShell('that renamed the note, its text written over before it '
            'was announced, is told of once: as a copy', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          final tell = app.mergeUntold(tester, 'a', 'theirs', title: 'Renamed');
          await app.hideWindow(tester);
          app.windowComesBack(tester);

          app.shelf.createGate = Completer<void>();
          await tell();
          expect(find.text(l10n.syncNoteUpdatedElsewhere), findsNothing);
          app.shelf.createGate!.complete();
          await settle(tester);
          expect(find.text(l10n.syncNoteConflictCopyFiled), findsOneWidget);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(editor.text, 'alpha typed');
        });

        testInShell('that is announced while its database is closed is kept, '
            'whatever is typed before it opens again', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          final merge = app.shelf.commitMerge('a', 'theirs');
          app.closeDatabase();
          app.shelf.announceMerged(merge, 'theirs');
          await settle(tester);
          await editor.type(tester, ' typed');
          app.reopenDatabase();
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          expect(editor.text, 'alpha typed');
        });

        testInShell('committed and still to be announced has a quit wait, and '
            'is filed where the text went over it', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          final merge = app.shelf.commitMerge('a', 'theirs');
          final announced = Completer<void>();
          unawaited(
            OpenNoteRegistry.whileAnnouncing(() => announced.future),
          );
          final answer = await app.askToQuit(
            tester,
            meanwhile: () async {
              await settle(tester);
              expect(app.shelf.bodyOf('a'), 'alpha typed');
              app.shelf.announceMerged(merge, 'theirs');
              announced.complete();
            },
          );
          expect(answer, AppExitResponse.exit);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
        });

        testInShell('committed and not announced for as long as a quit waits '
            'has it ask, where the text went over it', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          final merge = app.shelf.commitMerge('a', 'theirs');
          final announced = Completer<void>();
          unawaited(OpenNoteRegistry.whileAnnouncing(() => announced.future));
          final answer = await app.askToQuit(
            tester,
            anyway: false,
            meanwhile: () => tester.pump(const Duration(seconds: 3)),
          );
          expect(answer, AppExitResponse.cancel);
          app.shelf.announceMerged(merge, 'theirs');
          announced.complete();
          await settle(tester);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(await app.askToQuit(tester), AppExitResponse.exit);
        });

        for (final (which, wrote, notes) in const [
          ('of a note the page has written nothing to', false, null),
          ('none of them of the note the page has written', true, {'b'}),
        ]) {
          testInShell('with others, committed and not announced yet, $which, '
              'holds no quit', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            if (wrote) {
              await editor.type(tester, ' typed');
              await outlastAutoSave(tester);
            }
            final announced = Completer<void>();
            unawaited(
              OpenNoteRegistry.whileAnnouncing(
                () => announced.future,
                notes: notes,
              ),
            );
            expect(await app.askToQuit(tester), AppExitResponse.exit);
            announced.complete();
            await settle(tester);
          });
        }

        for (final brings in const [true, false]) {
          testInShell('committed and still to be announced as the page goes, '
              'its text written: ${brings ? 'filed where that went over it' : 'nothing is, where the changes have none for the note'}', (
            tester,
          ) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            final merge = app.shelf.commitMerge('a', 'theirs');
            final announced = Completer<void>();
            unawaited(
              OpenNoteRegistry.whileAnnouncing(() => announced.future),
            );
            await app.openNote(tester, id: 'b');
            expect(editor.isMounted, isFalse);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
            expect(app.shelf.created, isEmpty);

            if (brings) app.shelf.announceMerged(merge, 'theirs');
            announced.complete();
            await settle(tester);
            expect(app.shelf.createdBodies, brings ? ['theirs'] : isEmpty);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
            expect(app.unsavedWork.hasUnwritten, isFalse);
          });
        }

        testInShell('committed only after the page has gone is filed where a '
            'write still out then went over it', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          final write = app.shelf.updateGate = Completer<void>();
          await outlastAutoSave(tester);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);

          final merge = app.shelf.commitMerge('a', 'theirs');
          final announced = Completer<void>();
          unawaited(
            OpenNoteRegistry.whileAnnouncing(() => announced.future),
          );
          app.shelf.updateGate = null;
          write.complete();
          await settle(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          expect(app.shelf.created, isEmpty);

          app.shelf.announceMerged(merge, 'theirs');
          announced.complete();
          await settle(tester);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          expect(app.unsavedWork.hasUnwritten, isFalse);
        });

        testInShell('committed only after the page has gone, of the title '
            'alone, is nothing to file though a write went over it', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          final write = app.shelf.updateGate = Completer<void>();
          await outlastAutoSave(tester);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);

          app.shelf.merge('a', 'alpha', title: 'Renamed elsewhere');
          app.shelf.updateGate = null;
          write.complete();
          await outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          expect(app.shelf.titleOf('a'), 'Renamed elsewhere');
          expect(app.shelf.created, isEmpty);
          expect(app.unsavedWork.hasUnwritten, isFalse);
        });

        testInShell('that a text of the page went over before it was announced '
            'is filed behind the page, whose last text is another', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          final tell = app.mergeUntold(tester, 'a', 'theirs');
          await app.hideWindow(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          app.windowComesBack(tester);
          app.shelf.failsCreates = true;
          await tell();
          await editor.type(tester, ' more');

          // Open again before the last text could be written under it.
          app.shelf.loadGate = Completer<void>();
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);
          await app.openNote(tester, id: 'a', loaded: false);
          app.shelf.failsCreates = false;
          app.shelf.loadGate!.complete();
          await outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          expect(
            app.shelf.createdBodies,
            unorderedEquals(['theirs', 'alpha typed more']),
          );
        });

        testInShell('that came with an earlier one still to be announced, and '
            'a write of the page between the two, leaves out no text', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
          final first = app.shelf.commitMerge('a', 'theirs');
          await outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          await editor.type(tester, ' on');
          expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
          final second = app.shelf.commitMerge('a', 'theirs again');

          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          app.shelf
            ..announceMerged(first, 'theirs')
            ..announceMerged(second, 'theirs again');
          await outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'theirs again');
          expect(
            app.shelf.createdBodies,
            unorderedEquals(['alpha typed on', 'theirs']),
          );
          expect(app.unsavedWork.hasUnwritten, isFalse);
        });

        testInShell('waiting behind another while an earlier text of the page '
            'lands over it is filed behind the page, whose last text is '
            'another', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          app.shelf.updateGate = Completer<void>();
          await app.hideWindow(tester);
          app.shelf.createGate = Completer<void>();
          app.shelf.merge('a', 'theirs');
          await settle(tester);
          app.shelf.merge('a', 'theirs again');
          app.shelf.updateGate!.complete();
          await settle(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          app.windowComesBack(tester);
          await editor.type(tester, ' more');

          // Open again before the last text could be written under it.
          app.shelf.loadGate = Completer<void>();
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);
          await app.openNote(tester, id: 'a', loaded: false);
          app.shelf.loadGate!.complete();
          app.shelf.createGate!.complete();
          await outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          expect(
            app.shelf.createdBodies,
            unorderedEquals(['theirs', 'theirs again', 'alpha typed more']),
          );
        });

        for (final (leaves, renamed) in const [
          (false, false),
          (true, false),
          (false, true),
          (true, true),
        ]) {
          final title = renamed ? 'with a title still to be written, ' : '';
          testInShell('waiting behind another while a write sent before it '
              'lands over it is filed, ${title}the page '
              '${leaves ? 'taken away' : 'still there'}', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            app.shelf.updateGate = Completer<void>();
            await app.hideWindow(tester);
            app.shelf.createGate = Completer<void>();
            app.shelf.merge('a', 'theirs');
            await settle(tester);
            app.shelf.merge('a', 'theirs again');
            app.shelf.updateGate!.complete();
            await settle(tester);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
            app.windowComesBack(tester);
            if (renamed) await editor.rename(tester, 'Groceries');
            if (leaves) PageSeat.of(editor.page)!.leave();
            await settle(tester);

            app.shelf.createGate!.complete();
            await outlastAutoSave(tester);
            expect(editor.isMounted, !leaves);
            expect(
              app.shelf.createdBodies,
              unorderedEquals(['theirs', 'theirs again']),
            );
            expect(app.shelf.bodyOf('a'), 'alpha typed');
          });
        }

        for (final renamed in const [false, true]) {
          testInShell('being read while the page is asked to go, writes, and '
              'stays after all, ${renamed ? 'renamed since, ' : ''}is filed '
              'and not shown', (tester) async {
            await pump(tester);
            // The page beneath cannot store its text, and refuses to go.
            final below = await app.openNote(tester, id: 'b');
            app.shelf.failsCreates = true;
            await below.type(tester, ' mine');
            app.shelf.mergeDelete('b');
            await settle(tester);
            final editor = await app.openNote(
              tester,
              id: 'a',
              from: detailPage(),
            );
            app.shelf.heldReads = Completer<void>();
            app.shelf.merge('a', 'theirs');
            await settle(tester);
            await editor.type(tester, ' typed');
            unawaited(app.shell.open(calendarPlace));
            await untilKeptOpen(tester);
            expect(editor.isMounted, isTrue);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
            if (renamed) await editor.rename(tester, 'Groceries');

            app.shelf.failsCreates = false;
            app.shelf.heldReads!.complete();
            await settle(tester);
            expect(editor.text, 'alpha typed');
            expect(app.shelf.createdBodies, contains('theirs'));
            await outlastAutoSave(tester);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
          });
        }

        /// The merge asks inside its transaction, and is announced after it.
        Future<Editor> claimed(WidgetTester tester) async {
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
          return editor;
        }

        testInShell('whose copy the page took on lets it go at once, and is '
            'filed however late it is heard of', (tester) async {
          await pump(tester);
          final editor = await claimed(tester);
          await app.pickNote(tester, id: 'b');
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          await outlastAutoSave(tester);
          expect(app.shelf.created, isEmpty);

          // The page's write waited for the merge's, and is over it.
          final merged = await app.shelf.getNoteMetadata('a');
          app.shelf.announceMerged(merged!, 'theirs');
          await settle(tester);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
        });

        testInShell('whose copy the page took on and that never comes, as '
            'after a merge rolled back, holds nothing: no page, no quit', (
          tester,
        ) async {
          await pump(tester);
          final editor = await claimed(tester);
          final answer = await app.askToQuit(
            tester,
            meanwhile: () async {
              await settle(tester);
              expect(app.shelf.writes, isEmpty, reason: 'the merge is out');
              OpenNoteRegistry.release('a');
            },
          );
          expect(answer, AppExitResponse.exit);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          await app.pickNote(tester, id: 'b');
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.created, isEmpty);
        });

        testInShell('whose merge has not ended when the flush is given up has '
            'the quit ask', (tester) async {
          await pump(tester);
          await claimed(tester);
          final answer = await app.askToQuit(
            tester,
            anyway: false,
            meanwhile: () => tester.pump(const Duration(seconds: 5)),
          );
          expect(answer, AppExitResponse.cancel);

          OpenNoteRegistry.release('a');
          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
        });

        testInShell('whose merge was rolled back leaves the page no claim on '
            'the next one, which is simply shown', (tester) async {
          await pump(tester);
          final editor = await claimed(tester);
          OpenNoteRegistry.release('a');
          await outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');

          app.shelf.merge('a', 'theirs');
          await outlastAutoSave(tester);
          expect(editor.text, 'theirs');
          expect(app.shelf.bodyOf('a'), 'theirs');
          expect(app.shelf.created, isEmpty);
        });

        testInShell('claimed for a note the page has left is none on the note '
            'that keeps its text', (tester) async {
          await pump(tester);
          final editor = await claimed(tester);
          app.shelf.buryUnannounced('a');
          await app.hideWindow(tester);
          app.windowComesBack(tester);
          expect(app.shelf.createdBodies, ['alpha typed']);

          app.shelf.merge('new-1', 'theirs');
          await outlastAutoSave(tester);
          expect(editor.text, 'theirs');
          expect(app.shelf.createdBodies, ['theirs']);
        });

        testInShell('whose merge was rolled back behind a page that is gone '
            'has the next one make no copy', (tester) async {
          await pump(tester);
          final editor = await claimed(tester);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');

          OpenNoteRegistry.release('a');
          app.shelf.merge('a', 'theirs');
          await settle(tester);
          expect(app.shelf.bodyOf('a'), 'theirs');
          expect(app.shelf.created, isEmpty);
        });

        testInShell('whose copy the page took on is filed once where the note '
            'is open again when it is heard of', (tester) async {
          await pump(tester);
          final left = await claimed(tester);
          await app.openNote(tester, id: 'b');
          expect(left.isMounted, isFalse);
          final editor = await app.openNote(tester, id: 'a');
          expect(editor.text, 'alpha typed');

          await editor.type(tester, ' again');
          expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
          app.shelf.merge('a', 'theirs');
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(app.shelf.bodyOf('a'), 'alpha typed again');
        });

        testInShell('over a text that was typed back to what the note held '
            'has that text kept behind the page', (tester) async {
          await pump(tester);
          final editor = await claimed(tester);
          await editor.replaceAll(tester, 'alpha');
          final merge = app.shelf.commitMerge('a', 'theirs');
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(app.shelf.writes, isEmpty);

          app.shelf.announceMerged(merge, 'theirs');
          await settle(tester);
          expect(app.shelf.createdBodies, ['alpha']);
          expect(app.shelf.bodyOf('a'), 'theirs');
          expect(find.text(l10n.noteTextKeptAsNew), findsOneWidget);
        });

        testInShell('over a text that was typed back to what the note held '
            'has a quit wait, and that text written', (tester) async {
          await pump(tester);
          final editor = await claimed(tester);
          await editor.replaceAll(tester, 'alpha');
          final merge = app.shelf.commitMerge('a', 'theirs');
          final answer = await app.askToQuit(
            tester,
            meanwhile: () async {
              await settle(tester);
              app.shelf.announceMerged(merge, 'theirs');
            },
          );
          expect(answer, AppExitResponse.exit);
          expect(app.shelf.bodyOf('a'), 'alpha');
          expect(app.shelf.createdBodies, ['theirs']);
        });

        /// The note's delete, claimed over a text that was typed back to what
        /// the note held: nothing of the page reads as unwritten. It is heard
        /// of with [reads] holding what the page asks the shelf.
        Future<Editor> claimedDelete(
          WidgetTester tester, {
          Completer<void>? reads,
        }) async {
          final editor = await claimed(tester);
          await editor.replaceAll(tester, 'alpha');
          app.shelf.loadGate = reads;
          app.shelf.mergeDelete('a');
          return editor;
        }

        testInShell('that deleted the note has the text the page took on kept '
            'behind it, gone before that was handled', (tester) async {
          await pump(tester);
          final editor = await claimedDelete(
            tester,
            reads: Completer<void>(),
          );
          await settle(tester);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);

          app.shelf.loadGate!.complete();
          await settle(tester);
          expect(app.shelf.createdBodies, ['alpha']);
          expect(find.text(l10n.syncNoteKeptAsNew), findsOneWidget);
        });

        testInShell('that deleted the note has the text kept behind the page '
            'where the page could not', (tester) async {
          await pump(tester);
          app.shelf.failsCreates = true;
          final editor = await claimedDelete(tester);
          await settle(tester);
          expect(find.text(l10n.syncNoteKeptAsNewFailed), findsOneWidget);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(app.unsavedWork.hasUnwritten, isTrue);

          app.shelf.failsCreates = false;
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['alpha']);
          expect(app.unsavedWork.hasUnwritten, isFalse);
        });

        testInShell('that deleted the note has the text kept once where the '
            'page goes as it keeps it, or after', (tester) async {
          await pump(tester);
          app.shelf.createGate = Completer<void>();
          var editor = await claimedDelete(tester);
          await settle(tester);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          app.shelf.createGate!.complete();
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['alpha']);

          app.shelf.put('a', 'alpha');
          app.shelf.merge('a', 'alpha');
          editor = await claimedDelete(tester);
          await settle(tester);
          expect(app.unsavedWork.hasUnwritten, isFalse);
          PageSeat.of(editor.page)!.leave();
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['alpha', 'alpha']);
        });

        testInShell('whose copy the page took on has a quit wait and the text '
            'kept, though the page is gone', (tester) async {
          await pump(tester);
          final editor = await claimed(tester);
          await editor.replaceAll(tester, 'alpha');
          final merge = app.shelf.commitMerge('a', 'theirs');
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          final answer = await app.askToQuit(
            tester,
            meanwhile: () async {
              await settle(tester);
              expect(app.shelf.created, isEmpty);
              app.shelf.announceMerged(merge, 'theirs');
            },
          );
          expect(answer, AppExitResponse.exit);
          expect(app.shelf.createdBodies, ['alpha']);
        });

        for (final twice in const [false, true]) {
          testInShell('announced ${twice ? 'twice' : 'once'} while a write is '
              'out that a page sent before it was taken away is filed as that '
              'lands over it', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            final write = app.shelf.updateGate = Completer<void>();
            await app.hideWindow(tester);
            app.windowComesBack(tester);
            PageSeat.of(editor.page)!.leave();
            await settle(tester);
            expect(editor.isMounted, isFalse);

            app.shelf.merge('a', 'theirs');
            if (twice) app.shelf.merge('a', 'theirs again');
            await settle(tester);
            app.shelf.updateGate = null;
            write.complete();
            await settle(tester);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
            expect(
              app.shelf.createdBodies,
              unorderedEquals(['theirs', if (twice) 'theirs again']),
            );
          });
        }

        testInShell('whose copy the page took on is filed, and the page\'s '
            'text too, where another is over both by the time the note is '
            'read', (tester) async {
          await pump(tester);
          final editor = await claimed(tester);
          final merge = app.shelf.commitMerge('a', 'theirs');
          await app.pickNote(tester, id: 'b');
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.bodyOf('a'), 'alpha typed');

          app.shelf.loadGate = Completer<void>();
          app.shelf.announceMerged(merge, 'theirs');
          await settle(tester);
          app.shelf.merge('a', 'theirs again');
          app.shelf.loadGate!.complete();
          await settle(tester);
          expect(app.shelf.bodyOf('a'), 'theirs again');
          expect(
            app.shelf.createdBodies,
            unorderedEquals(['theirs', 'alpha typed']),
          );
        });

        for (final claimed in const [true, false]) {
          final which = claimed ? 'whose copy the page took on' : 'come late';
          testInShell('$which is filed where an early write of a page taken '
              'away lands over it last', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            final early = app.shelf.updateGate = Completer<void>();
            await app.hideWindow(tester);
            app.windowComesBack(tester);
            app.shelf.merge('a', 'theirs');
            await settle(tester);
            expect(app.shelf.createdBodies, ['theirs']);
            await editor.type(tester, ' more');
            if (claimed) {
              expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
            }
            PageSeat.of(editor.page)!.leave();
            await settle(tester);

            final merge = app.shelf.commitMerge('a', 'theirs again');
            if (!claimed) app.shelf.announceMerged(merge, 'theirs again');
            await settle(tester);
            app.shelf.updateGate = null;
            early.complete();
            await settle(tester);
            if (claimed) app.shelf.announceMerged(merge, 'theirs again');
            await outlastAutoSave(tester);
            final kept = [app.shelf.bodyOf('a'), ...app.shelf.createdBodies];
            expect(
              kept,
              containsAll(['theirs', 'theirs again', 'alpha typed more']),
            );
          });
        }

        testInShell('still being taken over does not hold a page with nothing '
            'of its own to write', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.loadGate = Completer<void>();
          app.shelf.merge('a', 'theirs');
          await settle(tester);
          await app.pickNote(tester, id: 'b');
          await settleUntil(tester, () => !editor.isMounted);
          expect(find.text(l10n.noteKeptOpenUnsaved), findsNothing);

          app.shelf.loadGate!.complete();
          await settle(tester);
          expect(app.shelf.bodyOf('a'), 'theirs');
          expect(app.shelf.created, isEmpty);
        });

        testInShell('whose copy the page took on but has not heard of yet, '
            'is no copy where the note holds it', (tester) async {
          await pump(tester);
          final editor = await claimed(tester);
          final merge = app.shelf.commitMerge('a', 'theirs');
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);

          app.shelf.announceMerged(merge, 'theirs');
          await settle(tester);
          expect(app.shelf.bodyOf('a'), 'theirs');
          expect(app.shelf.createdBodies, ['alpha typed']);
        });
      });

      group('a note deleted on this device under a seated editor', () {
        /// The page finds the row a tombstone, and nobody told it why.
        Future<Editor> typedOverDeleted(WidgetTester tester) async {
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          app.shelf.buryUnannounced('a');
          return editor;
        }

        testInShell('is kept as a new note before a quit is answered', (
          tester,
        ) async {
          await pump(tester);
          await typedOverDeleted(tester);
          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.createdBodies, ['alpha typed']);
          expect(find.text(l10n.noteTextKeptAsNew), findsOneWidget);
          expect(find.text(l10n.syncNoteKeptAsNew), findsNothing);
        });

        testInShell('that cannot be kept has a quit ask, and Cancel keeps the '
            'text in its editor', (tester) async {
          await pump(tester);
          app.shelf.failsCreates = true;
          final editor = await typedOverDeleted(tester);
          expect(
            await app.askToQuit(tester, anyway: false),
            AppExitResponse.cancel,
          );
          expect(editor.text, 'alpha typed');
          expect(
            await app.askToQuit(tester, anyway: true),
            AppExitResponse.exit,
          );

          app.shelf.failsCreates = false;
          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.createdBodies, ['alpha typed']);
        });

        testInShell('and brought back by a sync takes the text again, and no '
            'second note is made of it', (tester) async {
          await pump(tester);
          final editor = await typedOverDeleted(tester);
          await tester.pump(const Duration(milliseconds: 5100));
          expect(app.shelf.writes, isEmpty, reason: 'its row refused it');

          app.shelf.merge('a', 'alpha');
          await settle(tester);
          await editor.type(tester, ' more');
          await app.pickNote(tester, id: 'b');
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.bodyOf('a'), 'alpha typed more');
          expect(app.shelf.created, isEmpty);
        });

        testInShell('is kept as a new note when the window hides, and only '
            'once though its delete is announced after', (tester) async {
          await pump(tester);
          final editor = await typedOverDeleted(tester);
          await app.hideWindow(tester);
          expect(app.shelf.createdBodies, ['alpha typed']);

          app.shelf.mergeDelete('a');
          await settle(tester);
          expect(editor.isMounted, isTrue);
          expect(find.text(l10n.syncNoteDeletedElsewhere), findsNothing);

          await editor.type(tester, ' more');
          app.shelf.mergeDelete('a');
          await tester.pump(const Duration(milliseconds: 5100));
          await settle(tester);
          expect(app.shelf.createdBodies, ['alpha typed more']);
        });

        testInShell('is not closed by its delete, announced while the text '
            'was being kept', (tester) async {
          await pump(tester);
          final editor = await typedOverDeleted(tester);
          app.shelf.createGate = Completer<void>();
          await app.hideWindow(tester);
          app.shelf.mergeDelete('a');
          await settle(tester);
          app.shelf.createGate!.complete();
          await settle(tester);

          expect(app.shelf.createdBodies, ['alpha typed']);
          expect(editor.isMounted, isTrue);
        });

        testInShell('is kept under a title given before it has loaded, by a pick '
            'of another note, where the load lands while that is being '
            'kept', (tester) async {
          await pump(tester);
          final load = app.shelf.heldReads = Completer<void>();
          final editor = await app.openNote(tester, id: 'a', loaded: false);
          await settle(tester);
          app.shelf.heldReads = null;
          await editor.rename(tester, 'Mine');
          app.shelf.buryUnannounced('a');
          final create = app.shelf.createGate = Completer<void>();
          await app.pickNote(tester, id: 'b');
          await settle(tester);
          expect(editor.isMounted, isTrue);
          load.complete();
          await settle(tester);
          app.shelf.createGate = null;
          create.complete();
          await settleUntil(tester, () => !editor.isMounted);
          await outlastAutoSave(tester);
          expect(app.shelf.live, {'b': 'beta', 'new-1': 'alpha'});
          expect(app.shelf.titleOf('new-1'), 'Mine');
        });

        testInShell('is kept behind the page where that is taken away', (
          tester,
        ) async {
          app.folders.nearest = 'above';
          await pump(tester);
          final editor = await typedOverDeleted(tester);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(app.shelf.createdBodies, ['alpha typed']);
          expect((await app.shelf.getNoteMetadata('new-1'))!.folderId, 'above');
        });
      });

      group('a heading link into a note whose page is there', () {
        const coolDown = 150;
        const warmUp = 300;
        String body({int shiftedBy = 0}) => [
          for (var line = 0; line < 400 + shiftedBy; line++)
            switch (line - shiftedBy) {
              coolDown => '## Cool-down',
              warmUp => '## Warm-up',
              _ => 'line $line',
            },
        ].join('\n');

        /// The page of the long note a, its caret in the first line.
        Future<Editor> openLong(WidgetTester tester) async {
          app.shelf.put('a', body(), title: 'Title of a');
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.moveCaret(tester, 2);
          expect(editor.scrolled, 0);
          return editor;
        }

        Future<Editor> cover(WidgetTester tester) =>
            app.openNote(tester, id: 'b', from: detailPage());

        testInShell('brings it back as it was left, scrolled to the heading, '
            'and a second one scrolls again', (tester) async {
          final editor = await openLong(tester);
          await editor.type(tester, ' typed');
          await editor.moveCaret(tester, 2);
          final text = editor.text;
          for (final (heading, line) in [
            ('Cool-down', coolDown),
            ('warm-up', warmUp),
            ('Cool-down', coolDown),
          ]) {
            final over = await cover(tester);
            over.tapWikiLink('Title of a#$heading');
            await settleUntil(tester, () => !over.isMounted);
            await settle(tester);
            expect(editor.linesShown, contains(line));
            expect(editor.scrolled, greaterThan(0));
            expect(editor.caret, 2);
            expect(editor.text, text);
            expect(editor.canUndo, isTrue);
          }
        });

        testInShell('scrolls it where it is on top already', (tester) async {
          final editor = await openLong(tester);
          unawaited(
            AppNavigator.toNoteEditor(
              tester.element(find.text('page list')),
              folderId: editorFolder,
              noteId: 'a',
              targetHeading: 'Warm-up',
            ),
          );
          await settle(tester);
          expect(editor.linesShown, contains(warmUp));
          expect(editor.caret, 2);
          final pages = app.shell.controller.stackOf(ShellColumn.detail);
          expect(pages, hasLength(1));
        });

        testInShell('leaves it as it was where it holds no such heading, or '
            'shows the preview', (tester) async {
          await tester.runAsync(() async {
            final settings = await SettingsService.getInstance();
            await settings.setPreviewModeEnabled(true);
          });
          addTearDown(() async {
            final settings = await SettingsService.getInstance();
            await settings.setPreviewModeEnabled(false);
          });
          final editor = await openLong(tester);
          var over = await cover(tester);
          over.tapWikiLink('Title of a#Nowhere');
          await settleUntil(tester, () => !over.isMounted);
          await settle(tester);
          expect(editor.scrolled, 0);
          expect(editor.caret, 2);

          editor.togglePreview();
          await settle(tester);
          over = await cover(tester);
          over.tapWikiLink('Title of a#Cool-down');
          await settleUntil(tester, () => !over.isMounted);
          await settle(tester);
          editor.togglePreview();
          await settle(tester);
          expect(editor.linesShown, isNot(contains(coolDown)));
          expect(editor.caret, 2);
        });

        testInShell('goes with the ask that the page over it refused, and with '
            'one a newer pick overtook', (tester) async {
          final editor = await openLong(tester);
          var over = await cover(tester);
          await over.type(tester, ' typed');
          app.shelf.failsUpdates = true;
          over.tapWikiLink('Title of a#Cool-down');
          await untilKeptOpen(tester);
          app.shelf.failsUpdates = false;
          unawaited(AppNavigator.goBack());
          await settleUntil(tester, () => !over.isMounted);
          await settle(tester);
          expect(editor.scrolled, 0);

          over = await cover(tester);
          await over.type(tester, ' more');
          app.shelf.updateGate = Completer<void>();
          over.tapWikiLink('Title of a#Cool-down');
          await settle(tester);
          await app.pickNote(tester, id: 'a');
          app.shelf.updateGate!.complete();
          await settleUntil(tester, () => !over.isMounted);
          await settle(tester);
          expect(editor.scrolled, 0);
        });

        testInShell('is looked up in the text the way back read again', (
          tester,
        ) async {
          final editor = await openLong(tester);
          final over = await cover(tester);
          app.shelf
            ..put('a', body(shiftedBy: 60), title: 'Title of a')
            ..loadGate = Completer<void>();
          over.tapWikiLink('Title of a#Cool-down');
          await settleUntil(tester, () => !over.isMounted);
          await settle(tester);
          expect(editor.scrolled, 0, reason: 'the note is still being read');

          app.shelf.loadGate!.complete();
          await settle(tester);
          expect(editor.text, body(shiftedBy: 60));
          expect(editor.linesShown, contains(coolDown + 60));
          expect(editor.caret, 2);
        });

        testInShell('does not jump later where the page was covered again '
            'meanwhile', (tester) async {
          final editor = await openLong(tester);
          final over = await cover(tester);
          app.shelf.heldReads = Completer<void>();
          over.tapWikiLink('Title of a#Cool-down');
          await settleUntil(tester, () => !over.isMounted);
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await settle(tester);
          app.shelf.heldReads!.complete();
          await settle(tester);
          app.shelf.heldReads = null;
          unawaited(AppNavigator.goBack());
          await settle(tester);
          expect(PageSeat.of(editor.page)!.isShown, isTrue);
          expect(editor.scrolled, 0);
        });

        testInShell('is scrolled to though the page is covered in the frame '
            'that does it, and not on the way back', (tester) async {
          final editor = await openLong(tester);
          unawaited(
            AppNavigator.toNoteEditor(
              tester.element(find.text('page list')),
              folderId: editorFolder,
              noteId: 'a',
              targetHeading: 'Warm-up',
            ),
          );
          await tester.idle();
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await tester.pump();
          expect(PageSeat.of(editor.page)!.isShown, isFalse);
          final scrolled = editor.scrolled;
          expect(scrolled, greaterThan(0));

          unawaited(AppNavigator.goBack());
          await settle(tester);
          expect(editor.scrolled, scrolled);
          expect(editor.linesShown, contains(warmUp));
        });

        testInShell('waits for its text where that has not loaded yet', (
          tester,
        ) async {
          app.shelf
            ..put('a', body(), title: 'Title of a')
            ..loadGate = Completer<void>();
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a', loaded: false);
          unawaited(
            AppNavigator.toNoteEditor(
              tester.element(find.text('page list')),
              folderId: editorFolder,
              noteId: 'a',
              targetHeading: 'Cool-down',
            ),
          );
          await settle(tester);
          app.shelf.loadGate!.complete();
          await settleUntil(tester, () => editor.isReady);
          await settle(tester);
          expect(editor.linesShown, contains(coolDown));
          expect(editor.caret, 0);
        });
      });

      group('what the list does to an open note:', () {
        List<ColumnEntry> detail() =>
            app.shell.controller.stackOf(ShellColumn.detail);
        const debounce = Duration(milliseconds: 5100);

        group('a rename', () {
          /// The note a, renamed and moved in the list, by the row from before
          /// both. Its text waits for the gate.
          Future<Editor> openByOldRow(WidgetTester tester) async {
            final row = await app.shelf.getNoteMetadata('a');
            app.shelf
              ..loadGate = Completer<void>()
              ..renameInList('a', 'Listed')
              ..moveInList('a', 'other');
            return app.openNote(tester, id: 'a', row: row, loaded: false);
          }

          testInShell('is in the bar at once and is no edit, and the text, its '
              'caret and its undo stay', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            await tester.pump(debounce);
            await settle(tester);
            await editor.moveCaret(tester, 2);
            app.shelf.writes.clear();

            app.shelf.renameInList('a', 'Listed');
            await tester.pump();
            expect(editor.title, 'Listed');
            expect(editor.saveStatus, SaveStatus.saved);
            expect(editor.text, 'alpha typed');
            expect(editor.caret, 2);
            expect(editor.canUndo, isTrue);
            await outlastAutoSave(tester);
            expect(app.shelf.writes, isEmpty);
          });

          testInShell('leaves unsaved text to be stored as ever, under the new '
              'title', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            app.shelf.renameInList('a', 'Listed');
            await tester.pump();
            expect(editor.saveStatus, isNot(SaveStatus.saved));
            await editor.type(tester, ' more');
            await tester.pump(debounce);
            await settle(tester);
            expect(app.shelf.writes, ['alpha typed more']);
            expect(app.shelf.titleWrites, isEmpty);
            expect(app.shelf.titleOf('a'), 'Listed');
          });

          testInShell('reaches a page under others, which the way back to it '
              'names', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await app.openNote(tester, id: 'b', from: detailPage());
            app.shelf.renameInList('a', 'Listed');
            await settle(tester);
            expect(detail().first.title.value, 'Listed');

            unawaited(AppNavigator.goBack());
            await settle(tester);
            expect(PageSeat.of(editor.page)!.isShown, isTrue);
            expect(editor.title, 'Listed');
            await outlastAutoSave(tester);
            expect(app.shelf.writes, isEmpty);
          });

          testInShell('holds while the way back reads the note, though what is '
              'read then is older', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await app.openNote(tester, id: 'b', from: detailPage());
            app.shelf.heldReads = Completer<void>();
            unawaited(AppNavigator.goBack());
            await settle(tester);
            app.shelf.renameInList('a', 'Listed');
            app.shelf.heldReads!.complete();
            await settle(tester);
            expect(editor.title, 'Listed');
            await outlastAutoSave(tester);
            expect(app.shelf.titleOf('a'), 'Listed');
            expect(app.shelf.writes, isEmpty);
          });

          testInShell('to nothing is a rename too', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            app.shelf.renameInList('a', '');
            await tester.pump();
            expect(editor.title, isNot('Title of a'));
            await editor.type(tester, ' typed');
            await outlastAutoSave(tester);
            expect(app.shelf.titleOf('a'), '');
            expect(app.shelf.titleWrites, isEmpty);
          });

          testInShell('before the text has loaded holds, though what is read '
              'then is older', (tester) async {
            await pump(tester);
            app.shelf.heldReads = Completer<void>();
            final editor = await app.openNote(tester, id: 'a', loaded: false);
            app.shelf.renameInList('a', 'Listed');
            await tester.pump();
            app.shelf.heldReads!.complete();
            await settleUntil(tester, () => editor.isReady);
            await settle(tester);
            expect(editor.title, 'Listed');
            await editor.type(tester, ' typed');
            await outlastAutoSave(tester);
            expect(app.shelf.titleOf('a'), 'Listed');
            expect(app.shelf.titleWrites, isEmpty);
          });

          testInShell('that the row it was opened by did not show yet is taken '
              'from what is read', (tester) async {
            await pump(tester);
            final editor = await openByOldRow(tester);
            app.shelf.loadGate!.complete();
            await settle(tester);
            expect(editor.title, 'Listed');
            expect(detail().single.destination?.folderId, 'other');
            await outlastAutoSave(tester);
            expect(app.shelf.writes, isEmpty);
          });

          testInShell('that the row it was opened by did not show yet leaves a '
              'title typed before the text, which the folder does not wait '
              'for', (tester) async {
            await pump(tester);
            final editor = await openByOldRow(tester);
            await editor.rename(tester, 'Mine');
            app.shelf.titlesLookedUpIn.clear();
            app.shelf.loadGate!.complete();
            await settle(tester);
            expect(editor.title, 'Mine');
            expect(detail().single.destination?.folderId, 'other');

            app.shelf.announceUnchanged('a', NoteChangeType.updated);
            await settle(tester);
            expect(editor.title, 'Mine');
            await outlastAutoSave(tester);
            expect(app.shelf.titlesLookedUpIn, ['other']);
            expect(app.shelf.titleOf('a'), 'Mine');
          });

          testInShell('that a merge brought is none of the list\'s: a title '
              'typed over it stays through a move', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.rename(tester, 'Mine');
            app.shelf.merge('a', 'alpha', title: 'Theirs');
            await settle(tester);
            app.shelf.moveInList('a', 'other');
            await settle(tester);
            expect(editor.title, 'Mine');
            await outlastAutoSave(tester);
            expect(app.shelf.titleOf('a'), 'Mine');
          });

          testInShell('takes the place of a title typed before it, and a '
              'title typed after it is written', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.rename(tester, 'Mine');
            app.shelf.renameInList('a', 'Listed');
            await tester.pump();
            expect(editor.title, 'Listed');
            expect(editor.saveStatus, SaveStatus.saved);
            await outlastAutoSave(tester);
            expect(app.shelf.titleWrites, isEmpty);

            await editor.rename(tester, 'Mine after all');
            await outlastAutoSave(tester);
            expect(app.shelf.titleWrites, ['Mine after all']);
            expect(editor.title, 'Mine after all');
          });

          testInShell('is what a taken title falls back to', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            app.shelf.renameInList('a', 'Listed');
            await editor.rename(tester, 'Taken');
            app.shelf.takenTitles.add('Taken');
            await editor.type(tester, ' typed');
            await outlastAutoSave(tester);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
            expect(app.shelf.titleOf('a'), 'Listed');
          });

          testInShell('stands over a title of the page that is being written', (
            tester,
          ) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            app.shelf.updateGate = Completer<void>();
            await editor.rename(tester, 'Mine');
            await tester.pump(debounce);
            app.shelf.renameInList('a', 'Listed');
            await tester.pump();
            expect(editor.title, 'Listed');
            app.shelf.updateGate!.complete();
            await outlastAutoSave(tester);

            expect(app.shelf.titleWrites, ['Mine', 'Listed']);
            expect(app.shelf.titleOf('a'), 'Listed');
            expect(editor.title, 'Listed');
          });

          testInShell('stands over one that is still being looked up', (
            tester,
          ) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.rename(tester, 'Mine');
            app.shelf.titleGate = Completer<void>();
            await editor.type(tester, ' typed');
            await tester.pump(debounce);
            app.shelf.renameInList('a', 'Listed');
            app.shelf.titleGate!.complete();
            await outlastAutoSave(tester);

            expect(app.shelf.titleWrites, isEmpty);
            expect(app.shelf.titleOf('a'), 'Listed');
            expect(app.shelf.bodyOf('a'), 'alpha typed');
          });

          testInShell('is not what the page makes of its own title as it is '
              'written, with a newer one typed meanwhile', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            app.shelf.updateGate = Completer<void>();
            await editor.rename(tester, 'Mine');
            await tester.pump(debounce);
            await editor.rename(tester, 'Mine too');
            app.shelf.updateGate!.complete();
            await settle(tester);
            expect(editor.title, 'Mine too');
            await outlastAutoSave(tester);
            expect(app.shelf.titleWrites, ['Mine', 'Mine too']);
          });
        });

        group('a move', () {
          /// The menu's first row names the folder [name], or none yet.
          Future<void> expectFolder(WidgetTester tester, String? name) async {
            await tester.tap(
              find.bySemanticsIdentifier(SemanticsIds.editorMore),
            );
            await tester.pumpAndSettle();
            expect(
              name == null ? find.textContaining('Name of') : find.text(name),
              name == null ? findsNothing : findsOneWidget,
            );
            await tester.tapAt(Offset.zero);
            await tester.pumpAndSettle();
          }

          testInShell('and its Undo are in the menu, in the title check and in '
              'the place the next launch finds', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            for (final folder in ['other', editorFolder]) {
              app.folders.known = FolderShelf.folder(folder);
              app.shelf.moveInList('a', folder);
              await settle(tester);
              expect(detail().single.destination?.folderId, folder);
              expect(
                app.shell.history.stack.last,
                NavDestination.note(noteId: 'a', folderId: folder),
              );
              await expectFolder(tester, app.folders.known!.name);
              expect(app.shelf.writes, isEmpty);
              expect(find.byType(OverlaySnackbarBody), findsNothing);

              await editor.rename(tester, 'Mine in $folder');
              app.shelf.titlesLookedUpIn.clear();
              await outlastAutoSave(tester);
              expect(app.shelf.titlesLookedUpIn, [folder]);
              app.shelf.writes.clear();
            }
          });

          for (final answered in const [
            ['other', 'third'],
            ['third', 'other'],
          ]) {
            testInShell('and the next one have the menu name the last folder '
                'alone, with ${answered.first} answered first', (tester) async {
              await pump(tester);
              await app.openNote(tester, id: 'a');
              final gates = app.folders.readGates;
              for (final folder in const ['other', 'third']) {
                gates[folder] = Completer<void>();
                app.folders.known = FolderShelf.folder(folder);
                app.shelf.moveInList('a', folder);
                await settle(tester);
              }
              for (final folder in answered) {
                gates[folder]!.complete();
                await settle(tester);
                await expectFolder(
                  tester,
                  gates['third']!.isCompleted ? 'Name of third' : null,
                );
              }
            });
          }

          testInShell('into a folder this account shares, and out of it, has '
              'the bar say so', (tester) async {
            OptimizedNoteEditorPage.shareService = () async => FakeShareService(
              availability: const ShareReady(
                ShareAudience(id: 'pair', displayName: 'Maria', members: []),
              ),
            );
            addTearDown(
              () => OptimizedNoteEditorPage.shareService =
                  ShareService.getInstance,
            );
            app.shelf.sharedFolders.add('other');
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            for (final (folder, isShared) in const [
              ('other', true),
              (editorFolder, false),
            ]) {
              app.shelf.moveInList('a', folder);
              await settle(tester);
              expect(editor.isMarkedShared, isShared);
            }
          });

          testInShell('has neither the title nor the sign of one that was '
              'deleted elsewhere before its text was here', (tester) async {
            OptimizedNoteEditorPage.shareService = () async => FakeShareService(
              availability: const ShareReady(
                ShareAudience(id: 'pair', displayName: 'Maria', members: []),
              ),
            );
            addTearDown(
              () => OptimizedNoteEditorPage.shareService =
                  ShareService.getInstance,
            );
            app.shelf
              ..sharedFolders.add('other')
              ..put('a', 'alpha', title: 'Title of a', folderId: 'other');
            app.folders.nearest = editorFolder;
            await pump(tester);
            final load = app.shelf.heldReads = Completer<void>();
            final editor = await app.openNote(tester, id: 'a', loaded: false);
            await settle(tester);
            expect(editor.isMarkedShared, isTrue);
            app.shelf.heldReads = null;
            await editor.rename(tester, 'Mine');
            app.shelf.mergeDelete('a');
            await settle(tester);
            load.complete();
            await settleUntil(tester, () => editor.isReady);
            // Before the text is stored, which is announced with the new row.
            expect(editor.title, 'Mine');
            expect(editor.isMarkedShared, isFalse);
            expect(detail().single.destination?.noteId, 'new-1');
            expect(detail().single.destination?.folderId, editorFolder);
            await outlastAutoSave(tester);
            expect(app.shelf.live, {'b': 'beta', 'new-1': 'alpha'});
            expect(app.shelf.titleOf('new-1'), 'Mine');
          });

          testInShell('has the text of a page under others kept where the note '
              'went', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await app.openNote(tester, id: 'b', from: detailPage());
            app.shelf.moveInList('a', 'other');
            await settle(tester);
            expect(detail().first.destination?.folderId, 'other');

            await editor.type(tester, ' typed');
            app.shelf.buryUnannounced('a');
            PageSeat.of(editor.page)!.leave();
            await settle(tester);
            expect(app.shelf.createdBodies, ['alpha typed']);
            final kept = await app.shelf.getNoteMetadata('new-1');
            expect(kept!.folderId, 'other');
          });

          testInShell('of its folder to another name shows in the menu, here '
              'and by a sync', (tester) async {
            await pump(tester);
            app.folders.known = FolderShelf.folder(editorFolder);
            final read = app.folders.readGates[editorFolder] =
                Completer<void>();
            await app.openNote(tester, id: 'a');
            app.folders.renameKnown('Here');
            read.complete();
            await settle(tester);
            await expectFolder(tester, 'Here');
            app.folders.renameKnown('Elsewhere', remote: true);
            await tester.pump();
            await expectFolder(tester, 'Elsewhere');
          });
        });

        group('a delete', () {
          /// Nothing written, nothing kept as a new note, now or later, and
          /// nobody told.
          Future<void> expectSilence(WidgetTester tester) async {
            await settle(tester);
            expect(find.byType(OverlaySnackbarBody), findsNothing);
            expect(find.byType(SnackBar), findsNothing);
            await outlastAutoSave(tester);
            expect(app.shelf.writes, isEmpty);
            expect(app.shelf.created, isEmpty);
          }

          testInShell('closes it at once and leaves the list the keys', (
            tester,
          ) async {
            final list = _NoteList();
            addTearDown(list.dispose);
            await pump(tester, list: list);
            final editor = await app.openNote(tester, id: 'a');
            list.scroll.jumpTo(120);
            await app.shelf.deleteNote('a');
            await tester.pump();
            expect(editor.isMounted, isFalse);
            expect(detail(), isEmpty);
            expect(list.scroll.offset, 120);
            expect(list.keys.hasPrimaryFocus, isTrue);
            await expectSilence(tester);
          });

          testInShell('takes what was typed a moment before with it', (
            tester,
          ) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            await app.shelf.deleteNote('a');
            await tester.pump();
            expect(editor.isMounted, isFalse);
            await expectSilence(tester);
          });

          testInShell('heard of while the text of a write it refused is being '
              'kept leaves nothing of it', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            app.shelf
              ..buryUnannounced('a')
              ..loadGate = Completer<void>();
            // Its last write, which finds the row gone before the page hears.
            await app.hideWindow(tester);
            await app.shelf.deleteNote('a');
            // No frame has taken the page away yet.
            expect(editor.isMounted, isTrue);
            app.shelf.loadGate!.complete();
            await settle(tester);
            app.windowComesBack(tester);
            await settle(tester);
            expect(editor.isMounted, isFalse);
            await expectSilence(tester);
          });

          testInShell('takes the write that is out with it', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            app.shelf.updateGate = Completer<void>();
            await editor.type(tester, ' typed');
            await tester.pump(debounce);
            await editor.type(tester, ' more');
            await app.shelf.deleteNote('a');
            await tester.pump();
            expect(editor.isMounted, isFalse);
            app.shelf.updateGate!.complete();
            await expectSilence(tester);
          });

          testInShell('before the text has loaded closes it', (tester) async {
            await pump(tester);
            app.shelf.loadGate = Completer<void>();
            final editor = await app.openNote(tester, id: 'a', loaded: false);
            await app.shelf.deleteNote('a');
            await tester.pump();
            expect(editor.isMounted, isFalse);
            app.shelf.loadGate!.complete();
            await expectSilence(tester);
          });

          testInShell('takes it from beneath others, which stay', (
            tester,
          ) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            final over = await app.openNote(
              tester,
              id: 'b',
              from: detailPage(),
            );
            await over.type(tester, ' typed');
            await tester.pump(debounce);
            await settle(tester);
            await editor.type(tester, ' more');
            await app.shelf.deleteNote('a');
            await tester.pump();
            expect(editor.isMounted, isFalse);
            expect(over.isMounted, isTrue);
            expect(over.text, 'beta typed');
            expect(detail().single.destination?.noteId, 'b');
            await outlastAutoSave(tester);
            expect(app.shelf.writes, ['alpha typed', 'beta typed']);
            expect(app.shelf.created, isEmpty);
          });

          testInShell('under its own panel takes it, and the panel is left to '
              'close', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            editor.openGenerator();
            final panel = find.byType(GeneratorSheet);
            await settleUntil(tester, () => panel.evaluate().isNotEmpty);
            await tester.pumpAndSettle();
            await app.shelf.deleteNote('a');
            await settle(tester);
            expect(editor.isMounted, isFalse);
            expect(panel, findsOneWidget);

            await tester.tap(
              find.bySemanticsIdentifier(SemanticsIds.generatorInsert),
            );
            await settleUntil(tester, () => panel.evaluate().isEmpty);
            expect(tester.takeException(), isNull);
            await expectSilence(tester);
          });

          testInShell('leaves another device\'s text the way the page\'s own '
              'Delete does', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            app.shelf.failsCreates = true;
            app.shelf.merge('a', 'theirs');
            await settle(tester);
            app.shelf.failsCreates = false;
            await app.shelf.deleteNote('a');
            await tester.pump();
            expect(editor.isMounted, isFalse);
            await outlastAutoSave(tester);
            expect(app.shelf.createdBodies, ['theirs']);
          });
        });

        // A page that takes itself away is no pick, and calls none off (D28 of
        // `docs/macos-seam.md`).
        group('with a pick that waits', () {
          /// The menu's Delete, by single frames: the bar's sign turns while
          /// the write is out.
          Future<void> deleteFromMenu(WidgetTester tester) async {
            Future<void> tap(Finder button) async {
              await settleUntil(tester, () => button.evaluate().isNotEmpty);
              await tester.pump(const Duration(milliseconds: 500));
              await tester.tap(button);
              await tester.pump();
            }

            await tap(find.bySemanticsIdentifier(SemanticsIds.editorMore));
            await tap(find.text(l10n.deleteNote));
            await tap(find.text(l10n.delete));
          }

          final deletes = <String, Future<void> Function(WidgetTester)>{
            "the page's own Delete": deleteFromMenu,
            'a delete in the list': (_) => app.shelf.deleteNote('a'),
          };

          for (final MapEntry(key: name, value: delete) in deletes.entries) {
            testInShell('for the write of the page, $name closes that, and the '
                'pick opens its note', (tester) async {
              await pump(tester);
              final editor = await app.openNote(tester, id: 'a');
              await editor.type(tester, ' typed');
              app.shelf.updateGate = Completer<void>();
              await app.pickNote(tester, id: 'b');
              await settle(tester);
              expect(detail().single.destination?.noteId, 'a');

              await delete(tester);
              await settleUntil(tester, () => !editor.isMounted);
              await settle(tester);
              expect(detail().single.destination?.noteId, 'b');
              expect(find.text(l10n.noteKeptOpenUnsaved), findsNothing);

              app.shelf.updateGate!.complete();
              await outlastAutoSave(tester);
              expect(detail().single.destination?.noteId, 'b');
              expect(app.shelf.writes, isEmpty);
              expect(app.shelf.created, isEmpty);
            });
          }

          testInShell('for the write of the page, a delete in the list that '
              'has it refused before a frame keeps nothing', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            app.shelf.updateGate = Completer<void>();
            await app.pickNote(tester, id: 'b');
            await settle(tester);

            await app.shelf.deleteNote('a');
            app.shelf.updateGate!.complete();
            // All of the page's own work and no frame, by which it would go.
            for (var i = 0; i < 12; i++) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 5)),
              );
            }
            expect(editor.isMounted, isTrue);
            await outlastAutoSave(tester);
            expect(editor.isMounted, isFalse);
            expect(detail().single.destination?.noteId, 'b');
            expect(app.shelf.created, isEmpty);
            expect(find.byType(OverlaySnackbarBody), findsNothing);
          });

          testInShell('for the write of the page, a delete from another device '
              'keeps its text and lets the pick go on', (tester) async {
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            app.shelf.updateGate = Completer<void>();
            await app.pickNote(tester, id: 'b');
            await settle(tester);
            app.shelf.mergeDelete('a');
            await settle(tester);
            app.shelf.updateGate!.complete();
            await settleUntil(tester, () => !editor.isMounted);
            await settle(tester);

            expect(detail().single.destination?.noteId, 'b');
            expect(find.text(l10n.noteKeptOpenUnsaved), findsNothing);
            await outlastAutoSave(tester);
            expect(app.shelf.createdBodies, ['alpha typed']);
          });

          /// The note a with b over it, whose write is out, and a pick of [id]
          /// that waits for that.
          Future<(Editor, Editor)> pickOverTwo(
            WidgetTester tester, {
            required String id,
          }) async {
            app.shelf.put('c', 'gamma', title: 'Title of c');
            await pump(tester);
            final editor = await app.openNote(tester, id: 'a');
            final over = await app.openNote(
              tester,
              id: 'b',
              from: detailPage(),
            );
            await over.type(tester, ' typed');
            app.shelf.updateGate = Completer<void>();
            await app.pickNote(tester, id: id);
            await settle(tester);
            expect(detail(), hasLength(2));
            return (editor, over);
          }

          testInShell('for the page over it, a delete in the list closes it, '
              'and the pick is that one\'s to let go or to refuse', (
            tester,
          ) async {
            final (editor, over) = await pickOverTwo(tester, id: 'c');
            app.shelf.failsUpdates = true;
            await app.shelf.deleteNote('a');
            await tester.pump();
            expect(editor.isMounted, isFalse);
            expect(detail().single.destination?.noteId, 'b');
            app.shelf.updateGate!.complete();
            await untilKeptOpen(tester);
            await settle(tester);
            expect(detail().single.destination?.noteId, 'b');
            expect(over.text, 'beta typed');

            app.shelf.failsUpdates = false;
            await app.pickNote(tester, id: 'c');
            await settleUntil(tester, () => !over.isMounted);
            expect(detail().single.destination?.noteId, 'c');
            expect(app.shelf.writes, ['beta typed']);
          });

          testInShell('for the page over it, a delete in the list closes it, '
              'and the note that was picked comes', (tester) async {
            final (editor, over) = await pickOverTwo(tester, id: 'c');
            await app.shelf.deleteNote('a');
            await tester.pump();
            expect(editor.isMounted, isFalse);
            expect(over.isMounted, isTrue);
            app.shelf.updateGate!.complete();
            await settleUntil(tester, () => !over.isMounted);
            await settle(tester);
            expect(detail().single.destination?.noteId, 'c');
            expect(app.shelf.writes, ['beta typed']);
            expect(find.text(l10n.noteKeptOpenUnsaved), findsNothing);
          });

          testInShell('for the page over it, the page that was picked goes, '
              'and that one stays', (tester) async {
            final (editor, over) = await pickOverTwo(tester, id: 'a');
            await app.shelf.deleteNote('a');
            await tester.pump();
            expect(editor.isMounted, isFalse);
            app.shelf.updateGate!.complete();
            await outlastAutoSave(tester);
            expect(detail().single.destination?.noteId, 'b');
            expect(over.isMounted, isTrue);
            expect(app.shelf.writes, ['beta typed']);
          });

          testInShell('for the page over it, a delete from another device is '
              'said once that one has refused and gone', (tester) async {
            final (editor, over) = await pickOverTwo(tester, id: 'c');
            app.shelf
              ..mergeDelete('a')
              ..failsUpdates = true
              ..updateGate!.complete();
            await untilKeptOpen(tester);
            expect(detail(), hasLength(2));

            app.shelf.failsUpdates = false;
            unawaited(AppNavigator.goBack());
            await settleUntil(tester, () => !editor.isMounted);
            await settle(tester);
            expect(over.isMounted, isFalse);
            expect(detail(), isEmpty);
            expect(find.text(l10n.syncNoteDeletedElsewhere), findsOneWidget);
            expect(app.shelf.bodyOf('b'), 'beta typed');
          });
        });

        testInShell('nothing for a label, another order, another note or its '
            'own save', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          await tester.pump(debounce);
          await settle(tester);
          app.shelf
            ..writes.clear()
            ..failsReads = true;
          app.folders.known = FolderShelf.folder(editorFolder);

          for (final change in [
            () => app.shelf.announceUnchanged('a', NoteChangeType.labelled),
            () => app.shelf.announceUnchanged('a', NoteChangeType.updated),
            () => app.shelf.announceUnchanged('a', NoteChangeType.created),
            () => app.shelf.announceUnchanged('a', NoteChangeType.moved),
            () => app.shelf.renameInList('b', 'Listed'),
            () => app.shelf.moveInList('b', 'other'),
          ]) {
            change();
            expect(editor.page.dirty, isFalse);
          }
          expect(editor.saveStatus, SaveStatus.saved);
          await outlastAutoSave(tester);
          expect(app.shelf.writes, isEmpty);
          expect(editor.title, 'Title of a');
        });

        testInShell('nothing over the window, where a page shows the note as '
            'it opened it', (tester) async {
          await pump(tester, seated: false);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf
            ..renameInList('a', 'Listed')
            ..moveInList('a', 'other');
          await settle(tester);
          expect(editor.title, 'Title of a');
          await app.shelf.deleteNote('a');
          await settle(tester);
          expect(editor.isMounted, isTrue);
        });
      });

      group('a delete from another device', () {
        testInShell('on a seated editor: the page says so and goes', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.mergeDelete('a');
          await settle(tester);

          expect(find.text(l10n.syncNoteDeletedElsewhere), findsOneWidget);
          expect(editor.isMounted, isFalse);
          expect(app.shell.controller.stackOf(ShellColumn.detail), isEmpty);
          expect(find.text('page list'), findsOneWidget);
          expect(app.shelf.writes, isEmpty);
          expect(app.shelf.created, isEmpty);
        });

        testInShell('on a seated editor covered in its column waits until that '
            'is shown again: it says so then, and goes', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await settle(tester);
          app.shelf.mergeDelete('a');
          await settle(tester);
          expect(find.text(l10n.syncNoteDeletedElsewhere), findsNothing);
          expect(editor.isMounted, isTrue);

          expect(await AppNavigator.goBack(), isTrue);
          await settle(tester);
          expect(find.text(l10n.syncNoteDeletedElsewhere), findsOneWidget);
          expect(editor.isMounted, isFalse);
          expect(app.shell.controller.stackOf(ShellColumn.detail), isEmpty);
          expect(app.shelf.created, isEmpty);
        });

        testInShell('on a seated editor under a dialog waits until that is '
            'closed', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await openDialog(tester);
          app.shelf.mergeDelete('a');
          await settle(tester);
          expect(editor.isMounted, isTrue);

          app.shell.navigator.pop();
          await tester.pumpAndSettle();
          await settle(tester);
          expect(find.text(l10n.syncNoteDeletedElsewhere), findsOneWidget);
          expect(editor.isMounted, isFalse);
        });

        testInShell('whose text cannot be kept under a page of the column is '
            'told of once the editor is shown again', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.failsCreates = true;
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await settle(tester);
          await editor.type(tester, ' typed');
          app.shelf.mergeDelete('a');
          await settle(tester);
          final failed = find.text(l10n.syncNoteKeptAsNewFailed);
          expect(failed, findsNothing);

          expect(await AppNavigator.goBack(), isTrue);
          await settle(tester);
          expect(failed, findsOneWidget);
          expect(editor.text, 'alpha typed');

          app.shelf.failsCreates = false;
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['alpha typed']);
        });

        testInShell('whose text is kept under a page of the column is not told '
            'of, then or later, and its page is the new note\'s', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await settle(tester);
          await editor.type(tester, ' typed');
          app.shelf.mergeDelete('a');
          await settle(tester);
          expect(app.shelf.createdBodies, ['alpha typed']);
          final kept = find.text(l10n.syncNoteKeptAsNew);
          expect(kept, findsNothing);

          expect(await AppNavigator.goBack(), isTrue);
          await settle(tester);
          expect(kept, findsNothing);
          expect(editor.isMounted, isTrue);
          final page = app.shell.controller.stackOf(ShellColumn.detail).single;
          expect(page.destination?.noteId, 'new-1');
        });

        testInShell('on a seated editor one level deeper: it goes, and the '
            'page beneath is shown', (tester) async {
          await pump(tester);
          final below = await app.openNote(tester, id: 'b');
          final editor = await app.openNote(
            tester,
            id: 'a',
            from: detailPage(),
          );
          app.shelf.mergeDelete('a');
          await settle(tester);
          expect(editor.isMounted, isFalse);
          expect(PageSeat.of(below.page)!.isShown, isTrue);
        });

        testInShell('on a seated editor one level deeper with unsaved text '
            'leaves its way back working', (tester) async {
          await pump(tester);
          await app.openNote(tester, id: 'b');
          final editor = await app.openNote(
            tester,
            id: 'a',
            from: detailPage(),
          );
          await editor.type(tester, ' typed');
          app.shelf.mergeDelete('a');
          await settle(tester);
          expect(editor.isMounted, isTrue);
          await editor.type(tester, ' more');

          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.shellDetailBack),
          );
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.createdBodies, ['alpha typed more']);
        });

        testInShell('whose text cannot be kept yet holds a seated editor, and '
            'has a quit ask, until it can', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.failsCreates = true;
          await editor.type(tester, ' typed');
          app.shelf.mergeDelete('a');
          await settle(tester);

          await app.pickNote(tester, id: 'b');
          await settle(tester);
          expect(editor.isMounted, isTrue);
          expect(
            await app.askToQuit(tester, anyway: false),
            AppExitResponse.cancel,
          );
          expect(app.shelf.created, isEmpty);

          app.shelf.failsCreates = false;
          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.createdBodies, ['alpha typed']);
        });

        testInShell('that comes while the note cannot be read has a quit ask, '
            'and the text of its seated editor kept once it can', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          app.shelf.failsReads = true;
          app.shelf.mergeDelete('a');
          await settle(tester);
          expect(find.text(l10n.syncNoteKeptAsNewFailed), findsOneWidget);
          expect(
            await app.askToQuit(tester, anyway: false),
            AppExitResponse.cancel,
          );
          expect(app.shelf.created, isEmpty);

          app.shelf.failsReads = false;
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['alpha typed']);
          expect(editor.isMounted, isTrue);
          await editor.type(tester, ' more');
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['alpha typed more']);
        });

        testInShell('whose text cannot be kept yet, on a seated editor taken '
            'away without being asked, has it kept behind the page', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.failsCreates = true;
          await editor.type(tester, ' typed');
          app.shelf.mergeDelete('a');
          await settle(tester);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);
          expect(app.shelf.created, isEmpty);

          app.shelf.failsCreates = false;
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['alpha typed']);
        });

        testInShell('whose text is being kept when its seated editor is taken '
            'away makes one note of it, and says so', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.createGate = Completer<void>();
          await editor.type(tester, ' typed');
          app.shelf.mergeDelete('a');
          await settle(tester);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(find.text(l10n.syncNoteKeptAsNew), findsNothing);

          app.shelf.createGate!.complete();
          await settle(tester);
          expect(app.shelf.createdBodies, ['alpha typed']);
          expect(find.text(l10n.syncNoteKeptAsNew), findsOneWidget);
        });

        testInShell('on a seated editor with unsaved text keeps it as a new '
            'note', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          app.shelf.mergeDelete('a');
          await settle(tester);

          expect(editor.isMounted, isTrue);
          expect(app.shelf.createdBodies, ['alpha typed']);
          expect(find.text(l10n.syncNoteKeptAsNew), findsOneWidget);
        });

        testInShell('on an editor over the window closes it', (tester) async {
          await pump(tester, seated: false);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.mergeDelete('a');
          await settle(tester);
          await tester.pump(const Duration(milliseconds: 500));

          expect(editor.isMounted, isFalse);
          expect(find.text(l10n.syncNoteDeletedElsewhere), findsOneWidget);
        });
      });

      group('two seated editors:', () {
        testInShell("the second one's create does not reach the first, whose "
            'own is still out', (tester) async {
          await pump(tester);
          final gate = app.shelf.createGate = Completer<void>();
          final first = await app.openNote(tester, id: null);
          await first.type(tester, 'first');
          app.shelf.createGate = null;

          final second = await app.openNote(
            tester,
            id: null,
            from: detailPage(),
          );
          await second.type(tester, 'second');
          await settle(tester);
          expect(app.shelf.createdBodies, ['second']);

          gate.complete();
          await settle(tester);
          await first.type(tester, ' more');
          await tester.pump(const Duration(milliseconds: 5100));
          expect(app.shelf.createdBodies, ['second', 'first more']);
        });

        String? contextNote() =>
            (app.counters.state as CounterLoaded).loadedNoteId;

        testInShell('the counters follow the one that is shown, and none once '
            'none is', (tester) async {
          await pump(tester);
          // Has b's values in memory: they are named at once then, ahead of
          // the page that goes.
          await app.openNote(tester, id: 'b');
          await app.openNote(tester, id: 'a');
          expect(contextNote(), 'a');
          await app.openNote(tester, id: 'b');
          expect(contextNote(), 'b', reason: 'a went after b had come');

          final over = await app.openNote(tester, id: 'a', from: detailPage());
          expect(contextNote(), 'a');
          expect(await AppNavigator.goBack(), isTrue);
          await settle(tester);
          expect(over.isMounted, isFalse);
          expect(contextNote(), 'b');

          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await settle(tester);
          expect(contextNote(), isNull);
          expect(await AppNavigator.goBack(), isTrue);
          await settle(tester);
          expect(contextNote(), 'b');

          unawaited(app.shell.open(calendarPlace));
          await settle(tester);
          expect(contextNote(), isNull);
        });

        testInShell('the counters follow it over the window as well, and past '
            'a delete to the one beneath', (tester) async {
          await pump(tester);
          await app.openNote(tester, id: 'b');
          unawaited(
            app.shell.open(overWindowPlace, page: const StubPage('over it all')),
          );
          await tester.pumpAndSettle();
          expect(contextNote(), isNull);

          final overAll = find.text('page over it all');
          await app.openNote(tester, id: 'a', from: overAll);
          expect(contextNote(), 'a');
          await app.openNote(tester, id: 'b', from: detailPage());
          expect(contextNote(), 'b');
          for (final next in ['a', null, 'b']) {
            unawaited(app.shell.navigator.maybePop());
            await settle(tester);
            await tester.pumpAndSettle();
            await settle(tester);
            expect(contextNote(), next);
          }

          await app.openNote(tester, id: 'a', from: detailPage());
          for (final (gone, next) in [('a', 'b'), ('b', null)]) {
            app.shelf.mergeDelete(gone);
            await settle(tester);
            expect(contextNote(), next);
          }
        });

        testInShell('a text that one over the window stored is shown in '
            'silence by the one beneath, which had not loaded its own yet', (
          tester,
        ) async {
          await pump(tester);
          final load = app.shelf.heldReads = Completer<void>();
          final beneath = await app.openNote(tester, id: 'a', loaded: false);
          app.shelf.heldReads = null;
          unawaited(
            app.shell.open(overWindowPlace, page: const StubPage('over it all')),
          );
          await tester.pumpAndSettle();
          final over = await app.openNote(
            tester,
            id: 'a',
            from: find.text('page over it all'),
          );
          await over.type(tester, ' over');
          for (var pages = 0; pages < 2; pages++) {
            unawaited(app.shell.navigator.maybePop());
            await settle(tester);
            await tester.pump(const Duration(milliseconds: 500));
            await settle(tester);
          }
          expect(over.isMounted, isFalse);
          expect(app.shelf.bodyOf('a'), 'alpha over');
          expect(beneath.isReady, isFalse);

          load.complete();
          await settle(tester);
          expect(beneath.text, 'alpha over');
          expect(app.shelf.created, isEmpty);
          expect(find.text(l10n.syncNoteUpdatedElsewhere), findsNothing);
        });

        testInShell('the keys and the counters stay with the one that is shown '
            'as the note under it is created', (tester) async {
          await pump(tester);
          final gate = app.shelf.createGate = Completer<void>();
          final first = await app.openNote(tester, id: null);
          await first.type(tester, 'first');
          final shown = await app.openNote(
            tester,
            id: 'b',
            from: detailPage(),
          );
          shown.focusNode.requestFocus();
          await shown.moveCaret(tester, 2);
          gate.complete();
          await settle(tester);
          expect(app.shelf.createdBodies, ['first']);
          expect(contextNote(), 'b');
          expect(shown.focusNode.hasPrimaryFocus, isTrue);
          expect(shown.caret, 2);
          expect(PageSeat.of(shown.page)!.isShown, isTrue);

          expect(await AppNavigator.goBack(), isTrue);
          await settle(tester);
          expect(contextNote(), 'new-1');
        });

        testInShell('the markdown bar is the shown one\'s', (tester) async {
          await pump(tester);
          MarkdownBarLoaded bar() => app.bars.state as MarkdownBarLoaded;
          String shown() => bar().activeProfileId;
          Future<void> ask(MarkdownBarEvent event) async {
            app.bars.add(event);
            await settle(tester);
          }

          await ask(const LoadMarkdownBar());
          await ask(const AddBarProfile(name: 'For b'));
          final barOfB = bar().profiles.last.id;
          await ask(SetNoteBarAssignment(noteId: 'b', profileId: barOfB));

          await app.openNote(tester, id: 'a');
          final barOfA = shown();
          expect(barOfA, isNot(barOfB));
          await app.openNote(tester, id: 'b');
          expect(shown(), barOfB, reason: 'a went after b had come');

          await app.openNote(tester, id: 'a', from: detailPage());
          expect(shown(), barOfA);
          expect(await AppNavigator.goBack(), isTrue);
          await settle(tester);
          expect(shown(), barOfB);

          await ask(const SetNoteBarAssignment(noteId: 'b', profileId: null));
          await ask(DeleteBarProfile(profileId: barOfB));
        });
      });

      group('what a seated editor brings along:', () {
        testInShell('no drawer, and no Settings in its menu: the sidebar and '
            'the menu bar have them', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          expect(editor.scaffold.hasDrawer, isFalse);
          expect(find.byIcon(Icons.menu_rounded), findsNothing);

          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.editorMore));
          await tester.pumpAndSettle();
          expect(find.text(l10n.deleteNote), findsOneWidget);
          final menu = ModalRoute.of(
            tester.element(find.text(l10n.deleteNote)),
          )!;
          expect(
            find
                .text(l10n.settings)
                .evaluate()
                .where((row) => ModalRoute.of(row) == menu),
            isEmpty,
          );
        });

        testInShell('its reading position, kept when it is replaced and by the '
            'way back', (tester) async {
          Future<int?> storedColumn() => tester.runAsync(() async {
            final positions = await NotePositionService.getInstance();
            return (await positions.getPosition('a')).editorColumnOffset;
          });
          await pump(tester);
          final replaced = await app.openNote(tester, id: 'a');
          await replaced.moveCaret(tester, 3);
          await app.openNote(tester, id: 'b');
          expect(await storedColumn(), 3);

          final left = await app.openNote(tester, id: 'a', from: detailPage());
          await left.moveCaret(tester, 2);
          unawaited(AppNavigator.goBack());
          await settleUntil(tester, () => !left.isMounted);
          await settle(tester);
          expect(await storedColumn(), 2);
        });

        testInShell("the menu's Delete, which deletes the note and empties "
            'the detail', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.editorMore));
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.deleteNote));
          final confirm = find.text(l10n.delete);
          await settleUntil(tester, () => confirm.evaluate().isNotEmpty);
          await tester.pumpAndSettle();
          await tester.tap(confirm);
          await settleUntil(tester, () => !editor.isMounted);

          expect(app.shelf.isDeleted('a'), isTrue);
          expect(app.shell.controller.stackOf(ShellColumn.detail), isEmpty);
          await outlastAutoSave(tester);
          expect(app.shelf.writes, isEmpty);
        });

        testInShell('the Generator, whose series lands in the note as its '
            'panel goes, with the keys', (tester) async {
          await tester.runAsync(() async {
            final settings = await SettingsService.getInstance();
            await settings.setGeneratorConfig(
              const GeneratorConfig(
                beforeText: 'set {n}',
                middle: GeneratorMiddle.none,
                count: 2,
              ),
            );
          });
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.moveCaret(tester, editor.text.length);
          editor.openGenerator();
          final panel = find.byType(GeneratorSheet);
          await settleUntil(tester, () => panel.evaluate().isNotEmpty);
          await tester.pumpAndSettle();
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.generatorInsert),
          );
          await settleUntil(tester, () => panel.evaluate().isEmpty);
          await settle(tester);

          expect(editor.text, 'alpha\nset 1\nset 2');
          expect(editor.focusNode.hasFocus, isTrue);
        });

        testInShell('an existing note leaves the keys with the list', (
          tester,
        ) async {
          final list = FocusNode(debugLabel: 'list');
          addTearDown(list.dispose);
          await pump(tester, list: _FocusedList(list));
          expect(list.hasPrimaryFocus, isTrue);

          final editor = await app.openNote(tester, id: 'a');
          expect(editor.focusNode.hasFocus, isFalse);
          expect(list.hasPrimaryFocus, isTrue);
        });

        testInShell('a new note takes the keys from the list', (tester) async {
          final list = FocusNode(debugLabel: 'list');
          addTearDown(list.dispose);
          await pump(tester, list: _FocusedList(list));

          final editor = await app.openNote(tester, id: null);
          expect(editor.focusNode.hasFocus, isTrue);
          expect(list.hasFocus, isFalse);
        });

        testInShell('an exit scope on the home route, which leaves the note '
            'beside the list alone when a back is asked of the window', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          unawaited(app.shell.navigator.maybePop());
          await settle(tester);

          expect(editor.isMounted, isTrue);
          await tester.pump(const Duration(seconds: 5));
          expect(app.shelf.writes, ['alpha typed']);
        });
      });
    });
  }
}

/// A list of notes, long enough to scroll, with the keys as one that has just
/// been clicked in. Its rows open the notes 'a' and 'b' by the call a note's
/// row makes.
class _NoteList extends StatelessWidget {
  _NoteList();

  final FocusNode keys = FocusNode(debugLabel: 'list');
  final ScrollController scroll = ScrollController();

  void dispose() {
    keys.dispose();
    scroll.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: keys,
    autofocus: true,
    child: Scaffold(
      body: ListView(
        controller: scroll,
        children: [
          const SizedBox(height: 80, child: Text('page list')),
          const SizedBox(height: 80),
          for (final id in ['a', 'b'])
            GestureDetector(
              onTap: () => unawaited(
                AppNavigator.toNoteEditorInstant(
                  context,
                  folderId: editorFolder,
                  noteId: id,
                ),
              ),
              child: SizedBox(height: 40, child: Text('row $id')),
            ),
          const SizedBox(height: 1000),
        ],
      ),
    ),
  );
}

/// The folder picker's search, which no case here uses.
class _NoFolderNames extends Fake implements FolderNameIndex {}

/// The list column's page, with the keys, as a list that has just been
/// clicked in.
class _FocusedList extends StatelessWidget {
  const _FocusedList(this.node);

  final FocusNode node;

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: node, autofocus: true, child: const StubPage('list'));
}
