import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/services/chart_service.dart';
import 'package:anta/utils/note_chart_reader.dart';

import '../../tool/qa/src/placeholders.dart';
import '../database/support/db_test_support.dart';

/// `tool/qa/fixtures/charts.json` and `charts_large.json` are generated once
/// and kept as text, and the charts flows assert on what the reader makes of
/// them: the Weight note's count, its newest day and value, the empty read of
/// "No numbers". A line the reader takes differently imports "successfully"
/// and leaves every flow asserting against the wrong number.
void main() {
  // A day early in a month and a year, so `{{dmy}}` writes padded days and
  // months, and the year of lines crosses New Year.
  final now = DateTime(2027, 3, 5, 10);
  final today = chartDayOfDate(DateTime.utc(2027, 3, 5));

  Map<String, dynamic> load(String name) =>
      jsonDecode(
            resolvePlaceholders(
              File('tool/qa/fixtures/$name').readAsStringSync(),
              now: now,
            ),
          )
          as Map<String, dynamic>;

  SavedChart chartOf(Map<String, dynamic> row) => SavedChart.fromRow(
    id: row['id'] as String,
    name: row['name'] as String,
    payload: row['payload'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(row['createdAtMs'] as int),
  );

  String contentOf(Map<String, dynamic> fixture, String id) =>
      (fixture['notes'] as List).cast<Map<String, dynamic>>().firstWhere(
            (n) => n['id'] == id,
          )['content']
          as String;

  group('charts.json', () {
    late Map<String, dynamic> fixture;
    late List<SavedChart> charts;

    setUp(() {
      fixture = load('charts.json');
      charts = [
        for (final row in fixture['charts'] as List)
          chartOf(row as Map<String, dynamic>),
      ];
    });

    test('its two charts are readable and name their notes', () {
      expect(
        [for (final c in charts) c.id],
        ['qa-chart-weight', 'qa-chart-measurements'],
      );
      expect(charts.every((c) => c.isReadable), isTrue);
      final [weight, measurements] = charts;
      expect(
        weight.source,
        const NotesChartSource(noteIds: ['qa-note-weight']),
      );
      expect(weight.series.single.key, 'kg');
      expect(weight.series.single.goal, 90);
      expect(weight.average, isTrue);
      expect(weight.range, ChartRange.y1);
      expect([for (final s in measurements.series) s.name], ['Chest', 'Waist']);
      expect(measurements.series.every((s) => s.goal == null), isTrue);
    });

    test('Weight reads 335 days over a year, newest today at 92.5, with '
        'its gaps', () {
      final weight = charts.first;
      final read = NoteChartReader.readOnce(
        noteId: 'qa-note-weight',
        text: contentOf(fixture, 'qa-note-weight'),
        series: weight.series,
      ).single;
      final readings = read.readings.readings;

      expect(readings, hasLength(335));
      expect(read.linesWithoutDate, 0);
      expect(readings.last.day, today);
      expect(readings.last.value, 92.5);
      expect(readings.first.day, today - 364);
      expect(
        [for (final r in readings.reversed.take(5)) r.value],
        [92.5, 92.9, 93.1, 92.8, 92.7],
      );
      final jumps = [
        for (var i = 1; i < readings.length; i++)
          readings[i].day - readings[i - 1].day,
      ];
      expect(jumps.where((j) => j == 1), hasLength(334 - 7));
      expect(jumps.where((j) => j == 2), hasLength(5));
      expect(jumps.where((j) => j == 5), hasLength(1));
      expect(jumps.where((j) => j == 22), hasLength(1));
      expect(
        contentOf(fixture, 'qa-note-weight'),
        contains('- [x] 05.03.2027 :92.5kg'),
      );
    });

    test('Measurements reads twenty days for each of its two labels', () {
      final reads = NoteChartReader.readOnce(
        noteId: 'qa-note-measurements',
        text: contentOf(fixture, 'qa-note-measurements'),
        series: charts.last.series,
      );
      for (final read in reads) {
        expect(read.readings.readings, hasLength(20));
        expect(read.readings.readings.last.day, today - 2);
      }
      expect(reads.first.readings.readings.last.value, 101);
      expect(reads.last.readings.readings.last.value, 88);
    });

    test('Targets reads three days up to today and two after it, and no '
        'chart reads it', () {
      final read = NoteChartReader.readOnce(
        noteId: 'qa-note-targets',
        text: contentOf(fixture, 'qa-note-targets'),
        series: const [ChartSeries(key: 'kg')],
      ).single;
      expect(
        [for (final r in read.readings.readings) r.day],
        [today - 20, today - 10, today, today + 5, today + 12],
      );
      expect(read.readings.readings.last.value, 92);
      expect(
        charts.any(
          (c) => (c.source as NotesChartSource).noteIds.contains(
            'qa-note-targets',
          ),
        ),
        isFalse,
      );
    });

    test('No numbers finds nothing by kg', () {
      final read = NoteChartReader.readOnce(
        noteId: 'qa-note-no-numbers',
        text: contentOf(fixture, 'qa-note-no-numbers'),
        series: const [ChartSeries(key: 'kg')],
      ).single;
      expect(read.readings.readings, isEmpty);
      expect(read.linesWithoutDate, 0);
    });

    group('restored', () {
      late AppDatabase db;
      late ChartService service;

      setUp(() async {
        ChartService.reset();
        db = await openTestDatabase();
        service = await ChartService.forTesting(db);
      });

      tearDown(() async {
        ChartService.reset();
        await db.close();
      });

      test('the charts keep their ids and order and follow their notes to '
          'the ids the restore gave them', () async {
        final skipped = await service.importData(
          fixture['charts'] as List<dynamic>,
          noteIdMap: const {
            'qa-note-weight': 'n1',
            'qa-note-measurements': 'n2',
            'qa-note-no-numbers': 'n3',
          },
        );

        expect(skipped, 0);
        expect(
          [for (final c in service.charts) c.id],
          ['qa-chart-weight', 'qa-chart-measurements'],
        );
        expect(
          [for (final c in service.charts) c.source],
          const [
            NotesChartSource(noteIds: ['n1']),
            NotesChartSource(noteIds: ['n2']),
          ],
        );
      });
    });
  });

  group('charts_large.json', () {
    late Map<String, dynamic> fixture;
    late List<SavedChart> charts;
    late String text;

    setUp(() {
      fixture = load('charts_large.json');
      charts = [
        for (final row in fixture['charts'] as List)
          chartOf(row as Map<String, dynamic>),
      ];
      text = contentOf(fixture, 'qa-note-long-log');
    });

    test('holds 300,000 characters and 400 dated values under the label '
        'chart', () {
      final chart = charts.first;
      expect(chart.id, 'qa-chart-long-log');
      expect(chart.isReadable, isTrue);
      expect(text.length, greaterThan(300000));
      final read = NoteChartReader.readOnce(
        noteId: 'qa-note-long-log',
        text: text,
        series: chart.series,
      ).single;
      expect(read.readings.readings, hasLength(400));
      expect(read.readings.readings.last.day, today);
    });

    // The device pass times this chart's open: a pattern that read fewer
    // lines than the label would time a lighter read than the one it names.
    test('its pattern chart reads the same note to the same 400 values', () {
      expect(
        [for (final c in charts) c.id],
        ['qa-chart-long-log', 'qa-chart-long-log-pattern'],
      );
      final [label, pattern] = charts;
      expect(pattern.isReadable, isTrue);
      expect(pattern.source, label.source);
      expect(pattern.series.single.mode, ChartSeriesMode.pattern);
      expect(pattern.series.single.key, r'load (\d+[.,]\d)kg');

      List<({int day, double value, int line})> readingsOf(SavedChart chart) =>
          NoteChartReader.readOnce(
            noteId: 'qa-note-long-log',
            text: text,
            series: chart.series,
          ).single.readings.readings;
      final byPattern = readingsOf(pattern);
      expect(byPattern, hasLength(readingsOf(label).length));
      expect(byPattern.last.day, today);
      expect(byPattern.last.value, 76.7);
    });
  });
}
