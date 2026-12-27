import 'dart:async';

import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/import_export/import_export_event.dart';
import 'package:anta/bloc/import_export/import_export_state.dart';
import 'package:anta/bloc/optimized_folder/optimized_folder_bloc.dart';
import 'package:anta/bloc/optimized_folder/optimized_folder_event.dart';
import 'package:anta/bloc/optimized_note/optimized_note_bloc.dart';
import 'package:anta/bloc/optimized_note/optimized_note_event.dart';
import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/export_format.dart';
import 'package:anta/pages/all_notes_page.dart';
import 'package:anta/pages/optimized_folder_content_page.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/pages/settings_hub_page.dart';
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
import 'package:anta/widgets/note_row.dart';
import 'package:anta/widgets/overlay_snackbar.dart';
import 'package:anta/widgets/search_field_app_bar.dart';
import 'package:anta/widgets/search_surface.dart';
import 'package:anta/widgets/selection_app_bar.dart';
import 'package:anta/widgets/unified_app_bars.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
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
    Future<void> Function(WidgetTester tester, SeatedListHarness seated) body,
  ) {
    for (final surface in const [Size(1280, 800), Size(700, 480)]) {
      testWidgets(
        '$description (${surface.width.round()} × ${surface.height.round()})',
        (tester) async {
          final seated = SeatedListHarness();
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

      await expectBar(seated.openRoot(tester), height: 102, hasBottomBar: true);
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

    inTheList('a new note opens beside the list', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      await tester.tap(_id(SemanticsIds.createNote));
      await settle(tester);

      expect(_pagesOverWindow(), 0);
      expect(_stack(seated, ShellColumn.detail), hasLength(1));
      expect(_stack(seated, ShellColumn.list), ['training']);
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

  group('a note opened over a page over the window', () {
    Future<void> open(
      WidgetTester tester,
      SeatedListHarness seated,
      String id, {
      required String folderId,
    }) async {
      await _pushOverWindow(tester, seated);
      unawaited(
        AppNavigator.toNoteEditor(
          seated.shell.navigator.context,
          folderId: folderId,
          noteId: id,
          metadata: seated.library.notes[id],
        ),
      );
      await settle(tester);
      expect(_pagesOverWindow(), 2);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
    }

    Future<void> leave(WidgetTester tester, SeatedListHarness seated) async {
      seated.shell.navigator
        ..pop()
        ..pop();
      await settle(tester);
      expect(_pagesOverWindow(), 0);
    }

    inTheList('has the list beneath read nothing when it leaves, and show what '
        'it changed', (tester, seated) async {
      await seated.openFolder(tester, 'training');
      seated.library.forgetReads();
      await open(tester, seated, 's45', folderId: 'training');
      await leave(tester, seated);
      expect(seated.library.folderReads, isEmpty);
      expect(seated.library.noteReads, isEmpty);

      await open(tester, seated, 's45', folderId: 'training');
      seated.library.retitle('s45', 'Renamed');
      await settle(tester);
      await leave(tester, seated);
      expect(find.widgetWithText(NoteRow, 'Renamed'), findsOneWidget);
    });

    inTheList('has All notes read once when it leaves, and only what changed '
        'meanwhile', (tester, seated) async {
      await seated.openAllNotes(tester);
      seated.library.forgetReads();
      await open(tester, seated, 'm1', folderId: 'money');
      await leave(tester, seated);
      expect(seated.library.noteReads, isEmpty);

      await open(tester, seated, 'm1', folderId: 'money');
      seated.library.retitle('m1', 'February');
      await settle(tester);
      expect(seated.library.noteReads, isEmpty);
      await leave(tester, seated);
      expect(_notesRead(seated), ['all 1×20']);
      expect(find.widgetWithText(NoteRow, 'February'), findsOneWidget);
    });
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
      await _jump(tester, from: 'Week 1', to: 'Week 1');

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

  group('the note that is open, by its row', () {
    Future<void> act(WidgetTester tester, String name, String action) async {
      await tester.longPress(find.widgetWithText(NoteRow, name));
      await settle(tester);
      await tester.ensureVisible(_id(action));
      await tester.tap(_id(action));
      await settle(tester);
    }

    inTheList('renamed there, has its new title beside it', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'money');
      await _openRow(tester, 'January');
      await act(tester, 'January', SemanticsIds.rowActionRename);
      await tester.enterText(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(EditableText),
        ),
        'February',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);

      expect(find.widgetWithText(NoteRow, 'February'), findsOneWidget);
      expect(
        tester.widget<NoteAppBar>(find.byType(NoteAppBar)).title,
        'February',
      );
      expect(_stack(seated, ShellColumn.detail), ['m1']);
    });

    inTheList('deleted there, leaves nothing beside a list that has the keys', (
      tester,
      seated,
    ) async {
      final money = await seated.openFolder(tester, 'money');
      await _openRow(tester, 'January');
      await act(tester, 'January', SemanticsIds.rowActionDelete);
      await tester.tap(find.text(l10n.delete).last);
      await settle(tester);

      expect(seated.library.notes, isNot(contains('m1')));
      expect(_stack(seated, ShellColumn.detail), isEmpty);
      expect(_stack(seated, ShellColumn.list), ['money']);
      expect(money.mounted, isTrue);
      expect(_hasKeys(money), isTrue);
      expect(find.byType(OverlaySnackbarBody), findsNothing);
    });

    inTheList('deleted with a selection, closes, and one beside it stays', (
      tester,
      seated,
    ) async {
      await seated.openFolder(tester, 'training');
      await _openRow(tester, 'Session 45');
      seated.library.noteStorage.deleteNotes(['s44', 's43']);
      await settle(tester);
      expect(_stack(seated, ShellColumn.detail), ['s45']);

      seated.library.noteStorage.deleteNotes(['s42', 's45']);
      await settle(tester);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
      expect(find.widgetWithText(NoteRow, 'Session 41'), findsOneWidget);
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

    inTheList('a note of it that is open closes with it, and the list stays', (
      tester,
      seated,
    ) async {
      final winter = await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      await _openRow(tester, 'Deload');
      await delete(tester);

      expect(_stack(seated, ShellColumn.detail), isEmpty);
      expect(find.byType(OptimizedNoteEditorPage), findsNothing);
      expect(_stack(seated, ShellColumn.list), ['winter']);
      expect(winter.mounted, isTrue);
      expect(find.byType(OverlaySnackbarBody), findsNothing);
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

    inTheList('shows where it was moved to', (tester, seated) async {
      await seated.openFolder(tester, 'winter');
      expect(_bar(tester).eyebrow, 'Training');
      seated.library.moveFolder('winter', to: 'money');
      await settle(tester);
      expect(_bar(tester).eyebrow, 'Money');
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
      await _jump(tester, from: 'Monday', to: 'Week 1');

      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      expect(_stack(seated, ShellColumn.detail), ['d1']);
      expect(week.mounted, isTrue);
      expect(_bar(tester).title, 'Week 1');
      expect(seated.library.folderReads, isEmpty);
    });

    inTheList('selects a section: the one that is, back at its first page, or '
        'another', (tester, seated) async {
      final (winter, _) = await openDeep(tester, seated);
      await _jump(tester, from: 'Monday', to: 'Winter block');
      expect(_stack(seated, ShellColumn.list), ['winter']);
      expect(winter.mounted, isTrue);

      await _jump(tester, from: 'Training', to: 'Training');
      expect(_stack(seated, ShellColumn.list), ['training']);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
      expect(_pagesOverWindow(), 0);
    });

    inTheList('selects Root by its first row', (tester, seated) async {
      await openDeep(tester, seated);
      await _jump(tester, from: 'Monday', to: l10n.folders);

      expect(_stack(seated, ShellColumn.list), ['root']);
      expect(_stack(seated, ShellColumn.detail), isEmpty);
    });

    inTheList('puts a folder that is not beneath in the place of the page it '
        'is on', (tester, seated) async {
      seated.library.addFolder('monday', 'Monday', parentId: 'week');
      final all = await seated.openAllNotes(tester);
      await _toFolder(tester, all, 'monday', 'Monday');
      expect(_stack(seated, ShellColumn.list), ['allNotes', 'monday']);
      await _jump(tester, from: 'Week 1', to: 'Week 1');

      expect(_stack(seated, ShellColumn.list), ['allNotes', 'week']);
    });

    inTheList(
      'is not the only way back: a note over the window opens its folder in '
      'the column',
      (tester, seated) async {
        final all = await seated.openAllNotes(tester);
        for (final (note, inList) in [
          ('s45', ['training']),
          ('d1', ['allNotes', 'week']),
        ]) {
          if (!all.mounted) await seated.openAllNotes(tester);
          await _pushOverWindow(tester, seated);
          unawaited(
            AppNavigator.toNoteEditor(
              seated.shell.navigator.context,
              folderId: inList.last,
              noteId: note,
              metadata: seated.library.notes[note],
            ),
          );
          await settle(tester);
          expect(_pagesOverWindow(), 2);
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
      await tester.tap(_id(SemanticsIds.searchOpen));
      await settle(tester);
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
      await tester.tap(find.byTooltip(l10n.searchAll));
      await settle(tester);
      await _toFolder(tester, all, 'week', 'Week 1');
      await _systemBack(tester);
      expect(_stack(seated, ShellColumn.list), ['allNotes']);
      expect(find.byType(SearchFieldAppBar), findsOneWidget);
    });

    inTheList('the shell\'s own back asks the page on top alone: its search '
        'first, then the page', (tester, seated) async {
      await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');
      await tester.tap(_id(SemanticsIds.searchOpen));
      await settle(tester);

      await _goBack(tester);
      expect(find.byType(SearchFieldAppBar), findsNothing);
      expect(_stack(seated, ShellColumn.list), ['winter', 'week']);
      await _goBack(tester);
      expect(_stack(seated, ShellColumn.list), ['winter']);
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
      final page = await seated.openFolder(tester, 'winter');
      await _openRow(tester, 'Week 1');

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

/// Opens the menu of the folders above by the line that says [from], and picks
/// [to] there.
Future<void> _jump(
  WidgetTester tester, {
  required String from,
  required String to,
}) async {
  // The first: the pointer may rest on it, and its tooltip says it too.
  await tester.tap(
    find
        .descendant(
          of: find.byType(FolderSliverAppBar),
          matching: find.text(from),
        )
        .first,
  );
  await SeatedListHarness.settle(tester);
  await tester.tap(find.text(to).last);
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
