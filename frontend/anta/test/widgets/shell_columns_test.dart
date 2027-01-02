import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/optimized_folder/optimized_folder_bloc.dart';
import 'package:anta/bloc/optimized_folder/optimized_folder_event.dart';
import 'package:anta/bloc/optimized_folder/optimized_folder_state.dart';
import 'package:anta/bloc/optimized_note/optimized_note_bloc.dart';
import 'package:anta/bloc/optimized_note/optimized_note_event.dart';
import 'package:anta/bloc/optimized_note/optimized_note_state.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/folder.dart';
import 'package:anta/models/folder_change.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/note_change.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/shell_controller.dart';

import 'support/shell_harness.dart';

/// The Mac's shell with a list and its detail: where the columns are drawn,
/// and what a page is while another lies over it.
void main() {
  final notePlace = NavDestination.note(noteId: 'n1', folderId: 'f1');
  const list = ShellColumn.list;
  const detail = ShellColumn.detail;
  late ShellHarness shell;

  setUp(
    () => shell = ShellHarness(
      places: {
        NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
        NavDestinationKind.note: (_) => PagePlace.detail,
      },
    ),
  );

  Finder column(String id) => find.bySemanticsIdentifier(id);

  _ProbeState probe(WidgetTester tester, String name) =>
      tester.state<_ProbeState>(
        find.byWidgetPredicate(
          (widget) => widget is _Probe && widget.name == name,
          skipOffstage: false,
        ),
      );

  group('the layout', () {
    testWidgets('is the sidebar, the list and the detail, each page reading '
        "its own column's size", (tester) async {
      await shell.pump(tester);
      expect(column(SemanticsIds.shellContent), findsNothing, reason: 'Root');
      expect(column(SemanticsIds.shellList), findsOneWidget);
      expect(column(SemanticsIds.shellDetail), findsOneWidget);
      unawaited(shell.open(allNotesPlace, page: const _Probe('list')));
      unawaited(shell.open(notePlace, page: const _Probe('detail')));
      await tester.pump();

      const listLeft =
          ShellMetrics.sidebarZoneWidth + ShellMetrics.columnHairline;
      const detailLeft =
          listLeft + ShellMetrics.listWidth + ShellMetrics.columnHairline;
      for (final (name, id, rect) in [
        (
          'list',
          SemanticsIds.shellList,
          const Rect.fromLTWH(listLeft, 0, ShellMetrics.listWidth, 800),
        ),
        (
          'detail',
          SemanticsIds.shellDetail,
          const Rect.fromLTRB(detailLeft, 0, 1280, 800),
        ),
      ]) {
        final page = probe(tester, name);
        expect(tester.getRect(find.byWidget(page.widget)), rect);
        expect(page.size, rect.size);
        expect(column(id), findsOneWidget);
      }
      expect(column(SemanticsIds.shellContent), findsNothing);

      unawaited(shell.open(calendarPlace));
      await tester.pump();
      expect(column(SemanticsIds.shellContent), findsOneWidget);
      expect(column(SemanticsIds.shellList), findsNothing);
      expect(column(SemanticsIds.shellDetail), findsNothing);
      expect(tester.getTopLeft(find.byType(StubPage)).dx, listLeft);
    });

    testWidgets('an empty detail says so, and draws nothing else over the '
        'ground', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace));
      await tester.pump();

      expect(find.byType(StubPage), findsOneWidget);
      expect(
        find.descendant(
          of: column(SemanticsIds.shellDetail),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is ColoredBox ||
                widget is DecoratedBox ||
                widget is Material,
          ),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: column(SemanticsIds.shellDetail),
          matching: find.byType(Text),
        ),
        findsOneWidget,
      );
      expect(find.text(AppLocalizationsEn().noNoteOpen), findsOneWidget);
    });

    testWidgets("holds at the window's least size", (tester) async {
      await shell.pump(
        tester,
        surface: const Size(
          ShellMetrics.windowMinWidth,
          ShellMetrics.windowMinHeight,
        ),
      );
      unawaited(shell.open(allNotesPlace));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      unawaited(shell.open(notePlace));
      shell.cover(const StubPage('deeper'), from: detail);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('page deeper'), findsOneWidget);
    });
  });

  group('a covered page', () {
    for (final (name, from) in [('list', list), ('detail', detail)]) {
      testWidgets('of the $name keeps its state, runs no animation, holds no '
          'focus, and is told once each way', (tester) async {
        await shell.pump(tester);
        unawaited(shell.open(allNotesPlace, page: const _Probe('list')));
        unawaited(shell.open(notePlace, page: const _Probe('detail')));
        await tester.pump();
        final page = probe(tester, name)..focus.requestFocus();
        final beside = probe(tester, name == 'list' ? 'detail' : 'list');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(page.focus.hasFocus, isTrue);
        expect(page.spin.value, greaterThan(0));

        shell.cover(const StubPage('over'), from: from);
        await tester.pump();
        final stopped = page.spin.value;
        final running = beside.spin.value;
        await tester.pump(const Duration(milliseconds: 100));
        expect(probe(tester, name), same(page));
        expect(find.byWidget(page.widget), findsNothing, reason: 'offstage');
        expect(find.text('page over'), findsOneWidget);
        expect(page.spin.value, stopped);
        expect(beside.spin.value, isNot(running));
        expect(page.focus.hasFocus, isFalse);
        page.focus.requestFocus();
        await tester.pump();
        expect(page.focus.hasFocus, isFalse);
        expect(page.told, ['didPush', 'didPushNext']);

        shell.cover(const StubPage('over that'), from: from);
        await tester.pump();
        await shell.controller.leaveTop(from);
        await tester.pump();
        expect(page.told, hasLength(2), reason: 'covered all along');

        await shell.controller.leaveTop(from);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(probe(tester, name), same(page));
        expect(find.byWidget(page.widget), findsOneWidget);
        expect(page.spin.value, isNot(stopped));
        expect(page.told, ['didPush', 'didPushNext', 'didPopNext']);
        expect(beside.told, ['didPush']);
      });
    }

    testWidgets('is not shown, while the top page of each column is', (
      tester,
    ) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace, page: const _Probe('list')));
      unawaited(shell.open(notePlace, page: const _Probe('detail')));
      await tester.pump();
      final inList = PageSeat.of(probe(tester, 'list').context)!;
      final inDetail = PageSeat.of(probe(tester, 'detail').context)!;
      expect([inList.isShown, inDetail.isShown], [true, true]);
      expect([inList.isFrontmost, inDetail.isFrontmost], [true, true]);

      shell.cover(const _Probe('over'), from: list);
      await tester.pump();
      expect([inList.isShown, inDetail.isShown], [false, true]);
      expect(PageSeat.of(probe(tester, 'over').context)!.isShown, isTrue);
    });
  });

  // The Calendar on an event clicked in another section (V1 and V21 of
  // `docs/macos-overview.md`).
  group('a page that covers the list', () {
    void coverBoth(Widget page) => unawaited(
      AppNavigator.rootPush<void>(
        page,
        kind: UnstampedPage.occurrence,
        from: detail,
      ),
    );

    /// A list, a page beside it and [page] over both.
    Future<void> showCovered(
      WidgetTester tester, {
      Widget beside = const _Probe('detail'),
      Widget page = const _Probe('over'),
      Size surface = const Size(1280, 800),
    }) async {
      await shell.pump(
        tester,
        surface: surface,
        leadingInset: const AlwaysStoppedAnimation(79),
      );
      unawaited(shell.open(allNotesPlace, page: const _Probe('list')));
      unawaited(shell.open(notePlace, page: beside));
      await tester.pump();
      coverBoth(page);
      await tester.pump();
    }

    for (final (surface, left) in [
      (
        const Size(1280, 800),
        ShellMetrics.sidebarZoneWidth + ShellMetrics.columnHairline,
      ),
      (const Size(700, 480), 0.0),
    ]) {
      testWidgets('has the whole content at ${surface.width.toInt()}, and the '
          'list its column again once it goes', (tester) async {
        await showCovered(tester, surface: surface);
        final page = probe(tester, 'over');
        final rect = Rect.fromLTRB(left, 0, surface.width, surface.height);
        expect(tester.getRect(find.byWidget(page.widget)), rect);
        expect(page.size, rect.size);
        expect(column(SemanticsIds.shellContent), findsOneWidget);
        expect(column(SemanticsIds.shellList), findsNothing);
        expect(column(SemanticsIds.shellDetail), findsNothing);

        expect(AppNavigator.canGoBack, isTrue);
        expect(await AppNavigator.goBack(), isTrue);
        await tester.pump();
        expect(column(SemanticsIds.shellContent), findsNothing);
        expect(
          tester.getSize(find.byWidget(probe(tester, 'list').widget)).width,
          ShellMetrics.listWidth,
        );
        expect(
          tester.getRect(find.byWidget(probe(tester, 'detail').widget)).left,
          left + ShellMetrics.listWidth + ShellMetrics.columnHairline,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('leaves both pages beneath as they are: no state is lost, '
        'nothing runs, and each is told once each way', (tester) async {
      await showCovered(tester, page: const StubPage('over'));
      final beneath = [probe(tester, 'list'), probe(tester, 'detail')];
      final stopped = [for (final page in beneath) page.spin.value];
      await tester.pump(const Duration(milliseconds: 100));
      for (final (index, page) in beneath.indexed) {
        expect(find.byWidget(page.widget), findsNothing, reason: 'offstage');
        expect(page.spin.value, stopped[index]);
        expect(page.told, ['didPush', 'didPushNext']);
        page.focus.requestFocus();
        await tester.pump();
        expect(page.focus.hasFocus, isFalse);
        expect(PageSeat.of(page.context)!.isShown, isFalse);
      }

      // Another page over it is nothing new to those beneath.
      shell.cover(const StubPage('deeper'), from: detail);
      await tester.pump();
      expect(await AppNavigator.goBack(), isTrue);
      await tester.pump();
      expect(find.text('page over'), findsOneWidget);
      expect(await AppNavigator.goBack(), isTrue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      for (final (index, page) in beneath.indexed) {
        expect(probe(tester, page.widget.name), same(page));
        expect(find.byWidget(page.widget), findsOneWidget);
        expect(page.spin.value, isNot(stopped[index]));
        expect(page.told, ['didPush', 'didPushNext', 'didPopNext']);
      }
    });

    testWidgets('takes the keys, and the page it was clicked in has them '
        'again; the list, where that one left meanwhile', (tester) async {
      await showCovered(tester);
      await AppNavigator.goBack();
      await tester.pump();
      for (final hasLeft in [false, true]) {
        final held = probe(tester, hasLeft ? 'list' : 'detail');
        probe(tester, 'detail').focus.requestFocus();
        await tester.pump();
        coverBoth(const _Probe('over'));
        await tester.pump();
        if (hasLeft) {
          PageSeat.of(probe(tester, 'detail').context)!.leave();
          await tester.pump();
        }
        final holder = FocusManager.instance.primaryFocus;
        final over = probe(tester, 'over').focus;
        expect(
          [over, over.nearestScope],
          contains(holder),
          reason: 'a key goes to the page that is seen',
        );

        await AppNavigator.goBack();
        await tester.pump();
        await tester.pump();
        expect([
          held.focus,
          if (hasLeft) held.focus.nearestScope,
        ], contains(FocusManager.instance.primaryFocus));
      }
    });

    testWidgets('leads back to the list alone when what was open beside it '
        'left meanwhile', (tester) async {
      await showCovered(tester, page: const StubPage('over'));
      PageSeat.of(probe(tester, 'detail').context)!.leave();
      await tester.pump();
      expect(find.text('page over'), findsOneWidget);
      expect(AppNavigator.canGoBack, isTrue);
      expect(
        AppNavigator.canPop(tester.element(find.text('page over'))),
        isTrue,
        reason: 'its bar has its way back',
      );
      expect(await AppNavigator.goBack(), isTrue);
      await tester.pump();
      expect(find.text(AppLocalizationsEn().noNoteOpen), findsOneWidget);
      expect(find.byWidget(probe(tester, 'list').widget), findsOneWidget);
    });
  });

  group('a button that covers its own page', () {
    final door = find.byIcon(Icons.door_front_door_rounded);

    Future<void> showDoor(WidgetTester tester) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace));
      unawaited(
        shell.open(
          notePlace,
          page: _Door(() => shell.cover(const StubPage('over'), from: detail)),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('takes its tooltip with it, which opens again when the page is '
        'back', (tester) async {
      await showDoor(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      for (var i = 0; i < 2; i++) {
        await mouse.moveTo(tester.getCenter(door));
        await tester.pump(ShellMetrics.tooltipWait);
        await tester.pumpAndSettle();
        expect(find.text(_Door.tooltip), findsOneWidget);

        // A press shorter than the tooltip's fade.
        await mouse.down(tester.getCenter(door));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        await mouse.up();
        await tester.pump(const Duration(milliseconds: 20));
        await tester.pumpAndSettle();
        expect(find.text('page over'), findsOneWidget);
        expect(find.text(_Door.tooltip), findsNothing);
        expect(Tooltip.dismissAllToolTips(), isFalse);
        expect(
          TickerMode.valuesOf(
            tester.element(find.byType(_Door, skipOffstage: false)),
          ).enabled,
          isFalse,
        );

        await mouse.moveTo(Offset.zero);
        await shell.controller.leaveTop(detail);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('has the keys again when the page is back', (tester) async {
      await showDoor(tester);
      final button = Focus.of(tester.element(door))..requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.text('page over'), findsOneWidget);
      expect(button.hasFocus, isFalse);

      await shell.controller.leaveTop(detail);
      await tester.pumpAndSettle();
      expect(button.hasPrimaryFocus, isTrue);
    });
  });

  testWidgets("a page's ways back stay in its column, and the detail's only "
      'page may close itself', (tester) async {
    await shell.pump(tester);
    unawaited(shell.open(allNotesPlace));
    Object? result;
    unawaited(shell.open(notePlace).then((value) => result = value));
    shell.cover(const StubPage('over'), from: list);
    await tester.pump();
    final inList = tester.element(find.text('page over'));
    final inDetail = tester.element(find.text('page note'));
    expect(AppNavigator.canPop(inList), isTrue);
    expect(AppNavigator.canPop(inDetail), isFalse);

    expect(await AppNavigator.maybePop(inDetail), isFalse);
    expect(await AppNavigator.maybePop(inList), isTrue);
    await tester.pump();
    expect(find.text('page allNotes'), findsOneWidget);
    expect(find.text('page note'), findsOneWidget);

    AppNavigator.pop(inDetail, 'saved');
    await tester.pump();
    expect(result, 'saved');
    expect(find.text('page note', skipOffstage: false), findsNothing);
    expect(shell.controller.section, allNotesPlace);
  });

  testWidgets('a page over the window covers both columns and gives them back, '
      'and a page covered in its column hears neither', (tester) async {
    await shell.pump(tester);
    unawaited(shell.open(allNotesPlace, page: const _Probe('beneath')));
    await tester.pump();
    shell.cover(const _Probe('list'), from: list);
    unawaited(shell.open(notePlace, page: const _Probe('detail')));
    await tester.pump();
    final shown = [probe(tester, 'list'), probe(tester, 'detail')];
    final beneath = probe(tester, 'beneath');
    for (final page in [...shown, beneath]) {
      page.told.clear();
    }

    unawaited(shell.open(overWindowPlace));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    for (final page in shown) {
      expect(page.told, ['didPushNext']);
    }

    shell.navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    for (final page in shown) {
      expect(page.told, ['didPushNext', 'didPopNext']);
    }
    expect(beneath.told, isEmpty);
  });

  testWidgets("covered pages' heroes stay out of a flight to a page over the "
      'window', (tester) async {
    Widget page(String name) => Scaffold(
      floatingActionButton: FloatingActionButton(onPressed: () {}),
      body: Text('page $name'),
    );
    await shell.pump(tester);
    unawaited(shell.open(calendarPlace, page: page('calendar')));
    shell.cover(page('above'));
    await tester.pump();

    unawaited(shell.open(overWindowPlace, page: page('permissions')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('page permissions'), findsOneWidget);
  });

  group('going back', () {
    testWidgets('is offered to a page with another beneath it, and not to the '
        'one beneath', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(calendarPlace));
      await tester.pump();
      final section = tester.element(find.text('page calendar'));
      shell.cover(const StubPage('above'));
      await tester.pump();

      expect(AppNavigator.canPop(section), isFalse);
      expect(
        AppNavigator.canPop(tester.element(find.text('page above'))),
        isTrue,
      );
    });

    testWidgets('from no page asks the one in the back column as its own '
        'arrow does', (tester) async {
      final asked = <bool>[];
      await shell.pump(tester);
      expect(await AppNavigator.goBack(), isFalse, reason: 'nowhere to go');
      unawaited(shell.open(allNotesPlace));
      shell.cover(const StubPage('in the list'), from: list);
      unawaited(shell.open(notePlace));
      final holds = ValueNotifier(true);
      addTearDown(holds.dispose);
      final entry = shell.cover(
        ValueListenableBuilder(
          valueListenable: holds,
          builder: (_, holds, _) => PopScope(
            canPop: !holds,
            onPopInvokedWithResult: (didPop, _) => asked.add(didPop),
            child: const Scaffold(
              drawer: Drawer(child: Text('drawer')),
              body: Text('in the detail'),
            ),
          ),
        ),
        from: detail,
      );
      await tester.pump();

      Scaffold.of(tester.element(find.text('in the detail'))).openDrawer();
      await tester.pumpAndSettle();
      expect(await AppNavigator.goBack(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('drawer'), findsNothing);
      expect(asked, isEmpty);

      expect(await AppNavigator.goBack(), isTrue);
      expect(asked, [false]);
      expect(shell.controller.stackOf(detail).last, same(entry));

      holds.value = false;
      await tester.pump();
      expect(await AppNavigator.goBack(), isTrue);
      expect(shell.controller.stackOf(detail), hasLength(1));
      await tester.pump();

      unawaited(
        showDialog<void>(
          context: shell.navigator.context,
          builder: (_) => const AlertDialog(content: Text('dialog')),
        ),
      );
      await tester.pumpAndSettle();
      expect(await AppNavigator.goBack(), isFalse);
      expect(find.text('dialog'), findsOneWidget);
      shell.navigator.pop();
      await tester.pumpAndSettle();

      expect(await AppNavigator.goBack(), isTrue);
      expect(shell.controller.stackOf(list), hasLength(1));
      expect(await AppNavigator.goBack(), isFalse);
    });

    testWidgets('to the first page is one move in the column that asks', (
      tester,
    ) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace));
      unawaited(shell.open(notePlace));
      for (final column in ShellColumn.values) {
        shell.cover(const StubPage('above'), from: column);
        shell.cover(StubPage('top of ${column.name}'), from: column);
      }
      await tester.pump();
      var heard = 0;
      shell.controller.addListener(() => heard++);

      AppNavigator.popUntilFirst(
        tester.element(find.text('page top of detail')),
      );
      expect(shell.controller.stackOf(detail), hasLength(1));
      expect(shell.controller.stackOf(list), hasLength(3));
      AppNavigator.popUntilFirst(tester.element(find.text('page top of list')));
      expect(shell.controller.stackOf(list), hasLength(1));
      expect(heard, 2);
      await tester.pump();
    });

    for (final (name, go) in [
      ('popToAncestor', AppNavigator.popToAncestor),
      ('popUntilFirst', AppNavigator.popUntilFirst),
    ]) {
      testWidgets('$name brings the root browser back where Root is selected, '
          'from a page over the window and in the column', (tester) async {
        await shell.pump(tester);
        for (final over in [true, false]) {
          shell.cover(const StubPage('above'));
          if (over) unawaited(shell.open(overWindowPlace));
          await tester.pumpAndSettle();

          go(
            tester.element(find.text(over ? 'page permissions' : 'page above')),
          );
          await tester.pumpAndSettle();

          expect(shell.controller.section, isNull);
          expect(find.text('page root'), findsOneWidget);
          expect(find.text('page above', skipOffstage: false), findsNothing);
        }
      });
    }
  });

  group('the blocs of a page', () {
    late int folderBlocs;
    late int noteBlocs;
    late _Folders folders;
    late _Notes notes;

    setUp(() {
      folderBlocs = noteBlocs = 0;
      folders = _Folders();
      notes = _Notes();
      GetIt.I
        ..registerFactory(() {
          folderBlocs++;
          return OptimizedFolderBloc(storageService: folders);
        })
        ..registerFactory(() {
          noteBlocs++;
          return OptimizedNoteBloc(storageService: notes);
        });
    });

    tearDown(() async {
      await GetIt.I.unregister<OptimizedFolderBloc>();
      await GetIt.I.unregister<OptimizedNoteBloc>();
    });

    List<BlocBase<Object?>> read(Element page) => [
      page.read<OptimizedFolderBloc>(),
      page.read<OptimizedNoteBloc>(),
    ];

    testWidgets('are its own, built when it reads one and closed as it goes; a '
        "page over the window has the app's", (tester) async {
      final appFolders = OptimizedFolderBloc(storageService: folders);
      final appNotes = OptimizedNoteBloc(storageService: notes);
      addTearDown(appFolders.close);
      addTearDown(appNotes.close);
      final app = [appFolders, appNotes];
      await shell.pump(
        tester,
        builder: (_, child) => MultiBlocProvider(
          providers: [
            BlocProvider.value(value: appFolders),
            BlocProvider.value(value: appNotes),
          ],
          child: child!,
        ),
      );
      unawaited(shell.open(allNotesPlace));
      unawaited(shell.open(notePlace));
      await tester.pump();
      final inList = tester.element(find.text('page allNotes'));
      final inDetail = tester.element(find.text('page note'));
      expect((folderBlocs, noteBlocs), (0, 0));

      final first = read(inList);
      final second = read(inDetail);
      expect({...first, ...second, ...app}, hasLength(6));
      expect(read(inList), first);
      expect((folderBlocs, noteBlocs), (2, 2));

      shell.cover(const StubPage('above'), from: detail);
      await tester.pump();
      expect(second.map((bloc) => bloc.isClosed), everyElement(isFalse));
      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      expect(read(tester.element(find.text('page permissions'))), app);
      shell.navigator.pop();
      await tester.pumpAndSettle();

      shell.controller.leaveToFirst(detail);
      ColumnSeat(
        shell.controller,
        detail,
        shell.controller.stackOf(detail).single,
      ).leave();
      await tester.pump();
      expect(second.map((bloc) => bloc.isClosed), everyElement(isTrue));
      expect(
        [...first, ...app].map((bloc) => bloc.isClosed),
        everyElement(isFalse),
      );

      unawaited(shell.open(calendarPlace));
      await tester.pump();
      expect(first.map((bloc) => bloc.isClosed), everyElement(isTrue));
    });

    testWidgets("hear what another page's write, a covered page's too", (
      tester,
    ) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace));
      unawaited(shell.open(notePlace));
      await tester.pump();
      final pages = [
        tester.element(find.text('page allNotes')),
        tester.element(find.text('page note')),
      ];
      shell.cover(const StubPage('above'), from: detail);
      await tester.pump();
      pages.add(tester.element(find.text('page above')));
      for (final page in pages) {
        page.read<OptimizedFolderBloc>().add(
          const LoadFoldersPaginated(parentId: 'f1'),
        );
        page.read<OptimizedNoteBloc>().add(
          const LoadNotesPaginated(folderId: 'f1'),
        );
      }
      await tester.pumpAndSettle();

      List<(int, int)> counts() => [
        for (final page in pages)
          (
            (page.read<OptimizedFolderBloc>().state as OptimizedFolderLoaded)
                .paginatedFolders
                .totalCount,
            (page.read<OptimizedNoteBloc>().state as OptimizedNoteLoaded)
                .paginatedNotes
                .totalCount,
          ),
      ];
      expect(counts(), everyElement((0, 2)));

      pages.first.read<OptimizedFolderBloc>().add(
        const CreateOptimizedFolder(name: 'new', parentId: 'f1'),
      );
      pages.last.read<OptimizedNoteBloc>().add(const DeleteOptimizedNote('n1'));
      await tester.pumpAndSettle();

      expect(counts(), everyElement((1, 1)));
      expect(tester.takeException(), isNull);
    });
  });

  group('the keys', () {
    String? focused() => FocusManager.instance.primaryFocus?.debugLabel;

    Future<void> focus(WidgetTester tester, String field) async {
      tester
          .widget<TextField>(find.byKey(ValueKey(field), skipOffstage: false))
          .focusNode!
          .requestFocus();
      await tester.pump();
    }

    for (final (name, from, beside) in [
      ('list', list, 'detail'),
      ('detail', detail, 'list'),
    ]) {
      testWidgets('of the $name go to the page that covers it, and come back '
          'to the field that had them', (tester) async {
        await shell.pump(tester);
        unawaited(shell.open(allNotesPlace, page: const _Fields('list')));
        unawaited(shell.open(notePlace, page: const _Fields('detail')));
        await tester.pump();
        await focus(tester, '$beside first');
        await focus(tester, '$name second');

        shell.cover(const _Fields('over', autofocus: true), from: from);
        await tester.pumpAndSettle();
        expect(focused(), 'over first');
        shell.cover(const StubPage('over that'), from: from);
        await tester.pumpAndSettle();
        expect(focused(), 'Page in the $name column');
        await focus(tester, '$name first');
        expect(
          focused(),
          'Page in the $name column',
          reason: 'a covered page takes none',
        );

        await shell.controller.leaveTop(from);
        await tester.pumpAndSettle();
        expect(focused(), 'over first');
        await shell.controller.leaveTop(from);
        await tester.pumpAndSettle();
        expect(focused(), '$name second');
      });
    }

    /// The page whose scope the keys are in, or null when no page's has them.
    /// The seam promises no more of a row's click: which node of the list has
    /// them is for the list to say.
    String? keysIn() {
      final holder = FocusManager.instance.primaryFocus!;
      return [holder, ...holder.ancestors]
          .map((node) => node.debugLabel)
          .where((label) => label?.startsWith('Page in the') ?? false)
          .firstOrNull;
    }

    group('of a click on a row of the list are the list\'s', () {
      const inList = 'Page in the list column';
      const inDetail = 'Page in the detail column';

      Future<void> click(WidgetTester tester, String id) async {
        await tester.tap(find.text('row $id'), kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
      }

      Future<void> showList(WidgetTester tester) async {
        await shell.pump(tester);
        unawaited(shell.open(allNotesPlace, page: const _Rows()));
        await tester.pumpAndSettle();
        expect(find.text('row n1'), findsOneWidget);
      }

      testWidgets('when nobody had them', (tester) async {
        await showList(tester);
        expect(keysIn(), isNull);
        await click(tester, 'n1');
        expect(find.byKey(const ValueKey('n1 first')), findsOneWidget);
        expect(keysIn(), inList);
      });

      testWidgets('when a field of the list or a row of the sidebar had them', (
        tester,
      ) async {
        await showList(tester);
        await focus(tester, 'list first');
        await click(tester, 'n1');
        expect(keysIn(), inList);

        Focus.of(
          tester.element(find.byIcon(Icons.folder_outlined)),
        ).requestFocus();
        await tester.pump();
        expect(keysIn(), isNull);
        await click(tester, 'n2');
        expect(find.byKey(const ValueKey('n2 first')), findsOneWidget);
        expect(keysIn(), inList);
      });

      testWidgets("when the page it replaces had them, or one over that page", (
        tester,
      ) async {
        await showList(tester);
        await click(tester, 'n1');
        await focus(tester, 'n1 second');
        expect(keysIn(), inDetail);
        await click(tester, 'n2');
        expect(find.byKey(const ValueKey('n2 first')), findsOneWidget);
        expect(keysIn(), inList);

        shell.cover(const _Fields('over'), from: detail);
        await tester.pumpAndSettle();
        await focus(tester, 'over second');
        expect(keysIn(), inDetail);
        await click(tester, 'n1');
        expect(find.byKey(const ValueKey('n1 first')), findsOneWidget);
        expect(keysIn(), inList);
      });

      testWidgets("when the row's page is open already and had them", (
        tester,
      ) async {
        await showList(tester);
        await click(tester, 'n1');
        final page = shell.controller.stackOf(detail).single;
        await focus(tester, 'n1 second');
        expect(keysIn(), inDetail);

        await click(tester, 'n1');
        expect(shell.controller.stackOf(detail).single, same(page));
        expect(keysIn(), inList);
      });
    });

    testWidgets('of a page already open stay with it when it is asked for '
        'again by no column', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace, page: const _Fields('list')));
      unawaited(shell.open(notePlace, page: const _Fields('note')));
      await tester.pump();
      await focus(tester, 'note second');
      unawaited(shell.open(notePlace));
      await tester.pumpAndSettle();
      expect(focused(), 'note second');
    });

    testWidgets('stay in the list while pages open beside it, and go to it '
        'from the one replaced; a page the detail opens takes them over', (
      tester,
    ) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace, page: const _Fields('list')));
      await tester.pump();
      await focus(tester, 'list second');

      unawaited(
        shell.open(notePlace, page: const _Fields('note', autofocus: true)),
      );
      await tester.pumpAndSettle();
      expect(focused(), 'list second');
      shell.cover(const _Fields('over', autofocus: true), from: detail);
      await tester.pumpAndSettle();
      expect(focused(), 'list second');
      await shell.controller.leaveTop(detail);
      await tester.pumpAndSettle();
      expect(focused(), 'list second');

      for (final (from, id) in [(null, 'n2'), (detail, 'n3')]) {
        await focus(tester, '${from == null ? 'note' : 'other'} second');
        unawaited(
          AppNavigator.rootPush<void>(
            _Fields('other', autofocus: true, key: ValueKey(id)),
            destination: NavDestination.note(noteId: id, folderId: 'f1'),
            from: from,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          focused(),
          from == detail ? 'other first' : 'list second',
          reason: 'asked for from $from',
        );
      }

      ColumnSeat(
        shell.controller,
        detail,
        shell.controller.stackOf(detail).single,
      ).leave();
      await tester.pumpAndSettle();
      expect(focused(), 'list second', reason: 'the detail is empty');

      unawaited(shell.open(calendarPlace, page: const _Fields('calendar')));
      await tester.pumpAndSettle();
      expect(focused(), 'Page in the detail column');
    });

    testWidgets('nobody has go to a page that asks for them, but for one no '
        'column opened beside the list', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace));
      unawaited(
        shell.open(notePlace, page: const _Fields('note', autofocus: true)),
      );
      await tester.pumpAndSettle();
      expect(keysIn(), isNull);

      unawaited(
        shell.open(
          calendarPlace,
          page: const _Fields('calendar', autofocus: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(focused(), 'calendar first');
    });

    testWidgets("come back to the page a row opened, uncovered by the detail's "
        'own way back', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace, page: const _Fields('list')));
      unawaited(shell.open(notePlace, page: const _Fields('note')));
      await tester.pump();
      await focus(tester, 'note second');
      shell.cover(const _Fields('over', autofocus: true), from: detail);
      await tester.pumpAndSettle();
      expect(focused(), 'over first');

      await shell.controller.leaveTop(detail);
      await tester.pumpAndSettle();
      expect(focused(), 'note second');
    });

    testWidgets('come back to the field Tab took them from, to the first when '
        'it is gone, and to none the page gave up', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace, page: const _Fields('list')));
      final hasSecond = ValueNotifier(true);
      addTearDown(hasSecond.dispose);
      shell.cover(
        ValueListenableBuilder(
          valueListenable: hasSecond,
          builder: (_, hasSecond, _) =>
              _Fields('folder', count: hasSecond ? 2 : 1),
        ),
        from: list,
      );
      unawaited(shell.open(notePlace, page: const _Fields('note')));
      await tester.pump();
      await focus(tester, 'folder second');

      for (final (id, field) in [('n2', 'second'), ('n3', 'first')]) {
        FocusManager.instance.primaryFocus!.nextFocus();
        await tester.pump();
        expect(focused(), 'note first');
        hasSecond.value = field == 'second';
        await tester.pump();

        unawaited(
          shell.open(
            NavDestination.note(noteId: id, folderId: 'f1'),
            page: const _Fields('note'),
          ),
        );
        await tester.pumpAndSettle();
        expect(focused(), 'folder $field');
      }

      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      expect(focused(), 'Page in the list column', reason: 'given up');
      shell.cover(const _Fields('over', autofocus: true), from: list);
      await tester.pumpAndSettle();
      expect(focused(), 'over first');
      await shell.controller.leaveTop(list);
      await tester.pumpAndSettle();
      expect(focused(), 'Page in the list column');
    });

    testWidgets('go to a field that asks for them later in a shown page, and '
        'not in a covered one or under a dialog', (tester) async {
      await shell.pump(tester);
      final search = ValueNotifier(false);
      addTearDown(search.dispose);
      unawaited(shell.open(allNotesPlace, page: const _Fields('list')));
      unawaited(
        shell.open(
          notePlace,
          page: ValueListenableBuilder(
            valueListenable: search,
            builder: (_, search, _) => search
                ? const _Fields('search', autofocus: true)
                : const StubPage('note'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await focus(tester, 'list second');

      search.value = true;
      await tester.pumpAndSettle();
      expect(focused(), 'search first');

      search.value = false;
      await focus(tester, 'list second');
      shell.cover(const StubPage('over'), from: detail);
      await tester.pumpAndSettle();
      search.value = true;
      await tester.pumpAndSettle();
      expect(focused(), 'list second', reason: 'covered');
      await shell.controller.leaveTop(detail);
      await tester.pumpAndSettle();
      expect(focused(), 'list second');

      search.value = false;
      await tester.pumpAndSettle();
      unawaited(
        showDialog<void>(
          context: shell.navigator.context,
          builder: (_) =>
              const Dialog(child: _Fields('dialog', autofocus: true)),
        ),
      );
      await tester.pumpAndSettle();
      search.value = true;
      await tester.pumpAndSettle();
      expect(focused(), 'dialog first');
      shell.navigator.pop();
      await tester.pumpAndSettle();
      expect(focused(), 'list second');
    });

    testWidgets('stay in a dialog while a page goes from under it, and are '
        "the uncovered page's once it closes", (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace, page: const _Fields('list')));
      unawaited(shell.open(notePlace, page: const _Fields('note')));
      await tester.pump();
      await focus(tester, 'list first');
      await focus(tester, 'note second');
      final entry = shell.cover(const _Fields('over'), from: detail);
      await tester.pump();
      await focus(tester, 'over first');
      unawaited(
        showDialog<void>(
          context: shell.navigator.context,
          builder: (_) =>
              const Dialog(child: _Fields('dialog', autofocus: true)),
        ),
      );
      await tester.pumpAndSettle();
      expect(focused(), 'dialog first');

      ColumnSeat(shell.controller, detail, entry).leave();
      await tester.pumpAndSettle();
      expect(focused(), 'dialog first');
      shell.navigator.pop();
      await tester.pumpAndSettle();
      expect(focused(), 'note second');
    });

    testWidgets('go by Tab through one column and then the next, both ways, '
        'the sidebar included and no covered page', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace, page: const _Fields('beneath')));
      shell.cover(const _Fields('list'), from: list);
      unawaited(shell.open(notePlace, page: const _Fields('detail')));
      await tester.pump();
      await focus(tester, 'list first');
      const fields = [
        'list first',
        'list second',
        'detail first',
        'detail second',
      ];

      /// The fields passed until the first is reached again, and how many
      /// other stops lay between the last and it.
      Future<(List<String>, int)> tour({required bool forward}) async {
        final passed = <String>[];
        var others = 0;
        for (var i = 0; i < 60; i++) {
          final label = focused();
          if (label != null && label == passed.firstOrNull) break;
          label != null && label.contains(RegExp(r'first|second'))
              ? passed.add(label)
              : others++;
          forward
              ? FocusManager.instance.primaryFocus!.nextFocus()
              : FocusManager.instance.primaryFocus!.previousFocus();
          await tester.pump();
        }
        return (passed, others);
      }

      final (forward, rows) = await tour(forward: true);
      expect(forward, fields);
      expect(rows, greaterThan(5), reason: "the sidebar's rows");
      final (backward, same) = await tour(forward: false);
      expect(backward, [fields.first, ...fields.skip(1).toList().reversed]);
      expect(same, rows);
    });
  });
}

/// Two fields named after the page, or the first [count] of them, the first
/// asking for the focus when it is [autofocus].
class _Fields extends StatefulWidget {
  const _Fields(this.name, {super.key, this.autofocus = false, this.count = 2});

  final String name;
  final bool autofocus;
  final int count;

  @override
  State<_Fields> createState() => _FieldsState();
}

class _FieldsState extends State<_Fields> {
  late final List<FocusNode> _nodes = [
    for (final field in ['first', 'second'])
      FocusNode(debugLabel: '${widget.name} $field'),
  ];

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        for (final node in _nodes.take(widget.count))
          TextField(
            key: ValueKey(node.debugLabel!),
            focusNode: node,
            autofocus: widget.autofocus && node == _nodes.first,
          ),
      ],
    ),
  );
}

/// A list with a field and two rows, each opening a page of [_Fields] named
/// after its note, which asks for the keys.
class _Rows extends StatefulWidget {
  const _Rows();

  @override
  State<_Rows> createState() => _RowsState();
}

class _RowsState extends State<_Rows> {
  final FocusNode _field = FocusNode(debugLabel: 'list first');

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        TextField(key: const ValueKey('list first'), focusNode: _field),
        for (final id in ['n1', 'n2'])
          ListTile(
            title: Text('row $id'),
            onTap: () => AppNavigator.push<void>(
              context,
              _Fields(id, autofocus: true),
              destination: NavDestination.note(noteId: id, folderId: 'f1'),
            ),
          ),
      ],
    ),
  );
}

/// A page with a button that has a tooltip and covers its own page.
class _Door extends StatelessWidget {
  const _Door(this.onPressed);

  final VoidCallback onPressed;

  static const String tooltip = 'Open the door';

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: const Icon(Icons.door_front_door_rounded),
      ),
    ),
  );
}

/// The folders of one parent, told of on one broadcast stream as the real
/// service tells every bloc.
class _Folders extends Fake implements FolderStorageService {
  final _changes = StreamController<FolderChange>.broadcast();
  int _count = 0;

  @override
  Stream<FolderChange> get changes => _changes.stream;

  @override
  Future<void> initialize() async {}

  @override
  void invalidateCache() {}

  @override
  Future<PaginatedFolders> loadFoldersPaginated({
    String? parentId,
    int page = 1,
    int pageSize = 20,
    FoldersSortOrder sortOrder = FoldersSortOrder.nameAsc,
  }) async => PaginatedFolders(
    folders: const [],
    currentPage: 1,
    totalPages: 1,
    totalCount: _count,
    hasMore: false,
  );

  @override
  Future<Folder> createFolder({
    required String name,
    String? parentId,
    ItemLabel label = ItemLabel.none,
  }) async {
    _count++;
    _changes.add(
      FolderChange(
        type: FolderChangeType.created,
        folderId: name,
        parentId: parentId,
      ),
    );
    return Folder(id: name, name: name, createdAt: DateTime.utc(2026));
  }
}

/// [_Folders], of notes: two of them, until one is deleted.
class _Notes extends Fake implements NoteStorageService {
  final _changes = StreamController<NoteChange>.broadcast();
  int _count = 2;

  @override
  Stream<NoteChange> get changes => _changes.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<PaginatedNotes> loadNotesPaginated({
    String? folderId,
    int page = 1,
    int pageSize = 20,
    NotesSortOrder sortOrder = NotesSortOrder.updatedDesc,
    bool ownOnly = false,
  }) async => PaginatedNotes(
    notes: const [],
    currentPage: 1,
    totalPages: 1,
    totalCount: _count,
    hasMore: false,
  );

  @override
  Future<void> deleteNote(String noteId) async {
    _count--;
    _changes.add(
      NoteChange(type: NoteChangeType.deleted, noteId: noteId, folderId: 'f1'),
    );
  }

  @override
  void dispose() {}
}

/// A page that listens, animates without end and has something to focus.
class _Probe extends StatefulWidget {
  const _Probe(this.name);

  final String name;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe>
    with SingleTickerProviderStateMixin, RouteAware {
  final List<String> told = [];
  final FocusNode focus = FocusNode();
  late final AnimationController spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  )..repeat();
  late Size size;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.of(context) is PageRoute) AppNavigator.listen(this, context);
  }

  @override
  void dispose() {
    AppNavigator.unlisten(this);
    spin.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  void didPush() => told.add('didPush');

  @override
  void didPushNext() => told.add('didPushNext');

  @override
  void didPopNext() => told.add('didPopNext');

  @override
  void didPop() => told.add('didPop');

  @override
  Widget build(BuildContext context) {
    size = MediaQuery.sizeOf(context);
    return Focus(
      focusNode: focus,
      child: RotationTransition(turns: spin, child: const SizedBox.expand()),
    );
  }
}
