import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../constants/markdown_constants.dart';
import 'markdown_chunker.dart';
import 'markdown_color_syntax.dart';
import 'markdown_inline_grammar.dart';
import 'markdown_line_shape.dart';
import 'markdown_link_patterns.dart';
import 'markdown_list_syntax.dart';

/// Configuration for editor width calculation
class EditorWidthConfig {
  final GlobalKey editorContainerKey;
  final GlobalKey? lineNumbersKey;
  final GlobalKey? scrollIndicatorKey;
  final double fontSize;
  final double lineHeight;

  /// Font family to use for text measurement.
  /// Must match the font family used by the code editor (re_editor).
  final String? fontFamily;

  /// Additional safety margin for font rendering differences
  final double safetyMargin;

  const EditorWidthConfig({
    required this.editorContainerKey,
    this.lineNumbersKey,
    this.scrollIndicatorKey,
    required this.fontSize,
    this.lineHeight = MarkdownConstants.lineHeight,
    this.fontFamily,
    this.safetyMargin = 2.0,
  });
}

/// Result of smart line breaking operation
class LineBreakResult {
  final List<String> lines;
  final int linesModified;

  /// Where each piece of the **last** source line starts, in that line's
  /// own coordinates: `lastLineSourceOffsets[i]` is the source offset the
  /// i-th of its pieces begins at, and the list's length is how many
  /// entries at the tail of [lines] that source line produced.
  ///
  /// A source line the breaker left alone — a fitting one, a fenced one,
  /// a line-led construct — reports `[0]`, its single piece. That is all
  /// a caller needs to map an offset on the last source line onto the
  /// output: find the last start at or before it, and subtract.
  ///
  /// Only the last line is tracked because only the last line carries a
  /// caret: recording every line would allocate per pasted line for an
  /// answer nobody reads.
  final List<int> lastLineSourceOffsets;

  const LineBreakResult({
    required this.lines,
    required this.linesModified,
    this.lastLineSourceOffsets = const <int>[0],
  });
}

/// Identity of an ASCII advance table: everything about the measuring style
/// that can move a glyph's advance.
typedef _AdvanceTableKey = (
  double fontSize,
  double lineHeight,
  String? fontFamily,
);

/// Utility class for calculating available text width in the editor
/// and measuring text pixel widths for paste line breaking.
///
/// Supports smart line breaking that:
/// - Skips code blocks (``` fenced blocks)
/// - Respects markdown syntax (links, images, inline code, bold/italic)
/// - Breaks at word boundaries when possible
class EditorWidthCalculator {
  final EditorWidthConfig config;

  /// Cached editor padding from the CodeEditor widget
  final EdgeInsets editorPadding;

  // Regex patterns for markdown syntax that shouldn't be broken
  static final _linkPattern = RegExp(r'\[([^\]]*)\]\([^)]+\)');
  static final _imagePattern = RegExp(r'!\[([^\]]*)\]\([^)]+\)');
  static final _inlineCodePattern = RegExp(r'`[^`]+`');
  static final _boldPattern = RegExp(r'\*\*[^*]+\*\*|__[^_]+__');
  static final _italicPattern = RegExp(r'\*[^*]+\*|_[^_]+_');

  /// Bare URL pattern shared with [LineBasedMarkdownBuilder] so the paste
  /// reformatter never splits a URL the preview would render as a link.
  static final _bareUrlPattern = MarkdownLinkPatterns.bareUrl;

  /// `[[title]]` protection shape, shared for the same reason: a wiki
  /// title holds spaces, so a width break lands inside one unless the
  /// construct is claimed as a protected range.
  ///
  /// Probed before [_linkPattern], the order the inline grammar uses for
  /// a doubled `[`. The two shapes can never claim the same start — a
  /// title admits no `]` and an inline link needs one right after its
  /// text — so `[[a](b)]]` keeps the link claim it has always had either
  /// way; matching the grammar's order just keeps the two readings of a
  /// doubled bracket described in one place.
  static final _wikiLinkPattern = MarkdownLinkPatterns.wikiLink;

  /// Cached TextPainter reused across measurements to avoid re-allocation.
  late final TextPainter _textPainter;

  /// Per-glyph advance tables for printable ASCII, keyed by the style triple
  /// that decides them. Static because the page builds a fresh calculator per
  /// paste while the font rarely changes, and bounded because a stale table
  /// costs 95 doubles: one paste sees one size, so eight is already generous.
  static final Map<_AdvanceTableKey, List<double>> _advanceTables = {};

  static const int _maxAdvanceTables = 8;
  static const int _asciiFirst = 0x20;
  static const int _asciiLast = 0x7E;

  /// Number of [measureTextWidth] layouts run so far.
  ///
  /// The pre-filter in [lineExceedsWidth] exists to keep this number flat for
  /// lines that obviously fit; the tests assert exactly that. One-off glyph
  /// measurements taken to build an advance table are deliberately not
  /// counted — they are per style, not per line.
  @visibleForTesting
  static int debugLayoutCount = 0;

  EditorWidthCalculator({required this.config, required this.editorPadding})
    : _textPainter = TextPainter(
        text: const TextSpan(text: ''),
        textDirection: ui.TextDirection.ltr,
        maxLines: 1,
      );

  /// Get the available width for text in the editor by measuring actual widget sizes
  double? getAvailableTextWidth() {
    // Measure the editor container width
    final containerWidth = _measureWidgetWidth(config.editorContainerKey);
    if (containerWidth == null) return null;

    // Measure line numbers width (if key provided and widget exists)
    final lineNumbersWidth = config.lineNumbersKey != null
        ? _measureWidgetWidth(config.lineNumbersKey!) ?? 0.0
        : 0.0;

    // NOTE: Scroll indicator width is NOT deducted here because the
    // editor's right padding (editorScrollbarPadding) already reserves
    // space for the scroll-progress indicator overlay.

    // Calculate total deduction
    final horizontalPadding = editorPadding.left + editorPadding.right;
    final totalDeduction =
        lineNumbersWidth + horizontalPadding + config.safetyMargin;

    final availableWidth = containerWidth - totalDeduction;

    return availableWidth > 0 ? availableWidth : null;
  }

  /// Measure the pixel width of a string using the editor's font
  double measureTextWidth(String text) {
    debugLayoutCount++;
    return _measureRaw(text);
  }

  /// Check if a line exceeds the available width.
  ///
  /// A paste asks this once per pasted line, and almost every line of an
  /// ordinary note obviously fits — so an all-printable-ASCII line is first
  /// summed from a per-glyph advance table (measured once per style, filled
  /// lazily per glyph) and only measured for real when that sum does not
  /// already settle it.
  ///
  /// **Why the sum is a safe "it fits" proof.** Shaping a run never makes it
  /// wider than the sum of its glyphs' isolated advances: ligatures merge
  /// glyphs and kerning is almost always negative, so the shaped width is at
  /// most the sum, except for the rare positive kerning pair — a sub-pixel
  /// adjustment already absorbed by [EditorWidthConfig.safetyMargin], which
  /// was deducted from [availableWidth] upstream. Each table entry is a
  /// painter measurement of its glyph alone, taken with the same style and
  /// the same painter as the whole-line measurement, so both sides of the
  /// comparison see the same fractional advances (`TextPainter.width` is not
  /// rounded to the pixel grid). Anything else — one non-ASCII code unit, or
  /// a sum that reaches [availableWidth] — falls through to the exact
  /// measurement, so the answer can only ever be the painter's.
  bool lineExceedsWidth(String lineText, double availableWidth) {
    if (lineText.isEmpty) return false;
    if (_asciiFitPrefix(lineText, availableWidth) == lineText.length) {
      return false;
    }
    return measureTextWidth(lineText) > availableWidth;
  }

  /// Length of the longest prefix of [text] that is all printable ASCII and
  /// whose summed table advances stay within [maxWidth] — so a prefix that
  /// **provably fits**, by the upper-bound argument on [lineExceedsWidth].
  ///
  /// Stops at the first non-ASCII code unit (that prefix still fits, it just
  /// cannot be extended), so a result equal to `text.length` means the whole
  /// string is settled: all ASCII and within the width.
  int _asciiFitPrefix(String text, double maxWidth) {
    final table = _advanceTable();
    double total = 0;
    for (int i = 0; i < text.length; i++) {
      final unit = text.codeUnitAt(i);
      if (unit < _asciiFirst || unit > _asciiLast) return i;
      final index = unit - _asciiFirst;
      var advance = table[index];
      if (advance < 0) {
        advance = _measureRaw(String.fromCharCode(unit));
        table[index] = advance;
      }
      total += advance;
      if (total > maxWidth) return i;
    }
    return text.length;
  }

  /// The advance table for this calculator's style, created empty (`-1` per
  /// glyph) on first use. Passing [_maxAdvanceTables] drops every table
  /// rather than tracking an LRU order: font changes come in bursts of one.
  List<double> _advanceTable() {
    final key = (config.fontSize, config.lineHeight, config.fontFamily);
    final existing = _advanceTables[key];
    if (existing != null) return existing;
    if (_advanceTables.length >= _maxAdvanceTables) _advanceTables.clear();
    final table = List<double>.filled(_asciiLast - _asciiFirst + 1, -1);
    _advanceTables[key] = table;
    return table;
  }

  /// Lay [text] out and read its width, without counting the layout: only
  /// per-line measurements belong in [debugLayoutCount].
  double _measureRaw(String text) {
    _textPainter.text = TextSpan(text: text, style: _getTextStyle());
    _textPainter.layout();
    return _textPainter.width;
  }

  /// Smart line breaking for all lines, respecting code blocks and markdown syntax.
  /// Returns the result with new lines and count of modified lines.
  ///
  /// [inCodeBlock] seeds the fence state: [lines] is usually a **slice**
  /// of a document (the lines a paste landed on), and a slice starting
  /// inside a fence body carries no opening delimiter of its own. Without
  /// the seed such a slice reads as ordinary prose and its code lines are
  /// hard-wrapped. [fenceOpener] is the packed opener of that fence
  /// ([MarkdownChunker.fenceOpenerOf]), so a ``` line pasted into a
  /// ```` ```` ```` or `~~~` body is not read as its closer; without it the
  /// seed is taken as ```. [blockState], when given, replaces both: the
  /// packed [MarkdownChunker.blockStateAfter] state the slice's first line
  /// is read in, so a slice inside a `%%` comment or a front matter is
  /// kept as written like a fence body.
  ///
  /// [firstLineKeep] is how many leading code units of the first line
  /// were there before the paste: no break lands inside them, so a paste
  /// reflows its own text and never the user's. The whitespace that ends
  /// them is still a word boundary — breaking there costs the kept text
  /// nothing but the space the break replaces.
  ///
  /// [nextLine] is the document line after the slice, so a pasted setext
  /// text line above an underline already in the note stays whole too.
  LineBreakResult breakLinesSmartly(
    List<String> lines,
    double maxWidth, {
    bool inCodeBlock = false,
    int? fenceOpener,
    int firstLineKeep = 0,
    String? nextLine,
    int? blockState,
  }) {
    final result = <String>[];
    int linesModified = 0;
    int fence =
        blockState ??
        (inCodeBlock
            ? fenceOpener ?? MarkdownChunker.fenceOpenerOf('```')
            : MarkdownChunker.outsideBlock);
    List<int> lastLineSourceOffsets = const <int>[0];

    for (int index = 0; index < lines.length; index++) {
      final line = lines[index];
      final bool isLast = index == lines.length - 1;
      if (isLast) lastLineSourceOffsets = const <int>[0];

      // Step the block grammar the editor's index steps, so a lead only
      // `trim` strips (a no-break space) toggles nothing and a fence line
      // inside a `%%` comment opens nothing.
      final next = MarkdownChunker.blockStateAfter(line, fence);
      if (next != fence) {
        fence = next;
        result.add(line);
        continue;
      }

      // A fence, comment or front matter body is kept as written.
      if (fence != MarkdownChunker.outsideBlock) {
        result.add(line);
        continue;
      }

      // Check if line needs breaking
      if (line.isEmpty || !lineExceedsWidth(line, maxWidth)) {
        result.add(line);
        continue;
      }

      // Line-led constructs (horizontal rules, money rows, headings,
      // quotes/callouts, table rows) are never width-broken: the split
      // tail would lose the lead marker and the construct's meaning with
      // it. List items neither: a tail would fall out of the item as
      // plain text, while the editor already wraps an item's content
      // under a hanging indent. Checked only for lines that would actually
      // break, so fitting lines never pay the shape probes. A run that is
      // a rule past a lead only `trim` strips stays whole too: it is prose
      // on screen, but every cut tail would be a bare rule.
      // A setext pair neither: a cut text line leaves only its last piece
      // the heading, and a cut `===` run reads its tail as prose.
      if (MarkdownLineShape.isLineLedConstruct(line) ||
          MarkdownLineShape.isHorizontalRule(line.trimLeft()) ||
          MarkdownListSyntax.scanListShape(line) >= 0 ||
          MarkdownLineShape.setextUnderlineLevel(line) != 0 ||
          MarkdownLineShape.setextLevelOf(
                line,
                isLast ? nextLine : lines[index + 1],
              ) >
              0) {
        result.add(line);
        continue;
      }

      // Break the line respecting markdown syntax. The width test above
      // already settled it, so the breaker never re-measures it on entry.
      final List<int>? pieceOffsets = isLast ? <int>[] : null;
      final brokenLines = _breakLineRespectingMarkdown(
        line,
        maxWidth,
        knownExceeds: true,
        pieceOffsets: pieceOffsets,
        keepPrefix: index == 0 ? _keptPrefixEnd(line, firstLineKeep) : 0,
      );
      if (brokenLines.length > 1) {
        linesModified++;
      }
      if (pieceOffsets != null && pieceOffsets.isNotEmpty) {
        lastLineSourceOffsets = pieceOffsets;
      }
      result.addAll(brokenLines);
    }

    return LineBreakResult(
      lines: result,
      linesModified: linesModified,
      lastLineSourceOffsets: lastLineSourceOffsets,
    );
  }

  /// Break a single line respecting markdown syntax.
  ///
  /// [knownExceeds] says the caller has already established that [line] is
  /// wider than [maxWidth] — [breakLinesSmartly] always has, since that is
  /// how it decided to call here at all — so the first loop test is taken
  /// on trust and the whole line is measured once instead of twice. A line
  /// that does fit still comes back as `[line]`, whether the loop skips its
  /// first turn or never runs at all.
  ///
  /// [pieceOffsets], when given, collects the source offset every returned
  /// piece starts at, so a caller can map an offset on [line] onto the
  /// piece that now holds it. The gaps between consecutive entries are the
  /// break points *plus* what the break dropped there: the trailing spaces
  /// `trimRight` took off the emitted piece and the leading ones
  /// `trimLeft` took off the remainder.
  ///
  /// [keepPrefix] protects `[0, keepPrefix)` like any markdown construct.
  List<String> _breakLineRespectingMarkdown(
    String line,
    double maxWidth, {
    bool knownExceeds = false,
    List<int>? pieceOffsets,
    int keepPrefix = 0,
  }) {
    if (line.isEmpty) return [line];

    // Find all protected ranges (markdown syntax that shouldn't be broken)
    final protectedRanges = _findProtectedRanges(line, keepPrefix: keepPrefix);

    final result = <String>[];
    var remaining = line;
    var offset = 0;
    var exceeds = knownExceeds;

    while (remaining.isNotEmpty &&
        (exceeds || lineExceedsWidth(remaining, maxWidth))) {
      exceeds = false;
      // Find the optimal break point
      int breakPoint = findBreakPoint(remaining, maxWidth);

      if (breakPoint <= 0) {
        // Can't fit even one character, force at least one
        breakPoint = 1;
      }

      // Adjust break point to respect protected ranges
      breakPoint = _adjustBreakPointForProtectedRanges(
        offset,
        breakPoint,
        protectedRanges,
        remaining.length,
      );

      // Try to break at a word boundary (space) if possible
      // but only if it doesn't put us inside a protected range
      final spaceIndex = remaining.lastIndexOf(' ', breakPoint);
      if (spaceIndex > 0) {
        final adjustedSpaceIndex = _adjustBreakPointForProtectedRanges(
          offset,
          spaceIndex,
          protectedRanges,
          remaining.length,
        );
        if (adjustedSpaceIndex == spaceIndex) {
          breakPoint = spaceIndex;
        }
      }

      // Ensure we make progress
      if (breakPoint <= 0) breakPoint = 1;

      pieceOffsets?.add(offset);
      result.add(remaining.substring(0, breakPoint).trimRight());
      // Track the leading-whitespace `trimLeft` strips so `offset` stays in
      // sync with the original-line coordinates that `protectedRanges` is
      // expressed in. Without this correction, breaking at a space before a
      // protected range (e.g. the space before a URL) leaves `offset` one
      // short, and the next iteration's protected-range check would be
      // off-by-one inside the URL — splitting it mid-token.
      final preTrimSuffix = remaining.substring(breakPoint);
      remaining = preTrimSuffix.trimLeft();
      offset += breakPoint + (preTrimSuffix.length - remaining.length);
    }

    if (remaining.isNotEmpty) {
      pieceOffsets?.add(offset);
      result.add(remaining);
    }

    return result;
  }

  /// Where the kept prefix of [line] ends once the whitespace closing it
  /// is let go: [keep] clamped to the line, minus trailing spaces.
  static int _keptPrefixEnd(String line, int keep) {
    int end = keep.clamp(0, line.length);
    while (end > 0 && line.codeUnitAt(end - 1) == 0x20) {
      end--;
    }
    return end;
  }

  /// Find all ranges in the line that shouldn't be broken (markdown syntax)
  List<_Range> _findProtectedRanges(String line, {int keepPrefix = 0}) {
    final ranges = <_Range>[if (keepPrefix > 0) _Range(0, keepPrefix)];

    // Find all patterns and add their ranges.
    // Images must come before links (they share the [text](url) syntax),
    // and wiki links likewise (see _wikiLinkPattern for why the order is
    // the grammar's).
    // Bare URLs come last so a markdown link [text](https://...) is
    // already covered by _linkPattern and the URL portion is not
    // double-counted.
    for (final pattern in [
      _imagePattern,
      _wikiLinkPattern,
      _linkPattern,
      _inlineCodePattern,
      _boldPattern,
      _italicPattern,
      _bareUrlPattern,
    ]) {
      for (final match in pattern.allMatches(line)) {
        ranges.add(_Range(match.start, match.end));
      }
    }

    // A `%%…%%` comment closes on its own line only, so a break inside one
    // would leave two unclosed, literal halves showing the hidden text.
    // Its extent is the inline grammar's (comments are atoms there, so
    // the palette never moves one).
    if (line.contains('%%')) {
      for (final token in MarkdownInlineGrammar.tokenize(
        line,
        palette: MarkdownColorPalette.presets,
      )) {
        if (token is InlineComment) ranges.add(_Range(token.start, token.end));
      }
    }

    // Sort by start position and merge overlapping ranges
    ranges.sort((a, b) => a.start.compareTo(b.start));
    return _mergeOverlappingRanges(ranges);
  }

  /// Merge overlapping ranges
  List<_Range> _mergeOverlappingRanges(List<_Range> ranges) {
    if (ranges.isEmpty) return ranges;

    final merged = <_Range>[ranges.first];

    for (int i = 1; i < ranges.length; i++) {
      final current = ranges[i];
      final last = merged.last;

      if (current.start <= last.end) {
        // Overlapping or adjacent, merge
        merged[merged.length - 1] = _Range(
          last.start,
          current.end > last.end ? current.end : last.end,
        );
      } else {
        merged.add(current);
      }
    }

    return merged;
  }

  /// Adjust break point to not break inside protected markdown ranges
  int _adjustBreakPointForProtectedRanges(
    int lineOffset,
    int breakPoint,
    List<_Range> protectedRanges,
    int remainingLength,
  ) {
    final absoluteBreakPoint = lineOffset + breakPoint;

    for (final range in protectedRanges) {
      // If break point is inside a protected range, move it before the range
      if (absoluteBreakPoint > range.start && absoluteBreakPoint < range.end) {
        final adjustedBreakPoint = range.start - lineOffset;
        // Prefer breaking just before the protected range.
        if (adjustedBreakPoint > 0) {
          return adjustedBreakPoint;
        }
        // Can't break before — try breaking just after the range.
        final afterRange = range.end - lineOffset;
        if (afterRange < remainingLength) {
          return afterRange;
        }
        // The protected range covers the rest of `remaining` (e.g. a bare
        // URL that fills the line end with no trailing text).  Signal that
        // no break is possible by returning `remainingLength`; the caller
        // will emit the whole remaining as one unbroken line and exit the
        // while loop.
        return remainingLength;
      }
    }

    return breakPoint;
  }

  /// How many leading characters of [text] fit within [maxWidth].
  ///
  /// The search is seeded with the ASCII prefix that provably fits (see
  /// [_asciiFitPrefix]) rather than with 0. Since prefix widths grow with
  /// length, the largest fitting prefix is at or past that seed, so the
  /// binary search above it converges on exactly the same answer — it just
  /// starts with a chunk of the range already ruled in, which for a line
  /// only slightly over the width collapses the search to one or two
  /// layouts. Non-ASCII text seeds at the first non-ASCII code unit and so
  /// searches as before.
  @visibleForTesting
  int findBreakPoint(String text, double maxWidth) {
    int low = _asciiFitPrefix(text, maxWidth);
    int high = text.length;

    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      final substring = text.substring(0, mid);
      if (measureTextWidth(substring) <= maxWidth) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }

    return low;
  }

  TextStyle _getTextStyle() {
    return TextStyle(
      fontSize: config.fontSize,
      height: config.lineHeight,
      fontFamily: config.fontFamily,
    );
  }

  double? _measureWidgetWidth(GlobalKey key) {
    final renderBox = key.currentContext?.findRenderObject() as RenderBox?;
    return renderBox?.size.width;
  }
}

/// Simple range class for tracking protected text ranges
class _Range {
  final int start;
  final int end;

  const _Range(this.start, this.end);
}
