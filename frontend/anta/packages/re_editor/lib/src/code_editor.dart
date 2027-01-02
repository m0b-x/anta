part of re_editor;

/// An immutable style describing how to format and paint editor content.
class CodeEditorStyle {
  /// Creates a code editor style.
  const CodeEditorStyle({
    this.fontSize,
    this.fontFamily,
    this.fontFamilyFallback,
    this.fontHeight,
    this.textColor,
    this.hintTextColor,
    this.backgroundColor,
    this.selectionColor,
    this.highlightColor,
    this.currentHighlightColor,
    this.currentHighlightBorder,
    this.cursorColor,
    this.cursorWidth,
    this.cursorLineColor,
    this.chunkIndicatorColor,
    this.codeTheme,
  })  : assert(fontSize == null || fontSize > 0),
        assert(fontHeight == null || fontHeight >= 1.0),
        assert(cursorWidth == null || cursorWidth > 0);

  /// The size of fonts (in logical pixels) to use when painting the text.
  ///
  /// The value specified matches the dimension of the
  /// [em square](https://fonts.google.com/knowledge/glossary/em) of the
  /// underlying font, and more often then not isn't exactly the height or the
  /// width of glyphs in the font.
  ///
  /// Default value is 13.0 pixels.
  final double? fontSize;

  /// The name of the font to use when painting the text (e.g., Roboto).
  ///
  /// If the font is defined in a package, this will be prefixed with
  /// 'packages/package_name/' (e.g. 'packages/cool_fonts/Roboto'). The
  /// prefixing is done by the constructor when the `package` argument is
  /// provided.
  ///
  /// The value provided in [fontFamily] will act as the preferred/first font
  /// family that glyphs are looked for in, followed in order by the font families
  /// in [fontFamilyFallback]. When [fontFamily] is null or not provided, the
  /// first value in [fontFamilyFallback] acts as the preferred/first font
  /// family. When neither is provided, then the default platform font will
  /// be used.
  final String? fontFamily;

  /// The ordered list of font families to fall back on when a glyph cannot be
  /// found in a higher priority font family.
  ///
  /// The value provided in [fontFamily] will act as the preferred/first font
  /// family that glyphs are looked for in, followed in order by the font families
  /// in [fontFamilyFallback]. If all font families are exhausted and no match
  /// was found, the default platform font family will be used instead.
  ///
  /// When [fontFamily] is null or not provided, the first value in [fontFamilyFallback]
  /// acts as the preferred/first font family. When neither is provided, then
  /// the default platform font will be used. Providing an empty list or null
  /// for this property is the same as omitting it.
  ///
  /// For example, if a glyph is not found in [fontFamily], then each font family
  /// in [fontFamilyFallback] will be searched in order until it is found. If it
  /// is not found, then a box will be drawn in its place.
  ///
  /// If the font is defined in a package, each font family in the list will be
  /// prefixed with 'packages/package_name/' (e.g. 'packages/cool_fonts/Roboto').
  /// The package name should be provided by the `package` argument in the
  /// constructor.
  final List<String>? fontFamilyFallback;

  /// The height of this text span, as a multiple of the font size.
  ///
  /// When [fontHeight] is null or omitted, the line height will be determined
  /// by the font's metrics directly, which may differ from the fontSize.
  /// When [fontHeight] is non-null, the line height of the span of text will be a
  /// multiple of [fontSize] and be exactly `fontSize * height` logical pixels
  /// tall.
  ///
  /// For most fonts, setting [fontHeight] to 1.0 is not the same as omitting or
  /// setting height to null because the [fontSize] sets the height of the EM-square,
  /// which is different than the font provided metrics for line height. The
  /// following diagram illustrates the difference between the font-metrics
  /// defined line height and the line height produced with `height: 1.0`
  /// (which forms the upper and lower edges of the EM-square):
  ///
  /// See [StrutStyle] and [TextHeightBehavior] for further control of line
  /// height at the paragraph level.
  final double? fontHeight;

  /// The color to use when painting the text.
  ///
  /// The [textColor] property is shorthand for `Paint()..color = color`.
  final Color? textColor;

  /// The color to use when painting the hint text.
  ///
  /// The [hintTextColor] property is shorthand for `Paint()..color = color`.
  final Color? hintTextColor;

  /// The color to use as the background for the editor.
  ///
  /// Note, this is not the text background color.
  final Color? backgroundColor;

  /// The color to use as the background for the selected text.
  ///
  /// The paint layer is under [highlightColor].
  final Color? selectionColor;

  /// The color to use as the background for the highlighted text, such as
  /// the search matched text.
  ///
  /// The paint layer is above [selectionColor].
  final Color? highlightColor;

  /// The background of the one match a find session has selected, painted
  /// over [highlightColor] so the hop target reads apart from every other
  /// match. Null paints it like the rest.
  final Color? currentHighlightColor;

  /// A line around the match a find session has selected, over its
  /// [currentHighlightColor]: for a pair of grounds only their hue tells
  /// apart. Null draws none.
  final BorderSide? currentHighlightBorder;

  /// The color of the cursor.
  ///
  /// The cursor indicates the current location of text insertion point in
  /// the field.
  ///
  /// If this is null it will default to the ambient
  /// [DefaultSelectionStyle.cursorColor]. If that is null, and the
  /// [ThemeData.platform] is [TargetPlatform.iOS] or [TargetPlatform.macOS]
  /// it will use [CupertinoThemeData.primaryColor]. Otherwise it will use
  /// the value of [ColorScheme.primary] of [ThemeData.colorScheme].
  final Color? cursorColor;

  /// How thick the cursor will be.
  ///
  /// Defaults to 2.0.
  ///
  /// The cursor will draw under the text. The cursor width will extend
  /// to the right of the boundary between characters for left-to-right text
  /// and to the left for right-to-left text. This corresponds to extending
  /// downstream relative to the selected position. Negative values may be used
  /// to reverse this behavior.
  final double? cursorWidth;

  /// The color to use as the border for the focused line.
  final Color? cursorLineColor;

  /// The color of the chunked indicator at the end of the line.
  final Color? chunkIndicatorColor;

  /// The code syntax highlighting rules and styles.
  final CodeHighlightTheme? codeTheme;
}

/// Creates a code editor.
///
/// You can freely define the styles of the editor, such as text style,
/// line number view, search view, scroll bar, etc.
///
/// Similar to [TextField], editor uses [CodeLineEditingController] as the content controller.
/// You can create a controller using the following code.
///
/// ```dart
/// final controller = CodeLineEditingController.fromText('Hello World');
/// ```
/// or
/// ```dart
/// final controller = CodeLineEditingController.fromFile('/Users/megatronking/hello.py');
/// ```
///
/// If [wordWrap] mode is turned off, the editor will support both horizontal and vertical scrolling,
/// and you can use [CodeScrollController] to control the scrolling.
///
/// You can use [CodeFindBuilder] to create search widget and use [CodeFindController] to control the widget and
/// search actions.
///
/// The editor has many built-in shortcut key actions. If you need to customize shortcut keys, you can use
/// [shortcutsActivatorsBuilder] or [shortcutOverrideActions]. By default, the editor will use [DefaultCodeShortcutsActivatorsBuilder].
///
/// Regarding code folding, you can write a custom code folding analyzer with [chunkAnalyzer].
/// By default, the editor will use [DefaultCodeChunkAnalyzer]. This works for some commonly used languages,
/// but may not work for some languages (such as python).
/// Lets the host app claim taps on interactive text regions (e.g. a
/// rendered markdown checkbox or a concealed link) before the editor
/// acts on them.
///
/// [shouldIntercept] runs at tap-down with the tapped text position;
/// returning true swallows the whole tap: the editor neither moves the
/// caret nor requests focus (so the software keyboard never rises on an
/// unfocused editor). [onTap] then runs at tap-up with the same
/// position — only if the gesture stayed a tap. Because the decision is
/// made per pointer event rather than from selection changes, repeated
/// taps on the same spot each fire.
/// [zonesOf] makes those regions reachable without a pointer: it
/// enumerates, for one line, the ranges a tap would be claimed on and
/// how to name them. The editor turns each into its own semantics node
/// (label + tap action) under the text field, and a tap on such a node
/// runs [shouldIntercept] followed by [onTap] — the same pair a pointer
/// tap produces. Leave it null to contribute no child nodes at all.
/// [wouldIntercept] is [shouldIntercept] asked by a mouse that only moves
/// over the text: it says whether a press there would be claimed and must
/// leave no trace, since it comes with every movement. The pointer is a
/// hand where it answers true. Left null, the whole text shows the I-beam.
class CodeEditorTapInterceptor {
  final bool Function(CodeLinePosition position) shouldIntercept;
  final void Function(CodeLinePosition position) onTap;
  final List<CodeEditorSemanticsZone> Function(int lineIndex)? zonesOf;
  final bool Function(CodeLinePosition position)? wouldIntercept;

  /// Whether a press is offered for interception only where it is on drawn
  /// text. Off, a press in a margin, above the first line or past a row's
  /// end is offered with the nearest position, which suits a finger; a
  /// margin a hand wide must not toggle the box beside it.
  final bool overTextOnly;

  const CodeEditorTapInterceptor({
    required this.shouldIntercept,
    required this.onTap,
    this.zonesOf,
    this.wouldIntercept,
    this.overTextOnly = false,
  });
}

/// One screen-reader-reachable range of a line, as reported by
/// [CodeEditorTapInterceptor.zonesOf].
///
/// [start] is the first source offset of the range and [end] is one past
/// its last; [label] is what the screen reader announces for it. The
/// editor performs the zone at [start].
class CodeEditorSemanticsZone {
  const CodeEditorSemanticsZone({
    required this.start,
    required this.end,
    required this.label,
    this.checked,
    this.isLink = false,
    this.value,
  });

  /// First source offset of the zone.
  final int start;

  /// One past the zone's last source offset.
  final int end;

  /// What a screen reader announces for the zone.
  final String label;

  /// The zone's checked state, for a zone that toggles one (a task box),
  /// so the reader says "checked" or "not checked" instead of leaving the
  /// state to the label; null for a zone with no such state.
  final bool? checked;

  /// Whether performing the zone follows a link, so the reader names the
  /// zone's role the way it does for a link anywhere else.
  final bool isLink;

  /// What the zone currently holds, announced after its [label]; null for
  /// a zone whose label already says everything.
  final String? value;
}

/// Lets the host app turn a horizontal touch swipe on one line into a
/// line-level action (e.g. indenting a list item) without the editor
/// moving the caret, changing the selection or requesting focus.
///
/// [shouldHandle] runs at pointer-down with the text position under the
/// pointer; only when it returns true does the swipe compete in the
/// gesture arena at all, so on every other line the tap, long-press and
/// scroll recognizers resolve exactly as they would without a handler.
/// A pointer-down that is not on a line's own paragraph (the top padding,
/// the blank area under the last line) or that lies in a shown selection
/// handle's touch target is refused before [shouldHandle] is asked: the
/// first maps to the nearest line only by overflow, the second belongs to
/// the handle's drag. [onSwipe] then runs once per drag, when the
/// horizontal travel reaches [CodeEditor.lineSwipeDistance], with the line
/// the pointer went down on and the direction of that travel. Touch and
/// stylus only, on the Android/iOS gesture path: a desktop horizontal drag
/// stays a selection drag. A read-only editor never consults the handler.
/// With word wrap off, a line wider than the editor scrolls sideways and
/// that scrollable wins the horizontal drag, so the swipe does not fire
/// there.
class CodeEditorLineSwipeHandler {
  final bool Function(CodeLinePosition down) shouldHandle;
  final void Function(int lineIndex, {required bool toRight}) onSwipe;

  const CodeEditorLineSwipeHandler({
    required this.shouldHandle,
    required this.onSwipe,
  });
}

class CodeEditor extends StatefulWidget {
  const CodeEditor({
    super.key,
    this.controller,
    this.scrollController,
    this.findController,
    this.toolbarController,
    this.onChanged,
    this.style,
    this.hint,
    this.padding,
    this.margin,
    this.indicatorBuilder,
    this.scrollbarBuilder,
    this.verticalScrollbarWidth,
    this.horizontalScrollbarHeight,
    this.findBuilder,
    this.shortcutsActivatorsBuilder,
    this.shortcutOverrideActions,
    this.sperator,
    this.border,
    this.borderRadius,
    this.clipBehavior = Clip.none,
    this.readOnly,
    this.showCursorWhenReadOnly,
    this.wordWrap,
    this.autocompleteSymbols,
    this.autofocus,
    this.focusNode,
    this.maxLengthSingleLineRendering,
    this.chunkAnalyzer,
    this.commentFormatter,
    this.tapInterceptor,
    this.lineSwipeHandler,
    this.macText = false,
    this.keepsPlaceThroughZoom = false,
    this.keepsFindSelection = false,
    this.semanticsLabel,
  }) : assert(indicatorBuilder != null ||
            (indicatorBuilder == null && sperator == null));

  /// The horizontal travel from pointer-down, in logical pixels, at which a
  /// line swipe fires [CodeEditorLineSwipeHandler.onSwipe]: the width of one
  /// touch target. Which gesture owns a drag is the touch slop's call — a
  /// drag that passes the vertical slop first stays a scroll; this distance
  /// only decides whether a drag the swipe owns fires, so a short
  /// horizontal wobble in a tap or a scroll never does.
  static const double lineSwipeDistance = 48.0;

  /// Similar to [TextField], editor uses [CodeLineEditingController] as the content controller.
  final CodeLineEditingController? controller;

  /// Controls horizontal and vertical scrolling.
  final CodeScrollController? scrollController;

  /// Controls the search widget and actions.
  final CodeFindController? findController;

  /// Controls the selection toolbar.
  final SelectionToolbarController? toolbarController;

  /// Called when the user initiates a change to the editor's
  /// value was changed, such as insertion or deletion.
  ///
  /// Same as [CodeLineEditingController.addListener].
  final ValueChanged<CodeLineEditingValue>? onChanged;

  /// The style to use for the editor.
  final CodeEditorStyle? style;

  /// Text that suggests what sort of input the field accepts.
  final String? hint;

  /// The padding of the editor field, excludes the addtional wdigets like line number widget.
  final EdgeInsetsGeometry? padding;

  /// The margin value of the whole editor, includes the addtional wdigets like line number widget.
  final EdgeInsetsGeometry? margin;

  /// Use this to build your own indicator widget like line number widget.
  /// See [DefaultCodeLineNumber] and [DefaultCodeChunkIndicator].
  final CodeIndicatorBuilder? indicatorBuilder;

  /// Use this to build your own scroll bar widget.
  final CodeScrollbarBuilder? scrollbarBuilder;

  /// The width of the vertical scrollbar.
  final double? verticalScrollbarWidth;

  /// The height of the horizontal scrollbar.
  final double? horizontalScrollbarHeight;

  /// Use this to build your own search widget.
  /// The search widget will appear on the top of editor field.
  final CodeFindBuilder? findBuilder;

  /// Customize your shortcut keys.
  final CodeShortcutsActivatorsBuilder? shortcutsActivatorsBuilder;

  /// Override built-in shortcut key actions.
  final Map<Type, Action<Intent>>? shortcutOverrideActions;

  /// A sperator widget between indicator and editor field.
  final Widget? sperator;

  /// The border of the editor.
  final Border? border;

  /// The radius of the editor's border corners.
  ///
  /// This defines how rounded the corners of the editor's border will appear.
  ///
  /// If null, the corners will not be rounded.
  final BorderRadius? borderRadius;

  /// How the content should be clipped if it overflows the editor's bounds.
  final Clip clipBehavior;

  /// Whether the text can be changed.
  ///
  /// When this is set to true, the text cannot be modified
  /// by any shortcut or keyboard operation. The text is still selectable.
  ///
  /// Defaults to false.
  final bool? readOnly;

  /// What a screen reader calls the text field. A node round the editor cannot
  /// name it: the field is a node of its own. Null leaves it without a name.
  final String? semanticsLabel;

  /// Whether to show cursor when in readonly mode.
  ///
  /// The cursor refers to the blinking caret when the editor is focused.
  final bool? showCursorWhenReadOnly;

  /// Should wrap the word.
  final bool? wordWrap;

  /// When entering a closed symbol, should the other half be automatically completed.
  /// For example, when entering a double quote, the other half will be automatically added.
  /// Defaults to true.
  final bool? autocompleteSymbols;

  /// Whether this editor field should focus itself if nothing else is already
  /// focused.
  ///
  /// If true, the keyboard will open as soon as this text field obtains focus.
  /// Otherwise, the keyboard is only shown after the user taps the editor field.
  ///
  /// Defaults to false.
  final bool? autofocus;

  /// Controls whether this widget has keyboard focus.
  final FocusNode? focusNode;

  /// The maximum number of characters per line to render.
  ///
  /// Due to the performance limitations of the Skia text engine,
  /// setting a reasonable length can improve the performance of the editor.
  ///
  /// If null, there is no limit.
  final int? maxLengthSingleLineRendering;

  /// Decide which parts of code can be folded.
  ///
  /// Defaults to [DefaultCodeChunkAnalyzer].
  ///
  /// If you wish to turn off code folding, you can use [NonCodeChunkAnalyzer].
  final CodeChunkAnalyzer? chunkAnalyzer;

  /// Control how one or more lines of code are commented.
  final CodeCommentFormatter? commentFormatter;

  /// Claims taps on interactive text regions before the editor moves
  /// the caret or requests focus. See [CodeEditorTapInterceptor].
  final CodeEditorTapInterceptor? tapInterceptor;

  /// Turns a horizontal touch swipe on a line the host accepts into a
  /// line action. See [CodeEditorLineSwipeHandler].
  final CodeEditorLineSwipeHandler? lineSwipeHandler;

  /// Whether the text answers a mouse and a keyboard as a Mac's own text
  /// does. A third click takes the paragraph, a drag after two or three
  /// clicks goes on by the word or the paragraph, a run of clicks may take
  /// [kMacClickInterval] between two, and a secondary click outside the
  /// selection selects what is under it. The system's key bindings are
  /// answered (⌃A, ⌃K, ⌃Y, ⌃⇥ …), the page keys go by what is seen, and ⌘←,
  /// ⌘→ and ⌘⌫ stop at the edge of the drawn row. Off, which is the default,
  /// the clicks and the keys of every desktop stay as they are. A phone never
  /// asks.
  final bool macText;

  /// Whether the row at the top of the view stays there when the text's
  /// style takes another height, as a zoom or a step of the font makes it.
  /// Off, which is the default, the scroll offset stays and the rows move
  /// under it.
  final bool keepsPlaceThroughZoom;

  /// Whether the match find stands at stays selected when its session ends,
  /// as a Mac's own text leaves it. Off, which is the default, the caret goes
  /// to the start of it.
  final bool keepsFindSelection;

  @override
  State<StatefulWidget> createState() => _CodeEditorState();
}

class _CodeEditorState extends State<CodeEditor> {
  late final GlobalKey _editorKey;
  late FocusNode _focusNode;
  late _CodeLineEditingControllerDelegate _editingController;
  late final _CodeInputController _inputController;
  late final _CodeFloatingCursorController _floatingCursorController;
  late CodeScrollController _scrollController;
  late CodeFindController _findController;
  late CodeChunkController _chunkController;
  final _CodeMacKeys _macKeys = _CodeMacKeys();

  final LayerLink _startHandleLayerLink = LayerLink();
  final LayerLink _endHandleLayerLink = LayerLink();
  final LayerLink _toolbarLayerLink = LayerLink();
  final ValueNotifier<bool> _effectiveToolbarVisibility =
      ValueNotifier<bool>(true);

  late _SelectionOverlayController _selectionOverlayController;

  @override
  void initState() {
    super.initState();
    _editorKey = GlobalKey();
    _focusNode = widget.focusNode ?? FocusNode();
    _editingController = _CodeLineEditingControllerDelegate();
    _editingController.delegate =
        widget.controller ?? CodeLineEditingController();
    _editingController.bindEditor(_editorKey);

    _floatingCursorController = _CodeFloatingCursorController();

    _inputController = _CodeInputController(
      controller: _editingController,
      floatingCursorController: _floatingCursorController,
      focusNode: _focusNode,
      readOnly: widget.readOnly ?? false,
      autocompleteSymbols: widget.autocompleteSymbols ?? true,
      macText: widget.macText,
    );
    _inputController.bindEditor(_editorKey);

    _findController =
        widget.findController ?? CodeFindController(_editingController);
    _findController.addListener(_updateWidget);
    _scrollController = widget.scrollController ?? CodeScrollController();
    _scrollController.bindEditor(_editorKey);
    _chunkController = CodeChunkController(_editingController,
        widget.chunkAnalyzer ?? const DefaultCodeChunkAnalyzer());

    _selectionOverlayController = kIsAndroid || kIsIOS
        ? _MobileSelectionOverlayController(
            context: context,
            controller: _editingController,
            editorKey: _editorKey,
            startHandleLayerLink: _startHandleLayerLink,
            endHandleLayerLink: _endHandleLayerLink,
            toolbarVisibility: _effectiveToolbarVisibility,
            focusNode: _focusNode,
            onShowToolbar: (context, anchors, renderRect) {
              widget.toolbarController?.show(
                context: _editorKey.currentContext ?? context,
                controller: _editingController,
                anchors: anchors,
                renderRect: renderRect,
                layerLink: _toolbarLayerLink,
                visibility: _effectiveToolbarVisibility,
                onRefresh: () {
                  final _SelectionOverlayController overlay =
                      _selectionOverlayController;
                  if (overlay is _MobileSelectionOverlayController) {
                    overlay.refreshToolbar(context);
                  }
                },
                // Through the overlay, which forgets the toolbar was up;
                // the toolbar controller's own hide would leave the scroll
                // restore armed.
                onDismiss: () => _selectionOverlayController.hideToolbar(),
              );
            },
            onHideToolbar: () {
              widget.toolbarController?.hide(context);
            },
          )
        : _DesktopSelectionOverlayController(
            controller: _editingController,
            onShowToolbar: (context, anchors, renderRect) {
              widget.toolbarController?.show(
                context: context,
                controller: _editingController,
                anchors: anchors,
                renderRect: renderRect,
                layerLink: _toolbarLayerLink,
                visibility: _effectiveToolbarVisibility,
                // Both through the overlay, which knows what the menu was
                // opened for: "Select all" opens it for the new selection.
                onRefresh: () => _selectionOverlayController.showToolbar(
                    context, anchors.primaryAnchor),
                onDismiss: () => _selectionOverlayController.hideToolbar(),
              );
            },
            onHideToolbar: () {
              widget.toolbarController?.hide(context);
            },
          );
  }

  @override
  void dispose() {
    _findController.removeListener(_updateWidget);
    if (widget.focusNode == null) {
      _focusNode.dispose();
    }
    if (widget.controller == null) {
      _editingController.dispose();
    }
    _inputController.dispose();
    if (widget.findController == null) {
      _findController.dispose();
    }
    if (widget.scrollController == null) {
      _scrollController.dispose();
    }
    _chunkController.dispose();
    _selectionOverlayController.dispose();
    _floatingCursorController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant CodeEditor oldWidget) {
    if (oldWidget.focusNode != widget.focusNode) {
      if (oldWidget.focusNode == null) {
        _focusNode.dispose();
      }
      _focusNode = widget.focusNode ?? FocusNode();
      _inputController.focusNode = _focusNode;
    }
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller == null) {
        _editingController.dispose();
      }
      _editingController.delegate =
          widget.controller ?? CodeLineEditingController();
      _editingController.bindEditor(_editorKey);
    }
    if (oldWidget.findController != widget.findController ||
        oldWidget.controller != widget.controller) {
      if (oldWidget.findController == null) {
        _findController.dispose();
      }
      _findController =
          widget.findController ?? CodeFindController(_editingController);
      _findController.removeListener(_updateWidget);
      _findController.addListener(_updateWidget);
    }
    if (oldWidget.scrollController != widget.scrollController) {
      if (oldWidget.scrollController == null) {
        _scrollController.dispose();
      }
      _scrollController = widget.scrollController ?? CodeScrollController();
      _scrollController.bindEditor(_editorKey);
    }
    if (oldWidget.chunkAnalyzer != widget.chunkAnalyzer ||
        oldWidget.controller != widget.controller) {
      _chunkController.dispose();
      _chunkController = CodeChunkController(_editingController,
          widget.chunkAnalyzer ?? const DefaultCodeChunkAnalyzer());
    }
    if (oldWidget.readOnly != widget.readOnly) {
      _inputController.readOnly = widget.readOnly ?? false;
    }
    if (oldWidget.autocompleteSymbols != widget.autocompleteSymbols) {
      _inputController.autocompleteSymbols = widget.autocompleteSymbols ?? true;
    }
    _inputController.macText = widget.macText;
    super.didUpdateWidget(oldWidget);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextSelectionThemeData selectionTheme =
        TextSelectionTheme.of(context);
    final TextStyle baseStyle = TextStyle(
      fontSize: widget.style?.fontSize ?? _kDefaultTextSize,
      fontFamily: widget.style?.fontFamily,
      fontFamilyFallback: widget.style?.fontFamilyFallback,
      height: widget.style?.fontHeight ?? _kDefaultFontHeight,
    );
    final bool readOnly = widget.readOnly ?? false;
    final bool autofocus = widget.autofocus ?? true;
    final bool wordWrap = widget.wordWrap ?? true;
    final PreferredSizeWidget? find =
        widget.findBuilder?.call(context, _findController, readOnly);
    final Widget editable = _CodeEditable(
      editorKey: _editorKey,
      hint: widget.hint,
      indicatorBuilder: widget.indicatorBuilder,
      scrollbarBuilder: widget.scrollbarBuilder,
      verticalScrollbarWidth: widget.verticalScrollbarWidth,
      horizontalScrollbarHeight: widget.horizontalScrollbarHeight,
      textStyle: baseStyle.copyWith(
        color: widget.style?.textColor ?? theme.textTheme.bodyLarge?.color,
      ),
      hintTextColor: widget.style?.hintTextColor,
      backgroundColor: widget.style?.backgroundColor,
      selectionColor: widget.style?.selectionColor ??
          selectionTheme.selectionColor ??
          theme.colorScheme.primary.withValues(alpha: 0.4),
      highlightColor: widget.style?.highlightColor ??
          selectionTheme.selectionColor ??
          theme.colorScheme.primary.withValues(alpha: 0.4),
      currentHighlightColor: widget.style?.currentHighlightColor,
      currentHighlightBorder: widget.style?.currentHighlightBorder,
      cursorColor: widget.style?.cursorColor ??
          selectionTheme.cursorColor ??
          theme.colorScheme.primary,
      cursorLineColor: widget.style?.cursorLineColor,
      chunkIndicatorColor: widget.style?.chunkIndicatorColor,
      cursorWidth: widget.style?.cursorWidth ?? _kDefaultCaretWidth,
      showCursorWhenReadOnly: widget.showCursorWhenReadOnly ?? true,
      sperator: widget.sperator,
      border: widget.border,
      borderRadius: widget.borderRadius,
      clipBehavior: widget.clipBehavior,
      onChanged: widget.onChanged,
      focusNode: _focusNode,
      padding: (widget.padding ?? _kDefaultPadding).add(
          EdgeInsets.only(top: find == null ? 0 : find.preferredSize.height)),
      margin: widget.margin ?? EdgeInsets.zero,
      controller: _editingController,
      inputController: _inputController,
      codeTheme: widget.style?.codeTheme,
      readOnly: readOnly,
      autofocus: autofocus,
      wordWrap: wordWrap,
      maxLengthSingleLineRendering: widget.maxLengthSingleLineRendering,
      findController: _findController,
      scrollController: _scrollController,
      chunkController: _chunkController,
      floatingCursorController: _floatingCursorController,
      startHandleLayerLink: _startHandleLayerLink,
      endHandleLayerLink: _endHandleLayerLink,
      toolbarLayerLink: _toolbarLayerLink,
      selectionOverlayController: _selectionOverlayController,
      semanticsLabel: widget.semanticsLabel,
      onSemanticsTap: _handleSemanticsTap,
      onSemanticsDidGainAccessibilityFocus:
          defaultTargetPlatform == TargetPlatform.macOS
              ? _handleSemanticsDidGainAccessibilityFocus
              : null,
      onSemanticsSetSelection: _handleSemanticsSetSelection,
      semanticsZonesOf:
          widget.tapInterceptor?.zonesOf == null ? null : _semanticsZonesOf,
      onSemanticsPerformZone: _handleSemanticsPerformZone,
      tapInterceptor: widget.tapInterceptor,
      keepsPlaceThroughZoom: widget.keepsPlaceThroughZoom,
      keepsFindSelection: widget.keepsFindSelection,
    );
    final Widget detector = _CodeSelectionGestureDetector(
        controller: _editingController,
        inputController: _inputController,
        chunkController: _chunkController,
        selectionOverlayController: _selectionOverlayController,
        behavior: HitTestBehavior.translucent,
        editorKey: _editorKey,
        tapInterceptor: widget.tapInterceptor,
        macText: widget.macText,
        isFieldNamed: widget.semanticsLabel != null,
        // A swipe is an edit, so a read-only editor never offers one —
        // the same rule the touch Tab path applies before the host's
        // override.
        lineSwipeHandler: readOnly ? null : widget.lineSwipeHandler,
        child: editable);
    final Widget child;
    if (kIsAndroid || kIsIOS) {
      child = Focus(
          autofocus: autofocus,
          focusNode: _focusNode,
          onKeyEvent: (node, event) {
            // Act on the key this event carries — a press or an auto-repeat,
            // never a release. Using `event.isKeyPressed(...)` (or the
            // legacy raw key API) consults the global pressed-keys tracker,
            // which can get stuck on a long-press when the matching key-up
            // event is missed. That caused subsequent keystrokes (e.g.
            // typing a letter after holding backspace) to also trigger
            // `deleteBackward()`, making the typed character appear and
            // then immediately disappear. Repeats are safe to honour: they
            // name their own key, and the desktop `Shortcuts` path repeats
            // Backspace, Enter and Tab too.
            if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
              return KeyEventResult.ignored;
            }
            // A hardware keyboard's paste and history chords: this branch
            // builds no `Shortcuts`, so without this Ctrl+V never reached
            // the controller (or a host's list-aware paste). Editable
            // intents all three, so a read-only editor resolves none.
            final Intent? command = _touchCommandIntent(event.logicalKey);
            if (command != null) {
              if (readOnly) {
                return KeyEventResult.ignored;
              }
              final Action<Intent>? override =
                  widget.shortcutOverrideActions?[command.runtimeType];
              if (override != null && override.isEnabled(command)) {
                const ActionDispatcher().invokeAction(override, command);
              } else if (command is CodeShortcutPasteIntent) {
                _editingController.paste();
              } else if (command is CodeShortcutUndoIntent) {
                _editingController.undo();
              } else {
                _editingController.redo();
              }
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.backspace) {
              if (readOnly) {
                return KeyEventResult.ignored;
              }
              _editingController.deleteBackward();
              return KeyEventResult.handled;
            } else if (event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.numpadEnter) {
              if (readOnly) {
                return KeyEventResult.ignored;
              }
              _editingController.applyNewLine();
              return KeyEventResult.handled;
            } else if (event.logicalKey == LogicalKeyboardKey.tab) {
              // A physical keyboard on a touch platform still sends Tab,
              // and an ignored Tab walks focus out of the editor. Mirror
              // what the desktop branch does with the indent shortcut: a
              // host override for the intent wins, otherwise the
              // controller's own indent runs. Indent and outdent are both
              // `CodeShortcutEditableIntent`s, so a read-only editor
              // resolves neither — not the override either, which would
              // otherwise mutate a document the editor promised not to
              // touch. Shift comes from the hardware modifier state — the
              // same source `SingleActivator(tab, shift: true)` consults.
              // That read is exempt from the stuck-key warning above: it is
              // the same tracker the desktop shortcut uses, and a stuck
              // Shift only flips indent to outdent for one keystroke,
              // unlike the stuck-Backspace case that comment describes.
              if (readOnly) {
                return KeyEventResult.ignored;
              }
              final bool shift = HardwareKeyboard.instance.isShiftPressed;
              final Intent intent = shift
                  ? const CodeShortcutOutdentIntent()
                  : const CodeShortcutIndentIntent();
              final Action<Intent>? override =
                  widget.shortcutOverrideActions?[intent.runtimeType];
              if (override != null && override.isEnabled(intent)) {
                const ActionDispatcher().invokeAction(override, intent);
                return KeyEventResult.handled;
              }
              if (shift) {
                _editingController.applyOutdent();
              } else {
                _editingController.applyIndent();
              }
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          includeSemantics: false,
          debugLabel: 'CodeEditor',
          child: detector);
    } else {
      child = _CodeShortcuts(
        builder: widget.shortcutsActivatorsBuilder ??
            const DefaultCodeShortcutsActivatorsBuilder(),
        macText: widget.macText,
        readOnly: readOnly,
        child: _CodeShortcutActions(
            macKeys: widget.macText ? _macKeys : null,
            editingController: _editingController,
            inputController: _inputController,
            findController: find != null ? _findController : null,
            selectionOverlayController: _selectionOverlayController,
            commentFormatter: widget.commentFormatter,
            overrideActions: widget.shortcutOverrideActions,
            readOnly: readOnly,
            child: Focus(
                autofocus: autofocus,
                focusNode: _focusNode,
                includeSemantics: false,
                debugLabel: 'CodeEditor',
                child: detector)),
      );
    }
    return Stack(
      children: [
        child,
        if (find != null) find,
      ],
    );
  }

  void _updateWidget() {
    setState(() {});
  }

  /// The intent a Ctrl (or Cmd) chord stands for on a touch platform's
  /// hardware keyboard: V pastes, Z undoes, Shift+Z and Y redo. Alt held
  /// too is AltGr on many layouts — a character, not a command.
  Intent? _touchCommandIntent(LogicalKeyboardKey key) {
    final HardwareKeyboard keyboard = HardwareKeyboard.instance;
    if (!(keyboard.isControlPressed || keyboard.isMetaPressed) ||
        keyboard.isAltPressed) {
      return null;
    }
    if (key == LogicalKeyboardKey.keyV) {
      return const CodeShortcutPasteIntent();
    }
    if (key == LogicalKeyboardKey.keyZ) {
      return keyboard.isShiftPressed
          ? const CodeShortcutRedoIntent()
          : const CodeShortcutUndoIntent();
    }
    if (key == LogicalKeyboardKey.keyY) {
      return const CodeShortcutRedoIntent();
    }
    return null;
  }

  void _handleSemanticsTap() {
    if (!_isSelectionWithinDocument(_editingController.selection)) {
      _editingController.selection =
          const CodeLineSelection.collapsed(index: 0, offset: 0);
    }
    _inputController.ensureInput();
  }

  /// Only plumbed on macOS, where `material/text_field.dart` sets the
  /// same action. Android and iOS set neither this nor its lose twin:
  /// there a screen reader sweeping past the field would take keyboard
  /// focus and, with no lose handler, never give it back.
  void _handleSemanticsDidGainAccessibilityFocus() {
    if (_focusNode.hasFocus || !_focusNode.canRequestFocus) {
      return;
    }
    _focusNode.requestFocus();
    _focusNode.consumeKeyboardToken();
  }

  List<CodeEditorSemanticsZone> _semanticsZonesOf(int lineIndex) =>
      widget.tapInterceptor?.zonesOf?.call(lineIndex) ??
      const <CodeEditorSemanticsZone>[];

  /// Runs a zone's action through the interceptor's own two-step
  /// contract, so a screen-reader tap and a pointer tap reach the host
  /// app by exactly the same path.
  void _handleSemanticsPerformZone(CodeLinePosition position) {
    final CodeEditorTapInterceptor? interceptor = widget.tapInterceptor;
    if (interceptor == null || !interceptor.shouldIntercept(position)) {
      return;
    }
    interceptor.onTap(position);
  }

  void _handleSemanticsSetSelection(CodeLineSelection selection) {
    if (_editingController.selection == selection) {
      return;
    }
    _editingController.value = _editingController.value.copyWith(
      selection: selection,
      composing: TextRange.empty,
    );
    _editingController.makeCursorVisible();
  }

  bool _isSelectionWithinDocument(CodeLineSelection selection) {
    final CodeLines codeLines = _editingController.codeLines;
    bool within(int index, int offset) =>
        index >= 0 &&
        index < codeLines.length &&
        offset >= 0 &&
        offset <= codeLines[index].text.length;
    return within(selection.baseIndex, selection.baseOffset) &&
        within(selection.extentIndex, selection.extentOffset);
  }
}

/// A [TapRegion] that adds its children to the tap region group for widgets
/// based on the [CodeEditor] widget.
///
/// Widgets that are wrapped with a [CodeEditorTapRegion] are considered to be
/// part of the editor for purposes of unfocus behavior. So, when the user
/// taps on them, the currently focused editor won't be unfocused by
/// default.
///
/// See also:
///
///  * [TapRegion], the widget that this widget uses to add widgets to the group
///    of text fields.
class CodeEditorTapRegion extends TapRegion {
  /// Creates a const [CodeEditorTapRegion].
  ///
  /// The [child] field is required.
  const CodeEditorTapRegion({
    super.key,
    required super.child,
    super.enabled = true,
    super.behavior = HitTestBehavior.deferToChild,
    super.onTapOutside,
    super.onTapInside,
  }) : super(groupId: CodeEditor);
}
