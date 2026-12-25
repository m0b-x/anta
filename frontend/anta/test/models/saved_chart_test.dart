import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/chart_limits.dart';
import 'package:anta/constants/saved_list_name.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/utils/note_chart_date_format.dart';

/// The payload codec of `docs/note-charts-roadmap.md` §4.1: the example of
/// the record round-trips, every form the record refuses decodes as a
/// placeholder without throwing, and the forms it tolerates are read. The
/// enum names are the stored contract, so they are pinned.
void main() {
  final created = DateTime(2026, 12, 13, 9, 15);

  SavedChart decode(String payload, {String name = 'Stored'}) =>
      SavedChart.fromRow(
        id: 'g1',
        name: name,
        payload: payload,
        sortOrder: 3,
        createdAt: created,
      );

  SavedChart roundTrip(SavedChart chart) => SavedChart.fromRow(
    id: chart.id,
    name: chart.name,
    payload: chart.encodePayload(),
    sortOrder: chart.sortOrder,
    createdAt: chart.createdAt,
  );

  /// The record's own example, with [changes] laid over its top level.
  String payloadWith([Map<String, Object?> changes = const {}]) => jsonEncode({
    'v': 1,
    'kind': 'line',
    'source': {
      'type': 'notes',
      'ids': ['n1', 'n2'],
      'monthFirst': false,
    },
    'range': 'm3',
    'average': true,
    'series': [
      {
        'name': 'Weight',
        'mode': 'label',
        'key': 'kg',
        'fold': 'last',
        'goal': 85,
        'colour': 0,
      },
    ],
    ...changes,
  });

  /// The example's one series, with [changes] laid over it.
  String seriesWith(Map<String, Object?> changes) {
    final series =
        (jsonDecode(payloadWith()) as Map<String, dynamic>)['series'][0]
            as Map<String, dynamic>;
    return payloadWith({
      'series': [
        {...series, ...changes},
      ],
    });
  }

  final full = SavedChart(
    id: 'g1',
    name: 'Weight',
    source: const NotesChartSource(noteIds: ['n1', 'n2'], dates: 'MM/dd/yyyy'),
    range: ChartRange.y1,
    average: true,
    series: const [
      ChartSeries(
        name: 'Weight',
        mode: ChartSeriesMode.label,
        key: 'kg',
        fold: ChartFold.last,
        goal: 85,
        colour: 0,
      ),
      ChartSeries(
        mode: ChartSeriesMode.pattern,
        key: r'(\d+) reps',
        fold: ChartFold.total,
        colour: 3,
        skip: ['warm-up', 'Aufwärmen'],
      ),
    ],
    sortOrder: 7,
    createdAt: created,
  );

  group('the stored names', () {
    test('every enum keeps its frozen names in order', () {
      expect(ChartKind.values.map((e) => e.name), ['line', 'bar']);
      expect(ChartSeriesMode.values.map((e) => e.name), ['label', 'pattern']);
      expect(ChartFold.values.map((e) => e.name), [
        'last',
        'average',
        'highest',
        'lowest',
        'total',
      ]);
      expect(ChartRange.values.map((e) => e.name), [
        'm1',
        'm3',
        'm6',
        'y1',
        'all',
        'custom',
      ]);
      expect(ChartRange.presets, ChartRange.values.take(5));
    });

    test('the blob is the record\'s shape', () {
      final json = jsonDecode(full.encodePayload()) as Map<String, dynamic>;
      expect(json['v'], 1);
      expect(json['kind'], 'line');
      expect(json['source'], {
        'type': 'notes',
        'ids': ['n1', 'n2'],
        'dates': 'MM/dd/yyyy',
      });
      expect(json['range'], 'y1');
      expect(json['average'], true);
      expect(json['series'], [
        {
          'name': 'Weight',
          'mode': 'label',
          'key': 'kg',
          'fold': 'last',
          'goal': 85,
          'colour': 0,
        },
        {
          'name': '',
          'mode': 'pattern',
          'key': r'(\d+) reps',
          'fold': 'total',
          'colour': 3,
          'skip': ['warm-up', 'Aufwärmen'],
        },
      ]);
    });

    test('"Any date" and no phrases write neither key (§11.2)', () {
      final chart = full.copyWith(
        source: (full.source as NotesChartSource).copyWith(clearDates: true),
        series: [full.series.first],
      );
      final json = jsonDecode(chart.encodePayload()) as Map<String, dynamic>;
      expect(json['source'], {
        'type': 'notes',
        'ids': ['n1', 'n2'],
      });
      expect((json['series'] as List).single.containsKey('skip'), isFalse);
      expect(json['v'], 1);
    });

    test('a whole goal is written as an int', () {
      final json =
          jsonDecode(
                full
                    .copyWith(series: [full.series.first.copyWith(goal: 85.0)])
                    .encodePayload(),
              )
              as Map<String, dynamic>;
      expect(json['series'][0]['goal'], 85);
      expect(json['series'][0]['goal'], isA<int>());
    });
  });

  group('a round trip', () {
    test('keeps every field of a full chart', () {
      expect(roundTrip(full), full);
      expect(roundTrip(full).isReadable, isTrue);
    });

    test('keeps a fractional goal and every fold', () {
      for (final fold in ChartFold.values) {
        final chart = full.copyWith(
          series: [full.series.first.copyWith(fold: fold, goal: 84.5)],
        );
        expect(roundTrip(chart), chart);
      }
    });

    test('keeps a chart with no note and no goal', () {
      final chart = full.copyWith(
        source: const NotesChartSource(),
        series: [full.series.first.copyWith(clearGoal: true)],
      );
      expect(roundTrip(chart), chart);
      expect((roundTrip(chart).source as NotesChartSource).noteIds, isEmpty);
      expect(roundTrip(chart).series.single.goal, isNull);
    });

    test('keeps every range', () {
      for (final range in ChartRange.presets) {
        expect(roundTrip(full.copyWith(range: range)).range, range);
      }
    });
  });

  group('a custom window (§12 CC)', () {
    int dayOf(int year, int month, int day) =>
        DateTime.utc(year, month, day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;

    final week = ChartSpan(
      firstDay: dayOf(2025, 12, 29),
      lastDay: dayOf(2026, 1, 4),
    );
    final custom = full.copyWith(span: week);

    /// A `custom` payload with [from] and [to] as given; null leaves a key
    /// out.
    String customWith(Object? from, Object? to) =>
        payloadWith({'range': 'custom', 'from': ?from, 'to': ?to});

    test('writes its days as yyyy-MM-dd beside "custom", v still 1', () {
      final json = jsonDecode(custom.encodePayload()) as Map<String, dynamic>;
      expect(json['v'], 1);
      expect(json['range'], 'custom');
      expect(json['from'], '2025-12-29');
      expect(json['to'], '2026-01-04');
    });

    test('round-trips', () {
      final back = roundTrip(custom);
      expect(back, custom);
      expect(back.range, ChartRange.custom);
      expect(back.span, week);
      expect(back.isReadable, isTrue);
    });

    test('one day, and the first and last day of the reader\'s years', () {
      final day = full.copyWith(
        span: ChartSpan(
          firstDay: dayOf(2026, 2, 28),
          lastDay: dayOf(2026, 2, 28),
        ),
      );
      expect(roundTrip(day), day);
      final edges = decode(customWith('1970-01-01', '2100-12-31'));
      expect(
        edges.span,
        ChartSpan(firstDay: ChartSpan.minDay, lastDay: ChartSpan.maxDay),
      );
      expect(decode(customWith('2024-02-29', '2024-02-29')).span, isNotNull);
    });

    test('a preset writes neither key', () {
      final json =
          jsonDecode(custom.copyWith(range: ChartRange.m1).encodePayload())
              as Map<String, dynamic>;
      expect(json['range'], 'm1');
      expect(json.containsKey('from'), isFalse);
      expect(json.containsKey('to'), isFalse);
    });

    test('a chart saved before it decodes and re-encodes byte for byte', () {
      const before =
          '{"v":1,"kind":"line","source":{"type":"notes","ids":["n1","n2"],'
          '"dates":"dd.MM.yyyy"},"range":"y1","average":true,"series":[{'
          '"name":"Weight","mode":"label","key":"kg","fold":"last","goal":85,'
          '"colour":0},{"name":"","mode":"pattern","key":"(\\\\d+) reps",'
          '"fold":"total","colour":3,"skip":["warm-up"]}]}';
      final chart = decode(before);
      expect(chart.isReadable, isTrue);
      expect(chart.span, isNull);
      expect(chart.encodePayload(), before);
    });

    test('stray days beside a preset are ignored', () {
      final chart = decode(
        payloadWith({'range': 'y1', 'from': '2026-01-01', 'to': '2026-01-31'}),
      );
      expect(chart.range, ChartRange.y1);
      expect(chart.span, isNull);
      final json = jsonDecode(chart.encodePayload()) as Map<String, dynamic>;
      expect(json.containsKey('from'), isFalse);
      expect(json.containsKey('to'), isFalse);
    });

    void fallsBack(String what, String payload) {
      test('$what opens on the default, readable and without a window, and '
          'the strict read answers none', () {
        final chart = decode(payload);
        expect(chart.isReadable, isTrue, reason: what);
        expect(chart.range, SavedChart.defaultRange, reason: what);
        expect(chart.span, isNull, reason: what);
        expect(SavedChart.decodeRange(jsonDecode(payload) as Map), isNull);
      });
    }

    test('a chart saved on a window decodes and re-encodes byte for byte', () {
      const before =
          '{"v":1,"kind":"line","source":{"type":"notes","ids":["n1"]},'
          '"range":"custom","from":"2025-12-29","to":"2026-01-04",'
          '"average":false,"series":[{"name":"","mode":"label","key":"kg",'
          '"fold":"last","colour":0}]}';
      final chart = decode(before);
      expect(chart.span, week);
      expect(chart.encodePayload(), before);
    });

    test('the range\'s entries, written and read strictly on their own', () {
      expect(SavedChart.encodeRange(ChartRange.custom, week), {
        'range': 'custom',
        'from': '2025-12-29',
        'to': '2026-01-04',
      });
      expect(SavedChart.encodeRange(ChartRange.m6, null), {'range': 'm6'});
      expect(
        SavedChart.decodeRange(SavedChart.encodeRange(ChartRange.custom, week)),
        (range: ChartRange.custom, span: week),
      );
      expect(
        SavedChart.decodeRange({
          'range': 'y1',
          'from': '2026-01-01',
          'to': '2026-01-31',
        }),
        (range: ChartRange.y1, span: null),
        reason: 'stray days beside a preset are ignored, as in a chart',
      );
      expect(SavedChart.decodeRange({'range': 'm2'}), isNull);
      expect(SavedChart.decodeRange(const {}), isNull);
    });

    fallsBack('a custom without days', customWith(null, null));
    fallsBack('a custom without from', customWith(null, '2026-01-31'));
    fallsBack('a custom without to', customWith('2026-01-01', null));
    fallsBack('a day that is not a string', customWith(20260101, '2026-01-31'));
    fallsBack(
      'a day of one-digit month',
      customWith('2026-1-01', '2026-01-31'),
    );
    fallsBack('a two-digit year', customWith('26-01-01', '2026-01-31'));
    fallsBack(
      'a day with a time',
      customWith('2026-01-01T00:00', '2026-01-31'),
    );
    fallsBack('a day with spaces', customWith(' 2026-01-01', '2026-01-31'));
    fallsBack(
      'a day of non-ASCII digits',
      customWith('2026-01-01', '２０２６-01-31'),
    );
    fallsBack(
      'a day that does not exist',
      customWith('2026-02-29', '2026-03-31'),
    );
    fallsBack('a thirteenth month', customWith('2026-13-01', '2027-01-31'));
    fallsBack('a day zero', customWith('2026-01-00', '2026-01-31'));
    fallsBack('a day before the years', customWith('1969-12-31', '2026-01-31'));
    fallsBack('a day after the years', customWith('2026-01-01', '2101-01-01'));
    fallsBack('a reversed pair', customWith('2026-01-31', '2026-01-01'));

    test('a preset clears the span, a span alone makes the range custom', () {
      expect(custom.range, ChartRange.custom);
      final preset = custom.copyWith(range: ChartRange.all);
      expect(preset.range, ChartRange.all);
      expect(preset.span, isNull);
      expect(custom.copyWith(name: 'Other').span, week);
      expect(custom.copyWith(range: ChartRange.custom).span, week);
      expect(
        custom,
        isNot(
          full.copyWith(
            span: ChartSpan(firstDay: week.firstDay, lastDay: week.lastDay + 1),
          ),
        ),
      );
    });

    test('a span is held exactly when the range is custom', () {
      expect(
        () => SavedChart(id: 'x', range: ChartRange.custom, createdAt: created),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => SavedChart(id: 'x', span: week, createdAt: created),
        throwsA(isA<AssertionError>()),
      );
    });

    test('custom with no window to open on keeps the chart\'s own range', () {
      expect(full.range, isNot(ChartRange.custom));
      final kept = full.copyWith(range: ChartRange.custom, name: 'Other');
      expect(kept.range, full.range);
      expect(kept.span, isNull);
      expect(kept.name, 'Other');
      expect(
        full.copyWith(range: ChartRange.custom, span: week),
        full.copyWith(span: week),
      );
    });

    test('the reader\'s years bound a window', () {
      expect(
        ChartSpan.minDay,
        DateTime.utc(1970).millisecondsSinceEpoch ~/
            Duration.millisecondsPerDay,
      );
      expect(
        ChartSpan.maxDay,
        DateTime.utc(2100, 12, 31).millisecondsSinceEpoch ~/
            Duration.millisecondsPerDay,
      );
    });

    test('a window ends on or after its first day', () {
      expect(
        () => ChartSpan(firstDay: week.lastDay, lastDay: week.firstDay),
        throwsA(isA<AssertionError>()),
      );
      expect(week.length, 7);
    });
  });

  group('what a value after today becomes (§13.6 CS)', () {
    test('the names are frozen, Dashed first', () {
      expect(ChartLater.values.map((e) => e.name), [
        'apart',
        'alike',
        'hidden',
      ]);
      expect(full.later, ChartLater.apart);
    });

    test('each choice round-trips, v still 1', () {
      for (final later in ChartLater.values) {
        final chart = full.copyWith(later: later);
        expect(roundTrip(chart), chart);
        expect(roundTrip(chart).later, later);
        final json = jsonDecode(chart.encodePayload()) as Map<String, dynamic>;
        expect(json['v'], 1);
      }
    });

    test('alike and hidden are written by name, Dashed not at all', () {
      Map<String, dynamic> jsonOf(ChartLater later) =>
          jsonDecode(full.copyWith(later: later).encodePayload())
              as Map<String, dynamic>;
      expect(jsonOf(ChartLater.alike)['later'], 'alike');
      expect(jsonOf(ChartLater.hidden)['later'], 'hidden');
      expect(jsonOf(ChartLater.apart).containsKey('later'), isFalse);
    });

    test('a chart saved before it decodes as Dashed and re-encodes byte for '
        'byte', () {
      const before =
          '{"v":1,"kind":"line","source":{"type":"notes","ids":["n1","n2"],'
          '"dates":"dd.MM.yyyy"},"range":"y1","average":true,"series":[{'
          '"name":"Weight","mode":"label","key":"kg","fold":"last","goal":85,'
          '"colour":0},{"name":"","mode":"pattern","key":"(\\\\d+) reps",'
          '"fold":"total","colour":3,"skip":["warm-up"]}]}';
      final chart = decode(before);
      expect(chart.isReadable, isTrue);
      expect(chart.later, ChartLater.apart);
      expect(chart.encodePayload(), before);
      expect(chart.copyWith(later: ChartLater.apart).encodePayload(), before);
    });

    test('the field sits after average', () {
      expect(
        full.copyWith(later: ChartLater.hidden).encodePayload(),
        contains('"average":true,"later":"hidden","series":'),
      );
    });

    for (final (what, raw) in [
      ('an unknown name', 'later'),
      ('a number', 3),
      ('a list', ['alike']),
      ('null', null),
    ]) {
      test('$what reads as Dashed and the chart stays readable', () {
        final chart = decode(payloadWith({'later': raw}));
        expect(chart.isReadable, isTrue);
        expect(chart.later, ChartLater.apart);
        expect(chart.series.single.key, 'kg');
      });
    }

    test('is part of equality', () {
      expect(full.copyWith(later: ChartLater.alike), isNot(full));
      expect(
        full.copyWith(later: ChartLater.hidden).copyWith(name: 'x').later,
        ChartLater.hidden,
      );
    });
  });

  group('what one value stands for (§14 DE)', () {
    test('the names are frozen, a day first', () {
      expect(ChartBucket.values.map((e) => e.name), ['day', 'week', 'month']);
      expect(full.bucket, ChartBucket.day);
    });

    test('each bucket round-trips, v 2 exactly when it is not a day', () {
      for (final bucket in ChartBucket.values) {
        final chart = full.copyWith(bucket: bucket);
        expect(roundTrip(chart), chart);
        expect(roundTrip(chart).bucket, bucket);
        final json = jsonDecode(chart.encodePayload()) as Map<String, dynamic>;
        final daily = bucket == ChartBucket.day;
        expect(json['v'], daily ? 1 : 2, reason: '$bucket');
        expect(chart.writtenVersion, json['v']);
        expect(json['bucket'], daily ? isNull : bucket.name);
        expect(json.containsKey('bucket'), !daily);
      }
    });

    test('the average is drawn on a day alone, and its choice survives a '
        'bucket (DB)', () {
      for (final average in [true, false]) {
        final daily = full.copyWith(average: average);
        expect(daily.drawsAverage, average);
        for (final bucket in [ChartBucket.week, ChartBucket.month]) {
          final bucketed = daily.copyWith(bucket: bucket);
          expect(bucketed.drawsAverage, isFalse, reason: '$bucket');
          expect(bucketed.average, average, reason: '$bucket');
          expect(
            bucketed.copyWith(bucket: ChartBucket.day).drawsAverage,
            average,
          );
        }
      }
    });

    test('a daily chart encodes to the bytes it did before the field', () {
      const before =
          '{"v":1,"kind":"line","source":{"type":"notes","ids":["n1","n2"],'
          '"dates":"dd.MM.yyyy"},"range":"y1","average":true,"series":[{'
          '"name":"Weight","mode":"label","key":"kg","fold":"last","goal":85,'
          '"colour":0}]}';
      final chart = decode(before);
      expect(chart.bucket, ChartBucket.day);
      expect(chart.encodePayload(), before);
      expect(chart.copyWith(bucket: ChartBucket.day).encodePayload(), before);
      expect(
        chart.copyWith(bucket: ChartBucket.week).encodePayload(),
        before
            .replaceFirst('"v":1', '"v":2')
            .replaceFirst('"average":true,', '"average":true,"bucket":"week",'),
      );
    });

    test('a bar chart round-trips; a daily one is written at v 1', () {
      for (final bucket in ChartBucket.values) {
        final chart = full.copyWith(kind: ChartKind.bar, bucket: bucket);
        expect(roundTrip(chart), chart);
        expect(roundTrip(chart).kind, ChartKind.bar);
        final json = jsonDecode(chart.encodePayload()) as Map<String, dynamic>;
        expect(json['kind'], 'bar');
        expect(json['v'], bucket == ChartBucket.day ? 1 : 2, reason: '$bucket');
      }
    });

    test('a v 2 payload without a bucket reads as daily', () {
      final chart = decode(payloadWith({'v': 2}));
      expect(chart.isReadable, isTrue);
      expect(chart.bucket, ChartBucket.day);
      expect(
        decode(payloadWith({'v': 2, 'bucket': null})).bucket,
        ChartBucket.day,
      );
    });

    test('a v 2 payload with a bucket reads it', () {
      final chart = decode(payloadWith({'v': 2, 'bucket': 'month'}));
      expect(chart.isReadable, isTrue);
      expect(chart.bucket, ChartBucket.month);
      expect(chart.series.single.key, 'kg');
    });

    test('is part of equality', () {
      expect(full.copyWith(bucket: ChartBucket.week), isNot(full));
      expect(
        full.copyWith(bucket: ChartBucket.month).copyWith(name: 'x').bucket,
        ChartBucket.month,
      );
    });
  });

  group('what is refused', () {
    void refuses(String what, String payload) {
      test(what, () {
        final chart = decode(payload, name: 'Kept');
        expect(chart.isReadable, isFalse, reason: what);
        expect(chart.series, isEmpty);
        expect(chart.name, 'Kept');
        expect(chart.sortOrder, 3);
        expect(chart.createdAt, created);
      });
    }

    refuses('a payload that is not JSON', 'not json');
    refuses('a payload that is not an object', '[1,2]');
    refuses('an empty payload', '');
    refuses('a version below 1', payloadWith({'v': 0}));
    refuses('a version above this build\'s', payloadWith({'v': 3}));
    refuses('a version that is not an int', payloadWith({'v': '1'}));
    refuses('an unknown bucket', payloadWith({'v': 2, 'bucket': 'fortnight'}));
    refuses('a bucket that is not a name', payloadWith({'v': 2, 'bucket': 1}));
    refuses(
      'a bucket in a list',
      payloadWith({
        'v': 2,
        'bucket': ['week'],
      }),
    );
    refuses('an absent kind', payloadWith({'kind': null}));
    refuses('an unknown kind', payloadWith({'kind': 'bars'}));
    refuses('an absent source', payloadWith({'source': null}));
    refuses('a source that is not an object', payloadWith({'source': 'notes'}));
    refuses(
      'an unknown source type',
      payloadWith({
        'source': {'type': 'counters', 'ids': <String>[]},
      }),
    );
    refuses(
      'ids that are not a list',
      payloadWith({
        'source': {'type': 'notes', 'ids': 'n1'},
      }),
    );
    refuses(
      'an id that is not a string',
      payloadWith({
        'source': {
          'type': 'notes',
          'ids': [1],
        },
      }),
    );
    refuses(
      'more notes than the limit',
      payloadWith({
        'source': {
          'type': 'notes',
          'ids': [for (var i = 0; i <= ChartLimits.maxNotes; i++) 'n$i'],
        },
      }),
    );
    refuses('no series', payloadWith({'series': <Object?>[]}));
    refuses('an absent series list', payloadWith({'series': null}));
    refuses(
      'more series than the limit',
      payloadWith({
        'series': [
          for (var i = 0; i <= ChartLimits.maxSeries; i++)
            {'mode': 'label', 'key': 'kg', 'fold': 'last'},
        ],
      }),
    );
    refuses(
      'a series that is not an object',
      payloadWith({
        'series': ['kg'],
      }),
    );
    refuses('an absent mode', seriesWith({'mode': null}));
    refuses('an unknown mode', seriesWith({'mode': 'regexp'}));
    refuses('an absent fold', seriesWith({'fold': null}));
    refuses('an unknown fold', seriesWith({'fold': 'first'}));
    refuses('an absent key', seriesWith({'key': null}));
    refuses('a key that is not a string', seriesWith({'key': 3}));
    refuses('a goal that is not a number', seriesWith({'goal': '85'}));
    // JSON has no infinity of its own, but `1e999` decodes as one.
    refuses(
      'a goal that is not finite',
      payloadWith().replaceFirst('"goal":85', '"goal":1e999'),
    );

    test('exactly the series limit is read', () {
      final chart = decode(
        payloadWith({
          'series': [
            for (var i = 0; i < ChartLimits.maxSeries; i++)
              {'mode': 'label', 'key': 'kg', 'fold': 'last'},
          ],
        }),
      );
      expect(chart.isReadable, isTrue);
      expect(chart.series, hasLength(ChartLimits.maxSeries));
    });

    test('exactly the notes limit is read', () {
      final chart = decode(
        payloadWith({
          'source': {
            'type': 'notes',
            'ids': [for (var i = 0; i < ChartLimits.maxNotes; i++) 'n$i'],
          },
        }),
      );
      expect(chart.isReadable, isTrue);
      expect(
        (chart.source as NotesChartSource).noteIds,
        hasLength(ChartLimits.maxNotes),
      );
    });
  });

  group('what is tolerated', () {
    test('an unknown range opens on the default', () {
      expect(
        decode(payloadWith({'range': 'm2'})).range,
        SavedChart.defaultRange,
      );
      expect(decode(payloadWith({'range': 'm2'})).isReadable, isTrue);
      expect(decode(payloadWith({'range': null})).range, ChartRange.m3);
    });

    test('a colour outside the palette is taken modulo', () {
      expect(decode(seriesWith({'colour': 4})).series.single.colour, 0);
      expect(decode(seriesWith({'colour': 5})).series.single.colour, 1);
      expect(decode(seriesWith({'colour': -1})).series.single.colour, 3);
      expect(decode(seriesWith({'colour': null})).series.single.colour, 0);
    });

    test('a view-only field of the wrong type falls back to its default', () {
      // §4.1's refusal list is closed and holds none of these four: a look
      // stored damaged costs its default, never the definition behind it.
      expect(decode(payloadWith({'average': 'yes'})).isReadable, isTrue);
      expect(decode(payloadWith({'average': 'yes'})).average, isFalse);
      expect(decode(seriesWith({'name': 3})).series.single.name, '');
      expect(decode(seriesWith({'name': 3})).isReadable, isTrue);
      expect(decode(seriesWith({'colour': '0'})).series.single.colour, 0);
      expect(decode(seriesWith({'colour': '0'})).isReadable, isTrue);

      final chart = decode(
        payloadWith({
          'source': {'type': 'notes', 'ids': <String>[], 'monthFirst': 1},
        }),
      );
      expect(chart.isReadable, isTrue);
      expect((chart.source as NotesChartSource).dates, isNull);
    });

    test('a blank id is dropped', () {
      final chart = decode(
        payloadWith({
          'source': {
            'type': 'notes',
            'ids': ['n1', '', 'n2'],
          },
        }),
      );
      expect(chart.isReadable, isTrue);
      expect((chart.source as NotesChartSource).noteIds, ['n1', 'n2']);
    });

    test('ids that are all blank are a chart asking for a note', () {
      final chart = decode(
        payloadWith({
          'source': {
            'type': 'notes',
            'ids': [''],
          },
        }),
      );
      expect(chart.isReadable, isTrue);
      expect((chart.source as NotesChartSource).noteIds, isEmpty);
    });

    test('duplicate ids are read once, keeping the first\'s place', () {
      final chart = decode(
        payloadWith({
          'source': {
            'type': 'notes',
            'ids': ['n2', 'n1', 'n2'],
          },
        }),
      );
      expect(chart.isReadable, isTrue);
      expect((chart.source as NotesChartSource).noteIds, ['n2', 'n1']);
    });

    test('duplicates count once against the notes limit', () {
      final chart = decode(
        payloadWith({
          'source': {
            'type': 'notes',
            'ids': [for (var i = 0; i < ChartLimits.maxNotes; i++) 'n$i', 'n0'],
          },
        }),
      );
      expect(chart.isReadable, isTrue);
      expect(
        (chart.source as NotesChartSource).noteIds,
        hasLength(ChartLimits.maxNotes),
      );
    });

    test('no ids at all is a readable chart', () {
      final chart = decode(
        payloadWith({
          'source': {'type': 'notes', 'ids': <String>[]},
        }),
      );
      expect(chart.isReadable, isTrue);
      expect((chart.source as NotesChartSource).noteIds, isEmpty);
    });

    test(
      'an absent average, name, goal, dates and skip take their defaults',
      () {
        final chart = decode(
          jsonEncode({
            'v': 1,
            'kind': 'line',
            'source': {'type': 'notes'},
            'series': [
              {'mode': 'label', 'key': 'kg', 'fold': 'last'},
            ],
          }),
        );
        expect(chart.isReadable, isTrue);
        expect(chart.average, isFalse);
        expect(chart.range, SavedChart.defaultRange);
        expect((chart.source as NotesChartSource).dates, isNull);
        expect(chart.series.single.skip, isEmpty);
        expect(chart.series.single.name, '');
        expect(chart.series.single.goal, isNull);
        expect(chart.series.single.colour, 0);
      },
    );

    test('an unknown key is ignored', () {
      final chart = decode(payloadWith({'notes': 'a later field'}));
      expect(chart.isReadable, isTrue);
      expect(chart.series, hasLength(1));
    });
  });

  group('a date format and the phrases left out (§11, BZ and BW)', () {
    NotesChartSource sourceOf(Map<String, Object?> source) =>
        decode(
              payloadWith({
                'source': {'type': 'notes', 'ids': <String>[], ...source},
              }),
            ).source
            as NotesChartSource;

    test('an older payload that read month first reads MM/dd/yyyy', () {
      expect(sourceOf({'monthFirst': true}).dates, 'MM/dd/yyyy');
    });

    test('an older payload that read day first reads "Any date"', () {
      expect(sourceOf({'monthFirst': false}).dates, isNull);
      expect(sourceOf({}).dates, isNull);
    });

    test('a stored format wins over an older monthFirst beside it', () {
      expect(
        sourceOf({'monthFirst': true, 'dates': 'yyyy-MM-dd'}).dates,
        'yyyy-MM-dd',
      );
    });

    test('monthFirst is no longer written, and a month-first chart '
        'round-trips as its format', () {
      final legacy = decode(
        payloadWith({
          'source': {
            'type': 'notes',
            'ids': ['n1'],
            'monthFirst': true,
          },
        }),
      );
      final json = jsonDecode(legacy.encodePayload()) as Map<String, dynamic>;
      expect(json['source'], {
        'type': 'notes',
        'ids': ['n1'],
        'dates': 'MM/dd/yyyy',
      });
      expect(roundTrip(legacy), legacy);
    });

    test('every premade format and a custom one round-trip', () {
      for (final format in [...NoteChartDateFormat.premade, 'dd-MM-yyyy']) {
        final chart = full.copyWith(
          source: NotesChartSource(noteIds: const ['n1'], dates: format),
        );
        expect(roundTrip(chart), chart, reason: format);
      }
    });

    for (final (what, dates) in [
      ('a format that does not compile', 'dd.MM'),
      ('an empty format', ''),
      ('a format with an unknown letter', 'dd.MM.yyyy HH'),
      ('a format that is not a string', 1),
    ]) {
      test('$what makes the chart unreadable, never "Any date"', () {
        final chart = decode(
          payloadWith({
            'source': {'type': 'notes', 'ids': <String>[], 'dates': dates},
          }),
        );
        expect(chart.isReadable, isFalse, reason: '$dates');
      });
    }

    test('a skip that is no list reads as none', () {
      for (final skip in ['goal', 3, true, <String, Object?>{}]) {
        final chart = decode(seriesWith({'skip': skip}));
        expect(chart.isReadable, isTrue, reason: '$skip');
        expect(chart.series.single.skip, isEmpty, reason: '$skip');
      }
    });

    test('phrases are trimmed, blanks and non-strings dropped, and capped', () {
      final chart = decode(
        seriesWith({
          'skip': [
            '  goal ',
            '',
            '   ',
            7,
            null,
            for (var i = 0; i < ChartLimits.maxSkipPhrases; i++) 'p$i',
          ],
        }),
      );
      expect(chart.isReadable, isTrue);
      expect(chart.series.single.skip, [
        'goal',
        for (var i = 0; i < ChartLimits.maxSkipPhrases - 1; i++) 'p$i',
      ]);
    });

    test('a format is held as it compiles, so a padded one equals the '
        'premade it is', () {
      final source = sourceOf({'dates': ' dd.MM.yyyy '});
      expect(source.dates, 'dd.MM.yyyy');
      final chart = full.copyWith(
        source: NotesChartSource(noteIds: const ['n1'], dates: source.dates),
      );
      expect(roundTrip(chart), chart);
    });

    test('a phrase that repeats an earlier one, folded as the reader folds '
        'it, is dropped before the cap', () {
      final chart = decode(
        seriesWith({
          'skip': [
            'warm',
            'Warm',
            'goal',
            ' wärm ',
            'WARM',
            for (var i = 0; i < ChartLimits.maxSkipPhrases - 2; i++) 'p$i',
          ],
        }),
      );
      expect(chart.series.single.skip, [
        'warm',
        'goal',
        for (var i = 0; i < ChartLimits.maxSkipPhrases - 2; i++) 'p$i',
      ]);
      expect(roundTrip(chart), chart);
    });

    test('dates and skip are part of equality and of copyWith', () {
      const source = NotesChartSource(noteIds: ['n1']);
      expect(source.copyWith(dates: 'dd.MM.yy'), isNot(source));
      expect(
        source.copyWith(dates: 'dd.MM.yy').copyWith(clearDates: true),
        source,
      );
      expect(source.copyWith(noteIds: ['n2']).dates, isNull);
      expect(
        const NotesChartSource(dates: 'dd.MM.yy').copyWith(noteIds: ['n2']),
        const NotesChartSource(noteIds: ['n2'], dates: 'dd.MM.yy'),
      );
      const series = ChartSeries(key: 'kg');
      expect(series.copyWith(skip: ['goal']), isNot(series));
      expect(series.copyWith(skip: ['goal']).copyWith(goal: 3).skip, ['goal']);
    });
  });

  group('what a chart made by a newer version does', () {
    final unreadable = decode('not json');

    test('keeps isReadable false through a copyWith', () {
      final renamed = unreadable.copyWith(name: 'Renamed', sortOrder: 9);
      expect(renamed.isReadable, isFalse);
      expect(renamed.name, 'Renamed');
      expect(renamed.sortOrder, 9);
    });

    test('is never encoded back over the stored blob', () {
      expect(unreadable.encodePayload, throwsStateError);
      expect(
        unreadable.copyWith(name: 'Renamed').encodePayload,
        throwsStateError,
      );
      expect(full.encodePayload, returnsNormally);
    });
  });

  group('what the encode side asserts', () {
    test('a chart without a series', () {
      expect(
        full.copyWith(series: const []).encodePayload,
        throwsA(isA<AssertionError>()),
      );
    });

    test('more series than the limit', () {
      expect(
        full
            .copyWith(
              series: [
                for (var i = 0; i <= ChartLimits.maxSeries; i++)
                  const ChartSeries(key: 'kg'),
              ],
            )
            .encodePayload,
        throwsA(isA<AssertionError>()),
      );
    });

    test('more notes than the limit, duplicates counted once', () {
      expect(
        full
            .copyWith(
              source: NotesChartSource(
                noteIds: [
                  for (var i = 0; i <= ChartLimits.maxNotes; i++) 'n$i',
                ],
              ),
            )
            .encodePayload,
        throwsA(isA<AssertionError>()),
      );
      expect(
        full
            .copyWith(
              source: NotesChartSource(
                noteIds: [
                  for (var i = 0; i < ChartLimits.maxNotes; i++) 'n$i',
                  'n0',
                ],
              ),
            )
            .encodePayload,
        returnsNormally,
      );
    });
  });

  group('what the encode side cleans up', () {
    ChartSeries only(SavedChart chart) => chart.series.single;

    SavedChart withSeries(ChartSeries series) =>
        full.copyWith(series: [series]);

    test('a goal that is not finite is left out', () {
      final chart = withSeries(
        full.series.first.copyWith(goal: double.infinity),
      );
      final json = jsonDecode(chart.encodePayload()) as Map<String, dynamic>;
      expect(json['series'][0].containsKey('goal'), isFalse);
      expect(only(roundTrip(chart)).goal, isNull);
    });

    test('a colour outside the palette is written as the slot it reads', () {
      final chart = withSeries(full.series.first.copyWith(colour: 5));
      final json = jsonDecode(chart.encodePayload()) as Map<String, dynamic>;
      expect(json['series'][0]['colour'], 1);
      expect(only(roundTrip(chart)).colour, 1);
    });
  });

  group('what this build does not read is kept (§16 DN)', () {
    const seriesTail =
        '"series":[{"name":"W","mode":"label","key":"kg","fold":"last",'
        '"colour":0';

    test('an unknown key at each level round-trips byte for byte', () {
      const stored =
          '{"v":1,"kind":"line","source":{"type":"notes","ids":["n1"],'
          '"tag":"x"},"range":"y1","average":true,$seriesTail,'
          '"unit":{"a":[1,2]}}],"stack":true,"z":null}';
      final chart = decode(stored);
      expect(chart.isReadable, isTrue);
      expect(chart.unread, {'stack': true, 'z': null});
      expect((chart.source as NotesChartSource).unread, {'tag': 'x'});
      expect(chart.series.single.unread, {
        'unit': {
          'a': [1, 2],
        },
      });
      expect(chart.encodePayload(), stored);
      expect(roundTrip(chart), chart);
    });

    test('an unknown key is written after this build\'s own, in stored '
        'order', () {
      final chart = decode(
        '{"b":1,"v":1,"kind":"line","source":{"tag":"x","type":"notes",'
        '"ids":[]},"a":2,"range":"y1","average":false,$seriesTail}]}',
      );
      expect(
        chart.encodePayload(),
        '{"v":1,"kind":"line","source":{"type":"notes","ids":[],"tag":"x"},'
        '"range":"y1","average":false,$seriesTail}],"b":1,"a":2}',
      );
    });

    test('a later this build has no name for is kept while After today is '
        'left as it read', () {
      final chart = decode(payloadWith({'later': 'faded'}));
      expect(chart.later, ChartLater.apart);
      expect(chart.unread, {'later': 'faded'});
      final json = jsonDecode(chart.encodePayload()) as Map<String, dynamic>;
      expect(json['later'], 'faded');
      expect(roundTrip(chart), chart);

      final edited = chart.copyWith(later: ChartLater.hidden);
      final written =
          jsonDecode(edited.encodePayload()) as Map<String, dynamic>;
      expect(written['later'], 'hidden');
      expect(roundTrip(edited).unread, isEmpty);
    });

    test('a range this build has no name for is kept in its place while '
        'Opens on is left as it read', () {
      const stored =
          '{"v":1,"kind":"line","source":{"type":"notes","ids":["n1"]},'
          '"range":"rolling7","average":true,$seriesTail}]}';
      final chart = decode(stored);
      expect(chart.range, SavedChart.defaultRange);
      expect(chart.span, isNull);
      expect(chart.unread, {'range': 'rolling7'});
      expect(chart.encodePayload(), stored);

      final preset = chart.copyWith(range: ChartRange.y1);
      expect(preset.encodePayload(), contains('"range":"y1","average"'));
      expect(roundTrip(preset).unread, isEmpty);

      final window = chart.copyWith(
        span: const ChartSpan(firstDay: 20000, lastDay: 20010),
      );
      final json = jsonDecode(window.encodePayload()) as Map<String, dynamic>;
      expect(json['range'], 'custom');
      expect(json.containsKey('from'), isTrue);
      expect(roundTrip(window).unread, isEmpty);
    });

    test('a view of the wrong type, monthFirst and stray days beside a '
        'preset are not kept', () {
      expect(decode(payloadWith({'later': 3})).unread, isEmpty);
      expect(decode(payloadWith({'range': 5})).unread, isEmpty);
      expect(
        decode(payloadWith({'range': 'custom', 'from': 'x'})).unread,
        isEmpty,
      );
      expect(
        decode(
          payloadWith({
            'range': 'y1',
            'from': '2026-01-01',
            'to': '2026-02-01',
          }),
        ).unread,
        isEmpty,
      );
      final source = decode(payloadWith()).source as NotesChartSource;
      expect(source.unread, isEmpty, reason: 'monthFirst is read');
    });

    test('nothing unread is today\'s bytes, and empty at every level', () {
      final chart = roundTrip(full);
      expect(chart.unread, isEmpty);
      expect((chart.source as NotesChartSource).unread, isEmpty);
      expect(chart.series.every((s) => s.unread.isEmpty), isTrue);
      expect(chart.encodePayload(), full.encodePayload());
    });

    test('is part of equality, carried by each copyWith and unmodifiable', () {
      final chart = decode(
        '{"v":1,"kind":"line","source":{"type":"notes","ids":[],"t":1},'
        '"range":"y1","average":false,$seriesTail,"u":1}],"s":1}',
      );
      final bare = SavedChart(
        id: chart.id,
        name: chart.name,
        source: chart.source,
        range: chart.range,
        series: chart.series,
        sortOrder: chart.sortOrder,
        createdAt: chart.createdAt,
      );
      expect(chart, isNot(bare));
      expect(chart.copyWith(name: 'x').unread, chart.unread);
      final source = chart.source as NotesChartSource;
      expect(source.copyWith(noteIds: ['n1']).unread, source.unread);
      final series = chart.series.single;
      expect(series.copyWith(key: 'lb').unread, series.unread);
      expect(series, isNot(ChartSeries(name: 'W', key: 'kg')));
      expect(() => chart.unread['s'] = 2, throwsUnsupportedError);
    });

    test('a nested map or list kept is unmodifiable too', () {
      final chart = decode(
        '{"v":1,"kind":"line","source":{"type":"notes","ids":[],'
        '"t":{"a":[1]}},"range":"y1","average":false,$seriesTail,'
        '"u":[{"b":2}]}],"s":{"c":[3]}}',
      );
      final top = chart.unread['s'] as Map;
      expect(() => top['d'] = 4, throwsUnsupportedError);
      expect(() => (top['c'] as List).add(4), throwsUnsupportedError);
      final source = (chart.source as NotesChartSource).unread['t'] as Map;
      expect(() => (source['a'] as List)[0] = 2, throwsUnsupportedError);
      final series = chart.series.single.unread['u'] as List;
      expect(() => series.add(1), throwsUnsupportedError);
      expect(() => (series[0] as Map)['b'] = 3, throwsUnsupportedError);
      expect(roundTrip(chart), chart);
    });

    group('a number too large for a double is not kept, and costs only '
        'its own entry', () {
      final levels = {
        'at the top level': (String n) =>
            '{"v":1,"kind":"line","source":{"type":"notes","ids":[]},'
            '"range":"y1","average":false,$seriesTail}],"x":$n,"k":1}',
        'in the source': (String n) =>
            '{"v":1,"kind":"line","source":{"type":"notes","ids":[],'
            '"x":{"m":[$n]},"k":1},"range":"y1","average":false,'
            '$seriesTail}]}',
        'in a series': (String n) =>
            '{"v":1,"kind":"line","source":{"type":"notes","ids":[]},'
            '"range":"y1","average":false,$seriesTail,"x":[{"m":$n}],'
            '"k":1}]}',
      };
      for (final MapEntry(key: level, value: payload) in levels.entries) {
        for (final n in ['1e400', '-1e400']) {
          test('$n $level', () {
            final chart = decode(payload(n));
            expect(chart.isReadable, isTrue);
            final unread = [
              chart.unread,
              (chart.source as NotesChartSource).unread,
              chart.series.single.unread,
            ];
            expect(unread.where((u) => u.containsKey('x')), isEmpty);
            expect(unread.where((u) => u.containsKey('k')), hasLength(1));
            final written = chart.encodePayload();
            expect(written, contains('"k":1'));
            expect(written, isNot(contains('"x"')));
          });
        }
      }
    });

    test('a range this build has no name for keeps its from and to, and '
        'loses all three once Opens on is edited here', () {
      const stored =
          '{"v":1,"kind":"line","source":{"type":"notes","ids":["n1"]},'
          '"range":"since","from":"2026-01-01","to":5,"average":true,'
          '$seriesTail}],"k":1}';
      final chart = decode(stored);
      expect(chart.range, SavedChart.defaultRange);
      expect(chart.unread, {
        'range': 'since',
        'from': '2026-01-01',
        'to': 5,
        'k': 1,
      });
      expect(chart.encodePayload(), stored);
      expect(roundTrip(chart), chart);

      // Written in this build's place for them, whatever order they came in.
      expect(
        decode(
          '{"from":"2026-01-01","v":1,"kind":"line","source":{"type":"notes",'
          '"ids":["n1"]},"range":"since","average":true,$seriesTail}]}',
        ).encodePayload(),
        contains('"range":"since","from":"2026-01-01","average"'),
      );

      for (final edited in [
        chart.copyWith(range: ChartRange.y1),
        chart.copyWith(range: ChartRange.y1).landOn(chart, from: chart),
        chart
            .copyWith(span: const ChartSpan(firstDay: 20000, lastDay: 20010))
            .landOn(chart, from: chart),
      ]) {
        final json = jsonDecode(edited.encodePayload()) as Map<String, dynamic>;
        expect(json['range'], isNot('since'));
        expect(json['to'], isNot(5));
        expect(json['k'], 1);
        expect(roundTrip(edited).unread, {'k': 1});
      }
    });
  });

  group('a save lands on the chart as stored (§16 DM)', () {
    ChartSeries value(String key) => ChartSeries(key: key);

    // Every field away from its default, so a kept field that landOn
    // silently defaults fails the guard — `isReadable` too, which no
    // equality sees.
    final stored = SavedChart(
      id: 'g1',
      name: 'Remote',
      kind: ChartKind.bar,
      source: const NotesChartSource(
        noteIds: ['r1'],
        dates: 'dd.MM.yyyy',
        unread: {'tag': 'remote'},
      ),
      range: ChartRange.custom,
      span: const ChartSpan(firstDay: 19000, lastDay: 19010),
      average: true,
      averageDays: 30,
      later: ChartLater.hidden,
      bucket: ChartBucket.week,
      series: [value('remote')],
      lines: const [ChartReferenceLine(name: 'Remote', at: 1)],
      stats: const {ChartStat.mean},
      sortOrder: 2,
      createdAt: DateTime(2025),
      unread: const {'stack': true},
      isReadable: false,
    );
    final opened = SavedChart(
      id: 'g1',
      name: 'Opened',
      kind: ChartKind.bar,
      source: const NotesChartSource(noteIds: ['o1']),
      range: ChartRange.m6,
      average: true,
      averageDays: 14,
      later: ChartLater.apart,
      bucket: ChartBucket.day,
      series: [value('opened')],
      lines: const [ChartReferenceLine(name: 'Opened', at: 2)],
      stats: const {ChartStat.median, ChartStat.extremes},
      sortOrder: 5,
      createdAt: DateTime(2026),
    );
    const span = ChartSpan(firstDay: 20000, lastDay: 20030);
    final changed = SavedChart(
      id: 'g1',
      name: 'Mine',
      kind: ChartKind.line,
      source: const NotesChartSource(
        noteIds: ['m1', 'm2'],
        dates: 'MM/dd/yyyy',
      ),
      range: ChartRange.y1,
      average: false,
      averageDays: 21,
      later: ChartLater.alike,
      bucket: ChartBucket.month,
      series: [value('mine'), value('more')],
      lines: const [
        ChartReferenceLine(name: 'Mine', at: 3),
        ChartReferenceLine(at: 4),
      ],
      stats: const {ChartStat.median},
      sortOrder: 9,
      createdAt: DateTime(2027),
    );

    // [SavedChart.props] in order. The edited units are the setup sheet's,
    // the kept fields everything it never shows.
    const fields = [
      'id',
      'name',
      'kind',
      'source',
      'range',
      'span',
      'average',
      'averageDays',
      'later',
      'bucket',
      'series',
      'lines',
      'stats',
      'sortOrder',
      'createdAt',
      'unread',
    ];
    const edited = {
      'name',
      'kind',
      'source',
      'range',
      'span',
      'average',
      'averageDays',
      'later',
      'bucket',
      'series',
      'lines',
      'stats',
    };
    const kept = {'id', 'sortOrder', 'createdAt', 'unread'};

    // [NotesChartSource.props] in order, split the same way.
    const sourceFields = ['noteIds', 'dates', 'unread'];
    const sourceEdited = {'noteIds', 'dates'};
    const sourceKept = {'unread'};

    test('every field is named, edited or kept: a field the model gains '
        'fails here until landOn puts it on one side', () {
      final defaults = SavedChart(id: '', createdAt: DateTime(1970));
      expect(
        stored.props,
        hasLength(fields.length),
        reason:
            'SavedChart gained a field: name it in landOn, edited or kept, '
            'and in these lists',
      );
      expect({...edited, ...kept}, fields.toSet());
      expect(edited.intersection(kept), isEmpty);
      for (var i = 0; i < fields.length; i++) {
        expect(
          stored.props[i],
          isNot(defaults.props[i]),
          reason: 'the store holds ${fields[i]} away from its default',
        );
        if (i == 0) continue;
        expect(
          changed.props[i],
          isNot(stored.props[i]),
          reason: '${fields[i]} tells the two sides apart',
        );
      }

      final storedSource = stored.source as NotesChartSource;
      final changedSource = changed.source as NotesChartSource;
      expect(
        storedSource.props,
        hasLength(sourceFields.length),
        reason:
            'NotesChartSource gained a field: name it in landOn, edited or '
            'kept, and in these lists',
      );
      expect({...sourceEdited, ...sourceKept}, sourceFields.toSet());
      expect(sourceEdited.intersection(sourceKept), isEmpty);
      for (var i = 0; i < sourceFields.length; i++) {
        expect(
          storedSource.props[i],
          isNot(const NotesChartSource().props[i]),
          reason: 'the store holds ${sourceFields[i]} away from its default',
        );
        expect(
          changedSource.props[i],
          isNot(storedSource.props[i]),
          reason: '${sourceFields[i]} tells the two sides apart',
        );
      }

      final landed = changed.landOn(stored, from: opened);
      for (var i = 0; i < fields.length; i++) {
        if (fields[i] == 'source') continue;
        expect(
          landed.props[i],
          edited.contains(fields[i]) ? changed.props[i] : stored.props[i],
          reason: fields[i],
        );
      }
      final landedSource = landed.source as NotesChartSource;
      for (var i = 0; i < sourceFields.length; i++) {
        expect(
          landedSource.props[i],
          sourceEdited.contains(sourceFields[i])
              ? changedSource.props[i]
              : storedSource.props[i],
          reason: 'source ${sourceFields[i]}',
        );
      }
      expect(landed.isReadable, isFalse, reason: 'isReadable is kept');

      // A draft left as it opened takes every field from the store: a
      // field landOn defaults would show here as the default.
      final untouched = opened.landOn(stored, from: opened);
      for (var i = 0; i < fields.length; i++) {
        expect(untouched.props[i], stored.props[i], reason: fields[i]);
      }
      expect((untouched.source as NotesChartSource).props, storedSource.props);
    });

    test('an untouched draft lands as the store holds it', () {
      expect(opened.landOn(stored, from: opened), stored);
    });

    test('a name the sheet only trimmed is not an edit: a pulled rename '
        'wins', () {
      // A restore keeps an archived name raw; the sheet holds it trimmed.
      final raw = opened.copyWith(name: '  Opened ');
      final landed = opened.landOn(stored, from: raw);
      expect(landed.name, stored.name);
      expect(
        opened.copyWith(name: 'Mine').landOn(stored, from: raw).name,
        'Mine',
      );
    });

    group('each unit is the draft\'s when changed, the store\'s when not', () {
      final storedSource = stored.source as NotesChartSource;
      final units = <String, (SavedChart, SavedChart)>{
        'the name': (
          opened.copyWith(name: 'Mine'),
          stored.copyWith(name: 'Mine'),
        ),
        'the kind': (
          opened.copyWith(kind: ChartKind.line),
          stored.copyWith(kind: ChartKind.line),
        ),
        'the notes': (
          opened.copyWith(source: const NotesChartSource(noteIds: ['m1'])),
          stored.copyWith(source: storedSource.copyWith(noteIds: ['m1'])),
        ),
        'the date format': (
          opened.copyWith(
            source: const NotesChartSource(
              noteIds: ['o1'],
              dates: 'yyyy-MM-dd',
            ),
          ),
          stored.copyWith(source: storedSource.copyWith(dates: 'yyyy-MM-dd')),
        ),
        'Opens on': (opened.copyWith(span: span), stored.copyWith(span: span)),
        'the average': (
          opened.copyWith(average: false),
          stored.copyWith(average: false),
        ),
        'the trend\'s days': (
          opened.copyWith(averageDays: 90),
          stored.copyWith(averageDays: 90),
        ),
        'the flat lines': (
          opened.copyWith(stats: const {}),
          stored.copyWith(stats: const {}),
        ),
        'After today': (
          opened.copyWith(later: ChartLater.alike),
          stored.copyWith(later: ChartLater.alike),
        ),
        'Group by': (
          opened.copyWith(bucket: ChartBucket.month),
          stored.copyWith(bucket: ChartBucket.month),
        ),
        'the values': (
          opened.copyWith(series: [value('mine')]),
          stored.copyWith(series: [value('mine')]),
        ),
        'the reference lines': (
          opened.copyWith(lines: const [ChartReferenceLine(at: 9)]),
          stored.copyWith(lines: const [ChartReferenceLine(at: 9)]),
        ),
      };
      for (final MapEntry(key: unit, value: (draft, expected))
          in units.entries) {
        test(unit, () {
          expect(draft.landOn(stored, from: opened), expected);
        });
      }
    });

    test('a unit changed on both sides is the draft\'s', () {
      final landed = opened
          .copyWith(name: 'Mine', series: [value('mine')])
          .landOn(stored, from: opened);
      expect(landed.name, 'Mine');
      expect(landed.series, [value('mine')]);
      expect(landed.kind, stored.kind);
    });

    test('a later this build cannot name is kept unless After today is '
        'edited here, and is then written as edited', () {
      final faded = decode(payloadWith({'later': 'faded'}));
      expect(faded.later, ChartLater.apart);

      final renamed = faded.copyWith(name: 'x').landOn(faded, from: faded);
      expect(renamed.unread, {'later': 'faded'});
      expect(renamed.encodePayload(), contains('"later":"faded"'));

      final edited = faded
          .copyWith(later: ChartLater.hidden)
          .landOn(faded, from: faded);
      expect(edited.unread, isEmpty);
      expect(edited.encodePayload(), contains('"later":"hidden"'));
    });

    test('a range this build cannot name is kept unless Opens on is edited '
        'here, and is then written as edited', () {
      final rolling = decode(payloadWith({'range': 'rolling7', 'x': 1}));

      final renamed = rolling
          .copyWith(name: 'x')
          .landOn(rolling, from: rolling);
      expect(renamed.unread, {'range': 'rolling7', 'x': 1});
      expect(renamed.encodePayload(), contains('"range":"rolling7"'));

      final edited = rolling
          .copyWith(range: ChartRange.y1)
          .landOn(rolling, from: rolling);
      expect(edited.unread, {'x': 1});
      expect(edited.encodePayload(), contains('"range":"y1"'));
    });
  });

  group('reference lines (§17.3)', () {
    test('a chart without one is written to the bytes it was before them', () {
      expect(
        full.encodePayload(),
        '{"v":1,"kind":"line","source":{"type":"notes","ids":["n1","n2"],'
        '"dates":"MM/dd/yyyy"},"range":"y1","average":true,"series":['
        '{"name":"Weight","mode":"label","key":"kg","fold":"last","goal":85,'
        '"colour":0},{"name":"","mode":"pattern","key":"(\\\\d+) reps",'
        '"fold":"total","colour":3,"skip":["warm-up","Aufwärmen"]}]}',
      );
    });

    // The record's own example, a line of each kind.
    const example =
        '{"v":1,"kind":"line","source":{"type":"notes","ids":["n1"]},'
        '"range":"m3","average":true,"series":[{"name":"Weight",'
        '"mode":"label","key":"kg","fold":"last","goal":85,"colour":0}],'
        '"lines":[{"name":"Start","at":95},{"at":-2.5},'
        '{"type":"band","name":"Healthy","from":60,"to":70}]}';
    const band = {'type': 'band', 'name': 'Healthy', 'from': 60, 'to': 70};
    const start = ChartReferenceLine(name: 'Start', at: 95);
    const unnamed = ChartReferenceLine(at: -2.5);

    /// The example with [lines], raw JSON, as its `lines`.
    String withLines(String lines) =>
        '${payloadWith().substring(0, payloadWith().length - 1)},'
        '"lines":$lines}';

    test('the record\'s example, both ways', () {
      final chart = decode(example);
      expect(chart.isReadable, isTrue);
      expect(chart.lines, [start, unnamed]);
      expect(chart.unread, {
        'lines': [band],
      });
      expect(chart.encodePayload(), example);
      expect(roundTrip(chart), chart);
      expect(() => chart.lines.add(start), throwsUnsupportedError);
      expect(
        () => (chart.unread['lines'] as List).clear(),
        throwsUnsupportedError,
      );
    });

    group('an entry this build cannot use never costs the chart:', () {
      final rows = <String, (String, List<ChartReferenceLine>, List<Object?>)>{
        'null is none': ('null', const [], const []),
        'an empty list is none': ('[]', const [], const []),
        'a number is no list': ('5', const [], const []),
        'an object is no list': ('{"at":5}', const [], const []),
        'a string is no list': ('"95"', const [], const []),
        'entries that are no object': (
          '[null,5,"95",[95],true,{"at":95}]',
          const [ChartReferenceLine(at: 95)],
          const [],
        ),
        'a type that is no string': (
          '[{"type":1,"at":5},{"type":["band"],"at":5},{"type":false}]',
          const [],
          const [],
        ),
        'a type of null is none': (
          '[{"type":null,"at":5}]',
          const [ChartReferenceLine(at: 5)],
          const [],
        ),
        'a string type is kept whole, whatever it holds': (
          '[{"type":"band","at":5,"to":{"a":[1]}},{"type":""},'
              '{"type":"level"}]',
          const [],
          const [
            {
              'type': 'band',
              'at': 5,
              'to': {
                'a': [1],
              },
            },
            {'type': ''},
            {'type': 'level'},
          ],
        ),
        'a typed entry past a double\'s reach is dropped': (
          '[{"type":"band","to":{"a":[1e400]}},{"type":"band"}]',
          const [],
          const [
            {'type': 'band'},
          ],
        ),
        'no at, or one that is no number': (
          '[{},{"name":"x"},{"at":null},{"at":"95"},{"at":[95]},{"at":true}]',
          const [],
          const [],
        ),
        'an at that is not finite or past the bound': (
          '[{"at":1e400},{"at":-1e400},{"at":1e15},{"at":-1000000000000000},'
              '{"at":999999999999999},{"at":-999999999999999.5}]',
          const [
            ChartReferenceLine(at: 999999999999999),
            ChartReferenceLine(at: -999999999999999.5),
          ],
          const [],
        ),
        'a name that is absent, null or no string is none': (
          '[{"at":1},{"name":null,"at":2},{"name":7,"at":3},'
              '{"name":["x"],"at":4}]',
          const [
            ChartReferenceLine(at: 1),
            ChartReferenceLine(at: 2),
            ChartReferenceLine(at: 3),
            ChartReferenceLine(at: 4),
          ],
          const [],
        ),
        'any other key is the line\'s own unread': (
          '[{"at":1,"colour":2,"x":{"a":1}},{"at":2,"y":1e400,"z":null}]',
          const [
            ChartReferenceLine(
              at: 1,
              unread: {
                'colour': 2,
                'x': {'a': 1},
              },
            ),
            ChartReferenceLine(at: 2, unread: {'z': null}),
          ],
          const [],
        ),
        'the smallest 64-bit integer is past the bound': (
          '[{"at":-9223372036854775808},{"at":9223372036854775807},{"at":1}]',
          const [ChartReferenceLine(at: 1)],
          const [],
        ),
        'two lines at one number are two': (
          '[{"at":5},{"at":5.0}]',
          const [ChartReferenceLine(at: 5), ChartReferenceLine(at: 5)],
          const [],
        ),
      };
      for (final MapEntry(key: what, value: (raw, lines, kept))
          in rows.entries) {
        test(what, () {
          final chart = decode(withLines(raw));
          expect(chart.isReadable, isTrue);
          expect(chart.series, decode(payloadWith()).series);
          expect(chart.lines, lines);
          expect(chart.unread, kept.isEmpty ? isEmpty : {'lines': kept});
          final written = chart.encodePayload();
          expect(
            written.contains('"lines"'),
            lines.isNotEmpty || kept.isNotEmpty,
          );
          expect(roundTrip(chart), chart);
          expect(roundTrip(chart).encodePayload(), written);
        });
      }
    });

    test('no lines key is none, and no key is written', () {
      final chart = decode(payloadWith());
      expect(chart.lines, isEmpty);
      expect(chart.unread, isEmpty);
      expect(chart.encodePayload(), isNot(contains('"lines"')));
    });

    test('a whole number is written as an int, and a line that cannot stand '
        'on the axis is left out', () {
      final chart = decode(payloadWith()).copyWith(
        lines: const [
          ChartReferenceLine(at: 95.0),
          ChartReferenceLine(at: double.nan),
          ChartReferenceLine(at: double.infinity),
          ChartReferenceLine(at: 1e15),
          ChartReferenceLine(at: -0.5),
        ],
      );
      expect(
        chart.encodePayload(),
        endsWith(',"lines":[{"at":95},{"at":-0.5}]}'),
      );
      expect(
        decode(payloadWith())
            .copyWith(lines: const [ChartReferenceLine(at: double.nan)])
            .encodePayload(),
        isNot(contains('"lines"')),
      );
    });

    test('a kept entry is written after the read ones, stable over two round '
        'trips, and before the other kept keys', () {
      final chart = decode(
        withLines('[{"type":"band","n":1},{"at":5,"c":2},{"type":"trend"}]'),
      );
      const tail =
          '"lines":[{"at":5,"c":2},{"type":"band","n":1},{"type":"trend"}]';
      final once = chart.encodePayload();
      expect(once, endsWith(',$tail}'));
      expect(roundTrip(chart), chart);
      expect(roundTrip(roundTrip(chart)).encodePayload(), once);

      final beside = decode(
        '{"stack":true,${withLines('[{"type":"band","n":1},{"at":5,"c":2},'
        '{"type":"trend"}]').substring(1)}',
      );
      expect(beside.encodePayload(), endsWith(',$tail,"stack":true}'));
      expect(roundTrip(beside), beside);
    });

    test('a line past the cap is kept whole, and read once one is '
        'removed', () {
      const seventh = {'name': 'Seventh', 'at': 7.0, 'c': 1};
      final chart = decode(
        withLines(
          '[{"at":1},{"at":2},{"at":3},{"at":4},{"at":5},{"at":6},'
          '{"name":"Seventh","at":7.0,"c":1},{"type":"band"},{"at":"x"}]',
        ),
      );
      expect(chart.lines.map((line) => line.at), [1, 2, 3, 4, 5, 6]);
      expect(chart.unread, {
        'lines': [
          seventh,
          {'type': 'band'},
        ],
      });
      expect(roundTrip(chart), chart);

      final renamed = chart.copyWith(name: 'x').landOn(chart, from: chart);
      expect(renamed.encodePayload(), chart.encodePayload());

      final removed = chart
          .copyWith(lines: chart.lines.skip(1).toList())
          .landOn(chart, from: chart);
      final read = roundTrip(removed);
      expect(read.lines.map((line) => line.at), [2, 3, 4, 5, 6, 7]);
      expect(
        read.lines.last,
        const ChartReferenceLine(name: 'Seventh', at: 7, unread: {'c': 1}),
      );
      expect(read.unread, {
        'lines': [
          {'type': 'band'},
        ],
      });
    });

    test('past the cap too, a key that cannot be written back costs itself '
        'and not the line', () {
      final chart = decode(
        withLines(
          '[{"at":1},{"at":2},{"at":3},{"at":4},{"at":5},{"at":6},'
          '{"name":"Seventh","at":7,"c":1,"x":1e400,"y":{"a":[1e400]}}]',
        ),
      );
      expect(chart.unread, {
        'lines': [
          {'name': 'Seventh', 'at': 7, 'c': 1},
        ],
      });
      expect(
        () => ((chart.unread['lines'] as List).single as Map).clear(),
        throwsUnsupportedError,
      );
      expect(roundTrip(chart), chart);
    });

    group('a save when the other phone moved the cut at the cap (EF)', () {
      String line(int n) => '{"name":"L$n","at":$n}';
      const typed = '{"type":"band"}';
      SavedChart holding(List<int> lines, [String? type]) =>
          decode(withLines('[${[...lines.map(line), ?type].join(',')}]'));
      List<ChartReferenceLine> renamed(SavedChart chart, int at) => [
        for (final one in chart.lines)
          one.at == at ? one.copyWith(name: 'Mine') : one,
      ];

      test('a line it pulled under the cap is not lost', () {
        final opened = holding([1, 2, 3, 4, 5, 6, 7], typed);
        final stored = holding([2, 3, 4, 5, 6, 7], '{"type":"trend"}');
        expect(opened.unread['lines'], hasLength(2));
        expect(stored.unread['lines'], hasLength(1));

        final landed = opened
            .copyWith(lines: renamed(opened, 2))
            .landOn(stored, from: opened);
        // L1 comes back: the lines are one unit.
        expect(
          landed.encodePayload(),
          endsWith(
            '"lines":[${line(1)},{"name":"Mine","at":2},'
            '${[3, 4, 5, 6, 7].map(line).join(',')},{"type":"trend"}]}',
          ),
        );
      });

      test('a line it pushed past the cap is not written twice', () {
        final opened = holding([1, 2, 3, 4, 5, 6]);
        final stored = holding([0, 1, 2, 3, 4, 5, 6], typed);
        expect(opened.unread, isEmpty);
        expect(stored.unread['lines'], hasLength(2));

        final landed = opened
            .copyWith(lines: renamed(opened, 1))
            .landOn(stored, from: opened);
        expect(
          landed.encodePayload(),
          endsWith(
            '"lines":[{"name":"Mine","at":1},'
            '${[2, 3, 4, 5, 6].map(line).join(',')},$typed]}',
          ),
        );
      });

      test('a draft that left the lines alone takes the stored ones, read and '
          'kept', () {
        final opened = holding([1, 2, 3, 4, 5, 6, 7], typed);
        final stored = holding([0, 1, 2, 3, 4, 5, 6], '{"type":"trend"}');
        final landed = opened
            .copyWith(name: 'x', range: ChartRange.y1)
            .landOn(stored, from: opened);
        expect(landed.lines, stored.lines);
        expect(landed.unread, stored.unread);
      });
    });

    test('an entry\'s unknown key is kept through an edit of the line', () {
      final chart = decode(withLines('[{"name":"Start","at":95,"c":2}]'));
      final edited = chart.copyWith(
        lines: [chart.lines.single.copyWith(name: 'Limit', at: 90.5)],
      );
      expect(
        edited.encodePayload(),
        endsWith(',"lines":[{"name":"Limit","at":90.5,"c":2}]}'),
      );
      expect(roundTrip(edited), edited);
    });

    test('a name past the limit is read as stored', () {
      final name = 'x' * (ChartLimits.lineNameMaxLength + 8);
      final chart = decode(withLines('[{"name":"$name","at":1}]'));
      expect(chart.lines.single.name, name);
      expect(roundTrip(chart), chart);
    });

    test('a line never moves v: 1, and 2 only beside a bucket', () {
      final chart = decode(example);
      expect(SavedChart.payloadVersion, 2);
      expect(chart.writtenVersion, 1);
      final weekly = chart.copyWith(bucket: ChartBucket.week);
      expect(weekly.writtenVersion, 2);
      expect(weekly.encodePayload(), startsWith('{"v":2,'));
      expect(roundTrip(weekly), weekly);
      expect(roundTrip(weekly).lines, [start, unnamed]);
    });

    test('lines are part of equality, and carried by copyWith', () {
      final chart = decode(example);
      expect(chart.copyWith(name: 'x').lines, chart.lines);
      expect(chart.copyWith(lines: const [start]), isNot(chart));
      expect(start, const ChartReferenceLine(name: 'Start', at: 95.0));
      expect(start, isNot(const ChartReferenceLine(at: 95)));
      expect(
        start,
        isNot(
          const ChartReferenceLine(name: 'Start', at: 95, unread: {'c': 1}),
        ),
      );
    });

    test('more lines than the limit are asserted on the encode side', () {
      final chart = decode(payloadWith()).copyWith(
        lines: [
          for (var i = 0; i <= ChartLimits.maxLines; i++)
            ChartReferenceLine(at: i),
        ],
      );
      expect(chart.encodePayload, throwsA(isA<AssertionError>()));
    });

    test('a save lands the kept entries of the stored chart, never the '
        'draft\'s', () {
      final opened = decode(withLines('[{"at":1},{"type":"old"}]'));
      final stored = decode(withLines('[{"at":2},{"type":"new"}]'));
      const kept = {
        'lines': [
          {'type': 'new'},
        ],
      };

      final left = opened.copyWith(name: 'x').landOn(stored, from: opened);
      expect(left.lines, stored.lines);
      expect(left.unread, kept);

      final changed = opened
          .copyWith(lines: const [ChartReferenceLine(at: 3)])
          .landOn(stored, from: opened);
      expect(changed.encodePayload(), endsWith('[{"at":3},{"type":"new"}]}'));

      final emptied = opened
          .copyWith(lines: const [])
          .landOn(stored, from: opened);
      expect(emptied.encodePayload(), endsWith(',"lines":[{"type":"new"}]}'));
      expect(emptied.unread, kept);
    });
  });

  group('the computed lines (§18.2)', () {
    // A chart with neither key: a pinned literal, never built from the encoder.
    const neither =
        '{"v":1,"kind":"line","source":{"type":"notes","ids":["n1"]},'
        '"range":"m3","average":true,"series":[{"name":"Weight",'
        '"mode":"label","key":"kg","fold":"last","colour":0}]}';
    const example =
        '{"v":1,"kind":"line","source":{"type":"notes","ids":["n1"]},'
        '"range":"m3","average":true,"averageDays":14,'
        '"stats":["mean","median","extremes"],"series":[{"name":"Weight",'
        '"mode":"label","key":"kg","fold":"last","colour":0}]}';

    /// [neither] with [entries], raw JSON, where this build writes its own.
    String withEntries(String entries) =>
        neither.replaceFirst('"series"', '$entries,"series"');

    test('the names are frozen', () {
      expect(ChartStat.values.map((e) => e.name), [
        'mean',
        'median',
        'extremes',
      ]);
    });

    test('a chart with neither is written to the bytes it was before '
        'them', () {
      final chart = decode(neither);
      expect(chart.averageDays, 7);
      expect(chart.stats, isEmpty);
      expect(chart.unread, isEmpty);
      expect(chart.encodePayload(), neither);
      expect(
        chart.copyWith(averageDays: 7, stats: const {}).encodePayload(),
        neither,
      );
    });

    test('the record\'s example, both ways', () {
      final chart = decode(example);
      expect(chart.isReadable, isTrue);
      expect(chart.average, isTrue);
      expect(chart.averageDays, 14);
      expect(chart.stats, ChartStat.values.toSet());
      expect(chart.unread, isEmpty);
      expect(chart.encodePayload(), example);
      expect(roundTrip(chart), chart);
      expect(() => chart.stats.clear(), throwsUnsupportedError);
    });

    test('the names are written in the enum\'s order, and the keys before '
        'After today and Group by', () {
      final chart = decode(neither).copyWith(
        averageDays: 365,
        stats: {ChartStat.extremes, ChartStat.mean},
        later: ChartLater.hidden,
        bucket: ChartBucket.week,
      );
      expect(
        chart.encodePayload(),
        contains(
          '"average":true,"averageDays":365,"stats":["mean","extremes"],'
          '"later":"hidden","bucket":"week","series":',
        ),
      );
      expect(roundTrip(chart), chart);
    });

    group('averageDays stored as', () {
      for (final (raw, read, kept) in <(String, int, Object?)>[
        ('null', 7, null),
        ('2', 2, null),
        ('7', 7, null),
        ('365', 365, null),
        ('1', 7, 1),
        ('0', 7, 0),
        ('-14', 7, -14),
        ('366', 7, 366),
        ('14.0', 7, null),
        ('14.5', 7, null),
        ('1e400', 7, null),
        ('"14"', 7, null),
        ('true', 7, null),
        ('[14]', 7, null),
        ('{"days":14}', 7, null),
      ]) {
        test('$raw reads as $read, ${kept == null ? 'nothing' : 'it'} '
            'kept', () {
          final chart = decode(withEntries('"averageDays":$raw'));
          expect(chart.isReadable, isTrue);
          expect(chart.average, isTrue);
          expect(chart.averageDays, read);
          expect(chart.unread, kept == null ? isEmpty : {'averageDays': kept});
          final json =
              jsonDecode(chart.encodePayload()) as Map<String, dynamic>;
          expect(json['averageDays'], kept ?? (read == 7 ? null : read));
          expect(json['v'], 1);
          expect(roundTrip(chart), chart);
          expect(roundTrip(chart).encodePayload(), chart.encodePayload());
        });
      }
    });

    group('stats stored as', () {
      const mean = {ChartStat.mean};
      for (final (raw, read, kept) in <(String, Set<ChartStat>, List<Object?>)>[
        ('null', const {}, const []),
        ('[]', const {}, const []),
        ('"mean"', const {}, const []),
        ('5', const {}, const []),
        ('{"mean":true}', const {}, const []),
        ('["mean"]', mean, const []),
        ('["mean","mean"]', mean, const []),
        (
          '["extremes","median"]',
          {ChartStat.median, ChartStat.extremes},
          const [],
        ),
        ('["p90","mean","Mean",""]', mean, const ['p90', 'Mean', '']),
        ('["p90"]', const {}, const ['p90']),
        ('[null,5,["mean"],{"type":"mean"},true,"mean"]', mean, const []),
      ]) {
        test('$raw reads as ${read.map((e) => e.name)}, $kept kept', () {
          final chart = decode(withEntries('"stats":$raw'));
          expect(chart.isReadable, isTrue);
          expect(chart.stats, read);
          expect(chart.unread, kept.isEmpty ? isEmpty : {'stats': kept});
          final json =
              jsonDecode(chart.encodePayload()) as Map<String, dynamic>;
          expect(
            json['stats'],
            read.isEmpty && kept.isEmpty
                ? isNull
                : [
                    for (final stat in ChartStat.values)
                      if (read.contains(stat)) stat.name,
                    ...kept,
                  ],
          );
          expect(json['v'], 1);
          expect(roundTrip(chart), chart);
          expect(roundTrip(chart).encodePayload(), chart.encodePayload());
        });
      }
    });

    test('a kept name and a kept number of days are stable over two round '
        'trips and through an edit of something else', () {
      final chart = decode(
        withEntries(
          '"averageDays":400,"stats":["p90","median"],"lines":['
          '{"type":"band"}],"stack":true',
        ),
      );
      final once = chart.encodePayload();
      expect(
        once,
        neither
            .replaceFirst('"series"', '"stats":["median","p90"],"series"')
            .replaceFirst(
              '}]}',
              '}],"lines":[{"type":"band"}],"averageDays":400,"stack":true}',
            ),
      );
      expect(roundTrip(roundTrip(chart)).encodePayload(), once);

      final edited = chart
          .copyWith(series: [chart.series.single.copyWith(goal: 85)])
          .landOn(chart, from: chart);
      expect(edited.unread, chart.unread);
      final lined = chart
          .copyWith(lines: const [ChartReferenceLine(at: 5)])
          .landOn(chart, from: chart);
      expect(lined.unread, chart.unread);
      final flat = chart
          .copyWith(stats: const {ChartStat.mean})
          .landOn(chart, from: chart);
      expect(flat.encodePayload(), contains('"stats":["mean","p90"]'));
      expect(flat.encodePayload(), contains('"averageDays":400'));
    });

    test('a number of days edited here is written as edited, the kept one '
        'gone, back at seven too', () {
      final stored = decode(withEntries('"averageDays":400'));
      expect(
        stored.copyWith(averageDays: 30).encodePayload(),
        withEntries('"averageDays":30'),
      );
      final landed = stored
          .copyWith(averageDays: 30)
          .landOn(stored, from: stored);
      expect(landed.unread, isEmpty);
      expect(landed.averageDays, 30);

      final opened = decode(withEntries('"averageDays":14'));
      final seven = opened
          .copyWith(averageDays: 7)
          .landOn(stored, from: opened);
      expect(seven.encodePayload(), neither);
    });

    test('a save lands the kept names of the stored chart, never the '
        'draft\'s', () {
      final opened = decode(withEntries('"stats":["mean","old"]'));
      final stored = decode(withEntries('"stats":["median","new"]'));

      final left = opened.copyWith(name: 'x').landOn(stored, from: opened);
      expect(left.stats, {ChartStat.median});
      expect(left.unread, stored.unread);

      final changed = opened
          .copyWith(stats: const {ChartStat.extremes})
          .landOn(stored, from: opened);
      expect(
        changed.encodePayload(),
        withEntries('"stats":["extremes","new"]'),
      );
    });

    test('the same names switched on in another order are no edit', () {
      final opened = decode(withEntries('"stats":["mean","median"]'));
      final stored = decode(withEntries('"stats":["extremes"]'));
      final draft = opened.copyWith(stats: {ChartStat.median, ChartStat.mean});
      expect(draft, opened);
      expect(draft.hashCode, opened.hashCode);
      expect(draft.landOn(stored, from: opened).stats, stored.stats);
    });

    test('are part of equality, carried by copyWith, and never move v', () {
      final chart = decode(example);
      final renamed = chart.copyWith(name: 'x');
      expect(renamed.averageDays, 14);
      expect(renamed.stats, chart.stats);
      expect(chart.copyWith(averageDays: 15), isNot(chart));
      expect(chart.copyWith(stats: const {}), isNot(chart));
      expect(SavedChart.payloadVersion, 2);
      expect(chart.writtenVersion, 1);
      expect(chart.copyWith(bucket: ChartBucket.month).writtenVersion, 2);
    });

    test('a number of days outside the bounds is asserted on the encode '
        'side', () {
      for (final days in [
        ChartLimits.averageDaysMin - 1,
        ChartLimits.averageDaysMax + 1,
      ]) {
        expect(
          decode(neither).copyWith(averageDays: days).encodePayload,
          throwsA(isA<AssertionError>()),
        );
      }
    });
  });

  group('the limits', () {
    test('a format, the phrases and a phrase (§11.2)', () {
      expect(ChartLimits.dateFormatMaxLength, 24);
      expect(ChartLimits.maxSkipPhrases, 8);
      expect(ChartLimits.skipPhraseMaxLength, 32);
    });

    test('a name is as long as a saved list\'s', () {
      expect(ChartLimits.nameMaxLength, kSavedListNameMaxLength);
    });

    test('the palette holds one slot per series', () {
      expect(ChartSeries.colourSlots, ChartLimits.maxSeries);
    });
  });
}
