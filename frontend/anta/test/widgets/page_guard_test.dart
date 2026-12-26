import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/semantics_ids.dart';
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
    late ShellHarness shell;
    late _GuardedState page;

    setUp(() => shell = ShellHarness());

    /// Shows the calendar guarded by [asks], over the root browser's stub in
    /// its column when [covering].
    Future<void> show(
      WidgetTester tester, {
      Future<bool?> Function(BuildContext context)? asks,
      bool covering = false,
    }) async {
      await shell.pump(tester);
      final guarded = _Guarded(asks: asks);
      if (covering) {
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
        unawaited(shell.open(settingsPlace));
        await tester.pumpAndSettle();

        go(tester.element(find.text('page settings')));
        await tester.pumpAndSettle();
        expect(find.text('page settings'), findsNothing);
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
