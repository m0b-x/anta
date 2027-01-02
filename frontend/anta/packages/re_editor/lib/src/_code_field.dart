part of re_editor;

class _CodeField extends SingleChildRenderObjectWidget {
  final ViewportOffset verticalViewport;
  final ViewportOffset? horizontalViewport;
  final CodeScrollController scrollController;
  final double verticalScrollbarWidth;
  final double horizontalScrollbarHeight;
  final CodeLines codes;
  final CodeLineSelection selection;
  final List<CodeLineSelection>? highlightSelections;
  final CodeLineSelection? currentHighlightSelection;
  final TextStyle textStyle;
  final bool hasFocus;
  final _CodeHighlighter highlighter;
  final ValueNotifier<bool> showCursorNotifier;
  final ValueNotifier<_FloatingCursorState> floatingCursorNotifier;
  final ValueChanged<List<CodeLineRenderParagraph>> onRenderParagraphsChanged;
  final Color selectionColor;
  final Color highlightColor;
  final Color currentHighlightColor;
  final BorderSide? currentHighlightBorder;
  final Color cursorColor;
  final Color floatingCursorColor;
  final Color? cursorLineColor;
  final Color? chunkIndicatorColor;
  final double cursorWidth;
  final double floatingCursorWidth;
  final EdgeInsetsGeometry padding;
  final bool readOnly;
  final int? maxLengthSingleLineRendering;
  final LayerLink startHandleLayerLink;
  final LayerLink endHandleLayerLink;
  final String? semanticsLabel;
  final VoidCallback onSemanticsTap;
  final VoidCallback? onSemanticsDidGainAccessibilityFocus;
  final ValueChanged<CodeLineSelection> onSemanticsSetSelection;
  final List<CodeEditorSemanticsZone> Function(int lineIndex)? semanticsZonesOf;
  final ValueChanged<CodeLinePosition> onSemanticsPerformZone;
  final CodeEditorTapInterceptor? tapInterceptor;
  final bool keepsPlaceThroughZoom;

  _CodeField({
    super.key,
    required this.verticalViewport,
    required this.horizontalViewport,
    required this.scrollController,
    required this.verticalScrollbarWidth,
    required this.horizontalScrollbarHeight,
    required this.codes,
    required this.selection,
    required this.highlightSelections,
    this.currentHighlightSelection,
    required this.textStyle,
    required this.hasFocus,
    required this.highlighter,
    required this.showCursorNotifier,
    required this.floatingCursorNotifier,
    required this.onRenderParagraphsChanged,
    required this.selectionColor,
    required this.highlightColor,
    required this.currentHighlightColor,
    this.currentHighlightBorder,
    required this.cursorColor,
    floatingCursorColor,
    this.cursorLineColor,
    this.chunkIndicatorColor,
    required this.cursorWidth,
    floatingCursorWidth,
    required this.padding,
    required this.readOnly,
    this.maxLengthSingleLineRendering,
    required this.startHandleLayerLink,
    required this.endHandleLayerLink,
    required this.semanticsLabel,
    required this.onSemanticsTap,
    required this.onSemanticsDidGainAccessibilityFocus,
    required this.onSemanticsSetSelection,
    required this.semanticsZonesOf,
    required this.onSemanticsPerformZone,
    required this.tapInterceptor,
    required this.keepsPlaceThroughZoom,
  })  : assert(codes.isNotEmpty),
        floatingCursorColor = floatingCursorColor ?? cursorColor,
        floatingCursorWidth = floatingCursorWidth ?? cursorWidth;

  @override
  RenderObject createRenderObject(BuildContext context) => _CodeFieldRender(
        verticalViewport: verticalViewport,
        horizontalViewport: horizontalViewport,
        scrollController: scrollController,
        verticalScrollbarWidth: verticalScrollbarWidth,
        horizontalScrollbarHeight: horizontalScrollbarHeight,
        codes: codes,
        selection: selection,
        highlightSelections: highlightSelections,
        currentHighlightSelection: currentHighlightSelection,
        textStyle: textStyle,
        hasFocus: hasFocus,
        highlighter: highlighter,
        showCursorNotifier: showCursorNotifier,
        floatingCursorNotifier: floatingCursorNotifier,
        onRenderParagraphsChanged: onRenderParagraphsChanged,
        selectionColor: selectionColor,
        highlightColor: highlightColor,
        currentHighlightColor: currentHighlightColor,
        currentHighlightBorder: currentHighlightBorder,
        cursorColor: cursorColor,
        floatingCursorColor: floatingCursorColor,
        cursorLineColor: cursorLineColor,
        chunkIndicatorColor: chunkIndicatorColor,
        cursorWidth: cursorWidth,
        floatingCursorWidth: floatingCursorWidth,
        padding: padding,
        readOnly: readOnly,
        maxLengthSingleLineRendering: maxLengthSingleLineRendering,
        startHandleLayerLink: startHandleLayerLink,
        endHandleLayerLink: endHandleLayerLink,
        semanticsLabel: semanticsLabel,
        onSemanticsTap: onSemanticsTap,
        onSemanticsDidGainAccessibilityFocus:
            onSemanticsDidGainAccessibilityFocus,
        onSemanticsSetSelection: onSemanticsSetSelection,
        semanticsZonesOf: semanticsZonesOf,
        onSemanticsPerformZone: onSemanticsPerformZone,
      )
        ..tapInterceptor = tapInterceptor
        ..keepsPlaceThroughZoom = keepsPlaceThroughZoom;

  @override
  void updateRenderObject(
      BuildContext context, covariant _CodeFieldRender renderObject) {
    renderObject
      ..verticalViewport = verticalViewport
      ..horizontalViewport = horizontalViewport
      ..scrollController = scrollController
      ..verticalScrollbarWidth = verticalScrollbarWidth
      ..horizontalScrollbarHeight = horizontalScrollbarHeight
      ..codes = codes
      ..selection = selection
      ..highlightSelections = highlightSelections
      ..currentHighlightSelection = currentHighlightSelection
      ..keepsPlaceThroughZoom = keepsPlaceThroughZoom
      ..textStyle = textStyle
      ..hasFocus = hasFocus
      ..highlighter = highlighter
      ..showCursorNotifier = showCursorNotifier
      ..floatingCursorNotifier = floatingCursorNotifier
      ..onRenderParagraphsChanged = onRenderParagraphsChanged
      ..selectionColor = selectionColor
      ..highlightColor = highlightColor
      ..currentHighlightColor = currentHighlightColor
      ..currentHighlightBorder = currentHighlightBorder
      ..cursorColor = cursorColor
      ..floatingCursorColor = floatingCursorColor
      ..cursorLineColor = cursorLineColor
      ..chunkIndicatorColor = chunkIndicatorColor
      ..cursorWidth = cursorWidth
      ..floatingCursorWidth = floatingCursorWidth
      ..padding = padding
      ..readOnly = readOnly
      ..maxLengthSingleLineRendering = maxLengthSingleLineRendering
      ..startHandleLayerLink = startHandleLayerLink
      ..endHandleLayerLink = endHandleLayerLink
      ..semanticsLabel = semanticsLabel
      ..onSemanticsTap = onSemanticsTap
      ..onSemanticsDidGainAccessibilityFocus =
          onSemanticsDidGainAccessibilityFocus
      ..onSemanticsSetSelection = onSemanticsSetSelection
      ..semanticsZonesOf = semanticsZonesOf
      ..onSemanticsPerformZone = onSemanticsPerformZone
      ..tapInterceptor = tapInterceptor;
  }
}

const Duration positionCenteringDuration = Duration(milliseconds: 300);

class _CodeFieldRender extends RenderBox implements MouseTrackerAnnotation {
  ViewportOffset _verticalViewport;
  ViewportOffset? _horizontalViewport;
  CodeScrollController _scrollController;
  double _verticalScrollbarWidth;
  double _horizontalScrollbarHeight;
  CodeLines _codes;
  CodeLineSelection _selection;
  TextStyle _textStyle;
  bool _hasFocus;
  _CodeHighlighter _highlighter;
  ValueNotifier<bool> _showCursorNotifier;
  ValueNotifier<_FloatingCursorState> _floatingCursorNotifier;
  ValueChanged<List<CodeLineRenderParagraph>> _onRenderParagraphsChanged;
  EdgeInsetsGeometry _padding;
  bool _readOnly;
  int? _maxLengthSingleLineRendering;
  Color? _chunkIndicatorColor;
  String? _semanticsLabel;
  VoidCallback _onSemanticsTap;
  VoidCallback? _onSemanticsDidGainAccessibilityFocus;
  ValueChanged<CodeLineSelection> _onSemanticsSetSelection;
  List<CodeEditorSemanticsZone> Function(int lineIndex)? _semanticsZonesOf;
  ValueChanged<CodeLinePosition> _onSemanticsPerformZone;

  /// Read when a press or a mouse asks, and by no layout or paint, so
  /// setting it schedules nothing.
  CodeEditorTapInterceptor? tapInterceptor;

  bool keepsPlaceThroughZoom = false;

  /// What the next layout has at the top of the view, wherever the lines
  /// before it then are; null where the scroll offset says it.
  _ViewTop? _pendingTop;

  /// The line a call is still trying to bring into view; a later call that
  /// moves the view ends its tries.
  CodeLinePosition? _sought;

  /// Whether a press that was not claimed is down: until it is up it drags a
  /// selection, and the pointer says so over a link too.
  bool isPressed = false;

  /// The zone child nodes built by the last [assembleSemanticsNode] pass,
  /// keyed by line and range so an unchanged zone keeps its node — and
  /// therefore its id — across frames instead of stealing the screen
  /// reader's focus back to the top on every rebuild. The label is not
  /// part of the key: a task zone's label carries the task's text, so
  /// typing after the box would otherwise hand the reader a new node per
  /// keystroke; `updateWith` carries the new label onto the kept node.
  Map<Key, SemanticsNode>? _cachedZoneNodes;

  double? _horizontalViewportSize;
  double? _verticalViewportSize;
  MouseCursor _cursor;

  /// Where the last hit test landed when nothing drawn there has a cursor of
  /// its own, viewport-local; null when [_cursor] is the answer.
  Offset? _cursorPosition;

  final Paint _paint;
  final List<CodeLineRenderParagraph> _displayParagraphs;
  final List<_CodeChunkIndicator> _chunkIndicators;
  late final _CodeFieldExtraRender _foregroundRender;
  late final _CodeFieldExtraRender _backgroundRender;
  late double _preferredLineHeight;
  double? _contentHeight;

  _CodeFieldRender({
    required ViewportOffset verticalViewport,
    required ViewportOffset? horizontalViewport,
    required CodeScrollController scrollController,
    required double verticalScrollbarWidth,
    required double horizontalScrollbarHeight,
    required CodeLines codes,
    required CodeLineSelection selection,
    required List<CodeLineSelection>? highlightSelections,
    CodeLineSelection? currentHighlightSelection,
    required TextStyle textStyle,
    required bool hasFocus,
    required _CodeHighlighter highlighter,
    required ValueNotifier<bool> showCursorNotifier,
    required ValueNotifier<_FloatingCursorState> floatingCursorNotifier,
    required ValueChanged<List<CodeLineRenderParagraph>>
        onRenderParagraphsChanged,
    required Color selectionColor,
    required Color highlightColor,
    required Color currentHighlightColor,
    BorderSide? currentHighlightBorder,
    required Color cursorColor,
    required Color floatingCursorColor,
    Color? cursorLineColor,
    Color? chunkIndicatorColor,
    required double cursorWidth,
    required double floatingCursorWidth,
    required EdgeInsetsGeometry padding,
    required bool readOnly,
    int? maxLengthSingleLineRendering,
    required LayerLink startHandleLayerLink,
    required LayerLink endHandleLayerLink,
    required String? semanticsLabel,
    required VoidCallback onSemanticsTap,
    required VoidCallback? onSemanticsDidGainAccessibilityFocus,
    required ValueChanged<CodeLineSelection> onSemanticsSetSelection,
    required List<CodeEditorSemanticsZone> Function(int lineIndex)?
        semanticsZonesOf,
    required ValueChanged<CodeLinePosition> onSemanticsPerformZone,
  })  : _verticalViewport = verticalViewport,
        _horizontalViewport = horizontalViewport,
        _scrollController = scrollController,
        _verticalScrollbarWidth = verticalScrollbarWidth,
        _horizontalScrollbarHeight = horizontalScrollbarHeight,
        _codes = codes,
        _selection = selection,
        _textStyle = textStyle,
        _hasFocus = hasFocus,
        _highlighter = highlighter,
        _showCursorNotifier = showCursorNotifier,
        _floatingCursorNotifier = floatingCursorNotifier,
        _onRenderParagraphsChanged = onRenderParagraphsChanged,
        _padding = padding,
        _readOnly = readOnly,
        _maxLengthSingleLineRendering = maxLengthSingleLineRendering,
        _chunkIndicatorColor = chunkIndicatorColor,
        _paint = Paint(),
        _displayParagraphs = [],
        _chunkIndicators = [],
        _cursor = SystemMouseCursors.text,
        _startHandleLayerLink = startHandleLayerLink,
        _endHandleLayerLink = endHandleLayerLink,
        _semanticsLabel = semanticsLabel,
        _onSemanticsTap = onSemanticsTap,
        _onSemanticsDidGainAccessibilityFocus =
            onSemanticsDidGainAccessibilityFocus,
        _onSemanticsSetSelection = onSemanticsSetSelection,
        _semanticsZonesOf = semanticsZonesOf,
        _onSemanticsPerformZone = onSemanticsPerformZone {
    _backgroundRender = _CodeFieldExtraRender(painters: [
      _CodeCursorLinePainter(cursorLineColor, _selection),
      _CodeFieldSelectionPainter(selectionColor, _selection),
      _CodeFieldHighlightPainter(
          highlightColor, highlightSelections ?? const []),
      // After the all-matches painter, so `find<_CodeFieldHighlightPainter>`
      // still answers that one and the current box paints on top of it.
      _CodeFieldCurrentHighlightPainter(currentHighlightColor, [
        if (currentHighlightSelection != null) currentHighlightSelection,
      ], currentHighlightBorder),
    ]);
    adoptChild(_backgroundRender);
    _foregroundRender = _CodeFieldExtraRender(painters: [
      _CodeFieldCursorPainter(
          position: _selection.extent,
          color: cursorColor,
          width: cursorWidth,
          visible: _showCursorNotifier.value),
      _CodeFieldFloatingCursorPainter(
        position: _floatingCursorNotifier.value,
        color: floatingCursorColor,
        width: floatingCursorWidth,
        height: 0.0,
      )
    ]);
    adoptChild(_foregroundRender);
    _calculatePreferredLineHeight();
  }

  set verticalViewport(ViewportOffset value) {
    if (_verticalViewport == value) {
      return;
    }
    if (attached) {
      _verticalViewport.removeListener(markNeedsLayout);
    }
    _verticalViewport = value;
    if (attached) {
      markNeedsLayout();
      _verticalViewport.addListener(markNeedsLayout);
    }
  }

  set scrollController(CodeScrollController value) {
    if (_scrollController == value) {
      return;
    }
    _scrollController = value;
    if (value._pendingCenter != null) {
      markNeedsLayout();
    }
  }

  set horizontalViewport(ViewportOffset? value) {
    if (_horizontalViewport == value) {
      return;
    }
    if (attached) {
      _horizontalViewport?.removeListener(markNeedsLayout);
    }
    _horizontalViewport = value;
    if (attached) {
      markNeedsLayout();
      _horizontalViewport?.addListener(markNeedsLayout);
    }
  }

  set verticalScrollbarWidth(double value) {
    if (_verticalScrollbarWidth == value) {
      return;
    }
    _verticalScrollbarWidth = value;
    markNeedsLayout();
  }

  set horizontalScrollbarHeight(double value) {
    if (_horizontalScrollbarHeight == value) {
      return;
    }
    _horizontalScrollbarHeight = value;
    markNeedsLayout();
  }

  set codes(CodeLines value) {
    if (_codes.equals(value)) {
      return;
    }
    _codes = value;
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  set selection(CodeLineSelection value) {
    if (_selection == value) {
      return;
    }
    _selection = value;
    _backgroundRender.find<_CodeCursorLinePainter>().selection = value;
    _backgroundRender.find<_CodeFieldSelectionPainter>().selection = value;
    _foregroundRender.find<_CodeFieldCursorPainter>().position = value.extent;
    if (kIsAndroid || kIsIOS) {
      _foregroundRender.find<_CodeFieldCursorPainter>().willDraw =
          _selection.isCollapsed;
    }
    markNeedsLayout();
  }

  set highlightSelections(List<CodeLineSelection>? value) {
    _backgroundRender.find<_CodeFieldHighlightPainter>().selections =
        value ?? const [];
  }

  set textStyle(TextStyle value) {
    if (_textStyle == value) {
      return;
    }
    final RenderComparison comparison = _textStyle.compareTo(value);
    _textStyle = value;
    if (comparison.index >= RenderComparison.layout.index) {
      if (keepsPlaceThroughZoom) {
        _pendingTop ??= _viewTop();
      }
      _calculatePreferredLineHeight();
      markNeedsLayout();
    } else {
      // A change below `layout` — the light/dark textColor flip is the
      // one that happens — still has to relay out. The colour is baked
      // into the `ui.Paragraph`s the provider built, and the provider's
      // `updateBaseStyle` is reached only from the highlighter DURING
      // layout, so a bare markNeedsPaint would redraw the same
      // paragraphs in the old colour. Drop the cached layouts (the two
      // halves of [forceRepaint] that are safe to run outside layout)
      // and let the next layout rebuild them.
      _highlighter.clearCache();
      _displayParagraphs.clear();
      markNeedsLayout();
    }
  }

  TextStyle get textStyle => _textStyle;

  bool get hasFocus => _hasFocus;

  set hasFocus(bool value) {
    if (_hasFocus == value) {
      return;
    }
    _hasFocus = value;
    // Layout, not just paint: the app's span builder reveals the caret
    // line only while focused, and spans are rebuilt at layout.
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  set highlighter(_CodeHighlighter value) {
    if (_highlighter == value) {
      return;
    }
    if (attached) {
      _highlighter.removeListener(markNeedsLayout);
    }
    _highlighter = value;
    if (attached) {
      markNeedsLayout();
      _highlighter.addListener(markNeedsLayout);
    }
  }

  set showCursorNotifier(ValueNotifier<bool> value) {
    if (_showCursorNotifier == value) {
      return;
    }
    if (attached) {
      _showCursorNotifier.removeListener(_onCursorVisibleChanged);
    }
    _showCursorNotifier = value;
    if (attached) {
      _onCursorVisibleChanged();
      _showCursorNotifier.addListener(_onCursorVisibleChanged);
    }
  }

  set floatingCursorNotifier(ValueNotifier<_FloatingCursorState> value) {
    if (_floatingCursorNotifier == value) {
      return;
    }
    if (attached) {
      _floatingCursorNotifier.removeListener(_onFloatingCursorChanged);
    }
    _floatingCursorNotifier = value;
    if (attached) {
      _onFloatingCursorChanged();
      _floatingCursorNotifier.addListener(_onFloatingCursorChanged);
    }
  }

  set onRenderParagraphsChanged(
      ValueChanged<List<CodeLineRenderParagraph>> value) {
    if (_onRenderParagraphsChanged == value) {
      return;
    }
    _onRenderParagraphsChanged = value;
  }

  set selectionColor(Color value) {
    _backgroundRender.find<_CodeFieldSelectionPainter>().color = value;
  }

  set highlightColor(Color value) {
    _backgroundRender.find<_CodeFieldHighlightPainter>().color = value;
  }

  set currentHighlightSelection(CodeLineSelection? value) {
    _backgroundRender.find<_CodeFieldCurrentHighlightPainter>().selections = [
      if (value != null) value,
    ];
  }

  set currentHighlightColor(Color value) {
    _backgroundRender.find<_CodeFieldCurrentHighlightPainter>().color = value;
  }

  set currentHighlightBorder(BorderSide? value) {
    _backgroundRender.find<_CodeFieldCurrentHighlightPainter>().border = value;
  }

  set cursorColor(Color value) {
    _foregroundRender.find<_CodeFieldCursorPainter>().color = value;
  }

  set floatingCursorColor(Color value) {
    _foregroundRender.find<_CodeFieldFloatingCursorPainter>().color = value;
  }

  set cursorLineColor(Color? value) {
    _backgroundRender.find<_CodeCursorLinePainter>().color = value;
  }

  set chunkIndicatorColor(Color? value) {
    if (_chunkIndicatorColor == value) {
      return;
    }
    _chunkIndicatorColor = value;
    markNeedsPaint();
  }

  set cursorWidth(double value) {
    _foregroundRender.find<_CodeFieldCursorPainter>().width = value;
  }

  set floatingCursorWidth(double value) {
    _foregroundRender.find<_CodeFieldFloatingCursorPainter>().width = value;
  }

  double get cursorWidth {
    return _foregroundRender.find<_CodeFieldCursorPainter>().width;
  }

  double get floatingCursorWidth {
    return _foregroundRender.find<_CodeFieldFloatingCursorPainter>().width;
  }

  double get floatingCursorHeight {
    return _foregroundRender.find<_CodeFieldFloatingCursorPainter>().height;
  }

  ValueNotifier<bool> get showCursorNotifier => _showCursorNotifier;

  /// The [LayerLink] of start selection handle.
  ///
  /// [RenderEditable] is responsible for calculating the [Offset] of this
  /// [LayerLink], which will be used as [CompositedTransformTarget] of start handle.
  LayerLink get startHandleLayerLink => _startHandleLayerLink;
  LayerLink _startHandleLayerLink;
  set startHandleLayerLink(LayerLink value) {
    if (_startHandleLayerLink == value) {
      return;
    }
    _startHandleLayerLink = value;
    markNeedsPaint();
  }

  /// The [LayerLink] of end selection handle.
  ///
  /// [RenderEditable] is responsible for calculating the [Offset] of this
  /// [LayerLink], which will be used as [CompositedTransformTarget] of end handle.
  LayerLink get endHandleLayerLink => _endHandleLayerLink;
  LayerLink _endHandleLayerLink;
  set endHandleLayerLink(LayerLink value) {
    if (_endHandleLayerLink == value) {
      return;
    }
    _endHandleLayerLink = value;
    markNeedsPaint();
  }

  /// Track whether position of the start of the selected text is within the viewport.
  ///
  /// For example, if the text contains "Hello World", and the user selects
  /// "Hello", then scrolls so only "World" is visible, this will become false.
  /// If the user scrolls back so that the "H" is visible again, this will
  /// become true.
  ///
  /// This bool indicates whether the text is scrolled so that the handle is
  /// inside the text field viewport, as opposed to whether it is actually
  /// visible on the screen.
  ValueListenable<bool> get selectionStartInViewport =>
      _selectionStartInViewport;
  final ValueNotifier<bool> _selectionStartInViewport =
      ValueNotifier<bool>(true);

  /// Track whether position of the end of the selected text is within the viewport.
  ///
  /// For example, if the text contains "Hello World", and the user selects
  /// "World", then scrolls so only "Hello" is visible, this will become
  /// 'false'. If the user scrolls back so that the "d" is visible again, this
  /// will become 'true'.
  ///
  /// This bool indicates whether the text is scrolled so that the handle is
  /// inside the text field viewport, as opposed to whether it is actually
  /// visible on the screen.
  ValueListenable<bool> get selectionEndInViewport => _selectionEndInViewport;
  final ValueNotifier<bool> _selectionEndInViewport = ValueNotifier<bool>(true);

  double get lineHeight => _preferredLineHeight;

  double? get contentHeight => _contentHeight;

  /// Line height of the paragraph at line [index] — taller than the base
  /// [lineHeight] when the span builder scaled the line (e.g. markdown
  /// headers). Falls back to the base height for off-screen lines.
  double lineHeightOfLine(int index) =>
      findDisplayParagraphByLineIndex(index)?.preferredLineHeight ??
      _preferredLineHeight;

  /// Line height of the paragraph under [localOffset] (viewport-local,
  /// as used by hit tests and the floating cursor), falling back to the
  /// base height when no paragraph is there.
  double lineHeightAtOffset(Offset localOffset) =>
      _findDisplayRenderParagraph(localOffset + paintOffset, true)
          ?.preferredLineHeight ??
      _preferredLineHeight;

  EdgeInsetsGeometry get padding => _padding;

  double get paddingLeft => _padding.resolve(TextDirection.ltr).left;

  double get paddingTop => _padding.resolve(TextDirection.ltr).top;

  double get paddingRight => _padding.resolve(TextDirection.ltr).right;

  double get paddingBottom => _padding.resolve(TextDirection.ltr).bottom;

  set padding(EdgeInsetsGeometry value) {
    if (_padding == value) {
      return;
    }
    double offset = value.resolve(TextDirection.ltr).top -
        _padding.resolve(TextDirection.ltr).top;
    if (_verticalViewport.pixels > 0) {
      if (_verticalViewport.pixels + offset < 0) {
        _verticalViewport.correctBy(0);
      } else {
        _verticalViewport.correctBy(offset);
      }
    }
    _padding = value;
    markNeedsLayout();
  }

  set readOnly(bool value) {
    if (_readOnly == value) {
      return;
    }
    _readOnly = value;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  set maxLengthSingleLineRendering(int? value) {
    if (_maxLengthSingleLineRendering == value) {
      return;
    }
    _maxLengthSingleLineRendering = value;
    markNeedsLayout();
  }

  set semanticsLabel(String? value) {
    if (_semanticsLabel == value) {
      return;
    }
    _semanticsLabel = value;
    markNeedsSemanticsUpdate();
  }

  set onSemanticsTap(VoidCallback value) {
    if (_onSemanticsTap == value) {
      return;
    }
    _onSemanticsTap = value;
    markNeedsSemanticsUpdate();
  }

  set onSemanticsDidGainAccessibilityFocus(VoidCallback? value) {
    if (_onSemanticsDidGainAccessibilityFocus == value) {
      return;
    }
    _onSemanticsDidGainAccessibilityFocus = value;
    markNeedsSemanticsUpdate();
  }

  set onSemanticsSetSelection(ValueChanged<CodeLineSelection> value) {
    if (_onSemanticsSetSelection == value) {
      return;
    }
    _onSemanticsSetSelection = value;
    markNeedsSemanticsUpdate();
  }

  set semanticsZonesOf(
      List<CodeEditorSemanticsZone> Function(int lineIndex)? value) {
    if (_semanticsZonesOf == value) {
      return;
    }
    _semanticsZonesOf = value;
    _cachedZoneNodes = null;
    markNeedsSemanticsUpdate();
  }

  set onSemanticsPerformZone(ValueChanged<CodeLinePosition> value) {
    if (_onSemanticsPerformZone == value) {
      return;
    }
    _onSemanticsPerformZone = value;
    markNeedsSemanticsUpdate();
  }

  /// The editor paints raw ui.Paragraphs and otherwise contributes no
  /// semantics at all, so without this the whole document is invisible
  /// to screen readers. Announce it as a (multiline) text field whose
  /// value is the on-screen window only, never the whole document:
  /// flushSemantics runs after layout, so _displayParagraphs is the
  /// current window and its lines are joined straight from _codes.
  /// None of this runs unless an assistive technology has enabled the
  /// semantics tree.
  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..isTextField = true
      ..isMultiline = true
      ..isReadOnly = _readOnly
      ..isFocused = _hasFocus
      // A non-empty semantics value asserts without a direction; the
      // render is LTR-only (padding/offsets resolve TextDirection.ltr
      // throughout), so announce the same.
      ..textDirection = TextDirection.ltr
      ..value = _visibleWindowText()
      ..onTap = _onSemanticsTap
      ..onSetSelection = _handleSemanticsSetSelection;
    final String? label = _semanticsLabel;
    if (label != null) {
      config.label = label;
    }
    final VoidCallback? didGainAccessibilityFocus =
        _onSemanticsDidGainAccessibilityFocus;
    if (didGainAccessibilityFocus != null) {
      config.onDidGainAccessibilityFocus = didGainAccessibilityFocus;
    }
    final TextSelection? textSelection = _visibleWindowSelection();
    if (textSelection != null) {
      config.textSelection = textSelection;
    }
    if (_semanticsZonesOf != null) {
      config.explicitChildNodes = true;
    }
  }

  /// One child node per interactive zone on the visible lines, so a
  /// screen reader can reach what only a pointer could hit before.
  ///
  /// Zones come from the host per line and are already filtered there
  /// (caret/reveal lines and fence lines enumerate none), so this only
  /// maps ranges onto rects: [CodeLineRenderParagraph.getRangeRects] in
  /// paragraph space, shifted by the paragraph's offset minus the scroll
  /// offset — the transform [_drawText] paints with — then clipped to
  /// the viewport. Nothing here runs unless an assistive technology has
  /// enabled the semantics tree.
  @override
  void assembleSemanticsNode(
    SemanticsNode node,
    SemanticsConfiguration config,
    Iterable<SemanticsNode> children,
  ) {
    final List<CodeEditorSemanticsZone> Function(int lineIndex)? zonesOf =
        _semanticsZonesOf;
    if (zonesOf == null) {
      _cachedZoneNodes = null;
      super.assembleSemanticsNode(node, config, children);
      return;
    }
    final Map<Key, SemanticsNode> cache = <Key, SemanticsNode>{};
    final List<SemanticsNode> zoneNodes = <SemanticsNode>[];
    final int lineCount = _codes.length;
    double ordinal = 0;
    for (final CodeLineRenderParagraph paragraph in _displayParagraphs) {
      final int index = paragraph.index;
      if (index < 0 || index >= lineCount) {
        continue;
      }
      final List<CodeEditorSemanticsZone> zones = zonesOf(index);
      if (zones.isEmpty) {
        continue;
      }
      final Offset origin = paragraph.offset - paintOffset;
      for (final CodeEditorSemanticsZone zone in zones) {
        final Rect? rect = _zoneRect(paragraph, origin, zone);
        if (rect == null) {
          continue;
        }
        final Key key = ValueKey<String>('$index:${zone.start}:${zone.end}');
        final SemanticsConfiguration zoneConfig = SemanticsConfiguration()
          ..sortKey = OrdinalSortKey(ordinal++)
          ..textDirection = TextDirection.ltr
          ..label = zone.label
          ..isLink = zone.isLink
          ..onTap = () => _onSemanticsPerformZone(
              CodeLinePosition(index: index, offset: zone.start));
        final bool? checked = zone.checked;
        if (checked != null) {
          zoneConfig.isChecked = checked;
        }
        final String? value = zone.value;
        if (value != null) {
          zoneConfig.value = value;
        }
        final SemanticsNode? cached = _cachedZoneNodes?.remove(key);
        final SemanticsNode child =
            cached != null && (!cached.attached || cached.parent == node)
                ? cached
                : SemanticsNode(key: key);
        child
          ..updateWith(config: zoneConfig)
          ..rect = rect;
        cache[key] = child;
        zoneNodes.add(child);
      }
    }
    _cachedZoneNodes = cache;
    super.assembleSemanticsNode(node, config, <SemanticsNode>[
      ...children,
      ...zoneNodes,
    ]);
  }

  /// Drops the zone node cache when the semantics tree is torn down, so
  /// a later pass never reuses a node that belongs to a disposed owner
  /// (the platform enables semantics in bursts — an accessibility dump
  /// is one). [RenderParagraph] guards its own child-node cache the same
  /// way, and for the same reason.
  @override
  void clearSemantics() {
    super.clearSemantics();
    _cachedZoneNodes = null;
  }

  /// The zone's rect in this render's local coordinates, or null when it
  /// has no painted cells or falls entirely outside the viewport.
  Rect? _zoneRect(
    CodeLineRenderParagraph paragraph,
    Offset origin,
    CodeEditorSemanticsZone zone,
  ) {
    final List<Rect> rects =
        paragraph.getRangeRects(TextRange(start: zone.start, end: zone.end));
    if (rects.isEmpty) {
      return null;
    }
    Rect rect = rects.first.shift(origin);
    for (final Rect part in rects.skip(1)) {
      rect = rect.expandToInclude(part.shift(origin));
    }
    final double left = max(rect.left, 0);
    final double top = max(rect.top, 0);
    final double right = min(rect.right, size.width);
    final double bottom = min(rect.bottom, size.height);
    if (right <= left || bottom <= top) {
      return null;
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  void _handleSemanticsSetSelection(TextSelection selection) {
    final CodeLinePosition? base =
        positionForWindowOffset(selection.baseOffset);
    final CodeLinePosition? extent =
        positionForWindowOffset(selection.extentOffset);
    if (base == null || extent == null) {
      return;
    }
    _onSemanticsSetSelection(CodeLineSelection(
      baseIndex: base.index,
      baseOffset: base.offset,
      extentIndex: extent.index,
      extentOffset: extent.offset,
    ));
  }

  TextSelection? _visibleWindowSelection() {
    final int? base = windowOffsetForPosition(_selection.base);
    if (base == null) {
      return null;
    }
    final int? extent = windowOffsetForPosition(_selection.extent);
    if (extent == null) {
      return null;
    }
    return TextSelection(baseOffset: base, extentOffset: extent);
  }

  /// Maps a flat offset into the announced visible-window string onto a
  /// document position.
  ///
  /// Offsets are clamped into the window, an offset that lands on one of
  /// the '\n' separators resolves to the end of the line before it, and
  /// the result is null only when the window is empty.
  CodeLinePosition? positionForWindowOffset(int offset) {
    final int lineCount = _codes.length;
    int remaining = max(offset, 0);
    int? lastIndex;
    int lastLength = 0;
    for (final CodeLineRenderParagraph paragraph in _displayParagraphs) {
      final int index = paragraph.index;
      if (index < 0 || index >= lineCount) {
        continue;
      }
      final int length = _codes[index].text.length;
      if (remaining <= length) {
        return CodeLinePosition(index: index, offset: remaining);
      }
      remaining -= length + 1;
      lastIndex = index;
      lastLength = length;
    }
    if (lastIndex == null) {
      return null;
    }
    return CodeLinePosition(index: lastIndex, offset: lastLength);
  }

  /// Maps a document position onto a flat offset into the announced
  /// visible-window string, or null when its line is not on screen.
  int? windowOffsetForPosition(CodeLinePosition position) {
    final int lineCount = _codes.length;
    int offset = 0;
    for (final CodeLineRenderParagraph paragraph in _displayParagraphs) {
      final int index = paragraph.index;
      if (index < 0 || index >= lineCount) {
        continue;
      }
      final int length = _codes[index].text.length;
      if (index == position.index) {
        return offset + min(max(position.offset, 0), length);
      }
      offset += length + 1;
    }
    return null;
  }

  String _visibleWindowText() {
    final int lineCount = _codes.length;
    final List<String> lines = <String>[];
    for (final CodeLineRenderParagraph paragraph in _displayParagraphs) {
      final int index = paragraph.index;
      if (index < 0 || index >= lineCount) {
        continue;
      }
      lines.add(_codes[index].text);
    }
    return lines.join('\n');
  }

  List<CodeLineRenderParagraph> get displayParagraphs => _displayParagraphs;

  Offset get paintOffset =>
      Offset(_horizontalViewport?.pixels ?? 0, _verticalViewport.pixels);

  CodeLineRenderParagraph? findDisplayParagraphByLineIndex(int index) {
    // _displayParagraphs is sorted by `index` ascending and contiguous
    // (or near-contiguous when chunks are involved); binary search for O(log n).
    final list = _displayParagraphs;
    int lo = 0;
    int hi = list.length - 1;
    while (lo <= hi) {
      final int mid = (lo + hi) >> 1;
      final int midIndex = list[mid].index;
      if (midIndex == index) {
        return list[mid];
      } else if (midIndex < index) {
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return null;
  }

  /// Non-mutating hit-test: the text position under a global [position],
  /// or null when the pointer is outside the text area. Used by the tap
  /// interceptor to decide, at tap-down, whether the host app claims the
  /// tap before any selection or focus change happens.
  CodeLinePosition? positionAt({
    required Offset position,
  }) {
    final Offset localPosition = globalToLocal(position);
    if (!isValidPointer(localPosition)) {
      return null;
    }
    return calculateTextPosition(localPosition);
  }

  /// The position [interceptor] is asked about for a pointer at
  /// [localPosition], or null where it is not asked. The press and the
  /// mouse's shape both go through here, so the two cannot disagree.
  CodeLinePosition? interceptPositionAt(
      CodeEditorTapInterceptor interceptor, Offset localPosition) {
    if (!isValidPointer(localPosition) ||
        (interceptor.overTextOnly && !_isOverText(localPosition))) {
      return null;
    }
    return calculateTextPosition(localPosition);
  }

  /// Whether [localPosition] lies on the drawn part of a row: not in the
  /// padding, not past the row's end, not above or below the text.
  bool _isOverText(Offset localPosition) {
    final Offset offset = localPosition + paintOffset;
    final CodeLineRenderParagraph? paragraph =
        _findDisplayRenderParagraph(offset);
    if (paragraph == null) {
      return false;
    }
    final Offset inParagraph = offset - paragraph.offset;
    // The margins are most of what lies beside the text, and need no row.
    if (inParagraph.dx < 0 || inParagraph.dx > paragraph.width) {
      return false;
    }
    final List<Rect> row = paragraph.getRangeRects(
        paragraph.getLineBoundary(paragraph.getPosition(inParagraph)));
    return row.any((rect) => inParagraph.dx >= rect.left) &&
        row.any((rect) => inParagraph.dx <= rect.right);
  }

  CodeLineSelection? setPositionAt({
    required Offset position,
  }) {
    final Offset localPosition = globalToLocal(position);
    if (!isValidPointer(localPosition)) {
      return null;
    }
    final CodeLinePosition? result = calculateTextPosition(localPosition);
    if (result == null) {
      return null;
    }
    return CodeLineSelection.fromPosition(
      position: result,
    );
  }

  CodeLineSelection? extendPositionTo({
    required CodeLineSelection oldSelection,
    required Offset position,
    CodeLineSelection? anchor,
    bool allowOverflow = false,
  }) {
    final Offset localPosition = globalToLocal(position);
    if (!allowOverflow && !isValidPointer(localPosition)) {
      return null;
    }
    final CodeLinePosition? result =
        calculateTextPosition(_nearestInView(localPosition));
    if (result == null) {
      return null;
    }
    if (anchor != null) {
      if (result.isBefore(anchor.start)) {
        return CodeLineSelection.fromPosition(position: result).copyWith(
          baseIndex: anchor.end.index,
          baseOffset: anchor.end.offset,
          baseAffinity: anchor.end.affinity,
        );
      }
      if (result.isAfter(anchor.end)) {
        return CodeLineSelection.fromPosition(position: result).copyWith(
          baseIndex: anchor.start.index,
          baseOffset: anchor.start.offset,
          baseAffinity: anchor.start.affinity,
        );
      }
      return anchor;
    }
    return oldSelection.copyWith(
        extentIndex: result.index,
        extentOffset: result.offset,
        extentAffinity: result.affinity);
  }

  CodeLineRange? selectWord({
    required Offset position,
  }) {
    final Offset localPosition = globalToLocal(position);
    if (!isValidPointer(localPosition)) {
      return null;
    }
    return _selectWord(localPosition);
  }

  /// [localPosition] itself, or the nearest place in the field to one that a
  /// drag took out of it.
  Offset _nearestInView(Offset localPosition) => Offset(
      min(size.width, max(0, localPosition.dx)),
      min(size.height - _preferredLineHeight / 2,
          max(_preferredLineHeight / 2, localPosition.dy)));

  /// The word under [position] where it is on one: on a drawn row, and a
  /// range that has a letter or a digit in it, so no gap and no punctuation.
  CodeLineRange? wordUnder(Offset position) {
    final Offset localPosition = globalToLocal(position);
    if (!isValidPointer(localPosition) || !_isOverText(localPosition)) {
      return null;
    }
    final CodeLineRange? word = _selectWord(localPosition);
    if (word == null ||
        !_SmartTextEditingDelta._wordCharacter.hasMatch(
            _codes[word.index].text.substring(word.start, word.end))) {
      return null;
    }
    return word;
  }

  /// The word or, [byParagraph], the paragraph with its line break at
  /// [position], as a selection that runs forwards; where there is no word,
  /// the caret's place. A [position] a drag took out of the field counts at
  /// its nearest edge.
  CodeLineSelection? unitAt({
    required Offset position,
    required bool byParagraph,
  }) {
    final Offset seen = _nearestInView(globalToLocal(position));
    final CodeLinePosition? at = calculateTextPosition(seen);
    if (at == null) {
      return null;
    }
    if (!byParagraph) {
      final CodeLineRange? word = _selectWord(seen);
      return word == null
          ? CodeLineSelection.fromPosition(position: at)
          : CodeLineSelection.fromRange(range: word);
    }
    final bool isLast = at.index == _codes.length - 1;
    return CodeLineSelection(
      baseIndex: at.index,
      baseOffset: 0,
      extentIndex: isLast ? at.index : at.index + 1,
      extentOffset: isLast ? _codes[at.index].text.length : 0,
    );
  }

  void _jumpVerticallyTo(double offset) {
    _pendingTop = null;
    _sought = null;
    final double? maxOffset = _verticalViewportSize;
    _verticalViewport.jumpTo(
        maxOffset == null ? max(0, offset) : min(max(0, offset), maxOffset));
  }

  /// Whether line [index] is there and the last layout had no place for it.
  bool _isOutOfWindow(int index) =>
      index >= 0 &&
      index < _codes.length &&
      findDisplayParagraphByLineIndex(index) == null;

  /// Has the next layout show the row of [position], [at] says where: 0 is
  /// the view's top edge, 0.5 its middle, 1 its bottom edge.
  ///
  /// For a line the first jump has not brought. That one counts every line
  /// beyond the window as a single row, so among wrapped paragraphs it stops
  /// short of the line or goes past it, and going on like that took a frame a
  /// try and could end with the line still out of sight. This goes by the
  /// real heights, and only of the lines the view will have.
  void _jumpToRow(CodeLinePosition position, {required double at}) {
    _jumpToTop(_topForRow(position, at: at));
  }

  _ViewTop _topForRow(CodeLinePosition position, {required double at}) {
    final IParagraph paragraph = _buildParagraph(position.index);
    final double row = paragraph.getOffset(position.textPosition)?.dy ?? 0;
    return _withinText(_placeFrom(position.index,
        row - (size.height - paragraph.preferredLineHeight) * at));
  }

  /// Goes on with [position] once the next frame has laid out where the view
  /// went, unless a later call has moved the view since or it has gone. A wheel
  /// or a finger that moves it in between does not end the tries: a frame
  /// later the line that was asked for is there all the same.
  void _tryAgainAfterLayout(CodeLinePosition position, VoidCallback again) {
    _sought = position;
    SchedulerBinding.instance.addPostFrameCallback((timeStamp) {
      final ViewportOffset viewport = _verticalViewport;
      if (!identical(_sought, position) ||
          (viewport is ScrollPosition &&
              viewport.context.notificationContext == null)) {
        return;
      }
      again();
    });
  }

  /// Scrolls no further than it takes to have the caret's line at [position]
  /// in view. [isBelow] is for the tries after the first: the line was below
  /// the view when it was asked for, and so comes in at the bottom edge.
  void makePositionVisible(CodeLinePosition position,
      [int tryCount = 0, bool isBelow = false]) {
    final Offset? offset = calculateTextPositionViewportOffset(position);
    if (offset == null) {
      if (tryCount > 0 && _isOutOfWindow(position.index)) {
        _jumpToRow(position, at: isBelow ? 1 : 0);
      } else if (_displayParagraphs.isNotEmpty) {
        final CodeLineRenderParagraph first = _displayParagraphs.first;
        if (position.index < first.index) {
          _jumpVerticallyTo(first.top +
              _preferredLineHeight * (position.index - first.index));
        }
        final CodeLineRenderParagraph last = _displayParagraphs.last;
        if (position.index > last.index) {
          isBelow = true;
          _jumpVerticallyTo(last.bottom -
              size.height +
              _preferredLineHeight * (position.index - last.index));
        }
      }
      if (tryCount < 10) {
        _tryAgainAfterLayout(position,
            () => makePositionVisible(position, tryCount + 1, isBelow));
      }
      return;
    }
    // `offset` is the TOP of the caret and the caret is drawn the
    // paragraph's own height tall, so a scaled line (markdown header)
    // needs its own height here — the flat base height leaves its lower
    // half clipped and reports it as visible.
    final double lineHeight = lineHeightOfLine(position.index);
    if (offset.dy < 0) {
      _jumpVerticallyTo(_verticalViewport.pixels + offset.dy);
    } else if (offset.dy > size.height - lineHeight) {
      _jumpVerticallyTo(
          _verticalViewport.pixels + offset.dy - (size.height - lineHeight));
    }
    if (_horizontalViewport != null) {
      if (offset.dx < 0) {
        _horizontalViewport!.jumpTo(_horizontalViewport!.pixels + offset.dx);
      } else if (offset.dx > size.width - _preferredLineHeight) {
        _horizontalViewport!.jumpTo(_horizontalViewport!.pixels +
            offset.dx -
            (size.width - _preferredLineHeight));
      }
    }
  }

  /// Asks every scrollable **above** the editor to bring [position]'s
  /// caret line on screen — the half of `EditableText.bringIntoView` that
  /// [makePositionVisible] leaves out, since that one stops at the
  /// editor's own viewport.
  ///
  /// The caret rect is clipped to the editor's box first: a caret the
  /// editor itself has not scrolled to yet must not drag the ancestor to
  /// a spot outside the editor. Returns false when the line is not laid
  /// out or the caret is outside the box, so the caller can tell "nothing
  /// to reveal" from "revealed".
  bool showPositionOnScreen(
    CodeLinePosition position, {
    required EdgeInsets margin,
    required Duration duration,
    required Curve curve,
  }) {
    if (!hasSize) {
      return false;
    }
    final Offset? offset = calculateTextPositionViewportOffset(position);
    if (offset == null) {
      return false;
    }
    final double top = max(0.0, offset.dy);
    final double bottom =
        min(size.height, offset.dy + lineHeightOfLine(position.index));
    if (bottom <= top) {
      return false;
    }
    final Rect visible = Rect.fromLTRB(
      offset.dx.clamp(0.0, size.width),
      top,
      (offset.dx + cursorWidth).clamp(0.0, size.width),
      bottom,
    );
    showOnScreen(
        rect: margin.inflateRect(visible), duration: duration, curve: curve);
    return true;
  }

  void makePositionCenterIfInvisible(CodeLinePosition position,
      {int tryCount = 0, bool animated = false}) {
    void scrollViewport(ViewportOffset viewport, num target) {
      if (animated) {
        viewport.animateTo(target.toDouble(),
            duration: positionCenteringDuration, curve: Curves.decelerate);
      } else {
        viewport.jumpTo(target.toDouble());
      }
    }

    final Offset? offset = calculateTextPositionViewportOffset(position);
    if (tryCount > 0 && _isOutOfWindow(position.index)) {
      _jumpToRow(position, at: 0.5);
    } else {
      final double? verticalTarget = _verticalCenteringTarget(position, offset);
      if (verticalTarget != null) {
        _pendingTop = null;
        _sought = null;
        scrollViewport(_verticalViewport, verticalTarget);
      }
    }
    if (offset == null) {
      if (tryCount < 10) {
        _tryAgainAfterLayout(
            position,
            () => makePositionCenterIfInvisible(position,
                tryCount: tryCount + 1, animated: animated));
      }
      return;
    }

    if (_horizontalViewport != null) {
      if (offset.dx < 0) {
        final target =
            max(0, _horizontalViewport!.pixels + offset.dx - size.width / 2);
        scrollViewport(_horizontalViewport!, target);
      } else if (offset.dx > size.width - _preferredLineHeight) {
        final target = min(
          _horizontalViewportSize!,
          _horizontalViewport!.pixels +
              offset.dx +
              _preferredLineHeight -
              size.width / 2,
        );
        scrollViewport(_horizontalViewport!, target);
      }
    }
  }

  /// The vertical scroll offset that centres [position], or null when the
  /// position is already fully visible (or nothing is laid out yet).
  ///
  /// [offset] is `calculateTextPositionViewportOffset(position)`, passed
  /// in because the callers need it too. Null means the line is outside
  /// the display window: the target is then an estimate in the flat
  /// coordinate space beyond the window — measured from the LAST displayed
  /// line and centred by SUBTRACTING half a viewport (adding it, from the
  /// first line, overshot by about two viewports and left the retry to walk
  /// the scroll back — a visible flick). It serves one jump: where that has
  /// not brought the line, the next goes to the line's own row
  /// ([_jumpToRow]). Once the line is laid out the arithmetic is exact, and
  /// it uses the paragraph's own height: `offset` is the caret top, so the
  /// bottom-edge test and the target both need [lineHeightOfLine] or a scaled
  /// line stays half clipped after re-centring.
  ///
  /// Shared by [makePositionCenterIfInvisible] (a scroll after layout, with
  /// post-frame retries) and [_centerIfInvisibleInLayout] (a correction
  /// inside layout, looping until it holds) so the two paths cannot drift.
  double? _verticalCenteringTarget(CodeLinePosition position, Offset? offset) {
    if (_displayParagraphs.isEmpty) {
      return null;
    }
    if (offset == null) {
      final CodeLineRenderParagraph first = _displayParagraphs.first;
      if (position.index < first.index) {
        return max(
            0,
            first.top -
                _preferredLineHeight * (first.index - position.index) -
                size.height / 2);
      }
      final CodeLineRenderParagraph last = _displayParagraphs.last;
      if (position.index > last.index) {
        return max(
          0,
          min(
            _verticalViewportSize!,
            last.bottom +
                _preferredLineHeight * (position.index - last.index) -
                size.height / 2,
          ),
        );
      }
      return null;
    }
    final double lineHeight = lineHeightOfLine(position.index);
    if (offset.dy < paddingTop) {
      return max(0, _verticalViewport.pixels + offset.dy - size.height / 2);
    }
    if (offset.dy > size.height - lineHeight - paddingBottom) {
      return min(
        _verticalViewportSize!,
        _verticalViewport.pixels + offset.dy + lineHeight - size.height / 2,
      );
    }
    return null;
  }

  /// [makePositionCenterIfInvisible] for the layout pass: corrects the
  /// viewport instead of scrolling it, so the frame being laid out is the
  /// one that shows [position] — no jump, no retry frames.
  ///
  /// Loops because the first correction is only an estimate whenever the
  /// target lies outside the window (the space beyond it is flat by
  /// design); a line it has not brought is then built from by its own row,
  /// and once the line is laid out, one more pass centres it exactly and the
  /// next finds nothing left to do. Bounded like the layout cycles
  /// themselves — a line taller than half the viewport can never satisfy
  /// both edge tests.
  void _centerIfInvisibleInLayout(CodeLinePosition position) {
    for (int cycle = 0; cycle < _kMaxLayoutCycles; cycle++) {
      if (cycle > 0 && _isOutOfWindow(position.index)) {
        _placeAtTop(_topForRow(position, at: 0.5));
        _updateDisplayRenderParagraphs();
        return;
      }
      final double? target = _verticalCenteringTarget(
          position, calculateTextPositionViewportOffset(position));
      if (target == null) {
        return;
      }
      final double delta = target - _verticalViewport.pixels;
      if (delta.abs() < precisionErrorTolerance) {
        return;
      }
      _verticalViewport.correctBy(delta);
      _updateDisplayRenderParagraphs();
    }
  }

  void forceRepaint() {
    _highlighter.clearCache();
    _displayParagraphs.clear();
    markNeedsLayout();
  }

  void autoScrollWhenDragging(Offset dragPosition) {
    final Offset offset = globalToLocal(dragPosition);
    final double unit = _preferredLineHeight;
    if (_verticalViewportSize != null) {
      if (offset.dy < unit) {
        _alignTopEdge(offset: _verticalViewport.pixels - unit);
      } else if (offset.dy > size.height - unit) {
        _alignBottomEdge(offset: _verticalViewport.pixels + unit);
      }
    }
    if (_horizontalViewport != null && _horizontalViewportSize != null) {
      if (offset.dx < unit) {
        _horizontalViewport!.jumpTo(max(0, _horizontalViewport!.pixels - unit));
      } else if (offset.dx > size.width - unit) {
        _horizontalViewport!.jumpTo(
            min(_horizontalViewport!.pixels + unit, _horizontalViewportSize!));
      }
    }
  }

  void autoScrollWhenDraggingFloatingCursor(Offset offset) {
    final double unit = _preferredLineHeight;
    if (_verticalViewportSize != null) {
      if (offset.dy == paintBounds.top + paddingTop) {
        _alignTopEdge(offset: _verticalViewport.pixels - unit);
      } else if (offset.dy ==
          paintBounds.bottom - paddingBottom - floatingCursorHeight) {
        _alignBottomEdge(offset: _verticalViewport.pixels + unit);
      }
    }
    if (_horizontalViewport != null && _horizontalViewportSize != null) {
      if (offset.dx < unit) {
        _horizontalViewport!.jumpTo(max(0, _horizontalViewport!.pixels - unit));
      } else if (offset.dx > size.width - unit) {
        _horizontalViewport!.jumpTo(
            min(_horizontalViewport!.pixels + unit, _horizontalViewportSize!));
      }
    }
  }

  int chunkIndicatorHitIndex(Offset position) {
    final Offset localPosition = globalToLocal(position);
    if (!isValidPointer(localPosition)) {
      return -1;
    }
    final int index = _chunkIndicators.indexWhere(
        (chunk) => chunk.canExpand && chunk.region.contains(localPosition));
    if (index < 0) {
      return -1;
    }
    return _chunkIndicators[index].index;
  }

  CodeLinePosition? getUpPosition(CodeLinePosition position) {
    final CodeLineRenderParagraph? paragraph =
        findDisplayParagraphByLineIndex(position.index);
    if (paragraph == null) {
      return null;
    }
    final Offset? offset = paragraph.getOffset(position.textPosition);
    if (offset == null) {
      return null;
    }
    if (offset.dy > 0) {
      return paragraph
          .getPosition(offset - Offset(0, paragraph.preferredLineHeight));
    }
    // The up position is not in this code line
    IParagraph? upParagraph =
        findDisplayParagraphByLineIndex(position.index - 1)?.paragraph;
    if (upParagraph == null) {
      if (position.index > 0) {
        upParagraph = _buildParagraph(position.index - 1);
      } else {
        return null;
      }
    }
    return CodeLinePosition.from(
        index: position.index - 1,
        position: upParagraph.getPosition(Offset(
            offset.dx, upParagraph.height - upParagraph.preferredLineHeight)));
  }

  CodeLinePosition? getDownPosition(CodeLinePosition position) {
    final CodeLineRenderParagraph? paragraph =
        findDisplayParagraphByLineIndex(position.index);
    if (paragraph == null) {
      return null;
    }
    final Offset? offset = paragraph.getOffset(position.textPosition);
    if (offset == null) {
      return null;
    }
    if (offset.dy < paragraph.height - paragraph.preferredLineHeight) {
      return paragraph
          .getPosition(offset + Offset(0, paragraph.preferredLineHeight));
    }
    // The up position is not in this code line
    IParagraph? downParagraph =
        findDisplayParagraphByLineIndex(position.index + 1)?.paragraph;
    if (downParagraph == null) {
      if (position.index < _codes.length - 1) {
        downParagraph = _buildParagraph(position.index + 1);
      } else {
        return null;
      }
    }
    return CodeLinePosition.from(
        index: position.index + 1,
        position: downParagraph.getPosition(Offset(offset.dx, 0)));
  }

  /// The characters of the row [position] is drawn on, seen or not; its
  /// affinity says which row, where one ends and the next begins.
  TextRange rowAt(CodeLinePosition position) {
    final TextRange row = _buildParagraph(position.index)
        .getLineBoundary(position.textPosition);
    return TextRange(start: max(0, row.start), end: max(0, row.end));
  }

  /// What is seen less one row, so that a line stays for the eye.
  double get _pageHeight =>
      max(_preferredLineHeight, size.height - _preferredLineHeight);

  /// The place [inLine] below the top of line [index], said by the line it is
  /// in. By the lines' real heights, where the scroll offset counts one that
  /// is out of sight at a single row; before the first line and after the
  /// last it lies outside of them.
  _LinePlace _placeFrom(int index, double inLine) {
    while (inLine < 0 && index > 0) {
      index--;
      inLine += _buildParagraph(index).height;
    }
    while (index < _codes.length - 1) {
      final double height = _buildParagraph(index).height;
      if (inLine < height) {
        break;
      }
      inLine -= height;
      index++;
    }
    return _LinePlace(index, inLine);
  }

  /// What the view has at its top, or will have with the next layout: a key
  /// held down comes again before a slow frame is drawn. Null with no line
  /// drawn there.
  _LinePlace? _placeAtTopNow() {
    final _ViewTop? pending = _pendingTop;
    if (pending != null) {
      return _placeOf(pending);
    }
    final double pixels = _verticalViewport.pixels;
    final int at =
        _displayParagraphs.indexWhere((paragraph) => paragraph.bottom > pixels);
    if (at < 0) {
      return null;
    }
    final CodeLineRenderParagraph first = _displayParagraphs[at];
    return _LinePlace(first.index, pixels - first.top);
  }

  /// Moves the view by a page, to the text's top and end and no further.
  void scrollByPage({required bool forward}) {
    final _LinePlace? from = _placeAtTopNow();
    if (from == null) {
      return;
    }
    _jumpToTop(_withinText(_placeFrom(
        from.index, from.inLine + (forward ? _pageHeight : -_pageHeight))));
  }

  /// Whether the text goes on from [top] for as long as the view does.
  bool _fillsView(_LinePlace top) {
    double left = size.height - paddingBottom + top.inLine;
    for (int index = top.index; left > 0 && index < _codes.length; index++) {
      left -= _buildParagraph(index).height;
    }
    return left <= 0;
  }

  /// [asked] as the top of the view, no further than the text's top and end.
  _ViewTop _withinText(_LinePlace asked) {
    final _LinePlace top;
    if (_fillsView(asked)) {
      top = asked;
    } else {
      final int lastIndex = _codes.length - 1;
      top = _placeFrom(lastIndex,
          _buildParagraph(lastIndex).height + paddingBottom - size.height);
    }
    final double inLine =
        top.index == 0 ? max(top.inLine, -paddingTop) : top.inLine;
    return _ViewTop(
      index: top.index,
      offset: 0,
      below: inLine / _buildParagraph(top.index).preferredLineHeight,
    );
  }

  /// Moves the view to [top] with the next layout.
  void _jumpToTop(_ViewTop top) {
    final _LinePlace place = _placeOf(top);
    _pendingTop = top;
    _sought = null;
    // Through the viewport, which ends a fling and tells who follows the
    // offset; the layout then has the same offset show this very place.
    _verticalViewport
        .jumpTo(place.index * _preferredLineHeight + paddingTop + place.inLine);
    markNeedsLayout();
  }

  /// Moves the view by a page and says where a caret at [position] goes with
  /// it: as far, under the same x, or to the text's edge where less is left.
  CodeLinePosition goByPage(CodeLinePosition position,
      {required bool forward}) {
    final Offset caret =
        _buildParagraph(position.index).getOffset(position.textPosition) ??
            Offset.zero;
    final _LinePlace place = _placeFrom(position.index,
        caret.dy + (forward ? _pageHeight : -_pageHeight));
    final IParagraph paragraph = _buildParagraph(place.index);
    final CodeLinePosition to;
    if (place.inLine < 0) {
      to = const CodeLinePosition(index: 0, offset: 0);
    } else if (place.inLine >= paragraph.height) {
      to = CodeLinePosition(
          index: place.index, offset: _codes[place.index].length);
    } else {
      to = CodeLinePosition.from(
          index: place.index,
          position: paragraph.getPosition(Offset(caret.dx, place.inLine)));
    }
    scrollByPage(forward: forward);
    // Not before the layout: until then the lines are where they were.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (attached && hasSize) {
        makePositionVisible(to);
      }
    });
    return to;
  }

  /// The mouse tracker reads this right after its hit test, for a mouse
  /// alone. What a press would do is asked here rather than in [hitTest],
  /// which runs for every touch as well.
  @override
  MouseCursor get cursor => _wouldInterceptAtCursor
      ? SystemMouseCursors.click
      : _cursor;

  bool get _wouldInterceptAtCursor {
    final CodeEditorTapInterceptor? interceptor = tapInterceptor;
    final Offset? position = _cursorPosition;
    // A press with Shift extends the selection and is never claimed.
    if (interceptor?.wouldIntercept == null ||
        position == null ||
        isPressed ||
        HardwareKeyboard.instance.isShiftPressed) {
      return false;
    }
    final CodeLinePosition? target =
        interceptPositionAt(interceptor!, position);
    return target != null && interceptor.wouldIntercept!(target);
  }

  @override
  PointerEnterEventListener? get onEnter => null;

  @override
  PointerExitEventListener? get onExit => null;

  @override
  bool get validForMouseTracker => true;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    bool hitTarget = false;
    if (size.contains(position)) {
      result.add(BoxHitTestEntry(this, position));
      final CodeLineRenderParagraph? paragraph =
          _findDisplayRenderParagraph(position + paintOffset);
      final InlineSpan? span = paragraph
          ?.getSpanForPosition(position - paragraph.offset + paintOffset);
      if (span is MouseTrackerAnnotationTextSpan) {
        result.add(HitTestEntry(_MouseTrackerAnnotationTextSpan(
          id: paragraph!.index,
          rects: paragraph
              .getRangeRects(paragraph.getRangeForSpan(span))
              .map((rect) {
            return Rect.fromPoints(
                localToGlobal(rect.topLeft + paragraph.offset - paintOffset),
                localToGlobal(
                    rect.bottomRight + paragraph.offset - paintOffset));
          }).toList(),
          span: span,
        )));
      } else if (span is HitTestTarget) {
        result.add(HitTestEntry(span as HitTestTarget));
      }
      _cursorPosition = null;
      if (_chunkIndicators
          .where((chunk) => chunk.canExpand && chunk.region.contains(position))
          .isNotEmpty) {
        _cursor = SystemMouseCursors.click;
      } else if (span is TextSpan && span.mouseCursor != MouseCursor.defer) {
        _cursor = span.mouseCursor;
      } else {
        _cursor = SystemMouseCursors.text;
        _cursorPosition = position;
      }
      hitTarget = true;
    }
    return hitTarget;
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void attach(covariant PipelineOwner owner) {
    super.attach(owner);
    _foregroundRender.attach(owner);
    _backgroundRender.attach(owner);
    _verticalViewport.addListener(markNeedsLayout);
    _horizontalViewport?.addListener(markNeedsPaint);
    _highlighter.addListener(markNeedsLayout);
    _showCursorNotifier.addListener(_onCursorVisibleChanged);
    _floatingCursorNotifier.addListener(_onFloatingCursorChanged);
  }

  @override
  void detach() {
    _verticalViewport.removeListener(markNeedsLayout);
    _horizontalViewport?.removeListener(markNeedsPaint);
    _highlighter.removeListener(markNeedsLayout);
    _showCursorNotifier.removeListener(_onCursorVisibleChanged);
    _floatingCursorNotifier.removeListener(_onFloatingCursorChanged);
    super.detach();
    _foregroundRender.detach();
    _backgroundRender.detach();
  }

  @override
  void redepthChildren() {
    redepthChild(_foregroundRender);
    redepthChild(_backgroundRender);
    super.redepthChildren();
  }

  @override
  void visitChildren(RenderObjectVisitor visitor) {
    visitor(_foregroundRender);
    visitor(_backgroundRender);
    super.visitChildren(visitor);
  }

  @override
  void markNeedsPaint() {
    super.markNeedsPaint();
    _chunkIndicators.clear();
    _backgroundRender.markNeedsPaint();
    _foregroundRender.markNeedsPaint();
  }

  @override
  void performLayout() {
    // _Trace.begin('CodeField performLayout');
    assert(constraints.maxWidth > 0 && constraints.maxWidth != double.infinity,
        '_CodeField should have an explicit width.');
    assert(
        constraints.maxHeight > 0 && constraints.maxHeight != double.infinity,
        '_CodeField should have an explicit height.');
    size = Size(constraints.maxWidth, constraints.maxHeight);
    _foregroundRender.layout(constraints);
    _backgroundRender.layout(constraints);
    if (_horizontalViewport != null) {
      _horizontalViewport!.applyViewportDimension(size.width);
    }
    _verticalViewport.applyViewportDimension(size.height);
    final _ViewTop? pendingTop = _pendingTop;
    if (pendingTop != null) {
      _pendingTop = null;
      _placeAtTop(pendingTop);
    }
    _updateDisplayRenderParagraphs();
    final CodeLinePosition? pendingCenter = _scrollController._pendingCenter;
    if (pendingCenter != null) {
      _scrollController._pendingCenter = null;
      _centerIfInvisibleInLayout(pendingCenter);
    }
    // _Trace.end('CodeField performLayout');
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // _Trace.begin('CodeField paint');
    context.paintChild(_backgroundRender, offset);

    final Canvas canvas = context.canvas;
    canvas.save();
    canvas
        .clipRect(Rect.fromLTWH(offset.dx, offset.dy, size.width, size.height));
    _drawText(canvas, offset);
    canvas.restore();

    _updateSelectionExtentsVisibility(offset);

    context.paintChild(_foregroundRender, offset);

    // Anchor each handle at the bottom of its own line, which may be
    // taller than the base height (scaled markdown headers).
    final Offset? startHandlePosition =
        calculateTextPositionViewportOffset(_selection.start);
    if (startHandlePosition != null) {
      _drawHandleLayer(context, _startHandleLayerLink, startHandlePosition,
          offset + Offset(0, lineHeightOfLine(_selection.start.index)));
    }
    final Offset? endHandlePosition =
        calculateTextPositionViewportOffset(_selection.end);
    if (endHandlePosition != null) {
      _drawHandleLayer(context, _endHandleLayerLink, endHandlePosition,
          offset + Offset(0, lineHeightOfLine(_selection.end.index)));
    }
    // _Trace.end('CodeField paint');
  }

  @override
  void dispose() {
    _foregroundRender.dispose();
    _backgroundRender.dispose();
    super.dispose();
  }

  CodeLinePosition? calculateTextPosition(Offset localPosition) {
    final Offset offset = localPosition + paintOffset;
    final CodeLineRenderParagraph? target =
        _findDisplayRenderParagraph(offset, true);
    if (target == null) {
      return null;
    }
    // Below the document's last line the finger's x means nothing: the
    // position is the document end, a line-end offset every tap
    // interceptor passes through, instead of whatever sits under that x
    // on the last line (a task box at the left edge, a tag).
    if (offset.dy >= target.bottom && target.index == _codes.length - 1) {
      return CodeLinePosition(
          index: target.index, offset: _codes[target.index].length);
    }
    return target.getPosition(offset - target.offset);
  }

  Offset? calculateTextPositionViewportOffset(CodeLinePosition position) {
    final CodeLineRenderParagraph? paragraph =
        findDisplayParagraphByLineIndex(position.index);
    if (paragraph == null) {
      return null;
    }
    final Offset? offset = paragraph.getOffset(position);
    if (offset == null) {
      return null;
    }
    return offset + paragraph.offset - paintOffset;
  }

  Offset? calculateTextPositionScreenOffset(
      CodeLinePosition position, bool rightBottom) {
    final Offset? offset = calculateTextPositionViewportOffset(position);
    if (offset != null) {
      return localToGlobal(rightBottom
          ? offset + Offset(0, lineHeightOfLine(position.index))
          : offset);
    }
    return null;
  }

  static const int _kMaxLayoutCycles = 10;

  /// The row at the top of the view, by what survives another wrapping: its
  /// first character, and how much of the row is scrolled out. Null at the
  /// text's top, which stays the top.
  _ViewTop? _viewTop() {
    final double pixels = _verticalViewport.pixels;
    final int at =
        _displayParagraphs.indexWhere((paragraph) => paragraph.bottom > pixels);
    if (at < 0 || pixels <= paddingTop) {
      return null;
    }
    final CodeLineRenderParagraph paragraph = _displayParagraphs[at];
    // The first line drawn can begin a little below the view's top, after a
    // jump to where no line was laid out yet.
    final double inParagraph = max(0, pixels - paragraph.top);
    final TextRange row = paragraph.getLineBoundary(
        paragraph.paragraph.getPosition(Offset(0, inParagraph)));
    final int offset = max(0, row.start);
    return _ViewTop(
      index: paragraph.index,
      offset: offset,
      below: (inParagraph - _rowTopOf(paragraph.paragraph, offset)) /
          paragraph.preferredLineHeight,
    );
  }

  /// Where in [paragraph] the row that begins at [offset] has its top.
  static double _rowTopOf(IParagraph paragraph, int offset) =>
      paragraph.getOffset(TextPosition(offset: offset))?.dy ?? 0;

  _LinePlace _placeOf(_ViewTop top) {
    final int index = min(top.index, _codes.length - 1);
    final IParagraph paragraph = _buildParagraph(index);
    return _LinePlace(
        index,
        _rowTopOf(paragraph, min(top.offset, _codes[index].length)) +
            top.below * paragraph.preferredLineHeight);
  }

  /// Moves the view to [top] inside the layout. The window is built from that
  /// line, for a line before it only counts one row until it is seen.
  void _placeAtTop(_ViewTop top) {
    final _LinePlace place = _placeOf(top);
    _verticalViewport.correctBy(max(
            0,
            place.index * _preferredLineHeight + paddingTop + place.inLine) -
        _verticalViewport.pixels);
    _displayParagraphs
      ..clear()
      ..addAll(_buildDisplayRenderParagraphs(
          place.index,
          _horizontalViewport == null
              ? constraints.maxWidth - _padding.horizontal
              : double.infinity));
  }

  void _updateDisplayRenderParagraphs([int cycle = 0]) {
    if (cycle > _kMaxLayoutCycles) {
      return;
    }
    final double effectiveWidth;
    if (_horizontalViewport == null) {
      effectiveWidth = constraints.maxWidth - _padding.horizontal;
    } else {
      effectiveWidth = double.infinity;
    }
    final double target = _verticalViewport.pixels;
    if (_displayParagraphs.isEmpty) {
      // Move the scroll offset to zero
      final int startIndex;
      if (target <= paddingTop) {
        startIndex = 0;
      } else {
        startIndex = min(((target - paddingTop) / _preferredLineHeight).ceil(),
            _codes.length - 1);
      }
      _displayParagraphs
          .addAll(_buildDisplayRenderParagraphs(startIndex, effectiveWidth));
    } else {
      if (_codes.length <= _displayParagraphs.first.index) {
        _displayParagraphs.clear();
        _updateDisplayRenderParagraphs(cycle + 1);
        return;
      }
      if (target < _displayParagraphs.first.top) {
        int startIndex = 0;
        double delta = 0;
        double offset = _displayParagraphs.first.top;
        for (int i = _displayParagraphs.first.index - 1; i >= 0; i--) {
          final IParagraph paragraph = _buildParagraph(i, effectiveWidth);
          delta += paragraph.height - _preferredLineHeight;
          offset -= paragraph.height;
          if (target >= offset) {
            startIndex = i;
            break;
          }
        }
        _verticalViewport.correctBy(delta);
        _displayParagraphs.clear();
        _displayParagraphs
            .addAll(_buildDisplayRenderParagraphs(startIndex, effectiveWidth));
      } else if (target > _displayParagraphs.last.bottom) {
        final int startIndex;
        if (target <= paddingTop) {
          startIndex = 0;
        } else {
          startIndex = (target / _preferredLineHeight).floor();
        }
        _displayParagraphs.clear();
        _displayParagraphs
            .addAll(_buildDisplayRenderParagraphs(startIndex, effectiveWidth));
      } else {
        int startIndex = -1;
        double delta = 0;
        for (final CodeLineRenderParagraph paragraph in _displayParagraphs) {
          if (target <= paragraph.bottom) {
            startIndex = paragraph.index;
            break;
          }
          delta += paragraph.paragraph.height - _preferredLineHeight;
        }
        assert(startIndex >= 0);
        _verticalViewport.correctBy(-delta);
        _displayParagraphs.clear();
        _displayParagraphs
            .addAll(_buildDisplayRenderParagraphs(startIndex, effectiveWidth));
      }
    }
    // The codes length maybe changed, this will make the displayParagraphs empty.
    if (_displayParagraphs.isEmpty) {
      _updateDisplayRenderParagraphs(cycle + 1);
      return;
    }
    final double totalHeight = _displayParagraphs.last.bottom +
        (_codes.length - (_displayParagraphs.last.index + 1)) *
            _preferredLineHeight +
        paddingBottom;
    _contentHeight = totalHeight;
    _verticalViewportSize = max(0, totalHeight - size.height);
    if (_verticalViewport.pixels > _verticalViewportSize!) {
      _verticalViewport
          .correctBy(_verticalViewportSize! - _verticalViewport.pixels);
    }
    _verticalViewport.applyContentDimensions(0, _verticalViewportSize!);
    if (_horizontalViewport != null) {
      final double maxWidth =
          _displayParagraphs.map((e) => e.width).reduce(max);
      _horizontalViewportSize =
          max(0, maxWidth + _padding.horizontal - size.width);
      _horizontalViewport!.applyContentDimensions(0, _horizontalViewportSize!);
    }
    // applyContentDimensions will change the _verticalViewport.pixels, we should rebuild.
    if (_displayParagraphs.first.index > 0 &&
        _displayParagraphs.first.offset.dy >
            _verticalViewport.pixels + paddingTop &&
        cycle < _kMaxLayoutCycles) {
      _updateDisplayRenderParagraphs(cycle + 1);
      return;
    }

    _onRenderParagraphsChanged(_displayParagraphs
        .map((e) => e.copyWith(
            offset: Offset(e.offset.dx - (_horizontalViewport?.pixels ?? 0),
                e.offset.dy - _verticalViewport.pixels)))
        .toList());
  }

  void _drawText(Canvas canvas, Offset offset) {
    if (_displayParagraphs.isEmpty) {
      return;
    }
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    for (final CodeLineRenderParagraph paragraph in _displayParagraphs) {
      final Offset drawOffset = paragraph.offset - paintOffset;
      paragraph.draw(canvas, drawOffset);
      _drawChunkIndicatorIfNeeded(canvas, paragraph, drawOffset);
    }
    canvas.restore();
  }

  void _drawChunkIndicatorIfNeeded(
      Canvas canvas, CodeLineRenderParagraph paragraph, Offset offset) {
    if (!paragraph.chunkParent && !paragraph.chunkLongText) {
      return;
    }
    final Color? chunkIndicatorColor =
        _chunkIndicatorColor ?? _textStyle.color?.withAlpha(128);
    if (chunkIndicatorColor == null ||
        chunkIndicatorColor == Colors.transparent) {
      return;
    }
    final Offset? end =
        paragraph.getOffset(TextPosition(offset: paragraph.length));
    if (end == null) {
      return;
    }
    final Rect region =
        _drawChunkIndicator(canvas, chunkIndicatorColor, offset + end);
    _chunkIndicators.add(
        _CodeChunkIndicator(region, paragraph.index, paragraph.chunkParent));
  }

  Rect _drawChunkIndicator(Canvas canvas, Color color, Offset offset) {
    _paint.color = color;
    final double dy = _preferredLineHeight / 2 + 1;
    const double radius = 1;
    const double start = 3;
    const double interval = 3;
    canvas.drawCircle(offset + Offset(start, dy), radius, _paint);
    canvas.drawCircle(offset + Offset(start + interval, dy), radius, _paint);
    canvas.drawCircle(
        offset + Offset(start + interval * 2, dy), radius, _paint);
    return Rect.fromLTWH(offset.dx + start - radius, offset.dy,
        start + interval * 2 + radius, _preferredLineHeight);
  }

  void _drawHandleLayer(PaintingContext context, LayerLink layer,
      Offset position, Offset offset) {
    final Offset point = Offset(
      clampDouble(position.dx, 0.0, size.width),
      clampDouble(position.dy, 0.0, size.height),
    );
    context.pushLayer(
      LeaderLayer(link: layer, offset: point + offset),
      super.paint,
      Offset.zero,
    );
  }

  void _updateSelectionExtentsVisibility(Offset effectiveOffset) {
    if (!kIsAndroid && !kIsIOS) {
      return;
    }
    final Rect visibleRegion = Offset.zero & size;
    // Check if the selection is visible with an approximation because a
    // difference between rounded and unrounded values causes the caret to be
    // reported as having a slightly (< 0.5) negative y offset. This rounding
    // happens in paragraph.cc's layout and TextPainter's
    // _applyFloatingPointHack. Ideally, the rounding mismatch will be fixed and
    // this can be changed to be a strict check instead of an approximation.
    const double visibleRegionSlop = 0.5;
    final Offset? startOffset =
        calculateTextPositionViewportOffset(_selection.start);
    if (startOffset == null) {
      _selectionStartInViewport.value = false;
    } else {
      _selectionStartInViewport.value =
          visibleRegion.inflate(visibleRegionSlop).contains(startOffset);
    }
    final Offset? endOffset =
        calculateTextPositionViewportOffset(_selection.end);
    if (endOffset == null) {
      _selectionEndInViewport.value = false;
    } else {
      _selectionEndInViewport.value = visibleRegion
          .inflate(visibleRegionSlop)
          .contains(endOffset.dy < 0
              ? endOffset
              : endOffset + Offset(0, lineHeightOfLine(_selection.end.index)));
    }
  }

  void _calculatePreferredLineHeight() {
    final TextPainter painter = TextPainter(
      textDirection: TextDirection.ltr,
    );
    painter.text = TextSpan(
      text: '0',
      style: _textStyle,
    );
    _preferredLineHeight = painter.preferredLineHeight;
    _foregroundRender.find<_CodeFieldFloatingCursorPainter>().height =
        painter.preferredLineHeight;
  }

  void _onCursorVisibleChanged() {
    _foregroundRender.find<_CodeFieldCursorPainter>().visible =
        _showCursorNotifier.value;
  }

  void _onFloatingCursorChanged() {
    _foregroundRender.find<_CodeFieldFloatingCursorPainter>().position =
        _floatingCursorNotifier.value;
  }

  bool isValidPointer(Offset localPosition) {
    if (localPosition.dx <= 0 ||
        localPosition.dx >= size.width - _verticalScrollbarWidth) {
      return false;
    }
    if (localPosition.dy <= 0) {
      return false;
    }
    if (localPosition.dy >=
        size.height -
            ((_horizontalViewportSize ?? -1) <= 0
                ? 0
                : _horizontalScrollbarHeight)) {
      return false;
    }
    return true;
  }

  bool isValidPointer2(Offset globalPosition) {
    final Offset localPosition = globalToLocal(globalPosition);
    return isValidPointer(localPosition);
  }

  CodeLineRange? _selectWord(Offset localPosition) {
    final Offset offset = localPosition + paintOffset;
    final CodeLineRenderParagraph? target = _findDisplayRenderParagraph(offset);
    if (target == null) {
      return null;
    }
    final CodeLineRange range = target.getWord(offset - target.offset);
    if (range.isCollapsed) {
      return null;
    }
    return range;
  }

  CodeLineRenderParagraph? _findDisplayRenderParagraph(Offset offset,
      [bool canOverflow = false]) {
    final list = _displayParagraphs;
    if (list.isEmpty) {
      return null;
    }
    // Paragraphs are sorted top-to-bottom and non-overlapping vertically;
    // binary search by `top`/`bottom` instead of an O(n) linear scan.
    int lo = 0;
    int hi = list.length - 1;
    while (lo <= hi) {
      final int mid = (lo + hi) >> 1;
      final p = list[mid];
      if (p.inVerticalRange(offset)) {
        return p;
      } else if (offset.dy < p.top) {
        hi = mid - 1;
      } else {
        lo = mid + 1;
      }
    }
    if (canOverflow) {
      final CodeLineRenderParagraph top = list.first;
      if (offset.dy <= top.bottom) {
        return top;
      }
      final CodeLineRenderParagraph bottom = list.last;
      if (offset.dy >= bottom.top) {
        return bottom;
      }
    }
    return null;
  }

  void _alignTopEdge({double? offset}) {
    final double position = offset ?? _verticalViewport.pixels;
    if (position < paddingTop) {
      _verticalViewport.jumpTo(max(position, 0));
    } else {
      final double scroll =
          position ~/ _preferredLineHeight * _preferredLineHeight + paddingTop;
      if (scroll < _verticalViewport.pixels) {
        _verticalViewport.jumpTo(scroll);
      }
    }
  }

  void _alignBottomEdge({double? offset}) {
    final double? viewportMax = _verticalViewportSize;
    if (viewportMax == null) {
      return;
    }
    final double position = offset ?? _verticalViewport.pixels;
    if (position > viewportMax - paddingBottom) {
      _verticalViewport.jumpTo(min(position, viewportMax));
    } else {
      final double delta =
          (size.height / _preferredLineHeight).ceil() * _preferredLineHeight -
              size.height;
      final double scroll =
          position ~/ _preferredLineHeight * _preferredLineHeight +
              delta +
              paddingTop;
      if (scroll > _verticalViewport.pixels) {
        _verticalViewport.jumpTo(min(scroll, viewportMax));
      }
    }
  }

  List<CodeLineRenderParagraph> _buildDisplayRenderParagraphs(
      int startIndex, double maxWidth) {
    double offset = startIndex * _preferredLineHeight;
    final List<CodeLineRenderParagraph> paragraphs = [];
    for (int i = startIndex; i < _codes.length; i++) {
      final IParagraph paragraph = _buildParagraph(i, maxWidth);
      paragraphs.add(CodeLineRenderParagraph(
        index: i,
        paragraph: paragraph,
        offset: Offset(paddingLeft, offset + paddingTop),
        chunkParent: _codes[i].chunkParent,
        chunkLongText: paragraph.trucated,
      ));
      offset += paragraph.height;
      if (offset + paddingTop >= _verticalViewport.pixels + size.height) {
        break;
      }
    }
    return paragraphs;
  }

  IParagraph _buildParagraph(int index, [double? maxWidth]) {
    return _highlighter.build(
      index: index,
      style: _textStyle,
      maxWidth: maxWidth ??
          (_horizontalViewport == null
              ? size.width - padding.horizontal
              : double.infinity),
      maxLengthSingleLineRendering: _maxLengthSingleLineRendering,
    );
  }
}

/// A place for the top of the view: the row of line [index] that has the
/// character at [offset] first, scrolled out by [below] of its height.
class _ViewTop {
  final int index;
  final int offset;
  final double below;

  const _ViewTop({
    required this.index,
    required this.offset,
    required this.below,
  });
}

/// The place [inLine] below the top of line [index].
class _LinePlace {
  final int index;
  final double inLine;

  const _LinePlace(this.index, this.inLine);

  bool isAfter(_LinePlace other) =>
      index > other.index || (index == other.index && inLine > other.inLine);
}

class _CodeChunkIndicator {
  final Rect region;
  final int index;
  final bool canExpand;

  const _CodeChunkIndicator(this.region, this.index, this.canExpand);
}

abstract class _CodeFieldExtraPainter extends ChangeNotifier {
  void paint(Canvas canvas, Size size, _CodeFieldRender render);
}

class _CodeFieldExtraRender extends RenderBox {
  final List<_CodeFieldExtraPainter> painters;

  _CodeFieldExtraRender({required this.painters});

  @override
  _CodeFieldRender? get parent => super.parent as _CodeFieldRender?;

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get sizedByParent => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final _CodeFieldRender? parent = this.parent;
    assert(parent != null);
    // _Trace.begin('CodeField ExtraRender');
    final Canvas canvas = context.canvas;
    canvas.save();
    canvas
        .clipRect(Rect.fromLTWH(offset.dx, offset.dy, size.width, size.height));
    for (final _CodeFieldExtraPainter painter in painters) {
      painter.paint(context.canvas, size, parent!);
    }
    canvas.restore();
    // _Trace.end('CodeField ExtraRender');
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (final _CodeFieldExtraPainter painter in painters) {
      painter.addListener(markNeedsPaint);
    }
  }

  @override
  void detach() {
    for (final _CodeFieldExtraPainter painter in painters) {
      painter.removeListener(markNeedsPaint);
    }
    super.detach();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  T find<T extends _CodeFieldExtraPainter>() {
    T? result;
    for (final _CodeFieldExtraPainter painter in painters) {
      if (painter is T) {
        result = painter;
        break;
      }
    }
    assert(result != null, 'Failed to find $T');
    return result!;
  }
}

class _CodeCursorLinePainter extends _CodeFieldExtraPainter {
  final Paint _paint;
  Color? _color;
  CodeLineSelection _selection;

  _CodeCursorLinePainter(this._color, this._selection) : _paint = Paint() {
    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
  }

  set color(Color? value) {
    if (_color == value) {
      return;
    }
    _color = value;
    notifyListeners();
  }

  set selection(CodeLineSelection value) {
    if (_selection == value) {
      return;
    }
    _selection = value;
    notifyListeners();
  }

  @override
  void paint(Canvas canvas, Size size, _CodeFieldRender render) {
    if (_color == null || _color == Colors.transparent || _color!.a == 0.0) {
      return;
    }
    if (!_selection.isCollapsed) {
      return;
    }
    final CodeLineRenderParagraph? paragraph =
        render.findDisplayParagraphByLineIndex(_selection.extentIndex);
    if (paragraph == null) {
      return;
    }
    Offset? offset = paragraph.getOffset(_selection.extent);
    if (offset == null) {
      return;
    }
    offset += paragraph.offset - render.paintOffset;
    if (offset.dy + paragraph.preferredLineHeight < 0 ||
        offset.dy >= size.height) {
      return;
    }
    _paint.color = _color!;
    canvas.drawLine(
        Offset(0, offset.dy), Offset(size.width, offset.dy), _paint);
    canvas.drawLine(Offset(0, offset.dy + paragraph.preferredLineHeight),
        Offset(size.width, offset.dy + paragraph.preferredLineHeight), _paint);
  }
}

abstract class _CodeFieldSelectionsPainter extends _CodeFieldExtraPainter {
  static const Offset _newLinePadding = Offset(5.0, 0.0);

  final Paint _paint;
  Color _color;
  List<CodeLineSelection> _selections;

  _CodeFieldSelectionsPainter(this._color, this._selections) : _paint = Paint();

  set color(Color value) {
    if (_color == value) {
      return;
    }
    _color = value;
    notifyListeners();
  }

  set selections(List<CodeLineSelection> value) {
    if (listEquals(_selections, value)) {
      return;
    }
    _selections = value;
    notifyListeners();
  }

  @override
  void paint(Canvas canvas, Size size, _CodeFieldRender render) {
    if (_color == Colors.transparent || _color.a == 0.0) {
      return;
    }
    final List<CodeLineRenderParagraph> paragraphs = render.displayParagraphs;
    if (paragraphs.isEmpty) {
      return;
    }
    for (final CodeLineSelection selection in _selections) {
      if (selection.isCollapsed) {
        continue;
      }
      int startIndex;
      int endIndex;
      for (final CodeLineRenderParagraph paragraph in paragraphs) {
        final CodeLinePosition start = selection.start;
        final CodeLinePosition end = selection.end;
        if (paragraph.index < start.index || paragraph.index > end.index) {
          continue;
        }
        if (paragraph.index == start.index) {
          startIndex = start.offset;
        } else {
          startIndex = 0;
        }
        if (paragraph.index == end.index) {
          endIndex = end.offset;
        } else {
          endIndex = paragraph.length;
        }
        final List<Rect> rects;
        if (startIndex == endIndex) {
          final Offset? offset =
              paragraph.getOffset(TextPosition(offset: startIndex));
          if (offset == null) {
            rects = const [];
          } else {
            rects = [
              Rect.fromLTWH(
                  offset.dx, offset.dy, 0, paragraph.preferredLineHeight)
            ];
          }
        } else {
          rects = paragraph
              .getRangeRects(TextRange(start: startIndex, end: endIndex));
        }
        if (rects.isEmpty) {
          continue;
        }
        for (final Rect rect in rects) {
          if (rect == rects.last && paragraph.index < end.index) {
            _drawRect(
                canvas,
                Rect.fromPoints(
                    rect.topLeft, rect.bottomRight + _newLinePadding),
                paragraph.offset - render.paintOffset);
          } else if (!rect.isEmpty) {
            _drawRect(canvas, rect, paragraph.offset - render.paintOffset);
          }
        }
      }
    }
  }

  void _drawRect(Canvas canvas, Rect rect, Offset offset) {
    _paint.color = _color;
    canvas.drawRect(
        Rect.fromPoints(rect.topLeft + offset, rect.bottomRight + offset),
        _paint);
  }
}

class _CodeFieldSelectionPainter extends _CodeFieldSelectionsPainter {
  _CodeFieldSelectionPainter(Color color, CodeLineSelection selection)
      : super(color, [selection]);

  set selection(CodeLineSelection value) {
    selections = [value];
  }
}

class _CodeFieldHighlightPainter extends _CodeFieldSelectionsPainter {
  static const Radius _radius = Radius.circular(3.0);

  _CodeFieldHighlightPainter(super.color, super.selections);

  @override
  void _drawRect(Canvas canvas, Rect rect, Offset offset) {
    _paint.color = _color;
    canvas.drawRRect(_boxOf(rect, offset), _paint);
  }

  static RRect _boxOf(Rect rect, Offset offset) => RRect.fromRectAndRadius(
      Rect.fromPoints(rect.topLeft + offset, rect.bottomRight + offset),
      _radius);
}

/// The find session's selected match, drawn over the all-matches boxes in
/// its own colour, and with a line around it where the style names one, so
/// the hop target is told apart from the rest.
class _CodeFieldCurrentHighlightPainter extends _CodeFieldHighlightPainter {
  BorderSide? _border;

  _CodeFieldCurrentHighlightPainter(
      super.color, super.selections, this._border);

  set border(BorderSide? value) {
    if (_border == value) {
      return;
    }
    _border = value;
    notifyListeners();
  }

  @override
  void _drawRect(Canvas canvas, Rect rect, Offset offset) {
    super._drawRect(canvas, rect, offset);
    final BorderSide? border = _border;
    if (border == null || border.style == BorderStyle.none) {
      return;
    }
    canvas.drawRRect(
        _CodeFieldHighlightPainter._boxOf(rect, offset)
            .inflate(border.strokeOffset / 2),
        border.toPaint());
  }
}

class _CodeFieldCursorPainter extends _CodeFieldExtraPainter {
  final Paint _paint;
  CodeLinePosition _position;
  Color _color;
  double _width;
  bool _visible;
  bool _willDraw;

  _CodeFieldCursorPainter({
    required CodeLinePosition position,
    required Color color,
    required double width,
    required bool visible,
  })  : _position = position,
        _color = color,
        _width = width,
        _visible = visible,
        _willDraw = true,
        _paint = Paint();

  set position(CodeLinePosition value) {
    if (_position == value) {
      return;
    }
    _position = value;
    notifyListeners();
  }

  set color(Color value) {
    if (_color == value) {
      return;
    }
    _color = value;
    notifyListeners();
  }

  double get width => _width;

  set width(double value) {
    if (_width == value) {
      return;
    }
    _width = value;
    notifyListeners();
  }

  set visible(bool value) {
    if (_visible == value) {
      return;
    }
    _visible = value;
    notifyListeners();
  }

  set willDraw(bool value) {
    if (_willDraw == value) {
      return;
    }
    _willDraw = value;
    notifyListeners();
  }

  @override
  void paint(Canvas canvas, Size size, _CodeFieldRender render) {
    if (!_visible ||
        !_willDraw ||
        _color == Colors.transparent ||
        _color.a == 0.0) {
      return;
    }
    final CodeLineRenderParagraph? paragraph =
        render.findDisplayParagraphByLineIndex(_position.index);
    if (paragraph == null) {
      return;
    }
    Offset? offset = paragraph.getOffset(_position);
    if (offset == null) {
      return;
    }
    offset += paragraph.offset - render.paintOffset;
    // Use the paragraph's own line height so the caret fills lines whose
    // span builder scaled them (e.g. markdown headers) instead of
    // floating at the top with the base height.
    final double height = paragraph.preferredLineHeight;
    if (offset.dx + _width < 0 ||
        offset.dx >= size.width ||
        offset.dy + height < 0 ||
        offset.dy >= size.height) {
      return;
    }
    _drawCaret(canvas, offset, size, height);
  }

  void _drawCaret(Canvas canvas, Offset offset, Size size, double height) {
    _paint.color = _color;
    canvas.drawRRect(
        RRect.fromRectXY(
            Rect.fromLTWH(offset.dx - _width / 2, offset.dy, _width, height),
            _width / 2,
            _width / 2),
        _paint);
  }
}

class _CodeFieldFloatingCursorPainter extends _CodeFieldExtraPainter {
  final Paint _paint;
  _FloatingCursorState _position;
  Color _color;
  double _width;
  double _height;

  _CodeFieldFloatingCursorPainter({
    required _FloatingCursorState position,
    required Color color,
    required double width,
    required double height,
  })  : _position = position,
        _color = color,
        _width = width,
        _height = height,
        _paint = Paint();

  set position(_FloatingCursorState value) {
    if (_position == value) {
      return;
    }
    _position = value;
    notifyListeners();
  }

  set color(Color value) {
    if (_color == value) {
      return;
    }
    _color = value;
    notifyListeners();
  }

  double get width => _width;

  set width(double value) {
    if (_width == value) {
      return;
    }
    _width = value;
    notifyListeners();
  }

  double get height => _height;

  set height(double value) {
    if (_height == value) {
      return;
    }
    _height = value;
    notifyListeners();
  }

  @override
  void paint(Canvas canvas, Size size, _CodeFieldRender render) {
    if (!_position.isActive() ||
        _color == Colors.transparent ||
        _color.a == 0.0) {
      return;
    }
    // Match each caret to the line it hovers over, so the floating and
    // preview cursors fill scaled lines (e.g. markdown headers).
    _drawFloatingCaret(canvas, _position.floatingCursorOffset!, size,
        render.lineHeightAtOffset(_position.floatingCursorOffset!));
    if (_position.previewCursorOffset != null) {
      _drawPreviewCursor(canvas, _position.previewCursorOffset!, size,
          render.lineHeightAtOffset(_position.previewCursorOffset!));
    }
  }

  void _drawFloatingCaret(
      Canvas canvas, Offset offset, Size size, double height) {
    final caretRect = RRect.fromRectXY(
      Rect.fromLTWH(offset.dx - _width / 2, offset.dy, _width, height),
      _width / 2,
      _width / 2,
    );
    final path = Path()..addRRect(caretRect);

    canvas.drawShadow(
      path,
      Colors.black,
      4.0,
      true,
    );

    _paint.color = _color;
    canvas.drawRRect(caretRect, _paint);
  }

  void _drawPreviewCursor(
      Canvas canvas, Offset offset, Size size, double height) {
    _paint.color = _color.withAlpha(150);
    canvas.drawRRect(
        RRect.fromRectXY(
            Rect.fromLTWH(offset.dx - _width / 2, offset.dy, _width, height),
            _width / 2,
            _width / 2),
        _paint);
  }
}
