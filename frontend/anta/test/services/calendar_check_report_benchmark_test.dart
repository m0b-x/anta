import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/utils/calendar_check_numbers.dart';

/// What the period sheet's read costs at its largest: a yearly check with a
/// text-number rule over a year of about 2,000 occurrences, each with a
/// text of its own — the first read, then one with the samplings warm.
///
/// **Tagged `benchmark` and excluded from the default run** (see
/// `dart_test.yaml`): the numbers move with the machine, so the printed
/// line is the result. Run it deliberately:
///
/// ```powershell
/// flutter test test/services/calendar_check_report_benchmark_test.dart --tags benchmark --run-skipped
/// ```
void main() {
  test('a yearly text-number check\'s evidence over a year', () {
    CheckNumberReader.resetForTesting();
    addTearDown(CheckNumberReader.resetForTesting);
    const occurrences = 2000;
    final year = DateTime.utc(2026);
    final today = DateTime.utc(2026, 12, 31);
    final events = [
      for (var i = 0; i < occurrences; i++)
        CalendarEvent(
          id: 'run-$i',
          title: 'Run',
          categoryId: 'gym',
          startDate: year.add(Duration(days: i % 365)),
          description: 'ran ${i % 40 + 1} km, run $i',
        ),
    ];
    final input = CalendarChecksBloc.inputOf(
      CalendarPageLoaded(
        allEvents: List.unmodifiable(events),
        focusedDay: today,
        selectedDay: today,
      ),
      today: today,
      weekStart: CalendarWeekStart.monday,
    );
    final check = CalendarCheck(
      id: 'distance',
      period: TargetPeriod.year,
      rules: const [
        CheckRule(
          measure: CheckMeasure.number,
          number: CheckNumber(mode: CheckNumberMode.pattern, key: r'(\d+)'),
          target: 1000,
        ),
      ],
      createdAt: DateTime.utc(2025, 12, 1),
    );
    final service = CalendarCheckReportService();

    final first = Stopwatch()..start();
    final cold = service.evidence(check, year, input);
    first.stop();
    final second = Stopwatch()..start();
    final warm = service.evidence(check, year, input);
    second.stop();

    debugPrint(
      'check evidence, yearly text-number over $occurrences occurrences: '
      'first ${first.elapsedMilliseconds} ms, samplings warm '
      '${second.elapsedMilliseconds} ms '
      '(${cold!.rules.single.rows.length} rows)',
    );
    expect(cold.rules.single.rows, hasLength(occurrences));
    expect(warm, cold);
  }, tags: ['benchmark']);
}
