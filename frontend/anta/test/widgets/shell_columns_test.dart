import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/app_navigator.dart';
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
      expect(column(SemanticsIds.shellContent), findsOneWidget);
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

    testWidgets('an empty detail draws nothing over the ground', (
      tester,
    ) async {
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
                widget is Material ||
                widget is Text,
          ),
        ),
        findsNothing,
      );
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
