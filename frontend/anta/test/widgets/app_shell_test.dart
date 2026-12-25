import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/sync/sync_bloc.dart';
import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/app_user.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/sync_binding.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/sync/sync_status.dart';
import 'package:anta/widgets/app_places.dart';
import 'package:anta/widgets/app_sidebar.dart';

import '../services/pairing_support.dart';
import '../support/fake_sync_engine.dart';
import 'support/shell_harness.dart';

/// The Mac's shell on the app's own navigator: the sidebar, where a page
/// lands, what is recorded, and that nothing pops the home.
void main() {
  final l10n = AppLocalizationsEn();
  late ShellHarness shell;

  setUp(() => shell = ShellHarness());

  Finder row(String id) => find.bySemanticsIdentifier(id);

  bool selected(WidgetTester tester, String id) =>
      tester
          .getSemantics(row(id))
          .getSemanticsData()
          .flagsCollection
          .isSelected
          .toBoolOrNull() ??
      false;

  Finder scrim() => find.byWidgetPredicate(
    (widget) => widget is ModalBarrier && widget.dismissible == true,
  );

  group('the sidebar', () {
    testWidgets('lists the ten places, Root under Folders, and the sync row '
        'last', (tester) async {
      await shell.pump(tester);

      var top = AppBarMetrics.toolbarHeight;
      for (final (id, label) in [
        (SemanticsIds.sidebarCalendar, l10n.calendar),
        (SemanticsIds.sidebarCalendarOverview, l10n.calendarOverview),
        (SemanticsIds.sidebarCalendarReport, l10n.reportTitle),
        (SemanticsIds.sidebarCalendarChecks, l10n.calendarChecks),
        (SemanticsIds.sidebarCalendarCategories, l10n.calendarCategories),
        (SemanticsIds.sidebarAlerts, l10n.alertsTitle),
        (SemanticsIds.sidebarAllNotes, l10n.allNotes),
        (SemanticsIds.sidebarRecent, l10n.recent),
        (SemanticsIds.sidebarCounters, l10n.counterSettings),
        (SemanticsIds.sidebarCharts, l10n.charts),
        (SemanticsIds.sidebarRoot, l10n.rootFolder),
        (SemanticsIds.sidebarSync, l10n.sharingSettings),
      ]) {
        expect(row(id), findsOneWidget, reason: id);
        expect(
          find.descendant(of: row(id), matching: find.text(label)),
          findsOneWidget,
          reason: id,
        );
        final rect = tester.getRect(row(id));
        expect(rect.top, greaterThanOrEqualTo(top), reason: '$id: order');
        expect(rect.height, ShellMetrics.sidebarRowHeight, reason: id);
        top = rect.bottom;
      }
      for (final label in [l10n.calendar, l10n.notes, l10n.folders]) {
        expect(find.text(label), findsWidgets, reason: label);
      }
    });

    testWidgets('is a tonal panel in its zone, a hairline before the content', (
      tester,
    ) async {
      await shell.pump(tester);

      expect(
        tester.getSize(find.byType(AppSidebar)),
        const Size(ShellMetrics.sidebarZoneWidth, 800),
      );
      expect(
        tester.getRect(row(SemanticsIds.shellContent)),
        const Rect.fromLTRB(
          ShellMetrics.sidebarZoneWidth + ShellMetrics.columnHairline,
          0,
          1280,
          800,
        ),
      );
    });

    testWidgets("at the window's least height its rows scroll and the sync row "
        'stays', (tester) async {
      await shell.pump(tester, surface: const Size(700, 480));
      final sync = tester.getRect(row(SemanticsIds.sidebarSync));
      expect(sync.bottom, lessThanOrEqualTo(480 - ShellMetrics.sidebarInset));

      final root = find.descendant(
        of: find.byType(AppSidebar),
        matching: find.text(l10n.rootFolder),
      );
      await tester.scrollUntilVisible(
        root,
        60,
        scrollable: find.descendant(
          of: find.byType(AppSidebar),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.getRect(root).bottom, lessThanOrEqualTo(sync.top));
      expect(tester.getRect(row(SemanticsIds.sidebarSync)), sync);
    });

    testWidgets('German at twice the text size fits', (tester) async {
      await shell.pump(
        tester,
        locale: const Locale('de'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('the selected row follows the controller', (tester) async {
      await shell.pump(tester);
      expect(selected(tester, SemanticsIds.sidebarRoot), isTrue);

      for (final place in AppPlace.values) {
        unawaited(shell.open(NavDestination(place.kind)));
        await tester.pump();

        expect(find.text('page ${place.kind.name}'), findsOneWidget);
        for (final other in AppPlace.values) {
          expect(
            selected(tester, other.sidebarId),
            other == place,
            reason: '${other.name} at ${place.name}',
          );
        }
        expect(selected(tester, SemanticsIds.sidebarRoot), isFalse);
      }

      await tester.tap(row(SemanticsIds.sidebarRoot));
      await tester.pump();

      expect(selected(tester, SemanticsIds.sidebarRoot), isTrue);
      expect(find.text('page root'), findsOneWidget);
    });

    // No frame between the taps: the pages are the app's own, and building
    // one would drag in every bloc it reads.
    testWidgets(
      'a row selects its section and never stacks, tapped twice too',
      (tester) async {
        await shell.pump(tester);

        for (final place in AppPlace.values) {
          await tester.tap(row(place.sidebarId));
          await tester.tap(row(place.sidebarId));

          expect(shell.controller.section?.kind, place.kind);
          expect(
            shell.controller.stackOf(ShellColumn.detail),
            hasLength(1),
            reason: place.name,
          );
        }
        expect(shell.controller.revision, AppPlace.values.length);
        expect(shell.routes.pushed, hasLength(1), reason: 'the home alone');

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets('the sync row opens the sync settings over the window', (
      tester,
    ) async {
      await shell.pump(tester);

      await tester.tap(row(SemanticsIds.sidebarSync));

      expect(
        shell.routes.pushed.last.settings.arguments,
        const NavDestination(NavDestinationKind.syncSettings),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets("the sync row says the drawer's status line once it is read", (
      tester,
    ) async {
      const binding = SyncBinding(
        spaceId: 'space-1',
        ownerUid: 'uid-a',
        accountUid: 'uid-a',
      );
      final auth = FakeAuthService(user: userA);
      final engine = FakeSyncEngine();
      final reader = _StatusReader(
        SyncStatus(
          binding: binding,
          lastPullAt: DateTime.utc(2026, 12, 25),
          pendingCount: 3,
        ),
      );
      GetIt.I.registerFactory<SyncBloc>(
        () => SyncBloc(
          authService: auth,
          statusReader: () => reader,
          engine: () async => engine,
        ),
      );
      addTearDown(() async {
        await engine.statuses.close();
        await auth.dispose();
        await GetIt.I.reset();
      });
      await shell.pump(tester);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: row(SemanticsIds.sidebarSync),
          matching: find.text(l10n.syncPendingCount(3)),
        ),
        findsOneWidget,
      );
    });
  });

  group('the content column', () {
    testWidgets("reads its own size, not the window's", (tester) async {
      late Size seen;
      await shell.pump(tester);
      unawaited(
        shell.open(
          calendarPlace,
          page: Builder(
            builder: (context) {
              seen = MediaQuery.sizeOf(context);
              return const SizedBox.expand();
            },
          ),
        ),
      );
      await tester.pump();

      expect(
        seen,
        const Size(
          1280 - ShellMetrics.sidebarZoneWidth - ShellMetrics.columnHairline,
          800,
        ),
      );

      tester.view.physicalSize = const Size(900, 600);
      await tester.pump();
      expect(seen.width, 900 - ShellMetrics.sidebarZoneWidth - 1);
    });

    testWidgets('a section is disposed when it is left, and the next of the '
        'same widget starts fresh', (tester) async {
      final log = <String>[];
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace, page: _Logged('all', log)));
      await tester.pump();
      unawaited(shell.open(recentPlace, page: _Logged('recent', log)));
      await tester.pump();

      expect(log, ['all in', 'recent in', 'all out']);
    });

    testWidgets('a dialog and a full-window page cover the sidebar', (
      tester,
    ) async {
      await shell.pump(tester);
      final context = tester.element(find.text('page root'));
      unawaited(
        showDialog<void>(
          context: context,
          builder: (_) => const AlertDialog(content: Text('dialog')),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.getRect(scrim()), const Rect.fromLTWH(0, 0, 1280, 800));
      await tester.tapAt(tester.getCenter(find.byType(AppSidebar)));
      await tester.pumpAndSettle();
      expect(find.text('dialog'), findsNothing, reason: 'the barrier took it');
      expect(shell.controller.revision, 0);

      unawaited(shell.open(settingsPlace));
      await tester.pumpAndSettle();
      expect(find.byType(AppSidebar), findsNothing);
      expect(tester.getSize(find.byType(StubPage)), const Size(1280, 800));
    });
  });

  group('placement through the push helpers', () {
    testWidgets('each of the five seats a sidebar page, and pushes any other', (
      tester,
    ) async {
      await shell.pump(tester);
      BuildContext context() => tester.element(find.byType(StubPage).first);
      final helpers = <String, Future<void> Function(NavDestination)>{
        'push': (to) => AppNavigator.push(
          context(),
          StubPage(to.kind.name),
          destination: to,
        ),
        'pushNoAnimation': (to) => AppNavigator.pushNoAnimation(
          context(),
          StubPage(to.kind.name),
          destination: to,
        ),
        'pushReplacement': (to) => AppNavigator.pushReplacement(
          context(),
          StubPage(to.kind.name),
          destination: to,
        ),
        'rootPush': (to) =>
            AppNavigator.rootPush(StubPage(to.kind.name), destination: to),
        'rootPushInstant': (to) => AppNavigator.rootPushInstant(
          StubPage(to.kind.name),
          destination: to,
        ),
      };
      for (final MapEntry(key: name, value: open) in helpers.entries) {
        shell.controller.showRoot();
        await tester.pumpAndSettle();
        final before = shell.routes.pushed.length;

        unawaited(open(calendarPlace));
        await tester.pumpAndSettle();
        expect(shell.controller.section, calendarPlace, reason: name);
        expect(shell.routes.pushed, hasLength(before), reason: name);

        unawaited(open(settingsPlace));
        await tester.pumpAndSettle();
        expect(shell.controller.section, calendarPlace, reason: name);
        expect(shell.routes.pushed, hasLength(before + 1), reason: name);
        // The home is still beneath, `pushReplacement` included.
        shell.navigator.pop();
        await tester.pumpAndSettle();
        expect(find.byType(AppSidebar), findsOneWidget, reason: name);
      }
    });

    testWidgets('with a route over the shell a sidebar page is pushed over it '
        '(D4)', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(settingsPlace));
      await tester.pumpAndSettle();

      unawaited(shell.open(calendarPlace));
      await tester.pumpAndSettle();

      expect(shell.controller.section, isNull);
      expect(shell.routes.pushed.last.settings.arguments, calendarPlace);
      expect(shell.history.stack, [settingsPlace, calendarPlace]);
    });
  });

  group('leaving', () {
    testWidgets('no way back from a column pops the home', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(calendarPlace));
      await tester.pump();
      final context = tester.element(find.text('page calendar'));

      expect(AppNavigator.canPop(context), isFalse);
      expect(await AppNavigator.maybePop(context), isFalse);
      AppNavigator.pop(context);
      AppNavigator.popUntilFirst(context);
      expect(await shell.navigator.maybePop(), isTrue, reason: 'held');
      expect(await tester.binding.handlePopRoute(), isTrue, reason: 'held');
      await tester.pumpAndSettle();

      expect(find.text('page calendar'), findsOneWidget);
      expect(find.byType(AppSidebar), findsOneWidget);
    });

    testWidgets('a pop from outside the columns is refused', (tester) async {
      await shell.pump(tester);
      final sidebar = tester.element(find.byType(AppSidebar));

      expect(() => AppNavigator.pop(sidebar), throwsAssertionError);
      expect(AppNavigator.rootPop, throwsAssertionError);
      expect(await AppNavigator.maybePop(sidebar), isFalse);
    });

    testWidgets("a page's own PopScope still answers a way back", (
      tester,
    ) async {
      final answers = <bool>[];
      Widget page({required bool canPop}) => PopScope(
        canPop: canPop,
        onPopInvokedWithResult: (didPop, _) => answers.add(didPop),
        child: StubPage('scoped $canPop'),
      );
      await shell.pump(tester);
      unawaited(shell.open(calendarPlace, page: page(canPop: false)));
      await tester.pump();

      expect(
        await AppNavigator.maybePop(tester.element(find.byType(StubPage))),
        isTrue,
      );
      expect(answers, [false]);

      unawaited(shell.open(allNotesPlace, page: page(canPop: true)));
      await tester.pump();

      expect(
        await AppNavigator.maybePop(tester.element(find.byType(StubPage))),
        isFalse,
      );
      expect(answers, [false], reason: 'nothing was asked of it');
    });

    testWidgets("a pop closes the page's open drawer and leaves the page", (
      tester,
    ) async {
      await shell.pump(tester);
      unawaited(
        shell.open(
          allNotesPlace,
          page: const Scaffold(
            drawer: Drawer(child: Text('drawer')),
            body: Text('under the drawer'),
          ),
        ),
      );
      await tester.pump();
      final page = tester.element(find.text('under the drawer'));
      final scaffold = Scaffold.of(page);

      for (final close in <Future<void> Function()>[
        () async => AppNavigator.pop(page),
        () => AppNavigator.maybePop(page),
      ]) {
        scaffold.openDrawer();
        await tester.pumpAndSettle();
        expect(scaffold.isDrawerOpen, isTrue);

        await close();
        await tester.pumpAndSettle();
        expect(scaffold.isDrawerOpen, isFalse);
      }
      expect(shell.controller.section, allNotesPlace);
    });

    testWidgets("a pop asked with a page's context closes the dialog over it", (
      tester,
    ) async {
      await shell.pump(tester);
      final context = tester.element(find.text('page root'));
      unawaited(
        showDialog<void>(
          context: context,
          builder: (_) => const AlertDialog(content: Text('dialog')),
        ),
      );
      await tester.pumpAndSettle();
      expect(AppNavigator.canPop(context), isTrue);

      AppNavigator.pop(context);
      await tester.pumpAndSettle();

      expect(find.text('dialog'), findsNothing);
      expect(find.text('page root'), findsOneWidget);
    });
  });

  group('recording', () {
    testWidgets('a section is recorded beneath the routes over it', (
      tester,
    ) async {
      final note = NavDestination.note(noteId: 'n1', folderId: 'f1');
      await shell.pump(tester);
      expect(shell.history.stack, isEmpty);

      unawaited(shell.open(allNotesPlace));
      expect(shell.history.stack, [allNotesPlace]);

      unawaited(shell.open(note));
      expect(shell.history.stack, [allNotesPlace, note]);
      await tester.pumpAndSettle();

      shell.navigator.pop();
      expect(shell.history.stack, [allNotesPlace]);
      shell.controller.showRoot();
      expect(shell.history.stack, isEmpty);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('the shell is there only while it is mounted, on the Mac', (
    tester,
  ) async {
    expect(AppNavigator.shell, isNull);
    await shell.pump(tester);
    expect(AppNavigator.shell, same(shell.controller));

    await tester.pumpWidget(const SizedBox.shrink());
    expect(AppNavigator.shell, isNull);
  });

  testWidgets('off the Mac layout a shell left set is not asked', (
    tester,
  ) async {
    AppNavigator.shell = shell.controller;
    addTearDown(() {
      AppNavigator.shell = null;
      shell.controller.dispose();
      shell.history.dispose();
    });
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: AppNavigator.navigatorKey,
        home: const StubPage('phone'),
      ),
    );

    expect(AppNavigator.shell, isNull);
    unawaited(shell.open(calendarPlace));
    await tester.pumpAndSettle();
    final context = tester.element(find.text('page calendar'));
    expect(AppNavigator.canPop(context), isTrue);

    AppNavigator.pop(context);
    await tester.pumpAndSettle();
    expect(find.text('page phone'), findsOneWidget);
  });
}

class _StatusReader implements SyncStatusReader {
  _StatusReader(this.status);

  final SyncStatus status;

  @override
  Future<SyncStatus> read({AppUser? user}) async => status;
}

/// Writes when it comes and goes, by the name its state was made with.
class _Logged extends StatefulWidget {
  const _Logged(this.name, this.log);

  final String name;
  final List<String> log;

  @override
  State<_Logged> createState() => _LoggedState();
}

class _LoggedState extends State<_Logged> {
  late final String _name = widget.name;

  @override
  void initState() {
    super.initState();
    widget.log.add('$_name in');
  }

  @override
  void dispose() {
    widget.log.add('$_name out');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
