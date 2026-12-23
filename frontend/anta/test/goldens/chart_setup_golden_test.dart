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

/// A chart's setup as bars by month (`docs/note-charts-specs/bars.md` §8,
/// §13): Type and Group by over the 7-day average, off and disabled in
/// place, in the plain cell and the hardest, scrolled to the options.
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

  for (final cell in goldenCells.take(2)) {
    testWidgets('chart setup, bars by month, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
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
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.bySemanticsIdentifier(SemanticsIds.chartSetupKind),
        );
        await tester.pumpAndSettle();
      });

      expect(errors, isEmpty);
      await expectGolden('chart_setup_bars_month', cell);
    });
  }
}
