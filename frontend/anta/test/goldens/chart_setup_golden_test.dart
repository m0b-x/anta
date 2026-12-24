@Tags(['golden'])
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/chart_note_entry.dart';
import 'package:anta/models/chart_preview.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/widgets/chart_setup_sheet.dart';

import '../widgets/support/layout_errors.dart';
import 'support/golden_matrix.dart';

/// A chart's setup in the plain cell and the hardest: as bars by month
/// (`docs/note-charts-specs/bars.md` §8, §13), scrolled to the options;
/// with its reference lines (`docs/note-charts-roadmap.md` §17.3), one of
/// them without a name; and its Lines group (`docs/note-charts-specs/lines.md`
/// §9) with the trend on, off, and off for the month the chart groups by.
void main() {
  final chart = SavedChart(
    id: 'c1',
    name: 'Weight',
    kind: ChartKind.bar,
    bucket: ChartBucket.month,
    source: const NotesChartSource(noteIds: ['n1']),
    range: ChartRange.y1,
    average: true,
    series: const [ChartSeries(name: 'Weight', key: 'kg', goal: 90)],
    createdAt: DateTime.utc(2026, 1, 1),
  );

  Future<void> openSetup(
    WidgetTester tester,
    GoldenCell cell,
    SavedChart chart,
  ) async {
    await tester.pumpWidget(
      goldenApp(
        cell,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => ChartSetupSheet.show(
                context,
                initial: chart,
                resolveNotes: (ids) async => [
                  for (final id in ids)
                    ChartNoteEntry(id: id, title: 'Weight log'),
                ],
                pickNote: (_) async => null,
                readPreview: (_, _) async => const ChartPreviewFound(),
                countDates: (_) async => const {},
                calendarAppearance: () async => const CalendarAppearance(),
                // The Dates row and the hint under it write this day.
                today: DateTime(2026, 12, 13),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  for (final cell in goldenCells.take(2)) {
    testWidgets('chart setup, bars by month, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await openSetup(tester, cell, chart);
        await tester.ensureVisible(
          find.bySemanticsIdentifier(SemanticsIds.chartSetupKind),
        );
        await tester.pumpAndSettle();
      });

      expect(errors, isEmpty);
      await expectGolden('chart_setup_bars_month', cell);
    });

    testWidgets('chart setup, reference lines, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await openSetup(
          tester,
          cell,
          chart.copyWith(
            lines: const [
              ChartReferenceLine(name: 'Start', at: 95),
              ChartReferenceLine(at: 82.5),
            ],
          ),
        );
        // Only as far as it must: the values above stay in the picture.
        await Scrollable.ensureVisible(
          tester.element(
            find.bySemanticsIdentifier(SemanticsIds.chartSetupAddLine),
          ),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
        await tester.pumpAndSettle();
      });

      expect(errors, isEmpty);
      await expectGolden('chart_setup_lines', cell);
    });

    for (final (state, bucket, average) in const [
      ('on', ChartBucket.day, true),
      ('off', ChartBucket.day, false),
      ('month', ChartBucket.month, true),
    ]) {
      testWidgets('chart setup, the Lines group, trend $state, '
          '${cell.label}', (tester) async {
        setGoldenSurface(tester, cell);
        final errors = await layoutErrorsDuring(() async {
          await openSetup(
            tester,
            cell,
            chart.copyWith(
              kind: ChartKind.line,
              bucket: bucket,
              average: average,
              averageDays: 14,
              stats: const {ChartStat.median},
            ),
          );
          // The trend's row near the top: in the hardest cell the group is
          // taller than the sheet.
          await Scrollable.ensureVisible(
            tester.element(
              find.bySemanticsIdentifier(SemanticsIds.chartSetupAverage),
            ),
          );
          await tester.pumpAndSettle();
        });

        expect(errors, isEmpty);
        await expectGolden('chart_setup_trend_$state', cell);
      });
    }
  }
}
