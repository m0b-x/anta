import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/import_export/import_export_event.dart';
import 'package:anta/bloc/import_export/import_export_state.dart';
import 'package:anta/bloc/optimized_folder/optimized_folder_bloc.dart';
import 'package:anta/bloc/optimized_folder/optimized_folder_event.dart';
import 'package:anta/bloc/optimized_note/optimized_note_bloc.dart';
import 'package:anta/bloc/optimized_note/optimized_note_event.dart';
import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/export_format.dart';
import 'package:anta/pages/all_notes_page.dart';
import 'package:anta/pages/optimized_folder_content_page.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/utils/share_copy.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/folder_overflow_menu.dart';
import 'package:anta/widgets/folder_row.dart';
import 'package:anta/widgets/folder_sliver_app_bar.dart';
import 'package:anta/widgets/list_column_body.dart';
import 'package:anta/widgets/note_row.dart';
import 'package:anta/widgets/overlay_snackbar.dart';
import 'package:anta/widgets/search_field_app_bar.dart';
import 'package:anta/widgets/search_surface.dart';
import 'package:anta/widgets/toolbar_title.dart';
import 'package:anta/widgets/unified_app_bars.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'support/seated_list_harness.dart';
import 'support/shell_harness.dart';

/// What the folder browser and the note lists do in the Mac's list column. A
/// case that starts with "today:" pins a gap: the change that closes it turns
/// the case round.
void main() {
  final l10n = AppLocalizationsEn();
  const settle = SeatedListHarness.settle;

  /// A case at the window's usual size and at its smallest.
  void inTheList(
    String description,
    Future<void> Function(WidgetTester tester, SeatedListHarness seated) body, {
    bool seatsNotes = true,
  }) {
    for (final surface in const [Size(1280, 800), Size(700, 480)]) {
      testWidgets(
        '$description (${surface.width.round()} × ${surface.height.round()})',
        (tester) async {
          final seated = SeatedListHarness(seatsNotes: seatsNotes);
          await seated.pump(tester, surface: surface);
          await body(tester, seated);
        },
      );
    }
  }

  group('mounting', () {
    final pages =
        <String, Future<Element> Function(SeatedListHarness, WidgetTester)>{
          'Root': (seated, tester) => seated.openRoot(tester),
          'a folder with subfolders and notes': (seated, tester) =>
              seated.openFolder(tester, 'training'),
          'All notes': (seated, tester) => seated.openAllNotes(tester),
          'Recent': (seated, tester) => seated.openRecent(tester),
        };
    for (final MapEntry(key: name, value: open) in pages.entries) {
      inTheList('$name stands in the list column, the detail beside it empty', (
        tester,
        seated,
      ) async {
        final page = await open(seated, tester);

        expect(ShellSeat.of(page)!.seat.column, ShellColumn.list);
        expect(
          find.descendant(
            of: _id(SemanticsIds.shellList),
            matching: find.byWidget(page.widget),
          ),
          findsOneWidget,
        );
        expect(
          tester.getSize(_id(SemanticsIds.shellList)).width,
          ShellMetrics.listWidth,
        );
        expect(_id(SemanticsIds.shellDetail), findsOneWidget);
        expect(_id(SemanticsIds.shellContent), findsNothing);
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

    inTheList('Root is there from the start, without the two rows the sidebar '
        'has', (tester, seated) async {
      expect(_stack(seated, ShellColumn.list), ['root']);
      expect(find.byType(FolderRow), findsNWidgets(2));
      expect(_id(SemanticsIds.drawerAllNotes), findsNothing);
      expect(_id(SemanticsIds.drawerRecent), findsNothing);
      // The smaller window keeps its sidebar away.
      final sidebar = find.byType(AppSidebar).evaluate().length;
      expect(_id(SemanticsIds.sidebarAllNotes), findsNWidgets(sidebar));
      expect(find.text(l10n.allNotes), findsNWidgets(sidebar));
    });

    inTheList('a folder reads its rows once as it opens, in the order it was '
        'left in', (tester, seated) async {
      seated.library.addFolder('autumn', 'Autumn block', parentId: 'training');
      seated.library.folders.update(
        'training',
        (folder) => folder.copyWith(
          noteSortOrder: NotesSortOrder.titleAsc.name,
          subfolderSortOrder: FoldersSortOrder.nameDesc.name,
        ),
      );
      seated.library.forgetReads();
      await seated.openFolder(tester, 'training');

      expect(seated.library.folderReads, ['training']);
      expect(_notesRead(seated), ['training 1×20']);
      expect(seated.library.noteReads.single.sort, NotesSortOrder.titleAsc);
      expect(
        [
          for (final row in tester.widgetList<FolderRow>(
            find.byType(FolderRow),
          ))
            row.folder.id,
        ],
        ['winter', 'autumn'],
      );
    });

    inTheList('All notes reads 20 notes and Recent 50', (tester, seated) async {
      seated.library.forgetReads();
      await seated.openAllNotes(tester);
      await seated.openRecent(tester);

      expect(_notesRead(seated), ['all 1×20', 'all 1×50']);
    });
  });

  group('chrome', () {
    inTheList('a page has one toolbar, which stays as it is under a wheel, and '
        'nothing of the phone\'s', (tester, seated) async {
      for (final open in [
        seated.openRoot,
        (WidgetTester tester) => seated.openFolder(tester, 'training'),
        seated.openAllNotes,
        seated.openRecent,
      ]) {
        final page = await open(tester);
        final scaffold = tester.widget<Scaffold>(
          find.descendant(
            of: find.byWidget(page.widget),
            matching: find.byType(Scaffold),
          ),
        );
        expect(scaffold.backgroundColor, Theme.of(page).colorScheme.rowGroup);
        expect(scaffold.drawer, isNull);
        expect(scaffold.bottomNavigationBar, isNull);
        expect(scaffold.floatingActionButton, isNull);
        expect(find.byType(FolderSliverAppBar), findsNothing);
        expect(find.byType(RefreshIndicator), findsOneWidget);
        expect(_id(SemanticsIds.navMenu), findsNothing);
        expect(_id(SemanticsIds.navBack), findsNothing);

        final bar = find.byType(UnifiedAppBar);
        final atRest = tester.getRect(bar);
        expect(atRest.height, AppBarMetrics.toolbarHeight);
        expect(atRest.top, 0);
        await _wheel(tester, 400);
        expect(tester.getRect(bar), atRest);
      }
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
      await seated.openFolder(tester, 'winter');
      expect(_id(SemanticsIds.shellListBack), findsNothing);
      await _openRow(tester, 'Week 1');
      expect(_id(SemanticsIds.navBack), findsNothing);

      await tester.tap(_id(SemanticsIds.shellListBack));
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['winter']);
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

    inTheList('a mouse asks for a fresh list by More, which has no Settings', (
      tester,
      seated,
    ) async {
      Future<void> refresh() async {
        seated.library.forgetReads();
        await tester.tap(find.byIcon(Icons.more_vert));
        await settle(tester);
        expect(find.text(l10n.settings), findsNothing);
        await tester.tap(_id(SemanticsIds.listMenuRefresh));
        await settle(tester);
      }

      // Not announced, so nothing but a read can show it.
      seated.library.addFolder('autumn', 'Autumn', parentId: 'training');
      await seated.openFolder(tester, 'training');
      seated.library.addFolder('spring', 'Spring', parentId: 'training');
      await refresh();
      expect(seated.library.folderReads, ['training']);
      expect(_notesRead(seated), ['training 1×20']);
      expect(find.widgetWithText(FolderRow, 'Spring'), findsOneWidget);

      await seated.openRoot(tester);
      seated.library.addFolder('garden', 'Garden');
      await refresh();
      expect(seated.library.folderReads, [null]);
      expect(find.widgetWithText(FolderRow, 'Garden'), findsOneWidget);

      await seated.openAllNotes(tester);
      await refresh();
      expect(_notesRead(seated), ['all 1×20']);
      await seated.openRecent(tester);
      await refresh();
      expect(_notesRead(seated), ['all 1×50']);
    });

    inTheList('its switches are read when a page over the window leaves', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      expect(_firstNote(tester).showPreview, isTrue);
      seated.library.forgetReads();

      await _pushOverWindow(tester, seated);
      seated.settings[SettingsKeys.showNotePreview] = 'false';
      seated.shell.navigator.pop();
      await settle(tester);
      expect(_firstNote(tester).showPreview, isFalse);
      expect(seated.library.folderReads, isEmpty);
      expect(seated.library.noteReads, isEmpty);
    });
  });

  group('a click on a row, with rows that open in the columns', () {
    inTheList('a folder of the sidebar\'s two levels is a section, whatever '
        'list it is opened from', (tester, seated) async {
      for (final (row, id) in [
        ('Training', 'training'),
        ('Winter block', 'winter'),
      ]) {
        await _openRow(tester, row);
        expect(_stack(seated, ShellColumn.list), [id]);
        expect(
          seated.controller.section,
          SeatedListHarness.folderPlace(id).isSamePlaceAs,
        );
        expect(_stack(seated, ShellColumn.detail), isEmpty);
        expect(_pagesOverWindow(), 0);
      }
    });

    inTheList('a folder below those opens deeper in the list, which is not '
        'read again when it leaves', (tester, seated) async {
      await seated.openFolder(tester, 'winter');
      seated.library.forgetReads();
      await _openRow(tester, 'Week 1');
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
      expect(_pagesOverWindow(), 0);
      expect(seated.library.folderReads, ['week']);

      seated.library.forgetReads();
      await _goBack(tester);
      expect(_stack(seated, ShellColumn.list), ['winter']);
      expect(seated.library.folderReads, isEmpty);
      expect(seated.library.noteReads, isEmpty);
    });

    inTheList('a folder clicked twice, or asked for while it is open, stays '
        'the page it is', (tester, seated) async {
      final winter = await seated.openFolder(tester, 'winter');
      final row = tester.getCenter(find.byType(FolderRow));
      await tester.tapAt(row, kind: PointerDeviceKind.mouse);
      await tester.tapAt(row, kind: PointerDeviceKind.mouse);
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      final week = tester.element(find.byType(OptimizedFolderContentPage));

      seated.library.forgetReads();
      await _toFolder(tester, week, 'week', 'Week 1');
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      expect(week.mounted, isTrue);

      // The section's own takes the list back to its first page.
      await _toFolder(tester, week, 'winter', 'Winter block');
      expect(_stack(seated, ShellColumn.list), ['winter']);
      expect(winter.mounted, isTrue);
      expect(seated.library.folderReads, isEmpty);
    });

    inTheList('a pick made while a folder is on its way wins', (
      tester,
      seated,
    ) async {
      final root = await seated.openRoot(tester);
      unawaited(
        AppNavigator.toFolder(root, folderId: 'training', title: 'Training'),
      );
      unawaited(seated.shell.open(calendarPlace));
      await settle(tester);

      expect(seated.controller.section, calendarPlace);
    });

    inTheList('of two folders the one clicked last opens, whichever is read '
        'first', (tester, seated) async {
      for (final slow in ['training', 'money']) {
        final root = await seated.openRoot(tester);
        final gate = seated.library.ancestorGates[slow] = Completer<void>();
        unawaited(
          AppNavigator.toFolder(root, folderId: 'training', title: 'Training'),
        );
        unawaited(
          AppNavigator.toFolder(root, folderId: 'money', title: 'Money'),
        );
        await settle(tester);
        final early = _stack(seated, ShellColumn.list);
        expect(early, [slow == 'money' ? 'root' : 'money']);
        gate.complete();
        await settle(tester);

        expect(_stack(seated, ShellColumn.list), ['money']);
      }
    });

    inTheList('a folder on its way stays away from under what was opened '
        'meanwhile', (tester, seated) async {
      final root = await seated.openRoot(tester);
      final gate = seated.library.ancestorGates['money'] = Completer<void>();
      for (final ask in [AppNavigator.toFolder, AppNavigator.popToFolder]) {
        unawaited(ask(root, folderId: 'money', title: 'Money'));
        unawaited(
          showDialog<void>(
            context: root,
            builder: (_) => const AlertDialog(content: Text('dialog')),
          ),
        );
        await settle(tester);
      }
      gate.complete();
      await settle(tester);

      expect(find.text('dialog'), findsNWidgets(2));
      expect(_stack(seated, ShellColumn.list), ['root']);
      expect(_pagesOverWindow(), 0);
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

    inTheList('no further note clicked has the list read again', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Session 45');
      seated.library.forgetReads();
      await _openRow(tester, 'Session 44');
      expect(_stack(seated, ShellColumn.detail), ['s44']);
      expect(seated.library.folderReads, isEmpty);
      expect(seated.library.noteReads, isEmpty);

      await seated.openAllNotes(tester);
      await _openRow(tester, 'January');
      seated.library.forgetReads();
      await _openRow(tester, 'Warm-up');
      expect(seated.library.noteReads, isEmpty);
    });

    inTheList('what changes beside the list shows in it, with no page left', (
      tester,
      seated,
    ) async {
      for (final open in [
        () => seated.openFolder(tester, 'money'),
        () => seated.openAllNotes(tester),
      ]) {
        final list = await open();
        await _openRow(tester, 'January');
        seated.library.retitle('m1', 'February');
        await settle(tester);
        expect(find.widgetWithText(NoteRow, 'February'), findsOneWidget);

        list.read<OptimizedNoteBloc>().add(
          const CreateOptimizedNote(
            folderId: 'money',
            title: 'Fresh note',
            content: '',
          ),
        );
        await settle(tester);
        expect(find.widgetWithText(NoteRow, 'Fresh note'), findsOneWidget);
        seated.library.retitle('m1', 'January');
        await settle(tester);
      }

      await seated.openFolder(tester, 'money');
      await _openRow(tester, 'January');
      seated.library.moveNote('m1', to: 'training');
      await settle(tester);
      expect(find.widgetWithText(NoteRow, 'January'), findsNothing);
      expect(_stack(seated, ShellColumn.detail), ['m1']);
    });

    inTheList('a click on the note that is open reads nothing', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Session 45');
      final editor = tester.element(find.byType(OptimizedNoteEditorPage));
      seated.library.forgetReads();
      await _openRow(tester, 'Session 45');

      expect(editor.mounted, isTrue);
      expect(seated.library.folderReads, isEmpty);
      expect(seated.library.noteReads, isEmpty);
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

    inTheList('a note that takes itself away has the list read nothing', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Session 45');
      seated.library.forgetReads();
      AppNavigator.pop(tester.element(find.byType(OptimizedNoteEditorPage)));
      await settle(tester);

      expect(_stack(seated, ShellColumn.detail), isEmpty);
      expect(seated.library.folderReads, isEmpty);
      expect(seated.library.noteReads, isEmpty);
    });
  });

  group('a click on a note, with the app\'s own places', () {
    inTheList(
      seatsNotes: false,
      'today: it is a page over the window; the list beneath reads nothing '
      'when it leaves, and shows what it changed',
      (tester, seated) async {
        await seated.openFolder(tester, 'training');
        seated.library.forgetReads();
        await _openRow(tester, 'Session 45');
        expect(_pagesOverWindow(), 1);
        expect(_stack(seated, ShellColumn.detail), isEmpty);
        seated.shell.navigator.pop();
        await settle(tester);
        expect(seated.library.folderReads, isEmpty);
        expect(seated.library.noteReads, isEmpty);

        await _openRow(tester, 'Session 45');
        seated.library.retitle('s45', 'Renamed');
        await settle(tester);
        seated.shell.navigator.pop();
        await settle(tester);
        expect(find.widgetWithText(NoteRow, 'Renamed'), findsOneWidget);
      },
    );

    inTheList(
      seatsNotes: false,
      'today: All notes under it reads once when it leaves, and only what '
      'changed meanwhile',
      (tester, seated) async {
        await seated.openAllNotes(tester);
        await _openRow(tester, 'January');
        seated.library.forgetReads();
        seated.shell.navigator.pop();
        await settle(tester);
        expect(seated.library.noteReads, isEmpty);

        await _openRow(tester, 'January');
        seated.library.retitle('m1', 'February');
        await settle(tester);
        expect(seated.library.noteReads, isEmpty);
        seated.shell.navigator.pop();
        await settle(tester);
        expect(_notesRead(seated), ['all 1×20']);
        expect(find.widgetWithText(NoteRow, 'February'), findsOneWidget);
      },
    );
  });

  group('a folder below the sidebar\'s levels, asked for where no notes list '
      'is', () {
    /// Calendar with a note's stub over it, which this answers.
    Future<Element> openNoteOverCalendar(
      WidgetTester tester,
      SeatedListHarness seated,
    ) async {
      unawaited(seated.shell.open(calendarPlace));
      await settle(tester);
      unawaited(
        seated.shell.open(
          SeatedListHarness.notePlace('d1', folderId: 'week'),
          page: const StubPage('note'),
        ),
      );
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), isEmpty);
      expect(_stack(seated, ShellColumn.detail), ['calendar', 'd1']);
      return tester.element(find.text('page note'));
    }

    inTheList('brings its section and the folders between, with the way back '
        'up that road', (tester, seated) async {
      seated.library.addFolder('monday', 'Monday', parentId: 'week');
      for (final ask in [AppNavigator.popToFolder, AppNavigator.toFolder]) {
        final note = await openNoteOverCalendar(tester, seated);
        unawaited(ask(note, folderId: 'monday', title: 'Monday'));
        await settle(tester);

        expect(_stack(seated, ShellColumn.list), ['winter', 'week', 'monday']);
        expect(_stack(seated, ShellColumn.detail), isEmpty);
        expect(seated.controller.section?.folderId, 'winter');
        expect(_bar(tester).title, 'Monday');
        for (final left in [
          ['winter', 'week'],
          ['winter'],
        ]) {
          await _goBack(tester);
          expect(_stack(seated, ShellColumn.list), left);
        }
        expect(find.widgetWithText(FolderRow, 'Week 1'), findsOneWidget);
      }
    });

    inTheList('is found there by the menu of the folders above, with no copy', (
      tester,
      seated,
    ) async {
      seated.library.addFolder('monday', 'Monday', parentId: 'week');
      final note = await openNoteOverCalendar(tester, seated);
      await _toFolder(tester, note, 'monday', 'Monday');
      await _jump(tester, to: 'Week 1');

      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
    });

    inTheList('waits whole for the page that goes, and stays away whole at '
        'its no', (tester, seated) async {
      for (final mayGo in [false, true]) {
        final note = await openNoteOverCalendar(tester, seated);
        final answer = Completer<bool>();
        var isClean = false;
        PageSeat.of(
          note,
        )!.guard(isClean: () => isClean, ask: (_) => answer.future);
        unawaited(AppNavigator.popToFolder(note, folderId: 'week', title: ''));
        await settle(tester);
        expect(_stack(seated, ShellColumn.list), isEmpty);

        isClean = mayGo;
        answer.complete(mayGo);
        await settle(tester);
        expect(
          _stack(seated, ShellColumn.list),
          mayGo ? ['winter', 'week'] : isEmpty,
        );
        expect(
          _stack(seated, ShellColumn.detail),
          mayGo ? isEmpty : ['calendar', 'd1'],
        );
        isClean = true;
      }
    });
  });

  group('a folder under another page', () {
    inTheList('one covered in its column waits, and reads once when it is '
        'shown again', (tester, seated) async {
      final training = await seated.openFolder(tester, 'training');
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      seated.library.forgetReads();

      // `_loadData`, by what a change of sharing asks for, and `_refreshData`,
      // by an import's end.
      seated.library.shareFactsMoved();
      await settle(tester);
      await _import(tester, training, into: 'training');
      expect(seated.library.folderReads, isEmpty);
      expect(seated.library.noteReads, isEmpty);

      await _goBack(tester);
      expect(seated.library.folderReads, ['training']);
      expect(_notesRead(seated), ['training 1×20']);
      expect(find.widgetWithText(NoteRow, 'new.md'), findsOneWidget);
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

    inTheList('one built covered in its column reads its rows once there and '
        'once more when it is shown', (tester, seated) async {
      seated.library.forgetReads();
      unawaited(
        seated.shell.open(
          SeatedListHarness.folderPlace('training'),
          page: seated.folderPage('training'),
        ),
      );
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      expect(seated.library.folderReads, ['training']);
      expect(_notesRead(seated), ['training 1×20']);

      seated.library.forgetReads();
      await _goBack(tester);
      expect(seated.library.folderReads, ['training']);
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

    inTheList('a move of rows written while it is covered is read when it is '
        'shown', (tester, seated) async {
      seated.library.sortByHand('training');
      await seated.openFolder(tester, 'training');
      await _selectFirstNote(tester);

      var gate = seated.library.reorders.gate = Completer<void>();
      await _dragByHandle(tester);
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      seated.library.forgetReads();
      gate.complete();
      await settle(tester);
      expect(seated.library.noteReads, isEmpty);
      await _goBack(tester);
      expect(_notesRead(seated), ['training 1×20']);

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
  });

  group('an import is answered once', () {
    /// Runs one into [folder] and sees its dialog come and go, and its message.
    Future<void> expectOneAnswer(
      WidgetTester tester,
      SeatedListHarness seated,
      Element from,
      String folder,
    ) async {
      final gate = seated.library.transferGate = Completer<void>();
      await _import(tester, from, into: folder);
      expect(find.byType(AlertDialog), findsOneWidget);

      gate.complete();
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(OverlaySnackbarBody), findsOneWidget);
      expect(from.read<ImportExportBloc>().state, isA<ImportExportInitial>());
    }

    inTheList('over a folder on top of others, which read when they are '
        'shown', (tester, seated) async {
      final winter = await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      seated.library.forgetReads();
      await expectOneAnswer(tester, seated, winter, 'week');
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      expect(find.widgetWithText(NoteRow, 'new.md'), findsOneWidget);
      expect(seated.library.folderReads, ['week']);

      await _goBack(tester);
      expect(seated.library.folderReads, ['week', 'winter']);
    });

    inTheList('over Root, and over All notes and Recent, which show the note', (
      tester,
      seated,
    ) async {
      await expectOneAnswer(
        tester,
        seated,
        await seated.openRoot(tester),
        'money',
      );
      for (final open in [seated.openAllNotes, seated.openRecent]) {
        final page = await open(tester);
        seated.library.removeNote('new.md');
        await settle(tester);
        expect(find.widgetWithText(NoteRow, 'new.md'), findsNothing);
        await expectOneAnswer(tester, seated, page, 'money');
        expect(find.widgetWithText(NoteRow, 'new.md'), findsOneWidget);
      }
    });

    inTheList('over a folder over the window, and among the pages again once '
        'nothing is over them', (tester, seated) async {
      SnackbarArea area() => tester
          .widget<OverlaySnackbarBody>(find.byType(OverlaySnackbarBody))
          .area;
      final training = await seated.openFolder(tester, 'training');
      await _pushOverWindow(tester, seated);
      await _toFolder(tester, training, 'money', 'Money');
      expect(_pagesOverWindow(), 2);
      await expectOneAnswer(tester, seated, training, 'money');
      expect(find.widgetWithText(NoteRow, 'new.md'), findsOneWidget);
      expect(area(), SnackbarArea.window);

      seated.shell.navigator
        ..pop()
        ..pop();
      await settle(tester);
      await expectOneAnswer(tester, seated, training, 'money');
      expect(area(), SnackbarArea.content);
    });

    inTheList('though the list it was asked from goes meanwhile, and the one '
        'shown then has the note', (tester, seated) async {
      final winter = await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      final gate = seated.library.transferGate = Completer<void>();
      await _import(tester, winter, into: 'winter');
      expect(find.byType(AlertDialog), findsOneWidget);
      await seated.library.folderStorage.deleteFolder('week');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['winter']);
      expect(find.byType(AlertDialog), findsOneWidget);

      gate.complete();
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(l10n.importedSummary(0, 1)), findsOneWidget);
      expect(find.widgetWithText(NoteRow, 'new.md'), findsOneWidget);
      expect(_pagesOverWindow(), 0);
    });
  });

  group('an export with no list mounted', () {
    inTheList('is answered once, and one that fails says so', (
      tester,
      seated,
    ) async {
      unawaited(seated.shell.open(calendarPlace));
      await settle(tester);
      final page = tester.element(find.text('page calendar'));
      final bloc = page.read<ImportExportBloc>();
      for (final fails in [false, true]) {
        final gate = seated.library.transferGate = Completer<void>();
        bloc.add(
          ExportNoteRequested(
            metadata: seated.library.notes['m1']!,
            format: ExportFormat.markdown,
          ),
        );
        await settle(tester);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text(l10n.exportingNote), findsOneWidget);

        fails ? gate.completeError('no room') : gate.complete();
        await settle(tester);
        expect(find.byType(AlertDialog), findsNothing);
        // The share sheet is what says that one went well, as on the phone.
        expect(
          find.text('${l10n.noteExportError}: no room'),
          fails ? findsOneWidget : findsNothing,
        );
        expect(bloc.state, isA<ImportExportInitial>());
      }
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
      expect(seated.library.folderReads, ['training']);
    });
  });

  group('All notes under another page', () {
    inTheList('waits with every change, and reads once when it is shown', (
      tester,
      seated,
    ) async {
      await seated.openAllNotes(tester);
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      seated.library.forgetReads();
      for (final title in ['February', 'March']) {
        seated.library.retitle('m1', title);
        await settle(tester);
      }
      expect(seated.library.noteReads, isEmpty);
      await _goBack(tester);
      expect(_notesRead(seated), ['all 1×20']);
      expect(find.widgetWithText(NoteRow, 'March'), findsOneWidget);

      await _pushOverWindow(tester, seated);
      seated.library.forgetReads();
      seated.library.retitle('m1', 'April');
      await settle(tester);
      expect(seated.library.noteReads, isEmpty);
      seated.shell.navigator.pop();
      await settle(tester);
      expect(_notesRead(seated), ['all 1×20']);
      expect(find.widgetWithText(NoteRow, 'April'), findsOneWidget);
    });

    inTheList('reads nothing when it is shown again and nothing changed', (
      tester,
      seated,
    ) async {
      await seated.openAllNotes(tester);
      seated.library.forgetReads();
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      await _goBack(tester);
      await _pushOverWindow(tester, seated);
      seated.shell.navigator.pop();
      await settle(tester);
      expect(seated.library.noteReads, isEmpty);
    });

    inTheList('reads once for a change it is shown right after, whether or not '
        'it owes one already', (tester, seated) async {
      await seated.openAllNotes(tester);
      for (final owes in [false, true]) {
        await _pushOverWindow(tester, seated);
        if (owes) {
          seated.library.retitle('m1', 'February');
          await settle(tester);
        }
        seated.library.forgetReads();
        seated.library.retitle('m1', 'March');
        await tester.pump(const Duration(milliseconds: 10));
        seated.shell.navigator.pop();
        await settle(tester);

        expect(_notesRead(seated), ['all 1×20'], reason: 'owes: $owes');
        expect(find.widgetWithText(NoteRow, 'March'), findsOneWidget);
      }
    });

    inTheList('has its rows when it is shown first, though it was built '
        'there, and so does Recent', (tester, seated) async {
      for (final (place, page) in [
        (allNotesPlace, const AllNotesPage()),
        (recentPlace, const AllNotesPage(mode: AllNotesMode.recent)),
      ]) {
        seated.library.forgetReads();
        unawaited(seated.shell.open(place, page: page));
        seated.shell.cover(const StubPage('above'), from: ShellColumn.list);
        await settle(tester);
        expect(seated.library.noteReads, hasLength(1));

        seated.library.forgetReads();
        unawaited(AppNavigator.goBack());
        await tester.pump();
        await tester.pump();
        expect(find.byType(NoteRow), findsWidgets);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await settle(tester);
        expect(seated.library.noteReads, isEmpty);
      }
    });

    inTheList('is without the notes of a folder that was deleted', (
      tester,
      seated,
    ) async {
      await seated.openAllNotes(tester);
      expect(find.widgetWithText(NoteRow, 'Deload'), findsOneWidget);
      await seated.library.folderStorage.deleteFolder('winter');
      await settle(tester);

      expect(find.widgetWithText(NoteRow, 'January'), findsOneWidget);
      expect(find.widgetWithText(NoteRow, 'Deload'), findsNothing);
    });

    inTheList('hears of what is shared, which no note\'s change tells', (
      tester,
      seated,
    ) async {
      await seated.openAllNotes(tester);
      seated.library
        ..forgetReads()
        ..shareFactsMoved();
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
      await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      await delete(tester);

      expect(seated.library.folders, isNot(contains('week')));
      expect(_stack(seated, ShellColumn.list), ['winter']);
      expect(find.widgetWithText(FolderRow, 'Week 1'), findsNothing);
      expect(find.byType(OverlaySnackbarBody), findsNothing);
    });

    inTheList('today: a note of it stays open beside the list', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      await _openRow(tester, 'Deload');
      await delete(tester);

      expect(_stack(seated, ShellColumn.detail), ['d1']);
      expect(find.byType(OptimizedNoteEditorPage), findsOneWidget);
    });

    inTheList('a section\'s own gives way to Root, here or deleted from '
        'elsewhere', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await delete(tester);
      expect(seated.library.folders, isNot(contains('training')));
      expect(_stack(seated, ShellColumn.list), ['root']);
      expect(seated.controller.section, isNull);
      expect(find.widgetWithText(FolderRow, 'Training'), findsNothing);
      expect(find.widgetWithText(FolderRow, 'Money'), findsOneWidget);

      await seated.openFolder(tester, 'money');
      await seated.library.folderStorage.deleteFolder('money');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['root']);
      expect(find.byType(FolderRow), findsNothing);
      expect(find.byType(OverlaySnackbarBody), findsNothing);
    });

    inTheList('one deeper that is deleted from elsewhere goes back', (
      tester,
      seated,
    ) async {
      final winter = await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      winter.read<OptimizedFolderBloc>().add(
        const DeleteOptimizedFolder(folderId: 'week', parentId: 'winter'),
      );
      await settle(tester);

      expect(_stack(seated, ShellColumn.list), ['winter']);
      expect(winter.mounted, isTrue);
      expect(find.byType(FolderRow), findsNothing);
    });

    inTheList('one goes with the folder it was in, which goes too, and stays '
        'if it had left that', (tester, seated) async {
      await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      await seated.library.folderStorage.deleteFolder('training');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['root']);

      seated.library
        ..addFolder('spring', 'Spring block', parentId: 'money')
        ..addFolder('april', 'April', parentId: 'spring');
      await seated.openFolder(tester, 'spring');
      await _openRow(tester, 'April');
      seated.library.addFolder('april', 'April', parentId: 'money');
      await seated.library.folderStorage.deleteFolder('spring');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['root', 'april']);
      expect(seated.controller.section, isNull);
      expect(_bar(tester).title, 'April');
      await _goBack(tester);
      expect(_stack(seated, ShellColumn.list), ['root']);
      expect(find.widgetWithText(FolderRow, 'Money'), findsOneWidget);
    });

    /// Training with a note's stub beside it, which this answers.
    Future<Element> openNoteBeside(
      WidgetTester tester,
      SeatedListHarness seated,
    ) async {
      await seated.openFolder(tester, 'training');
      unawaited(
        seated.shell.open(
          SeatedListHarness.notePlace('m1', folderId: 'money'),
          page: const StubPage('beside'),
        ),
      );
      await settle(tester);
      return tester.element(find.text('page beside'));
    }

    inTheList('a page beside a section\'s own stays, and so does a pick that '
        'waits for it', (tester, seated) async {
      final note = await openNoteBeside(tester, seated);
      final mayGo = Completer<bool>();
      var isClean = false;
      PageSeat.of(
        note,
      )!.guard(isClean: () => isClean, ask: (_) => mayGo.future);
      unawaited(seated.shell.open(calendarPlace));
      await settle(tester);
      await seated.library.folderStorage.deleteFolder('training');
      await settle(tester);

      expect(_stack(seated, ShellColumn.list), ['root']);
      expect(_stack(seated, ShellColumn.detail), ['m1']);
      expect(note.mounted, isTrue);
      expect(
        seated.controller.path.map((place) => place?.folderId),
        isNot(contains('training')),
      );

      isClean = true;
      mayGo.complete(true);
      await settle(tester);
      expect(seated.controller.section, calendarPlace);
      expect(_stack(seated, ShellColumn.list), isEmpty);
    });

    inTheList('a pick made as it goes stays', (tester, seated) async {
      for (final framesBetween in [0, 1]) {
        await seated.openFolder(tester, 'training');
        await seated.library.folderStorage.deleteFolder('training');
        for (var i = 0; i < framesBetween; i++) {
          await tester.pump();
        }
        unawaited(seated.shell.open(calendarPlace));
        await settle(tester);

        expect(seated.controller.section, calendarPlace);
        expect(_stack(seated, ShellColumn.list), isEmpty);
        expect(_stack(seated, ShellColumn.detail), ['calendar']);
        seated.library.addFolder('training', 'Training');
      }
    });

    inTheList('a section\'s own goes under a page over the window too, and '
        'Root has its rows when it is shown', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await _pushOverWindow(tester, seated);
      seated.library.forgetReads();
      await seated.library.folderStorage.deleteFolder('training');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['root']);
      expect(seated.library.folderReads, [null]);

      seated.shell.navigator.pop();
      await tester.pump();
      await tester.pump();
      expect(find.widgetWithText(FolderRow, 'Money'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await settle(tester);
      expect(find.widgetWithText(FolderRow, 'Money'), findsOneWidget);
    });
  });

  group('a folder that stands while it changes', () {
    inTheList('shows a name it got elsewhere, covered or not', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'winter');
      seated.library.renameFolder('winter', 'Spring block');
      await settle(tester);
      expect(_bar(tester).title, 'Spring block');

      await _openRow(tester, 'Week 1');
      seated.library.renameFolder('winter', 'Summer block');
      await settle(tester);
      await _goBack(tester);
      expect(_bar(tester).title, 'Summer block');
    });

    inTheList('shows where it was moved to, and has no path where the sidebar '
        'lists it', (tester, seated) async {
      seated.library.addFolder('spring', 'Spring block', parentId: 'money');
      await seated.openFolder(tester, 'winter');
      expect(find.byType(FolderPathLine), findsNothing);
      await _openRow(tester, 'Week 1');
      expect(_path(tester), ['Training', 'Winter block']);

      seated.library.moveFolder('week', to: 'spring');
      await settle(tester);
      expect(_path(tester), ['Money', 'Spring block']);
      seated.library.moveFolder('week', to: 'money');
      await settle(tester);
      expect(find.byType(FolderPathLine), findsNothing);
    });

    inTheList('its path follows a new name of a folder above, given here or '
        'elsewhere, and a move of one', (tester, seated) async {
      await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      seated.library.renameFolder('training', 'Strength');
      await settle(tester);
      expect(_path(tester), ['Strength', 'Winter block']);

      seated.library.renameFolder('winter', 'Spring block', remote: false);
      await settle(tester);
      expect(_path(tester), ['Strength', 'Spring block']);

      seated.library.moveFolder('winter', to: 'money');
      await settle(tester);
      expect(_path(tester), ['Money', 'Spring block']);
    });

    inTheList('shows the last of two changes, whichever is read last', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      for (final gates in [
        seated.library.folderGates,
        seated.library.ancestorGates,
      ]) {
        final slow = gates['week'] = Completer<void>();
        seated.library
          ..renameFolder('week', 'Early week')
          ..renameFolder('winter', 'Early block');
        await settle(tester);
        gates.clear();
        seated.library
          ..renameFolder('week', 'Late week')
          ..renameFolder('winter', 'Late block');
        await settle(tester);
        slow.complete();
        await settle(tester);
        expect(_bar(tester).title, 'Late week');
        expect(_path(tester), ['Training', 'Late block']);
      }
    });

    inTheList('keeps the name it got while an older read of it was out', (
      tester,
      seated,
    ) async {
      final library = seated.library;
      for (final (name, read) in [
        ('Spring block', () => seated.openFolder(tester, 'winter')),
        (
          'Summer block',
          () async {
            library.shareFactsMoved();
            await settle(tester);
          },
        ),
      ]) {
        final slow = library.folderGates['winter'] = Completer<void>();
        await read();
        library.folderGates.clear();
        library.renameFolder('winter', name);
        await settle(tester);
        expect(_bar(tester).title, name);
        slow.complete();
        await settle(tester);
        expect(_bar(tester).title, name);
      }
    });

    inTheList('has its rows in the usual order where its sort cannot be read, '
        'and reads them again', (tester, seated) async {
      seated.library.unreadable.add('money');
      await seated.openFolder(tester, 'money');
      expect(find.widgetWithText(NoteRow, 'January'), findsOneWidget);
      expect(seated.library.noteReads.last.sort, NotesSortOrder.updatedDesc);

      seated.library.retitle('m1', 'February');
      await settle(tester);
      expect(find.widgetWithText(NoteRow, 'February'), findsOneWidget);
    });
  });

  group('a folder that is moved while it is open', () {
    Element pageOf(String id) => find
        .byWidgetPredicate(
          (widget) =>
              widget is OptimizedFolderContentPage && widget.folderId == id,
          skipOffstage: false,
        )
        .evaluate()
        .single;

    /// Winter block with Week 1 over it and a note beside them, by the rows.
    Future<Element> openWeek(
      WidgetTester tester,
      SeatedListHarness seated,
    ) async {
      await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      await _openRow(tester, 'Deload');
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      return pageOf('week');
    }

    for (final (remote, whose) in [(true, 'a sync'), (false, 'the person')]) {
      inTheList('by $whose from below the two levels to the top is a section, '
          'with the note beside it', (tester, seated) async {
        final page = await openWeek(tester, seated);
        final note = seated.controller.stackOf(ShellColumn.detail).single;
        seated.library.moveFolder('week', to: null, remote: remote);
        await settle(tester);

        expect(_stack(seated, ShellColumn.list), ['week']);
        expect(seated.controller.stackOf(ShellColumn.detail), [same(note)]);
        expect(page.mounted, isTrue);
        expect(find.byType(FolderPathLine), findsNothing);
        expect(_id(SemanticsIds.shellListBack), findsNothing);
        expect(seated.controller.section?.folderId, 'week');
        expect(seated.controller.path.map((place) => place?.folderId), [
          'week',
          'week',
        ]);
        expect(tester.takeException(), isNull);
      });

      inTheList('by $whose as a section below another lies over what it is in '
          'now, which has its rows on the way back', (tester, seated) async {
        await seated.openFolder(tester, 'money');
        final page = pageOf('money');
        seated.library.moveFolder('money', to: 'week', remote: remote);
        await settle(tester);

        expect(_stack(seated, ShellColumn.list), ['winter', 'week', 'money']);
        expect(page.mounted, isTrue);
        expect(_path(tester), ['Training', 'Winter block', 'Week 1']);
        expect(seated.controller.section?.folderId, 'winter');
        await _goBack(tester);
        expect(_bar(tester).title, 'Week 1');
        expect(find.widgetWithText(FolderRow, 'Money'), findsOneWidget);
        expect(find.widgetWithText(NoteRow, 'Deload'), findsOneWidget);
        await _goBack(tester);
        expect(find.widgetWithText(FolderRow, 'Week 1'), findsOneWidget);
      });

      inTheList('by $whose with the one it is in takes that one\'s place, '
          'nearer the top or further from it', (tester, seated) async {
        seated.library.addFolder('spring', 'Spring block', parentId: 'money');
        final page = await openWeek(tester, seated);
        final winter = pageOf('winter');
        seated.library.moveFolder('winter', to: 'spring', remote: remote);
        await settle(tester);
        expect(_stack(seated, ShellColumn.list), ['spring', 'winter', 'week']);
        expect(winter.mounted, isTrue);
        expect(_path(tester), ['Money', 'Spring block', 'Winter block']);

        seated.library.moveFolder('winter', to: null, remote: remote);
        await settle(tester);
        expect(_stack(seated, ShellColumn.list), ['week']);
        expect(winter.mounted, isFalse);
        expect(page.mounted, isTrue);
        expect(find.byType(FolderPathLine), findsNothing);
      });
    }

    testWidgets('has the sidebar\'s row that is its own then', (tester) async {
      final seated = SeatedListHarness();
      await seated.pump(tester);
      await openWeek(tester, seated);
      bool isSelected(String id) =>
          tester
              .getSemantics(_id(SemanticsIds.sidebarFolder(id)))
              .getSemanticsData()
              .flagsCollection
              .isSelected ==
          Tristate.isTrue;
      expect(isSelected('winter'), isTrue);

      seated.library.moveFolder('week', to: null);
      await settle(tester);
      expect((isSelected('week'), isSelected('winter')), (true, false));
      seated.library.moveFolder('week', to: 'money');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['week']);
      expect(isSelected('week'), isTrue, reason: 'Money is unfolded for it');

      // Below the two levels, and under a page that is not in it.
      seated.library.addFolder('monday', 'Monday', parentId: 'winter');
      await _toFolder(tester, pageOf('week'), 'monday', 'Monday');
      expect(_stack(seated, ShellColumn.list), ['week', 'monday']);
      seated.library.moveFolder('week', to: 'winter');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['winter', 'week', 'monday']);
      expect(isSelected('winter'), isTrue);
    });

    inTheList('stays as it was scrolled, with what is selected in it', (
      tester,
      seated,
    ) async {
      seated.library
        ..addFolder('spring', 'Spring block', parentId: 'money')
        ..addFolder('march', 'March', parentId: 'spring');
      await seated.openFolder(tester, 'training');
      await _selectFirstNote(tester);
      await _wheel(tester, 300);
      final scrolled = _offset(tester);
      expect(scrolled, greaterThan(0));
      for (final (to, stack) in [
        ('march', ['spring', 'march', 'training']),
        ('money', ['training']),
        ('spring', ['spring', 'training']),
        (null, ['training']),
      ]) {
        seated.library.moveFolder('training', to: to);
        await settle(tester);
        expect(_stack(seated, ShellColumn.list), stack);
        expect(_offset(tester), scrolled);
        expect(_selected(tester), 1);
      }
    });

    inTheList('goes back where it was by its Undo', (tester, seated) async {
      final page = await openWeek(tester, seated);
      await tester.tap(find.byType(FolderOverflowMenu));
      await settle(tester);
      await tester.tap(find.text(l10n.moveToFolder));
      await settle(tester);
      while (_id(SemanticsIds.folderPickerRow('money')).evaluate().isEmpty) {
        await tester.tap(_id(SemanticsIds.folderPickerUp));
        await settle(tester);
      }
      await tester.tap(_id(SemanticsIds.folderPickerRow('money')));
      await settle(tester);
      await tester.tap(_id(SemanticsIds.folderPickerConfirm));
      await settle(tester);
      expect(seated.library.acts, ['move week money']);
      expect(_stack(seated, ShellColumn.list), ['week']);

      await tester.tap(find.text(l10n.undo));
      await settle(tester);
      expect(seated.library.acts, ['move week money', 'move week winter']);
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      expect(_path(tester), ['Training', 'Winter block']);
      expect(page.mounted, isTrue);
    });

    inTheList('leaves the note that is typed in beside it its words, its caret '
        'and the keys', (tester, seated) async {
      await openWeek(tester, seated);
      unawaited(
        seated.shell.open(
          SeatedListHarness.notePlace('w1', folderId: 'winter'),
          page: const Scaffold(body: TextField(maxLines: null)),
        ),
      );
      await settle(tester);
      final field = find.byType(EditableText);
      await tester.tap(field);
      await tester.enterText(field, 'squat, bench');
      final typed = tester.state<EditableTextState>(field);
      typed.widget.controller.selection = const TextSelection.collapsed(
        offset: 5,
      );
      for (final to in [null, 'money', 'winter']) {
        seated.library.moveFolder('week', to: to);
        await settle(tester);
        expect(tester.state(field), same(typed));
        expect(typed.widget.controller.text, 'squat, bench');
        expect(typed.widget.controller.selection.baseOffset, 5);
        expect(typed.widget.focusNode.hasPrimaryFocus, isTrue);
      }
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      expect(_stack(seated, ShellColumn.detail), ['w1']);
    });

    inTheList('leaves a pick waiting that waits for the note\'s guard, and is '
        'asked nothing itself', (tester, seated) async {
      for (final mayGo in [false, true]) {
        await openWeek(tester, seated);
        unawaited(
          seated.shell.open(
            SeatedListHarness.notePlace('w1', folderId: 'winter'),
            page: const StubPage('beside'),
          ),
        );
        await settle(tester);
        final asked = <LeaveReason>[];
        final answer = Completer<bool>();
        var isClean = false;
        PageSeat.of(tester.element(find.text('page beside')))!.guard(
          isClean: () => isClean,
          ask: (reason) {
            asked.add(reason);
            return answer.future;
          },
        );
        unawaited(seated.shell.open(calendarPlace));
        await settle(tester);
        seated.library.moveFolder('week', to: null);
        await settle(tester);
        expect(_stack(seated, ShellColumn.list), ['week']);
        expect(_stack(seated, ShellColumn.detail), ['w1']);
        expect(asked, [LeaveReason.section]);

        isClean = mayGo;
        answer.complete(mayGo);
        await settle(tester);
        expect(
          seated.controller.section!.isSamePlaceAs(
            mayGo ? calendarPlace : SeatedListHarness.folderPlace('week'),
          ),
          isTrue,
        );
        isClean = true;
        seated.library.moveFolder('week', to: 'winter');
      }
    });

    inTheList('calls off no folder that was clicked before', (
      tester,
      seated,
    ) async {
      seated.library.addFolder('monday', 'Monday', parentId: 'week');
      await openWeek(tester, seated);
      final slow = seated.library.ancestorGates['monday'] = Completer<void>();
      await _openRow(tester, 'Monday');
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      seated.library.moveFolder('winter', to: null);
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['week']);
      slow.complete();
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['week', 'monday']);
    });

    inTheList('stays over All notes', (tester, seated) async {
      final all = await seated.openAllNotes(tester);
      await _toFolder(tester, all, 'week', 'Week 1');
      for (final to in ['money', null, 'winter']) {
        seated.library.moveFolder('week', to: to);
        await settle(tester);
        expect(_stack(seated, ShellColumn.list), ['allNotes', 'week']);
      }
    });

    inTheList('stays where it lies over another folder than its own until it '
        'is moved', (tester, seated) async {
      final money = await seated.openFolder(tester, 'money');
      await _toFolder(tester, money, 'week', 'Week 1');
      seated.library.renameFolder('week', 'Week one');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['money', 'week']);
      seated.library.moveFolder('winter', to: 'money');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
    });

    inTheList('stays in one that is being deleted, and where the ones above '
        'cannot be read, until the next change', (tester, seated) async {
      await openWeek(tester, seated);
      seated.library.moveFolder('week', to: 'gone');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);

      seated.library
        ..addFolder('gone', 'Back again', parentId: 'money')
        ..renameFolder('gone', 'Back again');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['gone', 'week']);

      seated.library.ancestorGates['week'] = Completer()
        ..future.ignore()
        ..completeError(StateError('not read'));
      seated.library.moveFolder('week', to: 'money');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['gone', 'week']);
      seated.library
        ..ancestorGates.clear()
        ..renameFolder('money', 'Cash');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['week']);
    });

    inTheList('under another page takes its place too, with that one still '
        'over it', (tester, seated) async {
      final winter = await seated.openFolder(tester, 'winter');
      await _toFolder(tester, winter, 'week', 'Week 1');
      seated.library
        ..addFolder('spring', 'Spring block', parentId: 'money')
        ..ancestorGates['week'] = Completer<void>()
        ..moveFolder('winter', to: 'spring');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['spring', 'winter', 'week']);
      expect(winter.mounted, isTrue);
      await _goBack(tester);
      expect(_stack(seated, ShellColumn.list), ['spring', 'winter']);
      expect(_path(tester), ['Money', 'Spring block']);
    });

    inTheList('a second time before the first was read lies where the second '
        'has it', (tester, seated) async {
      seated.library
        ..addFolder('spring', 'Spring block', parentId: 'money')
        ..addFolder('march', 'March', parentId: 'spring');
      await openWeek(tester, seated);
      final first = seated.library.ancestorGates['week'] = Completer<void>();
      seated.library.moveFolder('week', to: null);
      await settle(tester);

      seated.library.ancestorGates.remove('week');
      final second = seated.library.folderGates['week'] = Completer<void>();
      seated.library.moveFolder('week', to: 'march');
      await settle(tester);
      first.complete();
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      second.complete();
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['spring', 'march', 'week']);
    });

    inTheList('before it was read for the first time lies where it is now', (
      tester,
      seated,
    ) async {
      final gate = seated.library.folderGates['money'] = Completer<void>();
      await seated.openFolder(tester, 'money');
      seated.library.moveFolder('money', to: 'winter');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['money']);
      gate.complete();
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['winter', 'money']);
    });

    inTheList('and renamed by the same merge has both', (tester, seated) async {
      await openWeek(tester, seated);
      seated.library
        ..renameFolder('week', 'Week one')
        ..moveFolder('week', to: 'money');
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['week']);
      expect(_bar(tester).title, 'Week one');
    });

    for (final when in ['after', 'before']) {
      inTheList('out of a section that is deleted $when it is one itself', (
        tester,
        seated,
      ) async {
        final page = await openWeek(tester, seated);
        final library = seated.library;
        Future<void> delete() => library.folderStorage.deleteFolder('winter');
        void move() => library.moveFolder('week', to: null);
        if (when == 'after') {
          move();
          await delete();
        } else {
          // Out of it already, as a merge writes all before it tells of any.
          final week = library.folders.remove('week')!;
          await delete();
          library.folders['week'] = week;
          move();
        }
        await settle(tester);
        expect(_stack(seated, ShellColumn.list), ['week']);
        expect(page.mounted, isTrue);
      });
    }

    inTheList('stays over another folder\'s list while its path is read and a '
        'third one is moved', (tester, seated) async {
      seated.library.addFolder('spring', 'Spring block');
      final money = await seated.openFolder(tester, 'money');
      await _toFolder(tester, money, 'week', 'Week 1');
      final gate = seated.library.ancestorGates['week'] = Completer<void>();
      seated.library.renameFolder('week', 'Week one');
      await settle(tester);
      seated.library.moveFolder('spring', to: 'money');
      await settle(tester);
      gate.complete();
      await settle(tester);
      expect(_bar(tester).title, 'Week one');
      expect(_stack(seated, ShellColumn.list), ['money', 'week']);
    });

    inTheList('takes it under a page over the window too', (
      tester,
      seated,
    ) async {
      await openWeek(tester, seated);
      await _pushOverWindow(tester, seated);
      seated.library.moveFolder('week', to: null);
      await settle(tester);
      expect(_stack(seated, ShellColumn.list), ['week']);
      expect(_pagesOverWindow(), 1);
    });
  });

  group('a partner\'s folder that is no longer shared', () {
    Future<void> openHers(WidgetTester tester, SeatedListHarness seated) async {
      seated.library
        ..addFolder('hers', 'Hers', fromPartner: true)
        ..addFolder('plan', 'Plan', parentId: 'hers', fromPartner: true)
        ..addFolder('first', 'Day one', parentId: 'plan', fromPartner: true);
      await seated.openFolder(tester, 'plan');
      // Its rows are held back until the partner's look has had its time.
      await tester.pump(const Duration(seconds: 3));
      await _openRow(tester, 'Day one');
      await tester.pump(const Duration(seconds: 3));
      expect(_stack(seated, ShellColumn.list), ['plan', 'first']);
    }

    void expectSaidWhyOnce() {
      expect(find.byType(OverlaySnackbarBody), findsOneWidget);
      expect(
        find.text(
          ShareCopy.sentence(l10n.shareGoneFolder(l10n.sharePartnerFallback)),
        ),
        findsOneWidget,
      );
    }

    inTheList('goes back when it is deeper, and says why', (
      tester,
      seated,
    ) async {
      await openHers(tester, seated);
      seated.library.partnerTakesBack('first');
      await settle(tester);

      expect(_stack(seated, ShellColumn.list), ['plan']);
      expectSaidWhyOnce();
    });

    inTheList('gives way to Root with all that was hers, said once', (
      tester,
      seated,
    ) async {
      await openHers(tester, seated);
      seated.library
        ..partnerTakesBack('first')
        ..partnerTakesBack('plan')
        ..partnerTakesBack('hers');
      await settle(tester);

      expect(_stack(seated, ShellColumn.list), ['root']);
      expectSaidWhyOnce();
    });

    inTheList('closes over the window too, with the seated ones, said once', (
      tester,
      seated,
    ) async {
      await openHers(tester, seated);
      await _pushOverWindow(tester, seated);
      await _toFolder(
        tester,
        tester.element(find.text('page over')),
        'hers',
        'Hers',
      );
      await tester.pump(const Duration(seconds: 3));
      expect(_pagesOverWindow(), 2);
      seated.library
        ..partnerTakesBack('first')
        ..partnerTakesBack('plan')
        ..partnerTakesBack('hers');
      await settle(tester);

      expect(_pagesOverWindow(), 1);
      expect(find.text('page over'), findsOneWidget);
      expect(_stack(seated, ShellColumn.list), ['root']);
      expectSaidWhyOnce();
    });
  });

  group('the menu of the folders above', () {
    /// Winter block with Week 1 over it and two more folders over that, and a
    /// note beside them. Answers the first two pages.
    Future<(Element, Element)> openDeep(
      WidgetTester tester,
      SeatedListHarness seated,
    ) async {
      seated.library
        ..addFolder('monday', 'Monday', parentId: 'week')
        ..addFolder('morning', 'Morning', parentId: 'monday');
      final winter = await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      final week = tester.element(find.byType(OptimizedFolderContentPage));
      await _openRow(tester, 'Deload');
      await _openRow(tester, 'Monday');
      await _openRow(tester, 'Morning');
      expect(_stack(seated, ShellColumn.list), [
        'winter',
        'week',
        'monday',
        'morning',
      ]);
      seated.library.forgetReads();
      return (winter, week);
    }

    inTheList('goes back to a folder that lies beneath', (
      tester,
      seated,
    ) async {
      final (_, week) = await openDeep(tester, seated);
      await _jump(tester, to: 'Week 1');

      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      expect(_stack(seated, ShellColumn.detail), ['d1']);
      expect(week.mounted, isTrue);
      expect(_bar(tester).title, 'Week 1');
      expect(seated.library.folderReads, isEmpty);
    });

    inTheList('selects a section: the one that is, back at its first page, or '
        'another', (tester, seated) async {
      final (winter, _) = await openDeep(tester, seated);
      await _jump(tester, to: 'Winter block');
      expect(_stack(seated, ShellColumn.list), ['winter']);
      expect(winter.mounted, isTrue);

      await _openRow(tester, 'Week 1');
      await _jump(tester, to: 'Training');
      expect(_stack(seated, ShellColumn.list), ['training']);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
      expect(_pagesOverWindow(), 0);
    });

    inTheList('selects Root by its first row', (tester, seated) async {
      await openDeep(tester, seated);
      await _jump(tester, to: l10n.folders);

      expect(_stack(seated, ShellColumn.list), ['root']);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
    });

    inTheList('puts a folder that is not beneath in the place of the page it '
        'is on', (tester, seated) async {
      seated.library.addFolder('monday', 'Monday', parentId: 'week');
      final all = await seated.openAllNotes(tester);
      await _toFolder(tester, all, 'monday', 'Monday');
      expect(_stack(seated, ShellColumn.list), ['allNotes', 'monday']);
      await _jump(tester, to: 'Week 1');

      expect(_stack(seated, ShellColumn.list), ['allNotes', 'week']);
    });

    inTheList(
      seatsNotes: false,
      'is not the only way back: a note over the window opens its folder in '
      'the column',
      (tester, seated) async {
        final all = await seated.openAllNotes(tester);
        for (final (note, inList) in [
          ('Session 45', ['training']),
          ('Deload', ['allNotes', 'week']),
        ]) {
          if (!all.mounted) await seated.openAllNotes(tester);
          seated.library.retitle(note == 'Deload' ? 'd1' : 's45', note);
          await settle(tester);
          await tester.scrollUntilVisible(
            find.text(note),
            200,
            scrollable: find.byType(Scrollable).last,
          );
          await _openRow(tester, note);
          expect(_pagesOverWindow(), 1);
          unawaited(
            AppNavigator.popToFolder(
              tester.element(find.byType(OptimizedNoteEditorPage)),
              folderId: inList.last,
              title: '',
            ),
          );
          await settle(tester);
          expect(_pagesOverWindow(), 0);
          expect(_stack(seated, ShellColumn.list), inList);
        }
      },
    );
  });

  group('the system back', () {
    inTheList('ends a search, then a selection, and leaves the page', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await SeatedListHarness.openSearch(tester);
      expect(find.byType(SearchFieldAppBar), findsOneWidget);
      await _systemBack(tester);
      expect(find.byType(SearchFieldAppBar), findsNothing);
      expect(_bar(tester).title, 'Training');

      await _selectFirstNote(tester);
      expect(_selected(tester), 1);
      await _systemBack(tester);
      expect(_selected(tester), isNull);
      expect(_stack(seated, ShellColumn.list), ['training']);
    });

    inTheList('ends a search in All notes', (tester, seated) async {
      await seated.openAllNotes(tester);
      await SeatedListHarness.openSearch(tester);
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

    inTheList('leaves one folder at a time', (tester, seated) async {
      seated.library.addFolder('monday', 'Monday', parentId: 'week');
      await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      await _openRow(tester, 'Monday');
      for (final left in [
        ['winter', 'week'],
        ['winter'],
        ['winter'],
      ]) {
        await _systemBack(tester);
        expect(_stack(seated, ShellColumn.list), left);
      }
    });

    inTheList('leaves the folder on top, and the one beneath keeps its search '
        'and its selection', (tester, seated) async {
      final winter = await seated.openFolder(tester, 'winter');
      await SeatedListHarness.openSearch(tester);
      await _toFolder(tester, winter, 'week', 'Week 1');
      expect(find.byType(SearchFieldAppBar), findsNothing);
      await _systemBack(tester);
      expect(_stack(seated, ShellColumn.list), ['winter']);
      expect(find.byType(SearchFieldAppBar), findsOneWidget);
      await _systemBack(tester);

      await _selectFirstNote(tester);
      await _toFolder(tester, winter, 'week', 'Week 1');
      await _systemBack(tester);
      expect(_stack(seated, ShellColumn.list), ['winter']);
      expect(_selected(tester), 1);
    });

    inTheList('leaves the search of All notes alone under a folder', (
      tester,
      seated,
    ) async {
      final all = await seated.openAllNotes(tester);
      await SeatedListHarness.openSearch(tester);
      await _toFolder(tester, all, 'week', 'Week 1');
      await _systemBack(tester);
      expect(_stack(seated, ShellColumn.list), ['allNotes']);
      expect(find.byType(SearchFieldAppBar), findsOneWidget);
    });

    inTheList('the shell\'s own back asks the page on top alone: its search '
        'first, then the page', (tester, seated) async {
      await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      await SeatedListHarness.openSearch(tester);

      await _goBack(tester);
      expect(find.byType(SearchFieldAppBar), findsNothing);
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      await _goBack(tester);
      expect(_stack(seated, ShellColumn.list), ['winter']);
    });

    inTheList('today: the shell\'s own back does not end the search of a '
        'section\'s own page', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await SeatedListHarness.openSearch(tester);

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
      await SeatedListHarness.openSearch(tester);
      await tester.enterText(_searchField, query);
      await settle(tester);
    }

    inTheList('finds a note in the folder and below it, with the keys in its '
        'field', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await SeatedListHarness.openSearch(tester);
      expect(_searchHasKeys(tester), isTrue);

      await tester.enterText(_searchField, 'warm');
      await settle(tester);
      expect(find.widgetWithText(SearchResultRow, 'Warm-up'), findsOneWidget);
      expect(find.byType(SearchResultRow), findsOneWidget);
    });

    inTheList('finds a note in All notes', (tester, seated) async {
      await seated.openAllNotes(tester);
      await SeatedListHarness.openSearch(tester);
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
    /// The list's own node, around its rows.
    FocusNode ofTheRows(WidgetTester tester) =>
        Focus.of(tester.element(find.byType(CustomScrollView)));

    inTheList('are the list\'s as it opens from the sidebar, where nothing '
        'else has them', (tester, seated) async {
      for (final open in [
        () => seated.openFolder(tester, 'training'),
        () => seated.openAllNotes(tester),
      ]) {
        final page = await open();
        expect(_hasKeys(page), isTrue);
        expect(ofTheRows(tester).hasPrimaryFocus, isTrue);
      }
    });

    inTheList('a click on a note gives them to the list and not to a row or '
        'the note', (tester, seated) async {
      final page = await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Session 45');

      expect(_hasKeys(page), isTrue);
      expect(ofTheRows(tester).hasPrimaryFocus, isTrue);
    });

    inTheList('a click on a folder gives them to the list it opens', (
      tester,
      seated,
    ) async {
      final page = await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');

      expect(_hasKeys(page), isFalse);
      expect(ofTheRows(tester).hasPrimaryFocus, isTrue);
      expect(_hasKeys(tester.element(find.byType(NoteRow))), isTrue);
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

    inTheList('counts a note no more that another device deleted, and ends '
        'with the last one', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await _selectFirstNote(tester);
      await _openRow(tester, 'Session 43');
      seated.library.removeNote('s45');
      await settle(tester);
      expect(find.widgetWithText(NoteRow, 'Session 45'), findsNothing);
      expect(_selected(tester), 1);

      seated.library.moveNote('s43', to: 'money');
      await settle(tester);
      expect(_selected(tester), isNull);
      await _openRow(tester, 'Session 42');
      expect(_stack(seated, ShellColumn.detail), ['s42']);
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

    inTheList('leaves the list where it was scrolled to, both ways, and the '
        'path over it', (tester, seated) async {
      for (var i = 0; i < 30; i++) {
        seated.library.addNote('x$i', 'Extra $i', folderId: 'week');
      }
      await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      final list = tester.getRect(find.byType(CustomScrollView));
      await _wheel(tester, 300);
      expect(_offset(tester), 300);
      // Not the first: a wheel leaves that one half under the path.
      final whole = find.byType(NoteRow).at(2);
      await SeatedListHarness.selectRow(tester, whole);
      expect(_offset(tester), 300);
      expect(_path(tester), ['Training', 'Winter block']);
      expect(tester.getRect(find.byType(CustomScrollView)).top, list.top);

      await _wheel(tester, -200);
      await _systemBack(tester);
      expect(_selected(tester), isNull);
      expect(_offset(tester), 100);

      await SeatedListHarness.selectRow(tester, whole);
      await _wheel(tester, 80);
      await _systemBack(tester);
      expect(_offset(tester), 180);
    });

    inTheList('a mouse drags a row by its handle', (tester, seated) async {
      seated.library.sortByHand('training');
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
    inTheList('held on a row does nothing until it is let go, which opens the '
        'row', (tester, seated) async {
      await seated.openFolder(tester, 'winter');
      for (final (row, column, before, after) in [
        (NoteRow, ShellColumn.detail, <String>[], ['w1']),
        (FolderRow, ShellColumn.list, ['winter'], ['winter', 'week']),
      ]) {
        final press = await tester.startGesture(
          tester.getCenter(find.byType(row)),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump(kLongPressTimeout * 2);
        await settle(tester);

        expect(_id(SemanticsIds.rowActionSelect), findsNothing);
        expect(_selected(tester), isNull);
        expect(_stack(seated, column), before);
        await press.up();
        await settle(tester);
        expect(_stack(seated, column), after);
      }
    });

    inTheList('opens a row\'s actions by its second button, and not the row', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await SeatedListHarness.openRowMenu(tester, find.byType(NoteRow).first);

      expect(_id(SemanticsIds.rowActionSelect), findsOneWidget);
      expect(_selected(tester), isNull);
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

    testWidgets('come by themselves in a window tall enough for those there, '
        'until it is full', (tester) async {
      final seated = SeatedListHarness();
      await seated.pump(tester, surface: const Size(1280, 1500));
      seated.library.forgetReads();
      await seated.openFolder(tester, 'training');
      expect(_notesRead(seated), ['training 1×20', 'training 2×20']);

      seated.library.forgetReads();
      await seated.openAllNotes(tester);
      expect(_notesRead(seated), ['all 1×20', 'all 2×20']);
    });

    testWidgets('come as the window grows, until nothing is left', (
      tester,
    ) async {
      final seated = SeatedListHarness();
      await seated.pump(tester);
      seated.library.forgetReads();
      await seated.openFolder(tester, 'training');
      expect(_notesRead(seated), ['training 1×20']);

      tester.view.physicalSize = const Size(1280, 4000);
      await settle(tester);
      expect(_notesRead(seated), [
        'training 1×20',
        'training 2×20',
        'training 3×20',
      ]);
      expect(find.byType(NoteRow), findsNWidgets(45));
      await settle(tester);
      expect(seated.library.noteReads, hasLength(3));
    });

    testWidgets('are asked for once where the read fails, and again as the '
        'window changes', (tester) async {
      final seated = SeatedListHarness();
      await seated.pump(tester, surface: const Size(1280, 1500));
      for (final (open, name) in [
        ((tester) => seated.openFolder(tester, 'training'), 'training'),
        (seated.openAllNotes, 'all'),
      ]) {
        seated.library
          ..failsNextPages = true
          ..forgetReads();
        await open(tester);
        await settle(tester);
        expect(_notesRead(seated), ['$name 1×20', '$name 2×20']);

        seated.library.failsNextPages = false;
        tester.view.physicalSize = Size(1280, name == 'all' ? 1500 : 1510);
        await settle(tester);
        expect(_notesRead(seated).last, '$name 2×20');
        expect(seated.library.noteReads, hasLength(3));
        expect(find.byType(NoteRow).evaluate().length, greaterThan(20));
      }
    });

    testWidgets('are asked for again by Refresh where their read failed, and '
        'not without end', (tester) async {
      final seated = SeatedListHarness();
      await seated.pump(tester, surface: const Size(1280, 1500));
      for (final (open, name) in [
        ((tester) => seated.openFolder(tester, 'training'), 'training'),
        (seated.openAllNotes, 'all'),
      ]) {
        seated.library.failsNextPages = true;
        await open(tester);
        for (final fails in [true, false]) {
          seated.library
            ..failsNextPages = fails
            ..forgetReads();
          await tester.tap(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.byIcon(Icons.more_vert),
            ),
          );
          await settle(tester);
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.listMenuRefresh),
          );
          await settle(tester);
          expect(_notesRead(seated), contains('$name 1×20'));
          expect(_notesRead(seated).last, '$name 2×20');
          expect(
            find.byType(NoteRow).evaluate().length,
            fails ? 20 : greaterThan(20),
            reason: name,
          );

          seated.library.forgetReads();
          await settle(tester);
          expect(seated.library.noteReads, isEmpty);
        }
      }
    });

    testWidgets('are asked for again where the list was read anew while they '
        'were on their way', (tester) async {
      final seated = SeatedListHarness();
      final late = seated.library.nextPageGate = Completer<void>();
      await seated.pump(tester, surface: const Size(1280, 1500));
      await seated.openFolder(tester, 'training');
      expect(find.byType(NoteRow), findsNWidgets(20));

      seated.library
        ..nextPageGate = null
        ..forgetReads()
        ..retitle('s45', 'Renamed');
      await settle(tester);
      expect(_notesRead(seated), ['training 1×20', 'training 2×20']);
      late.complete();
      await settle(tester);
      expect(_notesRead(seated), ['training 1×20', 'training 2×20']);
      expect(find.byType(NoteRow).evaluate().length, greaterThan(20));
      final position = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!
          .position;
      expect(position.maxScrollExtent, greaterThan(0));
    });

    testWidgets('are not read under another page as the window grows, but when '
        'the list is shown again', (tester) async {
      final seated = SeatedListHarness();
      await seated.pump(tester);
      for (final (open, name) in [
        ((tester) => seated.openFolder(tester, 'training'), 'training'),
        (seated.openAllNotes, 'all'),
      ]) {
        for (final (cover, uncover, how) in [
          (
            () async => seated.shell.cover(
              const StubPage('in it'),
              from: ShellColumn.list,
            ),
            () => _goBack(tester),
            'in its column',
          ),
          (
            () => _pushOverWindow(tester, seated),
            () async => seated.shell.navigator.pop(),
            'over the window',
          ),
        ]) {
          tester.view.physicalSize = const Size(1280, 800);
          await settle(tester);
          await seated.openRoot(tester);
          await open(tester);
          await cover();
          await settle(tester);
          seated.library.forgetReads();
          tester.view.physicalSize = const Size(1280, 1500);
          await settle(tester);
          expect(seated.library.noteReads, isEmpty, reason: '$name, $how');

          await uncover();
          await settle(tester);
          expect(_notesRead(seated), ['$name 2×20'], reason: how);
        }
      }
    });
  });

  group('the order of Root', () {
    List<String> shown(WidgetTester tester) => [
      for (final row in tester.widgetList<FolderRow>(find.byType(FolderRow)))
        row.folder.name,
    ];

    inTheList('is kept while another section is shown, and is stored nowhere', (
      tester,
      seated,
    ) async {
      await seated.openRoot(tester);
      expect(shown(tester), ['Money', 'Training']);
      final stored = {...seated.settings};
      await _sortFromZ(tester);
      expect(shown(tester), ['Training', 'Money']);

      await seated.openAllNotes(tester);
      expect(find.byType(FolderRow), findsNothing);
      await seated.openRoot(tester);
      expect(shown(tester), ['Training', 'Money']);
      expect(seated.settings, stored);
    });

    testWidgets('is the usual one when the app is started again', (
      tester,
    ) async {
      final before = SeatedListHarness();
      await before.pump(tester);
      await before.openRoot(tester);
      await _sortFromZ(tester);
      expect(shown(tester), ['Training', 'Money']);

      await tester.pumpWidget(const SizedBox());
      await GetIt.I.reset();
      final after = SeatedListHarness();
      await after.pump(tester);
      expect(shown(tester), ['Money', 'Training']);
    });

    /// The order Root's next page opens in.
    Future<FoldersSortOrder> kept(
      WidgetTester tester,
      SeatedListHarness seated,
    ) async {
      await seated.openAllNotes(tester);
      seated.library.folderSorts.clear();
      await seated.openRoot(tester);
      return seated.library.folderSorts.first;
    }

    inTheList('is the person\'s own once they ask for it, when its rows have a '
        'handle, and stays that through a drag that was not written', (
      tester,
      seated,
    ) async {
      seated.library
        ..placeFolder('training', 100)
        ..placeFolder('money', 200);
      final handles = find.byIcon(Icons.drag_handle);
      await seated.openRoot(tester);
      expect(shown(tester), ['Money', 'Training']);
      expect(handles, findsNothing);
      await _sortFolders(tester, SemanticsIds.browserSortFolderCustom);
      expect(shown(tester), ['Training', 'Money']);
      expect(handles, findsNWidgets(2));
      expect(await kept(tester, seated), FoldersSortOrder.positionAsc);
      expect(shown(tester), ['Training', 'Money']);

      final reorders = seated.library.reorders;
      await _dragByHandle(tester, row: FolderRow);
      expect(reorders.written, hasLength(1));
      expect(shown(tester), ['Money', 'Training']);
      final gate = reorders.gate = Completer<void>();
      await _dragByHandle(tester, row: FolderRow);
      expect(shown(tester), ['Training', 'Money']);
      gate.completeError(StateError('not written'));
      await settle(tester);
      expect(shown(tester), ['Money', 'Training']);
      expect(await kept(tester, seated), FoldersSortOrder.positionAsc);
    });

    inTheList('is not put back by a page of Root that is gone, over the one '
        'given since', (tester, seated) async {
      await seated.openRoot(tester);
      await _sortFolders(tester, SemanticsIds.browserSortFolderCustom);
      final gate = seated.library.reorders.gate = Completer<void>();
      await _dragByHandle(tester, row: FolderRow);
      expect(await kept(tester, seated), FoldersSortOrder.positionAsc);
      await _sortFromZ(tester);

      gate.completeError(StateError('not written'));
      await settle(tester);
      expect(await kept(tester, seated), FoldersSortOrder.nameDesc);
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

ToolbarTitle _bar(WidgetTester tester) =>
    tester.widget<ToolbarTitle>(find.byType(ToolbarTitle));

/// The names in the line under the toolbar.
List<String> _path(WidgetTester tester) =>
    tester.widget<FolderPathLine>(find.byType(FolderPathLine)).names;

NoteRow _firstNote(WidgetTester tester) =>
    tester.widget<NoteRow>(find.byType(NoteRow).first);

/// How many rows are picked, null for no selection.
int? _selected(WidgetTester tester) => SeatedListHarness.pickedCount(tester);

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

/// Asks for a folder from [page], as a row, a sheet or a link does.
Future<void> _toFolder(
  WidgetTester tester,
  Element page,
  String id,
  String title,
) async {
  unawaited(AppNavigator.toFolder(page, folderId: id, title: title));
  await SeatedListHarness.settle(tester);
}

/// Orders the shown page's folders from Z to A by its More.
Future<void> _sortFromZ(WidgetTester tester) =>
    _sortFolders(tester, SemanticsIds.browserSortFolderNameDesc);

Future<void> _sortFolders(WidgetTester tester, String order) async {
  await tester.tap(find.byType(FolderOverflowMenu));
  await SeatedListHarness.settle(tester);
  for (final id in [
    SemanticsIds.folderMenuSort,
    SemanticsIds.browserSortOpenFolders,
    order,
  ]) {
    await tester.tap(_id(id));
    await SeatedListHarness.settle(tester);
  }
}

/// Opens the menu of the folders above by the path line, and picks [to] there.
Future<void> _jump(WidgetTester tester, {required String to}) async {
  await tester.tap(_id(SemanticsIds.shellListPath));
  await SeatedListHarness.settle(tester);
  await tester.tap(find.text(to).last);
  await SeatedListHarness.settle(tester);
}

Future<void> _selectFirstNote(WidgetTester tester) =>
    SeatedListHarness.selectRow(tester, find.byType(NoteRow).first);

/// Drags the first [row] down past others by its handle, with a mouse.
Future<void> _dragByHandle(WidgetTester tester, {Type row = NoteRow}) async {
  final drag = await tester.startGesture(
    tester.getCenter(
      find.descendant(
        of: find.byType(row).first,
        matching: find.byIcon(Icons.drag_handle),
      ),
    ),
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
