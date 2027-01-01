import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/core/mac_layout.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/app_shell.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/shell_back_button.dart';
import 'package:anta/widgets/unified_app_bars.dart';

import 'support/shell_harness.dart';

/// Where a page sits (`PageSeat`), what it is told there
/// (`AppNavigator.listen`), and how it is left — in a column of the Mac's
/// shell, and on a route, where all of it is the navigator's own.
void main() {
  const alertsPlace = NavDestination(NavDestinationKind.alerts);
  late ShellHarness shell;

  setUp(() => shell = ShellHarness());

  /// The phone: one page on the app's navigator, no shell.
  Future<void> pumpPhone(
    WidgetTester tester, {
    Widget home = const StubPage('phone'),
  }) => tester.pumpWidget(
    MaterialApp(
      navigatorKey: AppNavigator.navigatorKey,
      navigatorObservers: [AppNavigator.routeObserver],
      home: home,
    ),
  );

  BuildContext at(WidgetTester tester, String name) =>
      tester.element(find.text('page $name', skipOffstage: false));

  void openDialog() => unawaited(
    showDialog<void>(
      context: AppNavigator.navigatorKey.currentContext!,
      builder: (_) => const AlertDialog(content: Text('dialog')),
    ),
  );

  void openSheet() => unawaited(
    showModalBottomSheet<void>(
      context: AppNavigator.navigatorKey.currentContext!,
      builder: (_) => const Text('sheet'),
    ),
  );

  void back() => AppNavigator.navigatorKey.currentState!.pop();

  group('PageSeat.of', () {
    testWidgets('finds the column a page is seated in, from its initState to '
        'its deactivate, and nothing in its dispose', (tester) async {
      final seats = <String, PageSeat?>{};
      await shell.pump(tester);
      unawaited(shell.open(calendarPlace, page: _Asking(seats)));
      await tester.pump();
      final entry = shell.controller.stackOf(ShellColumn.detail).single;
      shell.controller.showRoot();
      await tester.pump();

      for (final at in ['initState', 'build', 'deactivate']) {
        expect(
          seats[at],
          isA<ColumnSeat>()
              .having((seat) => seat.column, 'column', ShellColumn.detail)
              .having((seat) => seat.entry, 'entry', same(entry)),
          reason: at,
        );
      }
      expect(seats, contains('dispose'));
      expect(seats['dispose'], isNull);
    });

    testWidgets('finds the route a page is on, in its initState too', (
      tester,
    ) async {
      final seats = <String, PageSeat?>{};
      await pumpPhone(tester, home: _Asking(seats));

      final route = ModalRoute.of(tester.element(find.byType(SizedBox).last));
      for (final at in ['initState', 'build']) {
        expect(
          seats[at],
          isA<RouteSeat>().having((seat) => seat.route, 'route', same(route)),
          reason: at,
        );
      }
    });

    testWidgets('over the shell and in a popup it is that route, played out '
        'or not', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      openDialog();
      await tester.pumpAndSettle();

      final over = at(tester, 'permissions');
      final dialog = tester.element(find.text('dialog'));
      for (final (context, on) in [
        (over, isA<PageRoute<dynamic>>()),
        (dialog, isA<PopupRoute<dynamic>>()),
      ]) {
        expect(
          PageSeat.of(context),
          isA<RouteSeat>().having((seat) => seat.route, 'route', on),
        );
      }

      back();
      back();
      await tester.pump(const Duration(milliseconds: 20));
      expect(over.mounted, isTrue, reason: 'still on its way out');
      expect(PageSeat.of(over), isA<RouteSeat>());
      expect(PageSeat.of(over)!.isShown, isFalse);
      expect(AppNavigator.isTopPage(over), isFalse);
      await tester.pumpAndSettle();
    });

    testWidgets('finds a page that took the place of another, and a route is '
        'held no longer than it plays out', (tester) async {
      await pumpPhone(tester);
      final kept = AppNavigator.routeObserver.mountedRoutes;
      final before = kept.toList();
      expect(
        () => (kept as Set<ModalRoute<dynamic>>).clear(),
        throwsUnsupportedError,
        reason: "the observer's own to change",
      );
      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      final over = ModalRoute.of(at(tester, 'permissions'))!;
      expect(kept, contains(over));

      unawaited(
        AppNavigator.pushReplacement<void, void>(
          at(tester, 'permissions'),
          const StubPage('replacing'),
        ),
      );
      await tester.pumpAndSettle();
      final replacing = ModalRoute.of(at(tester, 'replacing'))!;
      expect(
        PageSeat.of(at(tester, 'replacing')),
        isA<RouteSeat>().having((seat) => seat.route, 'route', same(replacing)),
      );
      expect(kept, isNot(contains(over)));

      openDialog();
      await tester.pumpAndSettle();
      shell.navigator.removeRoute(replacing);
      back();
      await tester.pump(const Duration(milliseconds: 20));
      expect(kept, hasLength(greaterThan(before.length)), reason: 'playing');
      await tester.pumpAndSettle();
      expect(kept, before, reason: 'and no push has come since');
    });

    testWidgets('answers null with no route at all', (tester) async {
      await tester.pumpWidget(const SizedBox(key: ValueKey('bare')));

      expect(
        PageSeat.of(tester.element(find.byKey(const ValueKey('bare')))),
        isNull,
      );
    });

    testWidgets('makes the page depend on nothing: a sheet or a page over it '
        'does not rebuild it', (tester) async {
      for (final phone in [true, false]) {
        final builds = <String>[];
        final page = Builder(
          builder: (context) {
            builds.add('${PageSeat.of(context).runtimeType}');
            return const SizedBox.expand();
          },
        );
        if (phone) {
          await pumpPhone(tester, home: page);
        } else {
          await tester.pumpWidget(const SizedBox.shrink());
          await shell.pump(tester);
          unawaited(shell.open(calendarPlace, page: page));
          await tester.pumpAndSettle();
        }

        openSheet();
        await tester.pumpAndSettle();
        back();
        await tester.pumpAndSettle();
        unawaited(shell.open(overWindowPlace));
        await tester.pumpAndSettle();
        back();
        await tester.pumpAndSettle();

        expect(builds, [phone ? 'RouteSeat' : 'ColumnSeat']);
      }
    });
  });

  group('shown and frontmost', () {
    Future<void> expectUnder(WidgetTester tester, PageSeat seat) async {
      (bool, bool) answers() => (seat.isShown, seat.isFrontmost);
      expect(answers(), (true, true));

      for (final (name, open) in [
        ('dialog', openDialog),
        ('sheet', openSheet),
      ]) {
        open();
        await tester.pumpAndSettle();
        expect(answers(), (true, false), reason: 'a $name hides no page');
        back();
        await tester.pumpAndSettle();
        expect(answers(), (true, true), reason: 'after the $name');
      }

      unawaited(shell.open(overWindowPlace));
      expect(answers(), (false, false), reason: 'the moment it is pushed');
      await tester.pumpAndSettle();
      openDialog();
      await tester.pumpAndSettle();
      expect(answers(), (false, false), reason: 'a dialog over that page');
      back();
      back();
      expect(answers(), (true, true), reason: 'the moment it is popped');
      await tester.pumpAndSettle();
    }

    testWidgets('on a route', (tester) async {
      await pumpPhone(tester);

      final context = at(tester, 'phone');
      await expectUnder(tester, PageSeat.of(context)!);
      expect(AppNavigator.isTopPage(context), isTrue);
    });

    testWidgets('in a column, until another section is picked', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(calendarPlace));
      await tester.pump();
      final context = at(tester, 'calendar');
      final seat = PageSeat.of(context)!;

      await expectUnder(tester, seat);
      expect(AppNavigator.isTopPage(context), isTrue);

      unawaited(shell.open(allNotesPlace));
      expect(AppNavigator.isTopPage(context), isFalse);
      expect((seat.isShown, seat.isFrontmost), (false, false));
      await tester.pump();
      expect(PageSeat.of(at(tester, 'allNotes'))!.isShown, isTrue);
    });

    testWidgets('a popup is no page: neither, on top or under another', (
      tester,
    ) async {
      await pumpPhone(tester);
      openSheet();
      await tester.pumpAndSettle();
      final seat = PageSeat.of(tester.element(find.text('sheet')))!;
      expect((seat.isShown, seat.isFrontmost), (false, false));

      openDialog();
      await tester.pumpAndSettle();
      expect((seat.isShown, seat.isFrontmost), (false, false));
    });

    testWidgets('a route that is gone is not shown to a seat held since, and '
        'isTopPageRoute keeps its yes', (tester) async {
      await pumpPhone(tester);
      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      final context = at(tester, 'permissions');
      final seat = PageSeat.of(context)!;
      final route = ModalRoute.of(context)!;
      expect(seat.isShown, isTrue);

      back();
      await tester.pumpAndSettle();

      expect(route.navigator, isNull);
      expect((seat.isShown, seat.isFrontmost), (false, false));
      expect(AppNavigator.isTopPageRoute(route), isTrue);
    });

    testWidgets('an overlay in no route has no seat, and is no top page', (
      tester,
    ) async {
      await pumpPhone(tester);
      final overlay = OverlayEntry(builder: (_) => const Text('overlay'));
      addTearDown(overlay.dispose);
      AppNavigator.navigatorKey.currentState!.overlay!.insert(overlay);
      await tester.pump();

      final context = tester.element(find.text('overlay'));
      expect(PageSeat.of(context), isNull);
      expect(AppNavigator.isTopPage(context), isFalse);
      overlay.remove();
      await tester.pump();
    });

    testWidgets('a column whose shell is gone shows nothing', (tester) async {
      await shell.pump(tester);
      final seat = PageSeat.of(at(tester, 'root'))!;

      await tester.pumpWidget(const SizedBox.shrink());

      expect((seat.isShown, seat.isFrontmost), (false, false));
    });
  });

  group('leave', () {
    testWidgets('pops a route on top, with its result, and never the first', (
      tester,
    ) async {
      await pumpPhone(tester);
      Object? answer;
      unawaited(shell.open(overWindowPlace).then((value) => answer = value));
      await tester.pumpAndSettle();

      PageSeat.of(at(tester, 'permissions'))!.leave('done');
      await tester.pumpAndSettle();

      expect(answer, 'done');
      expect(find.text('page permissions'), findsNothing);
      PageSeat.of(at(tester, 'phone'))!.leave();
      await tester.pumpAndSettle();
      expect(find.text('page phone'), findsOneWidget);
    });

    testWidgets('takes a route from under another page, which stays', (
      tester,
    ) async {
      await pumpPhone(tester);
      Object? answer;
      unawaited(shell.open(overWindowPlace).then((value) => answer = value));
      await tester.pumpAndSettle();
      final seat = PageSeat.of(at(tester, 'permissions'))!;
      unawaited(shell.open(alertsPlace));
      await tester.pumpAndSettle();

      seat.leave('done');
      await tester.pumpAndSettle();

      expect(answer, 'done');
      expect(find.text('page permissions', skipOffstage: false), findsNothing);
      expect(find.text('page alerts'), findsOneWidget);
      seat.leave();
      await tester.pumpAndSettle();
      expect(find.text('page alerts'), findsOneWidget, reason: 'left once');
    });

    testWidgets('on top it is a pop to both pages', (tester) async {
      final below = <String>[];
      final log = <String>[];
      await pumpPhone(tester, home: _Listening(below));
      unawaited(shell.open(overWindowPlace, page: _Listening(log)));
      await tester.pumpAndSettle();

      PageSeat.of(tester.element(find.byType(_Listening)))!.leave();
      await tester.pumpAndSettle();

      expect(log, ['didPush', 'didPop']);
      expect(below, ['didPush', 'didPushNext', 'didPopNext']);
    });

    testWidgets('takes a page from under a sheet, which stays and whose '
        'PopScope hears nothing', (tester) async {
      await pumpPhone(tester);
      Object? answer;
      unawaited(shell.open(overWindowPlace).then((value) => answer = value));
      await tester.pumpAndSettle();
      final seat = PageSeat.of(at(tester, 'permissions'))!;
      final heard = <bool>[];
      unawaited(
        showModalBottomSheet<void>(
          context: at(tester, 'permissions'),
          builder: (_) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) => heard.add(didPop),
            child: const Text('sheet'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      seat.leave('done');
      await tester.pumpAndSettle();

      expect(answer, 'done');
      expect(find.text('page permissions', skipOffstage: false), findsNothing);
      expect(find.text('sheet'), findsOneWidget);
      expect(heard, isEmpty);
    });

    testWidgets('takes a page with its drawer open, and keeps the result', (
      tester,
    ) async {
      await pumpPhone(tester);
      Object? answer;
      unawaited(
        shell
            .open(
              overWindowPlace,
              page: const Scaffold(
                drawer: Drawer(child: Text('drawer')),
                body: Text('under the drawer'),
              ),
            )
            .then((value) => answer = value),
      );
      await tester.pumpAndSettle();
      final page = tester.element(find.text('under the drawer'));
      Scaffold.of(page).openDrawer();
      await tester.pumpAndSettle();
      expect(ModalRoute.of(page)!.willHandlePopInternally, isTrue);

      PageSeat.of(page)!.leave('done');
      await tester.pumpAndSettle();

      expect(answer, 'done');
      expect(find.text('drawer'), findsNothing);
      expect(find.text('page phone'), findsOneWidget);
    });

    testWidgets('never takes the first route, under a page or a sheet either', (
      tester,
    ) async {
      await pumpPhone(tester);
      final seat = PageSeat.of(at(tester, 'phone'))!;
      for (final open in [
        () => unawaited(shell.open(overWindowPlace)),
        openSheet,
      ]) {
        open();
        await tester.pumpAndSettle();
        seat.leave();
        back();
        await tester.pumpAndSettle();
        expect(find.text('page phone'), findsOneWidget);
      }
    });

    testWidgets('a page in a column goes from under a sheet and a page, which '
        'stay', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(calendarPlace));
      for (final (open, over) in [
        (openSheet, 'sheet'),
        (() => unawaited(shell.open(overWindowPlace)), 'page permissions'),
      ]) {
        final entry = shell.cover(const StubPage('above'));
        open();
        await tester.pumpAndSettle();

        ColumnSeat(shell.controller, ShellColumn.detail, entry).leave('done');
        await tester.pumpAndSettle();

        expect(await entry.left, 'done');
        expect(shell.controller.stackOf(ShellColumn.detail), hasLength(1));
        expect(find.text(over), findsOneWidget);
        back();
        await tester.pumpAndSettle();
      }
    });

    testWidgets("a page in a column leaves itself alone, and the section's "
        'own not at all, covered or not', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(calendarPlace));
      await tester.pump();
      final context = at(tester, 'calendar');
      final below = PageSeat.of(context)!;
      final entry = shell.cover(const StubPage('above'));
      final above = ColumnSeat(shell.controller, ShellColumn.detail, entry);

      below.leave();
      expect(await AppNavigator.maybePop(context), isFalse);
      expect(shell.controller.stackOf(ShellColumn.detail), hasLength(2));

      above.leave();
      expect(shell.controller.stackOf(ShellColumn.detail), hasLength(1));
      above.leave();
      expect(shell.controller.section, calendarPlace);
      await tester.pumpAndSettle();
    });

    testWidgets("does nothing to a section's only page", (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(calendarPlace));
      await tester.pump();

      PageSeat.of(at(tester, 'calendar'))!.leave();
      await tester.pumpAndSettle();

      expect(shell.controller.section, calendarPlace);
      expect(find.text('page calendar'), findsOneWidget);
    });
  });

  // One that subscribes to the observer itself hears nothing in a column. The
  // alarm page is a route of its own on every platform, and
  // `RouteSubscription` is handed an observer other than the app's.
  test('pages listen through AppNavigator, not the route observer', () {
    final subscribers = [
      for (final folder in ['lib/pages', 'lib/widgets'])
        for (final entity in Directory(folder).listSync(recursive: true))
          if (entity is File &&
              entity.path.endsWith('.dart') &&
              RegExp(
                r'[rR]outeObserver\s*\.+\s*subscribe\(',
              ).hasMatch(entity.readAsStringSync()))
            entity.path.replaceAll(r'\', '/'),
    ];
    expect(
      subscribers,
      unorderedEquals([
        'lib/pages/alarm_page.dart',
        'lib/widgets/route_subscription.dart',
      ]),
    );
  });

  group('listen in a column', () {
    late List<String> log;

    setUp(() => log = []);

    /// Shows the calendar, whose page listens and writes to [log] beside what
    /// the controller's listeners hear.
    Future<void> show(WidgetTester tester) async {
      await shell.pump(tester);
      shell.controller.addListener(() => log.add('notified'));
      unawaited(shell.open(calendarPlace, page: _Listening(log)));
      await tester.pump();
      expect(log, ['notified', 'didPush']);
      log.clear();
    }

    testWidgets('a page over the shell covers the page and gives it back, at '
        'once', (tester) async {
      await show(tester);

      for (var round = 0; round < 2; round++) {
        unawaited(shell.open(overWindowPlace));
        expect(log, ['didPushNext'], reason: 'synchronous');
        await tester.pumpAndSettle();
        unawaited(shell.open(overWindowPlace));
        await tester.pumpAndSettle();
        back();
        await tester.pumpAndSettle();
        expect(log, ['didPushNext'], reason: 'one page is still over it');
        back();
        expect(log, ['didPushNext', 'didPopNext'], reason: 'synchronous');
        await tester.pumpAndSettle();
        expect(log, hasLength(2));
        log.clear();
      }
    });

    testWidgets('a dialog and a sheet are not heard', (tester) async {
      await show(tester);

      for (final open in [openDialog, openSheet]) {
        open();
        await tester.pumpAndSettle();
        back();
        await tester.pumpAndSettle();
      }

      expect(log, isEmpty);
    });

    for (final (name, go) in <(String, void Function(ShellHarness))>[
      ('another section', (shell) => unawaited(shell.open(allNotesPlace))),
      ('Root', (shell) => shell.controller.showRoot()),
    ]) {
      testWidgets('$name takes the page: didPop, mounted still, before the '
          'controller tells', (tester) async {
        await show(tester);
        final context = tester.element(find.byType(_Listening));

        go(shell);

        expect(log, ['didPop', 'notified']);
        final page = _Recorder(log);
        AppNavigator.listen(page, context);
        expect(log, hasLength(2), reason: 'its entry is gone for good');
        await tester.pumpAndSettle();
        unawaited(shell.open(overWindowPlace));
        await tester.pumpAndSettle();
        expect(log, hasLength(2), reason: 'nothing after didPop');
      });
    }

    testWidgets('left while covered, it hears didPop and no way back', (
      tester,
    ) async {
      await show(tester);
      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();

      shell.controller.showRoot();
      await tester.pumpAndSettle();
      expect(log, ['didPushNext', 'didPop', 'notified']);

      back();
      await tester.pumpAndSettle();
      expect(log, hasLength(3));
    });

    testWidgets('Go to Root from a page over it is heard as on the phone: '
        'shown again, then left', (tester) async {
      await show(tester);
      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();

      AppNavigator.popUntilFirst(at(tester, 'permissions'));
      await tester.pumpAndSettle();

      expect(log, ['didPushNext', 'didPopNext', 'didPop', 'notified']);
    });

    testWidgets('a section picked again tells nothing', (tester) async {
      await show(tester);

      unawaited(shell.open(calendarPlace));
      await tester.pumpAndSettle();

      expect(log, isEmpty);
    });

    // As on the phone, where a restored chain is pushed before its first
    // frame: the page beneath subscribes covered, and reads that it is.
    testWidgets('built with a page already over the shell, a page hears no '
        'didPushNext, reads that it is not shown, and hears the way back', (
      tester,
    ) async {
      final shown = <bool>[];
      await shell.pump(tester);
      unawaited(
        shell.open(
          calendarPlace,
          page: _Listening(
            log,
            onPush: (context) => shown.add(PageSeat.of(context)!.isShown),
          ),
        ),
      );
      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      expect(log, ['didPush']);
      expect(shown, [false]);

      back();
      await tester.pumpAndSettle();
      expect(log, ['didPush', 'didPopNext']);
    });

    // Neither the page's removal from under the dialog nor the dialog's end is
    // a pop the home itself hears of.
    testWidgets('a page removed from under a dialog gives the page back, and '
        'the next one covers it anew', (tester) async {
      await show(tester);
      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      final page = ModalRoute.of(at(tester, 'permissions'))!;
      openDialog();
      await tester.pumpAndSettle();
      shell.navigator.removeRoute(page);
      expect(log, ['didPushNext', 'didPopNext'], reason: 'a dialog hides none');
      back();
      await tester.pumpAndSettle();
      expect(log, hasLength(2));

      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      expect(log, ['didPushNext', 'didPopNext', 'didPushNext']);
    });

    // On the phone the observer speaks between two page routes alone, and the
    // calendar counts on not hearing of its own sheets' pages.
    testWidgets('a page pushed from a sheet tells it nothing, coming or going, '
        'though it is not shown meanwhile', (tester) async {
      await show(tester);
      final seat = ColumnSeat(
        shell.controller,
        ShellColumn.detail,
        shell.controller.stackOf(ShellColumn.detail).single,
      );
      openSheet();
      await tester.pumpAndSettle();
      for (final leave in <void Function(ModalRoute<dynamic>)>[
        (_) => back(),
        shell.navigator.removeRoute,
      ]) {
        unawaited(shell.open(overWindowPlace));
        await tester.pumpAndSettle();
        expect(seat.isShown, isFalse);
        leave(ModalRoute.of(at(tester, 'permissions'))!);
        await tester.pumpAndSettle();
        expect(seat.isShown, isTrue);
      }
      back();
      await tester.pumpAndSettle();
      expect(log, isEmpty);

      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      back();
      await tester.pumpAndSettle();
      expect(log, ['didPushNext', 'didPopNext'], reason: 'pushed directly');
    });

    testWidgets('a page whose sheet went from under it gives the page back, '
        'on the phone and here', (tester) async {
      final phone = <String>[];
      for (final (heard, pump) in [
        (phone, () => pumpPhone(tester, home: _Listening(phone))),
        (log, () => show(tester)),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await pump();
        heard.clear();
        openSheet();
        await tester.pumpAndSettle();
        final sheet = ModalRoute.of(tester.element(find.text('sheet')))!;
        unawaited(shell.open(overWindowPlace));
        await tester.pumpAndSettle();
        shell.navigator.removeRoute(sheet);
        await tester.pumpAndSettle();
        back();
        await tester.pumpAndSettle();
        expect(heard, ['didPopNext']);
      }
    });

    testWidgets('a page over it removed, or replaced by a popup, gives the '
        'page back, which the phone would leave deaf', (tester) async {
      await show(tester);
      for (final end in <void Function(ModalRoute<dynamic>)>[
        shell.navigator.removeRoute,
        (over) => shell.navigator.replace(
          oldRoute: over,
          newRoute: RawDialogRoute<void>(
            pageBuilder: (_, _, _) => const Text('popup'),
          ),
        ),
      ]) {
        unawaited(shell.open(overWindowPlace));
        await tester.pumpAndSettle();
        expect(log, ['didPushNext']);
        end(ModalRoute.of(at(tester, 'permissions'))!);
        expect(log, ['didPushNext', 'didPopNext']);
        await tester.pumpAndSettle();
        log.clear();
      }
      back();
      await tester.pumpAndSettle();
      expect(log, isEmpty);
    });

    testWidgets('a page that takes the place of a popup is known to be there', (
      tester,
    ) async {
      await show(tester);
      final seat = ColumnSeat(
        shell.controller,
        ShellColumn.detail,
        shell.controller.stackOf(ShellColumn.detail).single,
      );
      openDialog();
      await tester.pumpAndSettle();
      final page = MaterialPageRoute<void>(
        builder: (_) => const StubPage('instead'),
      );
      unawaited(shell.navigator.pushReplacement<void, void>(page));
      await tester.pumpAndSettle();

      expect(AppNavigator.routeObserver.pageRoutes.last, same(page));
      expect(PageSeat.of(at(tester, 'instead'))!.isShown, isTrue);
      expect(seat.isShown, isFalse);

      back();
      await tester.pumpAndSettle();
      expect(seat.isShown, isTrue);
    });

    testWidgets('a page over the shell replaced by another tells nothing', (
      tester,
    ) async {
      await show(tester);
      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      log.clear();

      unawaited(
        AppNavigator.pushReplacement<void, void>(
          at(tester, 'permissions'),
          const StubPage('replacing'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('page replacing'), findsOneWidget);
      expect(log, isEmpty);

      back();
      await tester.pumpAndSettle();
      expect(log, ['didPopNext']);
    });

    testWidgets('two that listen in one page are both told, and one that '
        'throws costs neither the other nor the change', (tester) async {
      await shell.pump(tester);
      final opened = shell.open(calendarPlace);
      await tester.pump();
      var left = false;
      unawaited(opened.then((_) => left = true));
      final context = at(tester, 'calendar');
      var notified = 0;
      shell.controller.addListener(() => notified++);
      AppNavigator.listen(
        _Recorder(log, 'first ', () => throw StateError('told')),
        context,
      );
      AppNavigator.listen(_Recorder(log, 'second '), context);
      log.clear();

      unawaited(shell.open(overWindowPlace));
      expect(tester.takeException(), isStateError);
      expect(log, ['first didPushNext', 'second didPushNext']);
      await tester.pumpAndSettle();
      back();
      expect(tester.takeException(), isStateError);
      await tester.pumpAndSettle();
      log.clear();

      shell.controller.showRoot();
      expect(tester.takeException(), isStateError);
      expect(log, ['first didPop', 'second didPop']);
      expect(notified, 1);
      await tester.pumpAndSettle();
      expect(find.text('page root'), findsOneWidget);
      expect(left, isTrue);
    });

    testWidgets('a page may pick a place as it goes, and as it is shown '
        'again', (tester) async {
      await shell.pump(tester);
      for (final (go, landed) in <(VoidCallback, String)>[
        (() => unawaited(shell.open(recentPlace)), 'recentNotes'),
        (shell.controller.showRoot, 'root'),
      ]) {
        unawaited(shell.open(calendarPlace));
        await tester.pump();
        var picked = false;
        final goes = _Recorder(log, '', () {
          if (picked) return;
          picked = true;
          go();
        });
        AppNavigator.listen(goes, at(tester, 'calendar'));
        unawaited(shell.open(allNotesPlace));
        await tester.pumpAndSettle();
        expect(find.text('page $landed'), findsOneWidget, reason: 'didPop');

        unawaited(shell.open(calendarPlace));
        await tester.pump();
        final returns = _OnReturn(go);
        AppNavigator.listen(returns, at(tester, 'calendar'));
        unawaited(shell.open(overWindowPlace));
        await tester.pumpAndSettle();
        back();
        await tester.pumpAndSettle();
        expect(find.text('page $landed'), findsOneWidget, reason: 'didPopNext');
      }
    });

    testWidgets('a shell remounted with its controller keeps the new pages '
        'told', (tester) async {
      await show(tester);
      await shell.remount(
        tester,
        AppShell(key: UniqueKey(), controller: shell.controller),
      );
      expect(log, ['didPush'], reason: 'the page is built anew');

      unawaited(shell.open(overWindowPlace));
      expect(log, ['didPush', 'didPushNext']);
      await tester.pumpAndSettle();
    });

    testWidgets('one is let go of though the Mac layout went off first', (
      tester,
    ) async {
      await shell.pump(tester);
      final page = _Recorder(log);
      AppNavigator.listen(page, at(tester, 'root'));
      log.clear();

      MacLayout.debugActive = false;
      AppNavigator.unlisten(page);
      MacLayout.debugActive = true;

      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      expect(log, isEmpty);
    });

    // The launch replay queues its whole chain before the first frame.
    testWidgets('a section the replay seats and covers at once is built '
        'covered, and hears the way back', (tester) async {
      await shell.pump(tester);
      unawaited(
        AppNavigator.rootPushInstant<void>(
          _Listening(log),
          destination: calendarPlace,
        ),
      );
      unawaited(
        AppNavigator.rootPushInstant<void>(
          const StubPage('permissions'),
          destination: overWindowPlace,
        ),
      );
      await tester.pumpAndSettle();
      expect(shell.controller.section, calendarPlace);
      expect(find.text('page permissions'), findsOneWidget);
      expect(log, ['didPush']);

      back();
      await tester.pumpAndSettle();
      expect(log, ['didPush', 'didPopNext']);
    });

    testWidgets('one that lets go hears nothing more, in the pass under way '
        'too', (tester) async {
      await shell.pump(tester);
      final context = at(tester, 'root');
      final last = _Recorder(log, 'last ');
      final first = _Recorder(log, 'first ', () => AppNavigator.unlisten(last));
      void listenBoth() {
        AppNavigator.listen(first, context);
        AppNavigator.listen(last, context);
        log.clear();
      }

      listenBoth();
      unawaited(shell.open(overWindowPlace));
      expect(log, ['first didPushNext']);
      await tester.pumpAndSettle();
      back();
      await tester.pumpAndSettle();
      expect(log, ['first didPushNext', 'first didPopNext']);

      listenBoth();
      unawaited(shell.open(calendarPlace));
      expect(log, ['first didPop']);
      await tester.pumpAndSettle();
    });

    testWidgets('asked for twice, it is told once', (tester) async {
      await shell.pump(tester);
      final page = _Recorder(log);
      final context = at(tester, 'root');

      AppNavigator.listen(page, context);
      AppNavigator.listen(page, context);
      expect(log, ['didPush']);

      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      expect(log, ['didPush', 'didPushNext']);
    });

    testWidgets('the page of a shell handed another controller is let go of', (
      tester,
    ) async {
      final other = ShellController(root: const StubPage('other'));
      addTearDown(other.dispose);
      await show(tester);

      await shell.remount(tester, AppShell(controller: other));
      expect(find.byType(_Listening), findsNothing);
      shell.controller.showRoot();

      expect(log, ['notified'], reason: 'the page is disposed by now');
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('over the shell a page is on its own route, and hears that', (
      tester,
    ) async {
      await show(tester);
      final over = <String>[];
      unawaited(shell.open(overWindowPlace, page: _Listening(over)));
      await tester.pumpAndSettle();
      expect(over, ['didPush']);

      back();
      expect(over, ['didPush', 'didPop']);
      expect(log, ['didPushNext', 'didPopNext']);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('listen on a route is the observer subscribed to: the same '
      'calls, in the same order', (tester) async {
    final listened = <String>[];
    final subscribed = <String>[];
    final page = _Recorder(listened);
    final twin = _Recorder(subscribed);
    void expectSame(List<String> calls) {
      expect(listened, calls);
      expect(subscribed, calls);
    }

    await pumpPhone(tester);
    unawaited(shell.open(allNotesPlace));
    await tester.pumpAndSettle();
    final context = at(tester, 'allNotes');
    final route = ModalRoute.of(context)! as PageRoute<dynamic>;
    for (var asked = 0; asked < 2; asked++) {
      AppNavigator.listen(page, context);
      AppNavigator.routeObserver.subscribe(twin, route);
      expectSame(['didPush']);
    }

    unawaited(shell.open(overWindowPlace));
    expectSame(['didPush', 'didPushNext']);
    await tester.pumpAndSettle();
    back();
    expectSame(['didPush', 'didPushNext', 'didPopNext']);
    await tester.pumpAndSettle();
    openDialog();
    await tester.pumpAndSettle();
    back();
    await tester.pumpAndSettle();
    expectSame(['didPush', 'didPushNext', 'didPopNext']);
    back();
    expectSame(['didPush', 'didPushNext', 'didPopNext', 'didPop']);
    await tester.pumpAndSettle();

    AppNavigator.unlisten(page);
    AppNavigator.routeObserver.unsubscribe(twin);
    expect(AppNavigator.routeObserver.debugObservingRoute(route), isFalse);
  });

  group('the ways back from a seat', () {
    /// A settings bar over a page that answers for itself, with something
    /// of its own to close once [_Local.open] has run.
    Future<List<bool>> showLocal(WidgetTester tester) async {
      final asked = <bool>[];
      await shell.pump(tester);
      unawaited(
        shell.open(
          calendarPlace,
          page: PopScope(
            onPopInvokedWithResult: (didPop, _) => asked.add(didPop),
            child: const _Local(),
          ),
        ),
      );
      await tester.pump();
      return asked;
    }

    testWidgets("a bar's way back closes what the page has open, and no "
        'PopScope hears of it; a first page has none for that either', (
      tester,
    ) async {
      final asked = await showLocal(tester);
      tester.state<_LocalState>(find.byType(_Local)).open();
      await tester.pumpAndSettle();
      expect(find.byType(BackButton), findsNothing);
      expect(find.byType(ShellBackButton), findsNothing);
      back();
      await tester.pumpAndSettle();

      shell.cover(
        PopScope(
          onPopInvokedWithResult: (didPop, _) => asked.add(didPop),
          child: const _Local(),
        ),
      );
      await tester.pumpAndSettle();
      tester.state<_LocalState>(find.byType(_Local)).open();
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
      await tester.tap(find.byType(ShellBackButton));
      await tester.pumpAndSettle();

      expect(find.text('closed'), findsOneWidget);
      expect(shell.controller.stackOf(ShellColumn.detail), hasLength(2));
      expect(asked, isEmpty);
    });

    testWidgets('pop and maybePop close it too, and then leave the section '
        'where it is', (tester) async {
      final asked = await showLocal(tester);
      final context = tester.element(find.byType(_Local));

      for (final way in <Future<void> Function()>[
        () async => AppNavigator.pop(context),
        () => AppNavigator.maybePop(context),
      ]) {
        tester.state<_LocalState>(find.byType(_Local)).open();
        await tester.pump();
        await way();
        await tester.pumpAndSettle();
        expect(find.text('closed'), findsOneWidget);

        await way();
        await tester.pumpAndSettle();
        expect(find.byType(_Local), findsOneWidget);
        expect(find.byType(AppSidebar), findsOneWidget);
      }
      expect(asked, isEmpty);
    });

    testWidgets('on the phone the arrow asks a PopScope, which may refuse', (
      tester,
    ) async {
      await pumpPhone(tester);
      final asked = <bool>[];
      unawaited(
        shell.open(
          overWindowPlace,
          page: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) => asked.add(didPop),
            child: const _Local(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(asked, [false]);
      expect(find.byType(_Local), findsOneWidget);
    });

    testWidgets('a raw pop of the home is refused, as often as it comes, and '
        'what is open over it still closes', (tester) async {
      await showLocal(tester);
      final local = tester.state<_LocalState>(find.byType(_Local))..open();
      await tester.pump();

      back();
      await tester.pumpAndSettle();
      expect(find.text('closed'), findsOneWidget);
      expect(local.mounted, isTrue);
      for (var pops = 0; pops < 2; pops++) {
        back();
        await tester.pumpAndSettle();
        expect(find.byType(AppSidebar), findsOneWidget);
        expect(find.byType(_Local), findsOneWidget);
      }

      // The navigator is as it was: a page goes over the shell and back.
      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();
      expect(find.text('page permissions'), findsOneWidget);
      back();
      await tester.pumpAndSettle();
      expect(find.byType(_Local), findsOneWidget);
    });

    testWidgets('the home may be replaced, and pops like any other route once '
        'no shell is in it', (tester) async {
      await shell.pump(tester);

      unawaited(
        shell.navigator.pushReplacement<void, void>(
          MaterialPageRoute<void>(builder: (_) => const StubPage('instead')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('page instead'), findsOneWidget);
      expect(shell.controller.isAttached, isFalse);

      unawaited(
        shell.navigator.push(
          ShellHomeRoute(builder: (_) => const StubPage('bare')),
        ),
      );
      await tester.pumpAndSettle();
      back();
      await tester.pumpAndSettle();
      expect(find.text('page instead'), findsOneWidget);
    });

    testWidgets('a debug build finds a home that was popped all the same, or '
        'removed', (tester) async {
      await shell.pump(tester);
      final home = ModalRoute.of(at(tester, 'root'))!;

      // Told to the observer by hand: `ShellHomeRoute` lets no pop through,
      // and a removal would leave the test an empty navigator.
      for (final told in [
        AppNavigator.routeObserver.didPop,
        AppNavigator.routeObserver.didRemove,
      ]) {
        expect(() => told(home, null), throwsAssertionError);
      }
    });
  });
}

/// Writes what it is told to [log], and runs [onTold] after each but the
/// first.
class _Recorder with RouteAware {
  _Recorder(this.log, [this.name = '', this.onTold]);

  final List<String> log;
  final String name;
  final VoidCallback? onTold;

  void _tell(String what) {
    log.add('$name$what');
    onTold?.call();
  }

  @override
  void didPush() => log.add('${name}didPush');

  @override
  void didPushNext() => _tell('didPushNext');

  @override
  void didPopNext() => _tell('didPopNext');

  @override
  void didPop() => _tell('didPop');
}

/// Goes somewhere else the moment its page is shown again.
class _OnReturn with RouteAware {
  _OnReturn(this.go);

  final VoidCallback go;

  @override
  void didPopNext() => go();
}

/// A page that listens the way the app's nine direct ones do.
class _Listening extends StatefulWidget {
  const _Listening(this.log, {this.onPush});

  final List<String> log;
  final ValueChanged<BuildContext>? onPush;

  @override
  State<_Listening> createState() => _ListeningState();
}

class _ListeningState extends State<_Listening> with RouteAware {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.of(context) is PageRoute) {
      AppNavigator.listen(this, context);
    }
  }

  @override
  void dispose() {
    AppNavigator.unlisten(this);
    super.dispose();
  }

  void _tell(String what) => widget.log.add(mounted ? what : '$what unmounted');

  @override
  void didPush() {
    _tell('didPush');
    widget.onPush?.call(context);
  }

  @override
  void didPushNext() => _tell('didPushNext');

  @override
  void didPopNext() => _tell('didPopNext');

  @override
  void didPop() => _tell('didPop');

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

/// Asks for its seat at each point of its life.
class _Asking extends StatefulWidget {
  const _Asking(this.seats);

  final Map<String, PageSeat?> seats;

  @override
  State<_Asking> createState() => _AskingState();
}

class _AskingState extends State<_Asking> {
  void _ask(String when) => widget.seats[when] = PageSeat.of(context);

  @override
  void initState() {
    super.initState();
    _ask('initState');
  }

  @override
  void deactivate() {
    _ask('deactivate');
    super.deactivate();
  }

  @override
  void dispose() {
    _ask('dispose');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _ask('build');
    return const SizedBox.expand();
  }
}

/// A page under a settings bar with one thing of its own to close, held as an
/// in-page panel is: by an entry in its route's local history.
class _Local extends StatefulWidget {
  const _Local();

  @override
  State<_Local> createState() => _LocalState();
}

class _LocalState extends State<_Local> {
  bool _open = false;

  void open() {
    ModalRoute.of(context)!.addLocalHistoryEntry(
      LocalHistoryEntry(onRemove: () => setState(() => _open = false)),
    );
    setState(() => _open = true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SettingsAppBar(title: 'local'),
    body: Text(_open ? 'open' : 'closed'),
  );
}
