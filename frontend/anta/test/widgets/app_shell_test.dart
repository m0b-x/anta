import 'dart:async';
import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/sync/sync_bloc.dart';
import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/app_user.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/sync_binding.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/quick_alarm_request.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/sync/sync_status.dart';
import 'package:anta/widgets/app_places.dart';
import 'package:anta/widgets/app_shell.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/settings_panel.dart';

import '../services/pairing_support.dart';
import '../support/fake_sync_engine.dart';
import '../support/mac_layout_variant.dart';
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

  Finder syncLine(String text) => find.descendant(
    of: row(SemanticsIds.sidebarSync),
    matching: find.text(text),
  );

  /// Signs the app in, its sync saying [status].
  void signIn(SyncStatus status) {
    final auth = FakeAuthService(user: userA);
    final engine = FakeSyncEngine();
    final reader = _StatusReader(status);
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
  }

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
        tester.getRect(row(SemanticsIds.shellList)),
        const Rect.fromLTWH(
          ShellMetrics.sidebarZoneWidth + ShellMetrics.columnHairline,
          0,
          ShellMetrics.listWidth,
          800,
        ),
      );
    });

    for (final brightness in Brightness.values) {
      testWidgets('is a card of a tone of its own on the shell, as the mock '
          'draws the two: ${brightness.name}', (tester) async {
        final theme = brightness == Brightness.light
            ? AppTheme.light()
            : AppTheme.dark();
        await tester.pumpWidget(shell.app(theme: theme));
        Material around(Finder of) => tester.widget<Material>(
          find.ancestor(of: of, matching: find.byType(Material)).first,
        );
        expect(
          around(row(SemanticsIds.sidebarList)).color,
          theme.colorScheme.surfaceContainer,
        );
        expect(
          around(find.byType(AppSidebar)).color,
          theme.colorScheme.surface,
        );
      }, variant: const MacLayoutVariant());
    }

    testWidgets("at the window's least height its rows scroll and the sync row "
        'stays', (tester) async {
      await shell.pump(
        tester,
        surface: const Size(
          ShellMetrics.foldWidth,
          ShellMetrics.windowMinHeight,
        ),
      );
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

    group('in the smallest window', () {
      const least = Size(
        ShellMetrics.windowMinWidth,
        ShellMetrics.windowMinHeight,
      );
      const low = Size(ShellMetrics.foldWidth, ShellMetrics.windowMinHeight);
      final line = find.descendant(
        of: find.byType(AppSidebar),
        matching: find.byType(Divider),
      );

      ScrollPosition scroll(WidgetTester tester) => tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(AppSidebar),
              matching: find.byType(Scrollable),
            ),
          )
          .position;

      bool isWhole(WidgetTester tester, String id) {
        final rect = tester.getRect(row(id));
        final list = tester.getRect(row(SemanticsIds.sidebarList));
        return rect.top >= list.top && rect.bottom <= list.bottom;
      }

      testWidgets('the selected row is whole each time the sidebar is shown '
          'over the content', (tester) async {
        await shell.pump(tester, surface: least);
        Future<void> show() async {
          await tester.tap(row(SemanticsIds.shellSidebarShow));
          await tester.pump();
          await tester.pump(ShellMetrics.sidebarSlide);
        }

        await show();
        expect(isWhole(tester, SemanticsIds.sidebarRoot), isTrue);

        scroll(tester).jumpTo(0);
        await tester.pump();
        expect(isWhole(tester, SemanticsIds.sidebarRoot), isFalse);
        await tester.tap(row(SemanticsIds.sidebarHide));
        await tester.pumpAndSettle();
        await show();
        expect(isWhole(tester, SemanticsIds.sidebarRoot), isTrue);
      });

      testWidgets('the selected row is whole when it changes, and one that is '
          'moves nothing', (tester) async {
        // Text large enough that the last row leaves no room for the first.
        await shell.pump(
          tester,
          surface: low,
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: 2,
            maxScaleFactor: 2,
            child: child!,
          ),
        );
        await tester.pump();
        expect(isWhole(tester, SemanticsIds.sidebarRoot), isTrue);
        expect(isWhole(tester, SemanticsIds.sidebarCalendar), isFalse);

        unawaited(shell.open(calendarPlace));
        await tester.pump();
        await tester.pump();
        expect(isWhole(tester, SemanticsIds.sidebarCalendar), isTrue);

        scroll(tester).jumpTo(5);
        await tester.pump();
        expect(isWhole(tester, SemanticsIds.sidebarAllNotes), isTrue);
        unawaited(shell.open(allNotesPlace));
        await tester.pump();
        await tester.pump();
        expect(scroll(tester).pixels, 5);
      });

      testWidgets('a line without height is over the sync row while rows lie '
          'under it', (tester) async {
        await shell.pump(tester, surface: low);
        scroll(tester).jumpTo(0);
        await tester.pumpAndSettle();
        final list = tester.getRect(row(SemanticsIds.sidebarList));
        final sync = tester.getRect(row(SemanticsIds.sidebarSync));
        expect(tester.getSize(line).height, 1);
        expect(tester.getRect(line).bottom, sync.top);
        expect(
          tester.widget<Divider>(line).color,
          Theme.of(tester.element(line)).colorScheme.rowDivider,
        );

        scroll(tester).jumpTo(scroll(tester).maxScrollExtent);
        await tester.pumpAndSettle();
        expect(line, findsNothing);
        expect(tester.getRect(row(SemanticsIds.sidebarList)), list);
        expect(tester.getRect(row(SemanticsIds.sidebarSync)), sync);
      });

      testWidgets('there is no line where every row has room', (tester) async {
        await shell.pump(tester);
        await tester.pumpAndSettle();
        expect(line, findsNothing);
      });
    });

    testWidgets("the selected row's label is heavier and stands where it "
        'stood', (tester) async {
      await shell.pump(tester);
      final label = find.descendant(
        of: row(SemanticsIds.sidebarRoot),
        matching: find.text(l10n.rootFolder),
      );
      FontWeight? weight() => tester.widget<Text>(label).style?.fontWeight;
      final at = tester.getRect(label);
      expect(weight(), FontWeight.w600);

      unawaited(shell.open(calendarPlace));
      await tester.pumpAndSettle();
      expect(weight(), isNot(FontWeight.w600));
      expect(tester.getRect(label), at);
    });

    testWidgets('a tooltip that has not waited long enough to show goes with '
        'the sidebar', (tester) async {
      await shell.pump(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(600, 400));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(row(SemanticsIds.sidebarHide)));
      await tester.pump(ShellMetrics.tooltipWait ~/ 2);
      expect(find.text(l10n.menuHideSidebar), findsNothing);

      shell.controller.isSidebarHidden.value = true;
      await tester.pump();
      await tester.pump(ShellMetrics.tooltipWait);
      await tester.pumpAndSettle();
      expect(find.text(l10n.menuHideSidebar), findsNothing);
      expect(Tooltip.dismissAllToolTips(), isFalse);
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
            [
              for (final column in ShellColumn.values)
                ...shell.controller.stackOf(column),
            ],
            hasLength(1),
            reason: place.name,
          );
        }
        expect(shell.controller.revision, AppPlace.values.length * 2);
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
        (shell.routes.pushed.last as SettingsPanelRoute).pages.section,
        const NavDestination(NavDestinationKind.syncSettings),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets("the sync row says the drawer's status line once it is read", (
      tester,
    ) async {
      signIn(
        SyncStatus(
          binding: _binding,
          lastPullAt: DateTime.utc(2026, 12, 25),
          pendingCount: 3,
        ),
      );
      await shell.pump(tester);
      await tester.pumpAndSettle();

      expect(syncLine(l10n.syncPendingCount(3)), findsOneWidget);
    });

    testWidgets("the sync row's words are said again when the app comes back "
        'and when the day turns', (tester) async {
      final status = _PausedStatus();
      final waiting = find.textContaining(
        l10n.drawerSyncPausedQuotaUntil('').trim(),
      );
      signIn(status);
      await shell.pump(tester);
      await tester.pumpAndSettle();
      expect(syncLine(l10n.drawerSyncPausedQuota), findsNothing);
      expect(waiting, findsOneWidget);

      status.reset = null;
      await tester.pump();
      expect(waiting, findsOneWidget, reason: 'nothing has said it again');
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(syncLine(l10n.drawerSyncPausedQuota), findsOneWidget);

      status.reset = DateTime(2026, 12, 25, 9);
      for (var day = 0; day < 2; day++) {
        // Past midnight whatever the hour, the night the clocks go back too.
        await tester.pump(const Duration(hours: 25));
        expect(
          syncLine(l10n.drawerSyncPausedQuota),
          day.isEven ? findsNothing : findsOneWidget,
          reason: 'day $day',
        );
        status.reset = null;
      }
    });

    testWidgets('each row is one node, a button that says whether it is '
        'selected', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(calendarPlace));
      await tester.pump();

      for (final (id, label) in [
        for (final place in AppPlace.values)
          (place.sidebarId, place.title(l10n)),
        (SemanticsIds.sidebarRoot, l10n.rootFolder),
        (SemanticsIds.sidebarSync, l10n.sharingSettings),
      ]) {
        final node = tester.getSemantics(row(id));
        final data = node.getSemanticsData();
        expect(
          node.mergeAllDescendantsIntoThisNode && !node.isMergedIntoParent,
          isTrue,
          reason: id,
        );
        expect(data.identifier, id);
        expect(data.label, label, reason: id);
        expect(data.flagsCollection.isButton, isTrue, reason: id);
        expect(data.hasAction(SemanticsAction.tap), isTrue, reason: id);
        expect(
          data.flagsCollection.isSelected,
          id == SemanticsIds.sidebarCalendar
              ? Tristate.isTrue
              : Tristate.isFalse,
          reason: id,
        );
      }
    });

    testWidgets('the sync row has a tooltip before there is a status, which a '
        'screen reader is spared', (tester) async {
      await shell.pump(tester);
      final sync = row(SemanticsIds.sidebarSync);
      expect(
        tester
            .widget<Tooltip>(
              find.descendant(of: sync, matching: find.byType(Tooltip)),
            )
            .message,
        l10n.sharingSettings,
      );
      final data = tester.getSemantics(sync).getSemanticsData();
      expect(data.label, l10n.sharingSettings);
      expect(data.tooltip, isEmpty);
    });

    testWidgets("the sync row's tooltip is on its one node", (tester) async {
      signIn(const SyncStatus(binding: _binding, pendingCount: 3));
      await shell.pump(tester);
      await tester.pumpAndSettle();

      // The nodes a screen reader meets: it never sees one merged into its
      // parent. The other tooltip is Hide Sidebar's.
      final said = <SemanticsNode>[];
      bool visit(SemanticsNode node) {
        if (node.isMergedIntoParent) return true;
        final data = node.getSemanticsData();
        if (data.tooltip.isNotEmpty &&
            data.identifier != SemanticsIds.sidebarHide) {
          said.add(node);
        }
        node.visitChildren(visit);
        return true;
      }

      tester
          .getSemantics(find.byType(AppSidebar))
          .owner!
          .rootSemanticsNode!
          .visitChildren(visit);

      final data = said.single.getSemanticsData();
      expect(data.identifier, SemanticsIds.sidebarSync);
      expect(
        data.tooltip,
        '${l10n.sharingSettings}\n${l10n.syncPendingCount(3)}',
      );
      expect(data.flagsCollection.isButton, isTrue);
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

      tester.view.physicalSize = const Size(1100, 600);
      await tester.pump();
      expect(seen.width, 1100 - ShellMetrics.sidebarZoneWidth - 1);
    });

    testWidgets('hands every other measure of the window through', (
      tester,
    ) async {
      late MediaQueryData window;
      late MediaQueryData seen;
      await shell.pump(
        tester,
        builder: (context, child) {
          window = MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.3),
            padding: const EdgeInsets.only(top: 7),
            viewPadding: const EdgeInsets.only(top: 9),
            viewInsets: const EdgeInsets.only(bottom: 120),
          );
          return MediaQuery(data: window, child: child!);
        },
      );
      unawaited(
        shell.open(
          calendarPlace,
          page: Builder(
            builder: (context) {
              seen = MediaQuery.of(context);
              return const SizedBox.expand();
            },
          ),
        ),
      );
      await tester.pump();

      expect(seen.size, isNot(window.size));
      expect(seen, window.copyWith(size: seen.size));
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

      unawaited(shell.open(overWindowPlace));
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

        unawaited(open(overWindowPlace));
        await tester.pumpAndSettle();
        expect(shell.controller.section, calendarPlace, reason: name);
        expect(shell.routes.pushed, hasLength(before + 1), reason: name);
        // The home is still beneath, `pushReplacement` included.
        shell.navigator.pop();
        await tester.pumpAndSettle();
        expect(find.byType(AppSidebar), findsOneWidget, reason: name);
      }
    });

    testWidgets('pushReplacement refuses a result nothing would hear', (
      tester,
    ) async {
      await shell.pump(tester);

      expect(
        () => AppNavigator.pushReplacement<void, bool>(
          tester.element(find.text('page root')),
          const StubPage('permissions'),
          result: true,
          destination: overWindowPlace,
        ),
        throwsAssertionError,
      );
    });

    testWidgets('with a route over the shell a sidebar page is pushed over it '
        '(D4)', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(overWindowPlace));
      await tester.pumpAndSettle();

      unawaited(shell.open(calendarPlace));
      await tester.pumpAndSettle();

      expect(shell.controller.section, isNull);
      expect(shell.routes.pushed.last.settings.arguments, calendarPlace);
      expect(shell.history.stack, [overWindowPlace, calendarPlace]);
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

    testWidgets("a sidebar click while the page's own drawer is open leaves "
        'the page and the drawer with it', (tester) async {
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
      Scaffold.of(tester.element(find.text('under the drawer'))).openDrawer();
      await tester.pumpAndSettle();
      expect(shell.controller.hasLocalHistory, isTrue);

      await tester.tap(row(SemanticsIds.sidebarRoot));
      await tester.pumpAndSettle();

      expect(find.text('drawer'), findsNothing);
      expect(find.text('page root'), findsOneWidget);
      expect(shell.controller.hasLocalHistory, isFalse);
      expect(
        AppNavigator.canPop(tester.element(find.text('page root'))),
        isFalse,
      );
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

  group('Go to Root', () {
    for (final (name, go) in [
      ('popToAncestor', AppNavigator.popToAncestor),
      ('popUntilFirst', AppNavigator.popUntilFirst),
    ]) {
      testWidgets('$name from a page over a section lands on Root', (
        tester,
      ) async {
        await shell.pump(tester);
        unawaited(shell.open(allNotesPlace));
        unawaited(shell.open(overWindowPlace));
        await tester.pumpAndSettle();

        go(tester.element(find.text('page permissions')));
        await tester.pumpAndSettle();

        expect(shell.controller.section, isNull);
        expect(find.text('page root'), findsOneWidget);
        expect(find.byType(AppSidebar), findsOneWidget);
      });
    }

    testWidgets('popToAncestor from the section itself lands on Root', (
      tester,
    ) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace));
      await tester.pump();

      unawaited(
        AppNavigator.popToAncestor(tester.element(find.text('page allNotes'))),
      );
      await tester.pump();

      expect(find.text('page root'), findsOneWidget);
    });
  });

  // The helpers that look for a live page of a kind: a section is one, below
  // every page over the shell.
  group('a section is found as a live page', () {
    const overview = NavDestination(NavDestinationKind.calendarOverview);
    const report = NavDestination(NavDestinationKind.calendarReport);
    final day = DateTime.utc(2026, 12, 25);
    final weekEnd = DateTime.utc(2026, 12, 31);

    tearDown(() {
      AppNavigator.pendingCalendarOccurrence.value = null;
      AppNavigator.pendingOverviewLook.value = null;
      AppNavigator.pendingReportLook.value = null;
      QuickAlarmRequest.instance.clearForTesting();
    });

    /// Shows [place] served through [notifier] and, when [covered], a page
    /// over it in its column and one over the window. Answers what the section
    /// takes.
    Future<List<T>> show<T extends Object>(
      WidgetTester tester,
      NavDestination place, {
      required ValueNotifier<T?> notifier,
      required bool Function(Route<dynamic> route) serves,
      required bool covered,
    }) async {
      final taken = <T>[];
      await shell.pump(tester);
      unawaited(
        shell.open(
          place,
          page: _Serving<T>(notifier: notifier, serves: serves, taken: taken),
        ),
      );
      if (covered) {
        shell.cover(const StubPage('above'));
        unawaited(shell.open(overWindowPlace));
      }
      await tester.pumpAndSettle();
      shell.routes.pushed.clear();
      return taken;
    }

    void expectServedInPlace(NavDestination place) {
      expect(shell.routes.pushed, isEmpty, reason: 'nothing is stacked');
      expect(shell.controller.section, place);
      expect(shell.controller.isInFront, isTrue);
      final hasList = place.kind == NavDestinationKind.calendarChecks;
      expect(
        [
          for (final column in ShellColumn.values)
            shell.controller.stackOf(column).length,
        ],
        hasList ? [1, 0] : [0, 1],
        reason: 'nothing lies over it, nor beside it',
      );
    }

    for (final covered in [false, true]) {
      final where = covered ? 'with pages over it' : 'shown';

      testWidgets('toCalendarOccurrence, the calendar $where', (tester) async {
        final taken = await show(
          tester,
          calendarPlace,
          notifier: AppNavigator.pendingCalendarOccurrence,
          serves: AppNavigator.servesCalendarOccurrence,
          covered: covered,
        );

        unawaited(AppNavigator.toCalendarOccurrence(day: day, eventId: 'e1'));
        await tester.pumpAndSettle();

        expect(taken, [(day: day, eventId: 'e1')]);
        expectServedInPlace(calendarPlace);
      });

      testWidgets('toCalendarOccurrenceFromList, the calendar $where and the '
          "list's sheet open", (tester) async {
        final taken = await show(
          tester,
          calendarPlace,
          notifier: AppNavigator.pendingCalendarOccurrence,
          serves: AppNavigator.servesCalendarOccurrence,
          covered: covered,
        );
        unawaited(
          showDialog<void>(
            context: shell.navigator.context,
            builder: (_) => const AlertDialog(content: Text('list')),
          ),
        );
        await tester.pumpAndSettle();

        unawaited(
          AppNavigator.toCalendarOccurrenceFromList(day: day, eventId: 'e1'),
        );
        await tester.pumpAndSettle();

        expect(taken, [(day: day, eventId: 'e1')]);
        expect(find.text('list'), findsNothing);
        expectServedInPlace(calendarPlace);
      });

      testWidgets('toCalendarOverviewLook, the overview $where', (
        tester,
      ) async {
        final taken = await show(
          tester,
          overview,
          notifier: AppNavigator.pendingOverviewLook,
          serves: AppNavigator.servesOverviewLook,
          covered: covered,
        );

        unawaited(
          AppNavigator.toCalendarOverviewLook(
            start: day,
            end: weekEnd,
            categoryIds: const {'gym'},
          ),
        );
        await tester.pumpAndSettle();

        expect(taken.single.start, day);
        expectServedInPlace(overview);
      });

      testWidgets('toCalendarReportLook, the report $where', (tester) async {
        final taken = await show(
          tester,
          report,
          notifier: AppNavigator.pendingReportLook,
          serves: AppNavigator.servesReportLook,
          covered: covered,
        );

        unawaited(
          AppNavigator.toCalendarReportLook(
            start: day,
            end: weekEnd,
            categoryIds: const {'gym'},
          ),
        );
        await tester.pumpAndSettle();

        expect(taken.single.categoryIds, {'gym'});
        expectServedInPlace(report);
      });
    }

    testWidgets('toCalendarReport with a look, the report shown', (
      tester,
    ) async {
      final taken = await show(
        tester,
        report,
        notifier: AppNavigator.pendingReportLook,
        serves: AppNavigator.servesReportLook,
        covered: false,
      );
      final look = (
        period: AppNavigator.reportPeriodOf(start: day, end: weekEnd),
        categoryIds: const {'gym'},
      );

      unawaited(
        AppNavigator.toCalendarReport(
          tester.element(find.byType(AppSidebar)),
          look: look,
        ),
      );
      await tester.pumpAndSettle();

      expect(taken, [look]);
      expectServedInPlace(report);
    });

    testWidgets('toCalendarOccurrence with the overview shown selects the '
        'calendar', (tester) async {
      await shell.pump(tester);
      unawaited(shell.open(overview));
      await tester.pump();
      shell.routes.pushed.clear();

      // No frame after it: the page placed is the app's own.
      unawaited(AppNavigator.toCalendarOccurrence(day: day, eventId: 'e1'));

      expectServedInPlace(calendarPlace);
      expect(AppNavigator.pendingCalendarOccurrence.value, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    // An event clicked in another section has the calendar over that one (V1
    // and V22 of `docs/macos-overview.md`).
    group('and so is the calendar over another section', () {
      const checksPlace = NavDestination(NavDestinationKind.calendarChecks);

      /// [section] with such a calendar over it, and what that one takes.
      Future<List<Object>> showOver(
        WidgetTester tester,
        NavDestination section,
      ) async {
        final taken = <({DateTime day, String? eventId})>[];
        await shell.pump(tester);
        unawaited(shell.open(section));
        await tester.pump();
        unawaited(
          AppNavigator.rootPush<void>(
            _Serving(
              notifier: AppNavigator.pendingCalendarOccurrence,
              serves: AppNavigator.servesCalendarOccurrence,
              taken: taken,
            ),
            kind: UnstampedPage.occurrence,
            from: ShellColumn.detail,
          ),
        );
        await tester.pumpAndSettle();
        shell.routes.pushed.clear();
        return taken;
      }

      void expectOneCalendar(NavDestination section) {
        expect(shell.controller.section, section);
        expect(shell.controller.isCoveringShown, isTrue);
        expect(
          shell.controller
              .stackOf(ShellColumn.detail)
              .where((page) => page.kind == UnstampedPage.occurrence),
          hasLength(1),
        );
        expect(shell.controller.isInFront, isTrue);
        expect(shell.history.stack, [section]);
      }

      for (final section in [overview, report, checksPlace]) {
        for (final (name, from, over) in [
          ('from the page itself', ShellColumn.detail, false),
          ("by the platform's tap", null, false),
          ('from a page over it', ShellColumn.detail, true),
          ("by the platform's tap, a page over it", null, true),
        ]) {
          testWidgets('of ${section.kind.name}: a second ask $name is served '
              'by it', (tester) async {
            final taken = await showOver(tester, section);
            if (over) {
              shell.cover(const StubPage('above'), from: ShellColumn.detail);
              if (from == null) unawaited(shell.open(overWindowPlace));
              await tester.pumpAndSettle();
              shell.routes.pushed.clear();
            }
            unawaited(
              AppNavigator.toCalendarOccurrence(
                day: day,
                eventId: 'e1',
                from: from,
              ),
            );
            await tester.pumpAndSettle();
            expect(taken, [(day: day, eventId: 'e1')]);
            expect(shell.routes.pushed, isEmpty);
            expectOneCalendar(section);
          });
        }
      }

      testWidgets("is the one that the event list's sheet over it asks", (
        tester,
      ) async {
        final taken = await showOver(tester, report);
        unawaited(
          showDialog<void>(
            context: shell.navigator.context,
            builder: (_) => const AlertDialog(content: Text('list')),
          ),
        );
        await tester.pumpAndSettle();
        unawaited(
          AppNavigator.toCalendarOccurrenceFromList(day: day, eventId: 'e1'),
        );
        await tester.pumpAndSettle();
        expect(taken, [(day: day, eventId: 'e1')]);
        expect(find.text('list'), findsNothing);
        expectOneCalendar(report);
      });

      testWidgets('lets a guide over it go for what it is asked', (
        tester,
      ) async {
        final taken = await showOver(tester, checksPlace);
        unawaited(AppNavigator.toGuideHub(shell.navigator.context));
        await tester.pumpAndSettle();
        expect(AppNavigator.isGuideHubOnTop, isTrue);
        unawaited(AppNavigator.toCalendarOccurrence(day: day, eventId: 'e1'));
        await tester.pumpAndSettle();
        expect(AppNavigator.isGuideHubOnTop, isFalse);
        expect(taken, [(day: day, eventId: 'e1')]);
        expectOneCalendar(checksPlace);
      });

      testWidgets('takes nothing until a page over it that is asked may go, '
          'and nothing at all where that stays', (tester) async {
        final taken = await showOver(tester, checksPlace);
        final entry = shell.cover(
          const StubPage('held'),
          from: ShellColumn.detail,
        );
        await tester.pumpAndSettle();
        for (final mayGo in [false, true]) {
          final asked = Completer<bool>();
          var isClean = false;
          final release = ColumnSeat(
            shell.controller,
            ShellColumn.detail,
            entry,
          ).guard(isClean: () => isClean, ask: (_) => asked.future);
          unawaited(AppNavigator.toCalendarOccurrence(day: day, eventId: 'e1'));
          await tester.pumpAndSettle();
          expect(taken, isEmpty);
          isClean = mayGo;
          asked.complete(mayGo);
          await tester.pumpAndSettle();
          expect(taken, hasLength(mayGo ? 1 : 0));
          expect(find.text('page held'), mayGo ? findsNothing : findsOneWidget);
          release();
        }
        expectOneCalendar(checksPlace);
      });

      testWidgets("goes for the section's own page, asked for by the "
          "platform's tap or its row", (tester) async {
        for (final go in <Future<void> Function()>[
          AppNavigator.toCalendarChecksFromPlatform,
          () => AppNavigator.toCalendarChecks(shell.navigator.context),
        ]) {
          if (shell.controller.section == null) {
            await showOver(tester, checksPlace);
          } else {
            unawaited(
              AppNavigator.rootPush<void>(
                const StubPage('again'),
                kind: UnstampedPage.occurrence,
                from: ShellColumn.list,
              ),
            );
            await tester.pumpAndSettle();
          }
          expect(shell.controller.isListCovered, isTrue);
          unawaited(go());
          await tester.pumpAndSettle();
          expectServedInPlace(checksPlace);
          expect(find.text('page calendarChecks'), findsOneWidget);
          expect(shell.controller.stackOf(ShellColumn.detail), isEmpty);
        }
      });
    });

    testWidgets('the helpers with nothing to hand over go back to it', (
      tester,
    ) async {
      const alerts = NavDestination(NavDestinationKind.alerts);
      const checks = NavDestination(NavDestinationKind.calendarChecks);
      await shell.pump(tester);
      BuildContext over() => tester.element(find.text('page permissions'));
      Future<void> neverPush() async => fail('stacked a second one');

      for (final (place, go) in <(NavDestination, Future<void> Function())>[
        (alerts, AppNavigator.toAlertsFromPlatform),
        (calendarPlace, AppNavigator.toCalendarQuickAlarm),
        (
          alerts,
          () => AppNavigator.returnOrPush(over(), alerts.kind, neverPush),
        ),
        (checks, AppNavigator.toCalendarChecksFromPlatform),
        (
          calendarPlace,
          () => AppNavigator.switchCalendarView(
            over(),
            calendarPlace.kind,
            neverPush,
          ),
        ),
        (
          overview,
          () =>
              AppNavigator.switchCalendarView(over(), overview.kind, neverPush),
        ),
      ]) {
        unawaited(shell.open(place));
        shell.cover(const StubPage('above'));
        unawaited(shell.open(overWindowPlace));
        await tester.pumpAndSettle();
        shell.routes.pushed.clear();

        unawaited(go());
        await tester.pumpAndSettle();

        expectServedInPlace(place);
        expect(find.text('page ${place.kind.name}'), findsOneWidget);
      }
    });

    const alerts = NavDestination(NavDestinationKind.alerts);
    const checks = NavDestination(NavDestinationKind.calendarChecks);
    for (final (name, place, go, pushes) in [
      ('toAlertsFromPlatform', alerts, AppNavigator.toAlertsFromPlatform, true),
      (
        'toCalendarQuickAlarm',
        calendarPlace,
        AppNavigator.toCalendarQuickAlarm,
        false,
      ),
      (
        'toCalendarChecksFromPlatform',
        checks,
        AppNavigator.toCalendarChecksFromPlatform,
        false,
      ),
      (
        'toCalendarOverviewLook',
        overview,
        () => AppNavigator.toCalendarOverviewLook(
          start: day,
          end: weekEnd,
          categoryIds: const {'gym'},
        ),
        true,
      ),
      (
        'toCalendarReportLook',
        report,
        () => AppNavigator.toCalendarReportLook(
          start: day,
          end: weekEnd,
          categoryIds: const {'gym'},
        ),
        true,
      ),
    ]) {
      testWidgets('$name leaves a page over the window that asks before it '
          'goes, and ${pushes ? 'opens its own over it' : 'opens none'}', (
        tester,
      ) async {
        await shell.pump(tester);
        // What the page beneath takes: nothing is for it.
        final looks = <OverviewLook>[];
        unawaited(
          shell.open(
            place,
            page: _Serving<OverviewLook>(
              notifier: AppNavigator.pendingOverviewLook,
              serves: AppNavigator.servesOverviewLook,
              taken: looks,
            ),
          ),
        );
        unawaited(
          shell.open(
            overWindowPlace,
            page: const PopScope(canPop: false, child: StubPage('asks')),
          ),
        );
        await tester.pumpAndSettle();
        shell.routes.pushed.clear();

        unawaited(go());
        // No frame after a push: that page is the app's own.
        if (!pushes) await tester.pumpAndSettle();

        expect(shell.routes.pushed, hasLength(pushes ? 1 : 0));
        expect(find.text('page asks'), findsOneWidget);
        expect(shell.controller.section, place);
        expect(looks, isEmpty);
        expect(
          AppNavigator.pendingOverviewLook.value,
          place == overview ? isNotNull : isNull,
        );
        expect(AppNavigator.pendingReportLook.value, isNull);
        expect(QuickAlarmRequest.instance.hasPending, place == calendarPlace);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    for (final (what, page, hasSheet) in [
      ('a page that may go', const StubPage('above'), false),
      (
        'a page that asks before it goes',
        const PopScope(canPop: false, child: StubPage('above')),
        false,
      ),
      ('a page with a sheet open', const StubPage('above'), true),
    ]) {
      final stays = hasSheet || page is PopScope;
      testWidgets('toNoteFromPlatform ${stays ? 'leaves' : 'takes'} $what '
          '${stays ? 'over' : 'off'} the note, and opens no second one', (
        tester,
      ) async {
        await shell.pump(tester);
        unawaited(
          shell.open(NavDestination.note(noteId: 'n1', folderId: 'f1')),
        );
        unawaited(shell.open(overWindowPlace, page: page));
        await tester.pumpAndSettle();
        if (hasSheet) {
          unawaited(
            showDialog<void>(
              context: shell.navigator.context,
              builder: (_) => const AlertDialog(content: Text('typed')),
            ),
          );
          await tester.pumpAndSettle();
        }
        shell.routes.pushed.clear();

        unawaited(
          AppNavigator.toNoteFromPlatform(folderId: 'f1', noteId: 'n1'),
        );
        await tester.pumpAndSettle();

        expect(shell.routes.pushed, isEmpty);
        expect(find.text('page above'), stays ? findsOneWidget : findsNothing);
        expect(find.text('page note'), stays ? findsNothing : findsOneWidget);
        expect(find.text('typed'), hasSheet ? findsOneWidget : findsNothing);
      });
    }

    for (final asks in [false, true]) {
      testWidgets('toNoteFromPlatform opens another note '
          '${asks ? 'over a page that asks before it goes' : 'beside the '
                    'sidebar, and what lay over the window goes'}', (
        tester,
      ) async {
        await shell.pump(tester);
        unawaited(
          shell.open(NavDestination.note(noteId: 'n1', folderId: 'f1')),
        );
        unawaited(
          shell.open(
            overWindowPlace,
            page: PopScope(canPop: !asks, child: const StubPage('above')),
          ),
        );
        await tester.pumpAndSettle();
        shell.routes.pushed.clear();

        unawaited(
          AppNavigator.toNoteFromPlatform(folderId: 'f1', noteId: 'n2'),
        );

        // No frame after it: that page is the app's own.
        expect(shell.routes.pushed, hasLength(asks ? 1 : 0));
        expect(
          shell.controller.stackOf(ShellColumn.detail).last.destination?.noteId,
          asks ? 'n1' : 'n2',
        );
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });

  group('recording', () {
    testWidgets('a page nothing can rebuild cuts the stack over a section', (
      tester,
    ) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace));
      unawaited(
        AppNavigator.rootPush<void>(
          const StubPage('search'),
          kind: UnstampedPage.search,
        ),
      );
      unawaited(shell.open(overWindowPlace));

      expect(shell.history.stack, [allNotesPlace]);
      await tester.pumpAndSettle();
    });

    testWidgets('a section is recorded beneath the routes over it', (
      tester,
    ) async {
      await shell.pump(tester);
      expect(shell.history.stack, isEmpty);

      unawaited(shell.open(allNotesPlace));
      expect(shell.history.stack, [allNotesPlace]);

      unawaited(shell.open(overWindowPlace));
      expect(shell.history.stack, [allNotesPlace, overWindowPlace]);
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

  testWidgets('a shell mounted anew in the same route keeps its place', (
    tester,
  ) async {
    await shell.pump(tester);
    unawaited(shell.open(allNotesPlace));
    await tester.pump();

    await shell.remount(
      tester,
      AppShell(key: const ValueKey('anew'), controller: shell.controller),
    );

    expect(AppNavigator.shell, same(shell.controller));
    expect(shell.controller.isInFront, isTrue);
    expect(find.text('page allNotes'), findsOneWidget);
    unawaited(shell.open(recentPlace));
    expect(shell.controller.section, recentPlace);
    await tester.pump();
  });

  testWidgets('a shell handed another controller lets go of the first', (
    tester,
  ) async {
    await shell.pump(tester);
    final other = ShellController(root: const StubPage('other'));
    addTearDown(other.dispose);

    await shell.remount(tester, AppShell(controller: other));

    expect(find.text('page other'), findsOneWidget);
    expect(AppNavigator.shell, same(other));
    expect(other.isInFront, isTrue);
    expect(shell.controller.isAttached, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(AppNavigator.shell, isNull);
    expect(other.isAttached, isFalse);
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

const _binding = SyncBinding(
  spaceId: 'space-1',
  ownerUid: 'uid-a',
  accountUid: 'uid-a',
);

/// Paused for the quota until [reset], whatever the clock says; null is a
/// reset gone by.
// ignore: must_be_immutable
class _PausedStatus extends SyncStatus {
  _PausedStatus() : super(binding: _binding, pause: SyncPause.quotaExhausted);

  DateTime? reset = DateTime(2026, 12, 25, 9);

  @override
  DateTime? quotaResetAfter(DateTime now) => reset;
}

/// Takes from [notifier] as the calendar's pages do: while it is told, and
/// only where the navigator says its route serves.
class _Serving<T extends Object> extends StatefulWidget {
  const _Serving({
    required this.notifier,
    required this.serves,
    required this.taken,
  });

  final ValueNotifier<T?> notifier;
  final bool Function(Route<dynamic> route) serves;
  final List<T> taken;

  @override
  State<_Serving<T>> createState() => _ServingState<T>();
}

class _ServingState<T extends Object> extends State<_Serving<T>> {
  @override
  void initState() {
    super.initState();
    widget.notifier.addListener(_take);
  }

  @override
  void dispose() {
    widget.notifier.removeListener(_take);
    super.dispose();
  }

  void _take() {
    final asked = widget.notifier.value;
    if (asked == null || !widget.serves(ModalRoute.of(context)!)) return;
    widget.notifier.value = null;
    widget.taken.add(asked);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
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
