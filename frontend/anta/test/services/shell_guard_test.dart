import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/shell_controller.dart';

/// The guard of a seated page: who is asked before a column disposes it, and
/// what a refusal, a newer pick and a slow answer leave behind.
void main() {
  const calendar = NavDestination(NavDestinationKind.calendar);
  const alerts = NavDestination(NavDestinationKind.alerts);
  const report = NavDestination(NavDestinationKind.calendarReport);

  /// The one with a list column.
  const allNotes = NavDestination(NavDestinationKind.allNotes);
  const page = SizedBox();
  const list = ShellColumn.list;
  const detail = ShellColumn.detail;

  late ShellController shell;
  late int heard;

  setUp(() {
    shell = ShellController(
      root: const SizedBox(),
      places: {
        ...shellPlaces,
        NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
        UnstampedPage.check: (_) => PagePlace.deeper,
        UnstampedPage.reportDetail: (_) => PagePlace.detail,
      },
    );
    heard = 0;
    shell.addListener(() => heard++);
  });
  tearDown(() => shell.dispose());

  Future<void> mount(WidgetTester tester) async {
    final home =
        PageRouteBuilder<void>(
              pageBuilder: (context, animation, secondaryAnimation) => page,
            )
            as ModalRoute<void>;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Navigator(onGenerateRoute: (_) => home),
      ),
    );
    shell.attach('mounted', home);
  }

  /// The top page of the detail, or of the list with nothing beside it.
  ColumnSeat topSeat() {
    final column = shell.stackOf(ShellColumn.detail).isEmpty
        ? ShellColumn.list
        : ShellColumn.detail;
    return ColumnSeat(shell, column, shell.stackOf(column).last);
  }

  /// Opens [place] and collects what its future answers.
  List<Object?> pick(NavDestination place) {
    final answers = <Object?>[];
    shell.place<Object?>(null, page, place, null)!.then(answers.add);
    return answers;
  }

  /// Seats a page over the top one of the column [from], by default the one
  /// that has the section's page.
  ColumnEntry cover({ShellColumn? from}) {
    unawaited(
      shell.place<void>(
        null,
        page,
        null,
        UnstampedPage.check,
        fromColumn: from,
      ),
    );
    return shell.stackOf(shell.landed!).last;
  }

  /// Replaces what the detail column shows, and collects what its future
  /// answers.
  List<Object?> replace() {
    final answers = <Object?>[];
    shell
        .place<Object?>(null, page, null, UnstampedPage.reportDetail)!
        .then(answers.add);
    return answers;
  }

  group('asked', () {
    testWidgets('for another section and for Root, which wait for the yes', (
      tester,
    ) async {
      await mount(tester);
      for (final (go, landed) in <(VoidCallback, NavDestination?)>[
        (() => pick(alerts), alerts),
        (shell.showRoot, null),
      ]) {
        pick(calendar);
        final guard = _Guard(topSeat());
        final before = heard;

        go();
        await tester.pump();
        expect(guard.asked, [LeaveReason.section]);
        expect((shell.section, heard), (calendar, before));

        guard.answer(true);
        await tester.pump();
        expect((shell.section, heard), (landed, before + 1));
        shell.showRoot();
      }
    });

    testWidgets('on the root browser too, when a section is picked', (
      tester,
    ) async {
      await mount(tester);
      final guard = _Guard(topSeat());

      pick(calendar);
      expect(shell.section, isNull);
      guard.answer(true);
      await tester.pump();

      expect(shell.section, calendar);
    });

    testWidgets('for the way back, of the top page alone', (tester) async {
      await mount(tester);
      pick(calendar);
      final below = _Guard(topSeat());
      final entry = cover();
      final above = _Guard(topSeat());
      Object? result;
      unawaited(entry.left.then((value) => result = value));

      final back = shell.leaveTop(ShellColumn.detail, 'done');
      await tester.pump();
      expect(above.asked, [LeaveReason.back]);
      expect(shell.stackOf(ShellColumn.detail), hasLength(2));

      above.answer(true);
      expect(await back, isTrue);
      await tester.pump();
      expect(result, 'done');
      expect(below.asked, isEmpty);
      expect(shell.stackOf(ShellColumn.detail), hasLength(1));
      expect(shell.section, calendar);
    });

    testWidgets('nobody, by the row already selected', (tester) async {
      await mount(tester);
      pick(calendar);
      final guard = _Guard(topSeat());

      final answers = pick(calendar);
      await tester.pump();

      expect(answers, [null]);
      expect(guard.asked, isEmpty);
    });
  });

  group('refused', () {
    testWidgets('nothing changes, and the page that was asked for is told so', (
      tester,
    ) async {
      await mount(tester);
      final first = pick(calendar);
      final entry = shell.stackOf(ShellColumn.detail).single;
      final guard = _Guard(topSeat());
      final page = _Aware();
      shell.listen(page, topSeat());
      final before = heard;

      final answers = pick(alerts);
      guard.answer(false);
      await tester.pump();

      expect(answers, [null]);
      expect(first, isEmpty, reason: 'the page is still there');
      expect(shell.section, calendar);
      expect(shell.path, [calendar]);
      expect(shell.stackOf(ShellColumn.detail).single, same(entry));
      expect(page.told, ['didPush']);
      expect(heard, before);
      expect(shell.revision, 2, reason: 'a pick is a pick, refused or not');

      // Asked anew the next time.
      shell.showRoot();
      guard.answer(true);
      await tester.pump();
      expect(guard.asked, hasLength(2));
      expect(shell.section, isNull);
      expect(page.told, ['didPush', 'didPop']);
    });

    testWidgets('the way back answers no, and the page stays', (tester) async {
      await mount(tester);
      pick(calendar);
      final entry = cover();
      final guard = _Guard(topSeat());

      final back = shell.leaveTop(ShellColumn.detail);
      guard.answer(false);

      expect(await back, isFalse);
      expect(shell.stackOf(ShellColumn.detail).last, same(entry));
    });

    testWidgets('by an ask that throws, at once or later, which is reported', (
      tester,
    ) async {
      await mount(tester);
      pick(calendar);
      for (final ask in <LeaveAsk>[
        (_) => throw StateError('at once'),
        (_) async {
          await Future<void>.value();
          throw StateError('later');
        },
      ]) {
        final leave = topSeat().guard(isClean: () => false, ask: ask);
        final answers = pick(alerts);
        await tester.pump();

        expect(tester.takeException(), isStateError);
        expect(answers, [null]);
        expect(shell.section, calendar);
        leave();
      }
    });

    testWidgets('by a yes of a page that is not clean, which is reported', (
      tester,
    ) async {
      await mount(tester);
      pick(calendar);
      var asked = 0;
      topSeat().guard(
        isClean: () => false,
        ask: (_) async {
          asked++;
          return true;
        },
      );

      final answers = pick(alerts);
      await tester.pump();

      expect(tester.takeException(), isStateError);
      expect(answers, [null]);
      expect(shell.section, calendar);
      expect(asked, 1);
    });
  });

  group('clean', () {
    testWidgets('pages are not asked: a section and a way back go in the same '
        'call', (tester) async {
      await mount(tester);
      pick(calendar);
      final below = _Guard(topSeat(), isClean: true);
      cover();
      final above = _Guard(topSeat(), isClean: true);

      unawaited(shell.leaveTop(ShellColumn.detail));
      expect(shell.stackOf(ShellColumn.detail), hasLength(1));
      pick(alerts);
      expect(shell.section, alerts);
      expect([...above.asked, ...below.asked], isEmpty);
    });

    testWidgets('one goes in the same call though an older ask of it still '
        'runs, whose answer then touches nothing', (tester) async {
      await mount(tester);
      pick(calendar);
      final guard = _Guard(topSeat());
      final overtaken = pick(alerts);

      // Its write is done, and its future is not told yet.
      guard.isClean = true;
      pick(report);
      expect(shell.section, report);

      final next = _Guard(topSeat());
      pick(alerts);
      expect(next.asked, [LeaveReason.section], reason: 'nothing to wait for');
      guard.answer(false);
      await tester.pump();
      expect(overtaken, [null]);
      expect(shell.section, report);

      next.answer(true);
      await tester.pump();
      expect(shell.section, alerts);
    });

    testWidgets('is a no when it cannot be read, which is reported', (
      tester,
    ) async {
      await mount(tester);
      pick(calendar);
      final asked = <LeaveReason>[];
      topSeat().guard(
        isClean: () => throw StateError('unread'),
        ask: (reason) async {
          asked.add(reason);
          return false;
        },
      );

      pick(alerts);
      await tester.pump();

      expect(tester.takeException(), isStateError);
      expect(asked, [LeaveReason.section]);
      expect(shell.section, calendar);
    });
  });

  testWidgets('the top page first, its newest guard first, and no further '
      'than the first no', (tester) async {
    await mount(tester);
    pick(calendar);
    final order = <String>[];
    final clean = <String>{};
    var older = false;
    void guard(String name, {ValueGetter<bool>? answers}) => topSeat().guard(
      isClean: () => clean.contains(name),
      ask: (_) async {
        order.add(name);
        final answer = answers?.call() ?? true;
        if (answer) clean.add(name);
        return answer;
      },
    );
    guard('below');
    cover();
    guard('older', answers: () => older);
    guard('newer');

    pick(alerts);
    await tester.pump();
    expect(order, ['newer', 'older']);
    expect(shell.section, calendar);
    expect(shell.stackOf(ShellColumn.detail), hasLength(2));

    order.clear();
    older = true;
    pick(alerts);
    await tester.pump();
    expect(order, ['older', 'below'], reason: 'the newer one is clean since');
    expect(shell.section, alerts);
  });

  testWidgets('what is typed after a yes, while another page is asked, is '
      'asked about again', (tester) async {
    await mount(tester);
    pick(calendar);
    final below = _Guard(topSeat());
    cover();
    final above = _Guard(topSeat());
    pick(alerts);
    above.answer(true);
    await tester.pump();
    expect(below.asked, hasLength(1));

    above.isClean = false;
    below.answer(true);
    await tester.pump();
    expect(shell.section, calendar);
    expect(above.asked, hasLength(2));
    expect(below.asked, hasLength(1));

    above.answer(true);
    await tester.pump();
    expect(shell.section, alerts);
  });

  testWidgets('a page that stays after its yes is guarded as before', (
    tester,
  ) async {
    await mount(tester);
    pick(calendar);
    final below = _Guard(topSeat());
    cover();
    final above = _Guard(topSeat());
    pick(alerts);
    above.answer(true);
    await tester.pump();
    below.answer(false);
    await tester.pump();
    expect(shell.stackOf(ShellColumn.detail), hasLength(2));

    above.isClean = false;
    unawaited(shell.leaveTop(ShellColumn.detail));
    expect(above.asked, [LeaveReason.section, LeaveReason.back]);
    expect(shell.stackOf(ShellColumn.detail), hasLength(2));

    above.answer(true);
    await tester.pump();
    expect(shell.stackOf(ShellColumn.detail), hasLength(1));
  });

  group('an ask that never ends', () {
    testWidgets('is waited for no more once its guard is taken back', (
      tester,
    ) async {
      await mount(tester);
      pick(calendar);
      final guard = _Guard(topSeat());
      final other = _Guard(topSeat());
      pick(alerts);

      other.leave();
      await tester.pump();
      expect(shell.section, calendar);
      expect(guard.asked, [LeaveReason.section], reason: 'the next in turn');

      guard.leave();
      await tester.pump();
      expect(shell.section, alerts);

      final next = _Guard(topSeat());
      pick(report);
      other.answer(false);
      await tester.pump();
      expect(next.asked, hasLength(1));
      next.answer(true);
      await tester.pump();
      expect(shell.section, report);
    });

    testWidgets('does not outlive its shell: the next one starts clean, and a '
        'late answer touches nothing', (tester) async {
      await mount(tester);
      pick(calendar);
      final home = ModalRoute.of(tester.element(find.byType(SizedBox)))!;
      final guard = _Guard(topSeat());
      final answers = pick(alerts);
      final late = guard._answer;

      shell
        ..detach('mounted')
        ..attach('mounted anew', home);
      await tester.pump();
      expect(answers, [null]);
      final newest = pick(report);
      expect(guard.asked, hasLength(2), reason: 'behind no old ask');

      late.complete(false);
      await tester.pump();
      expect(newest, isEmpty);
      guard.answer(true);
      await tester.pump();
      expect(shell.section, report);
    });

    testWidgets('goes with its shell while a pick waits over two columns', (
      tester,
    ) async {
      await mount(tester);
      pick(allNotes);
      final inList = _Guard(ColumnSeat(shell, list, shell.stackOf(list).last));
      replace();
      final inDetail = _Guard(topSeat());
      final kept = [...shell.stackOf(list), ...shell.stackOf(detail)];
      final answers = pick(alerts);
      expect(inDetail.asked, hasLength(1));

      shell.detach('mounted');
      inDetail.answer(true);
      await tester.pump();

      expect(answers, [null]);
      expect(inList.asked, isEmpty);
      expect([...shell.stackOf(list), ...shell.stackOf(detail)], kept);
    });

    testWidgets('is not what an ask that goes back from its own page gets: it '
        'is refused at once', (tester) async {
      await mount(tester);
      pick(calendar);
      final entry = cover();
      final seat = topSeat();
      var isClean = false;
      for (final leave in <FutureOr<void> Function()>[
        () => shell.leaveTop(ShellColumn.detail),
        () => shell.leaveSeat(seat),
      ]) {
        final release = seat.guard(
          isClean: () => isClean,
          ask: (_) async {
            // Past an await too, where a question is put.
            await Future<void>.value();
            await leave();
            return true;
          },
        );
        final back = shell.leaveTop(ShellColumn.detail);
        await tester.pump();

        expect(tester.takeException(), isAssertionError);
        expect(await back, isFalse);
        expect(shell.stackOf(ShellColumn.detail).last, same(entry));
        release();
      }

      // And the shell is none the worse for it.
      isClean = true;
      pick(alerts);
      expect(shell.section, alerts);
    });
  });

  group('a page asked for again', () {
    final note = NavDestination.note(noteId: 'n1', folderId: 'f1');
    final other = NavDestination.note(noteId: 'n2', folderId: 'f1');

    /// Asks for [to] from the detail with a widget of its own, and answers it.
    Widget ask(NavDestination to) {
      final asked = SizedBox(key: UniqueKey());
      unawaited(shell.place<void>(null, asked, to, null, fromColumn: detail));
      return asked;
    }

    /// The note alone beside its list, and what it is told.
    Future<List<Widget>> seatNote(WidgetTester tester) async {
      await mount(tester);
      pick(allNotes);
      ask(note);
      final told = <Widget>[];
      topSeat().whenAskedAgain(told.add);
      return told;
    }

    testWidgets('is handed the widget, on top at once and under others once '
        'it is shown', (tester) async {
      final told = await seatNote(tester);
      expect(told, isEmpty, reason: 'the first ask is the page itself');
      final first = ask(note);
      expect(told, [same(first)]);

      final page = topSeat();
      final aware = _Aware();
      shell.listen(aware, page);
      page.whenAskedAgain((asked) {
        aware.told.add('asked');
        told.add(asked);
      });
      ask(other);
      final over = _Guard(topSeat());
      final second = ask(note);
      expect(told, hasLength(1), reason: 'the page over it is asked first');
      aware.told.clear();
      over.answer(true);
      await tester.pump();
      expect(told, [same(first), same(second)]);
      expect(aware.told, ['didPopNext', 'asked']);
    });

    testWidgets('hears nothing of an ask that was refused, dropped for a newer '
        'one or lost with it, then or later', (tester) async {
      final told = await seatNote(tester);
      final page = topSeat();
      ask(other);
      final over = _Guard(topSeat());
      ask(note);
      over.answer(false);
      await tester.pump();
      expect(told, isEmpty);

      ask(note);
      final newer = ask(note);
      over.answer(true);
      await tester.pump();
      expect(told, [same(newer)]);

      ask(other);
      final again = _Guard(topSeat());
      ask(note);
      page.leave();
      again.answer(true);
      await tester.pump();
      expect(told, [same(newer)]);
    });
  });

  group('a page that takes itself away', () {
    testWidgets('goes at once, asking nobody, and the pick that waits for '
        'another page goes on waiting', (tester) async {
      await mount(tester);
      pick(allNotes);
      final opened = cover();
      final inList = ColumnSeat(shell, list, opened);
      final own = _Guard(inList);
      replace();
      final inDetail = _Guard(topSeat());
      final answers = pick(alerts);
      expect(inDetail.asked, hasLength(1));

      inList.leave('saved');
      expect(shell.stackOf(list), hasLength(1));
      expect(await opened.left, 'saved');
      expect(own.asked, isEmpty);
      expect(shell.section, allNotes);
      expect(answers, isEmpty);

      inDetail.answer(true);
      await tester.pump();
      expect(shell.section, alerts);
      expect(inDetail.asked, hasLength(1));
      expect(own.asked, isEmpty);
    });

    testWidgets('while it is asked has answered, and the next page is asked', (
      tester,
    ) async {
      await mount(tester);
      pick(calendar);
      final below = _Guard(topSeat());
      final entry = cover();
      final asked = _Guard(topSeat());
      pick(alerts);

      topSeat().leave('saved');
      expect(await entry.left, 'saved');
      expect(below.asked, [LeaveReason.section]);
      expect(shell.section, calendar);

      asked.answer(false);
      await tester.pump();
      expect(shell.section, calendar);
      below.answer(true);
      await tester.pump();
      expect(shell.section, alerts);
    });

    testWidgets('from inside its own ask has answered too', (tester) async {
      await mount(tester);
      pick(calendar);
      final entry = cover();
      final seat = topSeat();
      seat.guard(
        isClean: () => false,
        ask: (_) async {
          await Future<void>.value();
          seat.leave('saved');
          return false;
        },
      );

      pick(alerts);
      await tester.pump();

      expect(await entry.left, 'saved');
      expect(shell.section, alerts);
    });

    testWidgets("meets the user's way back from it with its own result", (
      tester,
    ) async {
      await mount(tester);
      pick(calendar);
      final below = _Guard(topSeat());
      final entry = cover();
      final guard = _Guard(topSeat());
      final back = shell.leaveTop(detail, 'back');
      expect(guard.asked, [LeaveReason.back]);

      topSeat().leave('saved');

      expect(await back, isTrue);
      expect(await entry.left, 'saved');
      expect(shell.stackOf(detail), hasLength(1));

      // Nothing is left to wait for.
      pick(alerts);
      expect(below.asked, [LeaveReason.section]);
      guard.answer(true);
      below.answer(true);
      await tester.pump();
      expect(shell.section, alerts);
    });

    testWidgets("from beneath one whose way back waits keeps the column's only "
        'page', (tester) async {
      await mount(tester);
      pick(allNotes);
      replace();
      final beneath = topSeat();
      final top = cover(from: detail);
      final guard = _Guard(topSeat());
      final back = shell.leaveTop(detail);

      beneath.leave();
      guard.answer(true);

      expect(await back, isFalse);
      expect(shell.stackOf(detail), [same(top)]);
      expect(shell.hasPageBelow(topSeat()), isFalse);
    });

    testWidgets('from the bottom of a column makes the next one the first, '
        'which a way back to the first keeps', (tester) async {
      await mount(tester);
      pick(allNotes);
      for (final further in [true, false]) {
        replace();
        final first = topSeat();
        final next = cover(from: detail);
        if (further) cover(from: detail);
        final top = _Guard(topSeat());
        shell.leaveToFirst(detail);

        first.leave();
        top.answer(true);
        await tester.pump();

        expect(shell.stackOf(detail), [same(next)]);
      }
    });

    testWidgets('from beneath another leaves that one standing, and tells no '
        'page but itself', (tester) async {
      await mount(tester);
      pick(allNotes);
      replace();
      for (final column in ShellColumn.values) {
        final first = shell.stackOf(column).single;
        final covered = cover(from: column);
        final top = cover(from: column);
        final told = {
          for (final entry in [first, covered, top]) entry: _Aware(),
        };
        for (final MapEntry(key: entry, value: page) in told.entries) {
          shell.listen(page, ColumnSeat(shell, column, entry));
          page.told.clear();
        }

        ColumnSeat(shell, column, covered).leave('done');

        expect(await covered.left, 'done');
        expect(shell.stackOf(column), [same(first), same(top)]);
        expect(told[covered]!.told, ['didPop']);
        expect([...told[first]!.told, ...told[top]!.told], isEmpty);

        ColumnSeat(shell, column, covered).leave();
        expect(shell.stackOf(column), hasLength(2), reason: 'gone already');
        await shell.leaveTop(column);
        expect(told[first]!.told, ['didPopNext']);
      }
    });
  });

  group("a section's own page that takes itself away", () {
    ColumnSeat sectionSeat() =>
        ColumnSeat(shell, list, shell.stackOf(list).first);

    testWidgets('gives way to Root under what lies over it, asking nobody, '
        'and the detail keeps its page', (tester) async {
      await mount(tester);
      final answers = pick(allNotes);
      final gone = sectionSeat();
      final own = _Guard(gone);
      final over = cover();
      replace();
      final beside = shell.stackOf(detail).single;
      final before = (shell.revision, heard);

      gone.leaveSection();
      await tester.pump();

      expect(shell.section, isNull);
      expect(shell.path, [null, null], reason: 'the two stubs, and no Root');
      expect(shell.stackOf(list), [isNot(same(gone.entry)), same(over)]);
      expect(shell.stackOf(detail), [same(beside)]);
      expect(answers, [null]);
      expect(own.asked, isEmpty);
      expect((shell.revision, heard), (before.$1 + 1, before.$2 + 1));

      // Gone, over another, beside the list, Root itself.
      final now = [...shell.stackOf(list), ...shell.stackOf(detail)];
      for (final seat in [
        gone,
        ColumnSeat(shell, list, over),
        ColumnSeat(shell, detail, beside),
        sectionSeat(),
      ]) {
        seat.leaveSection();
      }
      expect([...shell.stackOf(list), ...shell.stackOf(detail)], now);
      expect(heard, before.$2 + 1);

      await shell.leaveTop(list);
      expect(shell.stackOf(list), [same(now.first)]);
    });

    testWidgets('leaves a pick that waits for another page waiting', (
      tester,
    ) async {
      await mount(tester);
      pick(allNotes);
      replace();
      final beside = _Guard(topSeat());
      final answers = pick(alerts);

      sectionSeat().leaveSection();
      await tester.pump();
      expect(shell.section, isNull);
      expect(answers, isEmpty);

      beside.answer(true);
      await tester.pump();
      expect(shell.section, alerts);
      expect(beside.asked, hasLength(1));
    });

    testWidgets('while it is asked has answered', (tester) async {
      await mount(tester);
      pick(allNotes);
      final asked = _Guard(sectionSeat());
      pick(alerts);
      expect(asked.asked, hasLength(1));

      sectionSeat().leaveSection();
      expect(shell.section, alerts);
    });

    testWidgets('has none to leave where a section has no list', (
      tester,
    ) async {
      await mount(tester);
      pick(calendar);
      topSeat().leaveSection();

      expect(shell.section, calendar);
    });
  });

  group('a folder that takes its new road', () {
    ({Widget page, NavDestination destination}) on(String id) => (
      page: page,
      destination: NavDestination.folder(folderId: id, title: id),
    );
    List<String?> folders() => [
      for (final entry in shell.stackOf(list)) entry.destination?.folderId,
    ];

    testWidgets('asks nobody, and the pick that waits for a page beside it '
        'goes on waiting', (tester) async {
      await mount(tester);
      for (final mayGo in [false, true]) {
        unawaited(shell.placeRoad([on('a'), on('b')]));
        final own = _Guard(topSeat());
        final below = _Guard(ColumnSeat(shell, list, shell.stackOf(list).first))
          ..isClean = true;
        final seat = topSeat();
        replace();
        final beside = _Guard(topSeat());
        final answers = pick(alerts);

        shell.takeRoad(seat, [on('c')]);
        await tester.pump();
        expect(folders(), ['c', 'b']);
        expect(answers, isEmpty);
        expect([...own.asked, ...below.asked], isEmpty);

        beside.answer(mayGo);
        await tester.pump();
        if (mayGo) {
          expect(own.asked, [LeaveReason.section]);
          own.answer(true);
          await tester.pump();
          expect(shell.section, alerts);
        } else {
          expect(folders(), ['c', 'b']);
          expect(answers, [null]);
          own.isClean = true;
          beside.isClean = true;
        }
      }
    });

    testWidgets('and leaves the page behind that is being asked has it answer '
        'the pick, or the way back, by that', (tester) async {
      await mount(tester);
      unawaited(shell.placeRoad([on('a'), on('b')]));
      final below = _Guard(ColumnSeat(shell, list, shell.stackOf(list).first));
      pick(alerts);
      expect(below.asked, hasLength(1));
      shell.takeRoad(ColumnSeat(shell, list, shell.stackOf(list).last), []);
      expect(shell.section, alerts);

      unawaited(shell.placeRoad([on('a'), on('b')]));
      final top = _Guard(topSeat());
      final back = shell.leaveTop(list);
      shell.takeRoad(topSeat(), []);
      top.answer(true);
      expect(await back, isFalse, reason: 'it is the section now');
      expect(folders(), ['b']);
    });
  });

  testWidgets('a section picked with the pages over it asks once: a no seats '
      'none of them, a yes all', (tester) async {
    await mount(tester);
    final over = NavDestination.folder(folderId: 'f1', title: 'Week 1');
    pick(calendar);
    for (final mayGo in [false, true]) {
      final guard = _Guard(topSeat());
      final answers = <Object?>[];
      unawaited(
        shell.placeRoad([
          (page: page, destination: allNotes),
          (page: page, destination: over),
        ])!.then(answers.add),
      );
      expect(shell.landed, isNull);
      expect(guard.asked, [LeaveReason.section]);

      guard.answer(mayGo);
      await tester.pump();
      expect(guard.asked, hasLength(1));
      expect(shell.path, mayGo ? [allNotes, over] : [calendar]);
      expect(answers, mayGo ? isEmpty : [null]);
      guard.leave();
    }
  });

  group("back to the section's own page", () {
    testWidgets('asks what lies over it, top first, and one no keeps it all', (
      tester,
    ) async {
      await mount(tester);
      for (final (section, column) in <(VoidCallback, ShellColumn)>[
        (() => pick(calendar), detail),
        (shell.showRoot, list),
      ]) {
        section();
        final own = _Guard(topSeat());
        final first = shell.stackOf(column).single;
        final lower = cover();
        final below = _Guard(topSeat());
        final page = _Aware();
        shell.listen(page, topSeat());
        final upper = cover();
        final above = _Guard(topSeat());
        final before = heard;

        section();
        expect(above.asked, [LeaveReason.section]);
        above.answer(true);
        await tester.pump();
        below.answer(false);
        await tester.pump();
        expect(shell.stackOf(column), hasLength(3));
        expect(heard, before);

        section();
        below.answer(true);
        await tester.pump();
        expect(shell.stackOf(column), [same(first)]);
        expect(heard, before + 1, reason: 'one move');
        expect([await lower.left, await upper.left], [null, null]);
        expect(page.told, ['didPush', 'didPushNext', 'didPop']);
        expect(own.asked, isEmpty);
        own.leave();
      }
    });

    testWidgets('is a way back when a page asks for it, and the section when '
        'its row is picked', (tester) async {
      await mount(tester);
      pick(calendar);
      cover();
      final guard = _Guard(topSeat());
      for (final (go, reason) in <(VoidCallback, LeaveReason)>[
        (() => shell.leaveToFirst(detail), LeaveReason.back),
        (shell.showSection, LeaveReason.section),
      ]) {
        go();
        expect(guard.asked.last, reason);
        guard.answer(false);
        await tester.pump();
      }
    });

    testWidgets("asks nothing of the detail beside it, nor of a page that "
        'takes itself away meanwhile', (tester) async {
      await mount(tester);
      pick(allNotes);
      cover();
      final lower = _Guard(ColumnSeat(shell, list, shell.stackOf(list).last));
      cover();
      final seat = ColumnSeat(shell, list, shell.stackOf(list).last);
      final upper = _Guard(seat);
      replace();
      final beside = _Guard(topSeat());

      shell.showSection();
      expect(upper.asked, hasLength(1));
      seat.leave();
      expect(lower.asked, hasLength(1));
      lower.answer(true);
      await tester.pump();

      expect(shell.stackOf(list), hasLength(1));
      expect(shell.stackOf(detail), hasLength(1));
      expect(beside.asked, isEmpty);
    });
  });

  group('back to a page that lies under others', () {
    final note = NavDestination.note(noteId: 'n1', folderId: 'f1');

    testWidgets('asks what lies over it, top first, and one no keeps it all', (
      tester,
    ) async {
      await mount(tester);
      for (final section in [allNotes, calendar]) {
        pick(section);
        pick(note);
        final own = _Guard(topSeat());
        final page = shell.stackOf(detail).last;
        cover(from: detail);
        final below = _Guard(topSeat());
        cover(from: detail);
        final above = _Guard(topSeat());
        final kept = shell.stackOf(detail);
        final before = heard;

        pick(note);
        expect(shell.landed, isNull, reason: 'it waits');
        expect(above.asked, [LeaveReason.back]);
        above.answer(true);
        await tester.pump();
        expect(below.asked, [LeaveReason.back]);
        below.answer(false);
        await tester.pump();
        expect(shell.stackOf(detail), kept);
        expect(heard, before);

        pick(note);
        below.answer(true);
        await tester.pump();
        expect(shell.stackOf(detail).last, same(page));
        expect(shell.landed, detail);
        expect(heard, before + 1, reason: 'one move');
        expect(above.asked, hasLength(1), reason: 'clean since its yes');
        expect(own.asked, isEmpty, reason: 'it stays');
        own.leave();
      }
    });

    testWidgets('is asked once however often it is wanted, and the newest '
        'pick wins, before it or after', (tester) async {
      await mount(tester);
      for (final (wanted, section) in <(List<NavDestination>, NavDestination)>[
        ([note, note], allNotes),
        ([alerts, note], allNotes),
        ([note, alerts], alerts),
      ]) {
        pick(allNotes);
        pick(note);
        final page = shell.stackOf(detail).single;
        cover(from: detail);
        final guard = _Guard(topSeat());
        final before = heard;

        wanted.forEach(pick);
        expect(guard.asked, hasLength(1));
        guard.answer(true);
        await tester.pump();
        expect(guard.asked, hasLength(1));
        expect(shell.section, section);
        expect(
          shell.stackOf(detail).single,
          section == allNotes ? same(page) : isNot(same(page)),
        );
        expect(heard, before + 1);
      }
    });

    testWidgets('comes to nothing where that page takes itself away '
        'meanwhile', (tester) async {
      await mount(tester);
      pick(allNotes);
      pick(note);
      final seat = topSeat();
      final entry = cover(from: detail);
      final guard = _Guard(topSeat());

      pick(note);
      seat.leave();
      guard.answer(true);
      await tester.pump();

      expect(shell.stackOf(detail), [same(entry)]);
      expect(shell.landed, isNull);
    });
  });

  group('a page placed', () {
    testWidgets('in the detail asks every page that goes, top first, and a '
        'refusal keeps them all', (tester) async {
      await mount(tester);
      for (final section in [calendar, allNotes]) {
        pick(section);
        final hasList = section == allNotes;
        final sectionGuard = _Guard(
          ColumnSeat(
            shell,
            hasList ? ShellColumn.list : ShellColumn.detail,
            shell.stackOf(hasList ? ShellColumn.list : ShellColumn.detail).last,
          ),
        );
        final shown = replace();
        final below = _Guard(topSeat());
        cover();
        final above = _Guard(topSeat());
        final kept = shell.stackOf(ShellColumn.detail);

        final refused = replace();
        expect(above.asked, [LeaveReason.replaced]);
        above.answer(true);
        await tester.pump();
        expect(below.asked, [LeaveReason.replaced]);
        below.answer(false);
        await tester.pump();
        expect(shell.stackOf(ShellColumn.detail), kept);
        expect(refused, [null]);
        expect(shown, isEmpty);

        final landed = replace();
        below.answer(true);
        await tester.pump();
        expect(shell.stackOf(ShellColumn.detail), hasLength(hasList ? 1 : 2));
        expect(shown, [null]);
        expect(landed, isEmpty);
        expect(above.asked, hasLength(1), reason: 'clean since its yes');
        expect(sectionGuard.asked, isEmpty, reason: 'it stays');
        sectionGuard.leave();
      }
    });

    testWidgets('over another asks nobody', (tester) async {
      await mount(tester);
      pick(calendar);
      final guard = _Guard(topSeat());

      cover();

      expect(shell.stackOf(ShellColumn.detail), hasLength(2));
      expect(guard.asked, isEmpty);
    });

    testWidgets('while one is asked waits its turn when pages go for it, and '
        'the newest wins', (tester) async {
      await mount(tester);
      pick(allNotes);
      replace();
      final guard = _Guard(topSeat());

      final section = pick(alerts);
      final overtaken = replace();
      final newest = replace();
      expect(shell.landed, isNull);
      await tester.pump();
      expect([...section, ...overtaken], [null, null]);
      expect(guard.asked, [LeaveReason.section]);

      guard.answer(true);
      await tester.pump();
      expect(shell.section, allNotes);
      expect(shell.landed, ShellColumn.detail);
      expect(shell.stackOf(ShellColumn.detail), hasLength(1));
      expect(newest, isEmpty);
    });

    testWidgets('over the page being asked calls off what waits for it, a pick '
        'or a way back', (tester) async {
      await mount(tester);
      pick(calendar);
      cover();
      final guard = _Guard(topSeat());
      final section = pick(alerts);
      final back = shell.leaveTop(ShellColumn.detail);
      final entry = cover();

      guard.answer(true);

      expect(await back, isFalse);
      expect(section, [null]);
      expect(shell.stackOf(ShellColumn.detail), hasLength(3));
      expect(shell.stackOf(ShellColumn.detail).last, same(entry));
    });

    testWidgets("in two columns, another section asks the detail's pages "
        "first, then the list's", (tester) async {
      await mount(tester);
      pick(allNotes);
      final order = <String>[];
      void guard(String name, ShellColumn column) {
        var isClean = false;
        ColumnSeat(shell, column, shell.stackOf(column).last).guard(
          isClean: () => isClean,
          ask: (reason) async {
            order.add('$name ${reason.name}');
            return isClean = true;
          },
        );
      }

      guard('list', ShellColumn.list);
      cover();
      guard('deeper list', ShellColumn.list);
      replace();
      guard('detail', ShellColumn.detail);
      cover(from: ShellColumn.detail);
      guard('deeper detail', ShellColumn.detail);

      pick(alerts);
      await tester.pump();

      expect(order, [
        'deeper detail section',
        'detail section',
        'deeper list section',
        'list section',
      ]);
      expect(shell.section, alerts);
      expect(shell.stackOf(ShellColumn.list), isEmpty);
      expect(shell.stackOf(ShellColumn.detail), hasLength(1));
    });

    testWidgets('the no of a page that a newer way back leaves in place does '
        'not count against it', (tester) async {
      await mount(tester);
      pick(calendar);
      final below = _Guard(topSeat());
      cover();
      final above = _Guard(topSeat(), isClean: true);
      final overtaken = pick(alerts);
      expect(below.asked, hasLength(1));

      above.isClean = false;
      final back = shell.leaveTop(ShellColumn.detail);
      below.answer(false);
      await tester.pump();
      expect(overtaken, [null]);
      expect(above.asked, [LeaveReason.back]);

      above.answer(true);
      expect(await back, isTrue);
      expect(shell.section, calendar);
    });
  });

  testWidgets('a second way back from the same page joins the first, and both '
      'are told that it went', (tester) async {
    await mount(tester);
    pick(calendar);
    final entry = cover();
    final guard = _Guard(topSeat());
    Object? result;
    unawaited(entry.left.then((value) => result = value));

    final first = shell.leaveTop(ShellColumn.detail, 'first');
    final second = shell.leaveTop(ShellColumn.detail);
    final third = shell.leaveSeat(topSeat(), 'third');
    guard.answer(true);

    expect(await Future.wait([first, second, third]), [true, true, true]);
    expect(result, 'first');
    expect(guard.asked, hasLength(1));
    expect(shell.stackOf(ShellColumn.detail), hasLength(1));
  });

  group('while one is asked', () {
    testWidgets('it is asked once, and the newest target wins', (tester) async {
      await mount(tester);
      pick(calendar);
      final guard = _Guard(topSeat());

      final overtaken = pick(alerts);
      final newest = pick(report);
      await tester.pump();
      expect(guard.asked, hasLength(1));
      expect(overtaken, [null]);
      expect(newest, isEmpty);

      guard.answer(true);
      await tester.pump();
      expect(guard.asked, hasLength(1));
      expect(shell.section, report);
      expect(newest, isEmpty, reason: 'it is shown now');
    });

    testWidgets('the newest target goes too when the answer is no', (
      tester,
    ) async {
      await mount(tester);
      pick(calendar);
      final guard = _Guard(topSeat());

      pick(alerts);
      final newest = pick(report);
      guard.answer(false);
      await tester.pump();

      expect(newest, [null]);
      expect(shell.section, calendar);
    });

    testWidgets('the selected row picked again calls the other pick off', (
      tester,
    ) async {
      await mount(tester);
      for (final stay in <VoidCallback>[shell.showRoot, () => pick(calendar)]) {
        stay();
        final kept = shell.section;
        final guard = _Guard(topSeat());
        final overtaken = pick(alerts);
        stay();
        guard.answer(true);
        await tester.pump();

        expect(overtaken, [null]);
        expect(shell.section, kept);
        guard.leave();
      }
    });

    testWidgets('a section overtakes the way back, and asks the pages below '
        'as well', (tester) async {
      await mount(tester);
      pick(calendar);
      final below = _Guard(topSeat());
      cover();
      final above = _Guard(topSeat());

      final back = shell.leaveTop(ShellColumn.detail);
      pick(alerts);
      expect(await back, isFalse);
      above.answer(true);
      await tester.pump();
      expect(above.asked, [LeaveReason.back]);
      expect(below.asked, [LeaveReason.section]);
      expect(shell.section, calendar);

      below.answer(true);
      await tester.pump();
      expect(shell.section, alerts);
    });

    testWidgets('a guard taken back is not asked, and one added is', (
      tester,
    ) async {
      await mount(tester);
      pick(calendar);
      final gone = _Guard(topSeat());
      final asked = _Guard(topSeat());

      pick(alerts);
      gone.leave();
      gone.leave();
      final added = _Guard(topSeat());
      asked.answer(true);
      await tester.pump();
      expect(gone.asked, isEmpty);
      expect(added.asked, [LeaveReason.section]);

      added.answer(true);
      await tester.pump();
      expect(shell.section, alerts);
    });

    testWidgets('a guard may take itself back and still answer', (
      tester,
    ) async {
      await mount(tester);
      pick(calendar);
      late final VoidCallback leave;
      leave = topSeat().guard(
        isClean: () => false,
        ask: (_) async {
          leave();
          return true;
        },
      );

      pick(alerts);
      await tester.pump();

      expect(shell.section, alerts);
    });

    testWidgets('no answer is too late: there is no limit', (tester) async {
      await mount(tester);
      pick(calendar);
      final guard = _Guard(topSeat());
      pick(alerts);

      await tester.pump(const Duration(hours: 1));
      expect(shell.section, calendar);
      guard.answer(true);
      await tester.pump();
      expect(shell.section, alerts);
    });

    testWidgets('a shell that goes takes the pick with it', (tester) async {
      await mount(tester);
      pick(calendar);
      final guard = _Guard(topSeat());
      final answers = pick(alerts);

      shell.detach('mounted');
      guard.answer(true);
      await tester.pump();

      expect(answers, [null]);
      expect(shell.section, calendar);
    });

    testWidgets('a listener may pick another place as the page goes', (
      tester,
    ) async {
      await mount(tester);
      pick(calendar);
      final guard = _Guard(topSeat());
      var redirected = false;
      shell.addListener(() {
        if (redirected) return;
        redirected = true;
        pick(report);
      });

      pick(alerts);
      guard.answer(true);
      await tester.pump();

      expect(shell.section, report);
    });
  });

  testWidgets('without a guard a page leaves in the same call', (tester) async {
    await mount(tester);
    pick(calendar);
    topSeat().guard(isClean: () => false, ask: (_) async => false)();

    pick(alerts);
    expect(shell.section, alerts);

    cover();
    unawaited(shell.leaveTop(ShellColumn.detail));
    expect(shell.stackOf(ShellColumn.detail), hasLength(1));
  });
}

/// A guard on [seat] that answers when the test says, for a page with
/// something typed into it unless [isClean].
class _Guard {
  _Guard(ColumnSeat seat, {this.isClean = false}) {
    leave = seat.guard(
      isClean: () => isClean,
      ask: (reason) {
        asked.add(reason);
        return (_answer = Completer<bool>()).future;
      },
    );
  }

  bool isClean;
  final List<LeaveReason> asked = [];
  late final VoidCallback leave;
  late Completer<bool> _answer;

  /// A yes comes with what the page held written.
  void answer(bool value) {
    if (value) isClean = true;
    _answer.complete(value);
  }
}

class _Aware with RouteAware {
  final List<String> told = [];

  @override
  void didPush() => told.add('didPush');

  @override
  void didPushNext() => told.add('didPushNext');

  @override
  void didPopNext() => told.add('didPopNext');

  @override
  void didPop() => told.add('didPop');
}
