import 'calendar_check_numbers.dart';

/// How a number is written in a chart: the checks' grammar ([CheckNumbers])
/// and, around it, the two things a check does not read — a minus glued to
/// the number (`docs/note-charts-roadmap.md`, DX) and a decimal mark that
/// begins it (DY).
///
/// Apart from [CheckNumbers] on purpose: a check's verdict is persisted
/// behaviour, while a chart's value is read again every time, so only the
/// chart may read `-5` as anything but 5. The reader's two modes and the goal
/// field all read through here, so a goal is typed as a value is written.
abstract final class NoteChartNumbers {
  /// What label mode blanks a date with. White space to the expression, as
  /// the blanks of a hidden span are, and no line holds a break of its own:
  /// so a minus or a mark glued to a date (`13.12.2026-5kg`) is still told
  /// from one that stands after a space.
  static const int dateBlank = 0x0A;

  /// A minus that is a sign: `-` or U+2212, never a dash, and not glued to
  /// what makes it a hyphen or a range.
  static const String _signSource = r'(?<![\p{L}\p{N})\]\n])[\-\u2212]';

  /// A number without its sign. After a letter, a digit or another mark a
  /// `.` or `,` is punctuation, as it is to a check.
  static const String _bodySource =
      '(?:${CheckNumbers.numberSource}'
      r'|(?<![\p{L}\p{N}.,\n])[.,]\d+)';

  /// The grammar as a regular expression source, with no group of its own;
  /// it compiles only with `unicode`.
  static const String source = '(?:$_signSource)?$_bodySource';

  static final RegExp _sign = RegExp(_signSource, unicode: true);
  static final RegExp _body = RegExp(_bodySource, unicode: true);
  static final RegExp _whole = RegExp('^$source\$', unicode: true);

  /// The number `text[start, end)`, one match of [source] or of its unsigned
  /// part. The sign is looked for before the digits even where the match
  /// left it out: in `kg -5` the expression spends the minus as the label's
  /// separator. A zero is never `-0.0`.
  static num read(String text, int start, int end) {
    final at = _isMinus(text.codeUnitAt(start)) ? start + 1 : start;
    final body = text.substring(at, end);
    final num value = body.startsWith(_mark)
        ? double.parse('0.${body.substring(1)}')
        : CheckNumbers.parse(body);
    final signed =
        value != 0 &&
        at > 0 &&
        _isMinus(text.codeUnitAt(at - 1)) &&
        _sign.matchAsPrefix(text, at - 1) != null;
    return signed ? -value : value;
  }

  /// The first number in `text[from, to)`, what a person's own pattern
  /// captured, and where its digits lie in [text]; null with none.
  ///
  /// The sign is judged inside the capture alone: a minus the pattern took
  /// counts whatever stands before it on the line, and one it left out does
  /// not. A mark is judged on the line, so `(\.\d+)` on `92.5` captures the
  /// decimals of a number and not a number of its own.
  static ({int start, int end, num value})? firstIn(
    String text,
    int from,
    int to,
  ) {
    final match = _body.allMatches(text.substring(0, to), from).firstOrNull;
    if (match == null) return null;
    return (
      start: match.start,
      end: match.end,
      value: read(
        text.substring(from, to),
        match.start - from,
        match.end - from,
      ),
    );
  }

  /// [text] as one number, or null when it is anything else.
  static num? parse(String text) =>
      _whole.hasMatch(text) ? read(text, 0, text.length) : null;

  static final RegExp _mark = RegExp('[.,]');

  static bool _isMinus(int unit) => unit == 0x2D || unit == 0x2212;
}
