part of re_editor;

/// How far a Material selection toolbar placed below its anchor reaches
/// past it: the 20 dp handle gap plus the 44 dp toolbar
/// (`material/text_selection_toolbar.dart`). An anchor held this far above
/// the field's bottom keeps the toolbar off whatever is docked below.
const double _kToolbarExtentBelow = 64.0;

/// The click of a run that takes the paragraph, and the last of it.
const int _kParagraphClick = 3;

class _CodeSelectionGestureDetector extends StatefulWidget {
  final CodeLineEditingController controller;
  final _CodeInputController inputController;
  final CodeChunkController chunkController;
  final HitTestBehavior? behavior;
  final GlobalKey editorKey;
  final _SelectionOverlayController selectionOverlayController;
  final CodeEditorTapInterceptor? tapInterceptor;
  final CodeEditorLineSwipeHandler? lineSwipeHandler;
  final bool macText;

  /// Whether the field has a name of its own. A second node round it, with the
  /// same press and no name, then says nothing: the one a mouse's gestures make
  /// is left out.
  final bool isFieldNamed;
  final Widget child;

  const _CodeSelectionGestureDetector({
    required this.controller,
    required this.inputController,
    required this.chunkController,
    this.behavior,
    required this.editorKey,
    required this.selectionOverlayController,
    this.tapInterceptor,
    this.lineSwipeHandler,
    this.macText = false,
    this.isFieldNamed = false,
    required this.child,
  });

  @override
  State<StatefulWidget> createState() => _CodeSelectionGestureDetectorState();
}

/// The line swipe's horizontal drag. It joins the gesture arena only for a
/// pointer [accepts] approves at pointer-down, so a pointer it refuses
/// leaves every other recognizer — the editor's tap and long press, the
/// scrollables, any ancestor's drag — resolving exactly as it would
/// without this one. Its devices are the selection handles' set.
class _LineSwipeGestureRecognizer extends HorizontalDragGestureRecognizer {
  _LineSwipeGestureRecognizer({super.debugOwner})
      : super(supportedDevices: const <PointerDeviceKind>{
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
          PointerDeviceKind.unknown,
        });

  bool Function(PointerDownEvent event)? accepts;

  @override
  bool isPointerAllowed(PointerEvent event) {
    if (event is! PointerDownEvent || !super.isPointerAllowed(event)) {
      return false;
    }
    return accepts?.call(event) ?? false;
  }
}

class _CodeSelectionGestureDetectorState
    extends State<_CodeSelectionGestureDetector> {
  Offset? _dragPosition;
  bool _dragging = false;
  DateTime? _pointerTapTimestamp;
  Offset? _pointerTapPosition;
  bool? _handleByNextEvent;
  bool _longPressOnSelection = false;
  CodeLineSelection? _anchorSelection;

  /// The run of clicks at one place, counted only for
  /// [_CodeSelectionGestureDetector.macText]: how many it has, and when and
  /// where the last one was.
  int _clickCount = 0;
  Duration _lastClickAt = Duration.zero;
  Offset _lastClickPosition = Offset.zero;

  _CodeFieldRender? get render {
    if (!mounted) {
      return null;
    }
    final RenderObject? renderObject =
        widget.editorKey.currentContext?.findRenderObject();
    return renderObject is _CodeFieldRender ? renderObject : null;
  }

  bool _tapping = false;

  /// Set at tap-down when [_CodeSelectionGestureDetector.tapInterceptor]
  /// claims the tap; consumed at tap-up. While set, the editor performs
  /// no selection change, no focus request, and no toolbar/handle work
  /// for this gesture. Exactly one claim is live at a time: a press
  /// arriving while these are set is never intercepted and takes the
  /// normal path, so a second pointer can neither consume nor corrupt
  /// the claim. On the pointer-event (desktop) path the claim is tied to
  /// the claiming pointer id and device, and moving that pointer past
  /// the slop releases the claim into the caret and pairing state a
  /// plain press at [_interceptedTapDownOffset] would have produced.
  /// A new press from the claiming mouse drops the claim first: one
  /// mouse cannot hold two primary presses, so the old claim's up was
  /// lost and would otherwise refuse every later zone tap.
  CodeLinePosition? _interceptedTapPosition;
  Offset? _interceptedTapDownOffset;
  PointerDeviceKind? _interceptedTapKind;
  int? _interceptedTapPointer;
  int? _interceptedTapDevice;

  /// Set when an intercepted desktop tap-up was consumed, so the outer
  /// GestureDetector's onTapUp (which fires after the raw pointer-up)
  /// skips its unconditional ensureInput — otherwise a claimed tap would
  /// still focus the editor and raise a touch keyboard.
  bool _suppressEnsureInputOnTapUp = false;

  /// Returns true when the interceptor claims the tap at [position];
  /// the tap's action then fires from [_finishInterceptedTap]. A claim
  /// is refused while another one is live, so the second press falls
  /// through to the normal, non-intercepted handling. A failed claim
  /// leaves the live claim's state untouched — that claim dies with its
  /// own pointer's up/cancel, or, on desktop, when that pointer moves
  /// past the slop and is released into a drag.
  ///
  /// The one-claim refusal is a desktop rule that mobile cannot reach:
  /// there the only caller is `GestureDetector.onTapDown`, and a tap
  /// recognizer sends at most one tap-down per gesture, always followed
  /// by a tap-up or a tap-cancel that clears the claim.
  bool _tryInterceptTap(
    Offset position, {
    PointerDeviceKind? kind,
    int? pointer,
    int? device,
  }) {
    if (_interceptedTapPosition != null) {
      return false;
    }
    final CodeEditorTapInterceptor? interceptor = widget.tapInterceptor;
    if (interceptor == null) {
      return false;
    }
    final _CodeFieldRender? render = this.render;
    final CodeLinePosition? tapped = render?.interceptPositionAt(
        interceptor, render.globalToLocal(position));
    if (tapped == null || !interceptor.shouldIntercept(tapped)) {
      return false;
    }
    _interceptedTapPosition = tapped;
    _interceptedTapDownOffset = position;
    _interceptedTapKind = kind;
    _interceptedTapPointer = pointer;
    _interceptedTapDevice = device;
    // An intercepted tap must not pair with the taps before or after it
    // into a double-tap word-select.
    _pointerTapTimestamp = null;
    _pointerTapPosition = null;
    _clickCount = 0;
    return true;
  }

  /// Whether [delta] keeps a press inside the slop the drag recognizers
  /// use to accept: per axis, against [computeHitSlop] for [kind] and
  /// this view's [DeviceGestureSettings]. Euclidean distance would be
  /// stricter than the recognizers on a diagonal move, leaving a window
  /// where the claim is released but no drag ever starts.
  bool _withinHitSlop(Offset delta, PointerDeviceKind kind) {
    final double slop = computeHitSlop(
      kind,
      MediaQuery.maybeGestureSettingsOf(context),
    );
    return delta.dx.abs() <= slop && delta.dy.abs() <= slop;
  }

  /// Fires the intercepted tap's action if this gesture was claimed at
  /// tap-down and (for pointer-event callers) stayed within slop.
  /// Returns true when the tap-up was consumed.
  bool _finishInterceptedTap(Offset position) {
    final CodeLinePosition? tapped = _interceptedTapPosition;
    final Offset? downOffset = _interceptedTapDownOffset;
    final PointerDeviceKind kind =
        _interceptedTapKind ?? PointerDeviceKind.touch;
    _cancelInterceptedTap();
    if (tapped == null) {
      return false;
    }
    if (downOffset != null && !_withinHitSlop(position - downOffset, kind)) {
      return true;
    }
    widget.tapInterceptor?.onTap(tapped);
    return true;
  }

  void _cancelInterceptedTap() {
    _interceptedTapPosition = null;
    _interceptedTapDownOffset = null;
    _interceptedTapKind = null;
    _interceptedTapPointer = null;
    _interceptedTapDevice = null;
  }

  /// The line the current swipe went down on, set when
  /// [_CodeSelectionGestureDetector.lineSwipeHandler] accepts the pointer
  /// and cleared when that drag ends or is cancelled — every accepted
  /// pointer ends in one of the two, whether the drag won the arena or
  /// not. While set, a second pointer is refused, so one finger owns the
  /// swipe.
  int? _swipeLineIndex;
  double _swipeTravel = 0;
  bool _swipeFired = false;

  bool _acceptsSwipePointer(PointerDownEvent event) {
    if (_swipeLineIndex != null) {
      return false;
    }
    final CodeEditorLineSwipeHandler? handler = widget.lineSwipeHandler;
    if (handler == null) {
      return false;
    }
    final _CodeFieldRender? render = this.render;
    // A touch in a shown handle's target belongs to the handle's pan, which
    // accepts later than this drag would.
    if (render == null ||
        widget.selectionOverlayController
            .handleTargetContains(event.position)) {
      return false;
    }
    final CodeLinePosition? down = render.positionAt(position: event.position);
    if (down == null ||
        !_isOnLineParagraph(render, down.index, event.position) ||
        !handler.shouldHandle(down)) {
      return false;
    }
    _swipeLineIndex = down.index;
    _swipeTravel = 0;
    _swipeFired = false;
    return true;
  }

  /// Whether [globalPosition] lies within line [index]'s own paragraph.
  /// `positionAt` maps the top padding and the blank area under the last
  /// line onto the nearest line, which a swipe must not read as that line.
  bool _isOnLineParagraph(
      _CodeFieldRender render, int index, Offset globalPosition) {
    final CodeLineRenderParagraph? paragraph =
        render.findDisplayParagraphByLineIndex(index);
    return paragraph != null &&
        paragraph.inVerticalRange(
            render.globalToLocal(globalPosition) + render.paintOffset);
  }

  void _onSwipeUpdate(DragUpdateDetails details) {
    final int? lineIndex = _swipeLineIndex;
    if (lineIndex == null || _swipeFired) {
      return;
    }
    _swipeTravel += details.primaryDelta ?? 0;
    if (_swipeTravel.abs() < CodeEditor.lineSwipeDistance) {
      return;
    }
    _swipeFired = true;
    widget.lineSwipeHandler?.onSwipe(lineIndex, toRight: _swipeTravel > 0);
  }

  void _resetSwipe() {
    _swipeLineIndex = null;
    _swipeTravel = 0;
    _swipeFired = false;
  }

  /// Wraps the touch detector in the line swipe. The swipe sits beside the
  /// tap and long-press detector rather than in it, so those handlers keep
  /// their recognizers untouched; it is built even without a handler (its
  /// pointer test then refuses everything) so attaching one never
  /// reparents the editable. Travel is measured from pointer-down, so the
  /// distance is the finger's whole travel, not what is left after the
  /// touch slop; semantics are excluded because a swipe is no
  /// screen-reader action.
  Widget _withLineSwipe(BuildContext context, Widget child) {
    return RawGestureDetector(
      behavior: widget.behavior,
      excludeFromSemantics: true,
      gestures: <Type, GestureRecognizerFactory>{
        _LineSwipeGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<_LineSwipeGestureRecognizer>(
          () => _LineSwipeGestureRecognizer(debugOwner: this),
          (_LineSwipeGestureRecognizer instance) {
            instance
              ..accepts = _acceptsSwipePointer
              ..dragStartBehavior = DragStartBehavior.down
              ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
              ..onUpdate = _onSwipeUpdate
              ..onEnd = (_) {
                _resetSwipe();
              }
              ..onCancel = _resetSwipe;
          },
        ),
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isMobile) {
      final Widget detector = GestureDetector(
        onLongPressMoveUpdate: (details) {
          if (_longPressOnSelection == true) {
            return;
          }
          if (details.localOffsetFromOrigin.distance < 1) {
            return;
          }
          _dragging = true;
          _onLongPressMove(details);
        },
        onLongPressStart: (details) {
          _dragPosition = details.globalPosition;
          widget.inputController.ensureInput();
          _longPressOnSelection = _isPositionOnSelection(
            details.globalPosition,
          );
          if (_longPressOnSelection != true) {
            _onMobileLongPressedStart(details.globalPosition);
            _autoScrollWhenDragging();
          } else {
            widget.selectionOverlayController.showToolbar(
              context,
              details.globalPosition,
            );
          }
          widget.selectionOverlayController.showHandle(context);
        },
        onLongPressEnd: (details) {
          if (_longPressOnSelection != true) {
            widget.selectionOverlayController.showToolbar(
              context,
              details.globalPosition,
            );
          }
          _dragPosition = null;
          _longPressOnSelection = false;
          _dragging = false;
          widget.selectionOverlayController.showHandle(context);
        },
        onLongPressCancel: () {
          _dragPosition = null;
          _longPressOnSelection = false;
          _dragging = false;
          widget.selectionOverlayController.hideToolbar();
          widget.selectionOverlayController.hideHandle();
        },
        onLongPressUp: () {
          _dragPosition = null;
        },
        onTapUp: (details) {
          if (_finishInterceptedTap(details.globalPosition)) {
            return;
          }
          _onMobileTapUp(details.globalPosition);
        },
        onTapDown: (details) {
          if (_tryInterceptTap(details.globalPosition)) {
            return;
          }
          if (render?.hasFocus == false) {
            _onMobileTapDown(details.globalPosition);
          }
        },
        onTapCancel: () {
          _cancelInterceptedTap();
        },
        behavior: widget.behavior,
        child: widget.child,
      );
      return _withLineSwipe(context, detector);
    } else {
      return GestureDetector(
        excludeFromSemantics: widget.isFieldNamed,
        onVerticalDragUpdate: _onDrag,
        onHorizontalDragUpdate: _onDrag,
        onVerticalDragStart: (details) {
          if (!_tapping) {
            return;
          }
          _dragPosition = details.globalPosition;
          _dragging = true;
          _autoScrollWhenDragging();
        },
        onVerticalDragEnd: (_) {
          _dragPosition = null;
          _dragging = false;
        },
        onVerticalDragCancel: () {
          _dragPosition = null;
          _dragging = false;
        },
        onHorizontalDragStart: (details) {
          if (!_tapping) {
            return;
          }
          _dragPosition = details.globalPosition;
          _dragging = true;
          _autoScrollWhenDragging();
        },
        onHorizontalDragEnd: (_) {
          _dragPosition = null;
          _dragging = false;
        },
        onHorizontalDragCancel: () {
          _dragPosition = null;
          _dragging = false;
        },
        behavior: widget.behavior,
        onSecondaryTapDown: (detail) {
          _onSecondaryTapDown(context, detail);
        },
        onTapUp: (_) {
          if (_suppressEnsureInputOnTapUp) {
            _suppressEnsureInputOnTapUp = false;
            return;
          }
          widget.inputController.ensureInput();
        },
        child: Listener(
          onPointerDown: (event) {
            _suppressEnsureInputOnTapUp = false;
            // A press in the text closes the context menu, as anywhere on a
            // desktop; a secondary one opens it again at the new pointer.
            widget.selectionOverlayController.hideToolbar();
            // A mouse cannot hold two primary presses at once, so a live
            // claim from this same mouse lost its up or cancel (a capture
            // steal, a PointerRemovedEvent) and would refuse every later
            // zone tap. Drop it before this press is considered.
            if (event.kind == PointerDeviceKind.mouse &&
                _interceptedTapKind == PointerDeviceKind.mouse &&
                _interceptedTapPosition != null &&
                _interceptedTapDevice == event.device) {
              _cancelInterceptedTap();
            }
            // Only plain primary-button presses are interceptable:
            // secondary/middle clicks keep their context-menu behavior
            // and shift-clicks keep selection extension.
            if (event.buttons == kPrimaryButton &&
                !_isShiftPressed &&
                _tryInterceptTap(
                  event.position,
                  kind: event.kind,
                  pointer: event.pointer,
                  device: event.device,
                )) {
              _tapping = false;
              return;
            }
            _tapping = render?.isValidPointer2(event.position) ?? false;
            render?.isPressed = true;
            // A trick, delay the focus request here to avoid loss.
            Future(() {
              if (mounted) {
                widget.inputController.ensureInput();
              }
            });
            if (widget.macText && event.buttons == kSecondaryButton) {
              _onMacSecondaryPress(event.position);
              return;
            }
            _onDesktopTapDown(event.position);
          },
          onPointerMove: (event) {
            if (_interceptedTapPointer != event.pointer) {
              return;
            }
            final Offset? downOffset = _interceptedTapDownOffset;
            if (downOffset == null) {
              return;
            }
            if (_withinHitSlop(
              event.position - downOffset,
              _interceptedTapKind ?? event.kind,
            )) {
              return;
            }
            _onDesktopTapDown(downOffset);
            _tapping = true;
            render?.isPressed = true;
            _cancelInterceptedTap();
            Future(() {
              if (mounted) {
                widget.inputController.ensureInput();
              }
            });
          },
          onPointerUp: (event) {
            render?.isPressed = false;
            if (_interceptedTapPointer == event.pointer &&
                _finishInterceptedTap(event.position)) {
              _suppressEnsureInputOnTapUp = true;
              return;
            }
            _tapping = false;
            _onDesktopTapUp(event.position);
          },
          onPointerCancel: (event) {
            render?.isPressed = false;
            if (_interceptedTapPointer == null ||
                _interceptedTapPointer == event.pointer) {
              _cancelInterceptedTap();
            }
            _tapping = false;
            _handleByNextEvent = false;
            _pointerTapTimestamp = null;
            _pointerTapPosition = null;
            if (widget.macText) {
              _clickCount = 0;
              _anchorSelection = null;
            }
          },
          behavior: widget.behavior ?? HitTestBehavior.translucent,
          child: widget.child,
        ),
      );
    }
  }

  bool get _isMobile => kIsAndroid || kIsIOS;

  bool get _isShiftPressed => _isMobile
      ? false
      : HardwareKeyboard.instance.logicalKeysPressed.any(
          <LogicalKeyboardKey>{
            LogicalKeyboardKey.shiftLeft,
            LogicalKeyboardKey.shiftRight,
          }.contains,
        );

  void _onMobileTapDown(Offset position) {
    _selectPosition(position, _SelectionChangedCause.tapDown);
    widget.selectionOverlayController.hideHandle();
    widget.selectionOverlayController.hideToolbar();
  }

  void _onMobileTapUp(Offset position) {
    final DateTime now = DateTime.now();
    if (_pointerTapTimestamp != null &&
        (now.millisecondsSinceEpoch -
                _pointerTapTimestamp!.millisecondsSinceEpoch) <
            kDoubleTapTimeout.inMilliseconds &&
        _pointerTapPosition != null &&
        _pointerTapPosition!.isSamePosition(position)) {
      _onDoubleTap(position);
      widget.selectionOverlayController.showHandle(context);
      widget.selectionOverlayController.showToolbar(context, position);
      // Clear the pairing state so the NEXT tap starts a fresh
      // sequence. Without this, the first tap of a following double-tap
      // pairs against this now-stale timestamp, consuming its slot, so
      // the second double-tap lands on a bare caret (only every other
      // double-tap would then select a word).
      _pointerTapTimestamp = null;
      _pointerTapPosition = null;
    } else {
      _pointerTapTimestamp = now;
      _pointerTapPosition = position;
      _selectPosition(position, _SelectionChangedCause.tapUp);
      //widget.selectionOverlayController.hideHandle(); Commented to always show handle on tap up on Android
      widget.selectionOverlayController.showHandle(context);
      widget.selectionOverlayController.hideToolbar();
    }
    widget.inputController.ensureInput();
  }

  void _onMobileLongPressedStart(Offset position) {
    final CodeLineRange? range = render?.selectWord(position: position);
    if (range == null) {
      // No word under the finger — an empty line always, blank space or
      // punctuation often. The caret still goes where the press is, or
      // the toolbar the press ends with pastes at the old caret.
      _selectPosition(position, _SelectionChangedCause.tapUp);
      _anchorSelection = widget.controller.selection;
      widget.selectionOverlayController.hideHandle();
      widget.selectionOverlayController.hideToolbar();
      return;
    }
    final CodeLineSelection selection = CodeLineSelection.fromRange(
      range: range,
    );
    widget.controller.selection = selection;
    widget.controller.makeCursorVisible();
    _anchorSelection = selection;
    widget.selectionOverlayController.hideHandle();
    widget.selectionOverlayController.hideToolbar();
  }

  void _onDesktopTapDown(Offset position) {
    if (widget.controller.isComposing) {
      return;
    }
    if (widget.macText) {
      _onMacPress(position);
      return;
    }
    final DateTime now = DateTime.now();
    if (_pointerTapTimestamp != null &&
        (now.millisecondsSinceEpoch -
                _pointerTapTimestamp!.millisecondsSinceEpoch) <
            kDoubleTapTimeout.inMilliseconds &&
        _pointerTapPosition != null &&
        _pointerTapPosition!.isSamePosition(position)) {
      _onDoubleTap(position);
      // Reset the pairing state so the next click starts fresh (see the
      // mobile handler): otherwise every other double-click would fail
      // to select a word.
      _pointerTapTimestamp = null;
      _pointerTapPosition = null;
    } else {
      if (widget.controller.selection.baseOffset != -1) {
        if (_isShiftPressed) {
          _extendSelection(position, _SelectionChangedCause.tapDown);
          return;
        }
      }
      _pointerTapTimestamp = now;
      _pointerTapPosition = position;
      _selectPosition(position, _SelectionChangedCause.tapDown);
    }
  }

  /// A press as AppKit counts it: one places the caret, two take the word,
  /// three the paragraph, and the next begins again. With Shift the first
  /// extends the selection to the place and counts all the same, so that the
  /// second and the third extend it to the word's or the paragraph's edge.
  void _onMacPress(Offset position) {
    final Duration now = _clickNow();
    final bool continues = _clickCount > 0 &&
        _clickCount < _kParagraphClick &&
        now - _lastClickAt < kMacClickInterval &&
        _lastClickPosition.isSamePosition(position);
    _clickCount = continues ? _clickCount + 1 : 1;
    _lastClickAt = now;
    _lastClickPosition = position;
    if (_clickCount == 1) {
      if (_isShiftPressed && widget.controller.selection.baseOffset != -1) {
        _extendSelection(position, _SelectionChangedCause.tapDown);
      } else {
        _selectPosition(position, _SelectionChangedCause.tapDown);
      }
      return;
    }
    final CodeLineSelection? unit = _macUnitAt(position);
    if (unit == null) {
      return;
    }
    final CodeLineSelection selection = widget.controller.selection;
    if (_isShiftPressed && !selection.base.isAfter(unit.start)) {
      _anchorSelection = CodeLineSelection.fromPosition(
        position: selection.base,
      );
      widget.controller.selection = _joinedFrom(selection.base, unit.end);
    } else if (_isShiftPressed && !selection.base.isBefore(unit.end)) {
      _anchorSelection = CodeLineSelection.fromPosition(
        position: selection.base,
      );
      widget.controller.selection = _joinedFrom(selection.base, unit.start);
    } else {
      _anchorSelection = unit;
      widget.controller.selection = unit;
    }
    // Nothing is brought into view: the press was on what is seen, and a
    // paragraph's end may be a screen below the pointer.
  }

  /// What a second or a third click takes at [position], and what the drag
  /// after it goes on by.
  CodeLineSelection? _macUnitAt(Offset position) => render?.unitAt(
        position: position,
        byParagraph: _clickCount == _kParagraphClick,
      );

  static CodeLineSelection _joinedFrom(
    CodeLinePosition base,
    CodeLinePosition extent,
  ) =>
      CodeLineSelection(
        baseIndex: base.index,
        baseOffset: base.offset,
        baseAffinity: base.affinity,
        extentIndex: extent.index,
        extentOffset: extent.offset,
        extentAffinity: extent.affinity,
      );

  /// The drag after a second or a third click: whole words or paragraphs
  /// from the one that was clicked, which stays selected both ways.
  void _extendByMacUnit(Offset position, CodeLineSelection anchor) {
    final CodeLineSelection? unit = _macUnitAt(position);
    if (unit == null) {
      return;
    }
    final CodeLineSelection selection = unit.start.isBefore(anchor.start)
        ? _joinedFrom(anchor.end, unit.start)
        : _joinedFrom(
            anchor.start,
            unit.end.isAfter(anchor.end) ? unit.end : anchor.end,
          );
    if (widget.controller.selection != selection) {
      widget.controller.selection = selection;
    }
  }

  /// A secondary press as a Mac takes it: on the selection it keeps it, and
  /// elsewhere it selects the word under the pointer, or puts the caret there
  /// where there is none, so that the menu it opens acts where it was
  /// pressed. At the press, for the menu reads the selection as it opens.
  void _onMacSecondaryPress(Offset position) {
    _clickCount = 0;
    widget.controller.clearComposing();
    if (_isPositionOnSelection(position)) {
      return;
    }
    final CodeLineRange? word = render?.wordUnder(position);
    if (word == null) {
      final CodeLineSelection? caret = render?.setPositionAt(
        position: position,
      );
      if (caret != null) {
        widget.controller.selection = caret;
      }
      return;
    }
    widget.controller.selection = CodeLineSelection.fromRange(range: word);
  }

  void _onDesktopTapUp(Offset position) {
    _anchorSelection = null;
    if (_dragPosition != null) {
      // A drag is no click: a press after it starts a run of its own. But a
      // mouse is said to drag after a single pixel, which a hand slips by as
      // it clicks.
      if (!_lastClickPosition.isSamePosition(position)) {
        _clickCount = 0;
      }
      return;
    }
    if (_handleByNextEvent != true) {
      return;
    }
    _handleByNextEvent = false;
    _selectPosition(position, _SelectionChangedCause.tapUp);
  }

  void _onDoubleTap(Offset position) {
    final CodeLineRange? range = render?.selectWord(position: position);
    if (range == null) {
      return;
    }
    final CodeLineSelection selection;
    if (_isShiftPressed &&
        widget.controller.selection.base.offset <= range.start) {
      selection = widget.controller.selection.copyWith(
        extentIndex: range.index,
        extentOffset: range.end,
      );
    } else if (_isShiftPressed &&
        widget.controller.selection.base.offset >= range.end) {
      selection = widget.controller.selection.copyWith(
        extentIndex: range.index,
        extentOffset: range.start,
      );
    } else {
      selection = CodeLineSelection.fromRange(range: range);
    }
    widget.controller.selection = selection;
    widget.controller.makeCursorVisible();
    _anchorSelection = selection;
  }

  void _onDrag(DragUpdateDetails details) {
    if (!_tapping) {
      // https://github.com/flutter/flutter/issues/114889
      return;
    }
    if (widget.controller.isComposing) {
      return;
    }
    if (_isMobile) {
      return;
    }
    _dragPosition = details.globalPosition;
    _extendSelection(details.globalPosition, _SelectionChangedCause.drag);
  }

  void _onLongPressMove(LongPressMoveUpdateDetails details) {
    if (widget.controller.isComposing) {
      return;
    }
    if (!_isMobile) {
      return;
    }
    _dragPosition = details.globalPosition;
    _extendSelection(details.globalPosition, _SelectionChangedCause.drag);
  }

  void _onSecondaryTapDown(BuildContext context, TapDownDetails details) {
    _handleByNextEvent = false;
    final _CodeFieldRender? render = this.render;
    if (render == null ||
        !render.size.contains(render.globalToLocal(details.globalPosition))) {
      return;
    }
    widget.controller.clearComposing();
    widget.selectionOverlayController.showToolbar(
      context,
      details.globalPosition,
    );
  }

  void _extendSelection(Offset offset, _SelectionChangedCause cause) {
    final _CodeFieldRender? render = this.render;
    if (render == null) {
      return;
    }
    if (cause == _SelectionChangedCause.tapDown ||
        cause == _SelectionChangedCause.tapUp) {
      if (expandChunkIfNeeded(render.chunkIndicatorHitIndex(offset))) {
        return;
      }
    }
    if (widget.macText && cause == _SelectionChangedCause.drag) {
      final CodeLineSelection? anchor = _anchorSelection;
      if (anchor != null) {
        _extendByMacUnit(offset, anchor);
        return;
      }
    }
    final CodeLineSelection? selection = render.extendPositionTo(
      oldSelection: widget.controller.selection,
      position: offset,
      anchor: _anchorSelection, //fix half word selection bug
      allowOverflow: cause == _SelectionChangedCause.drag,
    );
    if (selection == null) {
      return;
    }
    if (widget.controller.selection == selection) {
      return;
    }
    widget.controller.value = widget.controller.value.copyWith(
      selection: selection,
      composing: TextRange.empty,
    );
    widget.controller.makeCursorVisible();
  }

  void _selectPosition(Offset offset, _SelectionChangedCause cause) {
    final _CodeFieldRender? render = this.render;
    if (render == null) {
      return;
    }
    if (cause == _SelectionChangedCause.tapDown ||
        cause == _SelectionChangedCause.tapUp) {
      if (expandChunkIfNeeded(render.chunkIndicatorHitIndex(offset))) {
        return;
      }
    }
    final CodeLineSelection? selection = render.setPositionAt(position: offset);
    if (selection == null) {
      return;
    }
    if (widget.controller.selection == selection) {
      return;
    }

    if (cause == _SelectionChangedCause.tapDown) {
      if (!widget.controller.selection.isCollapsed &&
          widget.controller.selection.contains(selection)) {
        _handleByNextEvent = true;
        return;
      }
    }
    widget.controller.value = widget.controller.value.copyWith(
      selection: selection,
      composing: TextRange.empty,
    );
    widget.controller.makeCursorVisible();
  }

  bool _isPositionOnSelection(Offset position) {
    final CodeLineSelection? selection = render?.setPositionAt(
      position: position,
    );
    if (selection == null) {
      return false;
    }
    if (widget.controller.selection == selection) {
      return false;
    }
    return widget.controller.selection.contains(selection);
  }

  void _autoScrollWhenDragging() {
    final Offset? position = _dragPosition;
    Future.delayed(const Duration(milliseconds: 100), (() {
      if (!mounted) {
        return;
      }
      if (_dragPosition == null || position == null) {
        return;
      }
      if (_dragging) {
        final _CodeFieldRender? render = this.render;
        if (render != null) {
          render.autoScrollWhenDragging(_dragPosition!);
          _extendSelection(_dragPosition!, _SelectionChangedCause.drag);
        }
      }
      _autoScrollWhenDragging();
    }));
  }

  bool expandChunkIfNeeded(int index) {
    if (index < 0) {
      return false;
    }
    widget.chunkController.expand(index);
    return true;
  }
}

enum _SelectionChangedCause {
  /// The user tapped down on the text and that caused the selection (or the location
  /// of the cursor) to change.
  tapDown,

  /// The user tapped up on the text and that caused the selection (or the location
  /// of the cursor) to change.
  tapUp,

  /// The user used the mouse to change the selection by dragging over a piece
  /// of text.
  drag,
}

/// An observer on either platform: a toolbar is placed against the window as
/// it was, so a change of its metrics moves the one and closes the other.
abstract class _SelectionOverlayController implements WidgetsBindingObserver {
  void showHandle(BuildContext context);

  void hideHandle();

  /// Whether [globalPosition] falls in the touch target of a handle that
  /// is shown, so another recognizer can leave that touch to the handle.
  bool handleTargetContains(Offset globalPosition);

  /// Whether a toolbar is up, so Esc can close it before anything else.
  bool get isToolbarShown;

  void showToolbar(BuildContext context, Offset position);

  void hideToolbar();

  /// Hides the toolbar while the editor scrolls under it, remembering
  /// whether it was up so [restoreToolbarAfterScroll] can bring it back.
  void hideToolbarForScroll();

  /// Brings back a toolbar [hideToolbarForScroll] took away, when the
  /// selection it served is still there to act on.
  void restoreToolbarAfterScroll(BuildContext context);

  void dispose();
}

typedef OnToolbarShow = void Function(
  BuildContext context,
  TextSelectionToolbarAnchors anchors,
  Rect? renderRect,
);

/// Shows the desktop's context menu and closes it with everything it was
/// opened for. The menu stands in the root overlay and follows nothing, so
/// what moves the text under it, changes what its actions would work on or
/// takes the editor away has to be heard here.
class _DesktopSelectionOverlayController
    with WidgetsBindingObserver
    implements _SelectionOverlayController {
  final CodeLineEditingController controller;
  final OnToolbarShow onShowToolbar;
  final VoidCallback onHideToolbar;

  /// The selection the open menu was built for; null while none is open.
  CodeLineSelection? _toolbarSelection;

  /// The positions of the scrollables around the editor, listened to while
  /// the menu is open: their notifications go up from them, past the editor.
  List<ScrollPosition> _outerScrolls = const [];

  _DesktopSelectionOverlayController({
    required this.controller,
    required this.onShowToolbar,
    required this.onHideToolbar,
  }) {
    controller.addListener(_onEditingChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  bool get isToolbarShown => _toolbarSelection != null;

  /// Cut and Copy take the whole line once the selection is gone, so a menu
  /// left open over another selection would act on text nobody chose.
  ///
  /// Decided once the turn is over: the menu's own "Select all" shows it
  /// again for the new selection in the same turn, and stays up in place.
  void _onEditingChanged() {
    if (!isToolbarShown || controller.selection == _toolbarSelection) {
      return;
    }
    scheduleMicrotask(() {
      if (isToolbarShown && controller.selection != _toolbarSelection) {
        hideToolbar();
      }
    });
  }

  @override
  void didChangeMetrics() {
    if (isToolbarShown) {
      hideToolbar();
    }
  }

  void _forgetToolbar() {
    _toolbarSelection = null;
    for (final ScrollPosition position in _outerScrolls) {
      position.removeListener(_onOuterScroll);
    }
    _outerScrolls = const [];
  }

  /// A scroll that animates with nobody's hand on it is the host's own,
  /// bringing the field or the caret on screen — because the right-click
  /// gave the editor the focus, or "Select all" moved the caret. It must not
  /// take away the menu it came from.
  void _onOuterScroll() {
    final bool byHand = _outerScrolls.any((position) =>
        position.userScrollDirection != ScrollDirection.idle);
    final bool animated = _outerScrolls
        .any((position) => position.isScrollingNotifier.value);
    if (byHand || !animated) {
      hideToolbar();
    }
  }

  static List<ScrollPosition> _scrollsAround(BuildContext context) {
    final List<ScrollPosition> positions = [];
    ScrollableState? outer =
        context.findAncestorStateOfType<ScrollableState>();
    while (outer != null) {
      positions.add(outer.position);
      outer = outer.context.findAncestorStateOfType<ScrollableState>();
    }
    return positions;
  }

  @override
  void hideHandle() {}

  @override
  void showHandle(BuildContext context) {}

  @override
  bool handleTargetContains(Offset globalPosition) => false;

  @override
  void hideToolbar() {
    _forgetToolbar();
    onHideToolbar();
  }

  @override
  void showToolbar(BuildContext context, Offset? position) {
    if (position == null) {
      return;
    }
    _forgetToolbar();
    _toolbarSelection = controller.selection;
    _outerScrolls = _scrollsAround(context);
    for (final ScrollPosition position in _outerScrolls) {
      position.addListener(_onOuterScroll);
    }
    onShowToolbar(
      context,
      TextSelectionToolbarAnchors(primaryAnchor: position),
      null,
    );
  }

  @override
  void hideToolbarForScroll() {
    hideToolbar();
  }

  /// A desktop toolbar is a context menu opened at the pointer; once the
  /// text scrolled away from that point it stays closed.
  @override
  void restoreToolbarAfterScroll(BuildContext context) {}

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.removeListener(_onEditingChanged);
    if (isToolbarShown) {
      hideToolbar();
    }
  }
}

class _MobileSelectionOverlayController
    with WidgetsBindingObserver
    implements _SelectionOverlayController {
  final CodeLineEditingController controller;
  final GlobalKey editorKey;
  final LayerLink startHandleLayerLink;
  final LayerLink endHandleLayerLink;
  final ValueNotifier<bool> toolbarVisibility;
  final FocusNode focusNode;
  final OnToolbarShow onShowToolbar;
  final VoidCallback onHideToolbar;

  bool _inited = false;
  bool _handlesVisible = false;

  // Whether the toolbar is up, where it was last asked for, and whether a
  // scroll is what took it down.
  bool _toolbarShown = false;
  Offset? _toolbarPosition;
  bool _toolbarHiddenByScroll = false;

  // The field's global rect the shown toolbar was anchored against, and
  // whether a metrics change already queued a re-anchor for this frame.
  Rect? _toolbarRegion;
  bool _reanchorScheduled = false;

  final ValueNotifier<bool> _effectiveStartHandleVisibility =
      ValueNotifier<bool>(false);
  final ValueNotifier<bool> _effectiveEndHandleVisibility = ValueNotifier<bool>(
    false,
  );

  late BuildContext _context;
  // The contact position of the gesture at the current start handle location.
  // Updated when the handle moves.
  double _startHandleDragPosition = 0;
  Offset _startHandleDragLastPosition = Offset.zero;
  bool _startHandleDragging = false;

  // The distance from _startHandleDragPosition to the center of the line that
  // it corresponds to.
  double _startHandleDragPositionToCenterOfLine = 0;

  // The contact position of the gesture at the current end handle location.
  // Updated when the handle moves.
  double _endHandleDragPosition = 0;
  Offset _endHandleDragLastPosition = Offset.zero;
  bool _endHandleDragging = false;

  // The distance from _endHandleDragPosition to the center of the line that it
  // corresponds to.
  double _endHandleDragPositionToCenterOfLine = 0;

  List<OverlayEntry>? _handles;
  bool? _handleCollapsed;

  // The render's viewport notifiers this controller listened to in init(),
  // kept so dispose() can detach without a key lookup.
  ValueListenable<bool>? _startInViewport;
  ValueListenable<bool>? _endInViewport;

  _MobileSelectionOverlayController({
    required BuildContext context,
    required this.controller,
    required this.editorKey,
    required this.startHandleLayerLink,
    required this.endHandleLayerLink,
    required this.toolbarVisibility,
    required this.focusNode,
    required this.onShowToolbar,
    required this.onHideToolbar,
  }) {
    _context = context;
    controller.addListener(_updateTextSelectionHandle);
    WidgetsBinding.instance.addObserver(this);
  }

  TextSelectionControls get selectionControls {
    if (kIsAndroid) {
      return materialTextSelectionControls;
    } else {
      return cupertinoTextSelectionControls;
    }
  }

  @override
  void showHandle(BuildContext context) {
    _context = context;
    _handlesVisible = true;
    if (!_inited) {
      init();
    }
    if (!_inited) {
      return;
    }
    _updateTextSelectionOverlayVisibilities();
    _buildHandles(context);
  }

  @override
  void hideHandle() {
    _handlesVisible = false;
    _handleCollapsed = null;
    if (_handles != null) {
      _handles![0].remove();
      _handles![1].remove();
      _handles = null;
    }
  }

  /// Rebuilds the targets [_buildHandles] placed: each shown handle's
  /// [_handleInteractiveRectOf], anchored where [_CodeFieldRender] paints
  /// its leader layer.
  @override
  bool handleTargetContains(Offset globalPosition) {
    final bool? collapsed = _handleCollapsed;
    final _CodeFieldRender? render = this.render;
    if (_handles == null || collapsed == null || render == null) {
      return false;
    }
    if (_effectiveStartHandleVisibility.value) {
      final TextSelectionHandleType type = collapsed
          ? (kIsIOS
              ? TextSelectionHandleType.right
              : TextSelectionHandleType.collapsed)
          : TextSelectionHandleType.left;
      if (_handleTargetOf(render, controller.selection.start, type)
              ?.contains(globalPosition) ??
          false) {
        return true;
      }
    }
    if (!collapsed && _effectiveEndHandleVisibility.value) {
      return _handleTargetOf(render, controller.selection.end,
                  TextSelectionHandleType.right)
              ?.contains(globalPosition) ??
          false;
    }
    return false;
  }

  Rect? _handleTargetOf(_CodeFieldRender render, CodeLinePosition position,
      TextSelectionHandleType type) {
    final Offset? offset = render.calculateTextPositionViewportOffset(position);
    if (offset == null) {
      return null;
    }
    final double lineHeight = render.lineHeightOfLine(position.index);
    final Offset anchor = render.localToGlobal(Offset(
      clampDouble(offset.dx, 0.0, render.size.width),
      clampDouble(offset.dy, 0.0, render.size.height) + lineHeight,
    ));
    return _handleInteractiveRectOf(
            _handleRectOf(selectionControls, type, lineHeight))
        .shift(anchor);
  }

  @override
  bool get isToolbarShown => _toolbarShown;

  @override
  void hideToolbar() {
    _toolbarShown = false;
    _toolbarHiddenByScroll = false;
    onHideToolbar();
  }

  @override
  void hideToolbarForScroll() {
    final bool wasShown = _toolbarShown;
    hideToolbar();
    _toolbarHiddenByScroll = wasShown;
  }

  /// Only for a selection: a caret's toolbar (Paste) was for the spot that
  /// was tapped, and a selection scrolled wholly out of view has nothing
  /// on screen to anchor to — the platform text fields behave the same.
  @override
  void restoreToolbarAfterScroll(BuildContext context) {
    if (!_toolbarHiddenByScroll) {
      return;
    }
    _toolbarHiddenByScroll = false;
    final Offset? position = _toolbarPosition;
    if (position == null ||
        controller.selection.isCollapsed ||
        !(_startInViewport?.value == true || _endInViewport?.value == true)) {
      return;
    }
    showToolbar(context, position);
  }

  /// Shows the toolbar again with anchors measured from the current
  /// selection, for a toolbar action that changed it ("Select all")
  /// without dismissing the toolbar.
  void refreshToolbar(BuildContext context) {
    final Offset? position = _toolbarPosition;
    if (position == null) {
      return;
    }
    showToolbar(context, position);
  }

  @override
  void showToolbar(BuildContext context, Offset globalPosition) {
    final _CodeFieldRender? render = this.render;
    if (render == null) {
      return;
    }
    _toolbarShown = true;
    _toolbarHiddenByScroll = false;
    _toolbarPosition = globalPosition;
    globalPosition = _clampPosition(globalPosition);
    final Rect editingRegion = _regionOf(render);
    _toolbarRegion = editingRegion;
    final CodeLineSelection selection = controller.selection;
    final TextSelectionToolbarAnchors anchors;
    if (selection.isCollapsed) {
      final Offset caret = render.calculateTextPositionScreenOffset(
            selection.start,
            false,
          ) ??
          globalPosition;
      // A wrapped paragraph the keyboard cut through can leave the caret's
      // row below the field's bottom; the toolbar stays inside the field.
      anchors = TextSelectionToolbarAnchors(
        primaryAnchor: Offset(
          caret.dx,
          caret.dy.clamp(editingRegion.top, editingRegion.bottom),
        ),
      );
    } else {
      Offset startPosition = render.calculateTextPositionScreenOffset(
            selection.start,
            false,
          ) ??
          editingRegion.topLeft;
      Offset endPosition =
          render.calculateTextPositionScreenOffset(selection.end, true) ??
              editingRegion.bottomRight;
      if (startPosition.dy < editingRegion.top) {
        startPosition = Offset(startPosition.dx, editingRegion.top);
      }
      // A field the keyboard shrank can leave the start below its bottom;
      // the toolbar then waits at the bottom edge, never over the bar.
      if (startPosition.dy > editingRegion.bottom) {
        startPosition = Offset(startPosition.dx, editingRegion.bottom);
      }
      if (endPosition.dy > editingRegion.bottom) {
        endPosition = Offset(endPosition.dx, editingRegion.bottom);
      }
      if (startPosition.dy <= editingRegion.top + lineHeight &&
          endPosition.dy >= editingRegion.bottom - lineHeight) {
        anchors = TextSelectionToolbarAnchors(primaryAnchor: globalPosition);
      } else {
        // Above the start whenever the toolbar fits there, whichever end
        // the finger is on: below the end it covers the next lines, and
        // near the bottom of the field the bar docked under it. When it
        // must go below, the anchor is held high enough that the whole
        // toolbar stays inside the field.
        final double belowLimit = max(
          editingRegion.top,
          editingRegion.bottom - _kToolbarExtentBelow,
        );
        anchors = TextSelectionToolbarAnchors(
          primaryAnchor: startPosition,
          secondaryAnchor: endPosition.dy > belowLimit
              ? Offset(endPosition.dx, belowLimit)
              : endPosition,
        );
      }
    }
    onShowToolbar(context, anchors, editingRegion);
  }

  Rect _regionOf(_CodeFieldRender render) => Rect.fromPoints(
        render.localToGlobal(Offset.zero),
        render.localToGlobal(render.size.bottomRight(Offset.zero)),
      );

  /// The keyboard rising or falling re-pads the page under a shown
  /// toolbar, and its anchors and the clamp that keeps it off the docked
  /// bar were measured against the old field: they are measured again
  /// once the frame with the new insets has laid out.
  @override
  void didChangeMetrics() {
    if (!_toolbarShown || _reanchorScheduled) {
      return;
    }
    _reanchorScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reanchorScheduled = false;
      _reanchorToolbar();
    });
  }

  void _reanchorToolbar() {
    final Offset? position = _toolbarPosition;
    final _CodeFieldRender? render = this.render;
    if (!_toolbarShown ||
        position == null ||
        render == null ||
        !render.attached ||
        !render.hasSize ||
        _regionOf(render) == _toolbarRegion) {
      return;
    }
    showToolbar(_context, position);
  }

  void init() {
    final _CodeFieldRender? render = this.render;
    if (render == null) {
      return;
    }
    _inited = true;
    _startInViewport = render.selectionStartInViewport;
    _endInViewport = render.selectionEndInViewport;
    _startInViewport!.addListener(_updateTextSelectionOverlayVisibilities);
    _endInViewport!.addListener(_updateTextSelectionOverlayVisibilities);
  }

  @override
  void dispose() {
    _startHandleDragging = false;
    _endHandleDragging = false;
    hideHandle();
    WidgetsBinding.instance.removeObserver(this);
    controller.removeListener(_updateTextSelectionHandle);
    _startInViewport?.removeListener(_updateTextSelectionOverlayVisibilities);
    _endInViewport?.removeListener(_updateTextSelectionOverlayVisibilities);
    _startInViewport = null;
    _endInViewport = null;
    _inited = false;
    _effectiveStartHandleVisibility.dispose();
    _effectiveEndHandleVisibility.dispose();
  }

  double get lineHeight => render?.lineHeight ?? 0;

  /// Line height at [position]'s line, so handles sit and size against
  /// their own (possibly scaled) line instead of the base height.
  double _lineHeightAt(CodeLinePosition position) =>
      render?.lineHeightOfLine(position.index) ?? 0;

  bool get attached => render?.attached ?? false;

  _CodeFieldRender? get render {
    final RenderObject? renderObject =
        editorKey.currentContext?.findRenderObject();
    return renderObject is _CodeFieldRender ? renderObject : null;
  }

  void _updateTextSelectionHandle() {
    if (!_handlesVisible) {
      return;
    }
    if (!focusNode.hasFocus) {
      return;
    }
    showHandle(_context);
  }

  void _updateTextSelectionOverlayVisibilities() {
    final _CodeFieldRender? render = this.render;
    if (render == null) {
      return;
    }
    _effectiveStartHandleVisibility.value =
        _handlesVisible && render.selectionStartInViewport.value;
    _effectiveEndHandleVisibility.value =
        _handlesVisible && render.selectionEndInViewport.value;
  }

  void _buildHandles(BuildContext context) {
    final bool isCollapsed = controller.selection.isCollapsed;
    if (_handleCollapsed == isCollapsed) {
      // The selection may have moved to a line with a different height
      // (scaled markdown headers) — refresh the handle geometry.
      _handles?[0].markNeedsBuild();
      _handles?[1].markNeedsBuild();
      return;
    }
    _handleCollapsed = isCollapsed;
    if (_handles != null) {
      _handles![0].remove();
      _handles![1].remove();
      _handles = null;
    }
    _handles = <OverlayEntry>[
      OverlayEntry(
        builder: (context) {
          return _buildStartHandle(
            context,
            isCollapsed
                ? TextSelectionHandleType.collapsed
                : TextSelectionHandleType.left,
          );
        },
      ),
      OverlayEntry(
        builder: (context) {
          return _buildEndHandle(
            context,
            isCollapsed
                ? TextSelectionHandleType.collapsed
                : TextSelectionHandleType.right,
          );
        },
      ),
    ];
    Overlay.of(context, rootOverlay: true).insertAll(_handles!);
  }

  Widget _buildStartHandle(BuildContext context, TextSelectionHandleType type) {
    if (kIsIOS && type == TextSelectionHandleType.collapsed) {
      type = TextSelectionHandleType.right;
    }
    return CodeEditorTapRegion(
      child: ExcludeSemantics(
        child: _SelectionHandleOverlay(
          type: type,
          handleLayerLink: startHandleLayerLink,
          onSelectionHandleTapped: () {
            final Offset? position = render?.calculateTextPositionScreenOffset(
              controller.selection.start,
              false,
            );
            if (position == null) {
              return;
            }
            showToolbar(_context, position);
          },
          onSelectionHandleDragStart: _handleStartHandleDragStart,
          onSelectionHandleDragUpdate: (details) {
            _handleStartHandleDragUpdate(details.globalPosition);
          },
          onSelectionHandleDragEnd: _handleStartHandleDragEnd,
          onSelectionHandleDragCancel: () {
            _startHandleDragging = false;
          },
          selectionControls: selectionControls,
          visibility: _effectiveStartHandleVisibility,
          preferredLineHeight: _lineHeightAt(controller.selection.start),
        ),
      ),
    );
  }

  Widget _buildEndHandle(BuildContext context, TextSelectionHandleType type) {
    final Widget handle;
    if (type == TextSelectionHandleType.collapsed) {
      // Hide the second handle when collapsed.
      handle = const SizedBox.shrink();
    } else {
      handle = _SelectionHandleOverlay(
        type: type,
        handleLayerLink: endHandleLayerLink,
        onSelectionHandleTapped: () {
          final Offset? position = render?.calculateTextPositionScreenOffset(
            controller.selection.end,
            false,
          );
          if (position == null) {
            return;
          }
          showToolbar(_context, position);
        },
        onSelectionHandleDragStart: _handleEndHandleDragStart,
        onSelectionHandleDragUpdate: (details) {
          _handleEndHandleDragUpdate(details.globalPosition);
        },
        onSelectionHandleDragEnd: _handleEndHandleDragEnd,
        onSelectionHandleDragCancel: () {
          _endHandleDragging = false;
        },
        selectionControls: selectionControls,
        visibility: _effectiveEndHandleVisibility,
        preferredLineHeight: _lineHeightAt(controller.selection.end),
      );
    }
    return CodeEditorTapRegion(child: ExcludeSemantics(child: handle));
  }

  void _handleStartHandleDragStart(DragStartDetails details) {
    _startHandleDragging = true;
    _startHandleDragLastPosition = details.globalPosition;
    _startHandleDragPosition = details.globalPosition.dy;
    final _CodeFieldRender? render = this.render;
    if (render == null) {
      return;
    }
    final Offset startPoint = render.localToGlobal(
      render.calculateTextPositionViewportOffset(
        controller.selection.start,
      )!,
    );
    final double centerOfLine = startPoint.dy +
        render.lineHeightOfLine(controller.selection.start.index) / 2;
    _startHandleDragPositionToCenterOfLine =
        centerOfLine - _startHandleDragPosition;
    toolbarVisibility.value = false;
    _autoScrollWhenStartHandleDragging();
  }

  void _handleStartHandleDragUpdate(Offset offset) {
    final _CodeFieldRender? render = this.render;
    if (render == null || !render.attached) {
      return;
    }
    _startHandleDragPosition = _getHandleDy(
      render,
      offset.dy,
      _startHandleDragPosition,
    );
    _startHandleDragLastPosition = offset;
    final Offset adjustedOffset = render.globalToLocal(
      Offset(
        offset.dx,
        _startHandleDragPosition + _startHandleDragPositionToCenterOfLine,
      ),
    );
    final CodeLinePosition? position = render.calculateTextPosition(
      adjustedOffset,
    );
    if (position == null) {
      return;
    }
    final CodeLineSelection newSelection;
    if (controller.selection.isCollapsed) {
      newSelection = CodeLineSelection.fromPosition(position: position);
      if (controller.selection != newSelection) {
        HapticFeedback.selectionClick();
      }
      controller.selection = newSelection;
      return;
    }
    if (kIsAndroid) {
      newSelection = CodeLineSelection(
        baseIndex: position.index,
        baseOffset: position.offset,
        baseAffinity: position.affinity,
        extentIndex: controller.selection.endIndex,
        extentOffset: controller.selection.endOffset,
        extentAffinity: controller.selection.end.affinity,
      );
      if (position.index >= controller.selection.endIndex &&
          position.offset >= controller.selection.endOffset) {
        // Don't allow order swapping.
        return;
      }
      if (controller.selection != newSelection) {
        HapticFeedback.selectionClick();
      }
    } else {
      newSelection = CodeLineSelection(
        baseIndex: controller.selection.endIndex,
        baseOffset: controller.selection.endOffset,
        baseAffinity: controller.selection.end.affinity,
        extentIndex: position.index,
        extentOffset: position.offset,
        extentAffinity: position.affinity,
      );
      if (newSelection.extentIndex >= controller.selection.endIndex &&
          newSelection.extentOffset >= controller.selection.endOffset) {
        // Don't allow order swapping.
        return;
      }
    }
    controller.selection = newSelection;
  }

  void _handleStartHandleDragEnd(DragEndDetails details) {
    _startHandleDragging = false;
    toolbarVisibility.value = true;
    showToolbar(_context, _startHandleDragLastPosition);
  }

  void _handleEndHandleDragStart(DragStartDetails details) {
    // This adjusts for the fact that the selection handles may not
    // perfectly cover the TextPosition that they correspond to.
    _endHandleDragging = true;
    _endHandleDragPosition = details.globalPosition.dy;
    _endHandleDragLastPosition = details.globalPosition;
    final _CodeFieldRender? render = this.render;
    if (render == null) {
      return;
    }
    final Offset endPoint = render.localToGlobal(
      render.calculateTextPositionViewportOffset(
        controller.selection.end,
      )!,
    );
    final double centerOfLine = endPoint.dy +
        render.lineHeightOfLine(controller.selection.end.index) / 2;
    _endHandleDragPositionToCenterOfLine =
        centerOfLine - _endHandleDragPosition;
    toolbarVisibility.value = false;
    _autoScrollWhenEndHandleDragging();
  }

  void _handleEndHandleDragUpdate(Offset offset) {
    final _CodeFieldRender? render = this.render;
    if (render == null || !render.attached) {
      return;
    }
    _endHandleDragPosition = _getHandleDy(
      render,
      offset.dy,
      _endHandleDragPosition,
    );
    _endHandleDragLastPosition = offset;
    final Offset adjustedOffset = render.globalToLocal(
      Offset(
        offset.dx,
        _endHandleDragPosition + _endHandleDragPositionToCenterOfLine,
      ),
    );
    final CodeLinePosition? position = render.calculateTextPosition(
      adjustedOffset,
    );
    if (position == null) {
      return;
    }
    final CodeLineSelection newSelection;
    if (controller.selection.isCollapsed) {
      newSelection = CodeLineSelection.fromPosition(position: position);
      if (controller.selection != newSelection) {
        HapticFeedback.selectionClick();
      }
      controller.selection = newSelection;
      return;
    }

    if (kIsAndroid) {
      newSelection = CodeLineSelection(
        baseIndex: controller.selection.baseIndex,
        baseOffset: controller.selection.baseOffset,
        baseAffinity: controller.selection.baseAffinity,
        extentIndex: position.index,
        extentOffset: position.offset,
        extentAffinity: position.affinity,
      );
      if (newSelection.baseIndex >= newSelection.extentIndex &&
          newSelection.baseOffset >= newSelection.extentOffset) {
        // Don't allow order swapping.
        return;
      }
      if (controller.selection != newSelection) {
        HapticFeedback.selectionClick();
      }
    } else {
      newSelection = CodeLineSelection(
        extentIndex: position.index,
        extentOffset: position.offset,
        extentAffinity: position.affinity,
        baseIndex: controller.selection.startIndex,
        baseOffset: controller.selection.startOffset,
        baseAffinity: controller.selection.start.affinity,
      );
      if (position.index <= controller.selection.startIndex &&
          position.offset <= controller.selection.startOffset) {
        // Don't allow order swapping.
        return;
      }
    }
    controller.selection = newSelection;
  }

  void _handleEndHandleDragEnd(DragEndDetails details) {
    _endHandleDragging = false;
    toolbarVisibility.value = true;
    showToolbar(_context, _endHandleDragLastPosition);
  }

  void _autoScrollWhenStartHandleDragging() {
    Future.delayed(const Duration(milliseconds: 100), (() {
      if (!_startHandleDragging) {
        return;
      }
      final _CodeFieldRender? render = this.render;
      if (render != null) {
        render.autoScrollWhenDragging(_startHandleDragLastPosition);
        _handleStartHandleDragUpdate(_startHandleDragLastPosition);
      }
      _autoScrollWhenStartHandleDragging();
    }));
  }

  void _autoScrollWhenEndHandleDragging() {
    Future.delayed(const Duration(milliseconds: 100), (() {
      if (!_endHandleDragging) {
        return;
      }
      final _CodeFieldRender? render = this.render;
      if (render != null) {
        render.autoScrollWhenDragging(_endHandleDragLastPosition);
        _handleEndHandleDragUpdate(_endHandleDragLastPosition);
      }
      _autoScrollWhenEndHandleDragging();
    }));
  }

  /// Given a handle position and drag position, returns the position of handle
  /// after the drag.
  ///
  /// The handle jumps instantly between lines when the drag reaches a full
  /// line's height away from the original handle position. In other words, the
  /// line jump happens when the contact point would be located at the same
  /// place on the handle at the new line as when the gesture started.
  double _getHandleDy(
    _CodeFieldRender render,
    double dragDy,
    double handleDy,
  ) {
    final double distanceDragged = dragDy - handleDy;
    final int dragDirection = distanceDragged < 0.0 ? -1 : 1;
    final int linesDragged =
        dragDirection * (distanceDragged.abs() / render.lineHeight).floor();
    return handleDy + linesDragged * render.lineHeight;
  }

  Offset _clampPosition(Offset position) {
    final RenderBox box = _context.findRenderObject() as RenderBox;
    final Offset offset = box.globalToLocal(position);
    return box.localToGlobal(
      Offset(
        min(max(0, offset.dx), box.size.width),
        min(max(0, offset.dy), box.size.height),
      ),
    );
  }
}

/// A handle's painted rect relative to its anchor, the bottom of its line.
Rect _handleRectOf(TextSelectionControls controls, TextSelectionHandleType type,
    double lineHeight) {
  final Offset handleAnchor = controls.getHandleAnchor(type, lineHeight);
  final Size handleSize = controls.getHandleSize(lineHeight);
  return Rect.fromLTWH(
    -handleAnchor.dx,
    -handleAnchor.dy,
    handleSize.width,
    handleSize.height,
  );
}

/// The rect a handle's pan recognizer listens on: [handleRect] grown to a
/// touch target. One function for the overlay and for the line swipe that
/// stands aside inside it, so the two can never disagree.
Rect _handleInteractiveRectOf(Rect handleRect) {
  // Make sure the GestureDetector is big enough to be easily interactive.
  return handleRect.expandToInclude(
    Rect.fromCircle(
      center: handleRect.center,
      radius: kMinInteractiveDimension / 2,
    ),
  );
}

class _SelectionHandleOverlay extends StatefulWidget {
  /// Create selection overlay.
  const _SelectionHandleOverlay({
    required this.type,
    required this.handleLayerLink,
    this.onSelectionHandleTapped,
    this.onSelectionHandleDragStart,
    this.onSelectionHandleDragUpdate,
    this.onSelectionHandleDragEnd,
    this.onSelectionHandleDragCancel,
    required this.selectionControls,
    this.visibility,
    required this.preferredLineHeight,
  });

  final LayerLink handleLayerLink;
  final VoidCallback? onSelectionHandleTapped;
  final ValueChanged<DragStartDetails>? onSelectionHandleDragStart;
  final ValueChanged<DragUpdateDetails>? onSelectionHandleDragUpdate;
  final ValueChanged<DragEndDetails>? onSelectionHandleDragEnd;
  final VoidCallback? onSelectionHandleDragCancel;
  final TextSelectionControls selectionControls;
  final ValueListenable<bool>? visibility;
  final double preferredLineHeight;
  final TextSelectionHandleType type;

  @override
  State<_SelectionHandleOverlay> createState() =>
      _SelectionHandleOverlayState();
}

class _SelectionHandleOverlayState extends State<_SelectionHandleOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  Animation<double> get _opacity => _controller.view;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: SelectionOverlay.fadeDuration,
      vsync: this,
    );

    _handleVisibilityChanged();
    widget.visibility?.addListener(_handleVisibilityChanged);
  }

  void _handleVisibilityChanged() {
    if (widget.visibility?.value ?? true) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void didUpdateWidget(_SelectionHandleOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    oldWidget.visibility?.removeListener(_handleVisibilityChanged);
    _handleVisibilityChanged();
    widget.visibility?.addListener(_handleVisibilityChanged);
  }

  @override
  void dispose() {
    widget.visibility?.removeListener(_handleVisibilityChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Rect handleRect = _handleRectOf(
      widget.selectionControls,
      widget.type,
      widget.preferredLineHeight,
    );
    final Rect interactiveRect = _handleInteractiveRectOf(handleRect);
    final RelativeRect padding = RelativeRect.fromLTRB(
      max((interactiveRect.width - handleRect.width) / 2, 0),
      max((interactiveRect.height - handleRect.height) / 2, 0),
      max((interactiveRect.width - handleRect.width) / 2, 0),
      max((interactiveRect.height - handleRect.height) / 2, 0),
    );

    return CompositedTransformFollower(
      link: widget.handleLayerLink,
      offset: interactiveRect.topLeft,
      showWhenUnlinked: false,
      child: FadeTransition(
        opacity: _opacity,
        child: Container(
          alignment: Alignment.topLeft,
          width: interactiveRect.width,
          height: interactiveRect.height,
          child: RawGestureDetector(
            behavior: HitTestBehavior.translucent,
            gestures: <Type, GestureRecognizerFactory>{
              PanGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
                () => PanGestureRecognizer(
                  debugOwner: this,
                  // Mouse events select the text and do not drag the cursor.
                  supportedDevices: <PointerDeviceKind>{
                    PointerDeviceKind.touch,
                    PointerDeviceKind.stylus,
                    PointerDeviceKind.unknown,
                  },
                ),
                (PanGestureRecognizer instance) {
                  instance
                    ..dragStartBehavior = DragStartBehavior.start
                    ..onStart = widget.onSelectionHandleDragStart
                    ..onUpdate = widget.onSelectionHandleDragUpdate
                    ..onCancel = widget.onSelectionHandleDragCancel
                    ..onEnd = widget.onSelectionHandleDragEnd;
                },
              ),
            },
            child: Padding(
              padding: EdgeInsets.only(
                left: padding.left,
                top: padding.top,
                right: padding.right,
                bottom: padding.bottom,
              ),
              child: widget.selectionControls.buildHandle(
                context,
                widget.type,
                widget.preferredLineHeight,
                widget.onSelectionHandleTapped,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MobileSelectionToolbarController
    implements MobileSelectionToolbarController {
  final ToolbarMenuBuilder builder;
  OverlayEntry? _entry;
  // What the shown entry builds: a show while it is up swaps this and
  // rebuilds in place, so a re-anchor does not replay the fade-in.
  WidgetBuilder? _content;

  _MobileSelectionToolbarController({required this.builder});

  @override
  void hide(BuildContext context) {
    _entry?.remove();
    _entry = null;
    _content = null;
  }

  @override
  void show({
    required BuildContext context,
    required CodeLineEditingController controller,
    required TextSelectionToolbarAnchors anchors,
    Rect? renderRect,
    required LayerLink layerLink,
    required ValueNotifier<bool> visibility,
    VoidCallback? onRefresh,
    VoidCallback? onDismiss,
  }) {
    final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) {
      hide(context);
      return;
    }
    _content = (_) => _SelectionToolbarWrapper(
        visibility: visibility,
        layerLink: layerLink,
        offset: renderRect == null ? null : -renderRect.topLeft,
        child: builder(
          context: context,
          anchors: anchors,
          controller: controller,
          onDismiss: onDismiss ??
              () {
                hide(context);
              },
          onRefresh: onRefresh ??
              () {
                show(
                  context: context,
                  controller: controller,
                  anchors: anchors,
                  renderRect: renderRect,
                  layerLink: layerLink,
                  visibility: visibility,
                  onDismiss: onDismiss,
                );
              },
        ),
      );
    final OverlayEntry? shown = _entry;
    if (shown != null && shown.mounted) {
      shown.markNeedsBuild();
      return;
    }
    _entry?.remove();
    final OverlayEntry entry = OverlayEntry(
      builder: (BuildContext context) =>
          _content?.call(context) ?? const SizedBox.shrink(),
    );
    overlay.insert(entry);
    _entry = entry;
  }
}

// TODO(justinmc): Currently this fades in but not out on all platforms. It
// should follow the correct fading behavior for the current platform, then be
// made public and de-duplicated with widgets/selectable_region.dart.
// https://github.com/flutter/flutter/issues/107732
// Wrap the given child in the widgets common to both contextMenuBuilder and
// TextSelectionControls.buildToolbar.
class _SelectionToolbarWrapper extends StatefulWidget {
  const _SelectionToolbarWrapper({
    this.visibility,
    required this.layerLink,
    required this.offset,
    required this.child,
  });

  final Widget child;

  /// Where the overlay's origin lies from the field [layerLink] leads;
  /// null places [child] in the overlay itself, following nothing.
  final Offset? offset;
  final LayerLink layerLink;
  final ValueListenable<bool>? visibility;

  @override
  State<_SelectionToolbarWrapper> createState() =>
      _SelectionToolbarWrapperState();
}

class _SelectionToolbarWrapperState extends State<_SelectionToolbarWrapper>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  Animation<double> get _opacity => _controller.view;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: SelectionOverlay.fadeDuration,
      vsync: this,
    );

    _toolbarVisibilityChanged();
    widget.visibility?.addListener(_toolbarVisibilityChanged);
  }

  @override
  void didUpdateWidget(_SelectionToolbarWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visibility == widget.visibility) {
      return;
    }
    oldWidget.visibility?.removeListener(_toolbarVisibilityChanged);
    _toolbarVisibilityChanged();
    widget.visibility?.addListener(_toolbarVisibilityChanged);
  }

  @override
  void dispose() {
    widget.visibility?.removeListener(_toolbarVisibilityChanged);
    _controller.dispose();
    super.dispose();
  }

  void _toolbarVisibilityChanged() {
    if (widget.visibility?.value ?? true) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final Offset? offset = widget.offset;
    return CodeEditorTapRegion(
      child: Directionality(
        textDirection: Directionality.of(this.context),
        child: FadeTransition(
          opacity: _opacity,
          child: offset == null
              ? widget.child
              : CompositedTransformFollower(
                  link: widget.layerLink,
                  showWhenUnlinked: false,
                  offset: offset,
                  child: widget.child,
                ),
        ),
      ),
    );
  }
}
