import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/utils/note_chart_date_format.dart';
import 'package:anta/utils/note_chart_reader.dart';
import 'package:anta/widgets/charts/chart_words.dart';

/// A chart's numbers as every chart surface writes them (record §4.9): at
/// most two decimals, no trailing zeros, a true minus, the locale's
/// separators — and nothing a double cannot hold drawn as a number.
void main() {
  final en = ChartNumbers('en');
  final de = ChartNumbers('de');

  test('two decimals at most, and no trailing zero', () {
    expect(en.value(92.50), '92.5');
    expect(en.value(92), '92');
    expect(en.value(92.456), '92.46');
  });

  test('a half hundredth rounds away from zero', () {
    expect(en.value(0.005), '0.01');
  });

  test('a value that rounds to nothing reads 0, never −0', () {
    expect(en.value(-0.0), '0');
    expect(en.value(-0.001), '0');
    expect(en.signed(-0.0), '0');
  });

  test('a large value below the bound keeps its decimals', () {
    expect(en.value(1e14 + 0.25), '100,000,000,000,000.25');
    expect(en.value(999999999999999), '999,999,999,999,999');
  });

  test('a value past 2^63 is not clamped', () {
    expect(en.value(1e17), '100,000,000,000,000,000');
    expect(en.signed(-1e17), '−100,000,000,000,000,000');
  });

  test('a negative takes a true minus, a change always a sign', () {
    expect(en.value(-3.5), '−3.5');
    expect(en.signed(-3.5), '−3.5');
    expect(en.signed(1.2), '+1.2');
  });

  test('German groups and separates as German does', () {
    expect(de.value(1234567.5), '1.234.567,5');
    expect(de.value(-0.25), '−0,25');
  });

  test('what is not a number reads —, with no sign', () {
    for (final odd in [double.nan, double.infinity, double.negativeInfinity]) {
      expect(en.value(odd), '—');
      expect(en.signed(odd), '—');
    }
  });

  /// A format's example (`dates.md` §3, BY, L42): the day it is written on,
  /// the month's name in the app's language — and, what the owner's trust
  /// rests on, a date the chart then reads back as that very day.
  group('a date format\'s example', () {
    setUpAll(initializeDateFormatting);

    final december14 = DateTime(2026, 12, 14);
    final formats = [...NoteChartDateFormat.premade, 'dd-MM-yyyy'];

    NoteChartDateFormat formatOf(String format) =>
        NoteChartDateFormat.compile(format).format!;

    /// The days [text] gives one label value under [format].
    List<({int day, double value})> readBack(String text, String format) => [
      for (final reading in NoteChartReader.readOnce(
        noteId: 'n',
        text: text,
        series: const [ChartSeries(name: 'W', key: 'kg')],
        format: formatOf(format),
      ).single.readings.readings)
        (day: reading.day, value: reading.value),
    ];

    test('is today, or the month before\'s last day while today\'s day '
        'could be a month', () {
      expect(chartDatesExampleDay(december14), DateTime(2026, 12, 14));
      expect(
        chartDatesExampleDay(DateTime(2026, 12, 13)),
        DateTime(2026, 12, 13),
      );
      expect(
        chartDatesExampleDay(DateTime(2026, 12, 12)),
        DateTime(2026, 11, 30),
      );
      expect(
        chartDatesExampleDay(DateTime(2026, 12, 3)),
        DateTime(2026, 11, 30),
      );
      expect(
        chartDatesExampleDay(DateTime(2027, 1, 5)),
        DateTime(2026, 12, 31),
      );
      expect(chartDatesExampleDay(DateTime(2028, 3, 1)), DateTime(2028, 2, 29));
    });

    test('writes each premade format as the sheet shows it', () {
      expect(
        [
          for (final f in formats)
            chartDatesExample(formatOf(f), 'en', december14),
        ],
        [
          '14.12.2026',
          '14.12.26',
          '14/12/2026',
          '12/14/2026',
          '2026-12-14',
          '14 December 2026',
          'December 14, 2026',
          '14-12-2026',
        ],
      );
    });

    test('names the month in the app\'s language', () {
      expect(
        chartDatesExample(formatOf('d MMMM yyyy'), 'de', december14),
        '14 Dezember 2026',
      );
      expect(
        chartDatesExample(formatOf('d MMMM yyyy'), 'ro', december14),
        '14 decembrie 2026',
      );
      expect(
        chartDatesExample(formatOf('d MMM yyyy'), 'de', december14),
        '14 Dez 2026',
      );
    });

    test('a short name between two dots reads back in every language', () {
      for (final locale in ['en', 'de', 'ro']) {
        final example = chartDatesExample(
          formatOf('dd.MMM.yyyy'),
          locale,
          december14,
        );
        expect(readBack('$example 92.5 kg', 'dd.MMM.yyyy'), [
          (day: chartDayOfDate(DateTime.utc(2026, 12, 14)), value: 92.5),
        ], reason: '$locale wrote $example');
      }
    });

    for (final locale in ['en', 'de', 'ro']) {
      test('every example reads back as its day in $locale', () {
        final day = chartDayOfDate(DateTime.utc(2026, 12, 14));
        for (final format in formats) {
          final example = chartDatesExample(
            formatOf(format),
            locale,
            december14,
          );
          expect(readBack('$example 92.5 kg', format), [
            (day: day, value: 92.5),
          ], reason: '$format wrote $example');
        }
      });

      test('every month\'s names read back in $locale', () {
        for (var month = 1; month <= 12; month++) {
          final today = DateTime(2026, month, 20);
          final day = chartDayOfDate(DateTime.utc(2026, month, 20));
          for (final format in ['d MMMM yyyy', 'MMMM d, yyyy', 'd MMM yyyy']) {
            final example = chartDatesExample(formatOf(format), locale, today);
            expect(readBack('$example 92.5 kg', format), [
              (day: day, value: 92.5),
            ], reason: '$format wrote $example');
          }
        }
      });
    }

    test('the hint line\'s sample is one point of 92.5 on its day', () {
      final day = chartDayOfDate(DateTime.utc(2026, 12, 14));
      for (final (locale, format) in [
        ('en', 'dd.MM.yyyy'),
        ('de', 'dd.MM.yyyy'),
        ('ro', 'dd.MM.yyyy'),
        ('en', 'MM/dd/yyyy'),
        ('de', 'd MMMM yyyy'),
      ]) {
        final sample =
            '${chartDatesExample(formatOf(format), locale, december14)} '
            '${ChartNumbers(locale).value(ChartMetrics.hintSampleValue)} kg';
        expect(readBack(sample, format), [
          (day: day, value: 92.5),
        ], reason: '$locale: $sample');
      }
      expect(
        '${chartDatesExample(formatOf('dd.MM.yyyy'), 'de', december14)} '
            '${ChartNumbers('de').value(ChartMetrics.hintSampleValue)} kg',
        '14.12.2026 92,5 kg',
      );
    });
  });
}
