import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_constants.dart';
import 'package:anta/constants/chart_limits.dart';
import 'package:anta/database/daos/sync_dao.dart';
import 'package:anta/database/database.dart';
import 'package:anta/models/chart_data.dart';
import 'package:anta/models/chart_note_entry.dart';
import 'package:anta/models/chart_preview.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/chart_data_service.dart';
import 'package:anta/utils/calendar_check_pattern.dart';
import 'package:anta/utils/note_chart_date_format.dart';

import '../database/support/db_test_support.dart';

/// The one door between a saved chart and its numbers, against the real
/// reader and the real notes over `NativeDatabase.memory()`.
///
/// Every read here runs inline: a chart's read is injected its runner so a
/// suite never reaches an `Isolate.run`, whose answer a widget test's fake
/// clock would wait for forever.
void main() {
  late AppDatabase db;
  late NoteRepository repository;
  late String folderId;
  var titles = 0;

  setUp(() async {
    db = await openTestDatabase();
    repository = NoteRepository(database: db);
    folderId = (await db.folderDao.createFolder(name: 'Training')).id;
    titles = 0;
    ChartDataService.noteReads = 0;
    ChartDataService.isolateFallbacks = 0;
  });

  tearDown(() async {
    ChartDataService.resetInstance();
    await db.close();
  });

  /// A note of [text] in the training folder; [ownerId] makes it the
  /// partner's.
  Future<String> seedNote(String text, {String? ownerId}) async {
    final note = await db.noteDao.createNote(
      folderId: folderId,
      title: 'Log ${++titles}',
      content: text,
      ownerId: ownerId,
    );
    return note.id;
  }

  ChartDataService build({
    ChartReadScheduler? scheduler,
    DateTime Function()? clock,
    Duration? debounce,
    Future<int> Function()? weekStart,
  }) => ChartDataService.forTesting(
    repository: repository,
    scheduler: scheduler,
    clock: clock ?? () => DateTime(2026, 12, 13),
    debounce: debounce,
    weekStart: weekStart,
  );

  SavedChart chartOf(
    List<String> noteIds, {
    List<ChartSeries> series = const [ChartSeries(key: 'kg')],
    String? dates,
  }) => SavedChart(
    id: 'chart-1',
    source: NotesChartSource(noteIds: noteIds, dates: dates),
    series: series,
    createdAt: DateTime(2026),
  );

  /// A chart of one series that totals each [bucket] of the notes it is
  /// handed.
  SavedChart Function(List<String> noteIds) chartOfTotals(ChartBucket bucket) =>
      (noteIds) => chartOf(
        noteIds,
        series: const [ChartSeries(key: 'kg', fold: ChartFold.total)],
      ).copyWith(bucket: bucket);

  int dayOf(int year, int month, int day) =>
      chartDayOfDate(DateTime.utc(year, month, day));

  List<double> valuesOf(ChartData data, [int series = 0]) =>
      data.series[series].reading.data.values.toList();

  List<int> daysOf(ChartData data, [int series = 0]) =>
      data.series[series].reading.data.days.toList();

  group('only on demand', () {
    test('a service with notes under it reads nothing until a chart asks', () {
      build();
      expect(ChartDataService.noteReads, 0);
    });

    test('a note change marks the notes and reads nothing itself', () async {
      final noteId = await seedNote('- [x] 13.12.2026 92.5kg');
      final service = build(debounce: const Duration(milliseconds: 20));
      await service.read(chartOf([noteId]));
      expect(ChartDataService.noteReads, 1);

      final announced = <Set<String>>[];
      service.notesChanged.listen(announced.add);
      await repository.updateNote(id: noteId, content: '13.12.2026 93kg');
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(announced, [
        {noteId},
      ]);
      expect(
        ChartDataService.noteReads,
        1,
        reason: 'the mark never reads: the page in front does',
      );
    });

    test('whether changed notes concern a chart is the service\'s answer '
        '(§16 DS)', () {
      final chart = chartOf(['a', 'b']);
      expect(ChartDataService.concerns(chart, {'b', 'z'}), isTrue);
      expect(ChartDataService.concerns(chart, {'a'}), isTrue);
      expect(ChartDataService.concerns(chart, {'z'}), isFalse);
      expect(ChartDataService.concerns(chart, const {}), isFalse);
      expect(ChartDataService.concerns(chartOf(const []), {'a'}), isFalse);
      expect(ChartDataService.noteReads, 0);
    });

    test('one burst of changes is announced once, with every note', () async {
      final first = await seedNote('13.12.2026 1kg');
      final second = await seedNote('13.12.2026 2kg');
      final service = build(debounce: const Duration(milliseconds: 30));
      final announced = <Set<String>>[];
      service.notesChanged.listen(announced.add);

      await repository.updateNote(id: first, content: '13.12.2026 3kg');
      await repository.updateNote(id: second, content: '13.12.2026 4kg');
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(announced, [
        {first, second},
      ]);
    });

    test('a move and a label move no body, so neither marks', () async {
      final noteId = await seedNote('13.12.2026 1kg');
      final service = build(debounce: const Duration(milliseconds: 20));
      final announced = <Set<String>>[];
      service.notesChanged.listen(announced.add);

      await repository.setLabel(noteId: noteId, label: ItemLabel.red);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(announced, isEmpty);
    });

    test('the wait is the ledger\'s own', () {
      expect(build().debounce, AppConstants.ledgerRefoldDebounce);
    });

    test('a reset drops the wait and says nothing after it', () async {
      final noteId = await seedNote('13.12.2026 1kg');
      final service = build(debounce: const Duration(milliseconds: 30));
      final announced = <Set<String>>[];
      var closed = false;
      service.notesChanged.listen(announced.add, onDone: () => closed = true);

      await repository.updateNote(id: noteId, content: '13.12.2026 2kg');
      service.reset();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(announced, isEmpty, reason: 'the timer went with the service');
      expect(closed, isTrue, reason: 'a listener hears the end and re-reads');
    });
  });

  group('the notes source', () {
    test('folds a day a line into the plot, per series', () async {
      final noteId = await seedNote('''
- [x] 11.12.2026 93.1kg, 8h sleep
- [x] 12.12.2026 92.8kg, 7h sleep
- [x] 13.12.2026 92.5kg, 9h sleep
''');
      final data = await build().read(
        chartOf(
          [noteId],
          series: const [
            ChartSeries(key: 'kg'),
            ChartSeries(key: 'h'),
          ],
        ),
      );

      expect(valuesOf(data), [93.1, 92.8, 92.5]);
      expect(daysOf(data), [
        dayOf(2026, 12, 11),
        dayOf(2026, 12, 12),
        dayOf(2026, 12, 13),
      ]);
      expect(valuesOf(data, 1), [8, 7, 9]);
      expect(data.notesRead, 1);
      expect(data.notesLeftOut, isEmpty);
      expect(data.today, dayOf(2026, 12, 13));
    });

    test('every series reads every note, in the chart\'s note order', () async {
      final first = await seedNote('13.12.2026 91kg');
      final second = await seedNote('13.12.2026 92kg');
      final service = build();

      final data = await service.read(chartOf([first, second]));
      expect(valuesOf(data), [
        92,
      ], reason: 'the last in the chart\'s order (K)');

      final reversed = await service.read(chartOf([second, first]));
      expect(valuesOf(reversed), [91]);
      expect(ChartDataService.noteReads, 2, reason: 'each note read once');
    });

    test('a value dated after today is kept as later and counted', () async {
      final noteId = await seedNote('''
13.12.2026 92.5kg
20.12.2026 91.0kg
''');
      final data = await build().read(chartOf([noteId]));

      expect(valuesOf(data), [92.5, 91.0]);
      expect(data.series.single.reading.data.laterFrom, 1);
      expect(data.series.single.reading.afterToday, 1);
    });

    test('the chart says what a value after today becomes (§13.6)', () async {
      final noteId = await seedNote('''
13.12.2026 92.5kg
20.12.2026 91.0kg
''');
      final service = build();
      final chart = chartOf([noteId]);

      final apart = await service.read(chart);
      expect(valuesOf(apart), [92.5, 91.0]);
      expect(apart.series.single.reading.data.laterFrom, 1);

      final alike = await service.read(chart.copyWith(later: ChartLater.alike));
      expect(valuesOf(alike), [92.5, 91.0]);
      expect(alike.series.single.reading.data.laterFrom, 2);
      expect(alike.series.single.reading.afterToday, 1);

      final hidden = await service.read(
        chart.copyWith(later: ChartLater.hidden),
      );
      expect(valuesOf(hidden), [92.5]);
      expect(hidden.series.single.reading.data.laterFrom, 1);
      expect(hidden.series.single.reading.afterToday, 1);

      expect(
        ChartDataService.noteReads,
        1,
        reason: 'a refold reads the remembered readings, never the note',
      );
    });

    test('two asks in flight under two choices are two answers', () async {
      final noteId = await seedNote('''
13.12.2026 92.5kg
20.12.2026 91.0kg
''');
      final service = build();
      final chart = chartOf([noteId]);

      final pending = [
        service.read(chart),
        service.read(chart.copyWith(later: ChartLater.hidden)),
      ];
      final answers = await Future.wait(pending);
      expect(valuesOf(answers[0]), [92.5, 91.0]);
      expect(valuesOf(answers[1]), [92.5]);
    });

    test('two asks in flight under two numbers of days for the trend are two '
        'answers (§18 FC)', () async {
      final noteId = await seedNote('''
03.12.2026 90kg
13.12.2026 100kg
''');
      final service = build();
      final chart = chartOf([noteId]);

      final answers = await Future.wait([
        service.read(chart),
        service.read(chart.copyWith(averageDays: 14)),
      ]);
      List<double> trendOf(ChartData data) =>
          data.series.single.reading.data.average;
      expect(trendOf(answers[0]), [90, 100]);
      expect(trendOf(answers[1]), [90, 95]);
    });

    group('by week or by month (§14)', () {
      // Monday the 7th, Saturday the 12th, Sunday the 13th — today.
      const text = '''
07.12.2026 1kg
12.12.2026 2kg
13.12.2026 4kg
''';
      final weekly = chartOfTotals(ChartBucket.week);

      test(
        'the calendar\'s week start reaches the fold and the data (CY)',
        () async {
          final noteId = await seedNote(text);
          final monday = await build().read(weekly([noteId]));
          expect(monday.weekStart, DateTime.monday);
          expect(daysOf(monday), [dayOf(2026, 12, 7)]);
          expect(valuesOf(monday), [7]);

          ChartDataService.resetInstance();
          var asked = 0;
          final service = build(
            weekStart: () async {
              asked++;
              return DateTime.sunday;
            },
          );
          final sunday = await service.read(weekly([noteId]));
          expect(asked, 1, reason: 'once per weekly read');
          expect(sunday.weekStart, DateTime.sunday);
          expect(daysOf(sunday), [dayOf(2026, 12, 6), dayOf(2026, 12, 13)]);
          expect(valuesOf(sunday), [3, 4]);

          for (final bucket in [ChartBucket.day, ChartBucket.month]) {
            final data = await service.read(chartOfTotals(bucket)([noteId]));
            expect(data.weekStart, DateTime.monday, reason: '$bucket');
          }
          expect(asked, 1, reason: 'a daily or monthly read never asks');
        },
      );

      test('two daily reads back to back share one pass, whatever the week '
          'start source does', () async {
        final noteId = await seedNote(text);
        final service = build(weekStart: () => Completer<int>().future);
        final daily = chartOfTotals(ChartBucket.day)([noteId]);
        final answers = await Future.wait([
          service.read(daily),
          service.read(daily),
        ]);
        expect(identical(answers[0], answers[1]), isTrue);
        expect(ChartDataService.noteReads, 1);
        expect(valuesOf(answers[0]), [1, 2, 4]);
      });

      test('a week start the settings cannot answer is Monday', () async {
        final noteId = await seedNote(text);
        final data = await build(
          weekStart: () async => throw StateError('no settings'),
        ).read(weekly([noteId]));
        expect(data.weekStart, DateTime.monday);
        expect(valuesOf(data), [7]);
      });

      test('two asks in flight under two buckets are two answers', () async {
        final noteId = await seedNote(text);
        final service = build();
        final answers = await Future.wait([
          service.read(weekly([noteId])),
          service.read(chartOfTotals(ChartBucket.day)([noteId])),
          service.read(chartOfTotals(ChartBucket.month)([noteId])),
        ]);
        expect(valuesOf(answers[0]), [7]);
        expect(valuesOf(answers[1]), [1, 2, 4]);
        expect(daysOf(answers[2]), [dayOf(2026, 12, 1)]);
      });

      test(
        'two asks in flight under two week starts are two answers',
        () async {
          final noteId = await seedNote(text);
          var start = DateTime.monday;
          final service = build(weekStart: () async => start);
          final first = service.read(weekly([noteId]));
          start = DateTime.sunday;
          final second = service.read(weekly([noteId]));
          final answers = await Future.wait([first, second]);
          expect(answers[0].weekStart, DateTime.monday);
          expect(valuesOf(answers[0]), [7]);
          expect(answers[1].weekStart, DateTime.sunday);
          expect(valuesOf(answers[1]), [3, 4]);
        },
      );

      test('a chart with no note carries the week start too', () async {
        final data = await build(
          weekStart: () async => DateTime.saturday,
        ).read(weekly(const []));
        expect(data.weekStart, DateTime.saturday);
        expect(daysOf(data), isEmpty);
      });
    });

    test(
      'a value on a line with no date is counted for the count line',
      () async {
        // Before any date of its own, so no heading slot lends it a day.
        final noteId = await seedNote('''
after the shower: 91.8kg
13.12.2026 92.5kg
''');
        final data = await build().read(chartOf([noteId]));

        expect(valuesOf(data), [92.5]);
        expect(data.series.single.linesWithoutDate, 1);
      },
    );

    test('the count line sums over every note of the series', () async {
      // Each holds one dated value and one before any date at all.
      final first = await seedNote('''
after the shower: 91.8kg
13.12.2026 92.5kg
''');
      final second = await seedNote('''
before breakfast: 93.4kg
12.12.2026 92.8kg
''');
      final data = await build().read(chartOf([first, second]));

      expect(valuesOf(data), [92.8, 92.5]);
      expect(data.series.single.linesWithoutDate, 2);
    });

    test(
      'a key the guard refuses is reported for a chart of two notes',
      () async {
        final first = await seedNote('13.12.2026 92.5kg');
        final second = await seedNote('12.12.2026 92.8kg');
        final data = await build().read(
          chartOf(
            [first, second],
            series: const [
              ChartSeries(mode: ChartSeriesMode.pattern, key: '('),
            ],
          ),
        );

        expect(valuesOf(data), isEmpty);
        expect(data.series.single.problem, CheckPatternProblem.invalid);
        expect(data.notesRead, 2, reason: 'both read, both with the same key');
      },
    );

    test('a key the guard refuses is reported, never thrown', () async {
      final noteId = await seedNote('13.12.2026 92.5kg');
      final data = await build().read(
        chartOf([noteId], series: const [ChartSeries(key: '')]),
      );

      expect(valuesOf(data), isEmpty);
      expect(data.series.single.problem, CheckPatternProblem.empty);
    });

    test('a chart with no note at all answers one empty series each', () async {
      final data = await build().read(
        chartOf(
          const [],
          series: const [
            ChartSeries(key: 'kg'),
            ChartSeries(key: 'h'),
          ],
        ),
      );

      expect(data.series, hasLength(2));
      expect(valuesOf(data), isEmpty);
      expect(data.notesRead, 0);
      expect(ChartDataService.noteReads, 0);
    });

    test('a chart this build cannot read is never read', () async {
      final noteId = await seedNote('13.12.2026 92.5kg');
      final unreadable = SavedChart.fromRow(
        id: 'chart-1',
        name: 'From the future',
        payload: '{"v":2,"series":[]}',
        createdAt: DateTime(2026),
      );
      expect(unreadable.isReadable, isFalse);

      final data = await build().read(unreadable);
      expect(data.series, isEmpty);
      expect(ChartDataService.noteReads, 0, reason: noteId);
    });
  });

  group('the notes it leaves out', () {
    test('a missing and a deleted note are "not found"', () async {
      final gone = await seedNote('13.12.2026 92.5kg');
      await repository.deleteNote(gone);
      final data = await build().read(chartOf(['nowhere', gone]));

      expect(data.notesRead, 0);
      expect(data.notesLeftOut.map((one) => one.problem), [
        ChartNoteProblem.notFound,
        ChartNoteProblem.notFound,
      ]);
      expect(valuesOf(data), isEmpty);
      expect(ChartDataService.noteReads, 0);
    });

    test('a partner\'s note is named and never read (M)', () async {
      final mine = await seedNote('13.12.2026 92.5kg');
      final theirs = await seedNote(
        '13.12.2026 70.0kg',
        ownerId: 'partner-account',
      );
      await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner-account');

      final data = await build().read(chartOf([mine, theirs]));

      expect(valuesOf(data), [92.5], reason: 'theirs is no source');
      expect(data.notesRead, 1);
      expect(data.notesLeftOut.single.noteId, theirs);
      expect(data.notesLeftOut.single.title, 'Log 2');
      expect(data.notesLeftOut.single.problem, ChartNoteProblem.fromPartner);
      expect(ChartDataService.noteReads, 1);
    });

    test('a body that cannot be loaded yet is named by its title', () async {
      final noteId = await seedNote('13.12.2026 92.5kg');
      // A chunk no decoder can read: the DAO leaves such a note out of its
      // answer rather than handing back `''`.
      await (db.update(
        db.contentChunks,
      )..where((c) => c.noteId.equals(noteId))).write(
        const ContentChunksCompanion(
          content: Value('not base64 at all'),
          isCompressed: Value(true),
        ),
      );

      final data = await build().read(chartOf([noteId]));

      expect(data.notesRead, 0);
      expect(data.notesLeftOut.single.title, 'Log 1');
      expect(data.notesLeftOut.single.problem, ChartNoteProblem.notAvailable);
      expect(valuesOf(data), isEmpty);
    });

    test('the notes left out are named in the chart\'s own order', () async {
      // The first is there with a body nothing can decode, the second is
      // gone: found in two different passes, listed as the chart names them.
      final undecodable = await seedNote('13.12.2026 92.5kg');
      await (db.update(
        db.contentChunks,
      )..where((c) => c.noteId.equals(undecodable))).write(
        const ContentChunksCompanion(
          content: Value('not base64 at all'),
          isCompressed: Value(true),
        ),
      );
      final gone = await seedNote('13.12.2026 91.0kg');
      await repository.deleteNote(gone);
      final read = await seedNote('13.12.2026 90.0kg');

      final data = await build().read(chartOf([undecodable, gone, read]));

      expect(data.notesLeftOut.map((one) => one.noteId), [undecodable, gone]);
      expect(data.notesLeftOut.map((one) => one.problem), [
        ChartNoteProblem.notAvailable,
        ChartNoteProblem.notFound,
      ]);
      expect(valuesOf(data), [90.0]);
    });
  });

  group('one pass per chart', () {
    test('two surfaces asking at once share the one read', () async {
      final noteId = await seedNote('13.12.2026 92.5kg');
      final service = build();
      final chart = chartOf([noteId]);

      final both = await Future.wait([
        service.read(chart),
        service.read(chart),
      ]);

      expect(ChartDataService.noteReads, 1);
      expect(identical(both.first, both.last), isTrue);
    });

    test('a second chart asking at once is read on its own', () async {
      final mine = await seedNote('13.12.2026 92.5kg');
      final other = await seedNote('13.12.2026 8h');
      final service = build();

      await Future.wait([
        service.read(chartOf([mine])),
        service.read(chartOf([other], series: const [ChartSeries(key: 'h')])),
      ]);

      expect(ChartDataService.noteReads, 2);
    });
  });

  group('where the read runs', () {
    /// Counts the passes handed off and the turns given back, running
    /// everything inline.
    ({ChartReadScheduler scheduler, List<int> runs, List<int> yields})
    recorder({Duration Function()? elapsed, bool failRun = false}) {
      final runs = <int>[];
      final yields = <int>[];
      return (
        runs: runs,
        yields: yields,
        scheduler: ChartReadScheduler(
          run: <R>(R Function() work) async {
            runs.add(runs.length);
            if (failRun) throw StateError('no isolate here');
            return work();
          },
          betweenSlices: () async => yields.add(yields.length),
          elapsed: elapsed ?? () => Duration.zero,
        ),
      );
    }

    test('a short label chart stays on this isolate', () async {
      final noteId = await seedNote('13.12.2026 92.5kg');
      final seams = recorder();
      final data = await build(
        scheduler: seams.scheduler,
      ).read(chartOf([noteId]));

      expect(seams.runs, isEmpty);
      expect(valuesOf(data), [92.5]);
    });

    test('a pattern series always goes off the UI isolate', () async {
      final noteId = await seedNote('13.12.2026 92.5kg');
      final seams = recorder();
      final data = await build(scheduler: seams.scheduler).read(
        chartOf(
          [noteId],
          series: const [
            ChartSeries(mode: ChartSeriesMode.pattern, key: r'(\d+\.\d+)kg'),
          ],
        ),
      );

      expect(seams.runs, hasLength(1));
      expect(valuesOf(data), [92.5]);
    });

    test('texts totalling the threshold go off the UI isolate', () async {
      final filler = 'a line of prose\n' * 4500;
      expect(filler.length, greaterThan(ChartLimits.isolateThresholdChars));
      final noteId = await seedNote('13.12.2026 92.5kg\n$filler');
      final seams = recorder();
      final data = await build(
        scheduler: seams.scheduler,
      ).read(chartOf([noteId]));

      expect(seams.runs, hasLength(1));
      expect(valuesOf(data), [92.5]);
    });

    test('several notes totalling the threshold go off together', () async {
      final filler = 'a line of prose\n' * 1000;
      expect(filler.length, lessThan(ChartLimits.isolateThresholdChars));
      final notes = [
        for (var i = 0; i < 5; i++)
          await seedNote('13.12.2026 9$i.0kg\n$filler'),
      ];
      final seams = recorder();
      final data = await build(scheduler: seams.scheduler).read(chartOf(notes));

      expect(seams.runs, hasLength(1), reason: 'five of them are 80 K');
      expect(valuesOf(data), isNotEmpty);
    });

    test('one note of a long chart, read again, still goes off', () async {
      final filler = 'a line of prose\n' * 1000;
      final notes = [
        for (var i = 0; i < 5; i++)
          await seedNote('13.12.2026 9$i.0kg\n$filler'),
      ];
      final seams = recorder();
      final service = build(scheduler: seams.scheduler);
      await service.read(chartOf(notes));

      // One note edited: four of the five are remembered, and the chart is
      // still 80 K of text.
      await repository.updateNote(
        id: notes.first,
        content: '13.12.2026 95.0kg\n$filler',
      );
      await service.read(chartOf(notes));

      expect(seams.runs, hasLength(2));
      expect(
        ChartDataService.noteReads,
        6,
        reason: 'five, then the one that changed',
      );
    });

    test(
      'a pattern chart is read on a real isolate, never on this one',
      () async {
        final noteId = await seedNote('''
11.12.2026 93.1kg
12.12.2026 92.8kg
13.12.2026 92.5kg
''');
        // The real runner: a plain test completes an `Isolate.run`, and a
        // closure that captured this service — and the database behind it —
        // could not be sent at all.
        final data =
            await ChartDataService.forTesting(
              repository: repository,
              scheduler: ChartReadScheduler(),
              clock: () => DateTime(2026, 12, 13),
            ).read(
              chartOf(
                [noteId],
                series: const [
                  ChartSeries(
                    mode: ChartSeriesMode.pattern,
                    key: r'(\d+\.\d+)kg',
                  ),
                ],
              ),
            );

        expect(valuesOf(data), [93.1, 92.8, 92.5]);
        expect(
          ChartDataService.isolateFallbacks,
          0,
          reason: 'the hand-off must not fall back to the UI isolate',
        );
      },
    );

    test('an isolate that fails is read on this isolate instead', () async {
      final noteId = await seedNote('13.12.2026 92.5kg');
      final seams = recorder(failRun: true);
      final data = await build(scheduler: seams.scheduler).read(
        chartOf(
          [noteId],
          series: const [
            ChartSeries(mode: ChartSeriesMode.pattern, key: r'(\d+\.\d+)kg'),
          ],
        ),
      );

      expect(seams.runs, hasLength(1));
      expect(ChartDataService.isolateFallbacks, 1, reason: 'counted, not hid');
      expect(valuesOf(data), [92.5], reason: 'the fallback read it whole');
    });

    test('the pass on this isolate gives the turn back by the slice', () async {
      final notes = [
        for (var i = 0; i < 3; i++) await seedNote('13.12.2026 9${i}kg'),
      ];
      var ticks = 0;
      // Every look at the clock is a slice past the budget.
      final seams = recorder(
        elapsed: () => ChartLimits.readSliceBudget * ++ticks,
      );
      final data = await build(scheduler: seams.scheduler).read(chartOf(notes));

      expect(
        seams.yields,
        hasLength(2),
        reason: 'between the notes, never after the last',
      );
      expect(valuesOf(data), isNotEmpty);
    });

    test('a note of a few very long lines under the threshold gives the '
        'turn back inside itself (§16 DP)', () async {
      // Four lines, each past a slice's characters: four slices, one note.
      final lines = [
        for (var i = 1; i <= 4; i++)
          '0$i.11.2026 8$i.5kg ${'a line of prose ' * 800}',
      ];
      final text = lines.join('\n');
      expect(text.length, lessThan(ChartLimits.isolateThresholdChars));
      for (final line in lines) {
        expect(line.length, greaterThan(ChartLimits.readSliceChars));
      }
      final noteId = await seedNote(text);
      final chart = chartOf(
        [noteId],
        series: const [
          ChartSeries(key: 'kg'),
          ChartSeries(key: 'kg', fold: ChartFold.total),
        ],
      );
      final whole = await build().read(chart);

      var ticks = 0;
      final seams = recorder(
        elapsed: () => ChartLimits.readSliceBudget * ++ticks,
      );
      final sliced = await build(scheduler: seams.scheduler).read(chart);

      expect(seams.runs, isEmpty, reason: 'under the threshold');
      expect(
        seams.yields,
        hasLength(3),
        reason: 'after each slice of the note but its last',
      );
      for (var at = 0; at < 2; at++) {
        expect(daysOf(sliced, at), daysOf(whole, at));
        expect(valuesOf(sliced, at), valuesOf(whole, at));
        expect(
          sliced.series[at].reading.sources,
          whole.series[at].reading.sources,
        );
      }
      expect(valuesOf(whole), [81.5, 82.5, 83.5, 84.5]);
    });
  });

  group('remembered by content', () {
    test('a second read of the same text reads nothing again', () async {
      final noteId = await seedNote('13.12.2026 92.5kg');
      final service = build();

      await service.read(chartOf([noteId]));
      final again = await service.read(chartOf([noteId]));

      expect(ChartDataService.noteReads, 1);
      expect(valuesOf(again), [92.5]);
    });

    test('a changed body is read again', () async {
      final noteId = await seedNote('13.12.2026 92.5kg');
      final service = build();
      await service.read(chartOf([noteId]));

      await repository.updateNote(id: noteId, content: '13.12.2026 91.0kg');
      final again = await service.read(chartOf([noteId]));

      expect(ChartDataService.noteReads, 2);
      expect(valuesOf(again), [91.0]);
    });

    test('a row stamped again over the same text is not read again', () async {
      final noteId = await seedNote('13.12.2026 92.5kg');
      final service = build();
      await service.read(chartOf([noteId]));
      final before = (await repository.getNotesByIds([noteId])).single;

      await repository.updateNote(id: noteId, title: 'Renamed');
      final after = (await repository.getNotesByIds([noteId])).single;
      expect(after.hlcTimestamp, isNot(before.hlcTimestamp));

      await service.read(chartOf([noteId]));
      expect(
        ChartDataService.noteReads,
        1,
        reason: 'the stamp moves on a rename; the text did not',
      );
    });

    test('the date format moves the key (§11, BR)', () async {
      final noteId = await seedNote('03/04/2026 92.5kg');
      final service = build();

      final dayFirst = await service.read(chartOf([noteId]));
      final monthFirst = await service.read(
        chartOf([noteId], dates: 'MM/dd/yyyy'),
      );

      expect(daysOf(dayFirst), [dayOf(2026, 4, 3)]);
      expect(daysOf(monthFirst), [dayOf(2026, 3, 4)]);
      expect(ChartDataService.noteReads, 2);

      await service.read(chartOf([noteId], dates: 'MM/dd/yyyy'));
      expect(ChartDataService.noteReads, 2, reason: 'remembered per format');
    });

    test('the phrases left out move the key (§11, BW)', () async {
      final noteId = await seedNote('12.12.2026 92.5kg\n13.12.2026 goal 90kg');
      final service = build();

      final all = await service.read(chartOf([noteId]));
      final skipped = await service.read(
        chartOf(
          [noteId],
          series: const [
            ChartSeries(key: 'kg', skip: ['goal']),
          ],
        ),
      );

      expect(valuesOf(all), [92.5, 90]);
      expect(valuesOf(skipped), [92.5]);
      expect(ChartDataService.noteReads, 2);
    });

    test('a format that does not compile reads nothing, never "Any date" '
        '(§11, BZ)', () async {
      final noteId = await seedNote('13.12.2026 92.5kg');
      final data = await build().read(chartOf([noteId], dates: 'dd.MM'));

      expect(valuesOf(data), isEmpty);
      expect(data.notesRead, 0);
      expect(ChartDataService.noteReads, 0);
    });

    test('another key is read again, another fold is not', () async {
      final noteId = await seedNote('13.12.2026 92.5kg 8h');
      final service = build();
      await service.read(chartOf([noteId]));

      await service.read(
        chartOf([noteId], series: const [ChartSeries(key: 'h')]),
      );
      expect(ChartDataService.noteReads, 2);

      final folded = await service.read(
        chartOf(
          [noteId],
          series: const [ChartSeries(key: 'kg', fold: ChartFold.highest)],
        ),
      );
      expect(
        ChartDataService.noteReads,
        2,
        reason: 'the fold is applied to the readings, never read with them',
      );
      expect(valuesOf(folded), [92.5]);
    });

    test('a database switch forgets what was read', () async {
      final noteId = await seedNote('13.12.2026 92.5kg');
      final service = build();
      await service.read(chartOf([noteId]));

      ChartDataService.resetInstance();
      expect(ChartDataService.instanceOrNull, isNull);

      await build().read(chartOf([noteId]));
      expect(ChartDataService.noteReads, 2);
    });
  });

  group('remembered per value (§16 DO)', () {
    const kg = ChartSeries(key: 'kg');
    const hours = ChartSeries(key: 'h');
    const pattern = ChartSeries(
      mode: ChartSeriesMode.pattern,
      key: r'(\d+\.\d+)kg',
    );

    test('a second value added scans nothing for the first', () async {
      final noteId = await seedNote('13.12.2026 92.5kg 8h');
      final runs = <int>[];
      final service = build(
        scheduler: ChartReadScheduler(
          run: <R>(R Function() work) async {
            runs.add(runs.length);
            return work();
          },
          betweenSlices: () async {},
          elapsed: () => Duration.zero,
        ),
      );
      await service.read(chartOf([noteId], series: const [pattern]));
      expect(runs, hasLength(1), reason: 'a pattern is read off the isolate');

      final both = await service.read(
        chartOf([noteId], series: const [pattern, hours]),
      );
      expect(
        runs,
        hasLength(1),
        reason: 'the pass reads the label alone, so it stays on this isolate',
      );
      expect(ChartDataService.noteReads, 2);
      expect(valuesOf(both, 0), [92.5]);
      expect(valuesOf(both, 1), [8]);

      await service.read(chartOf([noteId], series: const [hours, pattern]));
      expect(ChartDataService.noteReads, 2, reason: 'both remembered');
    });

    test('two values with one reader are read once and agree', () async {
      const total = ChartSeries(key: 'kg', fold: ChartFold.total);
      const text = '13.12.2026 92.5kg\n12.12.2026 93kg';
      // The pass itself, where the one reading both values share is seen.
      final reads = await ChartReadPass(
        ChartReadScheduler.inline(),
      ).read([(noteId: 'note-1', text: text)], const [kg, total], null);
      expect(
        identical(reads.single[0], reads.single[1]),
        isTrue,
        reason: 'one reading, handed to both values',
      );

      final noteId = await seedNote(text);
      final data = await build().read(
        chartOf([noteId], series: const [kg, total]),
      );
      expect(valuesOf(data, 0), valuesOf(data, 1));
    });

    test("a preview after the page's read scans nothing", () async {
      final first = await seedNote('13.12.2026 92.5kg 8h');
      final second = await seedNote('12.12.2026 92.8kg 7h');
      final service = build();
      await service.read(chartOf([first, second], series: const [kg, hours]));
      expect(ChartDataService.noteReads, 2);

      final preview = await service.preview(
        hours,
        NotesChartSource(noteIds: [first, second]),
      );
      expect(ChartDataService.noteReads, 2);
      expect((preview as ChartPreviewFound).values, 2);
    });

    test('a note remembered for every value is not scanned again', () async {
      final first = await seedNote('13.12.2026 92.5kg 8h');
      final second = await seedNote('12.12.2026 92.8kg 7h');
      final service = build();
      await service.read(chartOf([first], series: const [kg, hours]));
      await service.read(chartOf([second], series: const [kg]));
      expect(ChartDataService.noteReads, 2);

      final data = await service.read(
        chartOf([first, second], series: const [kg, hours]),
      );
      expect(
        ChartDataService.noteReads,
        3,
        reason: 'the second note, for its hours alone',
      );
      expect(valuesOf(data, 0), [92.8, 92.5]);
      expect(valuesOf(data, 1), [7, 8]);
    });

    test('a changed note is scanned again and the one kept is not', () async {
      final changed = await seedNote('13.12.2026 92.5kg 8h');
      final kept = await seedNote('12.12.2026 92.8kg 7h');
      final service = build();
      final chart = chartOf([changed, kept], series: const [kg, hours]);
      await service.read(chart);
      expect(ChartDataService.noteReads, 2);

      await repository.updateNote(id: changed, content: '13.12.2026 91kg 6h');
      final again = await service.read(chart);
      expect(
        ChartDataService.noteReads,
        3,
        reason: 'the changed note once, for both values; the other not',
      );
      expect(valuesOf(again, 0), [92.8, 91]);
      expect(valuesOf(again, 1), [7, 6]);
    });

    group('notes that miss different values', () {
      const hoursPattern = ChartSeries(
        mode: ChartSeriesMode.pattern,
        key: r'(\d+\.\d+)h',
      );

      /// Three notes read for [kg]; the third edited; [added] then asked
      /// beside it — two notes miss [added] alone, the edited one both.
      Future<ChartData> readMixed(
        ChartSeries added,
        ChartReadScheduler scheduler,
      ) async {
        final first = await seedNote('13.12.2026 92.5kg 8.5h');
        final second = await seedNote('12.12.2026 92.8kg 7.5h');
        final edited = await seedNote('11.12.2026 93kg 6.5h');
        final service = build(scheduler: scheduler);
        final notes = [first, second, edited];
        await service.read(chartOf(notes, series: const [kg]));
        expect(ChartDataService.noteReads, 3);

        await repository.updateNote(
          id: edited,
          content: '11.12.2026 93.4kg 6.25h',
        );
        final data = await service.read(chartOf(notes, series: [kg, added]));
        expect(
          ChartDataService.noteReads,
          6,
          reason: 'two notes for the added value, the edited one for both',
        );
        expect(valuesOf(data, 0), [93.4, 92.8, 92.5]);
        expect(valuesOf(data, 1), [6.25, 7.5, 8.5]);
        for (var at = 0; at < 2; at++) {
          expect(
            [
              for (final source in data.series[at].reading.sources)
                source.noteId,
            ],
            [edited, second, first],
          );
        }
        return data;
      }

      ChartReadScheduler counting(List<int> runs) => ChartReadScheduler(
        run: <R>(R Function() work) async {
          runs.add(runs.length);
          return work();
        },
        betweenSlices: () async {},
        elapsed: () => Duration.zero,
      );

      test('a heavy read makes one hop for all its passes', () async {
        final runs = <int>[];
        await readMixed(hoursPattern, counting(runs));
        expect(runs, hasLength(1), reason: 'two passes, one hop');
      });

      test('a light read reads all its passes here', () async {
        final runs = <int>[];
        await readMixed(hours, counting(runs));
        expect(runs, isEmpty);
      });
    });
  });

  group('the count of dates per format (§11, BX)', () {
    test('counts each premade format over the notes, in the sheet\'s '
        'order', () async {
      final first = await seedNote('''
13.12.2026 92.5kg
03/04/2026 92.4kg
```
14.12.2026 93kg
```''');
      final second = await seedNote('2026-12-15 92.3kg\n15.12.26 92.2kg');

      final counts = await build().dateCounts([first, second]);

      expect(counts.keys, NoteChartDateFormat.premade);
      expect(counts, {
        'dd.MM.yyyy': 1,
        'dd.MM.yy': 1,
        'dd/MM/yyyy': 1,
        'MM/dd/yyyy': 1,
        'yyyy-MM-dd': 1,
        'd MMMM yyyy': 0,
        'MMMM d, yyyy': 0,
      }, reason: 'the fenced date counts nothing; 03/04 fits two formats');
      expect(ChartDataService.noteReads, 2);
    });

    test('a partner\'s note is never read (M)', () async {
      final mine = await seedNote('13.12.2026 92.5kg');
      final theirs = await seedNote(
        '13.12.2026 70.0kg\n14.12.2026 70.1kg',
        ownerId: 'partner-account',
      );
      await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner-account');

      final counts = await build().dateCounts([mine, theirs, 'nowhere']);

      expect(counts['dd.MM.yyyy'], 1);
      expect(ChartDataService.noteReads, 1);
    });

    test('no note, no read', () async {
      final counts = await build().dateCounts(const []);
      expect(counts.values, everyElement(0));
      expect(counts, hasLength(NoteChartDateFormat.premade.length));
      expect(ChartDataService.noteReads, 0);
    });

    test('runs where a read of as much text runs', () async {
      final runs = <int>[];
      ChartReadScheduler scheduler({bool fail = false}) => ChartReadScheduler(
        run: <R>(R Function() work) async {
          runs.add(runs.length);
          if (fail) throw StateError('no isolate here');
          return work();
        },
        betweenSlices: () async {},
        elapsed: () => Duration.zero,
      );
      final short = await seedNote('13.12.2026 92.5kg');
      final long = await seedNote(
        '13.12.2026 92.5kg\n${'a line of prose\n' * 4500}',
      );

      await build(scheduler: scheduler()).dateCounts([short]);
      expect(runs, isEmpty, reason: 'a short text stays on this isolate');

      final counts = await build(scheduler: scheduler()).dateCounts([long]);
      expect(runs, hasLength(1));
      expect(counts['dd.MM.yyyy'], 1);
      expect(ChartDataService.isolateFallbacks, 0);

      final fallen = await build(
        scheduler: scheduler(fail: true),
      ).dateCounts([long]);
      expect(fallen['dd.MM.yyyy'], 1, reason: 'counted here instead');
      expect(ChartDataService.isolateFallbacks, 1);
    });
  });

  group("the setup's reads", () {
    /// A chunk no decoder can read: the note is there, its text is not.
    Future<void> breakBody(String noteId) =>
        (db.update(
          db.contentChunks,
        )..where((c) => c.noteId.equals(noteId))).write(
          const ContentChunksCompanion(
            content: Value('not base64 at all'),
            isCompressed: Value(true),
          ),
        );

    test(
      'each note is listed in the order asked, and none is scanned',
      () async {
        final found = await seedNote('13.12.2026 92.5kg');
        final theirs = await seedNote(
          '13.12.2026 70.0kg',
          ownerId: 'partner-account',
        );
        await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner-account');
        final waiting = await seedNote('12.12.2026 92.8kg');
        await breakBody(waiting);

        final entries = await build().noteEntries([
          theirs,
          found,
          'nowhere',
          waiting,
        ]);

        expect(entries, [
          ChartNoteEntry(id: theirs, state: ChartNoteState.missing),
          ChartNoteEntry(id: found, title: 'Log 1'),
          const ChartNoteEntry(id: 'nowhere', state: ChartNoteState.missing),
          ChartNoteEntry(
            id: waiting,
            title: 'Log 3',
            state: ChartNoteState.notAvailable,
          ),
        ], reason: "a partner's note is never listed by its title (M)");
        expect(ChartDataService.noteReads, 0);
      },
    );

    test('no note asked is no entry', () async {
      expect(await build().noteEntries(const []), isEmpty);
    });

    test(
      'the preview lists the five newest days and the three counts',
      () async {
        final noteId = await seedNote('''
before breakfast: 93.4kg
08.12.2026 93.0kg
09.12.2026 92.9kg
10.12.2026 92.8kg
11.12.2026 92.7kg
12.12.2026 92.6kg
13.12.2026 92.5kg
20.12.2026 91.0kg
''');
        final preview = await build().preview(
          const ChartSeries(key: 'kg'),
          NotesChartSource(noteIds: [noteId]),
        );

        expect(
          preview,
          ChartPreviewFound(
            readings: [
              for (final (day, value) in [
                (13, 92.5),
                (12, 92.6),
                (11, 92.7),
                (10, 92.8),
                (9, 92.9),
              ])
                ChartPreviewReading(day: DateTime(2026, 12, day), value: value),
            ],
            values: 6,
            undated: 1,
            afterToday: 1,
          ),
        );
      },
    );

    test('the preview reads as Dashed whatever the page chose (CT)', () async {
      const text = '''
12.12.2026 92.6kg
13.12.2026 92.5kg
20.12.2026 91.0kg
''';
      Future<ChartPreview> previewAfter(ChartLater? later) async {
        ChartDataService.resetInstance();
        final noteId = await seedNote(text);
        final service = build();
        if (later != null) {
          await service.read(chartOf([noteId]).copyWith(later: later));
        }
        return service.preview(
          const ChartSeries(key: 'kg'),
          NotesChartSource(noteIds: [noteId]),
        );
      }

      final alone = await previewAfter(null);
      expect(
        alone,
        ChartPreviewFound(
          readings: [
            ChartPreviewReading(day: DateTime(2026, 12, 13), value: 92.5),
            ChartPreviewReading(day: DateTime(2026, 12, 12), value: 92.6),
          ],
          values: 2,
          undated: 0,
          afterToday: 1,
        ),
      );
      for (final later in ChartLater.values) {
        expect(await previewAfter(later), alone, reason: later.name);
      }
    });

    test('the preview stays daily whatever the bucket (§14 DF)', () async {
      const text = '''
07.12.2026 92.9kg
12.12.2026 92.6kg
13.12.2026 92.5kg
''';
      Future<ChartPreview> previewAfter(ChartBucket? bucket) async {
        ChartDataService.resetInstance();
        final noteId = await seedNote(text);
        final service = build(weekStart: () async => DateTime.sunday);
        if (bucket != null) {
          await service.read(chartOf([noteId]).copyWith(bucket: bucket));
        }
        return service.preview(
          const ChartSeries(key: 'kg'),
          NotesChartSource(noteIds: [noteId]),
        );
      }

      final alone = await previewAfter(null);
      expect(alone, isA<ChartPreviewFound>());
      expect((alone as ChartPreviewFound).values, 3);
      expect(alone.readings, hasLength(3));
      for (final bucket in ChartBucket.values) {
        expect(await previewAfter(bucket), alone, reason: bucket.name);
      }
    });

    test('the preview counts the lines a phrase left out (L41)', () async {
      final noteId = await seedNote('''
12.12.2026 92.6kg
13.12.2026 goal 90kg
13.12.2026 92.5kg
''');
      final preview = await build().preview(
        const ChartSeries(key: 'kg', skip: ['goal']),
        NotesChartSource(noteIds: [noteId]),
      );
      expect(preview, isA<ChartPreviewFound>());
      final found = preview as ChartPreviewFound;
      expect(found.values, 2);
      expect(found.skipped, 1);
    });

    test('a key the guard refuses is the preview\'s problem', () async {
      final noteId = await seedNote('13.12.2026 92.5kg');
      final service = build();
      const refused = ChartSeries(mode: ChartSeriesMode.pattern, key: '(');

      expect(
        await service.preview(refused, NotesChartSource(noteIds: [noteId])),
        const ChartPreviewProblem(CheckPatternProblem.invalid),
      );
      expect(
        await service.preview(refused, const NotesChartSource()),
        const ChartPreviewProblem(CheckPatternProblem.invalid),
        reason: 'with no note to read, the key is still refused',
      );
    });

    test('the page opened after a preview reads no note again (AO)', () async {
      final first = await seedNote('13.12.2026 92.5kg');
      final second = await seedNote('12.12.2026 92.8kg');
      final service = build();
      final source = NotesChartSource(noteIds: [first, second]);

      await service.preview(const ChartSeries(key: 'kg'), source);
      expect(ChartDataService.noteReads, 2);

      final data = await service.read(chartOf([first, second]));
      expect(valuesOf(data), [92.8, 92.5]);
      expect(ChartDataService.noteReads, 2);
    });
  });
}
