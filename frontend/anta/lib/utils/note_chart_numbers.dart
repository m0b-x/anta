import 'calendar_check_numbers.dart';

/// How a number is written in a chart: the checks' grammar ([CheckNumbers])
/// and, around it, the two things a check does not read — a minus glued to
/// the number (`docs/note-charts-roadmap.md`, DX) and a full stop that
/// begins it (DY).
///
/// Both count only where two things hold, emphasis marks before them
/// skipped throughout:
///
/// 1. They open: at the start, after white space, or after one of
///    `( [ { : = | , ;`. A list of what lets them in and not of what keeps
///    them out, because everything else a note holds — a hyphen, a range
///    with a symbol unit — would otherwise turn a value into its tenth or its
///    negative.
/// 2. No number stands to their left: no digit before them in their own
///    word, nor, where they start it, in the word before the white space. A
///    minus between two numbers (`80 -85kg`, `80kg:-85kg`) is a range or a
///    list far more often than a sign, and a chart that shows the negative of
///    what is written fails silently. What starts anew lifts this: an opening
///    bracket, a table's `|` or a list's `,` or `;` directly before them, and
///    a word before the white space that ends in one of `, ; |` or in a
///    caption's `:` or `=` (`-5kg, -6kg`, `week 3: -0.8kg`).
///
/// Where nothing counts, a text reads as a check reads it.
///
/// Apart from [CheckNumbers] on purpose: a check's verdict is persisted
/// behaviour, while a chart's value is read again every time, so only the
/// chart may read `-5` as anything but 5.
abstract final class NoteChartNumbers {
  /// What a line blanks a date and hidden text with before its numbers are
  /// read. White space to an expression, and no line holds a break of its
  /// own: so what is glued to a date (`13.12.2026-5kg`) or to struck text is
  /// told from what stands after a space, and never opens. It ends a word and
  /// holds no digit, so a value below zero on a dated line keeps its sign.
  static const int blank = 0x0A;

  /// What stands before a sign or a full stop that counts, one alternative
  /// for each way in: a bracket, a table's bar or a list's mark, which start
  /// anew; a `:` or `=` at the end of a word with no digit; and the start of
  /// a word, with the line's start, a [blank], a word that ends in one of
  /// `, ; : = |` or a word with no digit before the white space.
  static const String _opening =
      r'(?:[(\[{,;|]|(?:^|\s)[^\s\d]*[:=]'
      r'|^|(?:^|\n|[,;:=|][*_]*|(?:^|\s)[^\s\d]+)[^\S\n]+)[*_]*';

  /// A minus that is a sign: `-` or U+2212, never a dash. The minus and the
  /// digit it is glued to come before the look behind, here and in
  /// [_markSource]: a long run of asterisks is walked once and not from each
  /// of its places, and a walk back through a word ends at the digit of the
  /// minus before, so a line's walks add up to its length.
  static const String _signSource =
      '[\\-\\u2212](?=\\.?\\d)(?<=$_opening[\\-\\u2212])';

  /// A full stop that begins a number, by itself or behind its sign. Never a
  /// comma, which separates far more often than it leads.
  static const String _markSource = '\\.(?=\\d)(?<=$_opening[\\-\\u2212]?\\.)';

  /// The grammar as a regular expression source, with no group of its own;
  /// it compiles only with `unicode`.
  static const String source =
      '(?:$_signSource)?(?:${CheckNumbers.numberSource}|$_markSource\\d+)';

  static final RegExp _sign = RegExp(_signSource, unicode: true);
  static final RegExp _mark = RegExp(_markSource, unicode: true);
  static final RegExp _number = RegExp(CheckNumbers.numberSource);
  static final RegExp _digits = RegExp(r'\d+');

  /// The number `text[start, end)`, one match of [source]. The sign is
  /// looked for before the digits even where the match left it out: in
  /// `kg -5` the expression spends the minus as the label's separator.
  static num read(String text, int start, int end) {
    final at = _isMinus(text.codeUnitAt(start)) ? start + 1 : start;
    return _signed(
      _valueOf(text.substring(at, end)),
      negative: _signEndsAt(text, at),
    );
  }

  /// The first number in `text[from, to)`, what a person's own pattern
  /// captured, and where its digits lie in [text]; null with none.
  ///
  /// The sign is judged inside the capture alone: a minus the pattern took
  /// counts whatever stands before it on the line, and one it left out does
  /// not. A mark is judged on the line, so `(\.\d+)` on `92.5` captures the
  /// decimals of a number and not a number of its own — on [undated], [text]
  /// to the offset with its dates blanked, since a date is no number to the
  /// left of one.
  static ({int start, int end, num value})? firstIn(
    String text,
    int from,
    int to, {
    required String undated,
  }) {
    final captured = text.substring(from, to);
    final number = _number.firstMatch(captured);
    if (number == null) return null;
    var start = number.start;
    var end = number.end;
    final mark = start - 1;
    if (mark >= 0 &&
        captured.codeUnitAt(mark) == _fullStop &&
        (_signEndsAt(captured, mark) ||
            _mark.matchAsPrefix(undated, from + mark) != null)) {
      end = _digits.matchAsPrefix(captured, start)!.end;
      start = mark;
    }
    return (
      start: from + start,
      end: from + end,
      value: _signed(
        _valueOf(captured.substring(start, end)),
        negative: _signEndsAt(captured, start),
      ),
    );
  }

  /// [text] as one number, or null when it is anything else. A whole text is
  /// no place in a line, so nothing before a comma can make it a separator:
  /// here it may lead as a full stop does.
  static num? parse(String text) {
    if (!_whole.hasMatch(text)) return null;
    final negative = _isMinus(text.codeUnitAt(0));
    return _signed(
      _valueOf(negative ? text.substring(1) : text),
      negative: negative,
    );
  }

  static final RegExp _whole = RegExp(
    '^[\\-\\u2212]?(?:${CheckNumbers.numberSource}|[.,]\\d+)\$',
  );

  static num _valueOf(String unsigned) => unsigned.startsWith(_marks)
      ? double.parse('0.${unsigned.substring(1)}')
      : CheckNumbers.parse(unsigned);

  static final RegExp _marks = RegExp('[.,]');

  /// A zero is never `-0.0`.
  static num _signed(num value, {required bool negative}) =>
      negative && value != 0 ? -value : value;

  /// Whether what starts at [at] stands directly behind a sign that counts.
  static bool _signEndsAt(String text, int at) =>
      at > 0 && _sign.matchAsPrefix(text, at - 1) != null;

  static const int _fullStop = 0x2E;

  static bool _isMinus(int unit) => unit == 0x2D || unit == 0x2212;
}
