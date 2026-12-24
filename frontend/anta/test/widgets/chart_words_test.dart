import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/utils/note_chart_date_format.dart';
import 'package:anta/utils/note_chart_reader.dart';
import 'package:anta/widgets/charts/chart_words.dart';
import 'package:anta/widgets/charts/series_plot_geometry.dart';
import 'package:anta/widgets/charts/series_plot_words.dart';

import 'support/series_plot_robot.dart' show chartSeriesOf;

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

  group('a window\'s words (timeframe.md L48)', () {
    setUpAll(initializeDateFormatting);

    const nb = ' ';
    final today = chartDayOfDate(DateTime.utc(2026, 12, 13));
    ChartSpan spanOf(DateTime first, DateTime last) => ChartSpan(
      firstDay: chartDayOfDate(first),
      lastDay: chartDayOfDate(last),
    );
    final dayIn2025 = spanOf(
      DateTime.utc(2025, 9, 24),
      DateTime.utc(2025, 9, 24),
    );

    test('a day in another year is written short, with its year and '
        'breakable spaces; spoken with its weekday and its year', () {
      for (final (locale, label, spoken) in const [
        ('en', 'Sep 24, 2025', 'Wednesday, September 24, 2025'),
        ('de', '24. Sept. 2025', 'Mittwoch, 24. September 2025'),
        ('ro', '24 sept. 2025', 'miercuri, 24 septembrie 2025'),
      ]) {
        final l10n = lookupAppLocalizations(Locale(locale));
        expect(
          chartWindowLabel(l10n, dayIn2025, today: today),
          label,
          reason: locale,
        );
        expect(
          chartWindowSpoken(l10n, dayIn2025, today: today),
          spoken,
          reason: locale,
        );
      }
    });

    test('the spoken window names the year wherever the label writes one', () {
      final cases = {
        'days in 2025': (
          spanOf(DateTime.utc(2025, 9), DateTime.utc(2025, 11, 28)),
          {
            'en': 'from September 1, 2025 to November 28, 2025',
            'de': 'vom 1. September 2025 bis 28. November 2025',
            'ro': 'de la 1 septembrie 2025 până la 28 noiembrie 2025',
          },
        ),
        'across New Year': (
          spanOf(DateTime.utc(2025, 12, 13), DateTime.utc(2026, 12, 13)),
          {
            'en': 'from December 13, 2025 to December 13, 2026',
            'de': 'vom 13. Dezember 2025 bis 13. Dezember 2026',
            'ro': 'de la 13 decembrie 2025 până la 13 decembrie 2026',
          },
        ),
        'December 2025': (
          spanOf(DateTime.utc(2025, 12), DateTime.utc(2025, 12, 31)),
          {
            'en': 'December 2025',
            'de': 'Dezember 2025',
            'ro': 'decembrie 2025',
          },
        ),
        '2025': (
          spanOf(DateTime.utc(2025), DateTime.utc(2025, 12, 31)),
          {'en': '2025', 'de': '2025', 'ro': '2025'},
        ),
      };
      for (final MapEntry(key: what, value: (span, spoken)) in cases.entries) {
        for (final MapEntry(key: locale, value: words) in spoken.entries) {
          final l10n = lookupAppLocalizations(Locale(locale));
          expect(
            chartWindowLabel(l10n, span, today: today),
            contains('2025'),
            reason: '$what, $locale',
          );
          expect(
            chartWindowSpoken(l10n, span, today: today),
            words,
            reason: '$what, $locale',
          );
        }
      }
    });

    test('every form within today\'s year is the checks\' own', () {
      for (final locale in const ['en', 'de', 'ro']) {
        final l10n = lookupAppLocalizations(Locale(locale));
        final checks = CheckLabels(l10n, categories: const []);
        for (final (first, last) in [
          (DateTime.utc(2026, 9, 27), DateTime.utc(2026, 9, 27)),
          (DateTime.utc(2026, 9), DateTime.utc(2026, 11, 28)),
          (DateTime.utc(2026), DateTime.utc(2026, 3, 31)),
          (DateTime.utc(2026, 12), DateTime.utc(2026, 12, 31)),
          (DateTime.utc(2026), DateTime.utc(2026, 12, 31)),
        ]) {
          final span = spanOf(first, last);
          final drawn = checks.range(first, last, today: chartDateOfDay(today));
          expect(
            chartWindowLabel(l10n, span, today: today),
            first == last ? drawn.replaceFirst(',$nb', ', ') : drawn,
            reason: '$locale $first',
          );
          expect(
            chartWindowSpoken(l10n, span, today: today),
            checks.rangeSpoken(first, last),
            reason: '$locale $first',
          );
        }
      }
    });
  });

  group('a bucket\'s words (bars.md §9)', () {
    setUpAll(initializeDateFormatting);

    const nb = '\u00A0';
    final today = chartDayOfDate(DateTime.utc(2026, 12, 13));
    AppLocalizations l10nOf(String locale) =>
        lookupAppLocalizations(Locale(locale));

    /// [bucket]'s name for the one that holds [date], its no-break spaces
    /// as spaces.
    String nameOf(
      String locale,
      DateTime date, {
      ChartBucket bucket = ChartBucket.week,
      int weekStart = DateTime.monday,
      bool row = false,
    }) => chartBucketName(
      l10nOf(locale),
      chartDayOfDate(date),
      bucket,
      today: today,
      weekStart: weekStart,
      row: row,
    ).replaceAll(nb, ' ');

    String spokenOf(
      String locale,
      DateTime date, {
      ChartBucket bucket = ChartBucket.week,
      int weekStart = DateTime.monday,
    }) => chartBucketSpoken(
      l10nOf(locale),
      chartDayOfDate(date),
      bucket,
      today: today,
      weekStart: weekStart,
    ).replaceAll(nb, ' ');

    test('a week within a month, across months, in another year and across '
        'New Year, written and spoken', () {
      final cases = {
        // Monday, December 14 to Sunday, December 20, 2026.
        DateTime.utc(2026, 12, 16): {
          'en': ('Dec 14 – 20', 'from December 14 to December 20'),
          'de': ('14.–20. Dez.', 'vom 14. Dezember bis 20. Dezember'),
          'ro': ('14–20 dec.', 'de la 14 decembrie până la 20 decembrie'),
        },
        DateTime.utc(2026, 12, 2): {
          'en': ('Nov 30 – Dec 6', 'from November 30 to December 6'),
          'de': ('30. Nov. – 6. Dez.', 'vom 30. November bis 6. Dezember'),
          'ro': ('30 nov. – 6 dec.', 'de la 30 noiembrie până la 6 decembrie'),
        },
        DateTime.utc(2025, 12, 24): {
          'en': (
            'Dec 22 – 28, 2025',
            'from December 22, 2025 to December 28, 2025',
          ),
          'de': (
            '22.–28. Dez. 2025',
            'vom 22. Dezember 2025 bis 28. Dezember 2025',
          ),
          'ro': (
            '22–28 dec. 2025',
            'de la 22 decembrie 2025 până la 28 decembrie 2025',
          ),
        },
        DateTime.utc(2026, 1, 2): {
          'en': (
            'Dec 29, 2025 – Jan 4, 2026',
            'from December 29, 2025 to January 4, 2026',
          ),
          'de': (
            '29. Dez. 2025 – 4. Jan. 2026',
            'vom 29. Dezember 2025 bis 4. Januar 2026',
          ),
          'ro': (
            '29 dec. 2025 – 4 ian. 2026',
            'de la 29 decembrie 2025 până la 4 ianuarie 2026',
          ),
        },
      };
      for (final MapEntry(key: date, value: locales) in cases.entries) {
        for (final MapEntry(key: locale, value: (name, spoken))
            in locales.entries) {
          expect(nameOf(locale, date), name, reason: '$locale $date');
          expect(spokenOf(locale, date), spoken, reason: '$locale $date');
        }
      }
    });

    test('any day of a week names the whole week, by the week start', () {
      for (final locale in const ['en', 'de', 'ro']) {
        final monday = nameOf(locale, DateTime.utc(2026, 12, 14));
        for (var day = 15; day <= 20; day++) {
          final date = DateTime.utc(2026, 12, day);
          expect(nameOf(locale, date), monday, reason: '$locale $date');
          expect(
            spokenOf(locale, date),
            spokenOf(locale, DateTime.utc(2026, 12, 14)),
            reason: '$locale $date',
          );
        }
      }
      // From Sunday: Sunday, December 13 to Saturday, December 19.
      for (final day in [13, 16, 19]) {
        expect(
          nameOf('en', DateTime.utc(2026, 12, day), weekStart: DateTime.sunday),
          'Dec 13 – 19',
        );
      }
      expect(
        spokenOf('en', DateTime.utc(2026, 12, 17), weekStart: DateTime.sunday),
        'from December 13 to December 19',
      );
    });

    test('a week\'s row drops the year its section names', () {
      expect(
        nameOf('en', DateTime.utc(2026, 1, 2), row: true),
        'Dec 29 – Jan 4',
      );
      expect(
        nameOf('en', DateTime.utc(2025, 12, 24), row: true),
        'Dec 22 – 28',
      );
    });

    test('the first week of the reader\'s years is dated on its first day', () {
      final first = chartDateOfDay(ChartSpan.minDay);
      final end = chartBucketEnd(
        ChartSpan.minDay,
        ChartBucket.week,
        weekStart: DateTime.monday,
      );
      expect(
        chartBucketStart(
          ChartSpan.minDay,
          ChartBucket.week,
          weekStart: DateTime.monday,
        ),
        lessThan(ChartSpan.minDay),
        reason: 'the calendar\'s week starts before it',
      );
      for (final locale in const ['en', 'de', 'ro']) {
        final l10n = l10nOf(locale);
        final span = ChartSpan(firstDay: ChartSpan.minDay, lastDay: end);
        for (final day in [ChartSpan.minDay, end]) {
          expect(
            chartBucketName(
              l10n,
              day,
              ChartBucket.week,
              today: today,
              weekStart: DateTime.monday,
            ),
            CheckLabels(
              l10n,
              categories: const [],
            ).range(first, chartDateOfDay(end), today: chartDateOfDay(today)),
            reason: locale,
          );
          expect(
            chartBucketSpoken(
              l10n,
              day,
              ChartBucket.week,
              today: today,
              weekStart: DateTime.monday,
            ),
            chartWindowSpoken(l10n, span, today: today),
            reason: locale,
          );
        }
      }
    });

    test('a month is its name and year, its row the name alone, any of its '
        'days naming it', () {
      for (final (locale, name, row) in const [
        ('en', 'December 2026', 'December'),
        ('de', 'Dezember 2026', 'Dezember'),
        ('ro', 'decembrie 2026', 'decembrie'),
      ]) {
        for (final day in [1, 13, 31]) {
          final date = DateTime.utc(2026, 12, day);
          expect(nameOf(locale, date, bucket: ChartBucket.month), name);
          expect(
            nameOf(locale, date, bucket: ChartBucket.month, row: true),
            row,
          );
          expect(spokenOf(locale, date, bucket: ChartBucket.month), name);
        }
      }
      expect(
        spokenOf('en', DateTime.utc(2025, 12, 5), bucket: ChartBucket.month),
        'December 2025',
      );
    });

    test('the words are one object per language, bucket, today and week '
        'start, and a new one when any of them changes', () {
      final en = l10nOf('en');
      SeriesPlotWords wordsOf({
        AppLocalizations? l10n,
        ChartBucket bucket = ChartBucket.week,
        int? day,
        int weekStart = DateTime.monday,
      }) => chartWordsOf(
        l10n ?? en,
        bucket: bucket,
        today: day ?? today,
        weekStart: weekStart,
      );

      final words = wordsOf();
      expect(wordsOf(), same(words));
      expect(wordsOf(bucket: ChartBucket.month), isNot(same(words)));
      expect(wordsOf(), isNot(same(words)), reason: 'one kept per language');
      final again = wordsOf();
      expect(wordsOf(), same(again));
      expect(wordsOf(day: today + 1), isNot(same(again)));
      final tomorrow = wordsOf(day: today + 1);
      expect(wordsOf(day: today + 1), same(tomorrow));
      expect(
        wordsOf(day: today + 1, weekStart: DateTime.sunday),
        isNot(same(tomorrow)),
      );
      final inGerman = l10nOf('de');
      final german = wordsOf(l10n: inGerman);
      expect(wordsOf(l10n: inGerman), same(german));
      expect(german, isNot(same(wordsOf())));
      expect(
        chartWordsOf(en),
        same(chartWordsOf(en)),
        reason: 'a daily chart\'s words stay one per language',
      );
    });
  });

  test(
    'the computed lines in three languages: their names, the caption '
    'and the sentence\'s parts, in the app\'s number format (lines.md §15)',
    () async {
      final day = chartDayOfDate(DateTime.utc(2026, 12, 13));
      // The one value of two decimals lies ten days back, inside the fourteen
      // days the trend means over: it is rounded to two.
      final data = chartSeriesOf(
        [for (var i = 13; i >= 0; i--) day - i],
        [for (var i = 13; i >= 0; i--) i == 10 ? 90.25 : 92.5],
        averageDays: 14,
      );
      final facts = data.factsBetween(day - 30, day);
      final series = SeriesPlotSeries(
        data: data,
        name: 'Kg',
        levels: [
          SeriesPlotLevel(
            kind: SeriesPlotLevelKind.median,
            value: facts.median!,
          ),
        ],
      );
      for (final (locale, names, caption, spoken) in [
        (
          'en',
          [
            'Trend, 14 days',
            'Trend, 30 days',
            'Average',
            'Median',
            'Low',
            'High',
            'Low and high',
          ],
          'Dec 13, 2026 · trend 92.34',
          'Average 92.34. Median 92.5. Trend 92.34, over 14 days.',
        ),
        (
          'de',
          [
            'Trend, 14 Tage',
            'Trend, 30 Tage',
            'Schnitt',
            'Median',
            'Tief',
            'Hoch',
            'Tief und Hoch',
          ],
          '13. Dez. 2026 · Trend 92,34',
          'Schnitt 92,34. Median 92,5. Trend 92,34, über 14 Tage.',
        ),
        (
          'ro',
          [
            'Tendință, 14 zile',
            'Tendință, 30 de zile',
            'Medie',
            'Mediană',
            'Minim',
            'Maxim',
            'Minim și maxim',
          ],
          '13 dec. 2026 · tendință 92,34',
          'Medie 92,34. Mediană 92,5. Tendință 92,34, pe 14 zile.',
        ),
      ]) {
        await initializeDateFormatting(locale);
        final l10n = lookupAppLocalizations(Locale(locale));
        final words = chartWordsOf(l10n);
        expect([
          words.trendOver(14),
          words.trendOver(30),
          words.average,
          words.median,
          words.low,
          words.high,
          words.extremes,
        ], names);
        final trend = chartTrendAt(data, data.days.length - 1)!;
        expect(
          words.readingTrend(words.date(day), words.value(trend)),
          caption,
        );
        expect(
          seriesPlotSentence(
            series: [series],
            facts: [facts],
            words: words,
            speech: chartSpeechOf(l10n, 'x'),
            trendDays: 14,
          ),
          endsWith(spoken),
          reason: locale,
        );
      }
    },
  );

  test('the sentence says the trend where its line ends, not at a value alone '
      'after a trip (lines.md §11)', () {
    final day = chartDayOfDate(DateTime.utc(2026, 12, 13));
    final l10n = lookupAppLocalizations(const Locale('en'));
    String sentence(Map<int, double> ago, {int from = 91}) {
      final data = chartSeriesOf(
        [for (final d in ago.keys) day - d],
        [...ago.values],
      );
      return seriesPlotSentence(
        series: [SeriesPlotSeries(data: data, name: 'Kg')],
        facts: [data.factsBetween(day - from, day)],
        words: chartWordsOf(l10n),
        speech: chartSpeechOf(l10n, 'x'),
        trendDays: 7,
      );
    }

    const trip = {40: 94.0, 39: 93.0, 38: 92.0, 37: 91.0, 36: 90.0, 0: 85.0};
    expect(sentence(trip), endsWith(' Trend 92, over 7 days.'));
    expect(sentence(trip, from: 37), endsWith(' Trend 92, over 7 days.'));
    // Two values, each alone in the window.
    expect(sentence(trip, from: 36), isNot(contains('Trend')));
    // A value every fortnight is no stretch away for who logs weekly.
    expect(
      sentence(const {42: 94, 35: 93, 28: 92, 14: 91, 0: 90}),
      endsWith(' Trend 90, over 7 days.'),
    );
  });

  test('the sentence names a reference line by its name, or by its number '
      'alone, in the app\'s number format (§17.3)', () async {
    final day = chartDayOfDate(DateTime.utc(2026, 12, 13));
    final series = SeriesPlotSeries(data: ChartSeriesData.empty, name: 'Kg');
    for (final (locale, named, unnamed) in [
      ('en', 'Start: line at 95.5.', 'Line at −2.5.'),
      ('de', 'Start: Linie bei 95,5.', 'Linie bei −2,5.'),
      ('ro', 'Start: linie la 95,5.', 'Linie la −2,5.'),
    ]) {
      await initializeDateFormatting(locale);
      final l10n = lookupAppLocalizations(Locale(locale));
      expect(
        seriesPlotSentence(
          series: [series],
          facts: [series.data.factsBetween(day - 30, day)],
          words: chartWordsOf(l10n),
          speech: chartSpeechOf(l10n, 'x'),
          references: const [
            SeriesPlotReference(value: -2.5),
            SeriesPlotReference(value: 95.5, name: 'Start'),
          ],
        ),
        '${l10n.chartSpokenEmpty('Kg', 'x')} $named $unnamed',
        reason: locale,
      );
    }
  });
}
