import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show RichText;
import 'package:flutter_test/flutter_test.dart';

/// Every text under [of] that is cut, each as `"text": why` — more lines
/// than it may hold, taller than the box it was given, or a line broken
/// inside a word. Measure with real fonts (`loadGoldenFonts`): the test
/// font's square glyphs break most German words at 2.0 on a phone. The
/// texts in [except] are not judged.
List<String> textCuts(
  WidgetTester tester,
  Finder of, {
  Set<String> except = const {},
}) {
  final letter = RegExp(r'[\p{L}\p{N}]', unicode: true);
  final cuts = <String>[];
  for (final element
      in find.descendant(of: of, matching: find.byType(RichText)).evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final text = paragraph.text.toPlainText();
    if (text.trim().isEmpty || except.contains(text)) continue;
    if (paragraph.didExceedMaxLines) {
      cuts.add('"$text": more lines than it may hold');
      continue;
    }
    final painter = TextPainter(
      text: paragraph.text,
      textAlign: paragraph.textAlign,
      textDirection: paragraph.textDirection,
      textScaler: paragraph.textScaler,
      maxLines: paragraph.maxLines,
      locale: paragraph.locale,
      strutStyle: paragraph.strutStyle,
      textWidthBasis: paragraph.textWidthBasis,
      textHeightBehavior: paragraph.textHeightBehavior,
    )..layout(maxWidth: paragraph.constraints.maxWidth);
    try {
      if (painter.height - paragraph.size.height > precisionErrorTolerance) {
        cuts.add(
          '"$text": ${painter.height} tall in a box of '
          '${paragraph.size.height}',
        );
        continue;
      }
      var offset = 0;
      while (offset < text.length) {
        final end = painter.getLineBoundary(TextPosition(offset: offset)).end;
        if (end <= offset || end >= text.length) break;
        if (letter.hasMatch(text[end - 1]) && letter.hasMatch(text[end])) {
          cuts.add('"$text": broken inside a word');
          break;
        }
        offset = end;
      }
    } finally {
      painter.dispose();
    }
  }
  return cuts;
}
