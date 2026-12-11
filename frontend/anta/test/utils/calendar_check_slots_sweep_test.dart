import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/utils/calendar_check_periods.dart';

/// A custom strip's slots are the most periods any timeframe of its scale
/// lists, exactly (`docs/calendar-checks-roadmap.md` §11.3.4, FA): swept
/// over anchors across one period's length, timeframes across the years and
/// the three week starts the app ships, and today on a timeframe's first,
/// middle and last day and outside it — the running period is listed where
/// today is (AS), which is what can add one.
void main() {
  DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

  CalendarCheckPeriods layout(
    TargetPeriod unit,
    int every,
    DateTime anchor,
    int weekStart,
  ) => CalendarCheckPeriods.of(
    CalendarCheck(
      id: 'c',
      period: unit,
      every: every,
      rules: const [CheckRule()],
      start: CheckStart.date,
      startDay: anchor,
      createdAt: DateTime(2026, 1, 10, 12),
    ),
    weekStart: weekStart,
  );

  /// Every timeframe of [scale] from the first of [firstYear] through the
  /// last of [lastYear].
  List<CheckTimeframe> frames(
    CheckScale scale,
    int weekStart,
    int firstYear,
    int lastYear,
  ) {
    final last = d(lastYear, 12, 31);
    final all = <CheckTimeframe>[];
    for (
      var frame = CheckTimeframe.holding(
        scale,
        d(firstYear, 1, 1),
        weekStart: weekStart,
      );
      !frame.start.isAfter(last);
      frame = frame.stepped(1)
    ) {
      all.add(frame);
    }
    return all;
  }

  /// Anchors one per unit across one period's length — every day of N
  /// days, the first day of each of N weeks or months — and, for a length
  /// whose every day is not tried, a sample spread across it; the sweep adds
  /// for each timeframe the three that put a period's end and a period's
  /// middle on its first day and a period's start on its last.
  Iterable<DateTime> anchorsFor(TargetPeriod unit, int every, int sampleOver) {
    final base = d(2023, 1, 2);
    final step = switch (unit) {
      TargetPeriod.day => every > sampleOver ? (every / sampleOver).ceil() : 1,
      _ => 1,
    };
    return [
      for (var i = 0; i < every; i += step)
        switch (unit) {
          TargetPeriod.day => d(base.year, base.month, base.day + i),
          TargetPeriod.week => d(base.year, base.month, base.day + 7 * i),
          _ => d(base.year, base.month + i, 1),
        },
    ];
  }

  /// The most periods of N [unit]s any timeframe of [scale] lists.
  int largest(
    TargetPeriod unit,
    int every,
    CheckScale scale, {
    required int firstYear,
    required int lastYear,
    int sampleOver = 1 << 30,
  }) {
    var most = 0;
    for (final weekStart in [
      DateTime.monday,
      DateTime.saturday,
      DateTime.sunday,
    ]) {
      final timeframes = frames(scale, weekStart, firstYear, lastYear);
      final sampled = anchorsFor(unit, every, sampleOver).toList();
      for (final frame in timeframes) {
        final anchors = [
          ...sampled,
          if (unit == TargetPeriod.day && every > sampleOver) ...[
            d(frame.start.year, frame.start.month, frame.start.day + 1),
            d(
              frame.start.year,
              frame.start.month,
              frame.start.day - (every - 1) ~/ 2,
            ),
            frame.end,
          ],
        ];
        final middle = d(
          frame.start.year,
          frame.start.month,
          frame.start.day +
              CalendarCheckPeriods.dayCount(frame.start, frame.end) ~/ 2,
        );
        final outside = d(frame.end.year + 2, 6, 15);
        for (final anchor in anchors) {
          final periods = layout(unit, every, anchor, weekStart);
          for (final today in [frame.start, middle, frame.end, outside]) {
            final listed = frame.periodsIn(periods, today: today).length;
            if (listed > most) most = listed;
          }
        }
      }
    }
    return most;
  }

  void expectExact(
    TargetPeriod unit,
    Iterable<int> everies,
    CheckScale scale, {
    int firstYear = 2024,
    int lastYear = 2030,
    int sampleOver = 1 << 30,
  }) {
    final wrong = [
      for (final every in everies)
        if ((
              CheckTimeframe.slotsOf(
                CheckShape(unit: unit, every: every),
                scale,
              ),
              largest(
                unit,
                every,
                scale,
                firstYear: firstYear,
                lastYear: lastYear,
                sampleOver: sampleOver,
              ),
            )
            case (final slots, final most) when slots != most)
          '$every ${unit.name}s on the ${scale.name}: $slots slots, $most '
              'listed',
    ];
    expect(wrong, isEmpty);
  }

  test('days on the week', () {
    expectExact(TargetPeriod.day, [
      for (var n = 2; n <= 6; n++) n,
    ], CheckScale.week);
  });

  test('days and weeks on the month', () {
    expectExact(TargetPeriod.day, [
      for (var n = 2; n <= 27; n++) n,
    ], CheckScale.month);
    expectExact(TargetPeriod.week, [2, 3], CheckScale.month);
  });

  // Every day of a length up to 24 is an anchor; past it some 24 spread
  // across the length and, for each year, the three that put a period's end,
  // a period's middle and a period's start on the year's edges.
  test('days on the year', () {
    expectExact(
      TargetPeriod.day,
      [for (var n = 7; n <= 364; n++) n],
      CheckScale.year,
      sampleOver: 24,
    );
  });

  // Weeks over a whole 28-year cycle: a leap year on every weekday, so a
  // block of weeks meets a year in every way it can.
  test('weeks and months on the year', () {
    expectExact(
      TargetPeriod.week,
      [for (var n = 2; n <= 52; n++) n],
      CheckScale.year,
      lastYear: 2051,
    );
    expectExact(TargetPeriod.month, [
      for (var n = 2; n <= 11; n++) n,
    ], CheckScale.year);
  });
}
