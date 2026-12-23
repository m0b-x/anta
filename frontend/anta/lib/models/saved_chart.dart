import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

import '../constants/chart_metrics.dart';
import '../services/folder_search_service.dart';
import '../utils/note_chart_date_format.dart';
import '../utils/note_chart_dates.dart';

/// What a chart draws. Every enum of this file is stored by name: the names
/// are frozen and values are only ever appended
/// (`docs/note-charts-roadmap.md` §4.1).
///
/// Each kind is a name here and a geometry builder (S); an unknown name
/// decodes unreadable, so a build that has no builder for it draws nothing
/// rather than a line through the wrong shape (§14 DE).
enum ChartKind {
  line,

  /// Bars standing on zero, side by side per bucket in the chart's order
  /// (§14 DC): a bar's length is its value, so a total — a week's distance,
  /// a month's spending — reads as an amount, which a line between two
  /// totals does not say.
  bar,
}

/// How a series finds its value on a line, as a check's number reader does:
/// by the label beside it, or by a custom pattern.
enum ChartSeriesMode { label, pattern }

/// What a series makes of a day that holds several values (K). Every match
/// on a line is a value; [last] is the last in the chart's own order (§4.5).
enum ChartFold { last, average, highest, lowest, total }

/// The timeframe a chart opens on: the same day one, three, six or twelve
/// months back, or every value there is (§4.5), or a fixed window of days
/// ([custom], §12 CA). A chip tapped on the page changes the view and writes
/// nothing to the chart — this phone keeps it apart (`ChartViewMemory`) — so
/// this is where a chart opens until a view is picked over it.
enum ChartRange {
  m1,
  m3,
  m6,
  y1,
  all,

  /// The days of a [ChartSpan], which is held beside the range wherever this
  /// one is: it has no chip of its own among [presets].
  custom;

  /// The five that end today, in the order the chips and the setup's menu
  /// list them.
  static const List<ChartRange> presets = [m1, m3, m6, y1, all];
}

/// How a chart treats a value dated after today (§13.6 CO). A note may hold
/// a plan — next month's target — as well as what was measured, and only the
/// person knows which one a later date means.
enum ChartLater {
  /// Drawn apart, on a dashed line with hollow dots, and left out of every
  /// fact (CH to CN): a plan beside the record. What a chart without the
  /// field reads as.
  apart,

  /// Ordinary in everything, the facts included (CP): for a note whose later
  /// dates are as real as its earlier ones, so the chart has no today.
  alike,

  /// Never folded (CQ): a note's planned numbers, or one mistyped year, stay
  /// off the chart, and All ends today. The preview still counts them.
  hidden,
}

/// The stretch of days one value of a chart stands for (§14 CV). The chart's
/// and not a series' (CW): one resolution on x, so the readout names one
/// date. A week or a month folds every reading in it as a day's are folded
/// (CX), so a series keeps one fold to explain.
enum ChartBucket {
  day,

  /// Starting on the calendar's first day of the week (CY), so the app
  /// knows one kind of week.
  week,
  month,
}

/// A window of days a chart draws (§12 CA): [firstDay] to [lastDay], both
/// counted in, as days from the epoch — the resolution of
/// `chart_series_data.dart`. It may end after today; a value of a day after
/// today is drawn there, never measured (CH, CI).
///
/// Here beside [ChartRange] rather than beside the data, so the payload can
/// hold one without the model reaching for the maths that steps it.
final class ChartSpan extends Equatable {
  final int firstDay;
  final int lastDay;

  const ChartSpan({required this.firstDay, required this.lastDay})
    : assert(firstDay <= lastDay, 'a window ends on or after its first day');

  /// The first and the last day the reader's years hold
  /// ([NoteChartDates.minYear]–[NoteChartDates.maxYear]): no value can lie
  /// outside them, so neither can a window.
  static final int minDay = _epochDayOf(
    NoteChartDates.minYear,
    DateTime.january,
    1,
  );
  static final int maxDay = _epochDayOf(
    NoteChartDates.maxYear,
    DateTime.december,
    31,
  );

  /// The days it holds.
  int get length => lastDay - firstDay + 1;

  @override
  List<Object?> get props => [firstDay, lastDay];
}

/// `chartDayOfDate` of the civil date [year]-[month]-[day], without the
/// import of the data's library that would make the model depend on it.
int _epochDayOf(int year, int month, int day) =>
    DateTime.utc(year, month, day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// Where a chart's values come from (R). Sealed with one member: a later
/// source — counters, the money ledger, the calendar — is a new member and a
/// new stored `type`, never a new table and never a column on this one.
sealed class ChartSource extends Equatable {
  const ChartSource();
}

/// Notes read line by line, in [noteIds] order — which is also the order a
/// day's values are folded in (§4.5).
final class NotesChartSource extends ChartSource {
  /// At most [ChartMetrics.maxNotes], each read once. Empty is a readable
  /// chart whose page asks for a note.
  final List<String> noteIds;

  /// How the chart's dates are written (§11, BR): null for "Any date", else
  /// a format [NoteChartDateFormat.compile] reads — then the only way a
  /// date is read in this chart (BS). Month first is `MM/dd/yyyy`.
  final String? dates;

  /// The source's entries this build does not read ([SavedChart.unread]).
  final Map<String, Object?> unread;

  const NotesChartSource({
    this.noteIds = const [],
    this.dates,
    this.unread = const {},
  });

  /// [clearDates] sets [dates] back to "Any date", which a null [dates]
  /// cannot say.
  NotesChartSource copyWith({
    List<String>? noteIds,
    String? dates,
    bool clearDates = false,
  }) {
    return NotesChartSource(
      noteIds: noteIds ?? this.noteIds,
      dates: clearDates ? null : (dates ?? this.dates),
      unread: unread,
    );
  }

  @override
  List<Object?> get props => [noteIds, dates, unread];
}

/// One line of a chart: what is looked for on a note's line, what a day's
/// several values become, and how it is drawn (§4.1).
final class ChartSeries extends Equatable {
  /// What the user called it, or `''` for a series named after its [key].
  final String name;

  final ChartSeriesMode mode;

  /// The label, or the pattern, per [mode].
  final String key;

  final ChartFold fold;

  /// The line drawn across the plot, or null for none.
  final num? goal;

  /// The palette slot this series draws in, `0..colourSlots - 1` (§4.7).
  final int colour;

  /// Phrases a line is left out of this series by (§11, BW): a line that
  /// holds one, case and accents folded, gives this series no value and
  /// still dates the lines under it and feeds the other series. Trimmed, no
  /// empties, at most [ChartMetrics.maxSkipPhrases].
  final List<String> skip;

  /// The series' entries this build does not read ([SavedChart.unread]).
  final Map<String, Object?> unread;

  /// The palette's slots: one per series a chart may hold, so no two series
  /// of one chart need share a colour. A decoded slot outside the palette is
  /// taken modulo it rather than refused — a newer build's fifth colour is
  /// only a look.
  static const int colourSlots = ChartMetrics.maxSeries;

  const ChartSeries({
    this.name = '',
    this.mode = ChartSeriesMode.label,
    this.key = '',
    this.fold = ChartFold.last,
    this.goal,
    this.colour = 0,
    this.skip = const [],
    this.unread = const {},
  });

  ChartSeries copyWith({
    String? name,
    ChartSeriesMode? mode,
    String? key,
    ChartFold? fold,
    num? goal,
    bool clearGoal = false,
    int? colour,
    List<String>? skip,
  }) {
    return ChartSeries(
      name: name ?? this.name,
      mode: mode ?? this.mode,
      key: key ?? this.key,
      fold: fold ?? this.fold,
      goal: clearGoal ? null : (goal ?? this.goal),
      colour: colour ?? this.colour,
      skip: skip ?? this.skip,
      unread: unread,
    );
  }

  @override
  List<Object?> get props => [
    name,
    mode,
    key,
    fold,
    goal,
    colour,
    skip,
    unread,
  ];
}

/// A saved chart over the lines of notes (`docs/note-charts-roadmap.md`
/// §4.1): which notes to read, how a value is found on a line, how it is
/// drawn. No value of a chart is stored anywhere — the note stays the only
/// place the data lives.
///
/// Stored as a calendar check is: [id], [name], [sortOrder] and [createdAt]
/// are the row's own columns beside its CRDT block, the rest is the one JSON
/// blob [encodePayload] writes and [SavedChart.fromRow] reads.
class SavedChart extends Equatable {
  final String id;

  /// What the user called it, or `''` for a name read from the series.
  final String name;

  final ChartKind kind;

  final ChartSource source;

  /// The range the chart opens on; a chip on the page changes the view and
  /// writes nothing.
  final ChartRange range;

  /// The window a [ChartRange.custom] chart opens on, and null exactly when
  /// [range] is a preset. Fixed days, not rolling (CC).
  final ChartSpan? span;

  /// Whether the 7-day average is drawn beside the values. False is the
  /// decode default — an absent field is read as off, like every other
  /// optional one — and not what a new chart is made with: a chart drawn as
  /// E describes it carries the measured points, this average and an
  /// optional goal line, so the create path seeds it true.
  final bool average;

  /// What the chart makes of a value after today. A view (CS): stored only
  /// when it is not [ChartLater.apart], so a chart that never chose one
  /// keeps the bytes it was saved with.
  final ChartLater later;

  /// What one value stands for. A definition (DE): an older build would
  /// draw daily values under it and drop it on a save, so a chart with a
  /// week or a month is written at `v` 2 ([writtenVersion]).
  final ChartBucket bucket;

  /// One to [ChartMetrics.maxSeries]; empty only on an unreadable row.
  final List<ChartSeries> series;

  /// Display position: appended on create.
  final int sortOrder;

  final DateTime createdAt;

  /// The payload's entries this build does not read, in stored order, so a
  /// save or a restore here writes back what a newer build put there (§16
  /// DN): an unknown key, and a `later` or a `range` that names a choice
  /// this build does not have. [encodePayload] writes them after its own
  /// keys — a `range` in its own place — and only while the field is still
  /// at the default this build read it as, so a field edited here is written
  /// as edited. [NotesChartSource.unread] and [ChartSeries.unread] are the
  /// same at their level. Unmodifiable as decoded; empty for a chart made
  /// here.
  final Map<String, Object?> unread;

  /// False when [SavedChart.fromRow] could not read the stored payload and
  /// fell back to placeholders. Never stored and not part of equality: it is
  /// how this build read the row. Such a chart is listed as made by a newer
  /// version, is never read or written back — a re-save would replace that
  /// build's payload with the placeholders — and can only be deleted (the
  /// checks' rule, `calendar-checks-roadmap.md` §4.2).
  final bool isReadable;

  /// The highest payload version this build reads. A field a later build
  /// adds bumps it whenever it is part of the definition — a series that
  /// names its own notes is such a field — so a chart this build would draw
  /// as another one it never writes back; a field it only keeps ([unread])
  /// cannot stop it editing the rest. A chart is written at the lowest
  /// version that holds it ([writtenVersion], DE).
  static const int payloadVersion = 2;

  /// The version [encodePayload] writes: 2 for a [bucket] other than a day,
  /// else 1 — so a daily chart keeps its bytes and an older build keeps
  /// drawing and editing it.
  int get writtenVersion => bucket == ChartBucket.day ? 1 : 2;

  /// Whether the 7-day average is drawn and read: a daily chart's only
  /// (§14 DB). [average] survives a bucket, so the choice returns with Day;
  /// the plot and the readout both ask here, so neither names an average
  /// the other does not draw.
  bool get drawsAverage => average && bucket == ChartBucket.day;

  /// The range a chart opens on when its stored one is absent or unknown.
  static const ChartRange defaultRange = ChartRange.m3;

  const SavedChart({
    required this.id,
    this.name = '',
    this.kind = ChartKind.line,
    this.source = const NotesChartSource(),
    this.range = defaultRange,
    this.span,
    this.average = false,
    this.later = ChartLater.apart,
    this.bucket = ChartBucket.day,
    this.series = const [],
    this.sortOrder = 0,
    required this.createdAt,
    this.unread = const {},
    this.isReadable = true,
  }) : assert(
         (range == ChartRange.custom) == (span != null),
         'a span exactly when the range is custom',
       );

  /// A [span] alone makes the range [ChartRange.custom]; a preset [range]
  /// clears the span, so a chart can never hold a window it does not open on.
  /// [ChartRange.custom] with no window to open on, given or held, keeps the
  /// chart's own range: asserts are off in a release build, and a custom
  /// chart without its window would fail on the page.
  SavedChart copyWith({
    String? id,
    String? name,
    ChartKind? kind,
    ChartSource? source,
    ChartRange? range,
    ChartSpan? span,
    bool? average,
    ChartLater? later,
    ChartBucket? bucket,
    List<ChartSeries>? series,
    int? sortOrder,
    DateTime? createdAt,
  }) {
    final window = span ?? this.span;
    final asked = range ?? (span != null ? ChartRange.custom : this.range);
    final opens = asked == ChartRange.custom && window == null
        ? this.range
        : asked;
    return SavedChart(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      source: source ?? this.source,
      range: opens,
      span: opens == ChartRange.custom ? window : null,
      average: average ?? this.average,
      later: later ?? this.later,
      bucket: bucket ?? this.bucket,
      series: series ?? this.series,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      unread: unread,
      isReadable: isReadable,
    );
  }

  /// This chart, a draft its setup sheet opened on [from], landed unit by
  /// unit on [stored], the chart as the table holds it now (§16 DM, the
  /// checks' EH): a unit the person left as it opened takes [stored]'s
  /// value, so an edit pulled from the other phone while the sheet stood
  /// open is kept, and a unit they changed is this draft's. Both sides
  /// changed one unit: this draft's, the edit made last. The units are the
  /// name, the kind, the notes, the date format, Opens on ([range] and
  /// [span] together), [average], [later], [bucket] and the values as one
  /// list — a value has no identity to match by, and the stored list may
  /// have been cut or reordered. So a value or a note removed on the other
  /// phone while the sheet stood open comes back when the person edits that
  /// list here: the cost DM accepts over a merge per value. The name is
  /// compared trimmed, as the sheet holds it, so a restored name with spaces
  /// around it is not taken for an edit.
  ///
  /// The id, position, creation time and what this build does not read are
  /// [stored]'s: [unread] less a kept `later` when [later] was changed here
  /// and less a kept `range`, with its `from` and `to`, when Opens on was,
  /// so the edit is what is written. Each value carries its own.
  ///
  /// Every field is named here, edited or kept, through the constructor and
  /// never a `copyWith`: a field the model gains must be put on one side,
  /// or the count in `saved_chart_test.dart` fails.
  SavedChart landOn(SavedChart stored, {required SavedChart from}) {
    final keepsOpens = range == from.range && span == from.span;
    final keepsLater = later == from.later;
    return SavedChart(
      id: stored.id,
      name: name.trim() == from.name.trim() ? stored.name : name,
      kind: kind == from.kind ? stored.kind : kind,
      source: switch ((source, from.source, stored.source)) {
        (
          final NotesChartSource mine,
          final NotesChartSource opened,
          final NotesChartSource kept,
        ) =>
          NotesChartSource(
            noteIds: listEquals(mine.noteIds, opened.noteIds)
                ? kept.noteIds
                : mine.noteIds,
            dates: mine.dates == opened.dates ? kept.dates : mine.dates,
            unread: kept.unread,
          ),
      },
      range: keepsOpens ? stored.range : range,
      span: keepsOpens ? stored.span : span,
      average: average == from.average ? stored.average : average,
      later: keepsLater ? stored.later : later,
      bucket: bucket == from.bucket ? stored.bucket : bucket,
      series: listEquals(series, from.series) ? stored.series : series,
      sortOrder: stored.sortOrder,
      createdAt: stored.createdAt,
      unread: keepsOpens && keepsLater
          ? stored.unread
          : Map.unmodifiable({
              for (final MapEntry(:key, :value) in stored.unread.entries)
                if ((key != _later || keepsLater) &&
                    (!_rangeKeys.contains(key) || keepsOpens))
                  key: value,
            }),
      isReadable: stored.isReadable,
    );
  }

  static const String _v = 'v';
  static const String _kind = 'kind';
  static const String _source = 'source';
  static const String _type = 'type';
  static const String _notesType = 'notes';
  static const String _ids = 'ids';
  static const String _dates = 'dates';

  /// Read and never written (BZ): a chart saved before `dates` that read
  /// month first reads as `MM/dd/yyyy`.
  static const String _monthFirst = 'monthFirst';
  static const String _monthFirstFormat = 'MM/dd/yyyy';
  static const String _range = 'range';

  /// A custom range's days, as `yyyy-MM-dd` (CC): an epoch day would be
  /// unreadable in a backup. Written only beside `"range":"custom"`, and
  /// kept as stored beside a kept `range` (DN): that range's own.
  static const String _from = 'from';
  static const String _to = 'to';

  /// A kept `range` and the `from` and `to` kept beside it: one unit, kept
  /// and written together (DN).
  static const Set<String> _rangeKeys = {_range, _from, _to};
  static const String _average = 'average';

  /// Written only for [ChartLater.alike] and [ChartLater.hidden] (CS).
  static const String _later = 'later';

  /// Written only for [ChartBucket.week] and [ChartBucket.month] (DE).
  static const String _bucket = 'bucket';
  static const String _series = 'series';
  static const String _name = 'name';
  static const String _mode = 'mode';
  static const String _key = 'key';
  static const String _fold = 'fold';
  static const String _goal = 'goal';
  static const String _colour = 'colour';
  static const String _skip = 'skip';

  /// The stored blob (§4.1): everything but the row's own columns. A
  /// whole-number goal is written as an int so `85` never reads back as
  /// `85.0` on another platform; a goal that is not set, or one that is not
  /// finite — a field can be typed `Infinity` — is left out rather than
  /// written, and a colour is written as the slot it reads back as. What
  /// this build does not read ([unread]) follows its own keys, so a chart
  /// that holds none keeps the bytes it was written with before DN.
  ///
  /// **Throws a [StateError] on a chart this build could not read**: a
  /// placeholder's empty series would be written over a newer build's
  /// definition, which §4.1 forbids. The caller checks [isReadable] first —
  /// such a row can only be deleted.
  ///
  /// The limits are `assert`ed, not refused: a blob past them decodes
  /// unreadable, which lists the row as made by a newer version, and in a
  /// release that is a better answer than a crash on a save. The user's
  /// limits are held by the sheet that edits a chart.
  String encodePayload() {
    if (!isReadable) {
      throw StateError('chart $id was made by a newer version');
    }
    assert(
      series.isNotEmpty && series.length <= ChartMetrics.maxSeries,
      '${series.length} series',
    );
    assert(switch (source) {
      NotesChartSource(:final noteIds) =>
        noteIds.toSet().length <= ChartMetrics.maxNotes,
    }, 'too many notes');
    final keepsRange =
        unread.containsKey(_range) && range == defaultRange && span == null;
    return jsonEncode({
      _v: writtenVersion,
      _kind: kind.name,
      _source: _encodeSource(source),
      if (keepsRange) ...{
        for (final key in _rangeKeys)
          if (unread.containsKey(key)) key: unread[key],
      } else
        ...encodeRange(range, span),
      _average: average,
      if (later != ChartLater.apart) _later: later.name,
      if (bucket != ChartBucket.day) _bucket: bucket.name,
      _series: [for (final one in series) _encodeSeries(one)],
      for (final MapEntry(:key, :value) in unread.entries)
        if (!_rangeKeys.contains(key) &&
            (key != _later || later == ChartLater.apart))
          key: value,
    });
  }

  /// The `range` entry and, beside a [span], its `from` and `to`, in the
  /// order [encodePayload] writes them: one spelling for a chart's payload
  /// and for anything else that keeps a range of it (`ChartViewMemory`).
  static Map<String, Object> encodeRange(ChartRange range, ChartSpan? span) => {
    _range: range.name,
    if (span case final span?) ...{
      _from: _dayText(span.firstDay),
      _to: _dayText(span.lastDay),
    },
  };

  /// [encodeRange]'s entries read back strictly: null for an unknown or
  /// absent `range` and for a `custom` one without a window it can draw,
  /// where a chart's payload falls back ([_decodeRange]). A `from` or `to`
  /// beside a preset is ignored, as there.
  static ({ChartRange range, ChartSpan? span})? decodeRange(
    Map<Object?, Object?> json,
  ) {
    final raw = json[_range];
    if (raw == ChartRange.custom.name) {
      final first = _decodeDay(json[_from]);
      final last = _decodeDay(json[_to]);
      if (first == null || last == null || first > last) return null;
      return (
        range: ChartRange.custom,
        span: ChartSpan(firstDay: first, lastDay: last),
      );
    }
    for (final value in ChartRange.presets) {
      if (value.name == raw) return (range: value, span: null);
    }
    return null;
  }

  static String _dayText(int day) {
    final date = DateTime.fromMillisecondsSinceEpoch(
      day * Duration.millisecondsPerDay,
      isUtc: true,
    );
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  static Map<String, Object?> _encodeSource(ChartSource source) =>
      switch (source) {
        NotesChartSource(:final noteIds, :final dates, :final unread) => {
          _type: _notesType,
          _ids: noteIds,
          _dates: ?dates,
          ...unread,
        },
      };

  static Map<String, Object?> _encodeSeries(ChartSeries series) => {
    _name: series.name,
    _mode: series.mode.name,
    _key: series.key,
    _fold: series.fold.name,
    if (series.goal case final goal? when goal.isFinite)
      _goal: _wholeAsInt(goal),
    _colour: series.colour % ChartSeries.colourSlots,
    if (series.skip.isNotEmpty) _skip: series.skip,
    ...series.unread,
  };

  static num _wholeAsInt(num value) =>
      value is double && value.isFinite && value == value.truncateToDouble()
      ? value.toInt()
      : value;

  /// Reads [encodePayload]'s output and **never throws**, so one bad blob
  /// cannot hide the other charts.
  ///
  /// One rule for every field this build writes:
  ///
  /// - **absent** (or JSON `null`) → its default: a series' `name` `''`, its
  ///   `goal` none, its `colour` the first slot, `ids` nothing read
  ///   (a chart whose page asks for a note), `dates` "Any date" — or
  ///   `MM/dd/yyyy` where an older payload's `monthFirst` is true (BZ) —
  ///   a series' `skip` none, `average` false, `later` [ChartLater.apart],
  ///   `bucket` [ChartBucket.day] — at `v` 2 too — `range` [defaultRange].
  ///   The
  ///   fields without a default — `v`,
  ///   `kind`, `source` and its `type`, `series`, and per series `mode`,
  ///   `key` and `fold` — are required, and a missing one is the next case.
  /// - **present with the wrong type, an entry of the wrong type, or an
  ///   unknown enum name** → the chart is unreadable: a placeholder with
  ///   [isReadable] false, never read or written back, deletable. So are a
  ///   `v` outside `1..payloadVersion`, an unknown `kind` or source `type`,
  ///   an `ids` entry that is not a string, more than
  ///   [ChartMetrics.maxNotes] of them, no series or more than
  ///   [ChartMetrics.maxSeries], a `goal` that is not a finite number, a
  ///   `dates` that is not a format this build compiles (BZ), and a `bucket`
  ///   that is no name this build knows — it is the definition, not a view
  ///   (DE): daily values drawn in its place would be another chart. §4.1's
  ///   list is
  ///   closed: a field it does not name cannot cost the chart, whatever is
  ///   stored in it.
  /// - **tolerated** → an unknown `range` opens on [defaultRange], since a
  ///   range is only a view, and so does a `custom` one whose `from` or `to`
  ///   is absent, no string, not a `yyyy-MM-dd` of a real day, outside
  ///   [NoteChartDates.minYear]–[NoteChartDates.maxYear], or later than the
  ///   other (CC) — with no [span]; a `from` or `to` beside a preset is
  ///   ignored; a `skip` that is no list reads as none, and its
  ///   entries that are no string or blank are dropped, past
  ///   [ChartMetrics.maxSkipPhrases] too; `average`, `later`, an older
  ///   `monthFirst`, a series' `name` and its `colour` are views, so a
  ///   damaged one of those — `later` no string or a name this build does
  ///   not know — falls back to
  ///   its default rather than hiding the definition behind it; a `colour`
  ///   outside the palette is taken modulo [ChartSeries.colourSlots]; a
  ///   blank id is dropped and duplicate ids are read once, keeping the
  ///   first's place, both counting once against the notes limit.
  /// - **kept** (DN) → a key this build does not read at the top level, in
  ///   the source or in a series goes to that level's `unread`, whatever it
  ///   holds, and so do a `later` and a `range` that are a string naming no
  ///   choice this build has, beside the fallback above, and the `from` and
  ///   `to` beside such a `range`, which are its own. A view of the wrong
  ///   type is damage and is not kept, nor are `monthFirst` and a `from` or
  ///   `to` beside a preset, which this build reads, nor an entry that holds
  ///   a number too large for a double at any depth (`1e400` decodes as
  ///   infinity): it could not be written back, and would refuse every save.
  factory SavedChart.fromRow({
    required String id,
    required String name,
    required String payload,
    int sortOrder = 0,
    required DateTime createdAt,
  }) {
    try {
      final json = jsonDecode(payload);
      if (json is! Map) throw const _Unreadable('not an object');
      final v = json[_v];
      if (v is! int || v < 1 || v > payloadVersion) {
        throw _Unreadable('version $v');
      }
      final rawSeries = json[_series];
      if (rawSeries is! List ||
          rawSeries.isEmpty ||
          rawSeries.length > ChartMetrics.maxSeries) {
        throw const _Unreadable('series');
      }
      final (range, span) = _decodeRange(json);
      final storedRange = json[_range];
      final keepsRange =
          storedRange is String &&
          !ChartRange.values.any((e) => e.name == storedRange);
      return SavedChart(
        id: id,
        name: name,
        kind: _enum(ChartKind.values, json[_kind]),
        source: _decodeSource(json[_source]),
        range: range,
        span: span,
        average: _viewOnly<bool>(json[_average], false),
        later: _viewEnum(ChartLater.values, json[_later], ChartLater.apart),
        bucket: json[_bucket] == null
            ? ChartBucket.day
            : _enum(ChartBucket.values, json[_bucket]),
        series: List.unmodifiable(rawSeries.map(_decodeSeries)),
        sortOrder: sortOrder,
        createdAt: createdAt,
        unread: _unreadOf(
          json,
          _chartKeys,
          (key, value) => switch (key) {
            _later =>
              value is String && !ChartLater.values.any((e) => e.name == value),
            _range || _from || _to => keepsRange,
            _ => false,
          },
        ),
      );
    } catch (e, st) {
      debugPrint('[SavedChart] Unreadable payload of $id: $e\n$st');
      return SavedChart(
        id: id,
        name: name,
        sortOrder: sortOrder,
        createdAt: createdAt,
        isReadable: false,
      );
    }
  }

  static ChartSource _decodeSource(Object? raw) {
    if (raw is! Map) throw const _Unreadable('source');
    final type = raw[_type];
    if (type != _notesType) throw _Unreadable('source type $type');
    final rawIds = raw[_ids] ?? const [];
    if (rawIds is! List) throw const _Unreadable('ids');
    final ids = <String>{};
    for (final id in rawIds) {
      if (id is! String) throw _Unreadable('note $id');
      if (id.isNotEmpty) ids.add(id);
    }
    if (ids.length > ChartMetrics.maxNotes) {
      throw _Unreadable('${ids.length} notes');
    }
    return NotesChartSource(
      noteIds: List.unmodifiable(ids),
      dates: _decodeDates(raw),
      unread: _unreadOf(raw, _sourceKeys),
    );
  }

  /// The keys each level of the payload reads; any other is kept (DN).
  static const Set<String> _chartKeys = {
    _v,
    _kind,
    _source,
    _range,
    _from,
    _to,
    _average,
    _later,
    _bucket,
    _series,
  };
  static const Set<String> _sourceKeys = {_type, _ids, _dates, _monthFirst};
  static const Set<String> _seriesKeys = {
    _name,
    _mode,
    _key,
    _fold,
    _goal,
    _colour,
    _skip,
  };

  /// [raw]'s entries whose key is not in [reads], and those [keepsRead]
  /// keeps of the ones that are, in stored order, each frozen whole
  /// ([_frozen]) so equality and the hash cannot move under a chart.
  static Map<String, Object?> _unreadOf(
    Map<Object?, Object?> raw,
    Set<String> reads, [
    bool Function(String key, Object? value)? keepsRead,
  ]) {
    final unread = <String, Object?>{};
    for (final MapEntry(:key, :value) in raw.entries) {
      if (key is! String) continue;
      if (reads.contains(key) && !(keepsRead?.call(key, value) ?? false)) {
        continue;
      }
      final frozen = _frozen(value);
      if (!identical(frozen, _unwritable)) unread[key] = frozen;
    }
    return unread.isEmpty ? const {} : Map.unmodifiable(unread);
  }

  /// What [_frozen] answers for a value `jsonEncode` would refuse.
  static const Object _unwritable = Object();

  /// [value] with every map and list in it unmodifiable, or [_unwritable]
  /// when it holds a double that is not finite at any depth.
  static Object? _frozen(Object? value) {
    switch (value) {
      case double() when !value.isFinite:
        return _unwritable;
      case Map():
        final frozen = <String, Object?>{};
        for (final MapEntry(:key, value: entry) in value.entries) {
          final kept = _frozen(entry);
          if (identical(kept, _unwritable)) return _unwritable;
          frozen['$key'] = kept;
        }
        return Map<String, Object?>.unmodifiable(frozen);
      case List():
        final frozen = <Object?>[];
        for (final entry in value) {
          final kept = _frozen(entry);
          if (identical(kept, _unwritable)) return _unwritable;
          frozen.add(kept);
        }
        return List<Object?>.unmodifiable(frozen);
      default:
        return value;
    }
  }

  /// A format this build cannot read makes the chart unreadable, never "Any
  /// date" (BZ): its points would move to other days without a word. With
  /// no `dates`, a chart saved before them reads as it did.
  ///
  /// A format is held as it compiles, so ` dd.MM.yyyy ` is the premade
  /// `dd.MM.yyyy` and the Dates sheet ticks it.
  static String? _decodeDates(Map<Object?, Object?> raw) {
    final dates = raw[_dates];
    if (dates == null) {
      return _viewOnly<bool>(raw[_monthFirst], false)
          ? _monthFirstFormat
          : null;
    }
    if (dates is! String) throw const _Unreadable('dates');
    final format = NoteChartDateFormat.compile(dates).format;
    if (format == null) throw _Unreadable('dates $dates');
    return format.source;
  }

  /// [raw] as a series' phrases (BW): no list reads as none, and an entry
  /// that is no string, or blank, is dropped — a phrase only narrows what a
  /// series reads, so a damaged one costs itself and not the chart. A phrase
  /// that repeats an earlier one, folded as the reader folds it, is dropped
  /// too: it would take a place under the cap and leave nothing more out.
  static List<String> _decodeSkip(Object? raw) {
    if (raw is! List) return const [];
    final phrases = <String>[];
    final folded = <String>{};
    for (final entry in raw) {
      if (entry is! String) continue;
      final phrase = entry.trim();
      if (phrase.isEmpty) continue;
      if (!folded.add(normalizeForSearch(phrase))) continue;
      phrases.add(phrase);
      if (phrases.length == ChartMetrics.maxSkipPhrases) break;
    }
    return phrases.isEmpty ? const [] : List.unmodifiable(phrases);
  }

  static ChartSeries _decodeSeries(Object? raw) {
    if (raw is! Map) throw const _Unreadable('a series');
    final key = raw[_key];
    if (key is! String) throw const _Unreadable('a series key');
    final goal = raw[_goal];
    if (goal != null && (goal is! num || !goal.isFinite)) {
      throw _Unreadable('goal $goal');
    }
    return ChartSeries(
      name: _viewOnly<String>(raw[_name], ''),
      mode: _enum(ChartSeriesMode.values, raw[_mode]),
      key: key,
      fold: _enum(ChartFold.values, raw[_fold]),
      goal: goal as num?,
      colour: _viewOnly<int>(raw[_colour], 0) % ChartSeries.colourSlots,
      skip: _decodeSkip(raw[_skip]),
      unread: _unreadOf(raw, _seriesKeys),
    );
  }

  /// An unknown or absent range is no fault of the row's: it is where the
  /// chart opens, and the setup sheet writes a known one the next time the
  /// chart is saved — a chip on the page only changes the view. A custom
  /// range without a window it can draw is the same: a range, never a fault.
  static (ChartRange, ChartSpan?) _decodeRange(Map<Object?, Object?> json) {
    final decoded = decodeRange(json);
    if (decoded == null) return (defaultRange, null);
    return (decoded.range, decoded.span);
  }

  /// Exactly four, two and two ASCII digits: `2026-1-5` is not a day this
  /// build wrote, and a looser reading could take a typo for another date.
  static final RegExp _dayPattern = RegExp(
    r'^([0-9]{4})-([0-9]{2})-([0-9]{2})$',
  );

  /// [raw]'s epoch day, or null where it is not a real calendar day of the
  /// reader's years.
  static int? _decodeDay(Object? raw) {
    if (raw is! String) return null;
    final match = _dayPattern.firstMatch(raw);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (year < NoteChartDates.minYear || year > NoteChartDates.maxYear) {
      return null;
    }
    if (month < DateTime.january || month > DateTime.december) return null;
    // `DateTime.utc(y, m + 1, 0)` is the last day of month `m`.
    if (day < 1 || day > DateTime.utc(year, month + 1, 0).day) return null;
    return _epochDayOf(year, month, day);
  }

  static T _enum<T extends Enum>(List<T> values, Object? raw) {
    for (final value in values) {
      if (value.name == raw) return value;
    }
    throw _Unreadable('enum $raw');
  }

  /// [raw] when it has type [T], else [fallback]: for a field that is only a
  /// look, which §4.1's closed list never refuses a chart over — a damaged
  /// one costs its own default and nothing else.
  static T _viewOnly<T>(Object? raw, T fallback) => raw is T ? raw : fallback;

  /// [_viewOnly] for an enum stored by name: an unknown name — a later
  /// build's fourth choice — is a view this build does not have, not a fault.
  static T _viewEnum<T extends Enum>(List<T> values, Object? raw, T fallback) {
    for (final value in values) {
      if (value.name == raw) return value;
    }
    return fallback;
  }

  @override
  List<Object?> get props => [
    id,
    name,
    kind,
    source,
    range,
    span,
    average,
    later,
    bucket,
    series,
    sortOrder,
    createdAt,
    unread,
  ];
}

/// Why [SavedChart.fromRow] gave up; caught there, never thrown out.
class _Unreadable implements Exception {
  final String what;

  const _Unreadable(this.what);

  @override
  String toString() => 'unreadable: $what';
}
