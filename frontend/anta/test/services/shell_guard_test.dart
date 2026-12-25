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
  const charts = NavDestination(NavDestinationKind.charts);
  const page = SizedBox();

  late ShellController shell;
  late int heard;

  setUp(() {
    shell = ShellController(root: const SizedBox());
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

  ColumnSeat topSeat() => ColumnSeat(
    shell,
    ShellColumn.detail,
    shell.stackOf(ShellColumn.detail).last,
  );

  /// Opens [place] and collects what its future answers.
  List<Object?> pick(NavDestination place) {
    final answers = <Object?>[];
    shell.place<Object?>(null, page, place, null)!.then(answers.add);
    return answers;
  }

  /// Seats a second page, as no rule does yet.
  ColumnEntry cover() {
    final entry = ColumnEntry(page);
    shell.debugCover(entry);
    return entry;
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
        final leave = topSeat().guard(ask);
        final answers = pick(alerts);
        await tester.pump();

        expect(tester.takeException(), isStateError);
        expect(answers, [null]);
        expect(shell.section, calendar);
        leave();
      }
    });
  });

  testWidgets('the top page first, its newest guard first, and no further '
      'than the first no', (tester) async {
    await mount(tester);
    pick(calendar);
    final order = <String>[];
    var older = false;
    topSeat().guard((_) async {
      order.add('below');
      return true;
    });
    cover();
    topSeat()
      ..guard((_) async {
        order.add('older');
        return older;
      })
      ..guard((_) async {
        order.add('newer');
        return true;
      });

    pick(alerts);
    await tester.pump();
    expect(order, ['newer', 'older']);
    expect(shell.section, calendar);
    expect(shell.stackOf(ShellColumn.detail), hasLength(2));

    order.clear();
    older = true;
    pick(alerts);
    await tester.pump();
    expect(order, ['newer', 'older', 'below']);
    expect(shell.section, alerts);
  });

  group('while one is asked', () {
    testWidgets('it is asked once, and the newest target wins', (tester) async {
      await mount(tester);
      pick(calendar);
      final guard = _Guard(topSeat());

      final overtaken = pick(alerts);
      final newest = pick(charts);
      await tester.pump();
      expect(guard.asked, hasLength(1));
      expect(overtaken, [null]);
      expect(newest, isEmpty);

      guard.answer(true);
      await tester.pump();
      expect(guard.asked, hasLength(1));
      expect(shell.section, charts);
      expect(newest, isEmpty, reason: 'it is shown now');
    });

    testWidgets('the newest target goes too when the answer is no', (
      tester,
    ) async {
      await mount(tester);
      pick(calendar);
      final guard = _Guard(topSeat());

      pick(alerts);
      final newest = pick(charts);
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
      leave = topSeat().guard((_) async {
        leave();
        return true;
      });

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
        pick(charts);
      });

      pick(alerts);
      guard.answer(true);
      await tester.pump();

      expect(shell.section, charts);
    });
  });

  testWidgets('without a guard a page leaves in the same call', (tester) async {
    await mount(tester);
    pick(calendar);
    topSeat().guard((_) async => false)();

    pick(alerts);
    expect(shell.section, alerts);

    cover();
    unawaited(shell.leaveTop(ShellColumn.detail));
    expect(shell.stackOf(ShellColumn.detail), hasLength(1));
  });
}

/// A guard on [seat] that answers when the test says.
class _Guard {
  _Guard(ColumnSeat seat) {
    leave = seat.guard((reason) {
      asked.add(reason);
      return (_answer = Completer<bool>()).future;
    });
  }

  final List<LeaveReason> asked = [];
  late final VoidCallback leave;
  late Completer<bool> _answer;

  void answer(bool value) => _answer.complete(value);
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
