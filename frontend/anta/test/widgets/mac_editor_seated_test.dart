import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/auto_save_service.dart';
import 'package:anta/services/note_position_service.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/app_drawer.dart';

import 'support/seated_editor_harness.dart';
import 'support/shell_harness.dart';

/// The real note editor in the detail column of the Mac's shell, as the page
/// is today: what it does there, and above all what reaches storage when it
/// goes straight after typing.
///
/// Statements about today, not wishes. A case whose name says that text is
/// lost pins the loss, so that the change that ends it has to turn the case
/// round; `docs/macos-seam.md` has the seat's contract it will be held to.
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

        testWidgets('replaced by another note — today: the text is lost', (
          tester,
        ) async {
          await pump(tester);
          final editor = await typed(tester);
          await app.openNote(tester, id: 'b');

          expect(editor.isMounted, isFalse);
          await outlastAutoSave(tester);
          expect(app.shelf.writes, isEmpty);
          expect(app.shelf.bodyOf('a'), 'alpha');
          await unmount(tester);
        });

        testWidgets('whose section changes — today: the text is lost', (
          tester,
        ) async {
          await pump(tester);
          final editor = await typed(tester);
          unawaited(app.shell.open(calendarPlace));
          await tester.pump();

          expect(editor.isMounted, isFalse);
          await outlastAutoSave(tester);
          expect(app.shelf.writes, isEmpty);
          await unmount(tester);
        });

        testWidgets('left for Root by the sidebar — today: the text is lost', (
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
          await tester.pump();

          expect(find.text('page root'), findsOneWidget);
          expect(editor.isMounted, isFalse);
          await outlastAutoSave(tester);
          expect(app.shelf.writes, isEmpty);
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

        testWidgets('replaced — today: the write lands, and what was typed '
            'since it went out is lost', (tester) async {
          await pump(tester);
          final editor = await writing(tester);
          await app.openNote(tester, id: 'b');
          expect(editor.isMounted, isFalse);

          app.shelf.updateGate!.complete();
          await outlastAutoSave(tester);
          expect(app.shelf.writes, ['alpha one']);
          expect(tester.takeException(), isNull);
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

        testWidgets('goes on the way back though its write failed — today: '
            'the text is lost', (tester) async {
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
          await settleUntil(tester, () => !editor.isMounted);

          app.shelf.failsUpdates = false;
          await outlastAutoSave(tester);
          expect(app.shelf.writes, isEmpty);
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

        testWidgets('replaced by another note — today: what was typed since '
            'the create went out is lost', (tester) async {
          await pump(tester);
          final editor = await creating(tester);
          await app.openNote(tester, id: 'b');
          expect(editor.isMounted, isFalse);

          await letCreateLand(tester);
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['one']);
          expect(tester.takeException(), isNull);
          await unmount(tester);
        });

        testWidgets('whose section changes — today: what was typed since the '
            'create went out is lost', (tester) async {
          await pump(tester);
          final editor = await creating(tester);
          unawaited(app.shell.open(calendarPlace));
          await tester.pump();
          expect(editor.isMounted, isFalse);

          await letCreateLand(tester);
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['one']);
          await unmount(tester);
        });

        testWidgets('left by the way back — today: the page goes without '
            'waiting, and what was typed since the create went out is lost', (
          tester,
        ) async {
          await pump(tester);
          await app.openNote(tester, id: 'b');
          final editor = await creating(tester, from: detailPage());
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.shellDetailBack),
          );
          await settleUntil(tester, () => !editor.isMounted);
          expect(app.shelf.writes, isEmpty);

          await letCreateLand(tester);
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['one']);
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

        testWidgets('whose title is still being looked up, replaced — today: '
            'the whole note is lost', (tester) async {
          await pump(tester);
          app.shelf.titleGate = Completer<void>();
          final editor = await app.openNote(tester, id: null);
          await editor.rename(tester, 'Groceries');
          await editor.type(tester, 'milk');
          await app.openNote(tester, id: 'b');
          expect(editor.isMounted, isFalse);

          app.shelf.titleGate!.complete();
          await outlastAutoSave(tester);
          expect(app.shelf.created, isEmpty);
          expect(app.shelf.writes, isEmpty);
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

        testWidgets('left by the way back with its create not back yet — '
            'today: what was typed since the create went out is lost', (
          tester,
        ) async {
          await pump(tester, seated: false);
          app.shelf.createGate = Completer<void>();
          final editor = await app.openNote(tester, id: null);
          await editor.type(tester, 'one');
          await editor.type(tester, ' two');
          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.navBack));
          await settle(tester);
          await tester.pumpAndSettle();
          expect(editor.isMounted, isFalse);

          app.shelf.createGate!.complete();
          await outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['one']);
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

      group('a delete from another device', () {
        testWidgets('on a seated editor — today: the page says so and stays, '
            'its saves off, and what is typed from then on is lost', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shelf.mergeDelete('a');
          await settle(tester);

          expect(find.text(l10n.syncNoteDeletedElsewhere), findsOneWidget);
          expect(editor.isMounted, isTrue);
          await editor.type(tester, ' typed');
          expect(editor.text, 'alpha typed');
          await outlastAutoSave(tester);
          await app.askToQuit(tester);
          expect(app.shelf.writes, isEmpty);
          expect(app.shelf.created, isEmpty);
          await unmount(tester);
        });

        testWidgets('on a seated editor covered in its column — today: it '
            'does not wait to be shown, and stays with its saves off', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
          await settle(tester);
          app.shelf.mergeDelete('a');
          await settle(tester);
          expect(find.text(l10n.syncNoteDeletedElsewhere), findsOneWidget);

          unawaited(AppNavigator.goBack());
          await settle(tester);
          expect(editor.isMounted, isTrue);
          await editor.type(tester, ' typed');
          await outlastAutoSave(tester);
          expect(app.shelf.writes, isEmpty);
          await unmount(tester);
        });

        testWidgets('on a seated editor one level deeper — today: its way '
            'back does nothing from then on', (tester) async {
          await pump(tester);
          await app.openNote(tester, id: 'b');
          final editor = await app.openNote(
            tester,
            id: 'a',
            from: detailPage(),
          );
          app.shelf.mergeDelete('a');
          await settle(tester);
          expect(editor.isMounted, isTrue);

          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.shellDetailBack),
          );
          await settle(tester);
          expect(editor.isMounted, isTrue);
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

        testWidgets('its reading position, which the way back keeps — today: '
            'replacing the page drops it', (tester) async {
          Future<int?> storedColumn() => tester.runAsync(() async {
            final positions = await NotePositionService.getInstance();
            return (await positions.getPosition('a')).editorColumnOffset;
          });
          await pump(tester);
          final replaced = await app.openNote(tester, id: 'a');
          await replaced.moveCaret(tester, 3);
          await app.openNote(tester, id: 'b');
          expect(await storedColumn(), 0);

          final left = await app.openNote(tester, id: 'a', from: detailPage());
          await left.moveCaret(tester, 3);
          unawaited(AppNavigator.goBack());
          await settleUntil(tester, () => !left.isMounted);
          expect(await storedColumn(), 3);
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

        testWidgets('an exit scope on the home route — today: a back asked '
            'of the window writes and closes the note beside the list', (
          tester,
        ) async {
          await pump(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          unawaited(app.shell.navigator.maybePop());
          await settleUntil(tester, () => app.shelf.writes.isNotEmpty);
          await settle(tester);

          expect(app.shelf.writes, ['alpha typed']);
          expect(editor.isMounted, isFalse);
          expect(app.shell.controller.stackOf(ShellColumn.detail), isEmpty);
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
