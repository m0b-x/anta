import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';

import '../constants/app_constants.dart';
import '../constants/chart_metrics.dart';
import '../database/database.dart';
import '../database/database_lifecycle.dart';
import '../models/chart_data.dart';
import '../models/chart_note_entry.dart';
import '../models/chart_note_readings.dart';
import '../models/chart_preview.dart';
import '../models/chart_series_data.dart';
import '../models/saved_chart.dart';
import '../repositories/note_repository.dart';
import '../utils/calendar_check_pattern.dart';
import '../utils/lru_cache.dart';
import '../utils/note_chart_date_format.dart';
import '../utils/note_chart_reader.dart';
import 'settings_service.dart';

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
  /// test reads with.
  @visibleForTesting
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

/// The one door between a saved chart and its numbers
/// (`docs/note-charts-roadmap.md` §4.6): it switches on the chart's source
/// and answers a [ChartData] — the folded points per series, and the notes
/// it could not read.
///
/// **Only on demand.** [read] runs when a chart is the page in front or a
/// setup's preview asks, and nowhere else: nothing reads at launch, on a
/// save or on the typing path, and the Charts list reads no note at all (N).
/// [notesChanged] only *marks* a chart stale — a listener reads again when
/// its chart is in front, so a chart under the editor never re-reads a note
/// being typed.
///
/// Nothing is stored (H): the readings are remembered in memory by the
/// content they were read from, and the only copy of a note's text stays
/// `NoteRepository`'s own weighted cache.
class ChartDataService {
  static ChartDataService? _instance;

  ChartDataService._({
    required NoteRepository repository,
    required ChartReadScheduler scheduler,
    required DateTime Function() clock,
    required this.debounce,
    Future<int> Function() weekStart = _calendarWeekStart,
  }) : _repository = repository,
       _scheduler = scheduler,
       _clock = clock,
       _weekStart = weekStart,
       _readings = LruCache(maxSize: ChartMetrics.readingCacheSize);

  final NoteRepository _repository;
  final ChartReadScheduler _scheduler;
  final DateTime Function() _clock;

  /// The weekday the calendar's weeks start on, a `DateTime` weekday.
  final Future<int> Function() _weekStart;

  /// One entry per (note id, the text's length and hash, the readers' key),
  /// holding every series of that pass. The note's `hlcTimestamp` is no part
  /// of it: it moves on a label or a move, and a merged body can arrive
  /// after its row, so content is the only key that cannot lie.
  final LruCache<_ReadKey, List<NoteChartSeriesRead>> _readings;

  /// One entry per pass being read now ([_passKey]), so two surfaces asking
  /// for the same chart at once scan its notes once.
  final Map<String, Future<ChartData>> _inFlight = {};

  StreamSubscription<NoteChange>? _changeSub;
  final Set<String> _changed = {};
  Timer? _changeTimer;
  final _notesChanged = StreamController<Set<String>>.broadcast();

  /// How long after the last change the notes that moved are announced: a
  /// typing session auto-saves over and over, and the ledger's own wait is
  /// what a derived read of a note body waits here too.
  final Duration debounce;

  /// How many note texts this isolate scanned, so a suite can pin a path
  /// that must not read a note — the list (N), a launch, a save
  /// (`BodyCut.cutCount`'s trick).
  @visibleForTesting
  static int noteReads = 0;

  /// How many heavy passes the runner refused, each read on this isolate
  /// instead. Never above zero on a sound build: a closure that captures
  /// more than its inputs cannot be sent, and the suite pins this at zero
  /// so such a regression fails the gate rather than costing a frame.
  @visibleForTesting
  static int isolateFallbacks = 0;

  static Future<ChartDataService> getInstance() async {
    final existing = _instance;
    if (existing != null) return existing;
    // Nothing is awaited before the instance is published: there is no
    // half-built state to hand a concurrent caller.
    return _publish(
      ChartDataService._(
        repository: GetIt.I<NoteRepository>(),
        scheduler: ChartReadScheduler(),
        clock: DateTime.now,
        debounce: AppConstants.ledgerRefoldDebounce,
      ),
    );
  }

  /// The service over an arbitrary repository and scheduler, so a suite runs
  /// the real reader against `NativeDatabase.memory()` and reads inline.
  /// [weekStart] stands in for the calendar's setting, Monday unless given.
  /// Never use it in app code.
  @visibleForTesting
  static ChartDataService forTesting({
    required NoteRepository repository,
    ChartReadScheduler? scheduler,
    DateTime Function()? clock,
    Duration? debounce,
    Future<int> Function()? weekStart,
  }) => _publish(
    ChartDataService._(
      repository: repository,
      scheduler: scheduler ?? ChartReadScheduler.inline(),
      clock: clock ?? DateTime.now,
      debounce: debounce ?? AppConstants.ledgerRefoldDebounce,
      weekStart: weekStart ?? _monday,
    ),
  );

  static Future<int> _monday() async => DateTime.monday;

  static ChartDataService _publish(ChartDataService service) {
    _instance?.reset();
    service._changeSub = service._repository.noteChanges.listen(
      service._onNoteChange,
    );
    _instance = service;
    DatabaseLifecycle.registerResetHandler(resetInstance);
    return service;
  }

  /// The live service, or null before one was built: for a caller that must
  /// not await one into being — a page that only marks itself stale.
  static ChartDataService? get instanceOrNull => _instance;

  /// Drops the cached singleton, so readings of a closed database's notes
  /// cannot be served to the next one. Invoked by [DatabaseLifecycle].
  static void resetInstance() {
    _instance?.reset();
    _instance = null;
  }

  /// Lets this instance go: no further change is heard and nothing stays
  /// remembered.
  void reset() {
    _changeSub?.cancel();
    _changeSub = null;
    _changeTimer?.cancel();
    _changeTimer = null;
    _changed.clear();
    _readings.clear();
    _inFlight.clear();
    if (!_notesChanged.isClosed) _notesChanged.close();
  }

  /// The notes whose body a change may have moved, announced [debounce]
  /// after the last of them — once per burst, with every note of it.
  ///
  /// It marks, it never reads: a listener whose chart names one of these
  /// reads again when it is in front, and a chart that is not the page in
  /// front reads nothing at all.
  Stream<Set<String>> get notesChanged => _notesChanged.stream;

  void _onNoteChange(NoteChange change) {
    switch (change.type) {
      case NoteChangeType.created:
      case NoteChangeType.updated:
      case NoteChangeType.deleted:
        break;
      case NoteChangeType.moved:
      case NoteChangeType.labelled:
        // Neither moves a body or a title, so no chart's numbers moved.
        return;
    }
    _changed.add(change.noteId);
    _changeTimer?.cancel();
    _changeTimer = Timer(debounce, _announce);
  }

  void _announce() {
    _changeTimer = null;
    if (_changed.isEmpty || _notesChanged.isClosed) return;
    final notes = Set<String>.unmodifiable(_changed);
    _changed.clear();
    _notesChanged.add(notes);
  }

  /// [chart]'s numbers, read now: the notes it names, line by line, folded
  /// per series.
  ///
  /// Called only for the chart on the page in front or a setup's preview.
  /// An unreadable chart is never read — it has no definition this build
  /// could read (Z) — and answers as a chart with no note does.
  ///
  /// A second ask for the same pass ([_passKey]) while the first is still
  /// reading waits on that one, so the dear scan runs once — two pages on one
  /// chart, or a preview asked again before its read lands. The page and a
  /// setup's preview never share one: the preview reads under its own id
  /// ([_previewId]).
  ///
  /// Only a weekly chart asks the settings for the calendar's week start
  /// (§14 CY); every other chart reads as Monday and registers its pass
  /// with nothing awaited before it.
  Future<ChartData> read(SavedChart chart) async {
    final today = chartDayOfDate(_clock());
    final weekStart = chart.bucket == ChartBucket.week
        ? await _weekStartOrMonday()
        : DateTime.monday;
    // A format that does not compile is never read as "Any date" (BZ): a
    // decoded chart holding one is already unreadable, and a setup's
    // unsaved one reads nothing until it compiles.
    final datesUnreadable = switch (chart.source) {
      NotesChartSource(:final dates) =>
        dates != null && NoteChartDateFormat.compile(dates).format == null,
    };
    if (!chart.isReadable || chart.series.isEmpty || datesUnreadable) {
      return ChartData.unread(chart: chart, today: today, weekStart: weekStart);
    }
    // Looked up and registered with no await between them, so of two asks
    // the second finds the first's pass.
    final key = _passKey(chart, today, weekStart);
    final running = _inFlight[key];
    if (running != null) return running;
    final reading = switch (chart.source) {
      final NotesChartSource notes => _readNotes(
        chart,
        notes,
        today,
        weekStart,
      ),
    };
    _inFlight[key] = reading;
    return reading.whenComplete(() => _inFlight.remove(key));
  }

  /// The calendar's first day of the week, read once per weekly [read]
  /// (§14 CY); Monday where the settings cannot answer, so a chart still
  /// draws.
  Future<int> _weekStartOrMonday() async =>
      await currentWeekStart() ?? DateTime.monday;

  /// The calendar's first day of the week as a weekly [read] would take it
  /// now, or null where the settings cannot answer: a page holding a read
  /// asks it on coming back to the front, to tell whether its weeks moved
  /// without reading a note.
  Future<int?> currentWeekStart() async {
    try {
      return await _weekStart();
    } catch (e, st) {
      debugPrint('[ChartDataService] Week start unread: $e\n$st');
      return null;
    }
  }

  static Future<int> _calendarWeekStart() async =>
      (await (await SettingsService.getInstance()).getCalendarAppearance())
          .weekStart
          .weekday;

  /// What two asks must agree on to share one pass: the chart, the day, the
  /// readers, and everything else the answer is folded from — the notes in
  /// their order, each series' fold, what a later value becomes, the bucket
  /// and the week it starts on. The readers' key alone would hand a setup's
  /// preview, which may have added a note or changed a fold under the same
  /// id, the page's answer.
  static String _passKey(SavedChart chart, int today, int weekStart) =>
      jsonEncode([
        chart.id,
        today,
        _readersKey(chart.series, switch (chart.source) {
          NotesChartSource(:final dates) => dates,
        }),
        switch (chart.source) {
          NotesChartSource(:final noteIds) => noteIds,
        },
        [for (final one in chart.series) one.fold.index],
        chart.later.index,
        chart.bucket.index,
        weekStart,
      ]);

  /// [noteIds] as a chart's setup lists them, one entry per id in their
  /// order: found by its title, missing, or not available yet by its title.
  ///
  /// A partner's note is listed as missing, never by its title (M). It
  /// costs what deciding "available" costs a [read] — the rows, the share
  /// census and the bodies the repository loads — and scans no text, so the
  /// setup may ask on every open.
  Future<List<ChartNoteEntry>> noteEntries(List<String> noteIds) async {
    if (noteIds.isEmpty) return const [];
    final census = await _censusOf({...noteIds});
    final titles = {
      for (final one in census.readable) one.row.id: one.row.title,
    };
    return [
      for (final id in noteIds)
        switch (census.problems[id]) {
          (problem: ChartNoteProblem.notAvailable, :final title, noteId: _) =>
            ChartNoteEntry(
              id: id,
              title: title,
              state: ChartNoteState.notAvailable,
            ),
          (
            problem: ChartNoteProblem.notFound || ChartNoteProblem.fromPartner,
            title: _,
            noteId: _,
          ) =>
            ChartNoteEntry(id: id, state: ChartNoteState.missing),
          null => ChartNoteEntry(id: id, title: titles[id] ?? ''),
        },
    ];
  }

  /// What a value's sheet shows under "Found in your notes": [series] read
  /// over [source]'s notes as a chart of that one series — a daily one,
  /// whatever the chart's bucket (§14 DF), as its rows are days.
  ///
  /// Through [read], so its readings are remembered as a page's are (AO),
  /// and a page scans nothing again only when its chart reads exactly this
  /// one series over these notes: the readings are keyed by the readers of
  /// the whole series list, so a chart of several series is a scan of its
  /// own.
  Future<ChartPreview> preview(
    ChartSeries series,
    NotesChartSource source,
  ) async {
    final data = await read(
      SavedChart(
        id: _previewId,
        source: source,
        series: [series],
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      ),
    );
    final result = data.series.single;
    // With no note read the reader never compiled the key; a key it would
    // refuse is still the answer, not "Nothing found yet".
    final problem =
        result.problem ?? (data.notesRead == 0 ? _keyProblem(series) : null);
    if (problem != null) return ChartPreviewProblem(problem);
    final reading = result.reading;
    final days = reading.data.days;
    final values = reading.data.values;
    // The rows and their count keep to the days up to today (CN); the later
    // ones are the count line's "after today".
    final measured = reading.data.laterFrom;
    final oldest = math.max(0, measured - ChartMetrics.previewRows);
    return ChartPreviewFound(
      readings: List.unmodifiable([
        for (var i = measured - 1; i >= oldest; i--)
          ChartPreviewReading(day: _localDay(days[i]), value: values[i]),
      ]),
      values: measured,
      undated: result.linesWithoutDate,
      afterToday: reading.afterToday,
      skipped: result.linesLeftOut,
    );
  }

  /// The id a preview's one-series chart reads under: never a stored
  /// chart's, so its pass in flight is never handed to the page's.
  static const String _previewId = '';

  /// What compiling [series]' key alone says of it: a read of no text,
  /// which scans nothing.
  static CheckPatternProblem? _keyProblem(ChartSeries series) =>
      NoteChartReader.readOnce(
        noteId: _previewId,
        text: '',
        series: [series],
      ).single.problem;

  /// [day] as the civil day at local midnight, which the preview's rows are
  /// written from.
  static DateTime _localDay(int day) {
    final date = chartDateOfDay(day);
    return DateTime(date.year, date.month, date.day);
  }

  /// Which of [ids] there are to read at all, and whose (§4.6): the rows,
  /// the share census, then the bodies of the own notes alone. Shared by
  /// [read] and [noteEntries], so the setup and the page never disagree on
  /// what a note is, and a partner's note is judged by one test (M).
  ///
  /// [ChartNoteLeftOut]s are collected by id; a caller emits them in its
  /// own order.
  Future<_NoteCensus> _censusOf(Set<String> ids) async {
    final rows = await _repository.getNotesByIds(ids.toList(growable: false));
    final byId = {for (final row in rows) row.id: row};
    final shares = await _repository.shareCensus.read();
    final problems = <String, ChartNoteLeftOut>{};
    final own = <Note>[];
    for (final id in ids) {
      final row = byId[id];
      if (row == null) {
        problems[id] = (
          noteId: id,
          title: '',
          problem: ChartNoteProblem.notFound,
        );
      } else if (shares.isPartner(row.ownerId)) {
        // Never read, never a source (M).
        problems[id] = (
          noteId: id,
          title: row.title,
          problem: ChartNoteProblem.fromPartner,
        );
      } else {
        own.add(row);
      }
    }
    if (own.isEmpty) {
      return (
        problems: problems,
        readable: const <({Note row, String text})>[],
      );
    }

    final texts = await _repository.loadContentForNotes([
      for (final row in own) row.id,
    ]);
    final readable = <({Note row, String text})>[];
    for (final row in own) {
      final text = texts[row.id];
      if (text == null) {
        // The row is there and the body is not — a chunk that cannot be
        // decoded yet. Named by its title, never papered over with `''`,
        // which would read as a note with no values.
        problems[row.id] = (
          noteId: row.id,
          title: row.title,
          problem: ChartNoteProblem.notAvailable,
        );
        continue;
      }
      readable.add((row: row, text: text));
    }
    return (problems: problems, readable: readable);
  }

  Future<ChartData> _readNotes(
    SavedChart chart,
    NotesChartSource source,
    int today,
    int weekStart,
  ) async {
    final ids = <String>{...source.noteIds};
    if (ids.isEmpty) {
      return ChartData.unread(chart: chart, today: today, weekStart: weekStart);
    }

    final census = await _censusOf(ids);
    // Emitted in the chart's own note order, which is the order the page
    // names them in.
    final problems = census.problems;
    final readable = census.readable;
    if (readable.isEmpty) {
      return ChartData.unread(
        chart: chart,
        today: today,
        weekStart: weekStart,
        notesLeftOut: [for (final id in ids) ?problems[id]],
      );
    }

    final readers = _readersKey(chart.series, source.dates);
    final reads = <String, List<NoteChartSeriesRead>>{};
    final keys = <_ReadKey>[];
    final toRead = <({String noteId, String text})>[];
    // Every text the chart draws from, the remembered ones included: what
    // the hand-off is decided on (§4.6), since a chart of eight long notes
    // is a chart of eight long notes however many of them are still read.
    var chars = 0;
    for (final (:row, :text) in readable) {
      chars += text.length;
      final key = (
        noteId: row.id,
        length: text.length,
        hash: text.hashCode,
        readers: readers,
      );
      final remembered = _readings.get(key);
      if (remembered != null) {
        reads[row.id] = remembered;
      } else {
        keys.add(key);
        toRead.add((noteId: row.id, text: text));
      }
    }
    if (toRead.isNotEmpty) {
      final pass = await _readPass(
        toRead,
        chart.series,
        source.dates,
        chars: chars,
      );
      for (var i = 0; i < toRead.length; i++) {
        reads[toRead[i].noteId] = pass[i];
        _readings.put(keys[i], pass[i]);
      }
    }

    final series = <ChartSeriesResult>[];
    for (var at = 0; at < chart.series.length; at++) {
      final notes = <ChartNoteReadings>[];
      var linesWithoutDate = 0;
      var linesLeftOut = 0;
      CheckPatternProblem? problem;
      // In the chart's note order, which is the order a day's values fold
      // in (I, §4.5).
      for (final (:row, text: _) in readable) {
        final read = reads[row.id]?[at];
        if (read == null) continue;
        notes.add(read.readings);
        linesWithoutDate += read.linesWithoutDate;
        linesLeftOut += read.linesLeftOut;
        problem ??= read.problem;
      }
      series.add(
        ChartSeriesResult(
          reading: ChartSeriesReading.fold(
            notes: notes,
            fold: chart.series[at].fold,
            today: today,
            later: chart.later,
            bucket: chart.bucket,
            weekStart: weekStart,
          ),
          linesWithoutDate: linesWithoutDate,
          problem: problem,
          linesLeftOut: linesLeftOut,
        ),
      );
    }
    return ChartData(
      series: List.unmodifiable(series),
      notesLeftOut: List.unmodifiable([for (final id in ids) ?problems[id]]),
      notesRead: reads.length,
      today: today,
      weekStart: weekStart,
    );
  }

  /// One pass of the reader over [texts], off the UI isolate where it would
  /// hold a frame: above [ChartMetrics.isolateThresholdChars] of text
  /// altogether, and for any chart with a pattern series, whose cost no
  /// length bounds.
  ///
  /// The isolate is handed plain values and builds its expressions inside —
  /// a compiled `RegExp` crosses no port. An isolate that fails falls back
  /// to the sliced pass rather than leaving the chart without its numbers;
  /// [isolateFallbacks] counts that, because reading a long text inline is
  /// exactly the stall the hand-off exists to prevent.
  ///
  /// [chars] is every text the chart draws from, the remembered ones
  /// included — not only what is read now.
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
        debugPrint('[ChartDataService] Isolate read failed: $e\n$st');
      }
    }
    return _readSliced(texts, series, dates);
  }

  /// Static and **not** `async`, so the closure [run] is handed captures the
  /// inputs alone and never this service — whose repository holds the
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
        NoteChartReader.read(scan, noteId: one.noteId, text: one.text),
    ];
  }

  /// [texts] read on this isolate, giving the turn back every
  /// [ChartMetrics.readSliceBudget] so a chip tapped meanwhile is handled
  /// within a frame. The note is the unit the reader can be resumed at.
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
      reads.add(NoteChartReader.read(scan, noteId: one.noteId, text: one.text));
      final last = at == texts.length - 1;
      if (!last &&
          _scheduler.elapsed() - since >= ChartMetrics.readSliceBudget) {
        await _scheduler.betweenSlices();
        since = _scheduler.elapsed();
      }
    }
    return reads;
  }

  /// [dates] compiled; [read] has already refused one that does not compile.
  static NoteChartDateFormat? _formatOf(String? dates) =>
      dates == null ? null : NoteChartDateFormat.compile(dates).format;

  /// What the readings of one pass were read with: each series' mode, key
  /// and phrases left out, in their order, and the source's date format.
  /// Everything else a series holds — its fold, its goal, its colour, its
  /// name — is applied after the read, so moving one re-folds and re-reads
  /// nothing.
  static String _readersKey(List<ChartSeries> series, String? dates) =>
      jsonEncode([
        dates,
        for (final one in series) [one.mode.index, one.key, one.skip],
      ]);

  /// How many dates [noteIds] hold written in each of
  /// [NoteChartDateFormat.premade], keyed by the format in that order: what
  /// the Dates sheet writes beside each (§11, BX). It counts and never
  /// chooses.
  ///
  /// Through the census every read takes, so a partner's note is never read
  /// (M), and on the runner a read of as much text would take; one pass a
  /// note, nothing remembered — the sheet asks once when it opens.
  Future<Map<String, int>> dateCounts(List<String> noteIds) async {
    final counts = {
      for (final format in NoteChartDateFormat.premade) format: 0,
    };
    if (noteIds.isEmpty) return counts;
    final census = await _censusOf({...noteIds});
    final texts = [for (final one in census.readable) one.text];
    if (texts.isEmpty) return counts;
    noteReads += texts.length;
    final chars = texts.fold<int>(0, (sum, text) => sum + text.length);
    List<List<int>>? perNote;
    if (chars >= ChartMetrics.isolateThresholdChars) {
      try {
        perNote = await _countOffThread(_scheduler.run, texts);
      } catch (e, st) {
        isolateFallbacks++;
        debugPrint('[ChartDataService] Isolate count failed: $e\n$st');
      }
    }
    perNote ??= await _countSliced(texts);
    for (final note in perNote) {
      for (var i = 0; i < note.length; i++) {
        final format = NoteChartDateFormat.premade[i];
        counts[format] = counts[format]! + note[i];
      }
    }
    return counts;
  }

  /// Static for [_readOffThread]'s reason: the closure captures the texts
  /// alone.
  static Future<List<List<int>>> _countOffThread(
    Future<List<List<int>>> Function(List<List<int>> Function() work) run,
    List<String> texts,
  ) => run(() {
    final formats = _premadeFormats();
    return [
      for (final text in texts) NoteChartReader.countDates(text, formats),
    ];
  });

  /// [texts] counted on this isolate, a turn given back every
  /// [ChartMetrics.readSliceBudget], as [_readSliced] reads.
  Future<List<List<int>>> _countSliced(List<String> texts) async {
    final formats = _premadeFormats();
    final counts = <List<int>>[];
    var since = _scheduler.elapsed();
    for (var at = 0; at < texts.length; at++) {
      counts.add(NoteChartReader.countDates(texts[at], formats));
      final last = at == texts.length - 1;
      if (!last &&
          _scheduler.elapsed() - since >= ChartMetrics.readSliceBudget) {
        await _scheduler.betweenSlices();
        since = _scheduler.elapsed();
      }
    }
    return counts;
  }

  static List<NoteChartDateFormat> _premadeFormats() => [
    for (final format in NoteChartDateFormat.premade)
      NoteChartDateFormat.compile(format).format!,
  ];
}

/// A remembered pass's key: the note, the content it was read from, and the
/// readers it was read with.
typedef _ReadKey = ({String noteId, int length, int hash, String readers});

/// What [ChartDataService._censusOf] found of a chart's notes: why each one
/// left out is, by id, and the own notes whose text is here, in the order
/// they were asked for.
typedef _NoteCensus = ({
  Map<String, ChartNoteLeftOut> problems,
  List<({Note row, String text})> readable,
});
