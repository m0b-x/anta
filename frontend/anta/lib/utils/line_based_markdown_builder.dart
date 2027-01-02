import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/markdown_constants.dart';
import '../core/mac_layout.dart';
import 'ghost_text.dart';
import 'markdown_callout_syntax.dart';
import 'markdown_chunker.dart';
import 'markdown_color_syntax.dart';
import 'markdown_inline_grammar.dart';
import 'markdown_line_height_calculator.dart';
import 'markdown_line_shape.dart';
import 'markdown_link_patterns.dart';
import 'markdown_list_syntax.dart';
import 'markdown_money_syntax.dart';
import 'money_display_config.dart';

typedef LinkTapCallback = void Function(String url);

/// A tap on the task box spanning `[start, end)`. [isChecked] is whether
/// the box is marked — done or a custom state such as `[-]` — so a
/// caller that writes `[ ]` for a marked box and `[x]` otherwise clears a
/// custom state instead of ticking it, as the editor's tap does.
typedef CheckboxTapCallback = void Function(int start, int end, bool isChecked);

/// Invoked when a ghost-text run is engaged in the preview. [start] and
/// [end] are absolute source offsets covering the whole `{{ … }}` run
/// (markers included) so the caller can delete it and navigate.
typedef GhostTapCallback = void Function(int start, int end);

/// Invoked when a `#tag` is tapped in the preview. [tag] is the full
/// matched token including the leading `#`, so the caller can search for
/// it verbatim across notes.
typedef TagTapCallback = void Function(String tag);

/// Invoked when a `[[note]]` wiki link is tapped in the preview. [title]
/// is the raw text between the brackets, untrimmed, so the caller owns
/// how a note name is matched.
typedef WikiLinkTapCallback = void Function(String title);

/// Invoked when a `$$` total or `$?` net-change row is tapped in the
/// preview. [lineIndex] identifies the tapped money line so the caller
/// can collect and present the ledger entries feeding its value.
typedef MoneyTapCallback = void Function(int lineIndex);

/// Style configuration for line-based markdown rendering.
class LineMarkdownStyle {
  final double baseFontSize;
  final Color textColor;
  final Color primaryColor;
  final Color codeBackground;
  final Color blockquoteColor;
  final Color highlightColor;
  final Color currentHighlightColor;

  /// The letters of the current match, where its ground asks for others than
  /// the text around it has. Null leaves them theirs.
  final Color? currentHighlightTextColor;

  /// What every run of the current match has, and by which the view looks up
  /// where that match is drawn: its offset in the source cannot say.
  TextStyle get currentMatchStyle => TextStyle(
    backgroundColor: currentHighlightColor,
    color: currentHighlightTextColor,
  );

  /// Colour for ghost-text placeholders (`{{ … }}`): the text colour at
  /// [MarkdownConstants.hintTextAlpha], the editor's ghost tone.
  final Color ghostColor;

  /// Background colour for `==highlighted==` ("marker"/highlighter) text.
  /// Distinct from [highlightColor] (search) so the two never read the
  /// same.
  final Color markColor;

  /// Whether the active theme is dark. Lets the renderer pick the
  /// light/dark variant of semantic palettes (e.g. callout accents)
  /// without re-deriving brightness from a colour's luminance.
  final bool isDark;

  /// Renders `#`-headings at [baseFontSize] instead of their `h*Scale`
  /// multiple (weight is kept). For compact surfaces that clamp to one or
  /// two lines — calendar day-panel rows — where a full-size `# Leg day`
  /// would blow the row open. Purely a size decision: the grammar, the
  /// marker stripping and every other construct are untouched.
  final bool flattenHeadings;

  const LineMarkdownStyle({
    required this.baseFontSize,
    required this.textColor,
    required this.primaryColor,
    required this.codeBackground,
    required this.blockquoteColor,
    required this.highlightColor,
    required this.currentHighlightColor,
    this.currentHighlightTextColor,
    required this.ghostColor,
    required this.markColor,
    required this.isDark,
    this.flattenHeadings = false,
  });

  factory LineMarkdownStyle.fromTheme(
    ThemeData theme,
    double fontSize, {
    bool flattenHeadings = false,
    Color? textColor,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    final base = textColor ?? theme.textTheme.bodyLarge?.color ?? Colors.black;
    return LineMarkdownStyle(
      baseFontSize: fontSize,
      textColor: base,
      primaryColor: theme.colorScheme.primary,
      codeBackground: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
      blockquoteColor: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
      highlightColor: theme.colorScheme.primaryContainer,
      // The Mac turns the current match around: a tint that a link stays
      // legible on tells too little from the other matches.
      currentHighlightColor: MacLayout.active
          ? theme.colorScheme.tertiary
          : theme.colorScheme.primary.withValues(alpha: 0.5),
      currentHighlightTextColor: MacLayout.active
          ? theme.colorScheme.onTertiary
          : null,
      ghostColor: base.withValues(alpha: MarkdownConstants.hintTextAlpha),
      markColor: isDark
          ? MarkdownConstants.markBackgroundDark
          : MarkdownConstants.markBackgroundLight,
      isDark: isDark,
      flattenHeadings: flattenHeadings,
    );
  }
}

/// Renders markdown line-by-line for precise scroll positioning.
/// Lines are grouped into chunks for better performance with large documents.
///
/// Line shape comes from [MarkdownLineShape] and inline structure from
/// [MarkdownInlineGrammar] — the same modules the live editor consumes,
/// so the two surfaces never disagree about what a line or a run is.
///
/// Performance optimizations for large documents (100k+ lines):
/// - LRU cache limits memory usage for chunk spans
/// - Lazy code block detection (computed per-chunk, not upfront)
/// - Adaptive chunk sizing based on document size
/// - Line offsets computed once, lines split lazily
class LineBasedMarkdownBuilder {
  final LineMarkdownStyle style;
  final LinkTapCallback? onLinkTap;
  final CheckboxTapCallback? onCheckboxTap;
  final GhostTapCallback? onGhostTap;
  final TagTapCallback? onTagTap;

  /// Opens the note a tapped `[[note]]` names. Null leaves wiki links
  /// rendered but inert, so a read-only surface allocates no recognizer
  /// for them.
  final WikiLinkTapCallback? onWikiLinkTap;
  final MoneyTapCallback? onMoneyTap;
  final List<TextRange>? searchHighlights;
  final int? currentHighlightIndex;

  /// The money ledger's display configuration — master switch, start
  /// balance, currency, localized error strings — as one value-equal
  /// object. Display-only inputs: parsing and arithmetic stay
  /// currency-agnostic. When disabled, `$` lines never enter the money
  /// dispatch branch and the ledger fold in [prepare] is skipped.
  final MoneyDisplayConfig moneyConfig;

  /// Resolved colour set for `{name:text}` runs and `==name:text==`
  /// highlights. Presets-only unless the user defined custom colours.
  final MarkdownColorPalette colorPalette;

  /// Number of lines per chunk - configurable for balance between precision and performance
  final int linesPerChunk;

  /// Maximum number of chunks to keep in cache (LRU eviction)
  static const int _maxCachedChunks = 50;

  /// Threshold for "large document" optimizations
  static const int _largeDocumentThreshold = 10000;

  // Precomputed line offsets for fast lookup
  List<int> _lineOffsets = [];
  String _source = '';

  /// Lazily populated lines - only extracted when needed
  List<String>? _lines;
  int _lineCount = 0;

  /// LRU cache for built chunk spans (chunkIndex -> spans)
  /// Uses a simple LRU by tracking access order
  final Map<int, List<InlineSpan>> _chunkCache = {};
  final List<int> _cacheAccessOrder = [];

  /// Cache for gesture recognizers to prevent memory leaks
  final Map<String, TapGestureRecognizer> _linkRecognizers = {};
  final Map<int, TapGestureRecognizer> _checkboxRecognizers = {};

  /// The subset of [_linkRecognizers] built for ghost runs. A ghost
  /// nested in link text keeps its own recognizer when the link wraps
  /// the subtree, mirroring the editor's zone precedence where ghosts
  /// win over every other zone. Membership is identity-based, so this
  /// must be kept in step with [_linkRecognizers] on every eviction.
  final Set<TapGestureRecognizer> _ghostRecognizers = {};

  /// Sparse, sorted, non-overlapping list of multi-line blocks (e.g.
  /// fenced code). Single-line content is represented implicitly (any
  /// line not covered by a span is its own one-line block), so this
  /// stays O(number of multi-line blocks) regardless of document size.
  ///
  /// Drives two things: (1) code-fence membership lookups (replacing
  /// the old per-chunk code-block state caches) and (2) block-aligned
  /// chunk boundaries so an atomic block is never bisected by a chunk.
  List<MarkdownBlock> _multiLineBlocks = const [];

  /// Start line (inclusive) of each chunk. Chunk `i` spans
  /// `[_chunkStartLines[i], _chunkStartLines[i + 1])` with the final
  /// chunk ending at [_lineCount]. Built once in [prepare] by walking
  /// blocks so boundaries land on block edges (atomic blocks are kept
  /// whole; splittable blocks like code fences may still be divided).
  List<int> _chunkStartLines = const [];

  /// Display value (cents) for each money line, keyed by line index:
  /// the running balance after the line, or for `$?` delta lines the
  /// net change since the last `$=` anchor. `null` when the note has no
  /// money lines. Computed once per [prepare] by folding
  /// [MarkdownMoneySyntax] ops top to bottom, so chunk rebuilds always
  /// read a consistent whole-document ledger.
  Map<int, int>? _moneyValues;

  LineBasedMarkdownBuilder({
    required this.style,
    this.onLinkTap,
    this.onCheckboxTap,
    this.onGhostTap,
    this.onTagTap,
    this.onWikiLinkTap,
    this.onMoneyTap,
    this.searchHighlights,
    this.currentHighlightIndex,
    this.moneyConfig = MoneyDisplayConfig.disabled,
    this.colorPalette = MarkdownColorPalette.presets,
    this.linesPerChunk = 10,
  });

  /// Precompute line offsets for the source text.
  /// For large documents, lines are extracted lazily to reduce memory pressure.
  /// Returns list of lines for rendering.
  List<String> prepare(String source) {
    _source = source;
    clearCache(); // Also disposes recognizers and clears code block cache

    // Compute line offsets in a single pass without splitting
    // This is O(n) but doesn't allocate 100k string objects
    _lineOffsets = [0];
    _lineCount = 0;

    for (int i = 0; i < source.length; i++) {
      if (source.codeUnitAt(i) == 10) {
        // '\n'
        _lineOffsets.add(i + 1);
        _lineCount++;
      }
    }
    // Account for last line if no trailing newline
    if (source.isEmpty || source.codeUnitAt(source.length - 1) != 10) {
      _lineCount++;
    }

    // For small documents, pre-split lines (faster access)
    // For large documents, extract lazily to save memory
    if (_lineCount < _largeDocumentThreshold) {
      _lines = source.split('\n');
    } else {
      _lines = null; // Will extract on demand
    }

    // Classify multi-line blocks (fenced code today) and compute
    // block-aligned chunk boundaries via the shared chunker so the
    // editor's debug overlay can reproduce identical boundaries.
    _buildChunkLayout();

    // Fold the money ledger after block classification so fence-inert
    // lines are known. One pass over the source; only `$`-led lines
    // outside multi-line blocks pay for a parse.
    _computeMoneyLedger();

    return _lines ?? [];
  }

  /// Folds every money line's op into a running balance, top to bottom
  /// (grammar + arithmetic from [MarkdownMoneySyntax], shared with the
  /// editor's line index). The lead-character probe reads [_source]
  /// directly so non-money lines allocate nothing even on large
  /// documents.
  void _computeMoneyLedger() {
    _moneyValues = null;
    if (!moneyConfig.enabled) return;
    Map<int, int>? values;
    // All fold rules (error-inertness, history/checkpoint appends,
    // period moves) live in [MoneyFold] — never inline them here.
    final fold = MoneyFold(moneyConfig.startCents);
    final source = _source;
    for (var i = 0; i < _lineCount; i++) {
      final start = _lineOffsets[i];
      final end = i + 1 < _lineOffsets.length
          ? _lineOffsets[i + 1] - 1
          : source.length;
      if (!MarkdownMoneySyntax.leadsWithMoneyInRange(source, start, end)) {
        continue;
      }
      if (_blockForLine(i) != null) continue;
      final m = MarkdownMoneySyntax.parse(_getLine(i));
      if (m == null) continue;
      (values ??= <int, int>{})[i] = fold.step(m);
    }
    _moneyValues = values;
  }

  /// Delegates to [MarkdownChunker] to classify multi-line blocks and
  /// compute the block-aligned chunk table. [linesPerChunk] is already
  /// the adaptive size chosen by [MarkdownRenderService], so it is used
  /// directly as the chunk target here.
  void _buildChunkLayout() {
    final layout = MarkdownChunker.computeLayout(
      lineCount: _lineCount,
      chunkSize: linesPerChunk,
      lineAt: _getLine,
    );
    _multiLineBlocks = layout.blocks;
    _chunkStartLines = layout.chunkStartLines;
  }

  /// Get a specific line by index (lazy extraction for large docs)
  String _getLine(int lineIndex) {
    if (_lines != null) {
      return lineIndex < _lines!.length ? _lines![lineIndex] : '';
    }

    // Lazy extraction from source
    if (lineIndex < 0 || lineIndex >= _lineCount) return '';

    final start = _lineOffsets[lineIndex];
    final end = lineIndex + 1 < _lineOffsets.length
        ? _lineOffsets[lineIndex + 1] -
              1 // -1 to exclude newline
        : _source.length;

    if (start >= _source.length) return '';
    return _source.substring(start, end.clamp(start, _source.length));
  }

  /// Returns the multi-line block covering [lineIndex], or `null` when
  /// the line is plain single-line content. O(log n) binary search
  /// over the sparse [_multiLineBlocks] list.
  MarkdownBlock? _blockForLine(int lineIndex) {
    final blocks = _multiLineBlocks;
    if (blocks.isEmpty) return null;
    int low = 0;
    int high = blocks.length - 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final b = blocks[mid];
      if (lineIndex < b.startLine) {
        high = mid - 1;
      } else if (lineIndex >= b.endLine) {
        low = mid + 1;
      } else {
        return b;
      }
    }
    return null;
  }

  /// The number of chunks. Driven by the block-aligned chunk table.
  int get chunkCount => _chunkStartLines.length;

  /// First source line (inclusive) of [chunkIndex].
  int chunkStartLine(int chunkIndex) {
    if (chunkIndex < 0 || chunkIndex >= _chunkStartLines.length) return 0;
    return _chunkStartLines[chunkIndex];
  }

  /// Number of source lines contained in [chunkIndex].
  int chunkLineCount(int chunkIndex) {
    if (chunkIndex < 0 || chunkIndex >= _chunkStartLines.length) return 0;
    final start = _chunkStartLines[chunkIndex];
    final end = chunkIndex + 1 < _chunkStartLines.length
        ? _chunkStartLines[chunkIndex + 1]
        : _lineCount;
    return end - start;
  }

  /// The chunk index that contains [lineIndex]. O(log n) binary search
  /// over [_chunkStartLines] — replaces the former
  /// `lineIndex ~/ linesPerChunk` assumption now that chunks are
  /// block-aligned and may hold variable line counts.
  int chunkIndexForLine(int lineIndex) {
    final starts = _chunkStartLines;
    if (starts.length <= 1) return 0;
    int low = 0;
    int high = starts.length - 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (lineIndex < starts[mid]) {
        high = mid - 1;
      } else if (mid + 1 < starts.length && lineIndex >= starts[mid + 1]) {
        low = mid + 1;
      } else {
        return mid;
      }
    }
    return (low).clamp(0, starts.length - 1);
  }

  /// Whether this is a large document with lazy optimizations
  bool get isLargeDocument => _lineCount >= _largeDocumentThreshold;

  /// Total line count
  int get lineCount => _lineCount;

  /// Get chunk index for a given source offset.
  /// Uses binary search for O(log n) performance.
  int getChunkIndexForOffset(int sourceOffset) {
    final lineIndex = getLineIndexForOffset(sourceOffset);
    return chunkIndexForLine(lineIndex);
  }

  /// Get line index for a given source offset.
  int getLineIndexForOffset(int sourceOffset) {
    int low = 0;
    int high = _lineCount - 1;

    while (low < high) {
      final mid = (low + high + 1) >> 1;
      if (sourceOffset < _lineOffsets[mid]) {
        high = mid - 1;
      } else {
        low = mid;
      }
    }

    return low;
  }

  /// Get the source offset range for a given line index.
  List<int> getLineOffsetRange(int lineIndex) {
    if (lineIndex < 0 || lineIndex >= _lineCount) return [0, 0];
    return [
      _lineOffsets[lineIndex],
      // Nothing follows a last line without a line break.
      lineIndex + 1 < _lineOffsets.length
          ? _lineOffsets[lineIndex + 1]
          : _source.length,
    ];
  }

  /// Get the source offset range for a given chunk index.
  List<int> getChunkOffsetRange(int chunkIndex) {
    final startLine = chunkStartLine(chunkIndex);
    final endLine = startLine + chunkLineCount(chunkIndex);

    if (startLine >= _lineOffsets.length - 1) return [0, 0];

    final startOffset = _lineOffsets[startLine];
    final endOffset = endLine < _lineOffsets.length
        ? _lineOffsets[endLine]
        : _lineOffsets.last;

    return [startOffset, endOffset];
  }

  /// Build spans for a chunk of lines (cached with LRU eviction).
  List<InlineSpan> buildChunk(int chunkIndex) {
    // Check cache first and update LRU order
    if (_chunkCache.containsKey(chunkIndex)) {
      _updateCacheAccess(chunkIndex);
      return _chunkCache[chunkIndex]!;
    }

    final startLine = chunkStartLine(chunkIndex);
    final endLine = startLine + chunkLineCount(chunkIndex);

    final spans = <InlineSpan>[];

    for (int i = startLine; i < endLine; i++) {
      if (i >= _lineCount) break;

      final line = _getLine(i);
      final lineSpan = buildLine(line, i, chunkIndex);

      spans.add(lineSpan);

      // Add newline between lines (except after last line in chunk)
      if (i < endLine - 1) {
        spans.add(const TextSpan(text: '\n'));
      }
    }

    _addToCache(chunkIndex, spans);
    return spans;
  }

  /// Add chunk to cache with LRU eviction
  void _addToCache(int chunkIndex, List<InlineSpan> spans) {
    // Evict oldest if at capacity
    while (_cacheAccessOrder.length >= _maxCachedChunks) {
      final oldestChunk = _cacheAccessOrder.removeAt(0);
      _chunkCache.remove(oldestChunk);
      // Also clean up related recognizers for this chunk
      _cleanupChunkRecognizers(oldestChunk);
    }

    _chunkCache[chunkIndex] = spans;
    _cacheAccessOrder.add(chunkIndex);
  }

  /// Update LRU access order
  void _updateCacheAccess(int chunkIndex) {
    _cacheAccessOrder.remove(chunkIndex);
    _cacheAccessOrder.add(chunkIndex);
  }

  /// Clean up recognizers for a specific chunk
  void _cleanupChunkRecognizers(int chunkIndex) {
    final startLine = chunkStartLine(chunkIndex);
    final endLine = startLine + chunkLineCount(chunkIndex);

    // Remove checkbox recognizers for this chunk's lines
    for (int i = startLine; i < endLine; i++) {
      final recognizer = _checkboxRecognizers.remove(i);
      recognizer?.dispose();
    }

    // Remove link/wiki/tag/ghost recognizers whose source offset falls
    // inside this chunk. Every offset-keyed prefix — link:, img:, tag:,
    // wiki:, ghost: — spells that offset as parts[1], which is what the
    // range test reads; money: keys are line-index keyed and stay out of
    // the prune.
    _linkRecognizers.removeWhere((key, recognizer) {
      if (key.startsWith('link:') ||
          key.startsWith('img:') ||
          key.startsWith('tag:') ||
          key.startsWith('wiki:') ||
          key.startsWith('ghost:')) {
        // Check if the offset falls within this chunk
        final parts = key.split(':');
        if (parts.length >= 2) {
          final offset = int.tryParse(parts[1]);
          if (offset != null) {
            final chunkStart = _lineOffsets[startLine];
            final chunkEnd = endLine < _lineOffsets.length
                ? _lineOffsets[endLine]
                : _source.length;
            if (offset >= chunkStart && offset < chunkEnd) {
              _ghostRecognizers.remove(recognizer);
              recognizer.dispose();
              return true;
            }
          }
        }
      }
      return false;
    });
  }

  /// Clear the span cache and dispose gesture recognizers
  void clearCache() {
    _chunkCache.clear();
    _cacheAccessOrder.clear();
    // Dispose all gesture recognizers to prevent memory leaks
    for (final recognizer in _linkRecognizers.values) {
      recognizer.dispose();
    }
    _linkRecognizers.clear();
    _ghostRecognizers.clear();
    for (final recognizer in _checkboxRecognizers.values) {
      recognizer.dispose();
    }
    _checkboxRecognizers.clear();
  }

  /// Dispose all resources - call when builder is no longer needed
  void dispose() {
    _isDisposed = true;
    clearCache();
  }

  bool _isDisposed = false;

  /// [tap], which names a place in the text, for as long as that is the one
  /// prepared. What was drawn of it stays on the screen until the next frame and
  /// goes on answering, disposed or not, while another text has something else
  /// in that place.
  VoidCallback _whilePrepared(VoidCallback tap) => () {
    if (!_isDisposed) tap();
  };

  /// Get the relative height scale for each line in a chunk.
  /// Returns a list of scales representing actual rendered height ratios.
  /// Normal text = 1.0, H1 = 2.0, empty lines = 0.5, etc.
  /// These are actual height ratios, not font size multipliers.
  /// Used for accurate double-tap line detection.
  List<double> getLineHeightScales(int chunkIndex) {
    final startLine = chunkStartLine(chunkIndex);
    final endLine = startLine + chunkLineCount(chunkIndex);
    final scales = <double>[];

    for (int i = startLine; i < endLine; i++) {
      if (i >= _lineCount) break;
      final block = _blockForLine(i);
      // A setext pair is drawn by its neighbours ([buildLine]), which the
      // one-line calculator cannot see: the text line at its heading's
      // scale, the underline at the base size rather than a rule's.
      final setext = block == null ? _setextAt(_getLine(i), i) : 0;
      if (setext != 0) {
        scales.add(
          setext < 0
              ? MarkdownConstants.normalLineScale
              : setext == 1
              ? MarkdownConstants.h1Scale
              : MarkdownConstants.h2Scale,
        );
        continue;
      }
      // A comment or front matter line is drawn as a blank line
      // ([buildLine]), so it is measured as one, whatever text it hides.
      scales.add(
        MarkdownLineHeightCalculator.getLineHeightScale(
          block != null &&
                  (block.kind == MarkdownBlockKind.comment ||
                      block.kind == MarkdownBlockKind.frontMatter)
              ? ''
              : _getLine(i),
          isInsideCodeBlock:
              block != null && block.kind == MarkdownBlockKind.codeFence,
        ),
      );
    }

    return scales;
  }

  /// Build a TextSpan for a single line with inline markdown formatting.
  TextSpan buildLine(String line, int lineIndex, [int? chunkIndex]) {
    // [_lineOffsets] holds one start offset per line. The final line of a
    // document with no trailing newline is still a valid index here, so
    // the guard is `< length` (mirroring [lineEnd]'s `+ 1 < length`); an
    // earlier `< length - 1` dropped the last line's offset to 0, which
    // corrupted search-highlight and tap offsets on that line.
    final lineStart = lineIndex < _lineOffsets.length
        ? _lineOffsets[lineIndex]
        : 0;
    // [lineEnd] is what tells a range it reaches the end of its source
    // line, the one place a trailing `\` is a hard break. CommonMark
    // breaks only inside a paragraph, so with no non-blank line below it
    // the `\` is text and no range may end there.
    final lineEnd = !_hardBreakMayEnd(line, lineIndex)
        ? _noHardBreak
        : lineIndex + 1 < _lineOffsets.length
        ? _lineOffsets[lineIndex + 1] -
              1 // -1 to exclude newline
        : _source.length;

    final baseStyle = TextStyle(
      fontSize: style.baseFontSize,
      height: MarkdownConstants.lineHeight,
      color: style.textColor,
    );

    // Detect line type and apply appropriate styling
    final trimmed = line.trimLeft();

    // Multi-line block lookup (single binary search). Code-fence lines
    // render monospaced; callout lines (`> [!TYPE]` runs) render with a
    // coloured left bar + icon + tint. The optional [chunkIndex] is
    // retained for call-site compatibility but no longer needed here.
    final block = _blockForLine(lineIndex);
    if (block != null && block.kind == MarkdownBlockKind.codeFence) {
      return _buildCodeBlockLine(line, trimmed, lineIndex, block, lineStart);
    }
    // A `%%` block comment keeps only its line slots, drawn like blank
    // lines, so the source-line mapping of everything below holds; a
    // front matter's properties are metadata and are dropped the same way.
    if (block != null &&
        (block.kind == MarkdownBlockKind.comment ||
            block.kind == MarkdownBlockKind.frontMatter)) {
      return TextSpan(
        text: ' ',
        style: baseStyle.copyWith(
          fontSize: style.baseFontSize * MarkdownConstants.emptyLineScale,
        ),
      );
    }
    if (block != null && block.kind == MarkdownBlockKind.callout) {
      return _buildCalloutLine(line, lineIndex, block, lineStart, lineEnd);
    }

    // Check for different markdown patterns
    if (trimmed.isEmpty) {
      // Empty line - render as minimal height spacer
      return TextSpan(
        text: ' ',
        style: baseStyle.copyWith(
          fontSize: style.baseFontSize * MarkdownConstants.emptyLineScale,
        ),
      );
    }

    // Money ledger lines (`$+ 12.50 label`, `$$` total), optionally
    // header-prefixed (`## $$ label`). Grammar comes from the shared
    // [MarkdownMoneySyntax]; the running balance was folded once in
    // [prepare]. Cheap probe: only `$`-led (or `#…$`-led) lines parse;
    // a `#`-led line that fails the parse falls through to the normal
    // heading branch below.
    if (moneyConfig.enabled && MarkdownMoneySyntax.leadsWithMoney(line)) {
      final money = MarkdownMoneySyntax.parse(line);
      if (money != null) {
        return _buildMoneyLine(
          line,
          money,
          lineIndex,
          lineStart,
          lineEnd,
          baseStyle,
        );
      }
    }

    // Setext headings read their neighbours: a text line an underline
    // follows is a heading, and the underline draws as a dimmed line of
    // its own. Before the image and the rule branches, so `---` under a
    // text line is no rule. Blocks returned above, so neither line here is
    // fenced, commented or in a callout.
    final setext = _setextAt(line, lineIndex);
    if (setext > 0) {
      return _buildHeading(
        trimmed.trimRight(),
        setext,
        lineStart + line.length - trimmed.length,
        lineEnd,
      );
    }
    if (setext < 0) return _buildSetextUnderline(line);

    // A line that is one image gets the placeholder. The shared link
    // grammar decides what an image is and which destination it opens,
    // so `![a](…/Foo_(b))` and `![a](u "title")` read here exactly as
    // they do mid-line.
    final image = trimmed.startsWith('!')
        ? MarkdownLinkPatterns.matchImageAt(trimmed, 1)
        : null;
    // Both builders below are handed the trimmed line, so its offsets
    // start past the indent; the bare `lineStart` put an indented row's
    // search highlights that many code units early.
    final trimmedStart = lineStart + line.length - trimmed.length;
    if (image != null && image.end == trimmed.length) {
      return _buildImage(
        trimmed.substring(image.textStart, image.textEnd),
        image.urlOf(trimmed),
        trimmedStart,
        lineEnd,
      );
    }

    // Table row detection on the untrimmed line, as the editor and the
    // plain text read it: an NBSP indent is prose there, not a table.
    if (MarkdownLineShape.isTableRow(line)) {
      return _buildTableRow(trimmed, trimmedStart, lineEnd);
    }

    // ATX heading: 1–6 leading '#' followed by a space or the line end.
    // Shape comes from the shared [MarkdownLineShape.headingAt], so the
    // preview, the live editor and the line-height calculator agree that
    // `#tag` (no space) and `#######` (7+) are prose while a bare `###`
    // is an empty heading. Offsets are line-relative; only trailing
    // blanks are trimmed, or the content would drift off its source
    // offset for `#   spaced`. A closing `##` is dropped with them.
    final heading = MarkdownLineShape.headingAt(line);
    if (heading != null) {
      return _buildHeading(
        line.substring(heading.contentStart, heading.contentEnd).trimRight(),
        heading.level,
        lineStart + heading.contentStart,
        lineEnd,
      );
    }

    // Before the list: `- - -` leads with a bullet marker but is a rule.
    // The untrimmed line, as the editor and the list grammar read it:
    // `trimLeft` also strips an NBSP indent the rule does not accept.
    if (MarkdownLineShape.isHorizontalRule(line)) {
      return _buildHorizontalRule();
    }

    // List items (bullet / ordered / task) via the shared syntax so the
    // preview and the editor agree on exactly what is a list. Offsets are
    // line-relative, so add [lineStart] for absolute source positions.
    final listItem = MarkdownListSyntax.parse(line);
    if (listItem != null) {
      switch (listItem.kind) {
        case MarkdownListKind.task:
          return _buildCheckboxLine(
            listItem.content,
            listItem.state,
            listItem.level,
            lineStart + listItem.bracketStart,
            lineStart + listItem.contentStart,
            lineEnd,
            lineIndex,
          );
        case MarkdownListKind.bullet:
          return _buildListItem(
            listItem.content,
            listItem.level,
            lineStart + listItem.contentStart,
            lineEnd,
          );
        case MarkdownListKind.ordered:
          return _buildOrderedListItem(
            listItem.content,
            listItem.marker,
            listItem.delimiter,
            listItem.level,
            lineStart + listItem.contentStart,
            lineEnd,
          );
      }
    }

    // Blockquote
    final quote = MarkdownCalloutSyntax.quoteMarkers(line);
    if (quote != null) {
      final markerEnd = quote.contentStart;
      final raw = line.substring(markerEnd);
      final skipped = raw.length - raw.trimLeft().length;
      return _buildBlockquote(
        raw.trim(),
        quote.depth,
        lineStart + markerEnd + skipped,
        lineEnd,
        line: line,
        markerEnd: markerEnd,
        lineStart: lineStart,
        lineIndex: lineIndex,
      );
    }

    // Regular paragraph - apply inline formatting
    return _buildInlineFormatted(line, baseStyle, lineStart, lineEnd);
  }

  TextSpan _buildHeading(
    String text,
    int level,
    int contentStart,
    int lineEnd,
  ) {
    final scale = style.flattenHeadings
        ? 1.0
        : switch (level) {
            1 => MarkdownConstants.h1Scale,
            2 => MarkdownConstants.h2Scale,
            3 => MarkdownConstants.h3Scale,
            4 => MarkdownConstants.h4Scale,
            5 => MarkdownConstants.h5Scale,
            _ => MarkdownConstants.h6Scale,
          };

    final headingStyle = TextStyle(
      fontSize: style.baseFontSize * scale,
      fontWeight: MarkdownConstants.headingWeight,
      height: MarkdownConstants.lineHeight,
      color: style.textColor,
    );

    return _buildInlineFormatted(
      text,
      headingStyle,
      contentStart,
      _noHardBreak,
    );
  }

  /// The preview's glyph for a task box holding [state]: `☐` open, `☑`
  /// done, and the custom states as the editor paints them — `⊠`
  /// cancelled (a cross, never a bar that reads as a partly done parent,
  /// and a check for done keeps the two struck rows apart by shape, not
  /// colour alone), `◩` in progress, `→` / `←`, `★` for `*`, and any
  /// other unit as itself (`?`, `!`, …).
  static String taskGlyph(String state) => switch (state) {
    ' ' => '☐',
    'x' || 'X' => '☑',
    '-' => '⊠',
    '/' => '◩',
    '>' => '→',
    '<' => '←',
    '*' => '★',
    _ => state,
  };

  TextSpan _buildCheckboxLine(
    String text,
    String state,
    int level,
    int bracketStart,
    int contentStart,
    int lineEnd,
    int lineIndex,
  ) {
    final isChecked = state == 'x' || state == 'X';
    // Any marked box (done or a custom state) is cleared by a tap.
    final marked = state != ' ';
    final checkboxChar = taskGlyph(state);

    final baseStyle = TextStyle(
      fontSize: style.baseFontSize,
      height: MarkdownConstants.lineHeight,
      color: style.textColor,
    );

    // A cancelled `[-]` reads like a done task, as in the editor.
    final contentStyle = isChecked || state == '-'
        ? baseStyle.copyWith(
            color: style.textColor.withValues(
              alpha: MarkdownConstants.checkedTextOpacity,
            ),
            decoration: TextDecoration.lineThrough,
          )
        : baseStyle;

    // The bracket span "[x]" / "[ ]" is always 3 source chars wide.
    final bracketEnd = bracketStart + 3;

    // Cache checkbox recognizer by line index to prevent memory leaks
    TapGestureRecognizer? checkboxRecognizer;
    if (onCheckboxTap != null) {
      _checkboxRecognizers[lineIndex] ??= TapGestureRecognizer()
        ..onTap = _whilePrepared(
          () => onCheckboxTap!(bracketStart, bracketEnd, marked),
        );
      checkboxRecognizer = _checkboxRecognizers[lineIndex];
    }

    // Add formatted content - use contentStart for correct highlighting
    final contentSpan = _buildInlineFormatted(
      text,
      contentStyle,
      contentStart,
      lineEnd,
    );

    Widget box = GestureDetector(
      onTap: checkboxRecognizer?.onTap,
      child: Text(
        '$checkboxChar ',
        textScaler: _scaledByParagraph,
        style: baseStyle.copyWith(
          color: marked && state != '-'
              ? style.primaryColor
              : style.textColor.withValues(alpha: 0.7),
        ),
      ),
    );
    // A span with a recognizer shows the hand by itself; a widget does not,
    // and a selectable text lays its own I-beam over any region around it.
    if (MacLayout.active && checkboxRecognizer != null) {
      box = DefaultSelectionStyle.merge(
        mouseCursor: SystemMouseCursors.click,
        child: box,
      );
    }

    // WidgetSpan gives a hanging indent so wrapped lines align under the
    // content; nesting is a left padding proportional to [level].
    return TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.top,
          child: Padding(
            padding: EdgeInsets.only(left: _listIndent(level)),
            child: DefaultTextStyle(
              style: baseStyle,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  box,
                  Expanded(
                    child: Text.rich(
                      contentSpan,
                      style: contentStyle,
                      textScaler: _scaledByParagraph,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  TextSpan _buildListItem(
    String text,
    int level,
    int contentStart,
    int lineEnd,
  ) {
    final bullet = MarkdownListSyntax.bulletGlyph(level);

    final baseStyle = TextStyle(
      fontSize: style.baseFontSize,
      height: MarkdownConstants.lineHeight,
      color: style.textColor,
    );

    final contentSpan = _buildInlineFormatted(
      text,
      baseStyle,
      contentStart,
      lineEnd,
    );

    return TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.top,
          child: Padding(
            padding: EdgeInsets.only(left: _listIndent(level)),
            child: DefaultTextStyle(
              style: baseStyle,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$bullet ',
                    textScaler: _scaledByParagraph,
                    style: baseStyle.copyWith(
                      color: style.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      contentSpan,
                      style: baseStyle,
                      textScaler: _scaledByParagraph,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  TextSpan _buildOrderedListItem(
    String text,
    String number,
    String delimiter,
    int level,
    int contentStart,
    int lineEnd,
  ) {
    final baseStyle = TextStyle(
      fontSize: style.baseFontSize,
      height: MarkdownConstants.lineHeight,
      color: style.textColor,
    );

    final contentSpan = _buildInlineFormatted(
      text,
      baseStyle,
      contentStart,
      lineEnd,
    );

    return TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.top,
          child: Padding(
            padding: EdgeInsets.only(left: _listIndent(level)),
            child: DefaultTextStyle(
              style: baseStyle,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$number$delimiter ',
                    textScaler: _scaledByParagraph,
                    style: baseStyle.copyWith(
                      color: style.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      contentSpan,
                      style: baseStyle,
                      textScaler: _scaledByParagraph,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Visual left-indent (in logical pixels) for a list item at the given
  /// nesting [level]. One em per level keeps nesting readable at any font
  /// size; this is decorative only and never affects source offsets.
  double _listIndent(int level) => level * style.baseFontSize;

  /// The text scaler of a list row's own `Text`s. The row is a
  /// [WidgetSpan], and the paragraph around it already scales an inline
  /// widget by the text scale; a `Text` inside that also read the scale
  /// from `MediaQuery` drew at its square (4x at 2.0).
  static const TextScaler _scaledByParagraph = TextScaler.noScaling;

  /// Builds a (possibly nested) blockquote line: one `┃` bar per `>`
  /// marker at [depth], then the quoted content at its true source
  /// offset. [depth] comes from [MarkdownCalloutSyntax.quoteMarkers], so
  /// `>> a` and `> > a` both read `┃┃ a` here and in the live editor.
  /// [line] from [markerEnd] on is read for a quoted heading or list item
  /// first ([_quotedBlockContent]).
  TextSpan _buildBlockquote(
    String text,
    int depth,
    int contentStart,
    int lineEnd, {
    required String line,
    required int markerEnd,
    required int lineStart,
    required int lineIndex,
  }) {
    final quoteStyle = TextStyle(
      fontSize: style.baseFontSize,
      height: MarkdownConstants.lineHeight,
      fontStyle: FontStyle.italic,
      color: style.textColor.withValues(alpha: 0.8),
    );

    final children = <InlineSpan>[
      TextSpan(
        text: '┃' * depth,
        style: quoteStyle.copyWith(
          color: style.blockquoteColor,
          fontStyle: FontStyle.normal,
        ),
      ),
      TextSpan(
        text: ' ',
        style: quoteStyle.copyWith(
          color: style.textColor,
          fontStyle: FontStyle.normal,
        ),
      ),
    ];

    final block = _quotedBlockContent(
      line,
      markerEnd,
      lineStart,
      lineEnd,
      lineIndex,
      quoteStyle,
    );
    if (block != null) {
      children.add(block);
      return TextSpan(children: children);
    }
    final contentSpan = _buildInlineFormatted(
      text,
      quoteStyle,
      contentStart,
      lineEnd,
    );
    _appendFlattened(children, contentSpan);

    return TextSpan(children: children);
  }

  /// The content of a quote line past its `>` run ([markerEnd]) when it
  /// is a heading or a list item, or `null` for prose. The remainder is
  /// read by [MarkdownLineShape.headingAt] and
  /// [MarkdownCalloutSyntax.quotedListItem] — the readings the live editor
  /// draws the same line from — and every content offset is shifted by
  /// the run. A quoted item draws its marker inline behind the bars (a
  /// bullet, a number, a tappable box; nesting as one em per level), not
  /// the hanging row of an unquoted item, which would wrap under the bars.
  /// [contentStyle] carries the quote's (or the callout band's) look.
  InlineSpan? _quotedBlockContent(
    String line,
    int markerEnd,
    int lineStart,
    int lineEnd,
    int lineIndex,
    TextStyle contentStyle,
  ) {
    if (markerEnd >= line.length) return null;
    final rest = line.substring(markerEnd);
    final heading = MarkdownLineShape.headingAt(rest);
    if (heading != null) {
      // The band tint (when there is one) reaches the heading's runs by
      // inheritance: they set every other property themselves.
      return TextSpan(
        style: TextStyle(backgroundColor: contentStyle.backgroundColor),
        children: [
          _buildHeading(
            rest
                .substring(heading.contentStart, heading.contentEnd)
                .trimRight(),
            heading.level,
            lineStart + markerEnd + heading.contentStart,
            lineEnd,
          ),
        ],
      );
    }
    final quoted = MarkdownCalloutSyntax.quotedListItem(line);
    if (quoted == null) return null;
    final item = quoted.item;
    final base = lineStart + quoted.base;
    final markerStyle = contentStyle.copyWith(
      color: style.primaryColor,
      fontWeight: FontWeight.bold,
      fontStyle: FontStyle.normal,
    );
    var itemStyle = contentStyle;
    final InlineSpan marker;
    switch (item.kind) {
      case MarkdownListKind.bullet:
        marker = TextSpan(
          text: '${MarkdownListSyntax.bulletGlyph(item.level)} ',
          style: markerStyle,
        );
      case MarkdownListKind.ordered:
        marker = TextSpan(
          text: '${item.marker}${item.delimiter} ',
          style: markerStyle,
        );
      case MarkdownListKind.task:
        final bracketStart = base + item.bracketStart;
        final checked = item.checked;
        // Any marked box (done or a custom state) is cleared by a tap.
        final marked = item.state != ' ';
        TapGestureRecognizer? recognizer;
        if (onCheckboxTap != null) {
          recognizer = _checkboxRecognizers[lineIndex] ??=
              TapGestureRecognizer()
                ..onTap = _whilePrepared(
                  () => onCheckboxTap!(bracketStart, bracketStart + 3, marked),
                );
        }
        marker = TextSpan(
          text: '${taskGlyph(item.state)} ',
          recognizer: recognizer,
          style: contentStyle.copyWith(
            fontStyle: FontStyle.normal,
            color: marked && item.state != '-'
                ? style.primaryColor
                : style.textColor.withValues(alpha: 0.7),
          ),
        );
        if (checked || item.state == '-') {
          itemStyle = contentStyle.copyWith(
            color: style.textColor.withValues(
              alpha: MarkdownConstants.checkedTextOpacity,
            ),
            decoration: TextDecoration.lineThrough,
          );
        }
    }
    final content = _buildInlineFormatted(
      item.content,
      itemStyle,
      base + item.contentStart,
      lineEnd,
    );
    final children = <InlineSpan>[
      if (item.level > 0) TextSpan(text: ' ' * item.level, style: contentStyle),
      marker,
    ];
    _appendFlattened(children, content);
    return TextSpan(children: children);
  }

  /// Builds one line of a callout block (`> [!TYPE]` run). [block] is the
  /// enclosing callout; [lineIndex] is the absolute source line.
  ///
  /// The callout type is resolved from the block's lead line so every
  /// body line shares the same accent. Rendering mirrors [_buildBlockquote]
  /// (a coloured left bar + flattened inline content) but adds the type's
  /// tint and an icon/label header on the lead line. Body lines carry
  /// their own quote depth through [MarkdownCalloutSyntax.quoteMarkers]
  /// (`>> note` nests inside the block); a lead is always depth 1 because
  /// `[!` must follow the first `>`. Per-line content offsets are
  /// identical to a plain blockquote, so search highlighting and scroll
  /// mapping are unaffected. Every body line is a blockquote line by the
  /// block's own definition, so the shape is always there and the body
  /// branch's bare-indent fallback is a degenerate default rather than a
  /// second marker scanner.
  TextSpan _buildCalloutLine(
    String line,
    int lineIndex,
    MarkdownBlock block,
    int lineStart,
    int lineEnd,
  ) {
    // Resolve the callout type from the block's lead line (reuse [line]
    // when this IS the lead, avoiding a redundant lazy line extraction).
    final leadLine = lineIndex == block.startLine
        ? line
        : _getLine(block.startLine);
    final lead = MarkdownCalloutSyntax.parseLead(leadLine);
    final type = lead?.type ?? MarkdownCalloutType.note;
    final accent = _calloutAccent(type);
    final tint = accent.withValues(alpha: style.isDark ? 0.16 : 0.10);

    final lineStyle = TextStyle(
      fontSize: style.baseFontSize,
      height: MarkdownConstants.lineHeight,
      color: style.textColor,
      backgroundColor: tint,
    );
    final accentStyle = lineStyle.copyWith(
      color: accent,
      fontWeight: FontWeight.bold,
    );

    final isLead = lineIndex == block.startLine;
    final quote = isLead ? null : MarkdownCalloutSyntax.quoteMarkers(line);

    // Coloured left bar (tinted background carries down every line so the
    // run reads as one block).
    final children = <InlineSpan>[
      TextSpan(text: '┃' * (quote?.depth ?? 1), style: accentStyle),
      TextSpan(text: ' ', style: lineStyle),
    ];

    if (isLead) {
      // Lead line: icon + header. The `[!TYPE]` token is consumed as
      // decorative chrome (like emphasis markers); an optional custom
      // title stays offset-mapped so it is still searchable.
      children.add(
        TextSpan(
          text: '${MarkdownCalloutSyntax.iconFor(type)} ',
          style: lineStyle,
        ),
      );
      if (lead != null && lead.title.isNotEmpty) {
        _appendFlattened(
          children,
          _buildInlineFormatted(
            lead.title,
            accentStyle,
            lineStart + lead.titleStart,
            _noHardBreak,
          ),
        );
      } else if (lead != null) {
        // No title: the token's own word, title-cased unit for unit,
        // mapped onto its source units so a search for it still lands.
        // One plain run, as the editor paints it: a type word is a name,
        // never inline markdown.
        final label = lead.label;
        final skipped = label.length - label.trimLeft().length;
        children.add(
          _applyHighlighting(
            label.trim(),
            accentStyle,
            lineStart + lead.labelStart + skipped,
          ),
        );
      } else {
        children.add(
          TextSpan(
            text: MarkdownCalloutSyntax.labelFor(type),
            style: accentStyle,
          ),
        );
      }
    } else {
      // Body line: the content after the `>` marker run, inline-formatted
      // at its true source offset (mirrors the blockquote offset maths).
      final markerEnd =
          quote?.contentStart ?? (line.length - line.trimLeft().length);
      final block = _quotedBlockContent(
        line,
        markerEnd,
        lineStart,
        lineEnd,
        lineIndex,
        lineStyle,
      );
      if (block != null) {
        children.add(block);
        return TextSpan(children: children);
      }
      final raw = line.substring(markerEnd);
      final skipped = raw.length - raw.trimLeft().length;
      _appendFlattened(
        children,
        _buildInlineFormatted(
          raw.trim(),
          lineStyle,
          lineStart + markerEnd + skipped,
          lineEnd,
        ),
      );
    }

    return TextSpan(children: children);
  }

  /// Builds a money-ledger row. The `$x` marker is consumed as
  /// decorative chrome (like a callout's `[!TYPE]` token) and replaced
  /// by a sign glyph in the op's accent; the amount stays an
  /// offset-mapped source run so search highlighting lands on it; the
  /// optional label renders inline-formatted at its true offset. Op
  /// rows carry a dimmed computed running balance; `$$` total rows show
  /// the balance itself, pill-tinted like a tag, red when negative.
  /// Computed values are not source text, so they carry no offsets and
  /// are invisible to search — by design.
  ///
  /// A heading prefix scales the whole row like [_buildHeading] (the
  /// hashes are chrome). A resolved accent token overrides the semantic
  /// accent for the value; an unresolved one renders literally at its
  /// source offset so nothing is silently eaten.
  TextSpan _buildMoneyLine(
    String line,
    MoneyLineMatch m,
    int lineIndex,
    int lineStart,
    int lineEnd,
    TextStyle baseStyle,
  ) {
    final dark = style.isDark;
    // The list-marker prefix is chrome *outside* the row's own styling:
    // it renders exactly like [_buildListItem]'s marker, so a bulleted
    // money row aligns with its plain siblings. Captured before the
    // heading/emphasis mutations below — a heading-scaled bullet is
    // bigger and an italic one leans, either of which breaks the list's
    // left edge.
    final listStyle = baseStyle;

    // Error rows render as a warning that keeps the typed source
    // visible and offset-mapped (search still lands on it, nothing the
    // user wrote disappears); the message trails as computed text like
    // the balance echoes. Heading scale is deliberately not applied —
    // a broken row renders compact.
    if (MarkdownMoneySyntax.hasError(m)) {
      final warn = MarkdownConstants.moneyWarning(dark: dark);
      final warnStyle = baseStyle.copyWith(
        color: warn,
        backgroundColor: warn.withValues(alpha: 0.1),
      );
      return _wrapMoneyList(
        line,
        m,
        TextSpan(
          children: [
            TextSpan(
              text: '! ',
              style: warnStyle.copyWith(fontWeight: FontWeight.bold),
            ),
            _applyHighlighting(
              line.substring(m.markerStart),
              warnStyle,
              lineStart + m.markerStart,
            ),
            TextSpan(
              text: '  — ${moneyConfig.errorText(m.error!)}',
              style: baseStyle.copyWith(color: warn),
            ),
          ],
        ),
        baseStyle,
        listStyle,
      );
    }

    final value = _moneyValues?[lineIndex] ?? 0;
    if (m.headerLevel > 0) {
      final scale = switch (m.headerLevel) {
        1 => MarkdownConstants.h1Scale,
        2 => MarkdownConstants.h2Scale,
        3 => MarkdownConstants.h3Scale,
        4 => MarkdownConstants.h4Scale,
        5 => MarkdownConstants.h5Scale,
        _ => MarkdownConstants.h6Scale,
      };
      baseStyle = baseStyle.copyWith(
        fontSize: style.baseFontSize * scale,
        fontWeight: MarkdownConstants.headingWeight,
      );
    }
    // An emphasis wrapper (`*$~ 2 x*`, `**$$**`) styles the whole row;
    // the marker runs themselves are chrome and are never emitted here
    // (every emission below is bounded by the reduced parse offsets).
    if (m.emphasisLen > 0) {
      baseStyle = baseStyle.copyWith(
        fontStyle: m.emphasisItalic ? FontStyle.italic : null,
        fontWeight: m.emphasisBold ? FontWeight.bold : null,
      );
    }
    MarkdownColorSpec? accentSpec;
    if (m.accentStart >= 0) {
      accentSpec = colorPalette.lookup(
        line.substring(m.accentStart, m.accentEnd),
      );
    }
    // One shared derivation of the row's shape — the editor builds the
    // same object from the same inputs, so the two surfaces cannot
    // disagree on regions, slot, or currency handling.
    final layout = MoneyRowLayout.of(line, m, moneyConfig.currencySymbol);
    final isDisplay = layout.isDisplay;
    // Glyph and semantic accent come from the shared palette — the
    // editor reads the same two functions, so the surfaces cannot
    // drift. A `$!` status row with no target above it warns instead of
    // reading green off the sentinel; a resolved accent token overrides
    // the semantic colour either way.
    final noTarget =
        m.kind == MoneyLineKind.remaining &&
        MarkdownMoneySyntax.isNoTarget(value);
    Color accent = noTarget
        ? MarkdownConstants.moneyWarning(dark: dark)
        : MarkdownConstants.moneyAccent(
            m.kind,
            value,
            dark: dark,
            primary: style.primaryColor,
          );
    final chrome = MarkdownMoneySyntax.glyph(m.kind);
    if (accentSpec != null) {
      accent = accentSpec.text(dark: dark);
    }
    final accentStyle = baseStyle.copyWith(
      color: accent,
      fontWeight: FontWeight.w600,
    );
    // The label takes the row's accent — the resolved colour token when
    // there is one, otherwise the semantic sign colour (green on `$+`,
    // red on `$-`, …). Colour only: the base weight stays, so the value
    // still leads. The whole row reading as one colour is the point —
    // an accent that stopped at the number left the row looking
    // half-styled.
    final labelStyle = baseStyle.copyWith(color: accent);

    // Label-first rows (`$= Net worth: 5000`) read as an equation: the
    // op glyph renders where the `:` is rather than leading the row, so
    // the row shows `Net worth = 5000`. The `:` becomes chrome, exactly
    // like the `$=` marker it replaces. Amount-first rows keep the
    // glyph in front — the spelling picks the layout.
    final amountTrails = layout.labelFirst;
    final children = <InlineSpan>[
      if (!amountTrails) TextSpan(text: '$chrome ', style: accentStyle),
    ];
    final unresolvedAccent = m.accentStart >= 0 && accentSpec == null;
    final slot = layout.slot;
    final hasSlot = slot >= 0;

    // A value pinned at the clamp limit renders in the warning accent
    // on every path below — the number shown is the cap, not the
    // user's arithmetic.
    final pinned = MarkdownMoneySyntax.valuePinned(value);
    final warnColor = MarkdownConstants.moneyWarning(dark: dark);

    // The row's computed value, styled by how load-bearing it is:
    // display rows feature it as a tinted pill, op rows (and the
    // `$=`/`$!` declaration slot spellings) carry it as a dimmed echo
    // beside the amount that was typed. Built in one place so the slot
    // and default positions can never drift apart. [atSlot] only drops
    // the `=` lead-in that reads as an annotation at the end of a row
    // but as noise mid-sentence.
    InlineSpan buildValue({required bool atSlot}) {
      if (!isDisplay) {
        final text = MarkdownMoneySyntax.formatCentsWithSymbol(
          value,
          symbol: moneyConfig.currencySymbol,
          suffix: moneyConfig.currencySuffix,
        );
        // No-break spaces inside the echo, same code-unit count: a wrap
        // falls before the `=`, so `=`, the amount and its currency move
        // to the next line whole instead of leaving `=` dangling.
        final unbroken = text.replaceAll(' ', '\u{00A0}');
        return TextSpan(
          text: atSlot ? unbroken : '  =\u{00A0}\u{00A0}$unbroken',
          style: baseStyle.copyWith(
            color: pinned
                ? warnColor
                : style.textColor.withValues(
                    alpha: MarkdownConstants.hintTextAlpha,
                  ),
          ),
        );
      }
      // Every row whose colour encodes a sign also *shows* it (shared
      // `isSignedKind`): the direction rows and bare `$!`, whose `+`
      // reads as budget left and `-` as overspent. `$$` stays unsigned —
      // it is an absolute balance, not a move. With no target declared
      // the pill says so instead of formatting the sentinel as money.
      final signed = MarkdownMoneySyntax.isSignedKind(m.kind);
      // Like a pinned value, the "no target" chip keeps the warning
      // colour even under an accent token — it marks a measurement that
      // could not be made, and that outranks row styling.
      // The amount keeps its currency on its line, as the echo does: its
      // inner spaces are no-break, the pill's padding spaces stay ordinary.
      final amount =
          (signed
                  ? MarkdownMoneySyntax.formatCentsSignedWithSymbol(
                      value,
                      symbol: moneyConfig.currencySymbol,
                      suffix: moneyConfig.currencySuffix,
                    )
                  : MarkdownMoneySyntax.formatCentsWithSymbol(
                      value,
                      symbol: moneyConfig.currencySymbol,
                      suffix: moneyConfig.currencySuffix,
                    ))
              .replaceAll(' ', '\u{00A0}');
      InlineSpan pill = TextSpan(
        text: noTarget
            ? ' ${moneyConfig.errorMessages?.noTarget ?? MarkdownMoneySyntax.noTargetLabel} '
            : ' $amount ',
        style: accentStyle.copyWith(
          color: pinned || noTarget ? warnColor : null,
          fontWeight: FontWeight.bold,
          backgroundColor: (pinned || noTarget ? warnColor : accent).withValues(
            alpha: 0.12,
          ),
        ),
      );
      if (onMoneyTap != null) {
        final recognizer = _linkRecognizers['money:$lineIndex'] ??=
            TapGestureRecognizer()
              ..onTap = _whilePrepared(() => onMoneyTap!(lineIndex));
        pill = _attachRecognizer(pill as TextSpan, recognizer);
      }
      return pill;
    }

    if (!isDisplay && unresolvedAccent) {
      // An unresolved token is literal label text, so it takes the
      // label's colour rather than staying plain beside a tinted row.
      children.add(
        _applyHighlighting(
          line.substring(m.accentStart, m.accentEnd + 1),
          labelStyle,
          lineStart + m.accentStart,
        ),
      );
      children.add(TextSpan(text: ' ', style: baseStyle));
    }
    void emitAmount() {
      // A `$=` row is the one place where the typed operand *is* the
      // row's value — it sets the balance rather than moving it — so it
      // renders as a value: formatted to two decimals with the currency
      // in its configured prefix/suffix position, through the same
      // formatter every other value on every surface goes through. Every
      // other row keeps its operand raw (`$+ 50`) because its computed
      // annotation carries the currency instead; `$=` has no annotation
      // (appending `= 5000.00` beside a typed `5000` is a duplicate), so
      // before this it was the only row that showed a bare, currency-less
      // number — and it disagreed with its own `$= 5000 Net worth: $`
      // spelling, where the slot has always rendered the formatted value.
      // The number itself never changes: [value] equals the typed amount
      // for a `set` row by definition of the fold. `$! N` declarations
      // share the rule — a declaration's operand *is* the target it
      // declares — so a budget statement prints its currency too.
      final text = m.kind == MoneyLineKind.set || m.kind == MoneyLineKind.target
          ? MarkdownMoneySyntax.formatCentsWithSymbol(
              value,
              symbol: moneyConfig.currencySymbol,
              suffix: moneyConfig.currencySuffix,
            )
          : line.substring(m.amountStart, m.amountEnd);
      children.add(
        // The source offset still anchors search highlighting; a rendered
        // run that is not the same length as its source run only shifts
        // where the highlight ends, since the ranges clamp to it.
        _applyHighlighting(text, accentStyle, lineStart + m.amountStart),
      );
    }

    // Emits one text region at its true offsets, substituting the value
    // at the slot when it falls inside this region — the label proper
    // and a label-first row's free trailing text both route through
    // here, so a slot behaves identically wherever the row put it.
    void emitRegion(int from, int to) {
      if (from >= to) return;
      if (hasSlot && slot >= from && slot < to) {
        // The slot splits the region into two independently
        // inline-parsed runs at their true source offsets, so search
        // still lands on the text either side of the value.
        if (from < slot) {
          _appendFlattened(
            children,
            _buildInlineFormatted(
              line.substring(from, slot),
              labelStyle,
              lineStart + from,
              _noHardBreak,
            ),
          );
        }
        children.add(buildValue(atSlot: true));
        if (slot + 1 < to) {
          _appendFlattened(
            children,
            _buildInlineFormatted(
              line.substring(slot + 1, to),
              labelStyle,
              lineStart + slot + 1,
              _noHardBreak,
            ),
          );
        }
      } else {
        _appendFlattened(
          children,
          _buildInlineFormatted(
            line.substring(from, to),
            labelStyle,
            lineStart + from,
            _noHardBreak,
          ),
        );
      }
    }

    // [separator] is the gap from whatever precedes the label; a
    // label-first row puts it right after the chrome glyph, which
    // already carries its own trailing space.
    void emitLabel({bool separator = true}) {
      // An unresolved token on display rows folds back into the label so
      // the typed text stays visible at its exact offsets — starting from
      // whichever of the token or the count comes first, since the accent
      // may be written either before (`$~ teal: 2`) or after (`$~ 2 teal:`)
      // the count.
      //
      // Otherwise the label starts past an inline currency word
      // (`$= 500 lei`, `$+ 50 lei coffee`): the row's value already
      // prints the currency in its configured position, so echoing the
      // typed word would double it. Recognised only when it *is* this
      // note's currency, so every other word is still ordinary label
      // text — the rule lives in the grammar lib, shared with the
      // detail sheet.
      final from = isDisplay && unresolvedAccent
          ? (m.accentStart < m.amountStart ? m.accentStart : m.amountStart)
          : layout.labelFrom;
      // On a label-first row the trailing `:` is chrome — the op glyph
      // renders in its place — so it is not part of the label text.
      final to = layout.labelTo;
      if (from >= to) return;
      if (separator) children.add(TextSpan(text: ' ', style: baseStyle));
      emitRegion(from, to);
    }

    if (isDisplay) {
      // The `$^ N` / `$~ N` window count is syntax, not content: it
      // selects the window the row measures exactly as the accent token
      // selects its colour, so like that token it is chrome and never
      // painted — the row reads as the sentence the label writes. (The
      // editor still reveals it with the rest of the raw source when the
      // caret lands on the line, and the detail sheet lists the window
      // itself.) With an unresolved accent token the digits ride along
      // in the literal label run below instead, so nothing the parser
      // could not resolve is ever silently eaten.
      if (!hasSlot) children.add(buildValue(atSlot: false));
      emitLabel();
    } else if (amountTrails) {
      // Label-first (`$- Loss on trade: 5000`): the typed amount trails
      // its label instead of leading it, with the op glyph between them
      // in place of the `:`. Source order is what renders — both runs
      // keep their true offsets either way. A `$!` declaration is the
      // exception: written label-first it is a statement, not an
      // equation (`### $! yellow: Groceries: 500` should read
      // "Groceries: 500.00 lei", not sprout a target icon mid-header),
      // so the `:` stays visible text and no glyph renders at all.
      if (m.kind == MoneyLineKind.target) {
        emitRegion(layout.labelFrom, m.labelEnd);
        children.add(TextSpan(text: ' ', style: baseStyle));
      } else {
        emitLabel(separator: false);
        children.add(TextSpan(text: ' $chrome ', style: accentStyle));
      }
      emitAmount();
      // Free trailing text after the amount (`$= Worth: 500 lei as of
      // today`): the currency word is chrome when it is this note's
      // symbol — the value beside it already prints it — and everything
      // else renders at its true offsets, value slot included, so the
      // parser can never eat a word it did not understand.
      emitRegion(layout.trailingFrom, layout.contentEnd);
    } else {
      emitAmount();
      emitLabel();
    }
    // Default trailing position, used only when the label placed no
    // slot. `$=` and `$! N` declarations append nothing — their amount
    // already renders as the value it is (see [emitAmount]), so an
    // annotation beside it would just repeat the number — while an
    // explicit slot renders that same value wherever in the label the
    // row put it. The remaining budget lives on the bare `$!` status
    // row now, not beside the declaration.
    if (!hasSlot &&
        m.kind != MoneyLineKind.set &&
        m.kind != MoneyLineKind.target &&
        !isDisplay) {
      children.add(buildValue(atSlot: false));
    }
    return _wrapMoneyList(
      line,
      m,
      TextSpan(style: baseStyle, children: children),
      baseStyle,
      listStyle,
    );
  }

  /// Wraps a money row's span in list chrome — indent plus a synthetic
  /// bullet / the typed ordered number — when the row carries a
  /// list-marker prefix (`- $+ 50`, `1. $$`). Same [WidgetSpan] row as
  /// [_buildListItem] / [_buildOrderedListItem], so a bulleted money
  /// row aligns and hangs exactly like any other list item, while the
  /// money content inside keeps its true source offsets for search.
  ///
  /// [markerStyle] is the row's style *before* its heading/emphasis
  /// mutations, so the bullet matches a plain list item's exactly;
  /// [baseStyle] (the styled row) stays the default for the content.
  TextSpan _wrapMoneyList(
    String line,
    MoneyLineMatch m,
    TextSpan span,
    TextStyle baseStyle,
    TextStyle markerStyle,
  ) {
    if (m.listMarkerStart < 0) return span;
    final level = MarkdownListSyntax.indentLevel(line);
    final c = line.codeUnitAt(m.listMarkerStart);
    final ordered = c >= 0x30 && c <= 0x39;
    final marker = ordered
        ? '${line.substring(m.listMarkerStart, m.listMarkerEnd)} '
        : '${MarkdownListSyntax.bulletGlyph(level)} ';
    return TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.top,
          child: Padding(
            padding: EdgeInsets.only(left: _listIndent(level)),
            child: DefaultTextStyle(
              style: baseStyle,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    marker,
                    textScaler: _scaledByParagraph,
                    style: markerStyle.copyWith(
                      color: style.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      span,
                      style: baseStyle,
                      textScaler: _scaledByParagraph,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Appends [span] to [children], flattening one wrapper level. Every
  /// direct child of an inline-parsed span already carries its full
  /// (merged) style, so dropping the redundant outer wrapper preserves
  /// styling — the same technique [_buildBlockquote] uses.
  void _appendFlattened(List<InlineSpan> children, TextSpan span) {
    if (span.children != null) {
      children.addAll(span.children!);
    } else if (span.text != null) {
      children.add(span);
    }
  }

  /// The accent colour for a callout [type], in a light/dark variant
  /// chosen by [LineMarkdownStyle.isDark]. The tint background is derived
  /// from this accent at low alpha, so a single colour per type drives
  /// the bar, icon-label header, and band. Palette lives in
  /// [MarkdownConstants.calloutAccent], shared with the live editor.
  Color _calloutAccent(MarkdownCalloutType type) =>
      MarkdownConstants.calloutAccent(type, dark: style.isDark);

  /// The setext role of [line] at [lineIndex], read as the editor reads
  /// it: minus the level for an underline whose previous line is a setext
  /// text line in no block, the level for a text line an underline
  /// follows, `0` otherwise. The caller has already routed [line] itself
  /// out of every block.
  int _setextAt(String line, int lineIndex) {
    final own = MarkdownLineShape.setextUnderlineLevel(line);
    if (own != 0) {
      return lineIndex > 0 &&
              _blockForLine(lineIndex - 1) == null &&
              MarkdownLineShape.isSetextTextLine(_getLine(lineIndex - 1))
          ? -own
          : 0;
    }
    if (lineIndex + 1 >= _lineCount) return 0;
    return MarkdownLineShape.setextLevelOf(line, _getLine(lineIndex + 1));
  }

  /// A setext underline: its `=` / `-` units drawn 1:1 as `─` at the
  /// base size, dimmed like a rule, so the pair reads as a heading with
  /// its chrome under it.
  TextSpan _buildSetextUnderline(String line) {
    final marker = line.trimLeft().codeUnitAt(0);
    return TextSpan(
      text: String.fromCharCodes(
        line.codeUnits.map((unit) => unit == marker ? 0x2500 : unit),
      ),
      style: TextStyle(
        fontSize: style.baseFontSize,
        height: MarkdownConstants.lineHeight,
        color: style.textColor.withValues(alpha: 0.3),
      ),
    );
  }

  TextSpan _buildHorizontalRule() {
    return TextSpan(
      text: '─' * 40,
      style: TextStyle(
        fontSize: style.baseFontSize * MarkdownConstants.horizontalRuleScale,
        color: style.textColor.withValues(alpha: 0.3),
        letterSpacing: 2,
      ),
    );
  }

  /// Build a code block line (content inside a ``` or ~~~ fence). The
  /// block's first line is its opener; its last is a delimiter only when
  /// it closes the fence — an unclosed fence ends on a content line.
  TextSpan _buildCodeBlockLine(
    String line,
    String trimmed,
    int lineIndex,
    MarkdownBlock block,
    int lineStart,
  ) {
    final codeStyle = TextStyle(
      fontSize: style.baseFontSize * MarkdownConstants.codeBlockScale,
      height: MarkdownConstants.lineHeight,
      fontFamily: 'monospace',
      color: style.textColor,
      backgroundColor: style.codeBackground,
    );

    // A delimiter line (``` or ~~~ with an optional language) shows only
    // the language, dimmed.
    final opener = lineIndex == block.startLine
        ? MarkdownChunker.fenceOpenerOf(line)
        : MarkdownChunker.outsideBlock;
    final delimiter =
        opener != MarkdownChunker.outsideBlock ||
        (lineIndex == block.endLine - 1 &&
            MarkdownChunker.closesFence(
              line,
              MarkdownChunker.fenceOpenerOf(_getLine(block.startLine)),
            ));
    if (delimiter) {
      // [trimmed] starts at the fence run, so the info string follows it.
      final run = opener >> 1;
      final language = run > 0 && trimmed.length > run
          ? trimmed.substring(run).trim()
          : '';
      return TextSpan(
        text: language.isNotEmpty ? '// $language' : '',
        style: codeStyle.copyWith(
          color: style.textColor.withValues(
            alpha: MarkdownConstants.syntaxMarkerAlpha,
          ),
          fontStyle: FontStyle.italic,
        ),
      );
    }

    // Regular code content - apply highlighting for search
    return _applyHighlighting(line, codeStyle, lineStart);
  }

  /// Build an image placeholder (since TextSpan can't render actual images)
  /// Format: ![alt text](url)
  TextSpan _buildImage(String altText, String url, int lineStart, int lineEnd) {
    final imageStyle = TextStyle(
      fontSize: style.baseFontSize,
      height: MarkdownConstants.lineHeight,
      color: style.primaryColor,
      fontStyle: FontStyle.italic,
    );

    // Alt text starts at lineStart + 2 (after "![")
    final altTextOffset = lineStart + 2;
    final displayText = altText.isNotEmpty ? altText : 'Image';

    // Apply highlighting to alt text
    final highlightedAltText = _applyHighlighting(
      displayText,
      imageStyle.copyWith(decoration: TextDecoration.underline),
      altText.isNotEmpty
          ? altTextOffset
          : lineStart, // Use actual offset only if we have real alt text
    );

    // Wrap with tap recognizer if we have a link tap callback
    final children = <InlineSpan>[
      TextSpan(
        text: '🖼 ',
        style: imageStyle.copyWith(fontStyle: FontStyle.normal),
      ),
    ];

    if (onLinkTap != null) {
      // We need to wrap the highlighted text span with a recognizer
      // Create a new span that includes the recognizer
      _linkRecognizers['img:$lineStart:$url'] ??= TapGestureRecognizer()
        ..onTap = () => onLinkTap!(url);

      if (highlightedAltText.children != null &&
          highlightedAltText.children!.isNotEmpty) {
        // Has highlighting - need to add recognizer to each child
        for (final child in highlightedAltText.children!) {
          if (child is TextSpan) {
            children.add(
              TextSpan(
                text: child.text,
                style:
                    child.style ??
                    imageStyle.copyWith(decoration: TextDecoration.underline),
                recognizer: _linkRecognizers['img:$lineStart:$url'],
                children: child.children,
              ),
            );
          } else {
            children.add(child);
          }
        }
      } else {
        // No highlighting, simple text
        children.add(
          TextSpan(
            text: highlightedAltText.text ?? displayText,
            style: imageStyle.copyWith(decoration: TextDecoration.underline),
            recognizer: _linkRecognizers['img:$lineStart:$url'],
          ),
        );
      }
    } else {
      // No tap callback, just add the highlighted text
      if (highlightedAltText.children != null) {
        children.addAll(highlightedAltText.children!.cast<InlineSpan>());
      } else {
        children.add(highlightedAltText);
      }
    }

    return TextSpan(children: children);
  }

  /// Build a table row with proper cell offset tracking for search highlighting
  TextSpan _buildTableRow(String line, int lineStart, int lineEnd) {
    final baseStyle = TextStyle(
      fontSize: style.baseFontSize,
      height: MarkdownConstants.lineHeight,
      color: style.textColor,
    );

    // Check if this is a separator row (|---|---|)
    if (MarkdownLineShape.isTableSeparator(line)) {
      return TextSpan(
        text: '─' * 30,
        style: baseStyle.copyWith(
          color: style.textColor.withValues(alpha: 0.3),
          letterSpacing: 1,
        ),
      );
    }

    // Parse table cells while tracking their positions in the source
    final children = <InlineSpan>[];
    bool isFirst = true;

    // Split at the shared cell boundaries but track positions: an
    // escaped `\|`, a wiki alias pipe and a ghost's pipe stay in a cell.
    final ghosts = GhostText.mightContain(line)
        ? GhostText.findGhosts(line)
        : const <GhostMatch>[];
    int searchStart = 0;
    while (searchStart < line.length) {
      int pipePos = MarkdownLineShape.nextTableCellPipe(
        line,
        searchStart,
        ghosts,
      );
      if (pipePos == -1) {
        // No more pipes, handle remaining content
        if (searchStart < line.length) {
          final remaining = line.substring(searchStart).trim();
          if (remaining.isNotEmpty) {
            if (!isFirst) {
              children.add(
                TextSpan(
                  text: ' │ ',
                  style: baseStyle.copyWith(
                    color: style.textColor.withValues(alpha: 0.4),
                  ),
                ),
              );
            }
            children.add(
              _buildInlineFormatted(
                remaining,
                baseStyle,
                lineStart +
                    searchStart +
                    (line.substring(searchStart).length -
                        line.substring(searchStart).trimLeft().length),
                lineEnd,
              ),
            );
          }
        }
        break;
      }

      // Content before this pipe
      if (pipePos > searchStart) {
        final cellContent = line.substring(searchStart, pipePos).trim();
        if (cellContent.isNotEmpty) {
          if (!isFirst) {
            children.add(
              TextSpan(
                text: ' │ ',
                style: baseStyle.copyWith(
                  color: style.textColor.withValues(alpha: 0.4),
                ),
              ),
            );
          }
          // Calculate where the trimmed content actually starts
          final rawContent = line.substring(searchStart, pipePos);
          final leadingSpaces =
              rawContent.length - rawContent.trimLeft().length;
          final cellOffset = lineStart + searchStart + leadingSpaces;

          children.add(
            _buildInlineFormatted(cellContent, baseStyle, cellOffset, lineEnd),
          );
          isFirst = false;
        }
      }

      searchStart = pipePos + 1;
    }

    if (children.isEmpty) {
      return TextSpan(text: line, style: baseStyle);
    }

    return TextSpan(style: baseStyle, children: children);
  }

  /// The `lineEnd` a heading, a callout title or a money row hands
  /// [_buildInlineFormatted]: no range ends there, so a trailing `\`
  /// stays text on these single-line constructs, as CommonMark keeps it.
  static const int _noHardBreak = -1;

  /// Whether [line]'s trailing `\`, if it has one, may be a hard break:
  /// only while the next line continues its paragraph, the editor's and
  /// the plain text's reading too ([MarkdownChunker.continuesParagraph]).
  /// A line without a trailing `\` answers true, so only such lines pay
  /// the lookup.
  bool _hardBreakMayEnd(String line, int lineIndex) {
    if (line.isEmpty || line.codeUnitAt(line.length - 1) != 0x5C) return true;
    return lineIndex + 1 < _lineCount &&
        MarkdownChunker.continuesParagraph(
          line,
          _getLine(lineIndex + 1),
          lineIndex + 2 < _lineCount ? _getLine(lineIndex + 2) : null,
        );
  }

  /// Build inline formatted text with bold, italic, code, links, and
  /// highlighting. [contentStart] is the source offset where [text]
  /// begins — critical so search highlighting lands on the right
  /// characters. Delegates to the recursive [_parseInline] renderer.
  ///
  /// [lineEnd] tells a range that reaches the end of its source line,
  /// the one place a trailing `\` is a hard break and is dropped; a
  /// single-line construct passes [_noHardBreak] instead.
  TextSpan _buildInlineFormatted(
    String text,
    TextStyle baseStyle,
    int contentStart,
    int lineEnd,
  ) {
    if (text.isEmpty) {
      return TextSpan(text: '', style: baseStyle);
    }
    return _parseInline(
      text,
      baseStyle,
      contentStart,
      0,
      contentStart + text.length == lineEnd,
    );
  }

  /// Recursively renders inline markdown in [text] whose first character
  /// sits at source offset [contentStart]. Structure comes from the
  /// shared [MarkdownInlineGrammar]: the preview drops the markers the
  /// live editor conceals, and every container is re-tokenized one
  /// [depth] deeper over its inner range, so both surfaces classify the
  /// same source identically. Every leaf text run is routed through
  /// [_applyHighlighting] with its exact offset, so search highlighting
  /// stays aligned at any nesting depth. [atLineEnd] is whether [text]
  /// reaches the end of its source line (see [_buildInlineFormatted]).
  TextSpan _parseInline(
    String text,
    TextStyle baseStyle,
    int contentStart, [
    int depth = 0,
    bool atLineEnd = false,
  ]) {
    final children = <InlineSpan>[];
    int from = 0;

    void flushRun(int end) {
      if (end > from) {
        children.add(
          _applyHighlighting(
            text.substring(from, end),
            baseStyle,
            contentStart + from,
          ),
        );
      }
    }

    final tokens = MarkdownInlineGrammar.tokenize(
      text,
      palette: colorPalette,
      depth: depth,
    );
    for (final token in tokens) {
      flushRun(token.start);
      switch (token) {
        // A `%%…%%` comment renders nothing, as the editor conceals it;
        // the empty run keeps a line that is all comment from falling
        // back to its raw text below.
        case InlineComment():
          children.add(TextSpan(text: '', style: baseStyle));
        // Backslash escape: only the escaped character renders.
        case InlineEscape():
          children.add(
            _applyHighlighting(
              text.substring(token.charStart, token.end),
              baseStyle,
              contentStart + token.charStart,
            ),
          );
        // HTML entity: the decoded character, at the `&`'s offset.
        case InlineEntity():
          children.add(
            _applyHighlighting(
              token.decoded,
              baseStyle,
              contentStart + token.start,
              token.end - token.start,
            ),
          );
        // Ghost text: dimmed placeholder, `{{` / `}}` markers dropped.
        case InlineGhost():
          children.add(
            _buildGhostSpan(text, token.match, baseStyle, contentStart),
          );
        // Inline code: literal content, never re-parsed.
        case InlineCode():
          // Literal content, but ghosts still win inside it (they are
          // ghosts to the tap handling and to the editor's emitter too),
          // so the run splits around them like every other range — and
          // the ghost keeps the surrounding prose style, not the code
          // style, exactly as the editor drops its code chip there.
          final codeStyle = baseStyle.copyWith(
            fontFamily: 'monospace',
            backgroundColor: style.codeBackground,
            fontSize: baseStyle.fontSize! * MarkdownConstants.inlineCodeScale,
          );
          var codeFrom = token.innerStart;
          if (GhostText.mightContain(text)) {
            for (final ghost in GhostText.findGhosts(text)) {
              if (ghost.end <= codeFrom) continue;
              if (ghost.start >= token.innerEnd) break;
              if (ghost.start > codeFrom) {
                children.add(
                  _applyHighlighting(
                    text.substring(codeFrom, ghost.start),
                    codeStyle,
                    contentStart + codeFrom,
                  ),
                );
              }
              children.add(
                _buildGhostSpan(text, ghost, baseStyle, contentStart),
              );
              codeFrom = ghost.end;
            }
          }
          if (codeFrom < token.innerEnd) {
            children.add(
              _applyHighlighting(
                text.substring(codeFrom, token.innerEnd),
                codeStyle,
                contentStart + codeFrom,
              ),
            );
          }
        case InlineLink():
          // Images are not rendered inline mid-line: the `!` becomes the
          // picture glyph the editor shows, on the `!`'s own offset, and
          // the alt reads dimmed beside it exactly as in the editor. The
          // tap the preview always had on an image stays.
          final TextStyle textStyle;
          if (token.isImage) {
            textStyle = _imageChromeStyle(baseStyle);
            children.add(
              _applyHighlighting(
                MarkdownLinkPatterns.imageGlyph,
                textStyle,
                contentStart + token.start,
              ),
            );
          } else {
            textStyle = baseStyle.copyWith(
              color: style.primaryColor,
              decoration: TextDecoration.underline,
            );
          }
          final inner = _parseInline(
            text.substring(token.textStart, token.textEnd),
            textStyle,
            contentStart + token.textStart,
            depth + 1,
          );
          children.add(
            _wrapLinkSpan(
              inner,
              token.urlOf(text),
              contentStart + token.bracketStart,
            ),
          );
        // `[[note]]`: the brackets are dropped — the preview's split from
        // the editor, which conceals them to keep the line's code units —
        // and the title renders in the link style, literally. It is never
        // re-parsed: a `#tag` or `*run*` in a note name is part of the
        // name. An alias renders in the title's place while the tap
        // still hands over the title; an embed's `!` is the picture
        // glyph.
        case InlineWikiLink():
          if (token.isEmbed) {
            children.add(
              _applyHighlighting(
                MarkdownLinkPatterns.imageGlyph,
                _imageChromeStyle(baseStyle),
                contentStart + token.start,
              ),
            );
          }
          final inner = _applyHighlighting(
            token.displayOf(text),
            baseStyle.copyWith(
              color: style.primaryColor,
              decoration: TextDecoration.underline,
            ),
            contentStart + token.displayStart,
          );
          children.add(
            _wrapWikiLinkSpan(
              inner,
              token.titleOf(text),
              contentStart + token.bracketStart,
            ),
          );
        // `<…>`: the brackets are dropped and the inside renders as a
        // link, literally.
        case InlineAutolink():
          final inner = _applyHighlighting(
            text.substring(token.innerStart, token.innerEnd),
            baseStyle.copyWith(
              color: style.primaryColor,
              decoration: TextDecoration.underline,
            ),
            contentStart + token.innerStart,
          );
          children.add(
            _wrapLinkSpan(
              inner,
              token.hrefOf(text),
              contentStart + token.start,
            ),
          );
        // Coloured text: `{name:` and `}` are chrome, the content keeps
        // its source offsets and composes with everything else.
        case InlineColor():
          children.add(
            _parseInline(
              text.substring(token.innerStart, token.innerEnd),
              baseStyle.copyWith(color: token.spec.text(dark: style.isDark)),
              contentStart + token.innerStart,
              depth + 1,
            ),
          );
        case InlineTag():
          children.add(
            _buildTagSpan(
              text,
              token.start,
              token.end,
              baseStyle,
              contentStart,
            ),
          );
        case InlineUrl():
          final inner = _applyHighlighting(
            text.substring(token.start, token.end),
            baseStyle.copyWith(
              color: style.primaryColor,
              decoration: TextDecoration.underline,
            ),
            contentStart + token.start,
          );
          children.add(
            _wrapLinkSpan(
              inner,
              token.hrefOf(text),
              contentStart + token.start,
            ),
          );
        // A resolved `==name:text==` tint replaces the default amber and
        // consumes `name:` as chrome; the token reports the content
        // start either way.
        case InlineEmphasis():
          final tint = token.tintSpec;
          final runStyle = tint == null
              ? _applyEmphasisStyle(baseStyle, token.kind)
              : baseStyle.copyWith(
                  backgroundColor: tint.highlight(dark: style.isDark),
                );
          children.add(
            _parseInline(
              text.substring(token.contentStart, token.innerEnd),
              runStyle,
              contentStart + token.contentStart,
              depth + 1,
            ),
          );
      }
      from = token.end;
    }

    // A hard break's `\` is dropped, as the editor conceals it.
    final hardBreak =
        atLineEnd &&
        depth == 0 &&
        MarkdownInlineGrammar.endsWithHardBreak(text, 0, text.length, tokens);
    flushRun(hardBreak ? text.length - 1 : text.length);

    if (children.isEmpty) {
      return _applyHighlighting(text, baseStyle, contentStart);
    }
    return TextSpan(style: baseStyle, children: children);
  }

  /// The dimmed style of an image's picture glyph and alt text — the
  /// editor's dimmed chrome (the text colour at
  /// [MarkdownConstants.syntaxMarkerAlpha], at normal weight), so the two
  /// surfaces read alike.
  TextStyle _imageChromeStyle(TextStyle base) => base.copyWith(
    color: style.textColor.withValues(
      alpha: MarkdownConstants.syntaxMarkerAlpha,
    ),
    fontWeight: FontWeight.normal,
  );

  /// Applies the style delta for an emphasis [kind] on top of [base],
  /// so nested emphasis composes (e.g. strikethrough + bold).
  TextStyle _applyEmphasisStyle(TextStyle base, InlineEmphasisKind kind) {
    switch (kind) {
      case InlineEmphasisKind.boldItalic:
        return base.copyWith(
          fontWeight: FontWeight.bold,
          fontStyle: FontStyle.italic,
        );
      case InlineEmphasisKind.bold:
        return base.copyWith(fontWeight: FontWeight.bold);
      case InlineEmphasisKind.italic:
        return base.copyWith(fontStyle: FontStyle.italic);
      case InlineEmphasisKind.strikethrough:
        return base.copyWith(decoration: TextDecoration.lineThrough);
      case InlineEmphasisKind.highlight:
        return base.copyWith(backgroundColor: style.markColor);
    }
  }

  /// Wraps a parsed link [inner] span with a cached tap recognizer.
  /// The recognizer is attached to every leaf so taps register even
  /// when the link text was split by nesting or search highlighting.
  InlineSpan _wrapLinkSpan(TextSpan inner, String url, int sourceOffset) {
    if (onLinkTap == null) return inner;
    final cacheKey = 'link:$sourceOffset:$url';
    final recognizer = _linkRecognizers[cacheKey] ??= TapGestureRecognizer()
      ..onTap = () => onLinkTap!(url);
    return _attachRecognizer(inner, recognizer);
  }

  /// Wraps a rendered wiki-link title with a cached tap recognizer, the
  /// `[[note]]` counterpart of [_wrapLinkSpan]. [sourceOffset] is the
  /// absolute offset of the construct's first `[`, so the key is unique
  /// per occurrence and prunes with its chunk; [title] is the raw text
  /// between the brackets, which the callback receives untrimmed.
  ///
  /// Attached through [_attachRecognizer] like every other zone, for
  /// uniformity rather than for that helper's ghost rule: the grammar
  /// rejects a wiki link whose title would hold an atom, so a title can
  /// never contain a ghost and the preview builds it through
  /// `_applyHighlighting`, never `_parseInline`. The walk therefore only
  /// ever tags plain leaves and the ghost guard is inert here.
  InlineSpan _wrapWikiLinkSpan(TextSpan inner, String title, int sourceOffset) {
    if (onWikiLinkTap == null) return inner;
    final cacheKey = 'wiki:$sourceOffset:$title';
    final recognizer = _linkRecognizers[cacheKey] ??= TapGestureRecognizer()
      ..onTap = () => onWikiLinkTap!(title);
    return _attachRecognizer(inner, recognizer);
  }

  /// Returns a copy of [span] with [recognizer] set on every [TextSpan]
  /// node so hit-testing resolves to it at any leaf.
  ///
  /// A subtree already carrying a ghost recognizer is returned
  /// untouched: a ghost nested in link text keeps its own tap, the same
  /// precedence the editor's `EditorInputPolicy` applies. Every other
  /// nested zone (a `#tag` inside link text) yields to the link.
  InlineSpan _attachRecognizer(
    InlineSpan span,
    TapGestureRecognizer recognizer,
  ) {
    if (span is TextSpan) {
      if (_ghostRecognizers.contains(span.recognizer)) return span;
      return TextSpan(
        text: span.text,
        style: span.style,
        recognizer: recognizer,
        children: span.children
            ?.map((s) => _attachRecognizer(s, recognizer))
            .toList(),
      );
    }
    return span;
  }

  /// Builds the span for a `#tag`, tinted and (when [onTagTap] is set)
  /// tappable. The tag text — including the leading `#` — stays a normal
  /// offset-mapped text run so search highlighting still applies inside
  /// it; the recognizer is attached to every leaf.
  InlineSpan _buildTagSpan(
    String text,
    int start,
    int end,
    TextStyle baseStyle,
    int contentStart,
  ) {
    final tagText = text.substring(start, end);
    final tagStyle = baseStyle.copyWith(
      color: style.primaryColor,
      fontWeight: FontWeight.w600,
      backgroundColor: style.primaryColor.withValues(alpha: 0.12),
    );
    final span = _applyHighlighting(tagText, tagStyle, contentStart + start);
    if (onTagTap == null) return span;
    final cacheKey = 'tag:${contentStart + start}:$tagText';
    final recognizer = _linkRecognizers[cacheKey] ??= TapGestureRecognizer()
      ..onTap = () => onTagTap!(tagText);
    return _attachRecognizer(span, recognizer);
  }

  /// Builds the dimmed span for a ghost run. The `{{` / `}}` markers are
  /// hidden; only the inner text renders, tinted with [style.ghostColor]
  /// on top of [baseStyle] so it inherits the surrounding context
  /// (heading size, list style, etc.). Search highlighting still applies
  /// to the inner text via its true source offset. When [onGhostTap] is
  /// set, a cached tap recognizer is attached to every leaf so a tap
  /// anywhere on the placeholder engages it.
  InlineSpan _buildGhostSpan(
    String text,
    GhostMatch ghost,
    TextStyle baseStyle,
    int contentStart,
  ) {
    final inner = text.substring(ghost.innerStart, ghost.innerEnd);
    final ghostStyle = baseStyle.copyWith(color: style.ghostColor);
    final span = _applyHighlighting(
      inner,
      ghostStyle,
      contentStart + ghost.innerStart,
    );
    if (onGhostTap == null) return span;
    final absStart = contentStart + ghost.start;
    final absEnd = contentStart + ghost.end;
    final cacheKey = 'ghost:$absStart:$absEnd';
    final recognizer = _linkRecognizers[cacheKey] ??= TapGestureRecognizer()
      ..onTap = _whilePrepared(() => onGhostTap!(absStart, absEnd));
    _ghostRecognizers.add(recognizer);
    return _attachRecognizer(span, recognizer);
  }

  /// Apply search highlighting to text.
  ///
  /// [text] is the run starting at source offset [sourceOffset]; every
  /// [searchHighlights] range touching it paints its intersection with
  /// the run. Overlapping and nested ranges are tolerated — the emitted
  /// leaves always concatenate back to [text] exactly once.
  ///
  /// [sourceLength] is set when [text] is a glyph standing in for a
  /// longer source (an entity's decoded character): a range touching
  /// any of that source paints the whole glyph, so a match on the
  /// entity's concealed name still shows.
  TextSpan _applyHighlighting(
    String text,
    TextStyle baseStyle,
    int sourceOffset, [
    int? sourceLength,
  ]) {
    if (searchHighlights == null || searchHighlights!.isEmpty || text.isEmpty) {
      return TextSpan(text: text, style: baseStyle);
    }

    final sourceEnd = sourceOffset + (sourceLength ?? text.length);

    // Find overlapping highlights
    final overlapping = <_HighlightRange>[];
    for (int i = 0; i < searchHighlights!.length; i++) {
      final h = searchHighlights![i];
      if (h.start < sourceEnd && h.end > sourceOffset) {
        final relStart = sourceLength != null
            ? 0
            : (h.start - sourceOffset).clamp(0, text.length);
        final relEnd = sourceLength != null
            ? text.length
            : (h.end - sourceOffset).clamp(0, text.length);
        overlapping.add(
          _HighlightRange(
            start: relStart,
            end: relEnd,
            isCurrent: i == currentHighlightIndex,
          ),
        );
      }
    }

    if (overlapping.isEmpty) {
      return TextSpan(text: text, style: baseStyle);
    }

    // Deterministic order for overlapping or coincident ranges: earliest
    // start first, then the widest (end descending) so a range nested in
    // another is consumed by it, and finally the current match first so
    // two coincident ranges paint in [style.currentHighlightColor].
    overlapping.sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      if (byStart != 0) return byStart;
      final byEnd = b.end.compareTo(a.end);
      if (byEnd != 0) return byEnd;
      if (a.isCurrent == b.isCurrent) return 0;
      return a.isCurrent ? -1 : 1;
    });

    final children = <TextSpan>[];
    int pos = 0;

    // Ranges may overlap or nest (a search term inside the current
    // match, two terms sharing a suffix): [pos] only ever moves forward
    // and each range paints only the part of itself not already painted,
    // so every code unit of [text] is emitted exactly once.
    for (final range in overlapping) {
      if (range.end <= pos) continue;
      final start = range.start > pos ? range.start : pos;
      if (start > pos) {
        children.add(TextSpan(text: text.substring(pos, start)));
      }

      children.add(
        TextSpan(
          text: text.substring(start, range.end),
          style: range.isCurrent
              ? style.currentMatchStyle
              : TextStyle(backgroundColor: style.highlightColor),
        ),
      );

      pos = range.end;
    }

    if (pos < text.length) {
      children.add(TextSpan(text: text.substring(pos)));
    }

    return TextSpan(style: baseStyle, children: children);
  }
}

class _HighlightRange {
  final int start;
  final int end;
  final bool isCurrent;

  _HighlightRange({
    required this.start,
    required this.end,
    required this.isCurrent,
  });
}
