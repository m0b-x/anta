import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/shell_controller.dart';

import 'support/shell_harness.dart';

/// `PageSeat.guard` from a mounted page: in the Mac's shell a click in the
/// sidebar waits for it, and on a route it is nothing.
void main() {
  testWidgets('a click in the sidebar moves the selected row after the answer, '
      'and a refusal keeps the page and its state', (tester) async {
    final shell = ShellHarness();
    await shell.pump(tester);
    bool selected(String id) =>
        tester
            .getSemantics(find.bySemanticsIdentifier(id))
            .getSemanticsData()
            .flagsCollection
            .isSelected ==
        Tristate.isTrue;

    unawaited(shell.open(calendarPlace, page: const _Guarded()));
    await tester.pump();
    final page = tester.state<_GuardedState>(find.byType(_Guarded));

    for (final answer in [false, true]) {
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sidebarRoot));
      await tester.pumpAndSettle();
      expect(page.asked, [LeaveReason.section]);
      expect(selected(SemanticsIds.sidebarRoot), isFalse);
      expect(page.mounted, isTrue);

      page.asked.clear();
      page.answer.complete(answer);
      await tester.pumpAndSettle();
      expect(selected(SemanticsIds.sidebarRoot), answer);
      expect(page.mounted, !answer);
    }
    expect(find.text('page root'), findsOneWidget);
  });

  group('something opened over the shell while a page is asked', () {
    const alertsPlace = NavDestination(NavDestinationKind.alerts);
    late ShellHarness shell;
    late _GuardedState page;

    setUp(() => shell = ShellHarness());

    /// Shows the calendar guarded by [asks], or such a page over the alerts'
    /// in their column when [covering].
    Future<void> show(
      WidgetTester tester, {
      Future<bool?> Function(BuildContext context)? asks,
      bool covering = false,
    }) async {
      await shell.pump(tester);
      final guarded = _Guarded(asks: asks);
      if (covering) {
        unawaited(shell.open(const NavDestination(NavDestinationKind.alerts)));
        shell.cover(guarded);
      } else {
        unawaited(shell.open(calendarPlace, page: guarded));
      }
      await tester.pumpAndSettle();
      page = tester.state<_GuardedState>(find.byType(_Guarded));
    }

    Future<void> openForm(WidgetTester tester) async {
      unawaited(
        showModalBottomSheet<void>(
          context: page.context,
          builder: (_) => const Text('form'),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('drops the pick: the page under the form stays', (
      tester,
    ) async {
      await show(tester);
      var answered = false;
      unawaited(shell.open(allNotesPlace).then((_) => answered = true));
      await openForm(tester);

      page.answer.complete(true);
      await tester.pumpAndSettle();

      expect(answered, isTrue);
      expect(shell.controller.section, calendarPlace);
      expect(page.mounted, isTrue);
      expect(find.text('form'), findsOneWidget);
    });

    testWidgets('drops a way back, and the back arrow is one', (tester) async {
      await show(tester, covering: true);
      for (final back in <Future<bool> Function()>[
        () => shell.controller.leaveTop(ShellColumn.detail),
        () => AppNavigator.maybePop(page.context),
      ]) {
        page.isClean = false;
        final left = back();
        await openForm(tester);
        page.answer.complete(true);

        expect(await left, isFalse);
        expect(page.mounted, isTrue);
        shell.navigator.pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets("does not keep a page that takes itself away, the user's way "
        'back before it or not', (tester) async {
      for (final alone in [true, false]) {
        if (!alone) await tester.pumpWidget(const SizedBox.shrink());
        shell = ShellHarness();
        await show(tester, covering: true);
        if (!alone) unawaited(shell.controller.leaveTop(ShellColumn.detail));
        await openForm(tester);

        PageSeat.of(page.context)!.leave();
        await tester.pumpAndSettle();

        expect(page.asked, [if (!alone) LeaveReason.back]);
        expect(page.mounted, isFalse);
        expect(find.text('form'), findsOneWidget, reason: "its opener's");
      }
    });

    testWidgets('is the question of a page that takes itself away: the pick '
        'waits until it is closed, and reads the other pages then', (
      tester,
    ) async {
      final beneath = GlobalKey<_GuardedState>();
      await shell.pump(tester);
      unawaited(shell.open(calendarPlace, page: _Guarded(key: beneath)));
      final entry = shell.cover(const _Guarded(asks: _question));
      await tester.pump();
      var answered = false;
      unawaited(shell.open(allNotesPlace).then((_) => answered = true));
      await tester.pumpAndSettle();

      ColumnSeat(shell.controller, ShellColumn.detail, entry).leave();
      await tester.pumpAndSettle();
      expect(find.text('question'), findsOneWidget);
      expect(shell.controller.stackOf(ShellColumn.detail), hasLength(1));
      expect(beneath.currentState!.asked, isEmpty);
      expect(answered, isFalse);

      await tester.tap(find.text('Keep'));
      await tester.pumpAndSettle();
      expect(beneath.currentState!.asked, [LeaveReason.section]);
      expect(shell.controller.section, calendarPlace);

      beneath.currentState!.answer.complete(true);
      await tester.pumpAndSettle();
      expect(find.text('page allNotes'), findsOneWidget);
      expect(answered, isFalse, reason: 'it is shown now');
    });

    group("beside a page that takes itself away is another page's form, and "
        'drops the pick: its result reaches the page that opened it', () {
      late BuildContext opener;
      late ColumnEntry asked;
      late bool dropped;
      late List<Object?> results;

      /// A pick that waits for the note beside the list, guarded by [asks].
      Future<void> pickOver(
        WidgetTester tester, {
        Future<bool?> Function(BuildContext context)? asks,
      }) async {
        shell = ShellHarness(
          places: {
            NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
            NavDestinationKind.note: (_) => PagePlace.detail,
          },
        );
        await shell.pump(tester);
        unawaited(shell.open(allNotesPlace));
        unawaited(
          shell.open(
            NavDestination.note(noteId: 'n1', folderId: 'f1'),
            page: _Guarded(asks: asks),
          ),
        );
        await tester.pumpAndSettle();
        opener = tester.element(find.text('page allNotes'));
        page = tester.state<_GuardedState>(find.byType(_Guarded));
        asked = shell.controller.stackOf(ShellColumn.detail).single;
        dropped = false;
        unawaited(shell.open(calendarPlace).then((_) => dropped = true));
        await tester.pumpAndSettle();
        expect(page.asked, [LeaveReason.section]);
      }

      Future<void> openFromTheList(WidgetTester tester) async {
        results = [];
        unawaited(
          showModalBottomSheet<String>(
            context: opener,
            builder: (_) => const Text('form'),
          ).then((result) => results.add(opener.mounted ? result : 'nobody')),
        );
        await tester.pumpAndSettle();
      }

      Future<void> leave(WidgetTester tester) async {
        ColumnSeat(shell.controller, ShellColumn.detail, asked).leave();
        await tester.pumpAndSettle();
        expect(page.mounted, isFalse);
      }

      Future<void> closeForm(WidgetTester tester) async {
        expect(find.text('form'), findsOneWidget);
        shell.navigator.pop('typed');
        await tester.pumpAndSettle();
        expect(results, ['typed']);
        expect(shell.controller.section, allNotesPlace);
      }

      testWidgets('with a silent ask', (tester) async {
        await pickOver(tester);
        await openFromTheList(tester);
        await leave(tester);
        expect(dropped, isTrue);
        await closeForm(tester);
      });

      testWidgets("after the ask's own question was closed", (tester) async {
        await pickOver(
          tester,
          asks: (context) async {
            await _question(context);
            return Completer<bool>().future;
          },
        );
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
        await openFromTheList(tester);
        await leave(tester);
        expect(dropped, isTrue);
        await closeForm(tester);
      });

      testWidgets("under the ask's own question", (tester) async {
        final saved = Completer<void>();
        await pickOver(
          tester,
          asks: (context) async {
            await saved.future;
            return context.mounted ? _question(context) : false;
          },
        );
        await openFromTheList(tester);
        saved.complete();
        await tester.pumpAndSettle();
        await leave(tester);
        expect(dropped, isTrue);
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
        await closeForm(tester);
      });

      testWidgets('and not a question the ask puts after a write of its own, '
          'which holds the pick', (tester) async {
        final saved = Completer<void>();
        await pickOver(
          tester,
          asks: (context) async {
            await saved.future;
            return context.mounted ? _question(context) : false;
          },
        );
        saved.complete();
        await tester.pumpAndSettle();
        await leave(tester);
        expect(dropped, isFalse);
        expect(shell.controller.section, allNotesPlace);
        await tester.tap(find.text('Keep'));
        await tester.pumpAndSettle();
        expect(shell.controller.section, calendarPlace);
      });
    });

    testWidgets('after such a page has gone still drops the pick, once the '
        'next page was asked', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(calendarPlace, page: const _Guarded()));
      final entry = shell.cover(const _Guarded(asks: _question));
      await tester.pump();
      page = tester.state<_GuardedState>(
        find.byType(_Guarded, skipOffstage: false).first,
      );
      unawaited(shell.open(allNotesPlace));
      await tester.pumpAndSettle();
      ColumnSeat(shell.controller, ShellColumn.detail, entry).leave();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(page.asked, [LeaveReason.section]);

      await openForm(tester);
      page.answer.complete(true);
      await tester.pumpAndSettle();
      shell.navigator.pop();
      await tester.pumpAndSettle();

      expect(shell.controller.section, calendarPlace);
      expect(page.mounted, isTrue);
    });

    testWidgets("is not the guard's own question, closed by its answer", (
      tester,
    ) async {
      await show(tester, asks: _question);
      for (final (answer, landed) in [
        ('Keep', calendarPlace),
        ('Discard', allNotesPlace),
      ]) {
        unawaited(shell.open(allNotesPlace));
        await tester.pumpAndSettle();
        await tester.tap(find.text(answer));
        await tester.pumpAndSettle();
        expect(shell.controller.section, landed);
      }
      expect(find.text('page allNotes'), findsOneWidget);
    });

    testWidgets("is not the guard's own question: a section picked from under "
        'it has its answer in place of the one before', (tester) async {
      await show(tester, asks: _question);
      for (final (answer, landed) in [
        ('Keep', calendarPlace),
        ('Discard', alertsPlace),
      ]) {
        page.asked.clear();
        var overtaken = false;
        unawaited(shell.open(allNotesPlace).then((_) => overtaken = true));
        await tester.pumpAndSettle();
        expect(shell.controller.isInFront, isFalse);
        expect(shell.controller.takesSections, isTrue);

        unawaited(shell.open(alertsPlace));
        await tester.pumpAndSettle();
        expect(find.text('question'), findsOneWidget);
        expect(shell.navigator.canPop(), isTrue);
        expect(overtaken, isTrue);

        await tester.tap(find.text(answer));
        await tester.pumpAndSettle();
        expect(page.asked, [LeaveReason.section]);
        expect(shell.controller.section, landed);
      }
      expect(find.text('page alerts'), findsOneWidget);
    });

    testWidgets("is not the guard's own question: a section picked from under "
        'it waits for its answer, though the page has saved itself since', (
      tester,
    ) async {
      await show(tester, asks: _question);
      for (final (answer, landed) in [
        ('Keep', calendarPlace),
        ('Discard', alertsPlace),
      ]) {
        page.isClean = false;
        unawaited(shell.open(allNotesPlace));
        await tester.pumpAndSettle();
        page.isClean = true;
        unawaited(shell.open(alertsPlace));
        await tester.pumpAndSettle();
        expect(find.text('question'), findsOneWidget);
        expect(shell.controller.section, calendarPlace);

        await tester.tap(find.text(answer));
        await tester.pumpAndSettle();
        expect(shell.controller.section, landed);
      }
      expect(find.text('page alerts'), findsOneWidget);
    });

    testWidgets("is not the guard's own question: its section picked again "
        'from under it leaves what lies over the page until the answer', (
      tester,
    ) async {
      await show(tester, asks: _question);
      for (final answer in ['Keep', 'Discard']) {
        page.isClean = false;
        shell.cover(const StubPage('above'));
        await tester.pumpAndSettle();
        unawaited(shell.open(allNotesPlace));
        await tester.pumpAndSettle();
        shell.controller.leaveToFirst(ShellColumn.detail);
        await tester.pumpAndSettle();
        expect(find.text('question'), findsOneWidget);
        expect(shell.controller.stackOf(ShellColumn.detail), hasLength(2));

        await tester.tap(find.text(answer));
        await tester.pumpAndSettle();
        expect(shell.controller.section, calendarPlace);
        expect(shell.controller.stackOf(ShellColumn.detail), hasLength(1));
        expect(page.mounted, isTrue);
      }
    });

    testWidgets('holds back every other page, and beside the question or a '
        'form after it sections too', (tester) async {
      await show(tester, asks: _question);
      Future<Object?>? place(NavDestination? to, UnstampedPage? kind) =>
          shell.controller.place<Object?>(null, const SizedBox(), to, kind);

      unawaited(shell.open(allNotesPlace));
      await tester.pumpAndSettle();
      expect(place(null, UnstampedPage.check), isNull);

      await openForm(tester);
      expect(shell.controller.takesSections, isFalse);
      expect(place(alertsPlace, null), isNull);

      shell.navigator.pop();
      await tester.pumpAndSettle();
      expect(shell.controller.takesSections, isTrue);
      await tester.tap(find.text('Keep'));
      await tester.pumpAndSettle();
      await openForm(tester);
      expect(shell.controller.takesSections, isFalse);
      expect(place(alertsPlace, null), isNull);
    });
  });

  group('Go to Root over a guarded section', () {
    for (final (name, go) in [
      ('popToAncestor', AppNavigator.popToAncestor),
      ('popUntilFirst', AppNavigator.popUntilFirst),
    ]) {
      testWidgets('$name leaves the question the guard puts open', (
        tester,
      ) async {
        final shell = ShellHarness();
        await shell.pump(tester);
        unawaited(
          shell.open(calendarPlace, page: const _Guarded(asks: _question)),
        );
        unawaited(shell.open(overWindowPlace));
        await tester.pumpAndSettle();

        go(tester.element(find.text('page permissions')));
        await tester.pumpAndSettle();
        expect(find.text('page permissions'), findsNothing);
        expect(find.text('question'), findsOneWidget);
        expect(shell.controller.section, calendarPlace);

        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
        expect(find.text('question'), findsNothing);
        expect(shell.controller.section, isNull);
      });
    }
  });

  testWidgets("a page's disposal ends its ask, and the pick is carried out", (
    tester,
  ) async {
    final shell = ShellHarness();
    final gone = ValueNotifier(false);
    addTearDown(gone.dispose);
    await shell.pump(tester);
    unawaited(
      shell.open(
        calendarPlace,
        page: ValueListenableBuilder(
          valueListenable: gone,
          builder: (_, gone, _) => gone ? const SizedBox() : const _Guarded(),
        ),
      ),
    );
    await tester.pump();
    unawaited(shell.open(allNotesPlace));
    await tester.pumpAndSettle();
    expect(shell.controller.section, calendarPlace);

    gone.value = true;
    await tester.pumpAndSettle();
    expect(shell.controller.section, allNotesPlace);
  });

  testWidgets('on a route it registers nothing: the page goes unasked', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: AppNavigator.navigatorKey,
        navigatorObservers: [AppNavigator.routeObserver],
        home: const StubPage('phone'),
      ),
    );
    final navigator = AppNavigator.navigatorKey.currentState!;
    unawaited(
      navigator.push(MaterialPageRoute<void>(builder: (_) => const _Guarded())),
    );
    await tester.pumpAndSettle();
    final page = tester.state<_GuardedState>(find.byType(_Guarded));

    PageSeat.of(page.context)!.leave();
    await tester.pumpAndSettle();

    expect(find.byType(_Guarded), findsNothing);
    expect(page.asked, isEmpty);
  });
}

/// Puts a question of its own, which a tap on Keep or Discard answers.
Future<bool?> _question(BuildContext context) => showDialog<bool>(
  context: context,
  builder: (context) => AlertDialog(
    content: const Text('question'),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Keep'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Discard'),
      ),
    ],
  ),
);

/// A page with something typed into it, whose ask is [asks] or waits for the
/// test to complete [_GuardedState.answer].
class _Guarded extends StatefulWidget {
  const _Guarded({super.key, this.asks});

  final Future<bool?> Function(BuildContext context)? asks;

  @override
  State<_Guarded> createState() => _GuardedState();
}

class _GuardedState extends State<_Guarded> {
  bool isClean = false;
  final List<LeaveReason> asked = [];
  Completer<bool> answer = Completer<bool>();
  late final VoidCallback _release;

  @override
  void initState() {
    super.initState();
    _release = PageSeat.of(context)!.guard(
      isClean: () => isClean,
      ask: (reason) async {
        asked.add(reason);
        answer = Completer<bool>();
        final mayGo =
            await (widget.asks?.call(context) ?? answer.future) ?? false;
        if (mayGo) isClean = true;
        return mayGo;
      },
    );
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('guarded'));
}
