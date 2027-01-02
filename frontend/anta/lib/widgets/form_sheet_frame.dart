import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/form_metrics.dart';
import '../core/mac_layout.dart';
import '../services/quit_guard.dart';

export 'form_sheet_presenter.dart';

/// The form sheet's shell — the event editor's, and every form sheet after
/// it (`docs/calendar-language-tier-1-roadmap.md`, D15): the ground and the
/// top radius, the dirty guard's one entry point, and the sheet's own drag.
/// Hoisted out of the editor so the next sheet with typed text does not grow
/// a copy of this chrome.
///
/// A form sheet owns its drag because a bottom sheet route's own drag pops
/// the route without consulting `PopScope`: the route opens with
/// `enableDrag: false` (`FormSheetKind.form`) and the handle and header
/// ([chrome]) are the drag surface here. The sheet follows the finger; a
/// fling past [FormMetrics.sheetDismissVelocity] or a drag past
/// [FormMetrics.sheetDismissFraction] of the sheet's height dismisses —
/// straight through [onDismiss] while [isClean], else
/// after a snap back through [onLeave], the same guard that ✕, back, the
/// system back gesture and the barrier reach through the `PopScope` — and
/// anything shorter snaps back over [FormMetrics.sheetSnapBackDuration].
///
/// In the Mac's panel there is no drag, ⌘↩ invokes [primaryAction], and ⌘Q
/// waits for [onLeave] unless the form [isClean].
class FormSheetFrame extends StatefulWidget {
  /// The drag surface: a `FormSheetHandle` over a `FormSheetHeader`.
  final Widget chrome;

  /// What follows the chrome in the sheet's column — the `Expanded` scroll
  /// view and any fixed footer, a docked bar included — laid out as the
  /// column's remaining children rather than nested, so a footer sits under
  /// the scroll view exactly as it did before the hoist.
  final List<Widget> body;

  /// Asked to leave: ✕, back, the system back gesture, the barrier and a
  /// dismissing drag on a dirty form. It owns the guard and its own
  /// re-entrancy latch; the frame only awaits it, and a drag that ends while
  /// it is in flight snaps back instead of asking again.
  final Future<void> Function() onLeave;

  /// Whether a dismissing drag may pop without asking.
  final bool Function() isClean;

  /// Pops the route with its "cancelled" result — the clean drag's exit.
  final VoidCallback onDismiss;

  /// The action the header's Save calls, or null while Save is held — asked
  /// for at the keystroke rather than handed over, because most forms let
  /// Save follow the name's controller without a rebuild of the frame. A
  /// frame whose header confirms nothing leaves it out.
  final ValueGetter<VoidCallback?>? primaryAction;

  /// [MainAxisSize.min] makes the sheet as tall as its content under the box
  /// the route gives it, with a `Flexible` scroll view in [body]: a guarded
  /// form of a handful of rows (the category editor) still needs the drag
  /// that asks before a draft is lost, but the fixed form-sheet height would
  /// leave most of it empty. The default fills the box, which a sheet with a
  /// docked bar needs to keep the bar on the bottom edge.
  final MainAxisSize mainAxisSize;

  const FormSheetFrame({
    super.key,
    required this.chrome,
    required this.body,
    required this.onLeave,
    required this.isClean,
    required this.onDismiss,
    this.primaryAction,
    this.mainAxisSize = MainAxisSize.max,
  });

  @override
  State<FormSheetFrame> createState() => _FormSheetFrameState();
}

class _FormSheetFrameState extends State<FormSheetFrame>
    with SingleTickerProviderStateMixin {
  /// The sheet's own box, which the dismiss threshold measures; before its
  /// first layout the fraction of the screen a form sheet takes stands in.
  final GlobalKey _sheetKey = GlobalKey();
  final ValueNotifier<double> _dragOffset = ValueNotifier<double>(0);
  late final AnimationController _snapBack;
  double _snapFrom = 0;
  bool _leaving = false;
  late final VoidCallback _releaseQuit;

  @override
  void initState() {
    super.initState();
    _releaseQuit = QuitGuard.instance.register(
      isGone: () => _isGone,
      isClean: () => widget.isClean(),
      isFrontmost: () => ModalRoute.of(context)?.isCurrent ?? true,
      close: () => widget.onDismiss(),
      ask: _askBeforeQuit,
    );
    _snapBack = AnimationController(
      vsync: this,
      duration: FormMetrics.sheetSnapBackDuration,
    )..addListener(_onSnapBackTick);
    if (MacLayout.active) {
      FocusManager.instance.addEarlyKeyEventHandler(_onKeyEvent);
    }
  }

  @override
  void dispose() {
    _releaseQuit();
    FocusManager.instance.removeEarlyKeyEventHandler(_onKeyEvent);
    _snapBack.dispose();
    _dragOffset.dispose();
    super.dispose();
  }

  static const List<SingleActivator> _primaryKeys = [
    SingleActivator(LogicalKeyboardKey.enter, meta: true),
    SingleActivator(LogicalKeyboardKey.numpadEnter, meta: true),
  ];

  /// A handler of the focus manager and not a `Shortcuts` in the frame: with
  /// no field focused the keyboard belongs to the route, which sits above
  /// everything the frame could wrap.
  ///
  /// An early one, ahead of the focused field: the markdown editor binds ⌘↩
  /// to a new line and would keep it. For the same reason the key is taken
  /// also while Save is held, and so are its repeats, which never save, and a
  /// second press while the form plays out.
  KeyEventResult _onKeyEvent(KeyEvent event) {
    final pressed = _primaryKeys.any(
      (key) => key.accepts(event, HardwareKeyboard.instance),
    );
    if (!pressed) return KeyEventResult.ignored;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) {
      return _isGone ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) {
      if (widget.primaryAction?.call() case final action?) {
        _keepRepeatsOf(event.physicalKey);
        action();
      }
    }
    return KeyEventResult.handled;
  }

  /// Takes the repeats of the [key] that called the primary action until it is
  /// up, by a handler of its own: the form is gone before the first of them
  /// comes, and a note under it that has the keys again would take each for a
  /// new line.
  static void _keepRepeatsOf(PhysicalKeyboardKey key) {
    final focus = FocusManager.instance;
    KeyEventResult keep(KeyEvent event) {
      if (event.physicalKey != key) return KeyEventResult.ignored;
      if (event is KeyRepeatEvent) return KeyEventResult.handled;
      focus.removeEarlyKeyEventHandler(keep);
      return KeyEventResult.ignored;
    }

    focus.addEarlyKeyEventHandler(keep);
  }

  Future<void> _leave() async {
    _leaving = true;
    try {
      await widget.onLeave();
    } finally {
      _leaving = false;
    }
  }

  /// By the route and not by the mount alone, since a form that was popped
  /// stays mounted while it plays out.
  bool get _isGone => !mounted || ModalRoute.of(context)?.isActive == false;

  /// Puts the form's own question to a quit; the form gone by it is the yes.
  ///
  /// [FormSheetFrame.onLeave] does not say how it went, and a navigation that
  /// closes the question takes the form with it as a discard does. So the
  /// question is read as well, off the navigator that it has just opened on.
  Future<bool> _askBeforeQuit() async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final before = _topOf(navigator);
    final leaving = _leave();
    // Already gone, it had nothing to ask, and what is on top now lay below.
    final question = _isGone ? before : _topOf(navigator);
    await leaving;
    if (!identical(question, before) && await question?.popped != true) {
      return false;
    }
    return _isGone;
  }

  static Route<dynamic>? _topOf(NavigatorState navigator) {
    Route<dynamic>? top;
    navigator.popUntil((route) {
      top = route;
      return true;
    });
    return top;
  }

  void _onDragStart(DragStartDetails details) {
    _snapBack.stop();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    _dragOffset.value = math.max(0, _dragOffset.value + details.delta.dy);
  }

  void _onDragCancel() {
    _animateSnapBack();
  }

  Future<void> _onDragEnd(DragEndDetails details) async {
    if (_leaving) {
      await _animateSnapBack();
      return;
    }
    final velocity =
        details.primaryVelocity ?? details.velocity.pixelsPerSecond.dy;
    final height =
        _sheetKey.currentContext?.size?.height ??
        MediaQuery.sizeOf(context).height * FormMetrics.sheetHeightFactor;
    final dismiss =
        velocity > FormMetrics.sheetDismissVelocity ||
        _dragOffset.value > height * FormMetrics.sheetDismissFraction;
    if (!dismiss) {
      await _animateSnapBack();
      return;
    }
    if (widget.isClean()) {
      widget.onDismiss();
      return;
    }
    // The guard's dialog opens over a sheet at rest, not one hanging a
    // quarter of the way down the screen.
    await _animateSnapBack();
    if (!mounted) return;
    await _leave();
  }

  Future<void> _animateSnapBack() async {
    _snapFrom = _dragOffset.value;
    if (_snapFrom == 0) return;
    try {
      await _snapBack.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
  }

  void _onSnapBackTick() {
    final progress = Curves.easeOut.transform(_snapBack.value);
    _dragOffset.value = _snapFrom * (1 - progress);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _leave();
      },
      child: ValueListenableBuilder<double>(
        valueListenable: _dragOffset,
        builder: (context, offset, child) =>
            Transform.translate(offset: Offset(0, offset), child: child),
        child: Material(
          key: _sheetKey,
          color: colorScheme.pageGround,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(FormMetrics.sheetRadius),
            ),
          ),
          child: Column(
            mainAxisSize: widget.mainAxisSize,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Excluded from semantics: a gesture detector with vertical
              // drag callbacks otherwise announces them as scroll actions,
              // and with the header's title as the only label under it the
              // whole chrome read as one `Scroll "Edit event"` node on the
              // device — the title lost its own node, and the sheet claimed
              // to scroll. The drag is a pointer-only gesture; ✕ and back
              // are the accessible ways out.
              if (MacLayout.active)
                widget.chrome
              else
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onVerticalDragStart: _onDragStart,
                  onVerticalDragUpdate: _onDragUpdate,
                  onVerticalDragEnd: _onDragEnd,
                  onVerticalDragCancel: _onDragCancel,
                  child: widget.chrome,
                ),
              ...widget.body,
            ],
          ),
        ),
      ),
    );
  }
}

/// Re-reads the sheet's semantics geometry once a route above it — a name
/// dialog, a confirmation, a ⋮ menu — has finished leaving.
///
/// A content-tall sheet resizes on the answer while that route's barrier
/// still blocks the sheet's semantics, and Flutter 3.44's geometry pass skips
/// a blocked branch and never revisits it on unblocking: a node whose size
/// did not change keeps the transform from before the resize (the
/// overview's views sheet, 2026-10-13 — its ✕ reported a row below where it
/// was painted until the sheet closed, so TalkBack and a tap by id missed
/// it). Marking the subtree once on the route's dismissal makes the next
/// frame recompute every node's geometry against the painted layout.
class FormSheetSemanticsRefresh extends StatefulWidget {
  final Widget child;

  const FormSheetSemanticsRefresh({super.key, required this.child});

  @override
  State<FormSheetSemanticsRefresh> createState() =>
      _FormSheetSemanticsRefreshState();
}

class _FormSheetSemanticsRefreshState extends State<FormSheetSemanticsRefresh> {
  /// The sheet route's secondary animation, which tracks the route above.
  Animation<double>? _above;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final above = ModalRoute.of(context)?.secondaryAnimation;
    if (identical(above, _above)) return;
    _above?.removeStatusListener(_onAboveStatus);
    _above = above?..addStatusListener(_onAboveStatus);
  }

  @override
  void dispose() {
    _above?.removeStatusListener(_onAboveStatus);
    super.dispose();
  }

  void _onAboveStatus(AnimationStatus status) {
    if (status != AnimationStatus.dismissed || !mounted) return;
    final root = context.findRenderObject();
    if (root != null) _markSubtree(root);
  }

  static void _markSubtree(RenderObject node) {
    node.markNeedsSemanticsUpdate();
    node.visitChildren(_markSubtree);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
