import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/shell_controller.dart';

/// The controller alone, over a bare navigator: what it places, what it
/// leaves to the root, and what a caller that awaits a page hears.
void main() {
  const calendar = NavDestination(NavDestinationKind.calendar);
  const alerts = NavDestination(NavDestinationKind.alerts);
  const page = SizedBox(key: ValueKey('page'));
  const root = SizedBox(key: ValueKey('root'));

  late ShellController shell;

  /// Stands for the mounted widget's state.
  const mounted = 'mounted';

  setUp(() => shell = ShellController(root: root));
  tearDown(() => shell.dispose());

  Route<void> blank() => PageRouteBuilder<void>(
    pageBuilder: (context, animation, secondaryAnimation) =>
        const SizedBox.shrink(),
  );

  /// Attaches [shell] to a home route, and answers its navigator.
  Future<NavigatorState> mount(WidgetTester tester) async {
    final home = blank() as ModalRoute<void>;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Navigator(onGenerateRoute: (_) => home),
      ),
    );
    shell.attach(mounted, home);
    return tester.state<NavigatorState>(find.byType(Navigator));
  }

  /// The page of the only column that has one.
  Widget shown() => [
    for (final column in ShellColumn.values) ...shell.stackOf(column),
  ].single.page;

  test('the ten places of the sidebar are sections, the notes, the charts and '
      'the checks with a list of their own, a folder is one or goes deeper, a '
      'note and a chart take the detail or go deeper there, as the counters '
      'do, a check takes it, a report detail and a counter\'s notes lie over '
      'what opened them, an event\'s calendar over the list too, and nothing '
      'else is placed yet', () {
    expect(shellPlaces.keys, {
      UnstampedPage.check,
      UnstampedPage.occurrence,
      UnstampedPage.reportDetail,
      UnstampedPage.newNote,
      NavDestinationKind.note,
      NavDestinationKind.folder,
      NavDestinationKind.calendar,
      NavDestinationKind.calendarOverview,
      NavDestinationKind.calendarReport,
      NavDestinationKind.calendarChecks,
      NavDestinationKind.calendarCategories,
      NavDestinationKind.alerts,
      NavDestinationKind.allNotes,
      NavDestinationKind.recentNotes,
      NavDestinationKind.counterManagement,
      NavDestinationKind.counterPerNote,
      NavDestinationKind.charts,
      NavDestinationKind.chart,
    });
    for (final MapEntry(key: page, value: rule) in shellPlaces.entries) {
      for (final from in [null, ...ShellColumn.values]) {
        expect(rule(from), switch (page) {
          UnstampedPage.check => PagePlace.detail,
          UnstampedPage.occurrence => PagePlace.covering,
          UnstampedPage.reportDetail ||
          NavDestinationKind.counterPerNote => PagePlace.deeper,
          UnstampedPage.newNote ||
          NavDestinationKind.note ||
          NavDestinationKind.chart =>
            from == ShellColumn.detail ? PagePlace.deeper : PagePlace.detail,
          NavDestinationKind.counterManagement =>
            from == ShellColumn.detail ? PagePlace.deeper : PagePlace.section,
          NavDestinationKind.allNotes ||
          NavDestinationKind.recentNotes ||
          NavDestinationKind.charts ||
          NavDestinationKind.calendarChecks => PagePlace.sectionList,
          NavDestinationKind.folder =>
            from == null ? PagePlace.sectionList : PagePlace.deeper,
          _ => PagePlace.section,
        }, reason: '$page from $from');
      }
    }
  });

  testWidgets('starts at Root, with nothing to record', (tester) async {
    await mount(tester);

    expect(shell.section, isNull);
    expect(shell.path, isEmpty);
    expect(shell.revision, 0);
    expect(shown(), same(root));
    expect(shell.stackOf(ShellColumn.detail), isEmpty);
  });

  testWidgets('a section replaces what the content shows and is the path', (
    tester,
  ) async {
    await mount(tester);
    var heard = 0;
    shell.addListener(() => heard++);

    expect(shell.place<void>(null, page, calendar, null), isNotNull);

    expect(shell.section, calendar);
    expect(shell.path, [calendar]);
    expect(shown(), same(page));
    expect((shell.revision, heard), (1, 1));

    shell.showRoot();

    expect(shell.section, isNull);
    expect(shell.path, isEmpty);
    expect(shown(), same(root));
    expect((shell.revision, heard), (2, 2));

    shell.showRoot();
    expect(heard, 2, reason: 'Root was already shown');
    expect(shell.revision, 3, reason: 'and was picked all the same');
  });

  testWidgets('a page with no rule, an unstamped one, and one a rule sends to '
      'the root are left to the root', (tester) async {
    shell.dispose();
    shell = ShellController(
      root: root,
      places: {
        NavDestinationKind.alerts: (_) => PagePlace.root,
        UnstampedPage.search: (_) => PagePlace.section,
      },
    );
    await mount(tester);

    expect(shell.place<void>(null, page, calendar, null), isNull);
    expect(shell.place<void>(null, page, alerts, null), isNull);
    expect(shell.place<void>(null, page, null, null), isNull);
    expect(
      shell.place<void>(null, page, null, UnstampedPage.search),
      isNull,
      reason: 'a section is found by its destination, and this has none',
    );
    expect(shell.revision, 0);
  });

  testWidgets('places nothing before it is mounted, after it is gone, or with '
      'a route over it (D4)', (tester) async {
    expect(shell.isInFront, isFalse);
    expect(shell.place<void>(null, page, calendar, null), isNull);

    final navigator = await mount(tester);
    expect(shell.isInFront, isTrue);

    navigator.push(blank());
    expect(shell.isInFront, isFalse);
    expect(shell.place<void>(null, page, calendar, null), isNull);

    navigator.pop();
    expect(shell.place<void>(null, page, calendar, null), isNotNull);

    shell.detach(mounted);
    expect(shell.place<void>(null, page, alerts, null), isNull);
    expect(shell.section, calendar);
  });

  testWidgets('places nothing under a popup, which is no page route (D4)', (
    tester,
  ) async {
    final navigator = await mount(tester);
    navigator.push(
      RawDialogRoute<void>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const SizedBox.shrink(),
      ),
    );

    expect(shell.isInFront, isFalse);
    expect(shell.place<void>(null, page, calendar, null), isNull);
    expect((shell.section, shell.revision), (null, 0));

    navigator.pop();
    expect(shell.place<void>(null, page, calendar, null), isNotNull);
    await tester.pumpAndSettle();
  });

  testWidgets('a shell that is gone does not detach the one mounted since', (
    tester,
  ) async {
    await mount(tester);
    final home = ModalRoute.of(tester.element(find.byType(SizedBox)))!;
    shell.attach('remounted', home);

    shell.detach(mounted);
    expect(shell.isInFront, isTrue);
    expect(shell.isHome(home), isTrue);

    shell.detach('remounted');
    expect(shell.isAttached, isFalse);
    expect(shell.isHome(home), isFalse);
  });

  testWidgets('what a search found goes with the shell that had the search', (
    tester,
  ) async {
    await mount(tester);
    final home = ModalRoute.of(tester.element(find.byType(SizedBox)))!;
    const notes = NavDestination(NavDestinationKind.allNotes);
    shell.place<void>(null, page, notes, null);
    final found = shell.showFound(const SizedBox(key: ValueKey('found')))!;
    var isGone = false;
    found.left.whenComplete(() => isGone = true);

    shell.attach(mounted, home);
    await tester.pump();
    expect(shell.stackOf(ShellColumn.list), contains(found));
    expect(isGone, isFalse);

    shell.attach('remounted', home);
    await tester.pump();
    expect(shell.stackOf(ShellColumn.list).single.page, same(page));
    expect(isGone, isTrue);
  });

  testWidgets('a listener may place while it is told of a place', (
    tester,
  ) async {
    await mount(tester);
    final left = <String>[];
    var redirected = false;
    shell.addListener(() {
      if (redirected) return;
      redirected = true;
      shell
          .place<void>(null, root, alerts, null)!
          .then((_) => left.add('alerts'));
    });

    shell
        .place<void>(null, page, calendar, null)!
        .then((_) => left.add('calendar'));
    await tester.pump();

    expect(shell.section, alerts);
    expect(shell.stackOf(ShellColumn.detail), hasLength(1));
    expect(left, ['calendar']);

    shell.showRoot();
    await tester.pump();
    expect(left, ['calendar', 'alerts'], reason: 'each is told once');
  });

  testWidgets('the future completes with null once the page is replaced, and '
      'not before', (tester) async {
    await mount(tester);
    Object? answer = 'waiting';
    shell.place<String>(null, page, calendar, null)!.then((v) => answer = v);
    await tester.pump();
    expect(answer, 'waiting');

    shell.place<void>(null, root, alerts, null);
    await tester.pump();

    expect(answer, isNull);
  });

  testWidgets('the section already shown stays, and one of the same kind with '
      'other arguments replaces it', (tester) async {
    await mount(tester);
    final counters = NavDestination.counterManagement();
    final ofNote = NavDestination.counterManagement(noteId: 'n1');
    shell.place<void>(null, page, counters, null);

    var answered = false;
    shell.place<void>(null, root, counters, null)!.then((_) => answered = true);
    await tester.pump();

    expect(answered, isTrue, reason: 'nobody waits for a page not opened');
    expect(shown(), same(page));
    expect(shell.revision, 2, reason: 'picked twice, shown once');

    shell.place<void>(null, root, ofNote, null);

    expect(shell.section, ofNote);
    expect(shown(), same(root));
  });

  testWidgets("a section's only page is not left by going back", (
    tester,
  ) async {
    await mount(tester);
    shell.place<void>(null, page, calendar, null);

    expect(await shell.leaveTop(ShellColumn.detail), isFalse);
    expect(shell.section, calendar);
    expect(shell.revision, 1);
  });

  group('a list and its detail', () {
    const allNotes = NavDestination(NavDestinationKind.allNotes);
    final note = NavDestination.note(noteId: 'n1', folderId: 'f1');
    final other = NavDestination.note(noteId: 'n2', folderId: 'f1');
    final folder = NavDestination.folder(folderId: 'f1', title: 'Training');
    final inner = NavDestination.folder(folderId: 'f2', title: 'Legs');
    const list = ShellColumn.list;
    const detail = ShellColumn.detail;

    /// All notes has a list, a note is a detail, a folder goes deeper.
    setUp(() {
      shell.dispose();
      shell = ShellController(
        root: root,
        places: {
          ...shellPlaces,
          NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
          NavDestinationKind.note: (_) => PagePlace.detail,
          NavDestinationKind.folder: (_) => PagePlace.deeper,
          UnstampedPage.newNote: (_) => PagePlace.detail,
          UnstampedPage.search: (_) => PagePlace.sectionList,
          UnstampedPage.check: (_) => PagePlace.deeper,
        },
      );
    });

    /// Opens [to] from the column [from], and collects what its future
    /// answers.
    List<Object?> open(NavDestination to, {ShellColumn? from}) {
      final answers = <Object?>[];
      shell
          .place<Object?>(null, page, to, null, fromColumn: from)!
          .then(answers.add);
      return answers;
    }

    void openUnstamped(UnstampedPage kind, {ShellColumn? from}) =>
        shell.place<void>(null, page, null, kind, fromColumn: from);

    void expectColumns(
      List<NavDestination?> inList,
      List<NavDestination?> inDetail,
    ) => expect(
      [
        for (final column in ShellColumn.values)
          [for (final entry in shell.stackOf(column)) entry.destination],
      ],
      [inList, inDetail],
    );

    testWidgets('a section with a list takes the list column, and the detail '
        'is empty beside it', (tester) async {
      await mount(tester);
      for (final before in [calendar, null]) {
        before == null ? shell.showRoot() : open(before);
        open(note);
        before == null
            ? expectColumns([null], [note])
            : expectColumns([], [before, note]);

        open(allNotes);
        expect(shell.section, allNotes);
        expect(shell.landed, list);
        expectColumns([allNotes], []);
      }
      expect(
        shell.place<void>(null, page, null, UnstampedPage.search),
        isNull,
        reason: 'a section is found by its destination',
      );
      expect(shell.landed, isNull);

      open(note);
      final revision = shell.revision;
      final again = open(allNotes);
      await tester.pump();
      expect(again, [null], reason: 'selected already');
      expect(shell.revision, revision + 1);
      expectColumns([allNotes], [note]);

      open(calendar);
      expectColumns([], [calendar]);
      open(allNotes);
      open(note);
      shell.showRoot();
      expectColumns([null], []);
    });

    for (final from in [null, ...ShellColumn.values]) {
      testWidgets('a detail asked for from ${from?.name ?? 'no column'} '
          "replaces the detail's pages and leaves the section's", (
        tester,
      ) async {
        await mount(tester);
        for (final section in [allNotes, calendar]) {
          final (inList, below) = section == allNotes
              ? ([section], <NavDestination?>[])
              : (<NavDestination?>[], [section]);
          open(section);
          final first = open(note, from: from);
          expectColumns(inList, [...below, note]);
          expect(shell.landed, detail);
          final deeper = open(folder, from: detail);
          expectColumns(inList, [...below, note, folder]);

          open(other, from: from);
          await tester.pump();

          expectColumns(inList, [...below, other]);
          expect([...first, ...deeper], [null, null]);
          expect(shell.section, section);
        }
      });
    }

    testWidgets('a page deeper lies over the column that asked, over the list '
        'when none did, over the content without one', (tester) async {
      await mount(tester);
      open(allNotes);
      open(folder);
      expect(shell.landed, list);
      expectColumns([allNotes, folder], []);

      // By a page that was gone from the detail when it asked.
      open(inner, from: detail);
      expectColumns([allNotes, folder, inner], []);
      open(note);
      open(folder, from: detail);
      expect(shell.landed, detail);
      expectColumns([allNotes, folder, inner], [note, folder]);
      openUnstamped(UnstampedPage.check, from: list);
      expectColumns([allNotes, folder, inner, null], [note, folder]);

      open(calendar);
      for (final from in [null, list, detail]) {
        openUnstamped(UnstampedPage.check, from: from);
        expect(shell.landed, detail);
      }
      expectColumns([], [calendar, null, null, null]);
    });

    testWidgets('a section comes with the pages over it in one move, and in '
        'none while something is over the shell', (tester) async {
      await mount(tester);
      final road = [
        for (final destination in [allNotes, folder, inner])
          (page: page as Widget, destination: destination),
      ];
      open(calendar);
      open(note);
      final revision = shell.revision;
      var heard = 0;
      shell.addListener(() => heard++);

      expect(shell.placeRoad(road), isNotNull);
      expectColumns([allNotes, folder, inner], []);
      expect(shell.section, allNotes);
      expect(shell.landed, list);
      expect((shell.revision, heard), (revision + 1, 1));
      expect(
        [for (final entry in shell.stackOf(list)) entry.openedFrom],
        [null, list, list],
      );

      await shell.leaveTop(list);
      expectColumns([allNotes, folder], []);

      shell.detach('mounted');
      expect(shell.placeRoad(road), isNull);
      expect(shell.landed, isNull);
      expectColumns([allNotes, folder], []);
    });

    final [a, b, c, d] = [
      for (final id in ['a', 'b', 'c', 'd'])
        NavDestination.folder(folderId: id, title: id),
    ];
    List<({Widget page, NavDestination destination})> road(
      List<NavDestination> places,
    ) => [for (final place in places) (page: page, destination: place)];
    ColumnSeat top() => ColumnSeat(shell, list, shell.stackOf(list).last);

    testWidgets('a folder that was moved gets its new road: the pages on it '
        'stay, the others go, a missing one comes between, and nobody went '
        'anywhere', (tester) async {
      await mount(tester);
      final left = <Object?>[];
      shell.placeRoad(road([a, b, c]))!.then(left.add);
      open(note);
      final [first, second, third] = shell.stackOf(list);
      first.left.then(left.add);
      final seat = top();
      final revision = shell.revision;
      var heard = 0;
      shell.addListener(() => heard++);

      shell.takeRoad(seat, road([a, b]));
      expect(heard, 0, reason: 'it has that road');

      shell.takeRoad(seat, road([d, b]));
      expectColumns([d, b, c], [note]);
      expect(shell.section, d);
      expect(shell.stackOf(list).skip(1), [same(second), same(third)]);
      expect(shell.stackOf(list).first.openedFrom, isNull);
      expect((shell.revision, heard), (revision, 1));
      await tester.pump();
      expect(left, [null]);

      shell.takeRoad(seat, []);
      expectColumns([c], [note]);
      expect(shell.section, c);
      shell.takeRoad(ColumnSeat(shell, list, second), road([a]));
      expectColumns([c], [note]);

      open(allNotes);
      open(folder);
      shell.takeRoad(top(), road([a]));
      expectColumns([allNotes, folder], []);
      shell.showRoot();
      open(folder);
      shell.takeRoad(top(), road([a]));
      expectColumns([null, folder], []);
    });

    testWidgets('a folder with another over it that was moved gets its road '
        'under that one, and none that one is on', (tester) async {
      await mount(tester);
      shell.placeRoad(road([a, b]));
      open(note);
      final [first, second] = shell.stackOf(list);
      shell.takeRoad(ColumnSeat(shell, list, first), road([d]));
      expectColumns([d, a, b], [note]);
      expect(shell.stackOf(list).skip(1), [same(first), same(second)]);
      expect(shell.section, d);

      shell.takeRoad(ColumnSeat(shell, list, first), road([c, b]));
      expectColumns([d, a, b], [note]);
      shell.takeRoad(ColumnSeat(shell, list, first), []);
      expectColumns([a, b], [note]);
    });

    testWidgets('a folder whose section was deleted from under it has a road '
        'over the Root that stands in for that one, and one opened there has '
        'none', (tester) async {
      await mount(tester);
      shell.placeRoad(road([a, b]));
      ColumnSeat(shell, list, shell.stackOf(list).first).leaveSection();
      expectColumns([null, b], []);
      open(c, from: list);
      shell.takeRoad(top(), road([d]));
      expectColumns([null, b, c], []);

      final [_, orphan, _] = shell.stackOf(list);
      shell.takeRoad(ColumnSeat(shell, list, orphan), road([d]));
      expectColumns([d, b, c], []);
      expect(shell.section, d);
      shell.takeRoad(top(), []);
      expectColumns([c], []);
    });

    testWidgets('a second click on a row does not stack or replace its page, '
        'and a page nothing names is a new one each time', (tester) async {
      await mount(tester);
      open(allNotes);
      open(note);
      open(folder, from: list);
      open(folder, from: detail);
      final kept = [...shell.stackOf(list), ...shell.stackOf(detail)];
      for (final from in [list, detail]) {
        final again = open(folder, from: from);
        await tester.pump();
        expect(again, [null]);
        expect(shell.landed, from);
      }
      expect([...shell.stackOf(list), ...shell.stackOf(detail)], kept);

      open(other);
      final shown = shell.stackOf(detail).single;
      open(other);
      expect(shell.stackOf(detail).single, same(shown));
      open(note);
      expect(shell.stackOf(detail).single, isNot(same(shown)));

      openUnstamped(UnstampedPage.newNote);
      final unnamed = shell.stackOf(detail).single;
      openUnstamped(UnstampedPage.newNote);
      expect(shell.stackOf(detail).single, isNot(same(unnamed)));
      openUnstamped(UnstampedPage.check);
      openUnstamped(UnstampedPage.check);
      expectColumns([allNotes, folder, null, null], [null]);
    });

    testWidgets('a page that lies under others of its column is gone back to, '
        'whichever column asks, and is the page it was', (tester) async {
      await mount(tester);
      open(allNotes);
      open(folder, from: list);
      open(inner, from: list);
      final inList = shell.stackOf(list);
      open(note);
      final shown = shell.stackOf(detail).single;
      var askedAgain = 0;
      shell.listAskedAgain.addListener(() => askedAgain++);

      for (final from in [list, detail, null]) {
        final over = [open(folder, from: detail), open(inner, from: detail)];
        expectColumns([allNotes, folder, inner], [note, folder, inner]);
        final revision = shell.revision;

        final again = open(note, from: from);
        expect(shell.landed, detail);
        expect(shell.revision, revision + 1);
        expect(shell.stackOf(detail), [same(shown)]);
        await tester.pump();
        expect([again, ...over], everyElement([null]));
        expect(askedAgain, 1, reason: 'the list asked first, and once');
      }
      expect(shell.stackOf(list), inList);

      open(folder);
      expect(shell.landed, list);
      expect(shell.stackOf(list), inList.take(2));
      expect(shell.stackOf(detail), [same(shown)]);
    });

    testWidgets('a page that has another destination from now on moves '
        'nothing, covered or not, and is found there', (tester) async {
      await mount(tester);
      open(allNotes);
      openUnstamped(UnstampedPage.newNote);
      final page = shell.stackOf(detail).single;
      open(folder, from: detail);
      final columns = [shell.stackOf(list), shell.stackOf(detail)];
      open(folder, from: list);
      await shell.leaveTop(list);
      final before = (shell.revision, shell.landed);
      var heard = 0;
      shell.addListener(() => heard++);

      ColumnSeat(shell, detail, page).nowShows(note);
      expect(heard, 1, reason: 'the history stores where it is found');
      expect((shell.revision, shell.landed), before);
      expect([shell.stackOf(list), shell.stackOf(detail)], columns);
      expect(shell.path, [allNotes, note, folder]);

      open(note);
      expect(shell.stackOf(detail), [same(page)]);
      ColumnSeat(shell, detail, page).nowShows(other);
      expect(shell.path, [allNotes, other]);

      open(note);
      expect(shell.stackOf(detail).single, isNot(same(page)));
      heard = 0;
      ColumnSeat(shell, detail, page).nowShows(other);
      expect(heard, 0, reason: 'it is gone');
    });

    testWidgets('a renamed folder and a moved note are the pages they were', (
      tester,
    ) async {
      await mount(tester);
      open(allNotes);
      open(
        NavDestination.folder(folderId: 'same', title: 'Old'),
        from: list,
      );
      open(NavDestination.note(noteId: 'same', folderId: 'old'));
      final kept = [...shell.stackOf(list), ...shell.stackOf(detail)];

      open(
        NavDestination.folder(folderId: 'same', title: 'New'),
        from: list,
      );
      open(NavDestination.note(noteId: 'same', folderId: 'new'));

      expect([...shell.stackOf(list), ...shell.stackOf(detail)], kept);
    });

    testWidgets("the section asked for again takes the list back to its first "
        'page, and the detail keeps what it shows', (tester) async {
      await mount(tester);
      open(allNotes);
      final first = shell.stackOf(list).single;
      final above = open(folder, from: list);
      final further = open(inner, from: list);
      open(note);
      open(folder, from: detail);
      final beside = shell.stackOf(detail);
      var heard = 0;
      shell.addListener(() => heard++);

      final again = open(allNotes);
      expect(shell.landed, list);
      await tester.pump();

      expect(shell.stackOf(list), [same(first)]);
      expect(shell.stackOf(detail), beside);
      expect([again, above, further], everyElement([null]));
      expect(heard, 1);

      open(allNotes);
      expect(heard, 1, reason: 'its page is on top already');
    });

    testWidgets('the way back is per column, never from its only page, and '
        'hands the result over', (tester) async {
      await mount(tester);
      open(allNotes);
      final inList = open(folder, from: list);
      open(note);
      final inDetail = open(inner, from: detail);
      final revision = shell.revision;

      expect(await shell.leaveTop(list, 'list'), isTrue);
      expectColumns([allNotes], [note, inner]);
      expect(await shell.leaveTop(detail, 'detail'), isTrue);
      expectColumns([allNotes], [note]);
      expect(inList, ['list']);
      expect(inDetail, ['detail']);
      expect(shell.revision, revision + 2);

      expect(await shell.leaveTop(list), isFalse);
      expect(await shell.leaveTop(detail), isFalse);
      expectColumns([allNotes], [note]);
      expect(shell.revision, revision + 2);
    });

    testWidgets('with no page to ask from, back goes through the detail and '
        'then the list, and not under a popup', (tester) async {
      final navigator = await mount(tester);
      expect(shell.canGoBack, isFalse);
      open(allNotes);
      open(folder, from: list);
      open(note);
      open(inner, from: detail);
      expect(shell.canGoBack, isTrue);

      navigator.push(
        RawDialogRoute<void>(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const SizedBox.shrink(),
        ),
      );
      expect(shell.canGoBack, isFalse);
      expect(shell.backSeat, isNull);
      navigator.pop();

      for (final (column, page) in [(detail, inner), (list, folder)]) {
        final seat = shell.backSeat!;
        expect((seat.column, seat.entry.destination), (column, page));
        await shell.leaveSeat(seat);
      }
      expectColumns([allNotes], [note]);
      expect(shell.canGoBack, isFalse);
      await tester.pumpAndSettle();
    });

    testWidgets("a page takes itself away, the detail's only one too, but "
        "never the section's", (tester) async {
      await mount(tester);
      ColumnSeat top(ShellColumn column) =>
          ColumnSeat(shell, column, shell.stackOf(column).last);
      open(allNotes);
      final opened = open(note);

      top(detail).leave('saved');
      await tester.pump();
      expect(opened, ['saved']);
      expectColumns([allNotes], []);

      top(list).leave();
      expectColumns([allNotes], []);
      open(calendar);
      top(detail).leave();
      expectColumns([], [calendar]);
      shell.showRoot();
      top(list).leave();
      expectColumns([null], []);
    });

    testWidgets('what is picked is of the list that is shown, each has its '
        'own, and it goes with its page', (tester) async {
      await mount(tester);
      final ended = <String>[];
      ColumnSeat seat() => ColumnSeat(shell, list, shell.stackOf(list).last);
      void pick(ColumnSeat seat, int? count, String name) =>
          seat.showPicked(count, onCancel: () => ended.add(name));

      open(allNotes);
      final below = seat();
      pick(below, 2, 'below');
      var heard = 0;
      shell.addListener(() => heard++);
      expect(shell.picked?.count, 2);
      open(folder, from: list);
      expect(shell.picked, isNull);
      final above = seat();
      pick(above, null, 'above');
      expect(heard, 1, reason: 'the page alone: nothing was picked in it');
      pick(above, 1, 'above');
      expect(shell.picked?.count, 1);
      pick(below, 3, 'below');
      expect(shell.picked?.count, 1, reason: 'said under the one shown');

      await shell.leaveTop(list);
      expect(shell.picked?.count, 3);
      pick(above, 4, 'above');
      expect(shell.picked?.count, 3, reason: 'said by a page that is gone');
      expect(ended, isEmpty);

      // A page beside the list is opened to be seen.
      open(note);
      expect(ended, ['below']);
      expect(shell.picked, isNull);

      pick(below, 1, 'below');
      open(calendar);
      expect(ended, ['below'], reason: 'its page is gone, and hears nothing');
      open(allNotes);
      expect(shell.picked, isNull);
    });

    testWidgets("the path is the list's pages and then the detail's, without "
        'the root browser', (tester) async {
      await mount(tester);
      open(folder);
      expect(shell.section, isNull);
      expect(shell.path, [folder]);

      open(allNotes);
      open(note);
      open(folder, from: list);
      openUnstamped(UnstampedPage.check, from: detail);
      open(inner, from: detail);
      expect(shell.path, [allNotes, folder, note, null, inner]);

      open(calendar);
      expect(shell.path, [calendar]);
    });
  });

  group('a section whose list lists no notes', () {
    const allNotes = NavDestination(NavDestinationKind.allNotes);
    const charts = NavDestination(NavDestinationKind.charts);
    final chart = NavDestination.chart(chartId: 'c1');
    final note = NavDestination.note(noteId: 'n1', folderId: 'f1');
    const list = ShellColumn.list;
    const detail = ShellColumn.detail;

    void open(NavDestination to, {ShellColumn? from}) => unawaited(
      shell.place<Object?>(null, page, to, null, fromColumn: from),
    );

    List<NavDestination?> inColumn(ShellColumn column) => [
      for (final entry in shell.stackOf(column)) entry.destination,
    ];

    testWidgets('is Charts or Checks, and a section without a list is as '
        'little of notes', (tester) async {
      await mount(tester);
      expect(shell.listsNotes, isTrue, reason: 'Root');
      for (final (place, lists) in [
        (allNotes, true),
        (charts, false),
        (const NavDestination(NavDestinationKind.calendarChecks), false),
        (const NavDestination(NavDestinationKind.recentNotes), true),
        (calendar, false),
        (NavDestination.folder(folderId: 'f1', title: 'Training'), true),
      ]) {
        open(place);
        expect(shell.listsNotes, lists, reason: '$place');
        expect(shell.hasSearchField, lists, reason: '$place');
      }
    });

    testWidgets('has nothing laid over it that a search of the notes found', (
      tester,
    ) async {
      await mount(tester);
      open(charts);
      expect(shell.showFound(page), isNull);
      expect(inColumn(list), [charts]);
      open(allNotes);
      expect(shell.showFound(page), isNotNull);
      expect(shell.listsNotes, isTrue);
    });

    testWidgets('a chart on top of the detail is without the field, which is '
        'there again with the note under it, or one over it', (tester) async {
      await mount(tester);
      open(allNotes);
      open(note);
      expect(shell.hasSearchField, isTrue);
      open(chart, from: detail);
      expect(inColumn(detail), [note, chart]);
      expect(shell.listsNotes, isTrue);
      expect(shell.hasSearchField, isFalse);
      open(NavDestination.note(noteId: 'n2', folderId: 'f1'), from: detail);
      expect(shell.hasSearchField, isTrue);
      await shell.leaveTop(detail);
      expect(shell.hasSearchField, isFalse);
      await shell.leaveTop(detail);
      expect(shell.hasSearchField, isTrue);

      open(chart, from: list);
      expect(inColumn(detail), [chart], reason: "a row's takes its place");
      expect(shell.hasSearchField, isFalse);
    });

    testWidgets('room for the field is made of the charts on top of the '
        'detail, and of nothing in Charts', (tester) async {
      await mount(tester);
      open(allNotes);
      open(note);
      shell.makeRoomForSearch();
      expect(inColumn(detail), [note]);
      open(chart, from: detail);
      open(NavDestination.chart(chartId: 'c2'), from: detail);
      shell.makeRoomForSearch();
      expect(inColumn(detail), [note]);

      open(chart, from: list);
      shell.makeRoomForSearch();
      expect(inColumn(detail), isEmpty);

      open(charts);
      open(chart, from: list);
      shell.makeRoomForSearch();
      expect(inColumn(detail), [chart]);
    });
  });

  group('every page of a panel asked before a road', () {
    const settings = NavDestination(NavDestinationKind.settings);
    const sync = NavDestination(NavDestinationKind.syncSettings);
    const text = NavDestination(NavDestinationKind.markdownSettings);

    late List<NavDestinationKind> asked;
    late Completer<bool> answer;
    late List<Object> left;

    /// Three pages that each have something to lose until they have said yes.
    Future<NavigatorState> mountPanel(WidgetTester tester) async {
      shell.dispose();
      shell = ShellController.panel(
        places: const {},
        road: [
          for (final destination in [settings, sync, text])
            (page: page, destination: destination),
        ],
      );
      asked = [];
      left = [];
      for (final entry in shell.stackOf(ShellColumn.detail)) {
        var isClean = false;
        ColumnSeat(shell, ShellColumn.detail, entry).guard(
          isClean: () => isClean,
          ask: (_) async {
            asked.add(entry.destination!.kind);
            return isClean = await (answer = Completer<bool>()).future;
          },
        );
      }
      return mount(tester);
    }

    void leave({NavDestination? to, Route<dynamic>? from}) => unawaited(
      shell.leaveAll(() => left.add('gone'), to: to, from: from).then(left.add),
    );

    Future<void> say(WidgetTester tester, bool mayGo) async {
      answer.complete(mayGo);
      await tester.pump();
    }

    testWidgets('that goes to one of them asks those over it alone', (
      tester,
    ) async {
      await mountPanel(tester);
      leave(to: settings);
      await tester.pump();
      await say(tester, true);
      expect(asked, [text.kind, sync.kind]);
      expect(left, isEmpty);
      await say(tester, true);
      expect(asked, hasLength(2));
      expect(left, ['gone', true]);
    });

    for (final to in [alerts, null]) {
      testWidgets(
        'that goes to ${to == null ? 'no page of it' : 'one it has '
                  'not'} asks them all, and a no of the last ends it',
        (tester) async {
          await mountPanel(tester);
          leave(to: to);
          await tester.pump();
          await say(tester, true);
          await say(tester, true);
          expect(asked, [text.kind, sync.kind, settings.kind]);
          await say(tester, false);
          expect(left, [false]);
        },
      );
    }

    testWidgets('that starts on what lies over the panel asks from there, and '
        'from nowhere else', (tester) async {
      final navigator = await mountPanel(tester);
      final over = blank();
      unawaited(navigator.push(over));
      await tester.pumpAndSettle();
      leave();
      await tester.pump();
      expect(asked, isEmpty);
      expect(left, [false]);

      left.clear();
      leave(to: sync, from: over);
      await tester.pump();
      expect(asked, [text.kind]);
      await say(tester, true);
      expect(left, ['gone', true]);
    });

    for (final isCovered in [false, true]) {
      testWidgets(
        'is dropped by what came over ${isCovered ? 'the page it '
                  'starts on' : 'the panel'} in the meantime, though they all '
        'said yes',
        (tester) async {
          final navigator = await mountPanel(tester);
          final over = blank();
          if (isCovered) {
            unawaited(navigator.push(over));
            await tester.pumpAndSettle();
          }
          leave(to: sync, from: isCovered ? over : null);
          await tester.pump();
          unawaited(navigator.push(blank()));
          await tester.pumpAndSettle();
          expect(left, isEmpty);
          await say(tester, true);
          expect(left, [false]);
          expect(shell.stackOf(ShellColumn.detail), hasLength(3));
        },
      );
    }
  });

  testWidgets('a rule hears the column that asked', (tester) async {
    final asked = <ShellColumn?>[];
    shell.dispose();
    shell = ShellController(
      root: root,
      places: {
        NavDestinationKind.alerts: (from) {
          asked.add(from);
          return PagePlace.root;
        },
      },
    );
    late BuildContext seated;
    late BuildContext outside;
    final home =
        PageRouteBuilder<void>(
              pageBuilder: (context, animation, secondaryAnimation) {
                outside = context;
                return ShellSeat(
                  seat: ColumnSeat(shell, ShellColumn.list, ColumnEntry(root)),
                  child: Builder(
                    builder: (context) {
                      seated = context;
                      return const SizedBox.shrink();
                    },
                  ),
                );
              },
            )
            as ModalRoute<void>;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Navigator(onGenerateRoute: (_) => home),
      ),
    );
    shell.attach(mounted, home);

    shell.place<void>(seated, page, alerts, null);
    shell.place<void>(outside, page, alerts, null);
    shell.place<void>(null, page, alerts, null);
    shell.place<void>(null, page, alerts, null, fromColumn: ShellColumn.detail);

    expect(asked, [ShellColumn.list, null, null, ShellColumn.detail]);
  });

  // What an event clicked in another section opens (V1 and V21 of
  // `docs/macos-overview.md`).
  group('a page that covers the list', () {
    const checks = NavDestination(NavDestinationKind.calendarChecks);
    const allNotes = NavDestination(NavDestinationKind.allNotes);
    final note = NavDestination.note(noteId: 'n1', folderId: 'f1');
    const list = ShellColumn.list;
    const detail = ShellColumn.detail;
    const check = SizedBox(key: ValueKey('check'));
    const week = SizedBox(key: ValueKey('week'));
    const over = SizedBox(key: ValueKey('over'));

    void open(NavDestination to) =>
        unawaited(shell.place<Object?>(null, page, to, null));

    Future<Object?> lay(Widget page, UnstampedPage kind, [ShellColumn? from]) =>
        shell.place<Object?>(null, page, null, kind, fromColumn: from)!;

    List<Widget> inColumn(ShellColumn column) => [
      for (final entry in shell.stackOf(column)) entry.page,
    ];

    /// Checks with one open, and the calendar that a click in it asked for.
    Future<void> showCovered(WidgetTester tester) async {
      await mount(tester);
      open(checks);
      unawaited(lay(check, UnstampedPage.check, list));
      unawaited(lay(week, UnstampedPage.occurrence, detail));
    }

    ColumnSeat seatIn(ShellColumn column) =>
        ColumnSeat(shell, column, shell.stackOf(column).last);

    testWidgets('keeps the list and what was open beside it, is no section '
        'and no place the next launch opens, and the list is not shown', (
      tester,
    ) async {
      await mount(tester);
      open(checks);
      unawaited(lay(check, UnstampedPage.check, list));
      expect(shell.covering, isNull);
      expect((shell.isListCovered, shell.isSectionShown), (false, true));
      final row = seatIn(list);
      expect(row.isShown, isTrue);

      unawaited(lay(week, UnstampedPage.occurrence, detail));
      expect(shell.section, checks);
      expect(shell.path, [checks, null, null]);
      expect(inColumn(list), [page]);
      expect(inColumn(detail), [check, week]);
      expect(shell.covering?.page, same(week));
      expect(shell.covering?.kind, UnstampedPage.occurrence);
      expect(
        (shell.isListCovered, shell.isSectionShown, shell.isCoveringShown),
        (true, false, true),
      );
      expect(row.isShown, isFalse);
      expect(seatIn(detail).isShown, isTrue);
    });

    testWidgets('lies over the page of a section without a list, which has a '
        'way back as any page has', (tester) async {
      await mount(tester);
      open(const NavDestination(NavDestinationKind.calendarReport));
      unawaited(lay(week, UnstampedPage.occurrence, detail));
      expect(shell.section?.kind, NavDestinationKind.calendarReport);
      expect(shell.isListCovered, isFalse);
      expect((shell.isSectionShown, shell.isCoveringShown), (false, true));
      expect(await shell.leaveTop(detail), isTrue);
      expect(shell.isSectionShown, isTrue);
      expect(shell.covering, isNull);
    });

    testWidgets('over a list of notes goes for the search, with what lies over '
        'it: the list is there, and its field', (tester) async {
      await mount(tester);
      open(allNotes);
      open(note);
      unawaited(lay(week, UnstampedPage.occurrence, detail));
      unawaited(lay(over, UnstampedPage.reportDetail, detail));
      expect(shell.hasSearchField, isFalse);
      shell.makeRoomForSearch();
      expect(shell.isListCovered, isFalse);
      expect((shell.listsNotes, shell.hasSearchField), (true, true));
      expect(inColumn(list), [page]);
      expect(shell.stackOf(detail).single.destination, note);
    });

    testWidgets('is asked before it goes for the search, and keeps the field '
        'away where it stays', (tester) async {
      await mount(tester);
      open(allNotes);
      unawaited(lay(week, UnstampedPage.occurrence, detail));
      for (final mayGo in [false, true]) {
        final answer = Completer<bool>();
        var isClean = false;
        final release = seatIn(detail).guard(
          isClean: () => isClean,
          ask: (reason) {
            expect(reason, LeaveReason.back);
            return answer.future;
          },
        );
        shell.makeRoomForSearch();
        await tester.pump();
        expect(shell.isListCovered, isTrue);
        isClean = mayGo;
        answer.complete(mayGo);
        await tester.pump();
        expect(shell.hasSearchField, mayGo);
        release();
      }
    });

    testWidgets('goes back to the list and what was beside it', (tester) async {
      await showCovered(tester);
      final row = seatIn(list);
      final top = seatIn(detail);
      expect(top.below, same(row.entry), reason: "the list's bar names it");
      expect(shell.hasPageBelow(top), isTrue);
      expect(shell.backSeat?.entry, same(top.entry));
      expect(await shell.leaveTop(detail), isTrue);
      expect(inColumn(detail), [check]);
      expect((shell.isListCovered, shell.isSectionShown), (false, true));
      expect(shell.backSeat, isNull);
    });

    testWidgets('has its way back to the list where what was open beside it '
        'has gone', (tester) async {
      await showCovered(tester);
      ColumnSeat(shell, detail, shell.stackOf(detail).first).leave();
      expect(inColumn(detail), [week]);
      expect(shell.isListCovered, isTrue);
      expect(shell.hasPageBelow(seatIn(detail)), isTrue);
      expect(shell.backSeat?.entry.page, same(week));
      expect(await shell.leaveTop(detail), isTrue);
      expect(inColumn(detail), isEmpty);
      expect(inColumn(list), [page]);
    });

    for (final from in [detail, null]) {
      testWidgets('keeps the list away under a page over it, which goes there '
          'asked for by ${from?.name ?? 'no column'}', (tester) async {
        await showCovered(tester);
        unawaited(lay(over, UnstampedPage.reportDetail, from));
        expect(inColumn(list), [page]);
        expect(inColumn(detail), [check, week, over]);
        expect((shell.isListCovered, shell.isCoveringShown), (true, false));
        expect(shell.covering?.page, same(week));
        await shell.leaveTop(detail);
        expect(shell.isCoveringShown, isTrue);
      });
    }

    testWidgets("goes with what lies over it for the section's own page, which "
        'has the check beside it still', (tester) async {
      await showCovered(tester);
      unawaited(lay(over, UnstampedPage.reportDetail, detail));
      shell.showSection();
      await tester.pump();
      expect(inColumn(detail), [check]);
      expect(shell.isSectionShown, isTrue);
    });

    testWidgets('is brought back from under what lies over it, and not laid a '
        'second time', (tester) async {
      await showCovered(tester);
      unawaited(lay(over, UnstampedPage.reportDetail, detail));
      final before = shell.revision;
      shell.showCovering();
      await tester.pump();
      expect(inColumn(detail), [check, week]);
      expect(shell.isCoveringShown, isTrue);
      expect(shell.revision, isNot(before), reason: 'asked for, as a pick is');
    });

    testWidgets('goes with another section, and with what is opened beside the '
        'list', (tester) async {
      await showCovered(tester);
      unawaited(lay(check, UnstampedPage.check, list));
      expect(inColumn(detail), [check]);
      expect(shell.isListCovered, isFalse);
      unawaited(lay(week, UnstampedPage.occurrence, detail));
      open(calendar);
      expect(inColumn(detail), [page]);
      expect(shell.covering, isNull);
    });

    testWidgets("asks before it goes for the section's own page, and stays "
        'with what it holds', (tester) async {
      await showCovered(tester);
      final answer = Completer<bool>();
      var isClean = false;
      seatIn(detail).guard(
        isClean: () => isClean,
        ask: (reason) {
          expect(reason, LeaveReason.section);
          return answer.future;
        },
      );
      shell.showSection();
      await tester.pump();
      expect(shell.isListCovered, isTrue);
      isClean = true;
      answer.complete(true);
      await tester.pump();
      expect(shell.isSectionShown, isTrue);
      expect(inColumn(detail), [check]);
    });
  });
}
