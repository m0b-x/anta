import 'package:equatable/equatable.dart';

import '../constants/calendar_check_metrics.dart';
import '../constants/chart_limits.dart';
import '../models/chart_note_readings.dart';
import '../models/saved_chart.dart';
import '../services/folder_search_service.dart';
import 'calendar_check_numbers.dart';
import 'calendar_check_pattern.dart';
import 'ghost_text.dart';
import 'markdown_chunker.dart';
import 'markdown_color_syntax.dart';
import 'markdown_inline_grammar.dart';
import 'note_chart_date_format.dart';
import 'note_chart_dates.dart';
import 'note_chart_numbers.dart';

/// What one note's text gave one series of a chart
/// (`docs/note-charts-roadmap.md` §4.4): the readings
/// [ChartSeriesReading.fold] takes, and what the preview's count line says
/// beside their number (§4.8).
final class NoteChartSeriesRead extends Equatable {
  final ChartNoteReadings readings;

  /// Lines on which the key found a value but which carried no date, so
  /// they give no point (B). A line counts once however many values it
  /// held.
  final int linesWithoutDate;

  /// Why this series read nothing, or stopped reading: an empty key, a
  /// pattern the guard refuses, or a pattern that ran out of budget on
  /// [CheckMetrics.patternRanOutLimit] of this note's lines — the checks'
  /// "too slow", since what it says is that the expression is too dear for
  /// the text it is pointed at.
  final CheckPatternProblem? problem;

  /// Dated lines with a digit — and in label mode the label — that one of
  /// the series' phrases left out (BW), counted without a scan: the proof,
  /// under the value's preview, that a phrase does what it was typed for
  /// (`dates.md` L41).
  final int linesLeftOut;

  const NoteChartSeriesRead({
    required this.readings,
    required this.linesWithoutDate,
    required this.problem,
    this.linesLeftOut = 0,
  });

  @override
  List<Object?> get props => [
    readings,
    linesWithoutDate,
    problem,
    linesLeftOut,
  ];
}

/// Reads a note's text into dated values, one pass for every series of a
/// chart (§4.4).
///
/// Pure: it caches nothing — S4 owns the cache — writes nothing, and never
/// shares the checks' caches. [prepare] compiles a chart's series once
/// through [CheckPattern.compile] and builds label mode's expression through
/// [CheckNumbers.labelExpression], so a chart's keys never take a place in
/// the readers' or the programs' caches the Checks page lives on, and every
/// note of the chart is [read] with the same programs.
abstract final class NoteChartReader {
  /// [series] compiled once for a whole chart, with the chart's date
  /// [format] — null for "Any date" (§11, BR). A chart's notes are all read
  /// with one of these, so eight notes of four series cost four compiles and
  /// not thirty-two.
  static NoteChartScan prepare(
    List<ChartSeries> series, {
    NoteChartDateFormat? format,
  }) => NoteChartScan._([
    for (final one in series) _SeriesMatcher.of(one),
  ], format);

  /// [text] read for [scan]'s series, in their order, as the note [noteId]:
  /// a [start]ed run taken to its end, so a whole read and a run advanced in
  /// steps are one implementation and can never differ.
  static List<NoteChartSeriesRead> read(
    NoteChartScan scan, {
    required String noteId,
    required String text,
  }) {
    final run = start(scan, noteId: noteId, text: text);
    while (!run.advance(_unbounded)) {}
    return run.finish();
  }

  /// A read of [text] for [scan]'s series that advances by whole lines, a
  /// budget of characters at a time (§16 DP), so a caller on the UI isolate
  /// can give the turn back inside one long note and not only between notes.
  static NoteChartRun start(
    NoteChartScan scan, {
    required String noteId,
    required String text,
  }) => NoteChartRun._(scan, noteId, text);

  /// One note read for [series] — [prepare] and [read] in one call, for a
  /// caller with a single note to read.
  static List<NoteChartSeriesRead> readOnce({
    required String noteId,
    required String text,
    required List<ChartSeries> series,
    NoteChartDateFormat? format,
  }) => read(
    prepare(series, format: format),
    noteId: noteId,
    text: text,
  );

  /// How many dates [text] holds written in each of [formats], in their
  /// order (§11, BX): one pass, on the lines a read reads — a fenced, `%%`
  /// or front-matter line, and what the note does not show as text, count
  /// nothing, as they date nothing. A date that fits two formats counts for
  /// both.
  static List<int> countDates(String text, List<NoteChartDateFormat> formats) {
    final counts = List<int>.filled(formats.length, 0);
    if (text.isEmpty || formats.isEmpty) return counts;
    final frontMatter =
        MarkdownChunker.frontMatterEnd(_unbounded, _lineReader(text)) > 0;
    var block = MarkdownChunker.outsideBlock;
    for (var at = 0, index = 0; at <= text.length; index++) {
      final br = text.indexOf('\n', at);
      final raw = br < 0 ? text.substring(at) : text.substring(at, br);
      final folded = NoteChartDates.fold(raw);
      final before = block;
      block = index == 0 && frontMatter
          ? MarkdownChunker.insideFrontMatter
          : MarkdownChunker.blockStateAfter(folded, block);
      if (before == MarkdownChunker.outsideBlock &&
          block == MarkdownChunker.outsideBlock &&
          _hasDigit(folded)) {
        final line = _blanked(folded, _hiddenSpans(folded));
        for (var i = 0; i < formats.length; i++) {
          counts[i] += NoteChartDates.findIn(line, format: formats[i]).length;
        }
      }
      if (br < 0) break;
      at = br + 1;
    }
    return counts;
  }

  /// A line count no note reaches, handed to
  /// [MarkdownChunker.frontMatterEnd] with a reader that answers `''` past
  /// the end: blank is neither a property nor a closer, so the scan stops
  /// exactly where the true count would stop it, having read only the block
  /// (the plain text's own trick).
  static const int _unbounded = 1 << 30;

  /// [text]'s lines on demand, cheapest when asked for in order.
  static String Function(int) _lineReader(String text) {
    var index = 0;
    var at = 0;
    return (int wanted) {
      if (wanted < index) {
        index = 0;
        at = 0;
      }
      while (index < wanted && at <= text.length) {
        final br = text.indexOf('\n', at);
        at = br < 0 ? text.length + 1 : br + 1;
        index++;
      }
      if (at > text.length) return '';
      final br = text.indexOf('\n', at);
      return br < 0 ? text.substring(at) : text.substring(at, br);
    };
  }

  static bool _hasDigit(String line) {
    for (var i = 0; i < line.length; i++) {
      final unit = line.codeUnitAt(i);
      if (unit >= 0x30 && unit <= 0x39) return true;
    }
    return false;
  }

  /// The line pattern mode reads: a check's own input — accents folded, case
  /// kept — blanked at the same [spans].
  ///
  /// [folded] is the blanked, fully folded line, and the dates and the spans
  /// are its offsets, so the two must agree in length. They differ only
  /// where `toLowerCase` changes a line's length (a locale case such as
  /// `İ`); that line is read fully folded, since blanking the wrong text is
  /// worse than folding a case the matcher folds anyway.
  static String _patternLine(String raw, List<int> spans, String folded) {
    final kept = NoteChartDates.foldKeepingCase(raw);
    return kept.length == folded.length ? _blanked(kept, spans) : folded;
  }

  /// The spans of a line that cut it (BV) and that are never a value, under
  /// a chart's own format: its own dates [found] and what "Any date" reads
  /// there, [anyDate], by its own rules — so `2026-12-06` under `dd.MM.yyyy`
  /// still ends the line's values and never lends them `2026`. Only [found]
  /// dates the line; the spans may overlap, sorted by where they start.
  static List<NoteChartDate> _dateLike(
    List<NoteChartDate> found,
    List<NoteChartDate> anyDate,
  ) {
    if (anyDate.isEmpty) return found;
    if (found.isEmpty) return anyDate;
    return [...found, ...anyDate]..sort((a, b) => a.start - b.start);
  }

  /// Where the line's second date starts (BV): the first of [dateLike] past
  /// the end of the date the line reads first — [found]'s, else the first
  /// date-like span — or null when there is none.
  static int? _secondDate(
    List<NoteChartDate> found,
    List<NoteChartDate> dateLike,
  ) {
    if (dateLike.isEmpty) return null;
    final first = found.isEmpty ? dateLike.first : found.first;
    for (final date in dateLike) {
      if (date.start >= first.end) return date.start;
    }
    return null;
  }

  /// [folded] with every date span blanked, so a year is never a weight and
  /// `13.12.2026 92.5kg (06.12.2026: 93.1kg)` does not lend a second day's
  /// digits. Blanks, not a cut: every offset stays the offset of the folded
  /// line — and [NoteChartNumbers.blank], which still says a date stood
  /// there to a minus glued to it.
  static String _withDatesBlanked(String folded, List<NoteChartDate> dates) {
    if (dates.isEmpty) return folded;
    final units = folded.codeUnits.toList(growable: false);
    for (final date in dates) {
      units.fillRange(date.start, date.end, NoteChartNumbers.blank);
    }
    return String.fromCharCodes(units);
  }

  /// The spans of [folded] the note does not show as text — the comment,
  /// struck and code runs `MarkdownInlineGrammar.tokenize` marks — as flat
  /// `start, end` pairs, so one walk of the grammar serves both the folded
  /// line and the case-kept one. The grammar is the only scanner: nothing
  /// here looks for a marker of its own, and the three markers it probes for
  /// first are a presence test, not a scan.
  static List<int> _hiddenSpans(String folded) {
    if (!folded.contains('%%') &&
        !folded.contains('~~') &&
        !folded.contains('`')) {
      return const [];
    }
    // Found once for the whole line: every nested range would otherwise
    // re-scan the line for `{{` runs at its own depth.
    final ghosts = GhostText.mightContain(folded)
        ? GhostText.findGhosts(folded)
        : const <GhostMatch>[];
    final spans = <int>[];
    void hide(int start, int end, int depth) {
      for (final token in MarkdownInlineGrammar.tokenize(
        folded,
        start: start,
        end: end,
        ghosts: ghosts,
        palette: MarkdownColorPalette.presets,
        depth: depth,
      )) {
        switch (token) {
          case InlineComment():
          case InlineCode():
            spans.add(token.start);
            spans.add(token.end);
          case InlineEmphasis(:final kind)
              when kind == InlineEmphasisKind.strikethrough:
            spans.add(token.start);
            spans.add(token.end);
          case InlineEmphasis(:final contentStart, :final innerEnd):
            hide(contentStart, innerEnd, depth + 1);
          case InlineColor(:final innerStart, :final innerEnd):
            hide(innerStart, innerEnd, depth + 1);
          case InlineLink(:final textStart, :final textEnd):
            hide(textStart, textEnd, depth + 1);
          default:
            break;
        }
      }
    }

    hide(0, folded.length, 0);
    return spans;
  }

  /// [text] with each `start, end` pair of [spans] blanked with [unit] — a
  /// space, except where numbers are read: there [NoteChartNumbers.blank]
  /// tells what is glued to hidden text from what stands after a space. A
  /// date and a pattern are found on the spaced line, since a break changes
  /// what a `.` matches.
  static String _blanked(String text, List<int> spans, {int unit = _blank}) {
    if (spans.isEmpty) return text;
    final units = text.codeUnits.toList(growable: false);
    for (var i = 0; i < spans.length; i += 2) {
      units.fillRange(spans[i], spans[i + 1], unit);
    }
    return String.fromCharCodes(units);
  }

  static const int _blank = 0x20;
}

/// A chart's series compiled once, with its date format: what [prepare]
/// answers and [read] takes, so every note of one chart is read with the same
/// programs (§4.4).
final class NoteChartScan {
  final List<_SeriesMatcher> _matchers;

  /// The only way a date is read in this chart, or null for "Any date"
  /// (§11, BS).
  final NoteChartDateFormat? format;

  const NoteChartScan._(this._matchers, this.format);

  /// How many series this reads, in their chart's order — the length of
  /// every [NoteChartReader.read]'s answer.
  int get length => _matchers.length;
}

/// One note's read in progress (§16 DP): [advance] it until it answers true,
/// then [finish] it. Every line first moves the block and the date state,
/// whatever is skipped afterwards (§4.4), so where a step ends changes
/// nothing a line gives.
final class NoteChartRun {
  final String _noteId;
  final String _text;
  final NoteChartDateFormat? _format;
  final List<_SeriesScan> _scans;

  /// The series not yet stopped: none left ends the read early.
  int _running;

  /// Whether line 0's `---` opens front matter: the chunker's own rule, read
  /// lazily — only a closer below the first property makes it an opener,
  /// which to a one-line step is a rule — so the block it opens is seeded on
  /// the transition at line 0, as the editor's line index seeds it.
  final bool _frontMatter;

  int _block = MarkdownChunker.outsideBlock;
  final NoteChartDateState _dates = NoteChartDateState();

  /// Where the next line starts in the text, and its index.
  int _at = 0;
  int _index = 0;
  bool _done;

  /// A text with nothing to read — empty, or every key with a problem — is
  /// finished before it starts: no front-matter probe, no line read.
  factory NoteChartRun._(NoteChartScan scan, String noteId, String text) {
    final scans = [for (final one in scan._matchers) _SeriesScan(one)];
    var running = 0;
    for (final one in scans) {
      if (!one.stopped) running++;
    }
    final done = text.isEmpty || running == 0;
    return NoteChartRun._of(
      noteId,
      text,
      scan.format,
      scans,
      running: running,
      frontMatter:
          !done &&
          MarkdownChunker.frontMatterEnd(
                NoteChartReader._unbounded,
                NoteChartReader._lineReader(text),
              ) >
              0,
      done: done,
    );
  }

  NoteChartRun._of(
    this._noteId,
    this._text,
    this._format,
    this._scans, {
    required int running,
    required bool frontMatter,
    required bool done,
  }) : _running = running,
       _frontMatter = frontMatter,
       _done = done;

  /// Reads whole lines until the characters passed, line breaks included,
  /// reach [chars] — always at least one line; true once the note is
  /// finished: its last line read, or every series stopped. Counted in
  /// characters and not lines (§16 DP), because a few lines of long prose
  /// can be a whole note under the isolate threshold.
  bool advance(int chars) {
    final text = _text;
    final format = _format;
    final stop = _at + chars;
    for (var first = true; !_done && (first || _at < stop); first = false) {
      final index = _index;
      final br = text.indexOf('\n', _at);
      final raw = br < 0 ? text.substring(_at) : text.substring(_at, br);
      final folded = NoteChartDates.fold(raw);
      final before = _block;
      _block = index == 0 && _frontMatter
          ? MarkdownChunker.insideFrontMatter
          : MarkdownChunker.blockStateAfter(folded, _block);
      final reads =
          before == MarkdownChunker.outsideBlock &&
          _block == MarkdownChunker.outsideBlock;
      if (!reads) {
        // A fenced, commented or front-matter line is literal: the inline
        // grammar does not reach it, so its dates are the plain folded
        // line's, and they move the heading slots alone.
        _dates.lineDay(
          folded,
          NoteChartDates.findIn(folded, format: format),
          reads: false,
        );
      } else {
        final spans = NoteChartReader._hiddenSpans(folded);
        // A date the note does not show as text dates nothing (§4.4's rule,
        // which covers a date at least as much as a value), so the dates are
        // read off the blanked line and never off `folded`.
        final line = NoteChartReader._blanked(folded, spans);
        final found = NoteChartDates.findIn(line, format: format);
        final day = _dates.lineDay(line, found, reads: true, shape: folded);
        if (NoteChartReader._hasDigit(line)) {
          final dateLike = format == null
              ? found
              : NoteChartReader._dateLike(found, NoteChartDates.findIn(line));
          // A value written after a second date is that day's, not this
          // line's, and one line never feeds two days (BV).
          final secondDate = NoteChartReader._secondDate(found, dateLike);
          String? marked;
          String? dateless;
          String? kept;
          String numbers() => marked ??= NoteChartReader._blanked(
            line,
            spans,
            unit: NoteChartNumbers.blank,
          );
          String undated() => dateless ??= NoteChartReader._withDatesBlanked(
            numbers(),
            dateLike,
          );
          for (final one in _scans) {
            if (one.stopped) continue;
            if (one.skips(folded)) {
              one.leaveOut(day, undated);
              continue;
            }
            switch (one.mode) {
              case ChartSeriesMode.label:
                one.readLabel(undated(), index, day, secondDate);
              case ChartSeriesMode.pattern:
                one.readPattern(
                  kept ??= NoteChartReader._patternLine(raw, spans, line),
                  numbers(),
                  undated(),
                  dateLike,
                  index,
                  day,
                  secondDate,
                );
            }
            if (one.stopped) _running--;
          }
        }
      }
      _index++;
      if (br < 0 || _running == 0) {
        _done = true;
      } else {
        _at = br + 1;
      }
    }
    return _done;
  }

  /// What the note gave each series, in [NoteChartScan]'s order: the whole
  /// read once [advance] has answered true.
  List<NoteChartSeriesRead> finish() => [
    for (final one in _scans) one.result(_noteId),
  ];
}

/// One series' matcher, compiled once for a whole chart.
final class _SeriesMatcher {
  final ChartSeriesMode mode;

  /// Label mode: the folded label and the expression it reads with — the
  /// checks' own over a chart's numbers ([NoteChartNumbers.source]), so a
  /// chart and a check find a label alike and differ only in a value that
  /// opens with a sign or a full stop.
  final String? label;
  final RegExp? expression;

  final CheckPatternProgram? program;

  /// What stops this series before it reads a line: an empty key, or a
  /// pattern the guard refuses.
  final CheckPatternProblem? problem;

  /// The series' [ChartSeries.skip] phrases, folded as a line is, the empty
  /// ones gone (BW).
  final List<String> skip;

  const _SeriesMatcher._(
    this.mode, {
    this.label,
    this.expression,
    this.program,
    this.problem,
    this.skip = const [],
  });

  factory _SeriesMatcher.of(ChartSeries series) {
    final skip = [
      for (final phrase in series.skip)
        if (normalizeForSearch(phrase.trim()) case final folded
            when folded.isNotEmpty)
          folded,
    ];
    if (series.mode == ChartSeriesMode.pattern) {
      final compiled = CheckPattern.compile(series.key);
      return _SeriesMatcher._(
        series.mode,
        program: compiled.program,
        problem: compiled.problem,
        skip: skip,
      );
    }
    final label = normalizeForSearch(series.key.trim());
    if (label.isEmpty) {
      return _SeriesMatcher._(series.mode, problem: CheckPatternProblem.empty);
    }
    final expression = CheckNumbers.labelExpression(
      label,
      number: NoteChartNumbers.source,
    );
    if (expression == null) {
      return _SeriesMatcher._(
        series.mode,
        problem: CheckPatternProblem.invalid,
      );
    }
    return _SeriesMatcher._(
      series.mode,
      label: label,
      expression: expression,
      skip: skip,
    );
  }
}

/// One series' state through one note's pass, over the matcher the chart
/// compiled once.
final class _SeriesScan {
  final _SeriesMatcher _matcher;

  CheckPatternProblem? problem;

  /// Set once this series can read no more of the note: a key with a
  /// problem, or a pattern spent on it.
  bool stopped;

  final List<ChartReading> _readings = [];
  int _linesWithoutDate = 0;
  int _linesLeftOut = 0;
  int _ranOutLines = 0;

  _SeriesScan(this._matcher)
    : problem = _matcher.problem,
      stopped = _matcher.expression == null && _matcher.program == null;

  ChartSeriesMode get mode => _matcher.mode;

  /// Whether [folded] — the whole folded line, what the note hides included,
  /// so a phrase in a `%%` comment marks a line without showing — holds one
  /// of this series' phrases, which leaves the line out of this series
  /// alone (BW).
  ///
  /// A phrase is a whole word or words, as a label is: no letter and no
  /// digit may touch it on either side, so `rest` leaves out `rest day` and
  /// `(rest)` but not `interest` or `restart`.
  bool skips(String folded) {
    for (final phrase in _matcher.skip) {
      for (
        var at = folded.indexOf(phrase);
        at >= 0;
        at = folded.indexOf(phrase, at + 1)
      ) {
        final end = at + phrase.length;
        if ((at == 0 || !_isWordAt(folded, at - 1)) &&
            (end == folded.length || !_isWordAt(folded, end))) {
          return true;
        }
      }
    }
    return false;
  }

  static final RegExp _wordUnit = RegExp(r'[\p{L}\p{N}]', unicode: true);

  /// The edge label mode's expression asks for, so a phrase and a label
  /// agree about what touches them.
  static bool _isWordAt(String t, int index) => _wordUnit.hasMatch(t[index]);

  /// A line one of the phrases left out (BW), which gives this series
  /// nothing and is never scanned, so it spends no pattern's budget. It is
  /// counted for the preview (L41) where the reader would have looked for a
  /// value — a dated line with a digit, the caller's own test, and in label
  /// mode one that holds the label off its [dateless] line — the same in
  /// both modes, whatever the key would have found there.
  void leaveOut(int? day, String Function() dateless) {
    if (day == null) return;
    if (mode == ChartSeriesMode.label &&
        !dateless().contains(_matcher.label!)) {
      return;
    }
    _linesLeftOut++;
  }

  /// Label mode on [blanked] — the line with its dates and its hidden spans
  /// gone — where every match is a value (K), not a sum as a check's rule
  /// takes them. A digit run too long to be finite (`num.parse` answers
  /// infinity for it), or one past [ChartLimits.valueMaxMagnitude] on either
  /// side of zero, is no value in either mode, nor a line without a date: no
  /// axis can place it honestly, and the checks' parser stays as it is. A
  /// value whose digits start at or after [secondDate] is dropped (BV).
  void readLabel(String blanked, int line, int? day, int? secondDate) {
    final expression = _matcher.expression!;
    if (!blanked.contains(_matcher.label!)) return;
    var any = false;
    for (final match in expression.allMatches(blanked)) {
      final labelFirst = match.group(1);
      final digits = labelFirst ?? match.group(2);
      if (digits == null) continue;
      // Group 1 ends the match (the label first), group 2 starts it.
      final start = labelFirst != null
          ? match.end - labelFirst.length
          : match.start;
      if (secondDate != null && start >= secondDate) continue;
      final value = NoteChartNumbers.read(
        blanked,
        start,
        start + digits.length,
      ).toDouble();
      if (!_isReading(value)) continue;
      any = true;
      if (day != null) _readings.add((day: day, value: value, line: line));
    }
    _account(any, day);
  }

  void _account(bool any, int? day) {
    if (any && day == null) _linesWithoutDate++;
  }

  static bool _isReading(double value) =>
      value.abs() < ChartLimits.valueMaxMagnitude;

  /// Pattern mode on [blanked] — the line with its hidden spans gone but its
  /// dates in place, so a pattern may anchor on the date — dropping a value
  /// whose digits lie inside one, or start at or after [secondDate] (BV).
  /// Its numbers are read off [numbers], the same line to the offset, which
  /// still tells hidden text from a space, and a leading full stop is judged
  /// on [undated], that line with its dates blanked as label mode reads it.
  void readPattern(
    String blanked,
    String numbers,
    String undated,
    List<NoteChartDate> dates,
    int line,
    int? day,
    int? secondDate,
  ) {
    final program = _matcher.program!;
    final scan = program.scan(blanked);
    if (scan.ranOut) {
      _ranOutLines++;
      if (_ranOutLines >= CheckMetrics.patternRanOutLimit) {
        problem = CheckPatternProblem.tooSlow;
        stopped = true;
      }
      return;
    }
    var any = false;
    for (final match in scan.matches) {
      final number = _numberOf(program, numbers, undated, match);
      if (number == null) continue;
      final value = number.value.toDouble();
      if (!_isReading(value)) continue;
      if (_inDate(dates, number.start, number.end)) continue;
      if (secondDate != null && number.start >= secondDate) continue;
      any = true;
      if (day != null) _readings.add((day: day, value: value, line: line));
    }
    _account(any, day);
  }

  NoteChartSeriesRead result(String noteId) => NoteChartSeriesRead(
    readings: ChartNoteReadings(
      noteId: noteId,
      readings: List.unmodifiable(_readings),
    ),
    linesWithoutDate: _linesWithoutDate,
    problem: problem,
    linesLeftOut: _linesLeftOut,
  );

  /// A match's value and where its digits lie: the first capture group that
  /// took part and holds a number (the checks' rule), else the whole match.
  static ({int start, int end, num value})? _numberOf(
    CheckPatternProgram program,
    String text,
    String undated,
    CheckPatternMatch match,
  ) {
    for (var group = 1; group <= program.groupCount; group++) {
      final from = match.startOf(group);
      final to = match.endOf(group);
      if (from < 0 || to < from) continue;
      final found = NoteChartNumbers.firstIn(text, from, to, undated: undated);
      if (found != null) return found;
    }
    return NoteChartNumbers.firstIn(
      text,
      match.start,
      match.end,
      undated: undated,
    );
  }

  static bool _inDate(List<NoteChartDate> dates, int start, int end) {
    for (final date in dates) {
      if (start < date.end && end > date.start) return true;
    }
    return false;
  }
}
