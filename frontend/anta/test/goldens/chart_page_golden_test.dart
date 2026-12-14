@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/pages/chart_page.dart';

import '../widgets/support/chart_page_robot.dart';
import '../widgets/support/layout_errors.dart';
import '../widgets/support/series_plot_robot.dart';
import 'support/golden_matrix.dart';

/// A chart's page with a year of daily weigh-ins and a goal of 90 — the
/// specs' main render (`docs/note-charts-specs/pages.md` §3): the card, the
/// facts and the first months of Values, on the year's range; and the same
/// page with four measurements: the facts' table, or a line per series
/// where the table does not fit.
void main() {
  late FakeChartBloc chartBloc;
  late FakeChartBloc seriesBloc;
  late FakeChartService service;
  late ChartsBloc charts;
  final chart = weightChart();
  final measurements = measurementsChart();

  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('de');
    await initializeDateFormatting('ro');
  });

  setUp(() async {
    chartBloc = FakeChartBloc(readyOf(chart, chartDataOf([weightYear()])));
    seriesBloc = FakeChartBloc(readyOf(measurements, measurementsYear()));
    service = FakeChartService([chart, measurements]);
    charts = ChartsBloc(service: service, resolve: () => service)
      ..add(const ChartsOpened());
    await pumpEventQueue();
  });

  tearDown(() async {
    await chartBloc.close();
    await seriesBloc.close();
    await charts.close();
    await service.dispose();
  });

  for (final cell in goldenCells) {
    testWidgets('chart page, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          goldenPushedApp(
            cell,
            page: ChartPage.forTesting(
              chart: chart,
              chartBloc: chartBloc,
              chartsBloc: charts,
              flow: FakeChartSetupFlow(),
              openNote: (_, _) async => true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
      });

      expect(errors, isEmpty);
      await expectGolden('chart_page', cell);
    });

    // Four measurements, a goal on one: the facts' table where it fits and
    // Values rows that list only what was measured that day.
    testWidgets('chart page with several series, ${cell.label}', (
      tester,
    ) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          goldenPushedApp(
            cell,
            page: ChartPage.forTesting(
              chart: measurements,
              chartBloc: seriesBloc,
              chartsBloc: charts,
              flow: FakeChartSetupFlow(),
              openNote: (_, _) async => true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
      });

      expect(errors, isEmpty);
      await expectGolden('chart_page_series', cell);
    });
  }
}
