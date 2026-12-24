import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

import '../constants/chart_limits.dart';
import '../services/folder_search_service.dart';
import '../utils/note_chart_date_format.dart';
import '../utils/note_chart_dates.dart';

part 'saved_chart_codec.dart';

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

/// A flat line a chart draws at a figure of the period shown, for each of its
/// values (§18 EU, EV): it stands at the facts' own number, so it moves with
/// the range and never disagrees with the fact under it. The moving line is
/// none of these: that is [SavedChart.average], over a number of days.
enum ChartStat {
  /// At the facts' average; named apart from the trend's `average`.
  mean,

  /// At the middle value (EX).
  median,

  /// Two lines, at the lowest and at the highest value: one choice for a
  /// pair that is read together (FB).
  extremes,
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
  /// At most [ChartLimits.maxNotes], each read once. Empty is a readable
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
  /// empties, at most [ChartLimits.maxSkipPhrases].
  final List<String> skip;

  /// The series' entries this build does not read ([SavedChart.unread]).
  final Map<String, Object?> unread;

  /// The palette's slots: one per series a chart may hold, so no two series
  /// of one chart need share a colour. A decoded slot outside the palette is
  /// taken modulo it rather than refused — a newer build's fifth colour is
  /// only a look.
  static const int colourSlots = ChartLimits.maxSeries;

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

/// A horizontal line at a number of the chart's axis, with an optional name
/// (§17 EB): a level worth seeing beside the values — "Start 95", "Limit
/// 2000" — that is no destination, which is what a [ChartSeries.goal] is.
///
/// The one kind of line this build reads: an entry stored with a `type` is a
/// later build's and stays in [SavedChart.unread] (EE). What a line means
/// never changes under a new key of its own; a new kind is a new `type`.
final class ChartReferenceLine extends Equatable {
  /// What the person called it, or `''` for a line known by its number.
  final String name;

  /// Where it stands: finite, and under [ChartLimits.valueMaxMagnitude] in
  /// size — a line past either is left out of the payload.
  final num at;

  /// The entry's keys this build does not read ([SavedChart.unread]).
  final Map<String, Object?> unread;

  const ChartReferenceLine({
    this.name = '',
    required this.at,
    this.unread = const {},
  });

  /// Whether a line can stand at [at], which is what a save keeps: one that
  /// cannot is left out of the payload, so the line's sheet holds Done on it.
  /// Under 2^53 in size, so a whole one is written as an exact int. Compared
  /// on both sides and never through `abs()`: the smallest 64-bit integer has
  /// no positive twin, so its `abs()` is negative and under any bound.
  static bool canStandAt(num at) =>
      at > -ChartLimits.valueMaxMagnitude && at < ChartLimits.valueMaxMagnitude;

  ChartReferenceLine copyWith({String? name, num? at}) => ChartReferenceLine(
    name: name ?? this.name,
    at: at ?? this.at,
    unread: unread,
  );

  @override
  List<Object?> get props => [name, at, unread];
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

  /// Whether the trend line is drawn beside the values: at each day, the
  /// mean of the last [averageDays] (§18 EQ). Still stored as `average`, so
  /// an older build draws its 7-day line from it (FA). False is the decode
  /// default, and a new chart needs no other: it starts with no computed
  /// line (ET).
  final bool average;

  /// The days the trend means over, the day itself included:
  /// [ChartLimits.averageDaysMin] to [ChartLimits.averageDaysMax] (§18 EZ).
  /// A look like [average] (FA), stored only when it is not the default, so
  /// a chart that never chose one keeps its bytes; kept while the trend is
  /// off, so the number returns with it.
  final int averageDays;

  /// What the chart makes of a value after today. A view (CS): stored only
  /// when it is not [ChartLater.apart], so a chart that never chose one
  /// keeps the bytes it was saved with.
  final ChartLater later;

  /// What one value stands for. A definition (DE): an older build would
  /// draw daily values under it and drop it on a save, so a chart with a
  /// week or a month is written at `v` 2 ([writtenVersion]).
  final ChartBucket bucket;

  /// One to [ChartLimits.maxSeries]; empty only on an unreadable row.
  final List<ChartSeries> series;

  /// The chart's reference lines, at most [ChartLimits.maxLines] (§17 EB).
  /// A look (ED): nothing that is read, folded or counted changes with one,
  /// so they never move `v` and a build without them draws the same chart
  /// less its annotations. The stored entries this build does not read — a
  /// later kind of line, a line past the cap — are in [unread] under
  /// `lines`.
  final List<ChartReferenceLine> lines;

  /// The flat lines drawn at figures of the period shown (§18 EU), for every
  /// value. A look, as [lines] are, and stored only when it holds one. The
  /// names this build does not know are in [unread] under `stats`.
  final Set<ChartStat> stats;

  /// Display position: appended on create.
  final int sortOrder;

  final DateTime createdAt;

  /// The payload's entries this build does not read, in stored order, so a
  /// save or a restore here writes back what a newer build put there (§16
  /// DN): an unknown key, a `later` or a `range` that names a choice this
  /// build does not have, and an `averageDays` outside its bounds.
  /// [encodePayload] writes them after its own
  /// keys — a `range` in its own place — and only while the field is still
  /// at the default this build read it as, so a field edited here is written
  /// as edited. [NotesChartSource.unread] and [ChartSeries.unread] are the
  /// same at their level. Under `lines` and `stats` it holds only the
  /// entries of that list this build does not read (§17 EE, §18 FA), written
  /// after [lines] and [stats].
  /// Unmodifiable as decoded; empty for a chart made here.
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

  /// Whether the trend line is drawn and read: a daily chart's only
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
    this.averageDays = ChartLimits.averageDaysDefault,
    this.later = ChartLater.apart,
    this.bucket = ChartBucket.day,
    this.series = const [],
    this.lines = const [],
    this.stats = const {},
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
    int? averageDays,
    ChartLater? later,
    ChartBucket? bucket,
    List<ChartSeries>? series,
    List<ChartReferenceLine>? lines,
    Set<ChartStat>? stats,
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
      averageDays: averageDays ?? this.averageDays,
      later: later ?? this.later,
      bucket: bucket ?? this.bucket,
      series: series ?? this.series,
      lines: lines ?? this.lines,
      stats: stats ?? this.stats,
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
  /// [span] together), [average], [averageDays], [later], [bucket], the flat
  /// lines ([stats]) as one set (§18 FA), the values as one list and the
  /// reference [lines] as one (§17 EF) — neither a value nor a line has an
  /// identity to match by, and the stored list may have been cut or
  /// reordered. So a value, a line or a note removed on the other phone
  /// while the sheet stood open comes back when the person edits that list
  /// here: the cost DM accepts over a merge per value. The name is
  /// compared trimmed, as the sheet holds it, so a restored name with spaces
  /// around it is not taken for an edit.
  ///
  /// The id, position, creation time and what this build does not read are
  /// [stored]'s: [unread] less a kept `later` or `averageDays` when that
  /// field was changed here and less a kept `range`, with its `from` and
  /// `to`, when Opens on was, so the edit is what is written. Each value
  /// carries its own. The one exception is a line kept past the cap: it
  /// belongs to the lines' unit, so a draft that changed the lines brings its
  /// own ([_landedKeptLines]).
  ///
  /// Every field is named here, edited or kept, through the constructor and
  /// never a `copyWith`: a field the model gains must be put on one side,
  /// or the count in `saved_chart_test.dart` fails.
  SavedChart landOn(SavedChart stored, {required SavedChart from}) {
    final keepsOpens = range == from.range && span == from.span;
    final keepsLater = later == from.later;
    final keepsDays = averageDays == from.averageDays;
    final keepsLines = listEquals(lines, from.lines);
    final keptLines = keepsLines
        ? const <Object?>[]
        : _landedKeptLines(unread[_lines], stored.unread[_lines]);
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
      averageDays: keepsDays ? stored.averageDays : averageDays,
      later: keepsLater ? stored.later : later,
      bucket: bucket == from.bucket ? stored.bucket : bucket,
      series: listEquals(series, from.series) ? stored.series : series,
      lines: keepsLines ? stored.lines : lines,
      stats: setEquals(stats, from.stats) ? stored.stats : stats,
      sortOrder: stored.sortOrder,
      createdAt: stored.createdAt,
      unread: keepsOpens && keepsLater && keepsDays && keepsLines
          ? stored.unread
          : Map.unmodifiable({
              for (final MapEntry(:key, :value) in stored.unread.entries)
                if ((key != _later || keepsLater) &&
                    (key != _averageDays || keepsDays) &&
                    (!_rangeKeys.contains(key) || keepsOpens) &&
                    (key != _lines || keepsLines))
                  key: value,
              if (keptLines.isNotEmpty) _lines: keptLines,
            }),
      isReadable: stored.isReadable,
    );
  }

  /// The stored blob (§4.1): everything but the row's own columns. A
  /// whole-number goal is written as an int so `85` never reads back as
  /// `85.0` on another platform; a goal that is not set, or one that is not
  /// finite — a field can be typed `Infinity` — is left out rather than
  /// written, and a colour is written as the slot it reads back as. A
  /// reference line's number is written as a goal's is, and a line past
  /// [ChartLimits.valueMaxMagnitude] is left out too; `lines` and `stats` are
  /// written only when they have an entry and `averageDays` only when it is
  /// not the default, so a chart without them keeps its bytes. What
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
  String encodePayload() => _encodePayload(this);

  /// The `range` entry and, beside a [span], its `from` and `to`, in the
  /// order [encodePayload] writes them: one spelling for a chart's payload
  /// and for anything else that keeps a range of it (`ChartViewMemory`).
  static Map<String, Object> encodeRange(ChartRange range, ChartSpan? span) =>
      _encodeRange(range, span);

  /// [encodeRange]'s entries read back strictly: null for an unknown or
  /// absent `range` and for a `custom` one without a window it can draw,
  /// where a chart's payload falls back ([_decodeRange]). A `from` or `to`
  /// beside a preset is ignored, as there.
  static ({ChartRange range, ChartSpan? span})? decodeRange(
    Map<Object?, Object?> json,
  ) => _decodeKnownRange(json);

  /// Reads [encodePayload]'s output and **never throws**, so one bad blob
  /// cannot hide the other charts.
  ///
  /// One rule for every field this build writes:
  ///
  /// - **absent** (or JSON `null`) → its default: a series' `name` `''`, its
  ///   `goal` none, its `colour` the first slot, `ids` nothing read
  ///   (a chart whose page asks for a note), `dates` "Any date" — or
  ///   `MM/dd/yyyy` where an older payload's `monthFirst` is true (BZ) —
  ///   a series' `skip` none, `average` false, `averageDays`
  ///   [ChartLimits.averageDaysDefault], `stats` and `lines` none, `later`
  ///   [ChartLater.apart],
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
  ///   [ChartLimits.maxNotes] of them, no series or more than
  ///   [ChartLimits.maxSeries], a `goal` that is not a finite number, a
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
  ///   [ChartLimits.maxSkipPhrases] too; `average`, `later`, an older
  ///   `monthFirst`, a series' `name` and its `colour` are views, so a
  ///   damaged one of those — `later` no string or a name this build does
  ///   not know — falls back to
  ///   its default rather than hiding the definition behind it; a `colour`
  ///   outside the palette is taken modulo [ChartSeries.colourSlots]; a
  ///   blank id is dropped and duplicate ids are read once, keeping the
  ///   first's place, both counting once against the notes limit; and
  ///   `lines`, which never costs the chart (§17 EE): one that is no list
  ///   reads as none, and an entry of it that is no object, whose `type` is
  ///   no string, or that has no `type` and no finite `at` under
  ///   [ChartLimits.valueMaxMagnitude], is dropped alone. A line's `name` of
  ///   the wrong type is `''`, and one past the sheet's limit is read whole.
  ///   Nor do the two keys of the computed lines (§18 FA): an `averageDays`
  ///   that is no int is the default, a `stats` that is no list is none, an
  ///   entry of it that is no string is dropped alone, and a name twice is
  ///   read once.
  /// - **kept** (DN) → a key this build does not read at the top level, in
  ///   the source or in a series goes to that level's `unread`, whatever it
  ///   holds, and so do a `later` and a `range` that are a string naming no
  ///   choice this build has, beside the fallback above, and the `from` and
  ///   `to` beside such a `range`, which are its own. So does an entry of
  ///   `lines` with a string `type`, and a readable line past
  ///   [ChartLimits.maxLines], read once there is room for it; a read line's
  ///   other keys go to its own `unread`. So do an int `averageDays` outside
  ///   [ChartLimits.averageDaysMin]–[ChartLimits.averageDaysMax], beside the
  ///   default, and an entry of `stats` that is a string naming no line this
  ///   build draws. A view of the wrong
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
  }) => _chartFromRow(
    id: id,
    name: name,
    payload: payload,
    sortOrder: sortOrder,
    createdAt: createdAt,
  );

  @override
  List<Object?> get props => [
    id,
    name,
    kind,
    source,
    range,
    span,
    average,
    averageDays,
    later,
    bucket,
    series,
    lines,
    stats,
    sortOrder,
    createdAt,
    unread,
  ];
}
