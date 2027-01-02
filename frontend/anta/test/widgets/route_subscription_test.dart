import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/services/app_navigator.dart';
import 'package:anta/widgets/route_subscription.dart';

import 'support/shell_harness.dart';

/// An aware object that counts what its route observer tells it.
class _Aware with RouteAware {
  var pushes = 0;
  var pushedNext = 0;
  var poppedNext = 0;
  var pops = 0;

  @override
  void didPop() => pops++;

  @override
  void didPush() => pushes++;

  @override
  void didPushNext() => pushedNext++;

  @override
  void didPopNext() => poppedNext++;
}

/// A child that counts its builds.
class _Counted extends StatelessWidget {
  const _Counted(this.builds);

  final List<int> builds;

  @override
  Widget build(BuildContext context) {
    builds[0]++;
    return const SizedBox.square(dimension: 10);
  }
}

/// `RouteSubscription` (the details record §9.1): the one leaf that reads
/// `ModalRoute.of`, so a route pushed over a page rebuilds the leaf and
/// nothing beneath it; it subscribes for a page route only, moves its
/// subscription with its route, its observer and its aware object, and
/// unsubscribes on dispose.
void main() {
  late RouteObserver<PageRoute<dynamic>> first;
  late RouteObserver<PageRoute<dynamic>> second;
  late _Aware aware;
  late List<ModalRoute<dynamic>> routes;
  final navigator = GlobalKey<NavigatorState>();

  setUp(() {
    first = RouteObserver<PageRoute<dynamic>>();
    second = RouteObserver<PageRoute<dynamic>>();
    aware = _Aware();
    routes = [];
  });

  Widget subscription({
    RouteObserver<PageRoute<dynamic>>? observer,
    RouteAware? to,
    Key? key,
    Widget child = const SizedBox.square(dimension: 10),
  }) => RouteSubscription(
    key: key,
    observer: to ?? aware,
    routeObserver: observer ?? first,
    onRoute: routes.add,
    child: child,
  );

  Future<void> pumpApp(WidgetTester tester, Widget home) => tester.pumpWidget(
    MaterialApp(
      navigatorKey: navigator,
      navigatorObservers: [first, second],
      home: home,
    ),
  );

  void pushOver(WidgetTester tester) => unawaited(
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    ),
  );

  testWidgets('subscribes for a page route and hands it to onRoute', (
    tester,
  ) async {
    await pumpApp(tester, Scaffold(body: subscription()));
    expect(aware.pushes, 1, reason: 'subscribe tells didPush at once');
    expect(routes, hasLength(1));
    expect(routes.single, isA<PageRoute<dynamic>>());
  });

  testWidgets('does not subscribe in a route that is no page', (tester) async {
    await pumpApp(tester, const Scaffold());
    unawaited(
      showDialog<void>(
        context: navigator.currentContext!,
        builder: (_) => Center(child: subscription()),
      ),
    );
    await tester.pumpAndSettle();
    expect(routes.single, isNot(isA<PageRoute<dynamic>>()));
    expect(aware.pushes, 0);
  });

  testWidgets('a push and a pop over the page reach the aware object', (
    tester,
  ) async {
    await pumpApp(tester, Scaffold(body: subscription()));
    pushOver(tester);
    await tester.pumpAndSettle();
    expect(aware.pushedNext, 1);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(aware.poppedNext, 1);
  });

  testWidgets('unsubscribes on dispose', (tester) async {
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await pumpApp(
      tester,
      Scaffold(
        body: ValueListenableBuilder<bool>(
          valueListenable: shown,
          builder: (_, value, _) =>
              value ? subscription() : const SizedBox.shrink(),
        ),
      ),
    );
    shown.value = false;
    await tester.pump();
    pushOver(tester);
    await tester.pumpAndSettle();
    expect(aware.pushedNext, 0);
  });

  testWidgets('a new route observer moves the subscription', (tester) async {
    final observer = ValueNotifier(first);
    addTearDown(observer.dispose);
    await pumpApp(
      tester,
      Scaffold(
        body: ValueListenableBuilder<RouteObserver<PageRoute<dynamic>>>(
          valueListenable: observer,
          builder: (_, value, _) => subscription(observer: value),
        ),
      ),
    );
    observer.value = second;
    await tester.pump();
    expect(aware.pushes, 2, reason: 'subscribed to the second');
    pushOver(tester);
    await tester.pumpAndSettle();
    expect(aware.pushedNext, 1, reason: 'and no longer to the first');
  });

  testWidgets('a new aware object moves the subscription', (tester) async {
    final other = _Aware();
    final to = ValueNotifier<_Aware>(aware);
    addTearDown(to.dispose);
    await pumpApp(
      tester,
      Scaffold(
        body: ValueListenableBuilder<_Aware>(
          valueListenable: to,
          builder: (_, value, _) => subscription(to: value),
        ),
      ),
    );
    to.value = other;
    await tester.pump();
    expect(other.pushes, 1);
    pushOver(tester);
    await tester.pumpAndSettle();
    expect((aware.pushedNext, other.pushedNext), (0, 1));
  });

  testWidgets('moved to another route, it subscribes there', (tester) async {
    final key = GlobalKey();
    final onTop = ValueNotifier(false);
    addTearDown(onTop.dispose);
    Widget holder(bool top) => ValueListenableBuilder<bool>(
      valueListenable: onTop,
      builder: (_, value, _) =>
          value == top ? subscription(key: key) : const SizedBox.shrink(),
    );
    await pumpApp(tester, Scaffold(body: holder(false)));
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => Scaffold(body: holder(true))),
      ),
    );
    await tester.pumpAndSettle();
    expect(aware.pushedNext, 1);
    onTop.value = true;
    await tester.pump();
    expect(routes, hasLength(2));
    expect(identical(routes.first, routes.last), isFalse);
    expect(aware.pushes, 2, reason: 'subscribed to the top route');
    pushOver(tester);
    await tester.pumpAndSettle();
    expect(aware.pushedNext, 2, reason: 'the top route is covered now');
  });

  group('given no observer it listens through the navigator', () {
    Widget listening() => Scaffold(
      body: RouteSubscription(
        observer: aware,
        onRoute: routes.add,
        child: const SizedBox.square(dimension: 10),
      ),
    );

    testWidgets("on a route, to the app's observer", (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          navigatorObservers: [AppNavigator.routeObserver],
          home: listening(),
        ),
      );
      final route = routes.single as PageRoute<dynamic>;
      expect(AppNavigator.routeObserver.debugObservingRoute(route), isTrue);
      pushOver(tester);
      await tester.pumpAndSettle();
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect((aware.pushes, aware.pushedNext, aware.poppedNext), (1, 1, 1));

      await tester.pumpWidget(const SizedBox.shrink());
      expect(AppNavigator.routeObserver.debugObservingRoute(route), isFalse);
      expect(aware.pops, 0);
    });

    testWidgets("in a column of the Mac's shell, to the column, and is still "
        'handed the route', (tester) async {
      final shell = ShellHarness();
      await shell.pump(tester);
      unawaited(shell.open(calendarPlace, page: listening()));
      await tester.pump();
      expect(aware.pushes, 1);
      expect(shell.controller.isHome(routes.single), isTrue);

      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      shell.navigator.pop();
      await tester.pumpAndSettle();
      expect((aware.pushedNext, aware.poppedNext), (1, 1));

      shell.controller.showRoot();
      expect(aware.pops, 1, reason: 'which the home route never tells');
      await tester.pumpAndSettle();
      expect((aware.pushes, aware.pushedNext, aware.pops), (1, 1, 1));
    });
  });

  testWidgets('a route pushed over it rebuilds the leaf and not its child', (
    tester,
  ) async {
    final builds = [0];
    await pumpApp(
      tester,
      Scaffold(body: subscription(child: _Counted(builds))),
    );
    expect(builds.single, 1);
    final rebuilt = <Type>[];
    final previous = debugOnRebuildDirtyWidget;
    try {
      debugOnRebuildDirtyWidget = (element, _) =>
          rebuilt.add(element.widget.runtimeType);
      pushOver(tester);
      await tester.pumpAndSettle();
    } finally {
      debugOnRebuildDirtyWidget = previous;
    }
    expect(rebuilt, contains(RouteSubscription));
    expect(builds.single, 1, reason: 'the child is the same widget');
    expect(rebuilt, isNot(contains(_Counted)));
  });
}
