import 'dart:async';

import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/import_export/import_export_event.dart';
import 'package:anta/bloc/optimized_folder/optimized_folder_bloc.dart';
import 'package:anta/bloc/optimized_folder/optimized_folder_event.dart';
import 'package:anta/bloc/optimized_note/optimized_note_bloc.dart';
import 'package:anta/bloc/optimized_note/optimized_note_event.dart';
import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/pages/optimized_folder_content_page.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/pages/settings_hub_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/utils/share_copy.dart';
import 'package:anta/widgets/folder_overflow_menu.dart';
import 'package:anta/widgets/folder_row.dart';
import 'package:anta/widgets/folder_sliver_app_bar.dart';
import 'package:anta/widgets/note_row.dart';
import 'package:anta/widgets/overlay_snackbar.dart';
import 'package:anta/widgets/search_field_app_bar.dart';
import 'package:anta/widgets/search_surface.dart';
import 'package:anta/widgets/selection_app_bar.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/seated_list_harness.dart';
import 'support/shell_harness.dart';

/// What the folder browser and the note lists do in the Mac's list column as
/// they are, before anything about them is changed for it. A case that starts
/// with "today:" pins a gap: the change that closes it turns the case round.
void main() {
  final l10n = AppLocalizationsEn();
  const settle = SeatedListHarness.settle;

  /// A case at the window's usual size and at its smallest.
  void inTheList(
    String description,
    Future<void> Function(WidgetTester tester, SeatedListHarness seated) body, {
    bool seatsRows = true,
  }) {
    for (final surface in const [Size(1280, 800), Size(700, 480)]) {
      testWidgets(
        '$description (${surface.width.round()} × ${surface.height.round()})',
        (tester) async {
          final seated = SeatedListHarness(seatsRows: seatsRows);
          await seated.pump(tester, surface: surface);
          await body(tester, seated);
        },
      );
    }
  }

  group('mounting', () {
    final pages =
        <String, Future<Element> Function(SeatedListHarness, WidgetTester)>{
          'Root': (seated, tester) => seated.openRootInList(tester),
          'a folder with subfolders and notes': (seated, tester) =>
              seated.openFolder(tester, 'training'),
          'All notes': (seated, tester) => seated.openAllNotes(tester),
          'Recent': (seated, tester) => seated.openRecent(tester),
        };
    for (final MapEntry(key: name, value: open) in pages.entries) {
      inTheList('$name mounts alone', (tester, seated) async {
        final page = await open(seated, tester);

        expect(ShellSeat.of(page)!.seat.column, ShellColumn.list);
        expect(seated.controller.stackOf(ShellColumn.detail), isEmpty);
        expect(find.byType(ErrorWidget), findsNothing);
        expect(tester.takeException(), isNull);
      });

      inTheList('$name mounts beside another page', (tester, seated) async {
        final page = await open(seated, tester);
        unawaited(
          seated.shell.open(
            SeatedListHarness.notePlace('m1', folderId: 'money'),
            page: const StubPage('beside'),
          ),
        );
        await settle(tester);

        expect(page.mounted, isTrue);
        expect(find.text('page beside'), findsOneWidget);
        expect(find.byType(ErrorWidget), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    inTheList('the rows a page shows are its folder\'s', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');

      expect(find.widgetWithText(FolderRow, 'Winter block'), findsOneWidget);
      expect(find.widgetWithText(NoteRow, 'Session 45'), findsOneWidget);
      expect(find.widgetWithText(NoteRow, 'January'), findsNothing);
    });

    inTheList(
      'today: Root as the shell shows it has the content area to itself',
      (tester, seated) async {
        expect(_stack(seated, ShellColumn.list), isEmpty);
        expect(_stack(seated, ShellColumn.detail), ['root']);
        expect(find.byType(OptimizedFolderContentPage), findsOneWidget);
      },
    );

    inTheList('today: a folder reads its folders twice as it opens', (
      tester,
      seated,
    ) async {
      seated.library.forgetReads();
      await seated.openFolder(tester, 'training');

      expect(seated.library.folderReads, ['training', 'training']);
      expect(_notesRead(seated), ['training 1×20']);
    });

    inTheList('All notes reads 20 notes and Recent 50', (tester, seated) async {
      seated.library.forgetReads();
      await seated.openAllNotes(tester);
      await seated.openRecent(tester);

      expect(_notesRead(seated), ['all 1×20', 'all 1×50']);
    });
  });

  group('chrome', () {
    inTheList('a page has its large title, no drawer and no menu button', (
      tester,
      seated,
    ) async {
      Future<void> expectBar(
        Future<Element> page, {
        required double height,
        required bool hasBottomBar,
      }) async {
        final scaffold = tester.widget<Scaffold>(
          find.descendant(
            of: find.byWidget((await page).widget),
            matching: find.byType(Scaffold),
          ),
        );
        expect(_barHeight(tester), height);
        expect(scaffold.drawer, isNull);
        expect(scaffold.appBar, isNull);
        expect(scaffold.bottomNavigationBar, hasBottomBar ? isNotNull : isNull);
        expect(find.byType(RefreshIndicator), findsOneWidget);
        expect(_id(SemanticsIds.navMenu), findsNothing);
        expect(_id(SemanticsIds.navBack), findsNothing);
      }

      await expectBar(
        seated.openRootInList(tester),
        height: 102,
        hasBottomBar: true,
      );
      await expectBar(
        seated.openFolder(tester, 'training'),
        height: 116,
        hasBottomBar: true,
      );
      await expectBar(
        seated.openAllNotes(tester),
        height: 116,
        hasBottomBar: false,
      );
      await expectBar(
        seated.openRecent(tester),
        height: 116,
        hasBottomBar: false,
      );
    });

    inTheList('the bar shrinks to a toolbar under a wheel', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _wheel(tester, 400);

      expect(_barHeight(tester), AppBarMetrics.toolbarHeight);
    });

    inTheList('the bottom bar has the buttons for a new folder and note', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      expect(_id(SemanticsIds.createFolder), findsOneWidget);
      expect(_id(SemanticsIds.createNote), findsOneWidget);
    });

    inTheList('today: a new note is a page over the window', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await tester.tap(_id(SemanticsIds.createNote));
      await settle(tester);

      expect(_pagesOverWindow(), 1);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
    });

    inTheList('a page deeper in the column has the way back in its bar', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Winter block');
      expect(_id(SemanticsIds.navBack), findsNothing);

      await tester.tap(_id(SemanticsIds.shellListBack));
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['training']);
    });

    inTheList('a pull by touch or trackpad reads the list again', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      for (final kind in [
        PointerDeviceKind.touch,
        PointerDeviceKind.trackpad,
      ]) {
        seated.library.forgetReads();
        await _pull(tester, kind);
        expect(seated.library.folderReads, ['training'], reason: kind.name);
        expect(_notesRead(seated), ['training 1×20'], reason: kind.name);
      }

      await seated.openAllNotes(tester);
      seated.library.forgetReads();
      await _pull(tester, PointerDeviceKind.touch);
      expect(_notesRead(seated), ['all 1×20']);
    });

    inTheList('today: a mouse cannot ask for a fresh list', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      seated.library.forgetReads();
      await _pull(tester, PointerDeviceKind.mouse);
      await _wheel(tester, -400);

      expect(seated.library.folderReads, isEmpty);
      expect(seated.library.noteReads, isEmpty);
    });

    inTheList('a folder\'s Settings opens the hub over the window, and its '
        'switches are read on the way back', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      expect(_firstNote(tester).showPreview, isTrue);
      seated.library.forgetReads();

      await tester.tap(find.byType(FolderOverflowMenu));
      await settle(tester);
      await tester.tap(find.text(l10n.settings));
      await settle(tester);
      expect(find.byType(SettingsHubPage), findsOneWidget);
      expect(_pagesOverWindow(), 1);

      seated.settings[SettingsKeys.showNotePreview] = 'false';
      seated.shell.navigator.pop();
      await settle(tester);
      expect(_firstNote(tester).showPreview, isFalse);
      expect(seated.library.folderReads, isEmpty);
      expect(seated.library.noteReads, isEmpty);
    });

    inTheList('All notes\' Settings opens the hub over the window', (
      tester,
      seated,
    ) async {
      await seated.openAllNotes(tester);
      await tester.tap(find.byIcon(Icons.more_vert));
      await settle(tester);
      await tester.tap(find.text(l10n.settings));
      await settle(tester);

      expect(find.byType(SettingsHubPage), findsOneWidget);
      expect(_pagesOverWindow(), 1);
    });
  });

  group('a click on a row, with rows that open in the columns', () {
    inTheList('a folder opens deeper in the list, which is read again when it '
        'leaves', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Winter block');
      expect(_stack(seated, ShellColumn.list), ['training', 'winter']);
      expect(_pagesOverWindow(), 0);

      seated.library.forgetReads();
      await _goBack(tester);
      expect(_stack(seated, ShellColumn.list), ['training']);
      expect(seated.library.folderReads, ['training']);
      expect(_notesRead(seated), ['training 1×20']);
    });

    inTheList('a note opens beside the list, which stays as it is', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      seated.library.forgetReads();
      await _openRow(tester, 'Session 45');

      expect(_stack(seated, ShellColumn.list), ['training']);
      expect(_stack(seated, ShellColumn.detail), ['s45']);
      expect(find.byType(OptimizedNoteEditorPage), findsOneWidget);
      expect(_pagesOverWindow(), 0);
      expect(seated.library.folderReads, isEmpty);
      expect(seated.library.noteReads, isEmpty);
    });

    inTheList('today: each further note clicked reads the whole list again', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Session 45');
      seated.library.forgetReads();
      await _openRow(tester, 'Session 44');
      expect(_stack(seated, ShellColumn.detail), ['s44']);
      expect(seated.library.folderReads, ['training']);
      expect(_notesRead(seated), ['training 1×20']);

      await seated.openAllNotes(tester);
      await _openRow(tester, 'January');
      seated.library.forgetReads();
      await _openRow(tester, 'Warm-up');
      expect(_notesRead(seated), ['all 1×20']);
    });

    inTheList('today: a click on the note that is open reads the list again', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Session 45');
      final editor = tester.element(find.byType(OptimizedNoteEditorPage));
      seated.library.forgetReads();
      await _openRow(tester, 'Session 45');

      expect(editor.mounted, isTrue);
      expect(seated.library.folderReads, ['training']);
      expect(_notesRead(seated), ['training 1×20']);
    });

    inTheList('a note beside the list has no way back of its own', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Session 45');

      expect(seated.controller.canGoBack, isFalse);
      expect(await seated.controller.leaveTop(ShellColumn.detail), isFalse);
      await settle(tester);
      expect(_stack(seated, ShellColumn.detail), ['s45']);
    });

    inTheList('a note that takes itself away has the list read again', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Session 45');
      seated.library.forgetReads();
      AppNavigator.pop(tester.element(find.byType(OptimizedNoteEditorPage)));
      await settle(tester);

      expect(_stack(seated, ShellColumn.detail), isEmpty);
      expect(seated.library.folderReads, ['training']);
      expect(_notesRead(seated), ['training 1×20']);
    });
  });

  group('a click on a row, with the app\'s own places', () {
    inTheList(
      seatsRows: false,
      'today: a note is a page over the window, and '
      'the folder is read again when it leaves',
      (tester, seated) async {
        await seated.openFolder(tester, 'training');
        seated.library.forgetReads();
        await _openRow(tester, 'Session 45');
        expect(_pagesOverWindow(), 1);
        expect(_stack(seated, ShellColumn.detail), isEmpty);
        expect(seated.library.noteReads, isEmpty);

        seated.shell.navigator.pop();
        await settle(tester);
        expect(seated.library.folderReads, ['training']);
        expect(_notesRead(seated), ['training 1×20']);
      },
    );

    inTheList(
      seatsRows: false,
      'today: a folder is a page over the window, '
      'and the list is read again when it leaves',
      (tester, seated) async {
        await seated.openFolder(tester, 'training');
        await _openRow(tester, 'Winter block');
        expect(_pagesOverWindow(), 1);
        expect(_stack(seated, ShellColumn.list), ['training']);

        seated.library.forgetReads();
        seated.shell.navigator.pop();
        await settle(tester);
        expect(seated.library.folderReads, ['training']);
        expect(_notesRead(seated), ['training 1×20']);
      },
    );

    inTheList(
      seatsRows: false,
      'today: a note left over All notes has the list read twice',
      (tester, seated) async {
        await seated.openAllNotes(tester);
        await _openRow(tester, 'January');
        seated.library.forgetReads();
        seated.shell.navigator.pop();
        await settle(tester);

        expect(_notesRead(seated), ['all 1×20', 'all 1×20']);
      },
    );
  });

  group('a folder under another page', () {
    inTheList('today: one covered in its column reads as if it were in front', (
      tester,
      seated,
    ) async {
      final training = await seated.openFolder(tester, 'training');
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      seated.library.forgetReads();

      // `_loadData`, by what a change of sharing asks for.
      seated.library.shareFactsMoved();
      await settle(tester);
      expect(seated.library.folderReads, ['training']);
      expect(_notesRead(seated), ['training 1×20']);

      // `_refreshData`, by an import's end.
      seated.library.forgetReads();
      await _import(tester, training, into: 'training');
      expect(seated.library.folderReads, ['training']);
      expect(_notesRead(seated), ['training 1×20']);

      // So it owes nothing when it is shown again.
      seated.library.forgetReads();
      await _goBack(tester);
      expect(find.widgetWithText(NoteRow, 'new.md'), findsOneWidget);
      expect(seated.library.folderReads, isEmpty);
      expect(seated.library.noteReads, isEmpty);
    });

    inTheList('one under a page over the window waits, and reads once when it '
        'is shown again', (tester, seated) async {
      final training = await seated.openFolder(tester, 'training');
      await _pushOverWindow(tester, seated);
      seated.library.forgetReads();

      seated.library.shareFactsMoved();
      await settle(tester);
      await _import(tester, training, into: 'training');
      expect(seated.library.folderReads, isEmpty);
      expect(seated.library.noteReads, isEmpty);

      seated.shell.navigator.pop();
      await settle(tester);
      expect(seated.library.folderReads, ['training']);
      expect(_notesRead(seated), ['training 1×20']);
      expect(find.widgetWithText(NoteRow, 'new.md'), findsOneWidget);
    });

    inTheList('one that owes nothing reads no list when it is shown again', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      seated.library.forgetReads();

      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      await _goBack(tester);
      await _pushOverWindow(tester, seated);
      seated.shell.navigator.pop();
      await settle(tester);

      expect(seated.library.folderReads, isEmpty);
      expect(seated.library.noteReads, isEmpty);
    });

    inTheList('its switches are read when it is shown again', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      seated.settings[SettingsKeys.showNotePreview] = 'false';
      await _goBack(tester);

      expect(_firstNote(tester).showPreview, isFalse);
    });

    inTheList('a page beside it covers nothing: its switches are not read', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      seated.settings[SettingsKeys.showNotePreview] = 'false';
      await _openRow(tester, 'Session 45');
      await _openRow(tester, 'Session 44');

      expect(_firstNote(tester).showPreview, isTrue);
    });

    inTheList('today: one built covered in its column loads as if it were in '
        'front', (tester, seated) async {
      seated.library.forgetReads();
      unawaited(
        seated.shell.open(
          SeatedListHarness.folderPlace('training'),
          page: seated.folderPage('training'),
        ),
      );
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);

      expect(seated.library.folderReads, ['training', 'training']);
      expect(_notesRead(seated), ['training 1×20']);
    });

    inTheList('one built under a page over the window reads its rows once '
        'there and once more when it is shown', (tester, seated) async {
      seated.library.forgetReads();
      unawaited(
        seated.shell.open(
          SeatedListHarness.folderPlace('training'),
          page: seated.folderPage('training'),
        ),
      );
      await _pushOverWindow(tester, seated);
      expect(seated.library.folderReads, ['training']);
      expect(_notesRead(seated), ['training 1×20']);

      seated.library.forgetReads();
      seated.shell.navigator.pop();
      await settle(tester);
      expect(seated.library.folderReads, ['training']);
      expect(_notesRead(seated), ['training 1×20']);
    });

    inTheList('a move of rows written while it is covered in its column is '
        'read at once, and under a page over the window when it is shown', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _selectFirstNote(tester);

      var gate = seated.library.reorders.gate = Completer<void>();
      await _dragByHandle(tester);
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      seated.library.forgetReads();
      gate.complete();
      await settle(tester);
      expect(_notesRead(seated), ['training 1×20']);
      await _goBack(tester);

      gate = seated.library.reorders.gate = Completer<void>();
      await _dragByHandle(tester);
      await _pushOverWindow(tester, seated);
      seated.library.forgetReads();
      gate.complete();
      await settle(tester);
      expect(seated.library.noteReads, isEmpty);
      seated.shell.navigator.pop();
      await settle(tester);
      expect(_notesRead(seated), ['training 1×20']);
    });

    inTheList('today: every mounted folder puts up its own import dialog', (
      tester,
      seated,
    ) async {
      final training = await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Winter block');
      final gate = seated.library.importGate = Completer<void>();
      await _import(tester, training, into: 'winter');
      expect(find.byType(AlertDialog), findsNWidgets(2));

      gate.complete();
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(_stack(seated, ShellColumn.list), ['training', 'winter']);
      expect(find.byType(OverlaySnackbarBody), findsOneWidget);
    });
  });

  group('a page whose section is not shown', () {
    inTheList('is gone, and opens anew at its top', (tester, seated) async {
      final before = await seated.openFolder(tester, 'training');
      await _wheel(tester, 400);
      expect(_offset(tester), greaterThan(0));

      unawaited(seated.shell.open(calendarPlace));
      await settle(tester);
      expect(before.mounted, isFalse);
      seated.library.forgetReads();
      seated.library.shareFactsMoved();
      await settle(tester);
      expect(seated.library.folderReads, isEmpty);

      await seated.openFolder(tester, 'training');
      expect(_offset(tester), 0);
      expect(seated.library.folderReads, ['training', 'training']);
    });
  });

  group('All notes under another page', () {
    inTheList('today: it reads at every change, wherever it is covered', (
      tester,
      seated,
    ) async {
      await seated.openAllNotes(tester);
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      seated.library.forgetReads();
      seated.library.retitle('m1', 'February');
      await settle(tester);
      expect(_notesRead(seated), ['all 1×20']);
      await _goBack(tester);

      await _pushOverWindow(tester, seated);
      seated.library.forgetReads();
      seated.library.retitle('m1', 'March');
      await settle(tester);
      expect(_notesRead(seated), ['all 1×20']);
    });

    inTheList('today: it reads each time it is shown again, whatever changed', (
      tester,
      seated,
    ) async {
      await seated.openAllNotes(tester);
      seated.library.forgetReads();
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      await _goBack(tester);
      expect(_notesRead(seated), ['all 1×20']);

      seated.library.forgetReads();
      await _pushOverWindow(tester, seated);
      seated.shell.navigator.pop();
      await settle(tester);
      expect(_notesRead(seated), ['all 1×20']);
    });
  });

  group('deleting the folder that is shown', () {
    Future<void> delete(WidgetTester tester) async {
      await tester.tap(find.byType(FolderOverflowMenu));
      await settle(tester);
      await tester.tap(find.text(l10n.deleteFolder));
      await settle(tester);
      await tester.tap(_id(SemanticsIds.sheetConfirm));
      await settle(tester);
    }

    inTheList('one deeper in the column leaves, and its row with it', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Winter block');
      await delete(tester);

      expect(seated.library.folders, isNot(contains('winter')));
      expect(_stack(seated, ShellColumn.list), ['training']);
      expect(find.widgetWithText(FolderRow, 'Winter block'), findsNothing);
    });

    inTheList('today: a note of it stays open beside the list', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Winter block');
      await _openRow(tester, 'Warm-up');
      await delete(tester);

      expect(_stack(seated, ShellColumn.detail), ['w1']);
      expect(find.byType(OptimizedNoteEditorPage), findsOneWidget);
    });

    inTheList('today: a section\'s own folder stays on screen with its rows, '
        'and still takes a new note', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await delete(tester);

      expect(seated.library.folders, isNot(contains('training')));
      expect(_stack(seated, ShellColumn.list), ['training']);
      expect(find.widgetWithText(NoteRow, 'Session 45'), findsOneWidget);
      await tester.tap(_id(SemanticsIds.createNote));
      await settle(tester);
      expect(find.byType(OptimizedNoteEditorPage), findsOneWidget);
    });

    inTheList('today: one deleted from elsewhere stays on screen', (
      tester,
      seated,
    ) async {
      final training = await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Winter block');
      training.read<OptimizedFolderBloc>().add(
        const DeleteOptimizedFolder(folderId: 'winter', parentId: 'training'),
      );
      await settle(tester);

      expect(_stack(seated, ShellColumn.list), ['training', 'winter']);
      expect(find.widgetWithText(NoteRow, 'Warm-up'), findsOneWidget);
    });
  });

  group('a partner\'s folder that is no longer shared', () {
    Future<void> openHers(WidgetTester tester, SeatedListHarness seated) async {
      seated.library
        ..addFolder('hers', 'Hers', fromPartner: true)
        ..addFolder('plan', 'Plan', parentId: 'hers', fromPartner: true);
      await seated.openFolder(tester, 'hers');
      // Its rows are held back until the partner's look has had its time.
      await tester.pump(const Duration(seconds: 3));
      await _openRow(tester, 'Plan');
      await tester.pump(const Duration(seconds: 3));
    }

    inTheList('today: it stays in its column and says nothing', (
      tester,
      seated,
    ) async {
      await openHers(tester, seated);
      seated.library
        ..partnerTakesBack('plan')
        ..partnerTakesBack('hers');
      await settle(tester);

      expect(_stack(seated, ShellColumn.list), ['hers', 'plan']);
      expect(_bar(tester).title, 'Plan');
      expect(find.byType(OverlaySnackbarBody), findsNothing);
    });

    inTheList(
      seatsRows: false,
      'one over the window closes and says why, the seated one does not',
      (tester, seated) async {
        await openHers(tester, seated);
        expect(_pagesOverWindow(), 1);
        seated.library
          ..partnerTakesBack('plan')
          ..partnerTakesBack('hers');
        await settle(tester);

        expect(_pagesOverWindow(), 0);
        expect(_stack(seated, ShellColumn.list), ['hers']);
        expect(_bar(tester).title, 'Hers');
        expect(
          find.text(
            ShareCopy.sentence(l10n.shareGoneFolder(l10n.sharePartnerFallback)),
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('the menu of the folders above', () {
    Future<void> jump(
      WidgetTester tester, {
      required String from,
      required String to,
    }) async {
      await tester.tap(
        find.descendant(
          of: find.byType(FolderSliverAppBar),
          matching: find.text(from),
        ),
      );
      await settle(tester);
      await tester.tap(find.text(to).last);
      await settle(tester);
    }

    inTheList('today: it puts a second copy of the folder on top', (
      tester,
      seated,
    ) async {
      final training = await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Winter block');
      await _openRow(tester, 'Week 1');
      await jump(tester, from: 'Winter block', to: 'Training');

      expect(_stack(seated, ShellColumn.list), [
        'training',
        'winter',
        'week',
        'training',
      ]);
      expect(training.mounted, isTrue);
      expect(_bar(tester).title, 'Training');
    });

    inTheList('today: its first row leaves the list column for Root', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await jump(tester, from: l10n.folders, to: l10n.folders);

      expect(_stack(seated, ShellColumn.list), isEmpty);
      expect(_stack(seated, ShellColumn.detail), ['root']);
    });

    inTheList(
      seatsRows: false,
      'today: with the app\'s own places it opens the folder over the window',
      (tester, seated) async {
        await seated.openFolder(tester, 'week');
        await jump(tester, from: 'Winter block', to: 'Training');

        expect(_pagesOverWindow(), 1);
        expect(_stack(seated, ShellColumn.list), ['week']);
        expect(_bar(tester).title, 'Training');
      },
    );
  });

  group('the system back', () {
    inTheList('ends a search, then a selection, and leaves the page', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await tester.tap(_id(SemanticsIds.searchOpen));
      await settle(tester);
      expect(find.byType(SearchFieldAppBar), findsOneWidget);
      await _systemBack(tester);
      expect(find.byType(SearchFieldAppBar), findsNothing);
      expect(_bar(tester).title, 'Training');

      await _selectFirstNote(tester);
      expect(find.byType(SelectionAppBar), findsOneWidget);
      await _systemBack(tester);
      expect(find.byType(SelectionAppBar), findsNothing);
      expect(_stack(seated, ShellColumn.list), ['training']);
    });

    inTheList('ends a search in All notes', (tester, seated) async {
      await seated.openAllNotes(tester);
      await tester.tap(find.byTooltip(l10n.searchAll));
      await settle(tester);
      expect(find.byType(SearchFieldAppBar), findsOneWidget);
      await _systemBack(tester);

      expect(find.byType(SearchFieldAppBar), findsNothing);
      expect(_stack(seated, ShellColumn.list), ['allNotes']);
    });

    inTheList('leaves a section\'s own page where it is', (
      tester,
      seated,
    ) async {
      final page = await seated.openFolder(tester, 'training');
      await _systemBack(tester);

      expect(page.mounted, isTrue);
      expect(_stack(seated, ShellColumn.list), ['training']);
    });

    inTheList('today: one back leaves every folder over the first', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Winter block');
      await _openRow(tester, 'Week 1');
      await _systemBack(tester);

      expect(_stack(seated, ShellColumn.list), ['training']);
    });

    inTheList('today: it ends the search and the selection of a page that is '
        'covered, and leaves the one on top', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await tester.tap(_id(SemanticsIds.searchOpen));
      await settle(tester);
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      await _systemBack(tester);
      expect(find.text('page over'), findsOneWidget);
      await _goBack(tester);
      expect(find.byType(SearchFieldAppBar), findsNothing);

      await _selectFirstNote(tester);
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      await _systemBack(tester);
      expect(find.text('page over'), findsOneWidget);
      await _goBack(tester);
      expect(find.byType(SelectionAppBar), findsNothing);
    });

    inTheList('the shell\'s own back asks the page on top alone: its search '
        'first, then the page', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Winter block');
      await tester.tap(_id(SemanticsIds.searchOpen));
      await settle(tester);

      await _goBack(tester);
      expect(find.byType(SearchFieldAppBar), findsNothing);
      expect(_stack(seated, ShellColumn.list), ['training', 'winter']);
      await _goBack(tester);
      expect(_stack(seated, ShellColumn.list), ['training']);
    });

    inTheList('today: the shell\'s own back does not end the search of a '
        'section\'s own page', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await tester.tap(_id(SemanticsIds.searchOpen));
      await settle(tester);

      expect(await AppNavigator.goBack(), isFalse);
      await settle(tester);
      expect(find.byType(SearchFieldAppBar), findsOneWidget);
    });
  });

  group('two seats', () {
    /// The page beside the list, a folder's browser too.
    Future<Element> openBeside(
      WidgetTester tester,
      SeatedListHarness seated,
      String folderId,
    ) async {
      final page = seated.folderPage(folderId);
      unawaited(
        seated.shell.open(
          SeatedListHarness.notePlace('beside', folderId: folderId),
          page: page,
        ),
      );
      await settle(tester);
      return tester.element(find.byWidget(page));
    }

    inTheList('have a folder bloc and a note bloc each', (
      tester,
      seated,
    ) async {
      final list = await seated.openFolder(tester, 'training');
      final beside = await openBeside(tester, seated, 'training');

      expect(
        list.read<OptimizedFolderBloc>(),
        isNot(same(beside.read<OptimizedFolderBloc>())),
      );
      expect(
        list.read<OptimizedNoteBloc>(),
        isNot(same(beside.read<OptimizedNoteBloc>())),
      );
    });

    inTheList('show a note and a folder made through either', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      final beside = await openBeside(tester, seated, 'training');
      beside.read<OptimizedNoteBloc>().add(
        const CreateOptimizedNote(
          folderId: 'training',
          title: 'Fresh note',
          content: '',
        ),
      );
      beside.read<OptimizedFolderBloc>().add(
        const CreateOptimizedFolder(name: 'Fresh folder', parentId: 'training'),
      );
      await settle(tester);

      expect(find.widgetWithText(NoteRow, 'Fresh note'), findsNWidgets(2));
      expect(find.widgetWithText(FolderRow, 'Fresh folder'), findsNWidgets(2));
    });

    inTheList('All notes shows a note made in the other', (
      tester,
      seated,
    ) async {
      await seated.openAllNotes(tester);
      final beside = await openBeside(tester, seated, 'money');
      seated.library.forgetReads();
      beside.read<OptimizedNoteBloc>().add(
        const CreateOptimizedNote(
          folderId: 'money',
          title: 'Fresh note',
          content: '',
        ),
      );
      await settle(tester);

      expect(find.widgetWithText(NoteRow, 'Fresh note'), findsNWidgets(2));
      expect(
        _notesRead(seated).where((read) => read.startsWith('all')),
        hasLength(1),
      );
    });

    inTheList('a list in the other section\'s folder reads nothing for it', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      final beside = await openBeside(tester, seated, 'money');
      seated.library.forgetReads();
      beside.read<OptimizedNoteBloc>().add(
        const CreateOptimizedNote(
          folderId: 'money',
          title: 'Fresh note',
          content: '',
        ),
      );
      await settle(tester);

      expect(_notesRead(seated).toSet(), {'money 1×20'});
    });
  });

  group('search', () {
    Future<void> search(WidgetTester tester, String query) async {
      await tester.tap(_id(SemanticsIds.searchOpen));
      await settle(tester);
      await tester.enterText(_searchField, query);
      await settle(tester);
    }

    inTheList('finds a note in the folder and below it, with the keys in its '
        'field', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await tester.tap(_id(SemanticsIds.searchOpen));
      await settle(tester);
      expect(_searchHasKeys(tester), isTrue);

      await tester.enterText(_searchField, 'warm');
      await settle(tester);
      expect(find.widgetWithText(SearchResultRow, 'Warm-up'), findsOneWidget);
      expect(find.byType(SearchResultRow), findsOneWidget);
    });

    inTheList('finds a note in All notes', (tester, seated) async {
      await seated.openAllNotes(tester);
      await tester.tap(find.byTooltip(l10n.searchAll));
      await settle(tester);
      await tester.enterText(_searchField, 'january');
      await settle(tester);

      expect(find.widgetWithText(SearchResultRow, 'January'), findsOneWidget);
    });

    inTheList('today: Escape does nothing to it', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await search(tester, 'warm');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      expect(find.byType(SearchFieldAppBar), findsOneWidget);
      expect(find.byType(SearchResultRow), findsOneWidget);
      expect(_searchHasKeys(tester), isTrue);
    });

    inTheList('today: it stays open behind the hit it opened, which keeps its '
        'old title when the note gets another', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await search(tester, 'warm');
      seated.library.forgetReads();
      await tester.tap(find.byType(SearchResultRow));
      await settle(tester);

      expect(_stack(seated, ShellColumn.detail), ['w1']);
      expect(find.byType(SearchResultRow), findsOneWidget);
      expect(_searchHasKeys(tester), isFalse);

      seated.library.retitle('w1', 'Warm-up, longer');
      await settle(tester);
      expect(find.widgetWithText(SearchResultRow, 'Warm-up'), findsOneWidget);
    });

    inTheList('lets the keys go under a page over it, and is run again when '
        'that leaves', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await search(tester, 'warm');

      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      seated.library.retitle('w1', 'Warm-up, longer');
      await _goBack(tester);
      expect(_searchHasKeys(tester), isFalse);
      expect(
        find.widgetWithText(SearchResultRow, 'Warm-up, longer'),
        findsOneWidget,
      );
    });
  });

  group('the keys', () {
    inTheList('today: no page has them after it opened from the sidebar', (
      tester,
      seated,
    ) async {
      for (final open in [
        () => seated.openFolder(tester, 'training'),
        () => seated.openAllNotes(tester),
      ]) {
        final page = await open();
        expect(_hasKeys(page), isFalse);
      }
    });

    inTheList('a click on a note gives them to the list\'s page and not to a '
        'row or the note', (tester, seated) async {
      final page = await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Session 45');

      expect(_hasKeys(page), isTrue);
      expect(FocusManager.instance.primaryFocus, same(FocusScope.of(page)));
    });

    inTheList('today: a click on a folder gives them to neither folder', (
      tester,
      seated,
    ) async {
      final page = await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Winter block');

      expect(_hasKeys(page), isFalse);
      expect(_hasKeys(tester.element(find.byType(NoteRow))), isFalse);
    });
  });

  group('selecting', () {
    inTheList('stays over a list read again', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await _selectFirstNote(tester);
      seated.library.retitle('s44', 'Renamed');
      await settle(tester);

      expect(find.widgetWithText(NoteRow, 'Renamed'), findsOneWidget);
      expect(_selected(tester), 1);
    });

    inTheList('today: still counts a note that another device deleted', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _selectFirstNote(tester);
      seated.library.removeNote('s45');
      await settle(tester);

      expect(find.widgetWithText(NoteRow, 'Session 45'), findsNothing);
      expect(_selected(tester), 1);
    });

    inTheList('makes a click pick a row and open nothing', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _selectFirstNote(tester);
      await _openRow(tester, 'Session 43');

      expect(_selected(tester), 2);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
      expect(_pagesOverWindow(), 0);
    });

    inTheList('stays while the page is covered in its column', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _selectFirstNote(tester);
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      await _goBack(tester);

      expect(_selected(tester), 1);
    });

    inTheList('a mouse drags a row by its handle', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await _selectFirstNote(tester);
      await _dragByHandle(tester);

      expect(seated.library.reorders.written.single.take(3).toList(), [
        's44',
        's43',
        's45',
      ]);
    });
  });

  group('a mouse', () {
    inTheList('held on a row opens its actions', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      final press = await tester.startGesture(
        tester.getCenter(find.byType(NoteRow).first),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await press.up();
      await settle(tester);

      expect(_id(SemanticsIds.rowActionSelect), findsOneWidget);
    });

    inTheList('today: its second button does nothing on a row', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await tester.tap(
        find.byType(NoteRow).first,
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);

      expect(_id(SemanticsIds.rowActionSelect), findsNothing);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
    });
  });

  group('the next notes', () {
    inTheList('come under a wheel, 20 at a time', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      seated.library.forgetReads();
      for (var i = 0; i < 8; i++) {
        await _wheel(tester, 400);
      }

      expect(_notesRead(seated), ['training 2×20', 'training 3×20']);
      expect(find.widgetWithText(NoteRow, 'Session 1'), findsOneWidget);
    });

    testWidgets('today: never come in a window tall enough for the first 20', (
      tester,
    ) async {
      final seated = SeatedListHarness();
      await seated.pump(tester, surface: const Size(1280, 1500));
      await seated.openFolder(tester, 'training');
      seated.library.forgetReads();
      await _wheel(tester, 400);

      expect(find.byType(NoteRow), findsNWidgets(20));
      expect(seated.library.noteReads, isEmpty);
    });
  });
}

Finder _id(String identifier) => find.bySemanticsIdentifier(identifier);

/// The pages of [column], bottom first: a note or folder by its id, any other
/// by its kind, one nothing can rebuild as `root`.
List<String> _stack(SeatedListHarness seated, ShellColumn column) => [
  for (final entry in seated.controller.stackOf(column))
    if (entry.destination case final place?)
      place.noteId ?? place.folderId ?? place.kind.name
    else
      'root',
];

/// The note lists asked for, as folder, page × size.
List<String> _notesRead(SeatedListHarness seated) => [
  for (final read in seated.library.noteReads)
    '${read.folderId ?? 'all'} ${read.page}×${read.pageSize}',
];

/// The page routes over the window, which is one itself.
int _pagesOverWindow() => AppNavigator.routeObserver.pageRoutes.length - 1;

FolderSliverAppBar _bar(WidgetTester tester) =>
    tester.widget<FolderSliverAppBar>(find.byType(FolderSliverAppBar));

double _barHeight(WidgetTester tester) => tester
    .renderObject<RenderSliver>(find.byType(FolderSliverAppBar))
    .geometry!
    .paintExtent;

NoteRow _firstNote(WidgetTester tester) =>
    tester.widget<NoteRow>(find.byType(NoteRow).first);

int _selected(WidgetTester tester) =>
    tester.widget<SelectionAppBar>(find.byType(SelectionAppBar)).count;

double _offset(WidgetTester tester) => tester
    .widget<CustomScrollView>(find.byType(CustomScrollView))
    .controller!
    .offset;

final Finder _searchField = find.descendant(
  of: find.byType(SearchFieldAppBar),
  matching: find.byType(TextField),
);

bool _searchHasKeys(WidgetTester tester) => tester
    .state<EditableTextState>(
      find.descendant(of: _searchField, matching: find.byType(EditableText)),
    )
    .widget
    .focusNode
    .hasFocus;

/// Whether [page], or anything on it, has the keys.
bool _hasKeys(Element page) => FocusScope.of(page).hasFocus;

/// Clicks the row called [name], a folder's or a note's.
Future<void> _openRow(WidgetTester tester, String name) async {
  final row = find.ancestor(
    of: find.text(name),
    matching: find.byWidgetPredicate(
      (widget) => widget is FolderRow || widget is NoteRow,
    ),
  );
  await tester.tap(row, kind: PointerDeviceKind.mouse);
  await SeatedListHarness.settle(tester);
}

Future<void> _selectFirstNote(WidgetTester tester) async {
  await tester.longPress(find.byType(NoteRow).first);
  await SeatedListHarness.settle(tester);
  final select = _id(SemanticsIds.rowActionSelect);
  await tester.ensureVisible(select);
  await tester.tap(select);
  await SeatedListHarness.settle(tester);
}

/// Drags the first note down past two others by its handle, with a mouse.
Future<void> _dragByHandle(WidgetTester tester) async {
  final drag = await tester.startGesture(
    tester.getCenter(_id(SemanticsIds.browserDragHandle(3))),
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

Future<void> _pull(WidgetTester tester, PointerDeviceKind kind) async {
  await tester.drag(
    find.byType(CustomScrollView),
    const Offset(0, 300),
    kind: kind,
  );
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

Future<void> _import(
  WidgetTester tester,
  Element from, {
  required String into,
}) async {
  from.read<ImportExportBloc>().add(
    ImportFileRequested(filePath: 'new.md', targetFolderId: into),
  );
  await SeatedListHarness.settle(tester);
}

Future<void> _pushOverWindow(
  WidgetTester tester,
  SeatedListHarness seated,
) async {
  unawaited(
    seated.shell.navigator.push(
      MaterialPageRoute<void>(builder: (_) => const StubPage('over')),
    ),
  );
  await SeatedListHarness.settle(tester);
}

/// The way back of a menu or of the mouse.
Future<void> _goBack(WidgetTester tester) async {
  await AppNavigator.goBack();
  await SeatedListHarness.settle(tester);
}

/// The way back as the system asks for it, which reaches the home route.
Future<void> _systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await SeatedListHarness.settle(tester);
}
