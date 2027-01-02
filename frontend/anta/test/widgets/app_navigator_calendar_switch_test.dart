import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/pages/calendar_check_detail_page.dart';
import 'package:anta/pages/sync_settings_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/shell_controller.dart';

/// The calendar's views are views of one feature, so the view menu's switch
/// never stacks them (D6 of `docs/calendar-header-roadmap.md`):
/// the page directly beneath is returned to with one pop, anything else is a
/// push. The routes carry plain bodies — the decision is made from
/// `RouteSettings.arguments` alone — so only the pop branch of the real
/// wrappers runs here; the push branch goes through a recorded callback.
/// The one real page is a check's (checks record §4.9), which
/// `toCalendarCheck` pushes over a checks route under the list's bloc.
void main() {
  final navigatorKey = GlobalKey<NavigatorState>();
  late _RecordingObserver observer;
  final contexts = <String, BuildContext>{};

  const calendar = NavDestination(NavDestinationKind.calendar);
  const overview = NavDestination(NavDestinationKind.calendarOverview);
  const alerts = NavDestination(NavDestinationKind.alerts);

  setUp(() {
    observer = _RecordingObserver();
    contexts.clear();
  });

  Route<void> pageRoute(
    String label, {
    NavDestination? destination,
    Widget Function(BuildContext context)? body,
  }) {
    return MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        body: Builder(
          builder: (context) {
            contexts[label] = context;
            return body?.call(context) ?? Text(label);
          },
        ),
      ),
      settings: destination == null
          ? null
          : RouteSettings(name: destination.kind.name, arguments: destination),
    );
  }

  /// [calendar], when given, is provided above the app, which is then
  /// localized: what a real calendar page needs.
  Future<void> pumpApp(WidgetTester tester, {CalendarBloc? calendar}) async {
    final app = MaterialApp(
      navigatorKey: navigatorKey,
      navigatorObservers: [AppNavigator.routeObserver, observer],
      localizationsDelegates: calendar == null
          ? null
          : AppLocalizations.localizationsDelegates,
      supportedLocales: calendar == null
          ? const [Locale('en', 'US')]
          : AppLocalizations.supportedLocales,
      home: const Scaffold(body: Text('root')),
    );
    await tester.pumpWidget(
      calendar == null
          ? app
          : BlocProvider<CalendarBloc>.value(value: calendar, child: app),
    );
  }

  Future<Route<void>> push(WidgetTester tester, Route<void> route) async {
    navigatorKey.currentState!.push(route);
    await tester.pumpAndSettle();
    return route;
  }

  testWidgets('returns to the page directly beneath with one pop', (
    tester,
  ) async {
    await pumpApp(tester);
    final calendarRoute = await push(
      tester,
      pageRoute('calendar', destination: calendar),
    );
    final overviewRoute = await push(
      tester,
      pageRoute('overview', destination: overview),
    );
    observer.clear();
    var pushes = 0;

    await AppNavigator.returnOrPush(
      contexts['overview']!,
      NavDestinationKind.calendar,
      () async => pushes++,
    );
    await tester.pumpAndSettle();

    expect(pushes, 0);
    expect(observer.popped, [overviewRoute]);
    expect(observer.removed, isEmpty);
    expect(calendarRoute.isCurrent, isTrue);
  });

  testWidgets('pushes when the page beneath is another one', (tester) async {
    await pumpApp(tester);
    await push(tester, pageRoute('overview', destination: overview));
    observer.clear();
    var pushes = 0;

    await AppNavigator.returnOrPush(
      contexts['overview']!,
      NavDestinationKind.calendar,
      () async => pushes++,
    );
    await tester.pumpAndSettle();

    expect(pushes, 1);
    expect(observer.popped, isEmpty);
    expect(find.text('overview'), findsOneWidget);
  });

  testWidgets('never collapses onto the page further down', (tester) async {
    await pumpApp(tester);
    await push(tester, pageRoute('calendar', destination: calendar));
    await push(tester, pageRoute('hub', destination: alerts));
    await push(tester, pageRoute('overview', destination: overview));
    observer.clear();
    var pushes = 0;

    await AppNavigator.returnOrPush(
      contexts['overview']!,
      NavDestinationKind.calendar,
      () async => pushes++,
    );
    await tester.pumpAndSettle();

    expect(pushes, 1, reason: 'the hub the user walked through survives');
    expect(observer.popped, isEmpty);
    expect(observer.removed, isEmpty);
  });

  testWidgets('a pick in the page\'s own menu pops the page, not the menu', (
    tester,
  ) async {
    await pumpApp(tester);
    final calendarRoute = await push(
      tester,
      pageRoute('calendar', destination: calendar),
    );
    await push(
      tester,
      pageRoute(
        'overview',
        destination: overview,
        body: (context) => PopupMenuButton<int>(
          onSelected: (_) => AppNavigator.switchToCalendar(context),
          itemBuilder: (_) => const [
            PopupMenuItem<int>(value: 1, child: Text('Calendar')),
          ],
          child: const Text('Overview'),
        ),
      ),
    );

    await tester.tap(find.text('Overview'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();

    expect(calendarRoute.isCurrent, isTrue);
    expect(find.text('calendar'), findsOneWidget);
    expect(find.text('Overview'), findsNothing);
  });

  testWidgets('the wrappers return to their own page kind', (tester) async {
    await pumpApp(tester);
    final overviewRoute = await push(
      tester,
      pageRoute('overview', destination: overview),
    );
    await push(tester, pageRoute('calendar', destination: calendar));

    await AppNavigator.switchToCalendarOverview(contexts['calendar']!);
    await tester.pumpAndSettle();
    expect(overviewRoute.isCurrent, isTrue);

    final hubRoute = await push(tester, pageRoute('hub', destination: alerts));
    final calendarRoute = await push(
      tester,
      pageRoute('calendar again', destination: calendar),
    );
    await AppNavigator.toAlertsFromCalendar(contexts['calendar again']!);
    await tester.pumpAndSettle();
    expect(hubRoute.isCurrent, isTrue);
    expect(calendarRoute.isActive, isFalse);
  });

  group('three views (D36.1)', () {
    const report = NavDestination(NavDestinationKind.calendarReport);

    int liveRoutes() => AppNavigator.routeObserver.pageRoutes
        .where((route) => route.isActive)
        .length;

    testWidgets('calendar → overview → report → Calendar → Overview → '
        'Report never grows the stack', (tester) async {
      await pumpApp(tester);
      final calendarRoute = await push(
        tester,
        pageRoute('calendar', destination: calendar),
      );
      await push(tester, pageRoute('overview', destination: overview));
      await push(tester, pageRoute('report', destination: report));
      final deepest = liveRoutes();
      observer.clear();
      var pushes = 0;

      await AppNavigator.switchCalendarView(
        contexts['report']!,
        NavDestinationKind.calendar,
        () async => pushes++,
      );
      await tester.pumpAndSettle();
      expect(pushes, 0);
      expect(calendarRoute.isCurrent, isTrue);
      expect(observer.popped, hasLength(1), reason: 'one transition');
      expect(liveRoutes(), deepest - 2);

      // The pushes the menu would make from the calendar, then back down.
      await push(tester, pageRoute('overview 2', destination: overview));
      await push(tester, pageRoute('report 2', destination: report));
      await AppNavigator.switchCalendarView(
        contexts['report 2']!,
        NavDestinationKind.calendarOverview,
        () async => pushes++,
      );
      await tester.pumpAndSettle();
      expect(pushes, 0);
      expect(find.text('overview 2'), findsOneWidget);
      expect(liveRoutes(), deepest - 1);

      await AppNavigator.switchCalendarView(
        contexts['overview 2']!,
        NavDestinationKind.calendarReport,
        () async => pushes++,
      );
      expect(pushes, 1, reason: 'no report beneath: a push');
    });

    testWidgets('the real wrapper pops the report and the overview off the '
        'calendar', (tester) async {
      await pumpApp(tester);
      final calendarRoute = await push(
        tester,
        pageRoute('calendar', destination: calendar),
      );
      final overviewRoute = await push(
        tester,
        pageRoute('overview', destination: overview),
      );
      await push(tester, pageRoute('report', destination: report));

      await AppNavigator.switchToCalendar(contexts['report']!);
      await tester.pumpAndSettle();
      expect(calendarRoute.isCurrent, isTrue);
      expect(overviewRoute.isActive, isFalse);
    });

    testWidgets('a page of another kind above the target still pushes', (
      tester,
    ) async {
      await pumpApp(tester);
      await push(tester, pageRoute('calendar', destination: calendar));
      await push(tester, pageRoute('hub', destination: alerts));
      await push(tester, pageRoute('report', destination: report));
      observer.clear();
      var pushes = 0;

      await AppNavigator.switchCalendarView(
        contexts['report']!,
        NavDestinationKind.calendar,
        () async => pushes++,
      );
      await tester.pumpAndSettle();
      expect(pushes, 1, reason: 'the hub the user walked through survives');
      expect(observer.popped, isEmpty);
      expect(observer.removed, isEmpty);
    });
  });

  group('four views (checks record Q)', () {
    const report = NavDestination(NavDestinationKind.calendarReport);
    const checks = NavDestination(NavDestinationKind.calendarChecks);

    int liveRoutes() => AppNavigator.routeObserver.pageRoutes
        .where((route) => route.isActive)
        .length;

    testWidgets('calendar → overview → report → checks → Calendar collapses '
        'in one transition', (tester) async {
      await pumpApp(tester);
      final calendarRoute = await push(
        tester,
        pageRoute('calendar', destination: calendar),
      );
      await push(tester, pageRoute('overview', destination: overview));
      await push(tester, pageRoute('report', destination: report));
      await push(tester, pageRoute('checks', destination: checks));
      final deepest = liveRoutes();
      observer.clear();
      var pushes = 0;

      await AppNavigator.switchCalendarView(
        contexts['checks']!,
        NavDestinationKind.calendar,
        () async => pushes++,
      );
      await tester.pumpAndSettle();
      expect(pushes, 0);
      expect(calendarRoute.isCurrent, isTrue);
      expect(observer.popped, hasLength(1), reason: 'one transition');
      expect(liveRoutes(), deepest - 3);
    });

    testWidgets('Checks returns to a checks page beneath, and pushes with '
        'none', (tester) async {
      await pumpApp(tester);
      await push(tester, pageRoute('calendar', destination: calendar));
      final checksRoute = await push(
        tester,
        pageRoute('checks', destination: checks),
      );
      await push(tester, pageRoute('report', destination: report));
      var pushes = 0;

      await AppNavigator.switchCalendarView(
        contexts['report']!,
        NavDestinationKind.calendarChecks,
        () async => pushes++,
      );
      await tester.pumpAndSettle();
      expect(pushes, 0);
      expect(checksRoute.isCurrent, isTrue);

      await AppNavigator.switchCalendarView(
        contexts['checks']!,
        NavDestinationKind.calendarReport,
        () async => pushes++,
      );
      expect(pushes, 1, reason: 'no report beneath: a push');
    });

    testWidgets('the real wrappers return across a checks page', (
      tester,
    ) async {
      await pumpApp(tester);
      final checksRoute = await push(
        tester,
        pageRoute('checks', destination: checks),
      );
      await push(tester, pageRoute('overview', destination: overview));

      await AppNavigator.switchToCalendarChecks(contexts['overview']!);
      await tester.pumpAndSettle();
      expect(checksRoute.isCurrent, isTrue);

      final reportRoute = await push(
        tester,
        pageRoute('report', destination: report),
      );
      await push(tester, pageRoute('checks 2', destination: checks));
      await AppNavigator.switchToCalendarReport(contexts['checks 2']!);
      await tester.pumpAndSettle();
      expect(reportRoute.isCurrent, isTrue);
    });

    testWidgets('a page of another kind between checks and the target still '
        'pushes', (tester) async {
      await pumpApp(tester);
      await push(tester, pageRoute('checks', destination: checks));
      await push(tester, pageRoute('hub', destination: alerts));
      await push(tester, pageRoute('report', destination: report));
      observer.clear();
      var pushes = 0;

      await AppNavigator.switchCalendarView(
        contexts['report']!,
        NavDestinationKind.calendarChecks,
        () async => pushes++,
      );
      await tester.pumpAndSettle();
      expect(pushes, 1, reason: 'the hub the user walked through survives');
      expect(observer.popped, isEmpty);
    });

    group('a check\'s page (§4.9)', () {
      late CalendarBloc calendar;
      late CalendarChecksBloc list;

      setUp(() {
        CalendarChecks.updateCache(
          List.unmodifiable([
            CalendarCheck(
              id: 'named',
              name: 'Leg day',
              period: TargetPeriod.week,
              rules: const [CheckRule(target: 3)],
              sortOrder: 0,
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          ]),
        );
        calendar = CalendarBloc(
          service: Completer<CalendarEventService>().future,
        );
        // Settings that never resolve keep the list, and so the page, on
        // Loading: the route is the subject, and nothing is read.
        list = CalendarChecksBloc(
          service: CalendarCheckReportService(),
          calendar: calendar,
          settings: Completer<SettingsService>().future,
        );
      });

      tearDown(() async {
        await list.close();
        await calendar.close();
        CalendarChecks.resetCache();
      });

      testWidgets('toCalendarCheck pushes it over the Checks page, '
          'unstamped, under the list\'s bloc; back returns', (tester) async {
        await pumpApp(tester, calendar: calendar);
        final checksRoute = await push(
          tester,
          pageRoute('checks', destination: checks),
        );

        unawaited(
          AppNavigator.toCalendarCheck(
            contexts['checks']!,
            bloc: list,
            id: 'named',
          ),
        );
        await tester.pumpAndSettle();
        final page = find.byType(CalendarCheckDetailPage);
        expect(page, findsOneWidget);
        expect(tester.widget<CalendarCheckDetailPage>(page).id, 'named');
        final element = tester.element(page);
        expect(identical(element.read<CalendarChecksBloc>(), list), isTrue);
        final route = ModalRoute.of(element)!;
        expect(route.isCurrent, isTrue);
        expect(route.settings.arguments, isNot(isA<NavDestination>()));
        expect(find.text('Leg day'), findsOneWidget);

        navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();
        expect(page, findsNothing);
        expect(checksRoute.isCurrent, isTrue);
      });
    });
  });

  group('an alert tap (D36.1)', () {
    /// The app on the navigator the alert paths use. The calendar the tap
    /// pushes is taken off again before a frame builds it: what is checked
    /// is where it goes, not the page.
    Future<void> pumpAlertApp(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: AppNavigator.navigatorKey,
          navigatorObservers: [AppNavigator.routeObserver, observer],
          home: const Scaffold(body: Text('root')),
        ),
      );
    }

    Future<void> pushAlert(WidgetTester tester, Route<void> route) async {
      AppNavigator.navigatorKey.currentState!.push(route);
      await tester.pumpAndSettle();
    }

    for (final kind in [
      NavDestinationKind.calendarOverview,
      NavDestinationKind.calendarReport,
      NavDestinationKind.calendarChecks,
    ]) {
      testWidgets('over a ${kind.name} above the calendar, the calendar is '
          'pushed, named and unstamped', (tester) async {
        addTearDown(() => AppNavigator.pendingCalendarOccurrence.value = null);
        await pumpAlertApp(tester);
        await pushAlert(tester, pageRoute('calendar', destination: calendar));
        final viewRoute = pageRoute('view', destination: NavDestination(kind));
        await pushAlert(tester, viewRoute);
        observer.clear();

        unawaited(
          AppNavigator.toCalendarOccurrence(
            day: DateTime.utc(2026, 10, 30),
            eventId: 'e1',
          ),
        );
        final pushed = observer.pushed.single;
        expect(pushed.settings.name, AppNavigator.occurrenceCalendarRouteName);
        expect(pushed.settings.arguments, isNull);
        expect(viewRoute.isActive, isTrue);
        expect(AppNavigator.pendingCalendarOccurrence.value, isNull);
        AppNavigator.navigatorKey.currentState!.removeRoute(pushed);
        await tester.pumpAndSettle();
      });
    }

    // The column that asks is the Mac's: the phone has none (V1 of
    // `docs/macos-overview.md`).
    for (final isLive in [false, true]) {
      testWidgets('asked from a column, it goes as ever, '
          '${isLive ? 'to the live calendar' : 'to one pushed as its own'}', (
        tester,
      ) async {
        addTearDown(() => AppNavigator.pendingCalendarOccurrence.value = null);
        await pumpAlertApp(tester);
        final calendarRoute = pageRoute('calendar', destination: calendar);
        if (isLive) await pushAlert(tester, calendarRoute);
        final hub = pageRoute('hub', destination: alerts);
        await pushAlert(tester, hub);
        observer.clear();

        unawaited(
          AppNavigator.toCalendarOccurrence(
            day: DateTime.utc(2026, 10, 30),
            eventId: 'e1',
            from: ShellColumn.detail,
          ),
        );
        if (isLive) {
          await tester.pumpAndSettle();
          expect(observer.pushed, isEmpty);
          expect(calendarRoute.isCurrent, isTrue);
          expect(AppNavigator.pendingCalendarOccurrence.value?.eventId, 'e1');
          return;
        }
        final pushed = observer.pushed.single;
        expect(pushed.settings.arguments, calendar);
        expect(hub.isActive, isTrue);
        AppNavigator.navigatorKey.currentState!.removeRoute(pushed);
        await tester.pumpAndSettle();
      });
    }

    testWidgets('over the calendar alone, it collapses', (tester) async {
      addTearDown(() => AppNavigator.pendingCalendarOccurrence.value = null);
      await pumpAlertApp(tester);
      final calendarRoute = pageRoute('calendar', destination: calendar);
      await pushAlert(tester, calendarRoute);
      await pushAlert(tester, pageRoute('hub', destination: alerts));
      observer.clear();

      unawaited(
        AppNavigator.toCalendarOccurrence(
          day: DateTime.utc(2026, 10, 30),
          eventId: 'e1',
        ),
      );
      await tester.pumpAndSettle();
      expect(observer.pushed, isEmpty);
      expect(calendarRoute.isCurrent, isTrue);
      expect(AppNavigator.pendingCalendarOccurrence.value?.eventId, 'e1');
    });

    // A partner's event tapped in its list on the Sharing page: the tap
    // comes from the events sheet, still open over the page.
    group('from the Sharing page\'s events sheet (share surfaces D33)', () {
      const sync = NavDestination(NavDestinationKind.syncSettings);
      Route<void> sharingRoute() => MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('sharing')),
        settings: const RouteSettings(name: AppNavigator.sharingRouteName),
      );

      /// The door the Sync & sharing page hands the Sharing page.
      Future<void> tap() => SyncSettingsPage.openOccurrence(
        day: DateTime.utc(2026, 11, 20),
        eventId: 'e-run',
      );

      Future<Route<dynamic>> openSheet(WidgetTester tester) async {
        unawaited(
          showModalBottomSheet<void>(
            context: AppNavigator.navigatorKey.currentContext!,
            builder: (_) => const SizedBox(height: 300, child: Text('events')),
          ),
        );
        await tester.pumpAndSettle();
        return observer.pushed.last;
      }

      testWidgets('with no calendar beneath, the sheet closes and one '
          'calendar is pushed over the Sharing page, which Back returns to', (
        tester,
      ) async {
        addTearDown(() => AppNavigator.pendingCalendarOccurrence.value = null);
        await pumpAlertApp(tester);
        await pushAlert(tester, pageRoute('sync', destination: sync));
        final sharing = sharingRoute();
        await pushAlert(tester, sharing);
        final sheet = await openSheet(tester);
        observer.clear();

        unawaited(tap());
        final pushed = observer.pushed.single;
        expect(
          (pushed.settings.arguments as NavDestination?)?.kind,
          NavDestinationKind.calendar,
        );
        expect(sheet.isActive, isFalse);
        expect(sharing.isActive, isTrue);
        AppNavigator.navigatorKey.currentState!.removeRoute(pushed);
        await tester.pumpAndSettle();
        expect(sharing.isCurrent, isTrue);
      });

      testWidgets('with a calendar under Sync & sharing, everything over it '
          'closes and it serves the event: never a second calendar', (
        tester,
      ) async {
        addTearDown(() => AppNavigator.pendingCalendarOccurrence.value = null);
        await pumpAlertApp(tester);
        final calendarRoute = pageRoute('calendar', destination: calendar);
        await pushAlert(tester, calendarRoute);
        final syncRoute = pageRoute('sync', destination: sync);
        await pushAlert(tester, syncRoute);
        final sharing = sharingRoute();
        await pushAlert(tester, sharing);
        final sheet = await openSheet(tester);
        observer.clear();

        unawaited(tap());
        await tester.pumpAndSettle();

        expect(observer.pushed, isEmpty);
        expect(calendarRoute.isCurrent, isTrue);
        expect(sheet.isActive, isFalse);
        expect(sharing.isActive, isFalse);
        expect(syncRoute.isActive, isFalse);
        expect(AppNavigator.pendingCalendarOccurrence.value?.eventId, 'e-run');
      });

      testWidgets('with Checks under Sync & sharing, everything over it '
          'closes and a calendar is pushed over it, unstamped', (tester) async {
        addTearDown(() => AppNavigator.pendingCalendarOccurrence.value = null);
        await pumpAlertApp(tester);
        final checksRoute = pageRoute(
          'checks',
          destination: const NavDestination(NavDestinationKind.calendarChecks),
        );
        await pushAlert(tester, checksRoute);
        final syncRoute = pageRoute('sync', destination: sync);
        await pushAlert(tester, syncRoute);
        await pushAlert(tester, sharingRoute());
        await openSheet(tester);
        observer.clear();

        unawaited(tap());
        final pushed = observer.pushed.single;
        expect(pushed.settings.name, AppNavigator.occurrenceCalendarRouteName);
        expect(syncRoute.isActive, isFalse);
        expect(checksRoute.isActive, isTrue);
        AppNavigator.navigatorKey.currentState!.removeRoute(pushed);
        await tester.pumpAndSettle();
        expect(checksRoute.isCurrent, isTrue);
      });
    });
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
