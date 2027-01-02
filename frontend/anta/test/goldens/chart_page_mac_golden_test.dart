@Tags(['golden'])
library;

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/pages/chart_page.dart';
import 'package:anta/pages/charts_page.dart';
import 'package:anta/widgets/charts/series_plot.dart';

import '../widgets/support/chart_page_robot.dart';
import '../widgets/support/layout_errors.dart';
import '../widgets/support/seated_list_harness.dart';
import '../widgets/support/series_plot_robot.dart';
import 'support/golden_matrix.dart';

/// The Mac's chart beside the Charts list: its card at rest, with the pointer
/// over a day, and with one held, where the goal stays beside it
/// (`docs/macos-counters-charts-spec.md` §3); and the narrowest detail there
/// is, 400, at a text zoom of 2.0, where the goal's words have a line of their
/// own.
void main() {
  final weight = weightChart();
  final measurements = measurementsChart();
  late FakeChartBloc weightBloc;
  late FakeChartBloc measurementsBloc;
  late FakeChartService service;
  late ChartsBloc charts;

  setUpAll(() async {
    for (final language in ['en', 'de', 'ro']) {
      await initializeDateFormatting(language);
    }
  });

  setUp(() async {
    weightBloc = FakeChartBloc(readyOf(weight, chartDataOf([weightYear()])));
    measurementsBloc = FakeChartBloc(readyOf(measurements, measurementsYear()));
    service = FakeChartService([weight, measurements]);
    charts = ChartsBloc(service: service, resolve: () => service)
      ..add(const ChartsOpened());
    await pumpEventQueue();
  });

  tearDown(() async {
    await weightBloc.close();
    await measurementsBloc.close();
    await charts.close();
    await service.dispose();
  });

  /// Mounts the shell for [cell] on Charts with a chart beside it, and has
  /// the pointer over a day or click it.
  Future<void> draw(
    WidgetTester tester,
    GoldenCell cell, {
    bool isSeveral = false,
    bool isRead = false,
    bool isHeld = false,
  }) async {
    setGoldenSurface(tester, cell);
    final seated = SeatedListHarness();
    final chart = isSeveral ? measurements : weight;
    final errors = await layoutErrorsDuring(() async {
      await tester.pumpWidget(
        seated.underBlocs(goldenShellApp(cell, seated.shell)),
      );
      await SeatedListHarness.settle(tester);
      unawaited(
        seated.shell.open(
          const NavDestination(NavDestinationKind.charts),
          page: ChartsPage.forTesting(
            bloc: charts,
            flow: FakeChartSetupFlow(),
            openChart: (context, chart) async {},
          ),
        ),
      );
      await SeatedListHarness.settle(tester);
      unawaited(
        seated.shell.open(
          NavDestination.chart(chartId: chart.id),
          page: ChartPage.forTesting(
            chart: chart,
            chartBloc: isSeveral ? measurementsBloc : weightBloc,
            chartsBloc: charts,
            flow: FakeChartSetupFlow(),
          ),
        ),
      );
      await SeatedListHarness.settle(tester);
      if (!isRead && !isHeld) return;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      final plot = tester.getRect(ChartPageRobot(tester).plotLayer);
      final day = Offset(plot.left + plot.width * 0.6, plot.center.dy);
      await mouse.moveTo(day);
      if (isHeld) {
        await mouse.down(day);
        await mouse.up();
      }
      await SeatedListHarness.settle(tester);
    });
    expect(errors, isEmpty);
  }

  testWidgets('a chart at rest', (tester) async {
    final cell = macGoldenCells[0];
    await draw(tester, cell);
    await expectGolden('chart_page_mac', cell);
  });

  testWidgets('a day under the pointer', (tester) async {
    final cell = macGoldenCells[1];
    await draw(tester, cell, isRead: true);
    await expectGolden('chart_page_mac_read', cell);
  });

  const lowAt13 = GoldenCell(
    dark: false,
    locale: Locale('ro'),
    textScale: 1.3,
    size: Size(ShellMetrics.windowMinWidth, ShellMetrics.windowMinHeight),
    platform: TargetPlatform.macOS,
  );
  for (final cell in [...macGoldenCells.skip(1), lowAt13]) {
    testWidgets('a day that is held, ${cell.label}', (tester) async {
      await draw(tester, cell, isHeld: true);
      // The dates end where the key's gap under them begins, and stand above
      // the fold of the least window.
      final key = find.descendant(
        of: find.byType(SeriesPlot),
        matching: find.textContaining(', 7 '),
      );
      expect(
        tester.getRect(key).top - ChartMetrics.referenceKeyGap,
        lessThanOrEqualTo(cell.size.height),
      );
      await expectGolden('chart_page_mac_held', cell);
    });
  }

  testWidgets('in a detail of 400', (tester) async {
    const cell = GoldenCell(
      dark: false,
      locale: Locale('en'),
      textScale: 1,
      size: Size(ShellMetrics.windowMinWidth, 800),
      platform: TargetPlatform.macOS,
    );
    await draw(tester, cell);
    await expectGolden('chart_page_mac', cell);
  });

  testWidgets('a day of several values that is held', (tester) async {
    final cell = macGoldenCells[0];
    await draw(tester, cell, isSeveral: true, isHeld: true);
    await expectGolden('chart_page_mac_series_held', cell);
  });

  testWidgets('a day that is held at 2.0 in a detail of 400', (tester) async {
    const cell = GoldenCell(
      dark: false,
      locale: Locale('de'),
      textScale: 2,
      size: Size(ShellMetrics.windowMinWidth, 800),
      platform: TargetPlatform.macOS,
    );
    await draw(tester, cell, isHeld: true);
    await expectGolden('chart_page_mac_held', cell);
  });
}
