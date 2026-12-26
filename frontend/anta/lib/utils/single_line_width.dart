import 'package:material_ui/material_ui.dart';

/// Room left so that a label measured to fit exactly is not cut by the
/// engine's own rounding.
const double _fitMargin = 0.5;

/// The width [text] takes on one line where a `Text` of [style] is drawn under
/// [context]: at its text scale and with its bold text. In whole pixels, for a
/// caller that decides by it what still fits beside it.
///
/// It lays the text out, so a caller on a hot path keeps the answer.
double singleLineWidth(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: MediaQuery.boldTextOf(context)
          ? style.merge(const TextStyle(fontWeight: FontWeight.bold))
          : style,
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  try {
    return (painter.width + _fitMargin).ceilToDouble();
  } finally {
    painter.dispose();
  }
}
