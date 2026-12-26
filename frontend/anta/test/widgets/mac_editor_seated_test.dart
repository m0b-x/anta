import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/auto_save_service.dart';
import 'package:anta/services/late_note_writer.dart';
import 'package:anta/services/note_position_service.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/sync/open_note_registry.dart';
import 'package:anta/widgets/app_drawer.dart';

import 'support/seated_editor_harness.dart';
import 'support/shell_harness.dart';

/// The real note editor in the detail column of the Mac's shell: what it does
/// there, and above all what reaches storage when it goes straight after
/// typing, which is everything on every way out.
///
/// A case whose name says "today" pins what is still to change, so that the
/// change has to turn the case round; `docs/macos-seam.md` has the seat's
/// contract the page is held to.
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
  const unmount = SeatedEditorHarness.unmount;

  Finder detailPage() => find.byType(OptimizedNoteEditorPage).first;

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
        testWidgets('mounts beside a list with an existing note', (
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
          await unmount(tester);
        });

        testWidgets('mounts beside a list with a new note', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: null);

          expect(editor.text, isEmpty);
          expect(PageSeat.of(editor.page), isA<ColumnSeat>());
          expect(app.shelf.created, isEmpty);
          expect(tester.takeException(), isNull);
          await unmount(tester);
        });

        testWidgets('writes what was typed once the debounce has run out, and '
            'not before', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');

          await tester.pump(const Duration(milliseconds: 4900));
          expect(app.shelf.writes, isEmpty);
          await tester.pump(const Duration(milliseconds: 200));
          expect(app.shelf.writes, ['alpha typed']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          await unmount(tester);
        });

        testWidgets('creates a new note at the first letter, and writes the '
            'rest under its id after the debounce', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: null);
          await editor.type(tester, 'one');
          expect(app.shelf.createdBodies, ['one']);

          await editor.type(tester, ' two');
          expect(app.shelf.createdBodies, ['one']);
          await tester.pump(const Duration(milliseconds: 5100));
          expect(app.shelf.createdBodies, ['one two']);
          await unmount(tester);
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

        testWidgets('replaced by another note is written before it goes', (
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
          await unmount(tester);
        });

        testWidgets('whose section changes is written before it goes', (
          tester,
        ) async {
          await pump(tester);
          final editor = await typed(tester);
          unawaited(app.shell.open(calendarPlace));
          await settleUntil(tester, () => !editor.isMounted);

          expect(app.shelf.writes, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('left for Root by the sidebar is written before it goes', (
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
          await unmount(tester);
        });

        testWidgets('is asked for a page, and typed in while its write is out: '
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
          await unmount(tester);
        });

        testWidgets('taken away without being asked is written all the same', (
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
          await unmount(tester);
        });

        /// The menu names the folder once the page knows it ([named]).
        Future<void> openFolder(WidgetTester tester, {String? named}) async {
          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.editorMore));
          await tester.pumpAndSettle();
          await tester.tap(find.text(named ?? l10n.folders).last);
          await tester.pumpAndSettle();
        }

        testWidgets('leaves for Root, its folder gone, once it is written', (
          tester,
        ) async {
          app.folders.nearest = '';
          await pump(tester);
          final editor = await typed(tester);
          app.shelf.failsUpdates = true;
          await openFolder(tester);
          await settle(tester);
          expect(editor.isMounted, isTrue);
          expect(find.text('page root'), findsNothing);
          expect(find.text(l10n.noteKeptOpenUnsaved), findsOneWidget);

          app.shelf.failsUpdates = false;
          await openFolder(tester);
          await settleUntil(tester, () => !editor.isMounted);
          expect(find.text('page root'), findsOneWidget);
          expect(app.shelf.writes, ['alpha typed']);
          await unmount(tester);
        });

        // A folder is a page of the list column and never one over the window
        // (N15 of `docs/macos-notes.md`). Its real page finds no services
        // here: whatever it throws as it builds is not these cases'.
        testWidgets('gives way to its folder, a section of the sidebar, once '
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
          await unmount(tester);
        });

        testWidgets('stays beside its folder where that lies over the list, '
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
          await unmount(tester);
        });

        testWidgets('whose own section is picked again stays, unwritten', (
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
          await unmount(tester);
        });

        testWidgets('covered by a page in its column writes at once', (
          tester,
        ) async {
          await pump(tester);
          final editor = await typed(tester);
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await tester.pump();

          expect(editor.isMounted, isTrue);
          expect(app.shelf.writes, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('one level deeper is written by the way back, and goes', (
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
          await unmount(tester);
        });

        testWidgets('one level deeper is written by the Back command too', (
          tester,
        ) async {
          await pump(tester);
          await app.openNote(tester, id: 'b');
          final editor = await typed(tester, from: detailPage());

          unawaited(AppNavigator.goBack());
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.writes, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('alone beside the list has no way back', (tester) async {
          await pump(tester);
          final editor = await typed(tester);

          expect(app.shell.controller.canGoBack, isFalse);
          expect(
            find.bySemanticsIdentifier(SemanticsIds.shellDetailBack),
            findsNothing,
          );
          expect(await AppNavigator.goBack(), isFalse);
          expect(editor.isMounted, isTrue);
          await unmount(tester);
        });

        testWidgets('writes when the window loses the keys', (tester) async {
          await pump(tester);
          await typed(tester);
          app.windowLosesKeys(tester);
          await settle(tester);

          expect(app.shelf.writes, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('writes once when the window hides', (tester) async {
          await pump(tester);
          await typed(tester);
          await app.hideWindow(tester);

          expect(app.shelf.writes, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('is written before a quit is answered', (tester) async {
          await pump(tester);
          final editor = await typed(tester);

          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.writes, ['alpha typed']);
          expect(editor.isMounted, isTrue);
          await unmount(tester);
        });

        testWidgets('covered in its column and typed in since is still '
            'written before a quit', (tester) async {
          await pump(tester);
          final editor = await typed(tester);
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await tester.pump();
          await editor.type(tester, ' more');

          await app.askToQuit(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed more');
          await unmount(tester);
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

        testWidgets('replaced waits for it, and writes the rest', (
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
          await unmount(tester);
        });

        testWidgets('taken away without being asked has the rest written '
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
          await unmount(tester);
        });

        testWidgets('taken away in the middle of a quit is waited for', (
          tester,
        ) async {
          await pump(tester);
          final editor = await writing(tester);
          Timer(const Duration(milliseconds: 40), () {
            PageSeat.of(editor.page)!.leave();
          });
          Timer(const Duration(milliseconds: 90), () {
            app.shelf.updateGate!.complete();
          });

          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(editor.isMounted, isFalse);
          expect(app.shelf.writes, ['alpha one', 'alpha one two']);
          await unmount(tester);
        });

        testWidgets('taken away where no writer stands behind it logs that, '
            'once and without the text', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          GetIt.I.unregister<LateNoteWriter>();
          final log = <String>[];
          final printed = debugPrint;
          debugPrint = (message, {wrapWidth}) => log.add('$message');
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          debugPrint = printed;

          expect(editor.isMounted, isFalse);
          expect(app.shelf.writes, isEmpty);
          expect(log.where((line) => line.contains('unwritten')), hasLength(1));
          expect(log.where((line) => line.contains('alpha')), isEmpty);
          await unmount(tester);
        });

        testWidgets('waits for it on the way back, and writes the rest', (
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
          await unmount(tester);
        });

        testWidgets('stays when the write it was replaced over failed, and '
            'goes at the next pick once one lands', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.failsUpdates = true;
          await editor.type(tester, ' typed');
          await app.pickNote(tester, id: 'b');
          await settle(tester);

          expect(editor.isMounted, isTrue);
          expect(editor.text, 'alpha typed');
          expect(find.byType(OptimizedNoteEditorPage), findsOneWidget);
          expect(find.text(l10n.noteKeptOpenUnsaved), findsOneWidget);
          expect(tester.takeException(), isNull);

          app.shelf.failsUpdates = false;
          await app.openNote(tester, id: 'b');
          expect(editor.isMounted, isFalse);
          expect(app.shelf.writes, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('deleted on this device under it keeps its text as a new '
            'note, and goes', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          await app.shelf.deleteNote('a');
          await app.openNote(tester, id: 'b');

          expect(editor.isMounted, isFalse);
          expect(app.shelf.createdBodies, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('stays on the way back whose write failed, which works '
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
          await settle(tester);
          expect(editor.isMounted, isTrue);
          expect(find.text(l10n.noteKeptOpenUnsaved), findsOneWidget);

          app.shelf.failsUpdates = false;
          unawaited(AppNavigator.goBack());
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.writes, ['alpha typed']);
          await unmount(tester);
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

        testWidgets('replaced by another note waits for the create, and is '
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
          await unmount(tester);
        });

        testWidgets('whose section changes waits for the create, and is '
            'written whole', (tester) async {
          await pump(tester);
          final editor = await creating(tester);
          unawaited(app.shell.open(calendarPlace));
          await settle(tester);
          expect(editor.isMounted, isTrue);

          await letCreateLand(tester);
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.createdBodies, ['one two']);
          await unmount(tester);
        });

        testWidgets('stays while its create fails, and says so', (
          tester,
        ) async {
          await pump(tester);
          app.shelf.failsCreates = true;
          final editor = await app.openNote(tester, id: null);
          await editor.type(tester, 'one');
          await app.pickNote(tester, id: 'b');
          await settle(tester);
          expect(editor.isMounted, isTrue);
          expect(editor.text, 'one');
          expect(find.text(l10n.noteKeptOpenUnsaved), findsOneWidget);

          app.shelf.failsCreates = false;
          await app.openNote(tester, id: 'b');
          expect(editor.isMounted, isFalse);
          expect(app.shelf.createdBodies, ['one']);
          await unmount(tester);
        });

        testWidgets('taken away without being asked is one note, whole', (
          tester,
        ) async {
          await pump(tester);
          final editor = await creating(tester);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);

          await letCreateLand(tester);
          expect(app.shelf.createdBodies, ['one two']);
          await unmount(tester);
        });

        testWidgets('left by the way back waits for the create, and is '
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
          await unmount(tester);
        });

        testWidgets('is whole in storage once the create lands behind a '
            'hidden window', (tester) async {
          await pump(tester);
          await creating(tester);
          await app.hideWindow(tester);
          expect(app.shelf.writes, isEmpty);

          await letCreateLand(tester);
          expect(app.shelf.writes, ['one', 'one two']);
          await unmount(tester);
        });

        testWidgets('has a quit wait for the create and the rest', (
          tester,
        ) async {
          await pump(tester);
          await creating(tester);
          Timer(const Duration(milliseconds: 40), () {
            app.shelf.createGate!.complete();
          });

          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.createdBodies, ['one two']);
          await unmount(tester);
        });

        testWidgets('whose title is still being looked up, replaced, waits '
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
          await unmount(tester);
        });

        testWidgets('whose title is still being looked up, taken away without '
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
          await unmount(tester);
        });
      });

      group('over the whole window, as on the build today, an editor', () {
        Future<Editor> typed(WidgetTester tester) async {
          final editor = await app.openNote(tester, id: 'a');
          expect(PageSeat.of(editor.page), isA<RouteSeat>());
          await editor.type(tester, ' typed');
          expect(app.shelf.writes, isEmpty);
          return editor;
        }

        testWidgets('is written by its back arrow, and goes', (tester) async {
          await pump(tester, seated: false);
          final editor = await typed(tester);
          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.navBack));
          await settleUntil(tester, () => app.shelf.writes.isNotEmpty);
          await tester.pumpAndSettle();

          expect(app.shelf.writes, ['alpha typed']);
          expect(editor.isMounted, isFalse);
          expect(find.text('page list'), findsOneWidget);
          await unmount(tester);
        });

        testWidgets('is written by the Back command, and goes', (tester) async {
          await pump(tester, seated: false);
          final editor = await typed(tester);
          unawaited(app.shell.navigator.maybePop());
          await settleUntil(tester, () => app.shelf.writes.isNotEmpty);
          await tester.pumpAndSettle();

          expect(app.shelf.writes, ['alpha typed']);
          expect(editor.isMounted, isFalse);
          await unmount(tester);
        });

        testWidgets('is written when another note opens over it', (
          tester,
        ) async {
          await pump(tester, seated: false);
          final editor = await typed(tester);
          await app.openNote(tester, id: 'b', from: detailPage());

          expect(editor.isMounted, isTrue);
          expect(app.shelf.writes, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('cannot be left for a section: the pick opens over it, '
            'and it is written', (tester) async {
          await pump(tester, seated: false);
          final editor = await typed(tester);
          unawaited(app.shell.open(calendarPlace));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));

          expect(editor.isMounted, isTrue);
          expect(app.shelf.writes, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('writes when the window hides', (tester) async {
          await pump(tester, seated: false);
          await typed(tester);
          await app.hideWindow(tester);

          expect(app.shelf.writes, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('is written before a quit is answered', (tester) async {
          await pump(tester, seated: false);
          await typed(tester);

          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.writes, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('left by the way back with its create not back yet waits '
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
          await settle(tester);
          expect(app.shelf.createdBodies, ['one two']);
          await tester.pumpAndSettle();
          expect(editor.isMounted, isFalse);
          await unmount(tester);
        });

        testWidgets('left by the way back though its write failed goes, and '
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
          await unmount(tester);
        });

        testWidgets('left though its write failed, and opened again before the '
            'next try, is not written under: the text is a note beside it', (
          tester,
        ) async {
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
          await outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'alpha');
          expect(app.shelf.createdBodies, ['alpha typed']);

          await editor.type(tester, ' again');
          await tester.pump(const Duration(milliseconds: 5100));
          expect(app.shelf.bodyOf('a'), 'alpha again');
          await unmount(tester);
        });

        testWidgets('whose note was deleted beside it, left by the way back, '
            'says that its text is a new note', (tester) async {
          await pump(tester, seated: false);
          final editor = await typed(tester);
          await app.shelf.deleteNote('a');
          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.navBack));
          await settle(tester);
          await tester.pumpAndSettle();
          expect(editor.isMounted, isFalse);
          expect(app.shelf.createdBodies, ['alpha typed']);
          expect(find.text(l10n.syncNoteKeptAsNew), findsOneWidget);
          await unmount(tester);
        });

        testWidgets('covered and deleted elsewhere, whose text then became a '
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
          for (final state in const [
            AppLifecycleState.inactive,
            AppLifecycleState.resumed,
          ]) {
            tester.binding.handleAppLifecycleStateChanged(state);
          }
          PageSeat.of(over.page)!.leave();
          await settle(tester);
          await tester.pump(const Duration(milliseconds: 500));
          await settle(tester);
          expect(over.isMounted, isFalse);
          expect(editor.isMounted, isTrue);
          expect(find.text(l10n.syncNoteDeletedElsewhere), findsNothing);
          expect(app.shelf.createdBodies, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('whose route is removed without a pop is written all the '
            'same', (tester) async {
          await pump(tester, seated: false);
          final editor = await typed(tester);
          PageSeat.of(editor.page)!.leave();
          await tester.pumpAndSettle();
          await settle(tester);

          expect(editor.isMounted, isFalse);
          expect(app.shelf.writes, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('two new ones, each with its create out, each take their '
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
          await unmount(tester);
        });

        testWidgets('with its create not back yet is whole in storage once '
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
          await unmount(tester);
        });

        testWidgets('with its create not back yet is whole in storage before '
            'a quit is answered', (tester) async {
          await pump(tester, seated: false);
          app.shelf.createGate = Completer<void>();
          final editor = await app.openNote(tester, id: null);
          await editor.type(tester, 'one');
          await editor.type(tester, ' two');
          Timer(const Duration(milliseconds: 40), () {
            app.shelf.createGate!.complete();
          });

          await app.askToQuit(tester);
          expect(app.shelf.createdBodies, ['one two']);
          await unmount(tester);
        });
      });

      group('a synced change reaches', () {
        testWidgets('a seated editor in front: the text is taken over, with '
            'a message', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.merge('a', 'from the other device');
          await settle(tester);

          expect(editor.text, 'from the other device');
          expect(find.text(l10n.syncNoteUpdatedElsewhere), findsOneWidget);
          await unmount(tester);
        });

        testWidgets('a seated editor covered in its column, which reads as '
            'the current route — today: it speaks over the page that covers '
            'it', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await settle(tester);
          expect(PageSeat.of(editor.page)!.isShown, isFalse);
          expect(editor.readsAsCurrentRoute, isTrue);

          app.shelf.merge('a', 'from the other device');
          await settle(tester);
          expect(editor.text, 'from the other device');
          expect(find.text(l10n.syncNoteUpdatedElsewhere), findsOneWidget);
          await unmount(tester);
        });

        testWidgets('an editor covered on a route, which does not: it takes '
            'the text over in silence', (tester) async {
          await pump(tester, seated: false);
          final editor = await app.openNote(tester, id: 'a');
          await app.openNote(tester, id: 'b', from: detailPage());
          expect(editor.readsAsCurrentRoute, isFalse);

          app.shelf.merge('a', 'from the other device');
          await settle(tester);
          expect(editor.text, 'from the other device');
          expect(find.text(l10n.syncNoteUpdatedElsewhere), findsNothing);
          await unmount(tester);
        });

        testWidgets('no editor of a section that is not shown: it went with '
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
          await unmount(tester);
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

        testWidgets('has the page that is picked over wait until its copy is '
            'filed', (tester) async {
          await pump(tester);
          app.shelf.createGate = Completer<void>();
          final editor = await merged(tester);
          await app.pickNote(tester, id: 'b');
          await settle(tester);
          expect(editor.isMounted, isTrue);
          expect(find.text(l10n.noteKeptOpenUnsaved), findsNothing);

          app.shelf.createGate!.complete();
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          await unmount(tester);
        });

        testWidgets('holds the page while its copy cannot be filed, which '
            'says so', (tester) async {
          await pump(tester);
          app.shelf.failsCreates = true;
          final editor = await merged(tester);
          await app.pickNote(tester, id: 'b');
          await settle(tester);
          expect(editor.isMounted, isTrue);
          expect(find.text(l10n.noteKeptOpenUnsaved), findsOneWidget);
          expect(app.shelf.bodyOf('a'), 'theirs');

          app.shelf.failsCreates = false;
          await app.openNote(tester, id: 'b');
          expect(editor.isMounted, isFalse);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          await unmount(tester);
        });

        testWidgets('holds a quit while its copy cannot be filed', (
          tester,
        ) async {
          await pump(tester);
          app.shelf.failsCreates = true;
          await merged(tester);
          expect(await app.askToQuit(tester), AppExitResponse.cancel);

          app.shelf.failsCreates = false;
          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          await unmount(tester);
        });

        testWidgets('has its unfiled copy filed behind a page taken away '
            'without being asked, whose own text goes beside the merged one', (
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
          expect(
            app.shelf.createdBodies,
            unorderedEquals(['theirs', 'alpha typed']),
          );
          await unmount(tester);
        });

        testWidgets('not handled yet when the page is taken away is not '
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
            unorderedEquals(['theirs', 'theirs again', 'alpha typed']),
          );
          await unmount(tester);
        });

        testWidgets('whose copy the page took on has it wait, though its own '
            'text is written, until it was heard of and filed', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
          app.windowLosesKeys(tester);
          await settle(tester);
          expect(app.shelf.writes, ['alpha typed']);
          await app.pickNote(tester, id: 'b');
          await settle(tester);
          expect(editor.isMounted, isTrue);

          app.shelf.merge('a', 'theirs');
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          await unmount(tester);
        });

        testWidgets('whose copy the page took on but has not heard of yet, '
            'is filed behind the page', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          // The merge asks inside its transaction, and is announced after it.
          expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
          app.shelf.put('a', 'theirs', title: 'Title of a');
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(editor.isMounted, isFalse);

          app.shelf.merge('a', 'theirs');
          await settle(tester);
          expect(app.shelf.bodyOf('a'), 'theirs');
          expect(
            app.shelf.createdBodies,
            unorderedEquals(['theirs', 'alpha typed']),
          );
          await unmount(tester);
        });
      });

      group('a note deleted on this device under a seated editor', () {
        Future<Editor> typedOverDeleted(WidgetTester tester) async {
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          await app.shelf.deleteNote('a');
          return editor;
        }

        testWidgets('is kept as a new note before a quit is answered', (
          tester,
        ) async {
          await pump(tester);
          await typedOverDeleted(tester);
          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.createdBodies, ['alpha typed']);
          expect(find.text(l10n.syncNoteKeptAsNew), findsOneWidget);
          await unmount(tester);
        });

        testWidgets('is kept as a new note when the window hides, and only '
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
          await unmount(tester);
        });

        testWidgets('is not closed by its delete, announced while the text '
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
          await unmount(tester);
        });

        testWidgets('is kept behind the page where that is taken away', (
          tester,
        ) async {
          app.folders.nearest = 'above';
          await pump(tester);
          final editor = await typedOverDeleted(tester);
          PageSeat.of(editor.page)!.leave();
          await settle(tester);
          expect(app.shelf.createdBodies, ['alpha typed']);
          expect((await app.shelf.getNoteMetadata('new-1'))!.folderId, 'above');
          await unmount(tester);
        });
      });

      group('a delete from another device', () {
        testWidgets('on a seated editor: the page says so and goes', (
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
          await unmount(tester);
        });

        testWidgets('on a seated editor covered in its column — today: it '
            'does not wait to be shown, and goes from under the page that '
            'covers it', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await settle(tester);
          app.shelf.mergeDelete('a');
          await settle(tester);

          expect(find.text(l10n.syncNoteDeletedElsewhere), findsOneWidget);
          expect(editor.isMounted, isFalse);
          expect(find.text('page over'), findsOneWidget);
          expect(
            app.shell.controller.stackOf(ShellColumn.detail),
            hasLength(1),
          );
          await unmount(tester);
        });

        testWidgets('on a seated editor one level deeper: it goes, and the '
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
          await unmount(tester);
        });

        testWidgets('on a seated editor one level deeper with unsaved text '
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
          await unmount(tester);
        });

        testWidgets('whose text cannot be kept yet holds a seated editor, and '
            'a quit, until it can', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.failsCreates = true;
          await editor.type(tester, ' typed');
          app.shelf.mergeDelete('a');
          await settle(tester);

          await app.pickNote(tester, id: 'b');
          await settle(tester);
          expect(editor.isMounted, isTrue);
          expect(await app.askToQuit(tester), AppExitResponse.cancel);
          expect(app.shelf.created, isEmpty);

          app.shelf.failsCreates = false;
          expect(await app.askToQuit(tester), AppExitResponse.exit);
          expect(app.shelf.createdBodies, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('whose text cannot be kept yet, on a seated editor taken '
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
          await unmount(tester);
        });

        testWidgets('on a seated editor with unsaved text keeps it as a new '
            'note', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          app.shelf.mergeDelete('a');
          await settle(tester);

          expect(editor.isMounted, isTrue);
          expect(app.shelf.createdBodies, ['alpha typed']);
          await unmount(tester);
        });

        testWidgets('on an editor over the window closes it', (tester) async {
          await pump(tester, seated: false);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.mergeDelete('a');
          await settle(tester);
          await tester.pump(const Duration(milliseconds: 500));

          expect(editor.isMounted, isFalse);
          expect(find.text(l10n.syncNoteDeletedElsewhere), findsOneWidget);
          await unmount(tester);
        });
      });

      group('two seated editors:', () {
        testWidgets("the second one's create does not reach the first, whose "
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
          await unmount(tester);
        });

        testWidgets('replacing one by the other — today: the page that goes '
            'takes the note away from the counters after the new one has '
            'named its own', (tester) async {
          await pump(tester);
          await app.openNote(tester, id: 'a');
          String? contextNote() =>
              (app.counters.state as CounterLoaded).loadedNoteId;
          expect(contextNote(), 'a');

          await app.openNote(tester, id: 'b');
          expect(contextNote(), isNull);
          await unmount(tester);
        });
      });

      group('what a seated editor brings along:', () {
        testWidgets("the phone's drawer, which the menu's Settings opens "
            'inside the column', (tester) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          expect(editor.scaffold.hasDrawer, isTrue);
          expect(find.byIcon(Icons.menu_rounded), findsNothing);

          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.editorMore));
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.settings).last);
          await settle(tester);
          await tester.pump(const Duration(milliseconds: 500));
          expect(editor.scaffold.isDrawerOpen, isTrue);
          expect(find.byType(AppDrawer), findsOneWidget);
          expect(app.shell.controller.hasLocalHistory, isTrue);
          await unmount(tester);
        });

        testWidgets('its reading position, kept when it is replaced and by the '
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
          await unmount(tester);
        });

        testWidgets("the menu's Delete, which deletes the note and empties "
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
          await unmount(tester);
        });

        testWidgets('an existing note leaves the keys with the list', (
          tester,
        ) async {
          final list = FocusNode(debugLabel: 'list');
          addTearDown(list.dispose);
          await pump(tester, list: _FocusedList(list));
          expect(list.hasPrimaryFocus, isTrue);

          final editor = await app.openNote(tester, id: 'a');
          expect(editor.focusNode.hasFocus, isFalse);
          expect(list.hasPrimaryFocus, isTrue);
          await unmount(tester);
        });

        testWidgets('a new note takes the keys from the list', (tester) async {
          final list = FocusNode(debugLabel: 'list');
          addTearDown(list.dispose);
          await pump(tester, list: _FocusedList(list));

          final editor = await app.openNote(tester, id: null);
          expect(editor.focusNode.hasFocus, isTrue);
          expect(list.hasFocus, isFalse);
          await unmount(tester);
        });

        testWidgets('an exit scope on the home route, which leaves the note '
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
          await unmount(tester);
        });
      });
    });
  }
}

/// The list column's page, with the keys, as a list that has just been
/// clicked in.
class _FocusedList extends StatelessWidget {
  const _FocusedList(this.node);

  final FocusNode node;

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: node, autofocus: true, child: const StubPage('list'));
}
