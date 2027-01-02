import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/app_navigator.dart';

/// Where a check notification's tap lands (`docs/calendar-checks-roadmap.md`
/// §4.11): the last live Checks page, collapsed onto, else a stamped one
/// pushed. The routes carry plain bodies stamped as the real pages are, so
/// what is checked is the navigator's decision, never a page.
void main() {
  late _RecordingObserver observer;

  const checks = NavDestination(NavDestinationKind.calendarChecks);
  const report = NavDestination(NavDestinationKind.calendarReport);

  setUp(() => observer = _RecordingObserver());

  Route<void> pageRoute(String label, {NavDestination? destination}) {
    return MaterialPageRoute<void>(
      builder: (_) => Scaffold(body: Text(label)),
      settings: destination == null
          ? null
          : RouteSettings(name: destination.kind.name, arguments: destination),
    );
  }

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: AppNavigator.navigatorKey,
        navigatorObservers: [AppNavigator.routeObserver, observer],
        home: const Scaffold(body: Text('root')),
      ),
    );
  }

  Future<Route<void>> push(WidgetTester tester, Route<void> route) async {
    AppNavigator.navigatorKey.currentState!.push(route);
    await tester.pumpAndSettle();
    return route;
  }

  testWidgets('collapses onto a live Checks page beneath other pages in one '
      'pop', (tester) async {
    await pumpApp(tester);
    await push(tester, pageRoute('checks', destination: checks));
    await push(tester, pageRoute('a check'));
    await push(tester, pageRoute('report', destination: report));
    observer.clear();

    unawaited(AppNavigator.toCalendarChecksFromPlatform());
    await tester.pumpAndSettle();

    expect(find.text('checks'), findsOneWidget);
    expect(find.text('a check'), findsNothing);
    expect(find.text('report'), findsNothing);
    expect(observer.pushed, isEmpty);
    expect(observer.popped, hasLength(1));
    expect(observer.removed, hasLength(1));
  });

  testWidgets('takes the last of two live Checks pages, the one that serves '
      'the tap', (tester) async {
    await pumpApp(tester);
    final lower = await push(tester, pageRoute('lower', destination: checks));
    await push(tester, pageRoute('between'));
    final upper = await push(tester, pageRoute('upper', destination: checks));
    await push(tester, pageRoute('a check'));

    expect(AppNavigator.servesCheckOpen(upper), isTrue);
    expect(AppNavigator.servesCheckOpen(lower), isFalse);

    unawaited(AppNavigator.toCalendarChecksFromPlatform());
    await tester.pumpAndSettle();

    expect(find.text('upper'), findsOneWidget);
    expect(find.text('a check'), findsNothing);
    expect(lower.isActive, isTrue);
    expect(AppNavigator.servesCheckOpen(upper), isTrue);
    expect(AppNavigator.servesCheckOpen(lower), isFalse);
  });

  testWidgets('with a sheet in front of the top page nothing is popped or '
      'removed', (tester) async {
    await pumpApp(tester);
    await push(tester, pageRoute('checks', destination: checks));
    final check = await push(tester, pageRoute('a check'));
    unawaited(
      showModalBottomSheet<void>(
        context: tester.element(find.text('a check')),
        builder: (_) => const SizedBox(height: 120, child: Text('a sheet')),
      ),
    );
    await tester.pumpAndSettle();
    observer.clear();

    unawaited(AppNavigator.toCalendarChecksFromPlatform());
    await tester.pumpAndSettle();

    expect(find.text('a sheet'), findsOneWidget);
    expect(check.isActive, isTrue);
    expect(observer.pushed, isEmpty);
    expect(observer.popped, isEmpty);
    expect(observer.removed, isEmpty);
  });

  testWidgets('a Checks route on its way out never serves', (tester) async {
    await pumpApp(tester);
    final route = await push(tester, pageRoute('checks', destination: checks));
    expect(AppNavigator.servesCheckOpen(route), isTrue);

    AppNavigator.navigatorKey.currentState!.pop();
    await tester.pump();
    expect(find.text('checks'), findsOneWidget, reason: 'still popping');
    expect(AppNavigator.servesCheckOpen(route), isFalse);
    await tester.pumpAndSettle();
  });

  testWidgets('with none open pushes a route stamped as the Checks page', (
    tester,
  ) async {
    await pumpApp(tester);
    final other = await push(tester, pageRoute('report', destination: report));
    expect(AppNavigator.servesCheckOpen(other), isTrue);
    observer.clear();

    unawaited(AppNavigator.toCalendarChecksFromPlatform());
    final pushed = observer.pushed.single;

    expect(pushed.settings.arguments, checks);
    // Taken off before a frame builds a page this suite has no bloc for.
    AppNavigator.navigatorKey.currentState!.removeRoute(pushed);
    await tester.pumpAndSettle();
  });

  testWidgets('hands the check over before anything moves, with a Checks page '
      'beneath and with none', (tester) async {
    await pumpApp(tester);
    final routes = <(int, int)>[];
    void publish() =>
        routes.add((observer.pushed.length, observer.popped.length));

    await push(tester, pageRoute('checks', destination: checks));
    await push(tester, pageRoute('a check'));
    observer.clear();
    unawaited(AppNavigator.toCalendarChecksFromPlatform(publish: publish));
    await tester.pumpAndSettle();
    expect(observer.popped, hasLength(1));

    AppNavigator.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    observer.clear();
    unawaited(AppNavigator.toCalendarChecksFromPlatform(publish: publish));
    AppNavigator.navigatorKey.currentState!.removeRoute(observer.pushed.single);
    await tester.pumpAndSettle();
    expect(routes, [(0, 0), (0, 0)]);
  });
}

class _RecordingObserver extends NavigatorObserver {
  final List<Route<dynamic>> pushed = [];
  final List<Route<dynamic>> popped = [];
  final List<Route<dynamic>> removed = [];

  void clear() {
    pushed.clear();
    popped.clear();
    removed.clear();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    popped.add(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    removed.add(route);
  }
}
