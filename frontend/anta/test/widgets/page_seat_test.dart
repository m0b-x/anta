import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/app_shell.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/unified_app_bars.dart';

import 'support/shell_harness.dart';

/// Where a page sits (`PageSeat`), what it is told there
/// (`AppNavigator.listen`), and how it is left — in a column of the Mac's
/// shell, and on a route, where all of it is the navigator's own.
void main() {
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
      unawaited(shell.open(settingsPlace));
      await tester.pumpAndSettle();
      openDialog();
      await tester.pumpAndSettle();

      final settings = at(tester, 'settings');
      final dialog = tester.element(find.text('dialog'));
      for (final (context, on) in [
        (settings, isA<PageRoute<dynamic>>()),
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
      expect(settings.mounted, isTrue, reason: 'still on its way out');
      expect(PageSeat.of(settings), isA<RouteSeat>());
      expect(PageSeat.of(settings)!.isShown, isFalse);
      expect(AppNavigator.isTopPage(settings), isFalse);
      await tester.pumpAndSettle();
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
        unawaited(shell.open(settingsPlace));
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

      unawaited(shell.open(settingsPlace));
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
      unawaited(shell.open(settingsPlace).then((value) => answer = value));
      await tester.pumpAndSettle();

      PageSeat.of(at(tester, 'settings'))!.leave('done');
      await tester.pumpAndSettle();

      expect(answer, 'done');
      expect(find.text('page settings'), findsNothing);
      PageSeat.of(at(tester, 'phone'))!.leave();
      await tester.pumpAndSettle();
      expect(find.text('page phone'), findsOneWidget);
    });

    testWidgets('takes a route from under what is over it, which stays', (
      tester,
    ) async {
      await pumpPhone(tester);
      Object? answer;
      unawaited(shell.open(settingsPlace).then((value) => answer = value));
      await tester.pumpAndSettle();
      final seat = PageSeat.of(at(tester, 'settings'))!;
      openDialog();
      await tester.pumpAndSettle();

      seat.leave('done');
      await tester.pumpAndSettle();

      expect(answer, 'done');
      expect(find.text('page settings', skipOffstage: false), findsNothing);
      expect(find.text('dialog'), findsOneWidget);
      seat.leave();
      await tester.pumpAndSettle();
      expect(find.text('dialog'), findsOneWidget, reason: 'left only once');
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
        unawaited(shell.open(settingsPlace));
        expect(log, ['didPushNext'], reason: 'synchronous');
        await tester.pumpAndSettle();
        unawaited(shell.open(settingsPlace));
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
        unawaited(shell.open(settingsPlace));
        await tester.pumpAndSettle();
        expect(log, hasLength(2), reason: 'nothing after didPop');
      });
    }

    testWidgets('left while covered, it hears didPop and no way back', (
      tester,
    ) async {
      await show(tester);
      unawaited(shell.open(settingsPlace));
      await tester.pumpAndSettle();

      AppNavigator.popUntilFirst(at(tester, 'settings'));
      await tester.pumpAndSettle();

      expect(log, ['didPushNext', 'didPop', 'notified']);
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
      unawaited(shell.open(settingsPlace));
      await tester.pumpAndSettle();
      expect(log, ['didPush']);
      expect(shown, [false]);

      back();
      await tester.pumpAndSettle();
      expect(log, ['didPush', 'didPopNext']);
    });

    // A page removed from under a dialog is no pop the home hears of, on the
    // phone either.
    testWidgets('never two didPushNext in a row, though the way back between '
        'them went unheard', (tester) async {
      await show(tester);
      unawaited(shell.open(settingsPlace));
      await tester.pumpAndSettle();
      final seat = PageSeat.of(at(tester, 'settings'))!;
      openDialog();
      await tester.pumpAndSettle();
      seat.leave();
      back();
      await tester.pumpAndSettle();

      unawaited(shell.open(settingsPlace));
      await tester.pumpAndSettle();
      expect(log, ['didPushNext']);

      back();
      await tester.pumpAndSettle();
      expect(log, ['didPushNext', 'didPopNext']);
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
      unawaited(shell.open(settingsPlace));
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

      unawaited(shell.open(settingsPlace));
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
      unawaited(shell.open(settingsPlace, page: _Listening(over)));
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

    unawaited(shell.open(settingsPlace));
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

    testWidgets("a bar's back arrow closes what the page has open, and no "
        'PopScope hears of it', (tester) async {
      final asked = await showLocal(tester);
      expect(find.byType(BackButton), findsNothing, reason: 'nothing to close');

      tester.state<_LocalState>(find.byType(_Local)).open();
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.text('closed'), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      expect(shell.controller.section, calendarPlace);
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

    testWidgets('a raw pop of the home is refused in a debug build', (
      tester,
    ) async {
      await shell.pump(tester);
      final home = ModalRoute.of(at(tester, 'root'))!;

      // Told to the observer by hand: a real pop throws from inside the
      // navigator, whose exit animation then outlives the test.
      expect(
        () => AppNavigator.routeObserver.didPop(home, null),
        throwsAssertionError,
      );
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
