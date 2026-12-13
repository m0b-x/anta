import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/models/saved_chart.dart';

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
    source: const NotesChartSource(noteIds: ['n1', 'n2'], monthFirst: true),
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
      ),
    ],
    sortOrder: 7,
    createdAt: created,
  );

  group('the stored names', () {
    test('every enum keeps its frozen names in order', () {
      expect(ChartKind.values.map((e) => e.name), ['line']);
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
      ]);
    });

    test('the blob is the record\'s shape', () {
      final json = jsonDecode(full.encodePayload()) as Map<String, dynamic>;
      expect(json['v'], 1);
      expect(json['kind'], 'line');
      expect(json['source'], {
        'type': 'notes',
        'ids': ['n1', 'n2'],
        'monthFirst': true,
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
        },
      ]);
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
      for (final range in ChartRange.values) {
        expect(roundTrip(full.copyWith(range: range)).range, range);
      }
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
    refuses('a version above this build\'s', payloadWith({'v': 2}));
    refuses('a version that is not an int', payloadWith({'v': '1'}));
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
      'an empty id',
      payloadWith({
        'source': {
          'type': 'notes',
          'ids': ['n1', ''],
        },
      }),
    );
    refuses(
      'more notes than the limit',
      payloadWith({
        'source': {
          'type': 'notes',
          'ids': [for (var i = 0; i <= ChartMetrics.maxNotes; i++) 'n$i'],
        },
      }),
    );
    refuses('no series', payloadWith({'series': <Object?>[]}));
    refuses('an absent series list', payloadWith({'series': null}));
    refuses(
      'more series than the limit',
      payloadWith({
        'series': [
          for (var i = 0; i <= ChartMetrics.maxSeries; i++)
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
    refuses('a name that is not a string', seriesWith({'name': 3}));
    refuses('a goal that is not a number', seriesWith({'goal': '85'}));
    refuses('a colour that is not an int', seriesWith({'colour': '0'}));
    refuses('an average that is not a bool', payloadWith({'average': 'yes'}));
    refuses(
      'a monthFirst that is not a bool',
      payloadWith({
        'source': {'type': 'notes', 'ids': <String>[], 'monthFirst': 1},
      }),
    );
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
            'ids': [
              for (var i = 0; i < ChartMetrics.maxNotes; i++) 'n$i',
              'n0',
            ],
          },
        }),
      );
      expect(chart.isReadable, isTrue);
      expect(
        (chart.source as NotesChartSource).noteIds,
        hasLength(ChartMetrics.maxNotes),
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
      'an absent average, name, goal and monthFirst take their defaults',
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
        expect((chart.source as NotesChartSource).monthFirst, isFalse);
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

  group('the limits', () {
    test('a name is as long as a saved list\'s', () {
      expect(ChartMetrics.nameMaxLength, 60);
    });

    test('the palette holds one slot per series', () {
      expect(ChartSeries.colourSlots, ChartMetrics.maxSeries);
    });
  });
}
