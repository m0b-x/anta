import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/utils/calendar_check_pattern.dart';
import 'package:anta/utils/note_chart_date_format.dart';
import 'package:anta/utils/note_chart_reader.dart';

/// What the charts clean-up pass (`docs/note-charts-roadmap.md` §16) leans
/// on in the reader: a value's readings of a note never depend on the values
/// read beside it (§16.2), which lets readings be remembered per value (DO);
/// and a run advanced a budget of characters at a time, in whole lines,
/// answers what a whole read does (DP).
void main() {
  // A spent pattern: a greedy `.*` behind each number costs the rest of the
  // line once per number, so each of these lines is past the budget alone.
  final slow = '5 a ' * 150;

  final text = [
    '---',
    'title: 01.12.2026 99kg',
    '---',
    '## 13.12.2026',
    '92.5kg 8h',
    '```',
    '12.12.2026 70kg',
    '```',
    '%%',
    '11.12.2026 71kg',
    '%%',
    '12.12.2026 93kg rest day 7h',
    '11.12.2026 goal 90kg ~~94kg~~ 6.5h',
    '10.12.2026 91kg',
    ...List.filled(CheckMetrics.patternRanOutLimit + 1, slow),
    '09.12.2026 95kg 9h',
    '',
  ].join('\n');

  final series = [
    const ChartSeries(key: 'kg'),
    const ChartSeries(key: 'kg', skip: ['goal', 'rest']),
    const ChartSeries(key: 'h', skip: ['rest']),
    const ChartSeries(mode: ChartSeriesMode.pattern, key: r'(\d+[.,]\d)h'),
    const ChartSeries(mode: ChartSeriesMode.pattern, key: r'(\d+)(?:.*min)?'),
  ];

  List<NoteChartSeriesRead> readAll(
    List<ChartSeries> series, {
    String body = '',
    NoteChartDateFormat? format,
  }) => NoteChartReader.readOnce(
    noteId: 'note-1',
    text: body,
    series: series,
    format: format,
  );

  /// Every order of [items].
  List<List<T>> orders<T>(List<T> items) {
    if (items.length <= 1) return [items];
    return [
      for (var i = 0; i < items.length; i++)
        for (final rest in orders([...items]..removeAt(i))) [items[i], ...rest],
    ];
  }

  group('a value read beside others reads as alone (§16.2)', () {
    test('the inputs hold a phrase left out and a pattern that stops', () {
      final alone = [
        for (final one in series) readAll([one], body: text).single,
      ];
      expect(alone[1].linesLeftOut, greaterThan(0));
      expect(alone[2].linesLeftOut, greaterThan(0));
      expect(alone[4].problem, CheckPatternProblem.tooSlow);
      expect(alone[0].readings.readings, isNotEmpty);
      expect(alone[3].readings.readings, isNotEmpty);
    });

    for (final format in [null, 'dd.MM.yyyy']) {
      test('in every order, with ${format ?? 'any date'}', () {
        final compiled = format == null
            ? null
            : NoteChartDateFormat.compile(format).format!;
        final alone = {
          for (final one in series)
            one: readAll([one], body: text, format: compiled).single,
        };
        for (final order in orders(series)) {
          final together = readAll(order, body: text, format: compiled);
          for (var at = 0; at < order.length; at++) {
            expect(together[at], alone[order[at]], reason: '$order');
          }
        }
      });
    }
  });

  group('a run advanced by characters (§16 DP)', () {
    final texts = {
      'front matter, fences and comments': text,
      'no closing newline': '13.12.2026 92.5kg\n12.12.2026 93kg',
      'one line': '13.12.2026 92.5kg',
      'empty': '',
      'an open fence to the end': '13.12.2026 92kg\n```\n12.12.2026 9kg',
      'front matter never closed': '---\ntitle: x\n13.12.2026 92kg',
      'a few very long lines': [
        for (var i = 1; i <= 4; i++) '0$i.12.2026 9$i.5kg ${'prose ' * 2000}',
      ].join('\n'),
    };
    for (final MapEntry(key: name, value: body) in texts.entries) {
      for (final step in [1, 100, ChartMetrics.readSliceChars]) {
        test('$name, $step characters a step, answers the whole read', () {
          final scan = NoteChartReader.prepare(series);
          final run = NoteChartReader.start(scan, noteId: 'note-1', text: body);
          var steps = 1;
          while (!run.advance(step)) {
            steps++;
          }
          expect(run.finish(), readAll(series, body: body));
          final lines = '\n'.allMatches(body).length + 1;
          expect(
            steps,
            lessThanOrEqualTo(lines),
            reason: 'a step reads at least one line',
          );
          expect(
            (steps - 1) * step,
            lessThanOrEqualTo(body.length + 1),
            reason: 'a step but the last passes its characters and no fewer',
          );
          if (step == 1) {
            expect(steps, lines, reason: 'one character is one line');
          }
          expect(run.advance(step), isTrue, reason: 'finished stays finished');
        });
      }
    }

    test('a whole line is read however far it runs past the budget', () {
      final scan = NoteChartReader.prepare([series.first]);
      final long = '13.12.2026 92.5kg ${'prose ' * 2000}';
      final run = NoteChartReader.start(
        scan,
        noteId: 'note-1',
        text: '$long\n12.12.2026 93kg',
      );
      expect(run.advance(1), isFalse, reason: 'the second line is left');
      expect(run.advance(1), isTrue);
      expect(run.finish().single.readings.readings.map((one) => one.value), [
        92.5,
        93,
      ]);
    });

    test('a run whose every value stopped finishes early', () {
      final scan = NoteChartReader.prepare([series[4]]);
      final run = NoteChartReader.start(scan, noteId: 'note-1', text: text);
      var steps = 1;
      while (!run.advance(1)) {
        steps++;
      }
      final lines = '\n'.allMatches(text).length + 1;
      expect(steps, lessThan(lines));
      expect(run.finish().single.problem, CheckPatternProblem.tooSlow);
    });
  });
}
