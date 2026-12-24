part of 'saved_chart.dart';

const String _v = 'v';
const String _kind = 'kind';
const String _source = 'source';
const String _type = 'type';
const String _notesType = 'notes';
const String _ids = 'ids';
const String _dates = 'dates';

/// Read and never written (BZ): a chart saved before `dates` that read
/// month first reads as `MM/dd/yyyy`.
const String _monthFirst = 'monthFirst';
const String _monthFirstFormat = 'MM/dd/yyyy';
const String _range = 'range';

/// A custom range's days, as `yyyy-MM-dd` (CC): an epoch day would be
/// unreadable in a backup. Written only beside `"range":"custom"`, and
/// kept as stored beside a kept `range` (DN): that range's own.
const String _from = 'from';
const String _to = 'to';

/// A kept `range` and the `from` and `to` kept beside it: one unit, kept
/// and written together (DN).
const Set<String> _rangeKeys = {_range, _from, _to};
const String _average = 'average';

/// Written only when it is not [ChartLimits.averageDaysDefault] (§18 FA).
const String _averageDays = 'averageDays';

/// Written only when it has a name (§18 FA).
const String _stats = 'stats';

/// Written only for [ChartLater.alike] and [ChartLater.hidden] (CS).
const String _later = 'later';

/// Written only for [ChartBucket.week] and [ChartBucket.month] (DE).
const String _bucket = 'bucket';
const String _series = 'series';
const String _name = 'name';
const String _mode = 'mode';
const String _key = 'key';
const String _fold = 'fold';
const String _goal = 'goal';
const String _colour = 'colour';
const String _skip = 'skip';

/// Written only when it has an entry (§17 ED).
const String _lines = 'lines';
const String _at = 'at';

String _encodePayload(SavedChart chart) {
  final SavedChart(
    :id,
    :isReadable,
    :series,
    :lines,
    :stats,
    :source,
    :unread,
    :range,
    :span,
    :writtenVersion,
    :kind,
    :average,
    :averageDays,
    :later,
    :bucket,
  ) = chart;
  if (!isReadable) {
    throw StateError('chart $id was made by a newer version');
  }
  assert(
    series.isNotEmpty && series.length <= ChartLimits.maxSeries,
    '${series.length} series',
  );
  assert(switch (source) {
    NotesChartSource(:final noteIds) =>
      noteIds.toSet().length <= ChartLimits.maxNotes,
  }, 'too many notes');
  assert(lines.length <= ChartLimits.maxLines, '${lines.length} lines');
  assert(_isAverageDays(averageDays), 'a trend over $averageDays days');
  final encodedLines = _encodeLines(lines, unread[_lines]);
  final encodedStats = _encodeStats(stats, unread[_stats]);
  final keepsRange =
      unread.containsKey(_range) &&
      range == SavedChart.defaultRange &&
      span == null;
  return jsonEncode({
    _v: writtenVersion,
    _kind: kind.name,
    _source: _encodeSource(source),
    if (keepsRange) ...{
      for (final key in _rangeKeys)
        if (unread.containsKey(key)) key: unread[key],
    } else
      ..._encodeRange(range, span),
    _average: average,
    if (averageDays != ChartLimits.averageDaysDefault)
      _averageDays: averageDays,
    if (encodedStats.isNotEmpty) _stats: encodedStats,
    if (later != ChartLater.apart) _later: later.name,
    if (bucket != ChartBucket.day) _bucket: bucket.name,
    _series: [for (final one in series) _encodeSeries(one)],
    if (encodedLines.isNotEmpty) _lines: encodedLines,
    for (final MapEntry(:key, :value) in unread.entries)
      if (!_rangeKeys.contains(key) &&
          key != _lines &&
          key != _stats &&
          (key != _later || later == ChartLater.apart) &&
          (key != _averageDays ||
              averageDays == ChartLimits.averageDaysDefault))
        key: value,
  });
}

Map<String, Object> _encodeRange(ChartRange range, ChartSpan? span) => {
  _range: range.name,
  if (span case final span?) ...{
    _from: _dayText(span.firstDay),
    _to: _dayText(span.lastDay),
  },
};

({ChartRange range, ChartSpan? span})? _decodeKnownRange(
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

String _dayText(int day) {
  final date = DateTime.fromMillisecondsSinceEpoch(
    day * Duration.millisecondsPerDay,
    isUtc: true,
  );
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

Map<String, Object?> _encodeSource(ChartSource source) => switch (source) {
  NotesChartSource(:final noteIds, :final dates, :final unread) => {
    _type: _notesType,
    _ids: noteIds,
    _dates: ?dates,
    ...unread,
  },
};

Map<String, Object?> _encodeSeries(ChartSeries series) => {
  _name: series.name,
  _mode: series.mode.name,
  _key: series.key,
  _fold: series.fold.name,
  if (series.goal case final goal? when goal.isFinite) _goal: _wholeAsInt(goal),
  _colour: series.colour % ChartSeries.colourSlots,
  if (series.skip.isNotEmpty) _skip: series.skip,
  ...series.unread,
};

/// The lines this build reads, then the [kept] entries it does not, as they
/// were stored: decoding splits them the same way, so a save that changes
/// nothing else moves no byte twice.
List<Object?> _encodeLines(List<ChartReferenceLine> lines, Object? kept) => [
  for (final line in lines)
    if (ChartReferenceLine.canStandAt(line.at))
      {
        if (line.name.isNotEmpty) _name: line.name,
        _at: _wholeAsInt(line.at),
        ...line.unread,
      },
  if (kept is List) ...kept,
];

/// The flat lines this build draws in the enum's order, whatever order they
/// were switched on in, then the [kept] names it does not know, as stored.
List<Object?> _encodeStats(Set<ChartStat> stats, Object? kept) => [
  for (final stat in ChartStat.values)
    if (stats.contains(stat)) stat.name,
  if (kept is List) ...kept,
];

num _wholeAsInt(num value) =>
    value is double && value.isFinite && value == value.truncateToDouble()
    ? value.toInt()
    : value;

SavedChart _chartFromRow({
  required String id,
  required String name,
  required String payload,
  required int sortOrder,
  required DateTime createdAt,
}) {
  try {
    final json = jsonDecode(payload);
    if (json is! Map) throw const _Unreadable('not an object');
    final v = json[_v];
    if (v is! int || v < 1 || v > SavedChart.payloadVersion) {
      throw _Unreadable('version $v');
    }
    final rawSeries = json[_series];
    if (rawSeries is! List ||
        rawSeries.isEmpty ||
        rawSeries.length > ChartLimits.maxSeries) {
      throw const _Unreadable('series');
    }
    final (range, span) = _decodeRange(json);
    final (lines, keptLines) = _decodeLines(json[_lines]);
    final (stats, keptStats) = _decodeStats(json[_stats]);
    final averageDays = json[_averageDays];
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
      averageDays: averageDays is int && _isAverageDays(averageDays)
          ? averageDays
          : ChartLimits.averageDaysDefault,
      later: _viewEnum(ChartLater.values, json[_later], ChartLater.apart),
      bucket: json[_bucket] == null
          ? ChartBucket.day
          : _enum(ChartBucket.values, json[_bucket]),
      series: List.unmodifiable(rawSeries.map(_decodeSeries)),
      lines: lines,
      stats: stats,
      sortOrder: sortOrder,
      createdAt: createdAt,
      unread: _withKeptEntries(
        _unreadOf(
          json,
          _chartKeys,
          (key, value) => switch (key) {
            _later =>
              value is String && !ChartLater.values.any((e) => e.name == value),
            _averageDays => value is int && !_isAverageDays(value),
            _range || _from || _to => keepsRange,
            _ => false,
          },
        ),
        {_lines: keptLines, _stats: keptStats},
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

ChartSource _decodeSource(Object? raw) {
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
  if (ids.length > ChartLimits.maxNotes) {
    throw _Unreadable('${ids.length} notes');
  }
  return NotesChartSource(
    noteIds: List.unmodifiable(ids),
    dates: _decodeDates(raw),
    unread: _unreadOf(raw, _sourceKeys),
  );
}

/// The keys each level of the payload reads; any other is kept (DN).
const Set<String> _chartKeys = {
  _v,
  _kind,
  _source,
  _range,
  _from,
  _to,
  _average,
  _averageDays,
  _stats,
  _later,
  _bucket,
  _series,
  _lines,
};
const Set<String> _sourceKeys = {_type, _ids, _dates, _monthFirst};
const Set<String> _seriesKeys = {
  _name,
  _mode,
  _key,
  _fold,
  _goal,
  _colour,
  _skip,
};
const Set<String> _lineKeys = {_type, _name, _at};

/// [raw]'s entries whose key is not in [reads], and those [keepsRead]
/// keeps of the ones that are, in stored order, each frozen whole
/// ([_frozen]) so equality and the hash cannot move under a chart.
Map<String, Object?> _unreadOf(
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
const Object _unwritable = Object();

/// [value] with every map and list in it unmodifiable, or [_unwritable]
/// when it holds a double that is not finite at any depth.
Object? _frozen(Object? value) {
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
String? _decodeDates(Map<Object?, Object?> raw) {
  final dates = raw[_dates];
  if (dates == null) {
    return _viewOnly<bool>(raw[_monthFirst], false) ? _monthFirstFormat : null;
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
List<String> _decodeSkip(Object? raw) {
  if (raw is! List) return const [];
  final phrases = <String>[];
  final folded = <String>{};
  for (final entry in raw) {
    if (entry is! String) continue;
    final phrase = entry.trim();
    if (phrase.isEmpty) continue;
    if (!folded.add(normalizeForSearch(phrase))) continue;
    phrases.add(phrase);
    if (phrases.length == ChartLimits.maxSkipPhrases) break;
  }
  return phrases.isEmpty ? const [] : List.unmodifiable(phrases);
}

ChartSeries _decodeSeries(Object? raw) {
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

/// [raw] as the lines this build draws and the entries it only keeps, each
/// in stored order. Nothing here throws (§17 EE): an annotation never costs
/// the chart, so damage is dropped entry by entry.
///
/// `type` is the only gate. An entry that has one is a later build's line,
/// kept whole whatever else it holds; one that has none, or a null one, is a
/// line at `at` — and past the cap it is kept too, never cut, since the
/// phone that wrote it draws more of them than this one. Kept key by key, as
/// a read line's own `unread` is: a key that cannot be written back costs
/// itself on either side of the cap, never the line.
(List<ChartReferenceLine>, List<Object?>) _decodeLines(Object? raw) {
  if (raw is! List) return (const [], const []);
  final lines = <ChartReferenceLine>[];
  final kept = <Object?>[];
  for (final entry in raw) {
    if (entry is! Map) continue;
    final type = entry[_type];
    if (type == null) {
      final at = entry[_at];
      if (at is! num || !ChartReferenceLine.canStandAt(at)) continue;
      if (lines.length < ChartLimits.maxLines) {
        lines.add(
          ChartReferenceLine(
            name: _viewOnly<String>(entry[_name], ''),
            at: at,
            unread: _unreadOf(entry, _lineKeys),
          ),
        );
      } else {
        kept.add(_unreadOf(entry, const {}));
      }
    } else if (type is String) {
      final frozen = _frozen(entry);
      if (!identical(frozen, _unwritable)) kept.add(frozen);
    }
  }
  return (List.unmodifiable(lines), List.unmodifiable(kept));
}

/// The kept entries of a save whose draft changed the lines: those the draft
/// kept past the cap, then the [stored] chart's typed ones.
///
/// An untyped entry is a line on either side of the cap, and an edit on the
/// other phone moves the cut. Taken from [stored] while the read lines are
/// the draft's, one would be lost where the cut moved past it, or written
/// twice where it moved onto a line the draft read. A typed entry is a later
/// build's and never the draft's to answer for.
List<Object?> _landedKeptLines(Object? draft, Object? stored) =>
    List.unmodifiable([
      if (draft is List)
        for (final entry in draft)
          if (!_isTyped(entry)) entry,
      if (stored is List)
        for (final entry in stored)
          if (_isTyped(entry)) entry,
    ]);

/// Whether a kept entry of `lines` names a kind of line, which only a later
/// build's does.
bool _isTyped(Object? entry) => entry is Map && entry[_type] is String;

/// [raw] as the flat lines this build draws and the names it only keeps, the
/// latter in stored order. As in [_decodeLines], nothing here throws: a look
/// never costs the chart (§18 FA), and an unknown name is a later build's
/// line, not damage.
(Set<ChartStat>, List<Object?>) _decodeStats(Object? raw) {
  if (raw is! List) return (const {}, const []);
  final names = ChartStat.values.asNameMap();
  final stats = <ChartStat>{};
  final kept = <Object?>[];
  for (final entry in raw) {
    if (entry is! String) continue;
    final stat = names[entry];
    if (stat == null) {
      kept.add(entry);
    } else {
      stats.add(stat);
    }
  }
  return (Set.unmodifiable(stats), List.unmodifiable(kept));
}

/// Whether a trend can mean over [days] here (§18 EZ).
bool _isAverageDays(int days) =>
    days >= ChartLimits.averageDaysMin && days <= ChartLimits.averageDaysMax;

/// [unread] with the entries [kept] of each list this build reads in part
/// under that list's own key, so every path that carries what this build does
/// not read carries them.
Map<String, Object?> _withKeptEntries(
  Map<String, Object?> unread,
  Map<String, List<Object?>> kept,
) => kept.values.every((entries) => entries.isEmpty)
    ? unread
    : Map.unmodifiable({
        ...unread,
        for (final MapEntry(:key, value: entries) in kept.entries)
          if (entries.isNotEmpty) key: entries,
      });

/// An unknown or absent range is no fault of the row's: it is where the
/// chart opens, and the setup sheet writes a known one the next time the
/// chart is saved — a chip on the page only changes the view. A custom
/// range without a window it can draw is the same: a range, never a fault.
(ChartRange, ChartSpan?) _decodeRange(Map<Object?, Object?> json) {
  final decoded = _decodeKnownRange(json);
  if (decoded == null) return (SavedChart.defaultRange, null);
  return (decoded.range, decoded.span);
}

/// Exactly four, two and two ASCII digits: `2026-1-5` is not a day this
/// build wrote, and a looser reading could take a typo for another date.
final RegExp _dayPattern = RegExp(r'^([0-9]{4})-([0-9]{2})-([0-9]{2})$');

/// [raw]'s epoch day, or null where it is not a real calendar day of the
/// reader's years.
int? _decodeDay(Object? raw) {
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

T _enum<T extends Enum>(List<T> values, Object? raw) {
  for (final value in values) {
    if (value.name == raw) return value;
  }
  throw _Unreadable('enum $raw');
}

/// [raw] when it has type [T], else [fallback]: for a field that is only a
/// look, which §4.1's closed list never refuses a chart over — a damaged
/// one costs its own default and nothing else.
T _viewOnly<T>(Object? raw, T fallback) => raw is T ? raw : fallback;

/// [_viewOnly] for an enum stored by name: an unknown name — a later
/// build's fourth choice — is a view this build does not have, not a fault.
T _viewEnum<T extends Enum>(List<T> values, Object? raw, T fallback) {
  for (final value in values) {
    if (value.name == raw) return value;
  }
  return fallback;
}

/// Why [SavedChart.fromRow] gave up; caught there, never thrown out.
class _Unreadable implements Exception {
  final String what;

  const _Unreadable(this.what);

  @override
  String toString() => 'unreadable: $what';
}
