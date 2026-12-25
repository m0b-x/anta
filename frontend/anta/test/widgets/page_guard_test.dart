import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/page_seat.dart';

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

class _Guarded extends StatefulWidget {
  const _Guarded();

  @override
  State<_Guarded> createState() => _GuardedState();
}

class _GuardedState extends State<_Guarded> {
  final List<LeaveReason> asked = [];
  Completer<bool> answer = Completer<bool>();
  late final VoidCallback _release;

  @override
  void initState() {
    super.initState();
    _release = PageSeat.of(context)!.guard((reason) {
      asked.add(reason);
      return (answer = Completer<bool>()).future;
    });
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('guarded'));
}
