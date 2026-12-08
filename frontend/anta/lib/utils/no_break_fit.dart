/// The no-break space the labels bind a figure to its unit and a word to its
/// figure with (`CheckLabels`, `ReportLabels`).
const String _noBreak = ' ';

/// A stretch the paragraph cannot break inside: no ordinary space, no line
/// break.
final RegExp _run = RegExp(r'[^ \t\n\r]+');

/// A word bound to the figure it introduces ("mindestens 150") — the bind
/// that costs least to give back, since the figure stays with its unit.
final RegExp _weakBind = RegExp(r'(?<=[\p{L}.]) (?=\d)', unicode: true);

/// [text] with the no-break spaces of every run wider than [maxWidth] given
/// back as breaks (decision EA of the checks record): where a bound run
/// cannot fit its line the paragraph has no break to take and breaks inside
/// a word ("mindestens 15|0 Min."), which reads worse than the binds'
/// stranded figure. A run gives back its word→figure binds first, then,
/// for each piece still too wide, every bind of that piece — the one
/// before a separator's dot (`ReportLabels.separator`) included, so a word
/// wider than its line on its own can start the next line with the dot.
///
/// It gives back U+00A0 alone, the one bind the checks' labels use: a run
/// bound with another no-break character (U+202F, U+2060) is kept whole,
/// however wide.
///
/// [widthOf] measures a run as it is drawn — the caller's style and scale.
/// A run that fits is kept as it was, and no character but a no-break space
/// ever changes; a text without one comes back as the same instance,
/// unmeasured, so a caller can draw the words it was given unchanged.
String unbindToFit(
  String text, {
  required double maxWidth,
  required double Function(String run) widthOf,
}) {
  if (!text.contains(_noBreak)) return text;
  var changed = false;
  final fitted = text.splitMapJoin(
    _run,
    onMatch: (match) {
      final run = match[0]!;
      final fit = _fitRun(run, maxWidth, widthOf);
      if (!identical(fit, run)) changed = true;
      return fit;
    },
    onNonMatch: (gap) => gap,
  );
  return changed ? fitted : text;
}

String _fitRun(
  String run,
  double maxWidth,
  double Function(String run) widthOf,
) {
  if (!run.contains(_noBreak) || widthOf(run) <= maxWidth) return run;
  return run
      .replaceAll(_weakBind, ' ')
      .splitMapJoin(
        ' ',
        onNonMatch: (piece) =>
            piece.contains(_noBreak) && widthOf(piece) > maxWidth
            ? piece.replaceAll(_noBreak, ' ')
            : piece,
      );
}
