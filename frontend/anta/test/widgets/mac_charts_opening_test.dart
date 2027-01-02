import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/pages/chart_page.dart';
import 'package:anta/pages/charts_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/chart_view_memory.dart';
import 'package:anta/services/navigation_history_service.dart';
import 'package:anta/services/shell_controller.dart';

import 'support/chart_page_robot.dart';
import 'support/seated_list_harness.dart';
import 'support/series_plot_robot.dart';

/// The chart Charts puts beside its list by itself in the Mac's shell: which
/// one, and where it keeps away (K2 of `docs/macos-counters-charts.md`).
void main() {
  final weight = weightChart();
  final measurements = measurementsChart();
  final newer = SavedChart(
    id: 'c3',
    name: 'Steps',
    source: const NotesChartSource(noteIds: []),
    createdAt: DateTime.utc(2026),
    isReadable: false,
  );

  late FakeChartService service;
  late ChartsBloc charts;
  late List<FakeChartBloc> blocs;
  late SeatedListHarness seated;

  setUpAll(() => initializeDateFormatting('en'));
  setUp(ChartViewMemory.reset);
  tearDown(ChartViewMemory.reset);

  Future<void> flush(WidgetTester tester) async {
    await tester.runAsync(pumpEventQueue);
    await SeatedListHarness.settle(tester);
  }

  /// The shell on the folder Training, and a list that has not been read yet
  /// unless [isRead].
  Future<void> pump(
    WidgetTester tester, {
    List<SavedChart>? listed,
    bool isRead = true,
  }) async {
    service = FakeChartService(listed ?? [newer, weight, measurements]);
    charts = ChartsBloc(service: service, resolve: () => service);
    blocs = [];
    addTearDown(
      () => tester.runAsync(() async {
        for (final bloc in blocs) {
          await bloc.close();
        }
        await charts.close();
        await service.dispose();
      }),
    );
    if (isRead) {
      charts.add(const ChartsOpened());
      await tester.runAsync(pumpEventQueue);
    }
    seated = SeatedListHarness();
    await seated.pump(tester);
  }

  ChartPage pageOf(SavedChart chart) {
    final bloc = FakeChartBloc(readyOf(chart, chartDataOf([weightYear()])));
    blocs.add(bloc);
    return ChartPage.forTesting(
      chart: chart,
      chartBloc: bloc,
      chartsBloc: charts,
      flow: FakeChartSetupFlow(),
    );
  }

  Future<void> openFrom(BuildContext context, SavedChart chart) =>
      AppNavigator.push<void>(
        context,
        pageOf(chart),
        destination: NavDestination.chart(chartId: chart.id),
      );

  /// Charts as the sidebar opens it.
  Future<void> openCharts(WidgetTester tester) async {
    unawaited(
      seated.shell.open(
        const NavDestination(NavDestinationKind.charts),
        page: ChartsPage.forTesting(
          bloc: charts,
          flow: FakeChartSetupFlow(),
          openChart: openFrom,
          opensWithChart: true,
        ),
      ),
    );
    await flush(tester);
  }

  List<String?> beside() => [
    for (final entry in seated.controller.stackOf(ShellColumn.detail))
      entry.destination?.chartId,
  ];

  testWidgets(
    'is the first that can be read, and the keys stay with the list',
    (tester) async {
      await pump(tester);
      await openCharts(tester);
      expect(beside(), ['c1']);
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(focused.findAncestorWidgetOfExactType<ChartPage>(), isNull);
      expect(
        tester
            .getSemantics(
              find.bySemanticsIdentifier(SemanticsIds.chartRow('c1')),
            )
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
    },
  );

  testWidgets('leaves ⌘[ nothing to go back to', (tester) async {
    await pump(tester);
    await openCharts(tester);
    expect(seated.controller.canGoBack, isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.bracketLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await flush(tester);
    expect(beside(), ['c1']);
    expect(find.byType(ChartsPage), findsOneWidget);
  });

  testWidgets('is the one last shown, for as long as it is there', (
    tester,
  ) async {
    await pump(tester);
    await openCharts(tester);
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.chartRow('c2')));
    await flush(tester);
    expect(beside(), ['c2']);
    expect(ChartViewMemory.lastShown, 'c2');

    await seated.openFolder(tester, 'training');
    await openCharts(tester);
    expect(beside(), ['c2']);

    await seated.openFolder(tester, 'training');
    service.relist([newer, weight]);
    await flush(tester);
    await openCharts(tester);
    expect(beside(), ['c1']);
  });

  testWidgets('is the first again once the database was switched', (
    tester,
  ) async {
    await pump(tester);
    ChartViewMemory.showed('c2');
    DatabaseLifecycle.notifyDatabaseSwitching();
    expect(ChartViewMemory.lastShown, isNull);
    await openCharts(tester);
    expect(beside(), ['c1']);
  });

  testWidgets('takes no place of one that is deleted while it stands open', (
    tester,
  ) async {
    await pump(tester);
    await openCharts(tester);
    service.relist([newer, measurements]);
    await flush(tester);
    expect(beside(), isEmpty);
    expect(
      find.bySemanticsIdentifier(SemanticsIds.chartsNoneOpen),
      findsOneWidget,
    );
  });

  testWidgets('waits for the list, and leaves what was picked meanwhile', (
    tester,
  ) async {
    await pump(tester, isRead: false);
    await openCharts(tester);
    expect(beside(), isEmpty);
    unawaited(openFrom(tester.element(find.byType(ChartsPage)), measurements));
    await flush(tester);
    charts.add(const ChartsOpened());
    await flush(tester);
    expect(beside(), ['c2']);
  });

  testWidgets('comes as soon as the list is read', (tester) async {
    await pump(tester, isRead: false);
    await openCharts(tester);
    charts.add(const ChartsOpened());
    await flush(tester);
    expect(beside(), ['c1']);
  });

  testWidgets('does not come under a dialog', (tester) async {
    await pump(tester, isRead: false);
    await openCharts(tester);
    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(ChartsPage)),
        builder: (_) => const Text('a question'),
      ),
    );
    await flush(tester);
    charts.add(const ChartsOpened());
    await flush(tester);
    expect(beside(), isEmpty);
    expect(find.byType(ChartPage), findsNothing);
  });

  testWidgets('is none while a launch reads where the app was left', (
    tester,
  ) async {
    await pump(tester);
    GetIt.I.registerSingleton(NavigationHistoryService());
    await openCharts(tester);
    expect(beside(), isEmpty);
  });

  for (final isReplayed in [false, true]) {
    testWidgets('once the launch has ended '
        '${isReplayed ? 'is what it opened' : 'comes'}', (tester) async {
      await pump(tester);
      final history = NavigationHistoryService();
      GetIt.I.registerSingleton(history);
      await openCharts(tester);
      expect(beside(), isEmpty);
      if (isReplayed) {
        unawaited(
          openFrom(tester.element(find.byType(ChartsPage)), measurements),
        );
      }
      history.beginRecording();
      await flush(tester);
      expect(beside(), [isReplayed ? 'c2' : 'c1']);
    });
  }

  testWidgets('is none where no chart can be read', (tester) async {
    await pump(tester, listed: [newer]);
    await openCharts(tester);
    expect(beside(), isEmpty);
  });

  testWidgets('a chart on a route of its own, as a phone has it, is not '
      'remembered', (tester) async {
    await pump(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: pageOf(weight),
      ),
    );
    await flush(tester);
    expect(find.byType(ChartPage), findsOneWidget);
    expect(ChartViewMemory.lastShown, isNull);
  });
}
