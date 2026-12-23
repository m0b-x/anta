import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import '../constants/chart_metrics.dart';
import '../models/chart_note_readings.dart';
import '../models/saved_chart.dart';
import '../utils/lru_cache.dart';
import '../utils/note_chart_date_format.dart';
import '../utils/note_chart_reader.dart';

/// Where a chart's read computes and what it waits on between its slices —
/// injected so a suite reads inline, with no isolate and no timer
/// (`BodyIndexScheduler`'s shape). A widget test's fake clock never
/// completes an `Isolate.run`, so a test that reaches one hangs until the
/// cap: the surfaces pass the binding's scheduler, the suites
/// [ChartReadScheduler.inline].
class ChartReadScheduler {
  /// Runs one pass of the reader off the UI isolate.
  final Future<R> Function<R>(R Function() work) run;

  /// One turn given back between two slices of an inline pass.
  final Future<void> Function() betweenSlices;

  /// The clock a slice is measured on; only its differences are read.
  final Duration Function() elapsed;

  ChartReadScheduler({
    this.run = _runInIsolate,
    this.betweenSlices = _betweenSlices,
    Duration Function()? elapsed,
  }) : elapsed = elapsed ?? _stopwatch();

  /// Everything on the calling isolate, in one slice, with no wait: what a
  /// test reads with, and what `ChartDataService.forTesting` defaults to —
  /// which, in another library, is why this carries no `@visibleForTesting`.
  ChartReadScheduler.inline({Duration Function()? elapsed})
    : run = _runInline,
      betweenSlices = _noWait,
      elapsed = elapsed ?? _stopwatch();

  static Future<R> _runInIsolate<R>(R Function() work) => Isolate.run(work);

  static Future<R> _runInline<R>(R Function() work) async => work();

  static Future<void> _betweenSlices() => Future<void>.delayed(Duration.zero);

  static Future<void> _noWait() => Future<void>.value();

  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }
}

/// The scan of a chart's note texts and what it remembers of them (§4.6,
/// §16 DW), owned by `ChartDataService`, which folds what this answers.
///
/// **Remembered per value** (§16 DO): one entry per (note id, the text's
/// length and hash, one value's reader — its mode, key and phrases, and the
/// source's date format). A pass scans a note only for the values not
/// remembered, so a second value added reads only itself, a value's preview
/// shares the page's readings, and two values of one chart with the same
/// reader are read once. The note's `hlcTimestamp` is no part of the key: it
/// moves on a label or a move, and a merged body can arrive after its row,
/// so content is the only key that cannot lie.
class ChartReadPass {
  final ChartReadScheduler _scheduler;
  final LruCache<_ReadKey, NoteChartSeriesRead> _readings;

  ChartReadPass(this._scheduler)
    : _readings = LruCache(maxSize: ChartMetrics.readingCacheSize);

  /// How many note texts this isolate scanned, so a suite can pin a path
  /// that must not read a note; a note scanned for several values at once
  /// is one. Read through `ChartDataService.noteReads`, which the date
  /// counts add to — so not `@visibleForTesting` here.
  static int noteReads = 0;

  /// How many heavy passes the runner refused, each read on this isolate
  /// instead. Never above zero on a sound build: a closure that captures
  /// more than its inputs cannot be sent, and the suite pins this at zero
  /// so such a regression fails the gate rather than costing a frame. Read
  /// through `ChartDataService.isolateFallbacks`, as [noteReads] is.
  static int isolateFallbacks = 0;

  /// Forgets every reading: a database switch, or a service let go.
  void clear() => _readings.clear();

  /// What each of [notes] gives each of [series], read with the date format
  /// [dates]: one list per note in their order, one entry per series in its
  /// order, each reading [ChartNoteReadings.ordered].
  ///
  /// Notes missing the same values share one pass, prepared over those
  /// values alone. A pass leaves the UI isolate where it would hold a frame:
  /// when every text the chart draws from — the remembered ones included,
  /// since a chart of eight long notes is a chart of eight long notes
  /// however many of them are still read — totals
  /// [ChartMetrics.isolateThresholdChars], or when one of the values it
  /// reads is a pattern, whose cost no length bounds.
  Future<List<List<NoteChartSeriesRead>>> read(
    List<({String noteId, String text})> notes,
    List<ChartSeries> series,
    String? dates,
  ) async {
    final readers = [for (final one in series) _readerKey(one, dates)];
    // One series per reader, in the chart's order: the one a pass reads it
    // with.
    final distinct = <String, ChartSeries>{};
    for (var at = 0; at < series.length; at++) {
      distinct.putIfAbsent(readers[at], () => series[at]);
    }
    final found = [for (final _ in notes) <String, NoteChartSeriesRead>{}];
    final passes = <String, ({List<String> readers, List<int> notes})>{};
    var chars = 0;
    for (var at = 0; at < notes.length; at++) {
      final (:noteId, :text) = notes[at];
      chars += text.length;
      final missing = <String>[];
      for (final reader in distinct.keys) {
        final remembered = _readings.get(_keyOf(noteId, text, reader));
        if (remembered != null) {
          found[at][reader] = remembered;
        } else {
          missing.add(reader);
        }
      }
      if (missing.isEmpty) continue;
      passes
          .putIfAbsent(
            jsonEncode(missing),
            () => (readers: missing, notes: <int>[]),
          )
          .notes
          .add(at);
    }
    for (final pass in passes.values) {
      final reads = await _readPass(
        [for (final at in pass.notes) notes[at]],
        [for (final reader in pass.readers) distinct[reader]!],
        dates,
        chars: chars,
      );
      for (var i = 0; i < pass.notes.length; i++) {
        final at = pass.notes[i];
        final (:noteId, :text) = notes[at];
        for (var j = 0; j < pass.readers.length; j++) {
          final reader = pass.readers[j];
          found[at][reader] = reads[i][j];
          _readings.put(_keyOf(noteId, text, reader), reads[i][j]);
        }
      }
    }
    return [
      for (final one in found) [for (final reader in readers) one[reader]!],
    ];
  }

  static _ReadKey _keyOf(String noteId, String text, String reader) => (
    noteId: noteId,
    length: text.length,
    hash: text.hashCode,
    reader: reader,
  );

  /// What one value's readings are read with: its mode, its key and its
  /// phrases left out, and the source's date format. Everything else a
  /// series holds — its fold, its goal, its colour, its name — is applied
  /// after the read, so moving one re-folds and re-reads nothing.
  static String _readerKey(ChartSeries series, String? dates) =>
      jsonEncode([dates, series.mode.index, series.key, series.skip]);

  /// One pass of the reader over [texts] for [series], off the UI isolate
  /// when it is heavy ([read]).
  ///
  /// The isolate is handed plain values and builds its expressions inside —
  /// a compiled `RegExp` crosses no port. An isolate that fails falls back
  /// to the sliced pass rather than leaving the chart without its numbers;
  /// [isolateFallbacks] counts that, because reading a long text inline is
  /// exactly the stall the hand-off exists to prevent.
  Future<List<List<NoteChartSeriesRead>>> _readPass(
    List<({String noteId, String text})> texts,
    List<ChartSeries> series,
    String? dates, {
    required int chars,
  }) async {
    noteReads += texts.length;
    final heavy =
        chars >= ChartMetrics.isolateThresholdChars ||
        series.any((one) => one.mode == ChartSeriesMode.pattern);
    if (heavy) {
      try {
        return await _readOffThread(_scheduler.run, texts, series, dates);
      } catch (e, st) {
        isolateFallbacks++;
        debugPrint('[ChartReadPass] Isolate read failed: $e\n$st');
      }
    }
    return _readSliced(texts, series, dates);
  }

  /// Static and **not** `async`, so the closure [run] is handed captures the
  /// inputs alone and never this pass's owner — whose repository holds the
  /// database, which no port can send
  /// (`BodySearchIndexer`'s `_projectPage`, `ContentChunkDao`'s
  /// `_encodeOffThread`). A receiver in the closure's context would make
  /// every heavy read throw and fall back to the UI isolate.
  static Future<List<List<NoteChartSeriesRead>>> _readOffThread(
    Future<List<List<NoteChartSeriesRead>>> Function(
      List<List<NoteChartSeriesRead>> Function() work,
    )
    run,
    List<({String noteId, String text})> texts,
    List<ChartSeries> series,
    String? dates,
  ) => run(() => _readAll(texts, series, dates));

  /// [texts] read whole, in one go: the body of an isolate pass.
  static List<List<NoteChartSeriesRead>> _readAll(
    List<({String noteId, String text})> texts,
    List<ChartSeries> series,
    String? dates,
  ) {
    final scan = NoteChartReader.prepare(series, format: _formatOf(dates));
    return [
      for (final one in texts)
        _ordered(
          NoteChartReader.read(scan, noteId: one.noteId, text: one.text),
        ),
    ];
  }

  /// [texts] read on this isolate, [ChartMetrics.readSliceLines] lines at a
  /// time, giving the turn back once [ChartMetrics.readSliceBudget] has
  /// passed so a chip tapped meanwhile is handled within a frame — inside a
  /// long note too (§16 DP), never after the last line of the last note.
  Future<List<List<NoteChartSeriesRead>>> _readSliced(
    List<({String noteId, String text})> texts,
    List<ChartSeries> series,
    String? dates,
  ) async {
    final scan = NoteChartReader.prepare(series, format: _formatOf(dates));
    final reads = <List<NoteChartSeriesRead>>[];
    var since = _scheduler.elapsed();
    for (var at = 0; at < texts.length; at++) {
      final one = texts[at];
      final run = NoteChartReader.start(
        scan,
        noteId: one.noteId,
        text: one.text,
      );
      while (true) {
        final done = run.advance(ChartMetrics.readSliceLines);
        if (done && at == texts.length - 1) break;
        if (_scheduler.elapsed() - since >= ChartMetrics.readSliceBudget) {
          await _scheduler.betweenSlices();
          since = _scheduler.elapsed();
        }
        if (done) break;
      }
      reads.add(_ordered(run.finish()));
    }
    return reads;
  }

  /// [reads] with each note's readings ordered (§16 DQ), so what is
  /// remembered is ordered once per content and a fold merges it as it is.
  static List<NoteChartSeriesRead> _ordered(List<NoteChartSeriesRead> reads) =>
      [
        for (final read in reads)
          switch (read.readings.ordered()) {
            final ordered when identical(ordered, read.readings) => read,
            final ordered => NoteChartSeriesRead(
              readings: ordered,
              linesWithoutDate: read.linesWithoutDate,
              problem: read.problem,
              linesLeftOut: read.linesLeftOut,
            ),
          },
      ];

  /// [dates] compiled; the data service has already refused one that does
  /// not compile.
  static NoteChartDateFormat? _formatOf(String? dates) =>
      dates == null ? null : NoteChartDateFormat.compile(dates).format;
}

/// A remembered reading's key: the note, the content it was read from, and
/// the one value's reader it was read with.
typedef _ReadKey = ({String noteId, int length, int hash, String reader});
