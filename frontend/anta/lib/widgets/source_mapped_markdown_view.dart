import 'dart:async';
import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../constants/app_spacing.dart';
import '../constants/markdown_constants.dart';
import '../core/mac_layout.dart';
import '../models/dev_options.dart';
import '../models/checkbox_toggle_info.dart';
import '../services/markdown_render_service.dart';
import '../utils/line_based_markdown_builder.dart';
import '../utils/markdown_color_syntax.dart';
import '../utils/money_display_config.dart';
import 'double_tap_line_detector.dart';

typedef LinkTapCallback = void Function(String url);

/// Line-based markdown view for precise scroll positioning.
/// Lines are grouped into small chunks for better performance
/// while maintaining accurate search scroll positioning.

class SourceMappedMarkdownView extends StatefulWidget {
  final String data;
  final double fontSize;
  final Function(CheckboxToggleInfo)? onCheckboxToggle;
  final EdgeInsets? padding;
  final List<TextRange>? searchHighlights;
  final int? currentHighlightIndex;
  final LinkTapCallback? onTapLink;

  /// Callback to receive scroll progress updates (0.0 to 1.0)
  final ValueChanged<double>? onScrollProgress;

  /// Callback when user double-taps to navigate to source line
  final DoubleTapLineCallback? onDoubleTapLine;

  /// Lines per chunk for preview performance (higher = better performance, lower = more precise scroll)
  final int linesPerChunk;

  /// Money ledger display config. Participates in the render service's
  /// rebuild key, so this widget must receive the same config the bloc
  /// passes on prepare — one value-equal object (ultimately the same
  /// bloc-state value) rather than loose fields, so the two call sites
  /// cannot drift apart piecemeal.
  final MoneyDisplayConfig moneyConfig;

  /// Resolved markdown colour palette for `{name:text}` runs and
  /// `==name:text==` highlights.
  final MarkdownColorPalette colorPalette;

  /// Ghost / tag / wiki-link / money tap callbacks. Threaded through so
  /// this widget's own `prepareWithStyle` call (in [_buildCache], which
  /// can win the shared render service's rebuild-key race against the
  /// bloc's async theme dispatch — the widget rebuilds synchronously on
  /// a Theme change while the bloc event is still queued) never
  /// rebuilds the builder with these recognizers missing.
  final GhostTapCallback? onGhostTap;
  final TagTapCallback? onTagTap;
  final WikiLinkTapCallback? onTapWikiLink;
  final MoneyTapCallback? onMoneyTap;

  /// Optional externally-owned [MarkdownRenderService]. When supplied,
  /// the widget uses this service for all builder access and does
  /// **not** dispose it (the owner is responsible for disposal). When
  /// `null`, the widget owns a private service and disposes it with
  /// the [State].
  ///
  /// This indirection lets the same widget be driven either by its
  /// own params (legacy / standalone usage) or by an external owner
  /// such as `MarkdownPreviewBloc`, without changing rendering
  /// behavior.
  final MarkdownRenderService? service;

  const SourceMappedMarkdownView({
    super.key,
    required this.data,
    this.fontSize = 16.0,
    this.onCheckboxToggle,
    this.padding,
    this.searchHighlights,
    this.currentHighlightIndex,
    this.onTapLink,
    this.onScrollProgress,
    this.onDoubleTapLine,
    this.linesPerChunk = 10,
    this.moneyConfig = MoneyDisplayConfig.disabled,
    this.colorPalette = MarkdownColorPalette.presets,
    this.onGhostTap,
    this.onTagTap,
    this.onTapWikiLink,
    this.onMoneyTap,
    this.service,
  });

  @override
  State<SourceMappedMarkdownView> createState() =>
      SourceMappedMarkdownViewState();

  /// Helper to access state for imperative actions (e.g., scroll to highlight)
  static SourceMappedMarkdownViewState? of(BuildContext context) {
    return context.findAncestorStateOfType<SourceMappedMarkdownViewState>();
  }
}

class SourceMappedMarkdownViewState extends State<SourceMappedMarkdownView> {
  /// Controller for jumping to specific chunk indices
  final ItemScrollController _itemScrollController = ItemScrollController();
  final ItemPositionsListener _itemPositionsListener =
      ItemPositionsListener.create();

  /// Owns the [LineBasedMarkdownBuilder] lifecycle for this view
  /// **only** when no external service was supplied via
  /// [SourceMappedMarkdownView.service]. When external, [_ownedService]
  /// stays `null` and we never dispose the service.
  late final MarkdownRenderService? _ownedService;

  /// The active service — either externally provided or owned.
  MarkdownRenderService get _renderService => widget.service ?? _ownedService!;

  /// Convenience accessor for the active builder.
  LineBasedMarkdownBuilder? get _builder => _renderService.builder;

  /// Debounce timer for rapid data changes
  Timer? _rebuildDebounce;

  /// Pre-warm cache tracking
  int _lastFirstVisibleChunk = -1;
  int _lastScrollDirection = 0; // -1 = up, 0 = none, 1 = down

  /// Get the item positions listener for external scroll tracking
  ItemPositionsListener get itemPositionsListener => _itemPositionsListener;

  /// Get current scroll progress (0.0 to 1.0)
  /// Uses itemLeadingEdge for smooth sub-chunk precision
  double get scrollProgress {
    if (_builder == null || _builder!.chunkCount == 0) return 0.0;
    final positions = _itemPositionsListener.itemPositions.value;
    if (positions.isEmpty) return 0.0;

    final chunkCount = _builder!.chunkCount;

    // Find the first and last visible items
    final sortedPositions = positions.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    final firstVisible = sortedPositions.first;
    final lastVisible = sortedPositions.last;

    // Special case: only one chunk or all content fits in viewport
    if (chunkCount == 1) {
      // For single chunk, use the leading edge as progress indicator
      if (firstVisible.itemLeadingEdge >= 0 &&
          firstVisible.itemTrailingEdge <= 1.0) {
        return 0.0; // Content fits entirely in viewport
      }
      if (firstVisible.itemLeadingEdge >= 0) return 0.0;
      if (firstVisible.itemTrailingEdge <= 1.0) return 1.0;
      // Content is larger than viewport, calculate based on position
      final totalHeight =
          firstVisible.itemTrailingEdge - firstVisible.itemLeadingEdge;
      final scrolledAmount = -firstVisible.itemLeadingEdge;
      return (scrolledAmount / (totalHeight - 1.0)).clamp(0.0, 1.0);
    }

    // Check if at the very start
    if (firstVisible.index == 0 && firstVisible.itemLeadingEdge >= 0.0) {
      return 0.0;
    }

    // Check if at the very end
    if (lastVisible.index == chunkCount - 1 &&
        lastVisible.itemTrailingEdge <= 1.0) {
      return 1.0;
    }

    // Find the item at the top of the viewport (partially scrolled past)
    final topItem = sortedPositions.firstWhere(
      (p) => p.itemLeadingEdge <= 0 && p.itemTrailingEdge > 0,
      orElse: () => firstVisible,
    );

    // Calculate how much of the top item has been scrolled past
    double scrolledPastRatio = 0.0;
    if (topItem.itemLeadingEdge < 0) {
      final itemHeight = topItem.itemTrailingEdge - topItem.itemLeadingEdge;
      if (itemHeight > 0) {
        scrolledPastRatio = (-topItem.itemLeadingEdge / itemHeight).clamp(
          0.0,
          1.0,
        );
      }
    }

    // Calculate progress with an adjusted denominator
    // The maximum scrollable position is when the last chunk's trailing edge = 1.0
    // So the range is [0, chunkCount - viewportChunks] but we approximate
    // by using a reduced denominator to account for viewport height

    // Estimate how many chunks fit in viewport
    final visibleChunkCount = sortedPositions.length;

    // Effective scroll range: we can't scroll past when last chunk hits bottom
    // So the denominator should be (chunkCount - visibleChunkCount + 1)
    final effectiveRange = (chunkCount - visibleChunkCount + 1).clamp(
      1,
      chunkCount,
    );

    // Progress = how far through the effective range
    final progress = (topItem.index + scrolledPastRatio) / effectiveRange;

    return progress.clamp(0.0, 1.0);
  }

  @override
  void initState() {
    super.initState();
    _ownedService = widget.service == null ? MarkdownRenderService() : null;
    // Listen to scroll position changes and notify parent
    _itemPositionsListener.itemPositions.addListener(_onPositionsChanged);
  }

  @override
  void dispose() {
    _rebuildDebounce?.cancel();
    _itemPositionsListener.itemPositions.removeListener(_onPositionsChanged);
    // Only dispose the service we own. An externally-supplied service
    // is the caller's responsibility (e.g. a bloc disposes its own
    // service in `close()`).
    _ownedService?.dispose();
    super.dispose();
  }

  void _onPositionsChanged() {
    widget.onScrollProgress?.call(scrollProgress);

    final positions = _itemPositionsListener.itemPositions.value;
    if (positions.isEmpty || _builder == null) return;

    final firstVisible = positions.reduce((a, b) => a.index < b.index ? a : b);

    // Detect scroll direction and pre-warm adjacent chunks
    if (_lastFirstVisibleChunk >= 0) {
      final newDirection = firstVisible.index > _lastFirstVisibleChunk
          ? 1
          : (firstVisible.index < _lastFirstVisibleChunk ? -1 : 0);
      if (newDirection != 0) {
        _lastScrollDirection = newDirection;
        _preWarmAdjacentChunks(firstVisible.index);
      }
    }
    _lastFirstVisibleChunk = firstVisible.index;
  }

  /// Pre-warm cache for chunks in the scroll direction
  void _preWarmAdjacentChunks(int currentChunk) {
    if (_builder == null) return;

    // Pre-warm 2 chunks ahead in scroll direction
    if (_lastScrollDirection > 0) {
      // Scrolling down - pre-warm next chunks
      for (int i = 1; i <= 2; i++) {
        _renderService.preWarmChunk(currentChunk + i);
      }
    } else if (_lastScrollDirection < 0) {
      // Scrolling up - pre-warm previous chunks
      for (int i = 1; i <= 2; i++) {
        _renderService.preWarmChunk(currentChunk - i);
      }
    }
  }

  /// Scrolls to the chunk containing the given source offset.
  /// Returns true if scroll was successful.
  ///
  /// On the Mac the offset is a found match's, and the text stands still
  /// while that is in view.
  Future<bool> scrollToSourceOffset(
    int sourceOffset, {
    Duration duration = const Duration(milliseconds: 300),
  }) async {
    if (_builder == null || _builder!.chunkCount == 0) {
      return false;
    }
    if (MacLayout.active) {
      // The render bloc has handed the match over as the current one by the
      // time the next frame is laid out.
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => _showMatchAt(sourceOffset))
        ..ensureVisualUpdate();
      return true;
    }

    final chunkIndex = _builder!.getChunkIndexForOffset(sourceOffset);
    if (chunkIndex < 0 || chunkIndex >= _builder!.chunkCount) {
      return false;
    }

    // Calculate alignment within the chunk for better positioning
    final chunkRange = _builder!.getChunkOffsetRange(chunkIndex);
    final chunkStart = chunkRange[0];
    final chunkEnd = chunkRange[1];
    final chunkLength = chunkEnd - chunkStart;

    // Position the chunk in the upper portion of the viewport
    double alignment = 0.2;
    if (chunkLength > 0) {
      final relativePos = (sourceOffset - chunkStart) / chunkLength;
      alignment = (relativePos * 0.3).clamp(0.1, 0.4);
    }

    _slidingTo = null;
    _itemScrollController.scrollTo(
      index: chunkIndex,
      duration: duration,
      curve: Curves.easeInOut,
      alignment: alignment,
    );

    return true;
  }

  void _showMatchAt(int sourceOffset) {
    if (!mounted || _bringIntoView(sourceOffset)) return;
    final chunk = _builder?.getChunkIndexForOffset(sourceOffset) ?? -1;
    if (chunk < 0 || chunk >= chunkCount) return;
    _jumpTo(chunk);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bringIntoView(sourceOffset, always: true);
    });
  }

  /// Brings the current match, which stands at [sourceOffset], to the middle of
  /// the view where it is out of it, or [always]. False where its chunk is not
  /// laid out.
  ///
  /// One that is not drawn, in a link's address say, is shown by its line.
  bool _bringIntoView(int sourceOffset, {bool always = false}) {
    final view = context.findRenderObject();
    final place = _placeOfCurrentMatch() ?? _placeInLine(sourceOffset);
    if (view is! RenderBox || place == null) return false;
    final height = view.size.height;
    if (always || place.top < 0 || place.bottom > height) {
      _scrollWithin(by: place.center.dy - height / 2);
    }
    return true;
  }

  /// Where the current match is drawn, by its first row.
  Rect? _placeOfCurrentMatch() {
    final style = _builder?.style.currentMatchStyle;
    if (style == null) return null;
    return _firstPlace((paragraph) {
      var offset = 0;
      TextSelection? run;
      paragraph.text.visitChildren((span) {
        final length = span is TextSpan ? span.text!.length : 1;
        if (span.style == style) {
          run = TextSelection(
            baseOffset: offset,
            extentOffset: offset + length,
          );
        }
        offset += length;
        return run == null;
      });
      final match = run;
      if (match == null) return null;
      return paragraph.getBoxesForSelection(match).firstOrNull?.toRect();
    });
  }

  /// The row of its line that stands nearest to [sourceOffset], by the share of
  /// the line's source before it.
  Rect? _placeInLine(int sourceOffset) {
    final builder = _builder;
    if (builder == null || builder.chunkCount == 0) return null;
    final line = builder.getLineIndexForOffset(sourceOffset);
    final chunk = builder.chunkIndexForLine(line);
    final spans = builder.buildChunk(chunk);
    // A line break stands between the spans of two lines.
    final own = (line - builder.chunkStartLine(chunk)) * 2;
    final start = _lengthOf(spans.take(own));
    final drawn = TextSelection(
      baseOffset: start,
      extentOffset: start + _lengthOf([spans[own]]),
    );
    return _firstPlace((paragraph) {
      if (!identical(_spansOf(paragraph), spans)) return null;
      final boxes = paragraph.getBoxesForSelection(drawn);
      if (boxes.isEmpty) {
        // A comment's line is there, and nothing in it.
        return paragraph.getOffsetForCaret(drawn.base, Rect.zero) &
            Size(0, _rowHeight);
      }
      final all = boxes
          .map((box) => box.toRect())
          .reduce((all, box) => all.expandToInclude(box));
      final [first, end] = builder.getLineOffsetRange(line);
      final row = min(all.height, _rowHeight);
      final above = (sourceOffset - first) / max(1, end - first);
      return Offset(all.left, all.top + (all.height - row) * above) &
          Size(all.width, row);
    });
  }

  /// The chunk's spans that [paragraph] draws, null for one inside a line.
  static List<InlineSpan>? _spansOf(RenderParagraph paragraph) =>
      switch (paragraph.text) {
        TextSpan(children: [TextSpan(:final children)]) => children,
        _ => null,
      };

  static int _lengthOf(Iterable<InlineSpan> spans) => spans.fold(
    0,
    (length, span) =>
        length + span.toPlainText(includeSemanticsLabels: false).length,
  );

  /// What [placeOf] says of the first paragraph of this view that it has an
  /// answer to, in the view's own measure.
  Rect? _firstPlace(Rect? Function(RenderParagraph paragraph) placeOf) {
    final view = context.findRenderObject();
    Rect? found;
    void visit(RenderObject object) {
      if (found != null) return;
      if (object is RenderParagraph) {
        final place = placeOf(object);
        if (place != null) {
          found = MatrixUtils.transformRect(object.getTransformTo(view), place);
          return;
        }
      }
      object.visitChildren(visit);
    }

    view?.visitChildren(visit);
    return found;
  }

  /// The line [scrollToLineIndex] is sliding to, until it is there. Whatever
  /// scrolls elsewhere clears it: a slide called off before its first frame
  /// never says that it is over.
  int? _slidingTo;

  void _jumpTo(int chunk, {double alignment = 0.0}) {
    _slidingTo = null;
    _itemScrollController.jumpTo(index: chunk, alignment: alignment);
  }

  /// Scrolls to show a specific line index.
  /// Used for syncing scroll position between editor and preview.
  Future<bool> scrollToLineIndex(
    int lineIndex,
    int totalLines, {
    Duration duration = const Duration(milliseconds: 300),
    bool animate = true,
  }) async {
    if (_builder == null || _builder!.chunkCount == 0 || totalLines <= 0) {
      return false;
    }

    // Calculate chunk index from line index (block-aligned chunks have
    // variable line counts, so this is a binary search, not division).
    final chunkIndex = _builder!.chunkIndexForLine(lineIndex);
    if (chunkIndex < 0 || chunkIndex >= _builder!.chunkCount) {
      return false;
    }

    // Calculate alignment - position within chunk
    final chunkStart = _builder!.chunkStartLine(chunkIndex);
    final chunkLines = _builder!.chunkLineCount(chunkIndex);
    final lineInChunk = lineIndex - chunkStart;
    final alignment = chunkLines > 0
        ? (lineInChunk / chunkLines * 0.3).clamp(0.1, 0.4)
        : 0.1;

    if (animate) {
      _slidingTo = lineIndex;
      unawaited(
        _itemScrollController
            .scrollTo(
              index: chunkIndex,
              duration: duration,
              curve: Curves.easeInOut,
              alignment: alignment,
            )
            .whenComplete(() {
              if (_slidingTo == lineIndex) _slidingTo = null;
            }),
      );
    } else {
      _jumpTo(chunkIndex, alignment: alignment);
    }

    return true;
  }

  /// Whether the reader is still about where [scrollToLineIndex] brings them
  /// for [line], or on the way there: its chunk begins in view, which is all
  /// there is to see of one taller than the view, or the row the line starts
  /// with is there.
  bool isNearLine(int line) {
    final builder = _builder;
    final view = context.findRenderObject();
    if (builder == null || view is! RenderBox || !view.hasSize) return false;
    if (line == _slidingTo) return true;
    // The empty line behind the last line break is none of the builder's: it
    // is where the one before it ends.
    line = min(line, max(0, builder.lineCount - 1));
    final chunk = builder.chunkIndexForLine(line);
    for (final position in _itemPositionsListener.itemPositions.value) {
      if (position.index != chunk) continue;
      final begins = position.itemLeadingEdge;
      if (begins >= 0 && begins < 1) return true;
    }
    final place = _placeInLine(builder.getLineOffsetRange(line).first);
    return place != null && place.bottom > 0 && place.top < view.size.height;
  }

  /// Get the current visible line index (approximate)
  int get currentLineIndex {
    if (_builder == null) return 0;
    final positions = _itemPositionsListener.itemPositions.value;
    if (positions.isEmpty) return 0;

    final firstVisible = positions.reduce((a, b) => a.index < b.index ? a : b);
    return _builder!.chunkStartLine(firstVisible.index);
  }

  /// Get the total number of chunks
  int get chunkCount => _builder?.chunkCount ?? 0;

  /// Scrolls by what is seen less one row, so that a line stays for the eye,
  /// to the note's ends and no further.
  void scrollByPage({required bool forward}) =>
      _scrollBy((seen, row) => max(row, seen - row), forward: forward);

  /// Scrolls by one row, to the note's ends and no further.
  void scrollByRow({required bool forward}) =>
      _scrollBy((_, row) => row, forward: forward);

  /// To the note's very end. By way of its last chunk, which can be longer
  /// than the view: how long it is the list knows only once that is laid out.
  void scrollToEnd() {
    if (chunkCount == 0) return;
    _jumpTo(chunkCount - 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final position = _scrollPosition;
      if (position == null || !position.hasContentDimensions) return;
      position.jumpTo(position.maxScrollExtent);
    });
  }

  void _scrollBy(
    double Function(double seen, double row) step, {
    required bool forward,
  }) {
    final position = _scrollPosition;
    if (position == null || !position.hasContentDimensions) return;
    final by = step(position.viewportDimension, _rowHeight);
    _scrollWithin(by: forward ? by : -by);
  }

  double get _rowHeight =>
      MediaQuery.textScalerOf(context).scale(widget.fontSize) *
      MarkdownConstants.lineHeight;

  /// Scrolls by [by], to the note's ends and no further.
  void _scrollWithin({double by = 0}) {
    final position = _scrollPosition;
    if (position == null || !position.hasContentDimensions) return;
    position.jumpTo(
      (position.pixels + by).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
    );
  }

  /// The list's own position, which its controllers do not hand out: by index
  /// alone a page cannot be said. The first scrollable below this view is the
  /// list.
  ScrollPosition? get _scrollPosition {
    ScrollPosition? found;
    void visit(Element element) {
      if (found != null) return;
      if (element case StatefulElement(state: final ScrollableState state)) {
        found = state.position;
        return;
      }
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return found;
  }

  /// Scroll to a specific progress value (0.0 to 1.0)
  /// Used by interactive scrollbars
  void scrollToProgress(double progress, {bool animate = false}) {
    if (_builder == null || _builder!.chunkCount == 0) return;

    final clampedProgress = progress.clamp(0.0, 1.0);
    final chunkCount = _builder!.chunkCount;

    // Handle edge cases
    if (clampedProgress <= 0.0) {
      _jumpTo(0);
      return;
    }
    if (clampedProgress >= 1.0) {
      // Scroll to the last chunk — alignment 1.0 places its leading edge
      // at the bottom of the viewport, showing the very end of the content.
      _jumpTo(chunkCount - 1, alignment: 1.0);
      return;
    }

    // Estimate visible chunks - we'll use positions if available, else estimate
    final positions = _itemPositionsListener.itemPositions.value;
    int visibleChunkCount = 3; // Default estimate
    if (positions.isNotEmpty) {
      visibleChunkCount = positions.length;
    }

    // Use the same effective range calculation as scrollProgress
    final effectiveRange = (chunkCount - visibleChunkCount + 1).clamp(
      1,
      chunkCount,
    );

    // Calculate target chunk and alignment
    final targetPosition = clampedProgress * effectiveRange;
    final targetChunk = targetPosition.floor().clamp(0, chunkCount - 1);
    final alignment = (targetPosition - targetChunk).clamp(0.0, 0.8);

    if (animate) {
      _slidingTo = null;
      _itemScrollController.scrollTo(
        index: targetChunk,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        alignment: alignment,
      );
    } else {
      _jumpTo(targetChunk, alignment: alignment);
    }
  }

  void _buildCache(BuildContext context) {
    final theme = Theme.of(context);
    final devOptions = DevOptions.instance;
    final debugEnabled =
        devOptions.colorMarkdownBlocks || devOptions.showBlockBoundaries;

    _renderService.prepareWithStyle(
      data: widget.data,
      fontSize: widget.fontSize,
      brightness: theme.brightness,
      style: LineMarkdownStyle.fromTheme(theme, widget.fontSize),
      linesPerChunk: widget.linesPerChunk,
      debugEnabled: debugEnabled,
      searchHighlights: widget.searchHighlights,
      currentHighlightIndex: widget.currentHighlightIndex,
      moneyConfig: widget.moneyConfig,
      colorPalette: widget.colorPalette,
      onLinkTap: _handleLinkTap,
      onCheckboxTap: _handleCheckboxTap,
      onGhostTap: widget.onGhostTap,
      onTagTap: widget.onTagTap,
      onWikiLinkTap: widget.onTapWikiLink,
      onMoneyTap: widget.onMoneyTap,
    );
  }

  void _handleLinkTap(String url) {
    widget.onTapLink?.call(url);
  }

  void _handleCheckboxTap(int start, int end, bool isChecked) {
    if (widget.onCheckboxToggle == null) return;

    widget.onCheckboxToggle!(
      CheckboxToggleInfo(
        start: start,
        end: end,
        replacement: isChecked ? '[ ]' : '[x]',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _buildCache(context);

    final baseStyle = TextStyle(
      fontSize: widget.fontSize,
      height: MarkdownConstants.lineHeight,
    );

    final chunkCount = _builder?.chunkCount ?? 0;

    // Add a spacer item for short content to prevent centering
    // The spacer fills remaining viewport space, forcing content to top
    final isShortContent = chunkCount <= 3;
    final itemCount = isShortContent ? chunkCount + 1 : chunkCount;

    // Cache debug state ONCE per build, not per chunk
    final devOptions = DevOptions.instance;
    final showColors = devOptions.colorMarkdownBlocks;
    final showBorders = devOptions.showBlockBoundaries;
    final debugEnabled = showColors || showBorders;

    // SelectionArea enables text selection across all chunks
    final Widget list = SelectionArea(
      child: ScrollablePositionedList.builder(
        itemScrollController: _itemScrollController,
        itemPositionsListener: _itemPositionsListener,
        padding: widget.padding ?? const EdgeInsets.all(AppSpacing.lg),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          // Spacer item - fills remaining space to prevent centering
          if (isShortContent && index == chunkCount) {
            return LayoutBuilder(
              builder: (context, constraints) {
                // Get viewport height and create spacer to fill it
                final viewportHeight = MediaQuery.of(context).size.height;
                return SizedBox(height: viewportHeight * 0.7);
              },
            );
          }

          if (_builder == null || index >= chunkCount) {
            return const SizedBox.shrink();
          }

          // Build chunk spans (cached internally)
          final chunkSpans = _builder!.buildChunk(index);

          // Build the text widget
          Widget chunkWidget = Text.rich(
            TextSpan(style: baseStyle, children: chunkSpans),
          );

          // Wrap with double-tap detector if callback is provided
          if (widget.onDoubleTapLine != null) {
            chunkWidget = DoubleTapLineDetector(
              chunkStartLine: _builder!.chunkStartLine(index),
              chunkLineCount: _builder!.chunkLineCount(index),
              totalLines: _builder!.lineCount,
              fontSize: widget.fontSize,
              onDoubleTapLine: widget.onDoubleTapLine!,
              lineHeightScales: _builder!.getLineHeightScales(index),
              child: chunkWidget,
            );
          }

          // Early exit if debug disabled - no extra work
          if (!debugEnabled) {
            return RepaintBoundary(child: chunkWidget);
          }

          // Debug mode: wrap in colored/bordered container
          final colorIndex = index % _debugColors.length;

          if (showBorders) {
            // Full debug with borders and label
            chunkWidget = Container(
              decoration: BoxDecoration(
                color: showColors ? _debugColors[colorIndex] : null,
                border: Border.all(
                  color: _debugBorderColors[colorIndex],
                  width: 2,
                ),
                borderRadius: _debugBorderRadius,
              ),
              padding: _debugPadding,
              margin: _debugMargin,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: _debugLabelPadding,
                    margin: _debugLabelMargin,
                    decoration: BoxDecoration(
                      color: _debugBorderColors[colorIndex],
                      borderRadius: _debugLabelBorderRadius,
                    ),
                    child: Text('Chunk $index', style: _debugLabelStyle),
                  ),
                  chunkWidget,
                ],
              ),
            );
          } else if (showColors) {
            // Just background color, minimal overhead
            chunkWidget = Container(
              color: _debugColors[colorIndex],
              child: chunkWidget,
            );
          }

          // RepaintBoundary isolates repaints to this chunk only
          return RepaintBoundary(child: chunkWidget);
        },
      ),
    );
    // A finger ends the slide, before it has begun as well: the list then says
    // nothing of it.
    final view = Listener(onPointerDown: (_) => _slidingTo = null, child: list);
    if (!MacLayout.active) return view;
    // The margins and the space under the text are the text's own, as they
    // are in the editor; a paragraph's cursor covers its glyphs alone.
    return MouseRegion(cursor: SystemMouseCursors.text, child: view);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // DEBUG STYLING CONSTANTS (static to avoid recreation)
  // ═══════════════════════════════════════════════════════════════════════════

  static const List<Color> _debugColors = [
    Color(0x40E91E63), // pink 💖
    Color(0x40FF5722), // deep orange
    Color(0x40FF9800), // orange
    Color(0x40FFEB3B), // yellow
    Color(0x4000E676), // green accent
    Color(0x4000BCD4), // cyan
    Color(0x402196F3), // blue
    Color(0x407C4DFF), // deep purple accent
    Color(0x409C27B0), // purple
    Color(0x40F50057), // pink accent
    Color(0x4000E5FF), // cyan accent
    Color(0x4076FF03), // lime accent
  ];

  static const List<Color> _debugBorderColors = [
    Color(0xFFE91E63), // pink 💖
    Color(0xFFFF5722), // deep orange
    Color(0xFFFF9800), // orange
    Color(0xFFFFEB3B), // yellow
    Color(0xFF00E676), // green accent
    Color(0xFF00BCD4), // cyan
    Color(0xFF2196F3), // blue
    Color(0xFF7C4DFF), // deep purple accent
    Color(0xFF9C27B0), // purple
    Color(0xFFF50057), // pink accent
    Color(0xFF00E5FF), // cyan accent
    Color(0xFF76FF03), // lime accent
  ];

  static const BorderRadius _debugBorderRadius = BorderRadius.all(
    Radius.circular(8),
  );
  static const BorderRadius _debugLabelBorderRadius = BorderRadius.all(
    Radius.circular(4),
  );
  static const EdgeInsets _debugPadding = EdgeInsets.all(8);
  static const EdgeInsets _debugMargin = EdgeInsets.symmetric(vertical: 4);
  static const EdgeInsets _debugLabelPadding = EdgeInsets.symmetric(
    horizontal: 6,
    vertical: 2,
  );
  static const EdgeInsets _debugLabelMargin = EdgeInsets.only(bottom: 4);
  static const TextStyle _debugLabelStyle = TextStyle(
    color: Colors.white,
    fontSize: 10,
    fontWeight: FontWeight.bold,
  );
}
