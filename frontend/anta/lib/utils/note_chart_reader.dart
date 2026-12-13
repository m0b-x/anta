import 'package:equatable/equatable.dart';

import '../constants/calendar_check_metrics.dart';
import '../models/chart_note_readings.dart';
import '../models/saved_chart.dart';
import '../services/folder_search_service.dart';
import 'calendar_check_numbers.dart';
import 'calendar_check_pattern.dart';
import 'markdown_chunker.dart';
import 'markdown_color_syntax.dart';
import 'markdown_inline_grammar.dart';
import 'note_chart_dates.dart';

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

  const NoteChartSeriesRead({
    required this.readings,
    required this.linesWithoutDate,
    required this.problem,
  });

  @override
  List<Object?> get props => [readings, linesWithoutDate, problem];
}

/// Reads a note's text into dated values, one pass for every series of a
/// chart (§4.4).
///
/// Pure: it caches nothing — S4 owns the cache — writes nothing, and never
/// shares the checks' caches. It compiles each series' matcher once per
/// read through [CheckPattern.compile] and builds label mode's expression
/// through [CheckNumbers.labelExpression], so a chart's keys never take a
/// place in the readers' or the programs' caches the Checks page lives on.
abstract final class NoteChartReader {
  /// [text] read for [series], in their order, as the note [noteId].
  /// [monthFirst] is the chart's date order (L).
  static List<NoteChartSeriesRead> read({
    required String noteId,
    required String text,
    required List<ChartSeries> series,
    required bool monthFirst,
  }) {
    final scans = [for (final one in series) _SeriesScan(one)];
    if (text.isEmpty || scans.isEmpty) {
      return [for (final scan in scans) scan.result(noteId)];
    }
    final lines = text.split('\n');
    // Front matter is the chunker's own rule: only a closer below the first
    // property makes line 0's `---` an opener, which to a one-line step is a
    // rule — so the block it opens is seeded on the transition at line 0, as
    // the editor's line index seeds it.
    final frontMatter =
        MarkdownChunker.frontMatterEnd(lines.length, (index) => lines[index]) >
        0;
    var block = MarkdownChunker.outsideBlock;
    final dates = NoteChartDateState();
    for (var index = 0; index < lines.length; index++) {
      final folded = NoteChartDates.fold(lines[index]);
      final found = NoteChartDates.findIn(folded, monthFirst: monthFirst);
      // Every line moves both states, whatever is skipped afterwards.
      final day = dates.lineDay(folded, found);
      final before = block;
      block = index == 0 && frontMatter
          ? MarkdownChunker.insideFrontMatter
          : MarkdownChunker.blockStateAfter(folded, block);
      if (before != MarkdownChunker.outsideBlock ||
          block != MarkdownChunker.outsideBlock) {
        continue;
      }
      if (!_hasDigit(folded)) continue;
      String? hidden;
      String? dateless;
      for (final scan in scans) {
        if (scan.stopped) continue;
        final line = hidden ??= _withHiddenBlanked(folded);
        switch (scan.mode) {
          case ChartSeriesMode.label:
            scan.readLabel(
              dateless ??= _withDatesBlanked(line, found),
              index,
              day,
            );
          case ChartSeriesMode.pattern:
            scan.readPattern(line, found, index, day);
        }
      }
    }
    return [for (final scan in scans) scan.result(noteId)];
  }

  static bool _hasDigit(String line) {
    for (var i = 0; i < line.length; i++) {
      final unit = line.codeUnitAt(i);
      if (unit >= 0x30 && unit <= 0x39) return true;
    }
    return false;
  }

  /// [folded] with every date span blanked, so a year is never a weight and
  /// `13.12.2026 92.5kg (06.12.2026: 93.1kg)` does not lend a second day's
  /// digits. Blanks, not a cut: every offset stays the offset of the folded
  /// line.
  static String _withDatesBlanked(String folded, List<NoteChartDate> dates) {
    if (dates.isEmpty) return folded;
    final units = folded.codeUnits.toList(growable: false);
    for (final date in dates) {
      units.fillRange(date.start, date.end, _blank);
    }
    return String.fromCharCodes(units);
  }

  /// [folded] with the spans the note does not show as text blanked — the
  /// comment, struck and code runs `MarkdownInlineGrammar.tokenize` marks —
  /// so `~~93.5kg~~ 92.5kg` reads 92.5. The grammar is the only scanner:
  /// nothing here looks for a marker of its own.
  static String _withHiddenBlanked(String folded) {
    if (!folded.contains('%%') &&
        !folded.contains('~~') &&
        !folded.contains('`')) {
      return folded;
    }
    final units = folded.codeUnits.toList(growable: false);
    var blanked = false;
    void hide(int start, int end, int depth) {
      for (final token in MarkdownInlineGrammar.tokenize(
        folded,
        start: start,
        end: end,
        palette: MarkdownColorPalette.presets,
        depth: depth,
      )) {
        switch (token) {
          case InlineComment():
          case InlineCode():
            units.fillRange(token.start, token.end, _blank);
            blanked = true;
          case InlineEmphasis(:final kind)
              when kind == InlineEmphasisKind.strikethrough:
            units.fillRange(token.start, token.end, _blank);
            blanked = true;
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
    return blanked ? String.fromCharCodes(units) : folded;
  }

  static const int _blank = 0x20;
}

/// One series' state through one note's pass.
final class _SeriesScan {
  final ChartSeriesMode mode;

  /// Label mode: the folded label and the expression it reads with — the
  /// checks' own, so a chart and a check read a line alike.
  final String? _label;
  final RegExp? _expression;

  final CheckPatternProgram? _program;

  CheckPatternProblem? problem;

  /// Set once this series can read no more of the note: a key with a
  /// problem, or a pattern spent on it.
  bool stopped;

  final List<ChartReading> _readings = [];
  int _linesWithoutDate = 0;
  int _ranOutLines = 0;

  _SeriesScan._(
    this.mode, {
    String? label,
    RegExp? expression,
    CheckPatternProgram? program,
    this.problem,
    this.stopped = false,
  }) : _label = label,
       _expression = expression,
       _program = program;

  factory _SeriesScan(ChartSeries series) {
    if (series.mode == ChartSeriesMode.pattern) {
      final compiled = CheckPattern.compile(series.key);
      return _SeriesScan._(
        series.mode,
        program: compiled.program,
        problem: compiled.problem,
        stopped: compiled.program == null,
      );
    }
    final label = normalizeForSearch(series.key.trim());
    if (label.isEmpty) {
      return _SeriesScan._(
        series.mode,
        problem: CheckPatternProblem.empty,
        stopped: true,
      );
    }
    final expression = CheckNumbers.labelExpression(label);
    if (expression == null) {
      return _SeriesScan._(
        series.mode,
        problem: CheckPatternProblem.invalid,
        stopped: true,
      );
    }
    return _SeriesScan._(series.mode, label: label, expression: expression);
  }

  /// Label mode on [blanked] — the line with its dates and its hidden spans
  /// gone — where every match is a value (K), not a sum as a check's rule
  /// takes them.
  void readLabel(String blanked, int line, int? day) {
    final expression = _expression!;
    if (!blanked.contains(_label!)) return;
    var any = false;
    for (final match in expression.allMatches(blanked)) {
      final digits = match.group(1) ?? match.group(2);
      if (digits == null) continue;
      any = true;
      if (day != null) {
        _readings.add((
          day: day,
          value: CheckNumbers.parse(digits).toDouble(),
          line: line,
        ));
      }
    }
    if (any && day == null) _linesWithoutDate++;
  }

  /// Pattern mode on [blanked] — the line with its hidden spans gone but its
  /// dates in place, so a pattern may anchor on the date — dropping a value
  /// whose digits lie inside one.
  void readPattern(
    String blanked,
    List<NoteChartDate> dates,
    int line,
    int? day,
  ) {
    final program = _program!;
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
      final number = _numberOf(program, blanked, match);
      if (number == null) continue;
      if (_inDate(dates, number.start, number.end)) continue;
      any = true;
      if (day != null) {
        _readings.add((day: day, value: number.value, line: line));
      }
    }
    if (any && day == null) _linesWithoutDate++;
  }

  NoteChartSeriesRead result(String noteId) => NoteChartSeriesRead(
    readings: ChartNoteReadings(
      noteId: noteId,
      readings: List.unmodifiable(_readings),
    ),
    linesWithoutDate: _linesWithoutDate,
    problem: problem,
  );

  /// A match's value and where its digits lie: the first capture group that
  /// took part and holds a number (the checks' rule), else the whole match.
  static ({int start, int end, double value})? _numberOf(
    CheckPatternProgram program,
    String text,
    CheckPatternMatch match,
  ) {
    for (var group = 1; group <= program.groupCount; group++) {
      final from = match.startOf(group);
      if (from < 0) continue;
      final found = _number.firstMatch(
        text.substring(from, match.endOf(group)),
      );
      if (found != null) return _spanOf(found, from);
    }
    final whole = _number.firstMatch(text.substring(match.start, match.end));
    return whole == null ? null : _spanOf(whole, match.start);
  }

  static ({int start, int end, double value}) _spanOf(
    RegExpMatch match,
    int offset,
  ) => (
    start: offset + match.start,
    end: offset + match.end,
    value: CheckNumbers.parse(match.group(0)!).toDouble(),
  );

  static bool _inDate(List<NoteChartDate> dates, int start, int end) {
    for (final date in dates) {
      if (start < date.end && end > date.start) return true;
    }
    return false;
  }

  /// The number grammar as label mode compiles it — the published source, so
  /// a chart and a check read `92.500` the same (U).
  static final RegExp _number = RegExp(CheckNumbers.numberSource);
}
