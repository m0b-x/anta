@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/pages/charts_page.dart';

import '../widgets/support/chart_page_robot.dart';
import '../widgets/support/layout_errors.dart';
import 'support/golden_matrix.dart';

/// The Charts list with the specs' two charts (`docs/note-charts-specs/
/// pages.md` §2): Weight, one value read from two notes, over Measurements,
/// four values read from one.
void main() {
  late FakeChartService service;
  late ChartsBloc charts;

  setUp(() async {
    service = FakeChartService([
      weightChart(noteIds: const ['n1', 'n2']),
      weightChart(
        id: 'c2',
        name: 'Measurements',
        noteIds: const ['n3'],
        series: const [
          ChartSeries(name: 'Chest', key: 'chest'),
          ChartSeries(name: 'Waist', key: 'waist'),
          ChartSeries(name: 'Hips', key: 'hips'),
          ChartSeries(name: 'Thigh', key: 'thigh'),
        ],
      ),
    ]);
    charts = ChartsBloc(service: service, resolve: () => service)
      ..add(const ChartsOpened());
    await pumpEventQueue();
  });

  tearDown(() async {
    await charts.close();
    await service.dispose();
  });

  for (final cell in goldenCells) {
    testWidgets('charts page, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          goldenPushedApp(
            cell,
            page: ChartsPage.forTesting(
              bloc: charts,
              flow: FakeChartSetupFlow(),
              openChart: (_, _) async {},
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
      });

      expect(errors, isEmpty);
      await expectGolden('charts_page', cell);
    });
  }
}
