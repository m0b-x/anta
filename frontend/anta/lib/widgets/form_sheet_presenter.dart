import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import '../constants/form_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';

/// What a sheet is on the phone: which route flags it opens with, and who
/// bounds its height. On the Mac every kind is the same panel, and the kind
/// only says whether the body fills it and whether it can be a popover.
///
/// The four `older` kinds are the chromes from before the UI language, kept
/// flag for flag: a sheet leaves them when its chrome moves to the language,
/// and nothing new takes one.
enum FormSheetKind {
  /// Content-tall under [FormMetrics.sheetHeightFactor], with the route's
  /// own drag and nothing to guard.
  subSheet,

  /// A [subSheet] at a fixed height: a body that fills it (a grid, a live
  /// search, a switch of views) would otherwise resize the sheet under the
  /// finger.
  filler,

  /// A `FormSheetFrame` with typed text, at the fixed height. The route's
  /// drag is off, because it pops past the guard, and its ground is clear,
  /// because the frame paints its own.
  form,

  /// A [form] of a handful of rows, content-tall as a [subSheet] is.
  contentForm,

  /// The theme's ground under a radius of its own; the body bounds itself.
  olderRounded,

  /// The theme's ground and shape, kept under the status bar.
  olderSafe,

  /// The theme's ground and shape, free to grow to the screen's height.
  olderTall,

  /// No flags at all, so Material's cap of 9/16 of the screen.
  olderPlain;

  bool get _fills => this == filler || this == form;

  /// Whether the sheet can stand beside what was clicked. One with typed text
  /// or a guard cannot: a click outside closes a popover without asking.
  bool get _takesAnchor => this == subSheet || this == filler;
}

/// Opens [builder]'s sheet the way the layout shows one: a bottom sheet with
/// [kind]'s flags on the phone, a [FormPanelRoute] over the dimmed window on
/// the Mac, or a popover beside [anchor].
///
/// The one place in the app that opens a bottom sheet, so that no surface
/// has to know which of the two it is in. The height is the presenter's too:
/// [builder] returns the sheet's content and never a box around it.
///
/// [anchor] is the context of the control that was clicked for the sheet. On
/// the Mac a [FormSheetKind.subSheet] or a [FormSheetKind.filler] with one
/// stands beside it, as a [FormPopoverRoute]; nothing else makes a popover,
/// and the phone knows no anchor.
Future<T?> showFormSheet<T>(
  BuildContext context, {
  required FormSheetKind kind,
  required WidgetBuilder builder,
  BuildContext? anchor,
}) {
  if (MacLayout.active) {
    final popover = anchor == null || !kind._takesAnchor
        ? null
        : _showPopover<T>(context, kind, anchor, builder);
    return popover ?? _showPanel<T>(context, kind, builder);
  }
  final ground = Theme.of(context).colorScheme.pageGround;
  return switch (kind) {
    FormSheetKind.subSheet || FormSheetKind.filler => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: ground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(FormMetrics.sheetRadius),
        ),
      ),
      builder: _boxed(kind, builder),
    ),
    FormSheetKind.form || FormSheetKind.contentForm => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: kind == FormSheetKind.contentForm,
      showDragHandle: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: _boxed(kind, builder),
    ),
    FormSheetKind.olderRounded => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(FormMetrics.olderSheetRadius),
        ),
      ),
      builder: builder,
    ),
    FormSheetKind.olderSafe => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: builder,
    ),
    FormSheetKind.olderTall => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      builder: builder,
    ),
    FormSheetKind.olderPlain => showModalBottomSheet<T>(
      context: context,
      builder: builder,
    ),
  };
}

/// [builder] in the box a language sheet has on the phone: the fixed height
/// of a kind that fills, the clamp of one as tall as its content.
WidgetBuilder _boxed(FormSheetKind kind, WidgetBuilder builder) {
  if (kind._fills) {
    return (context) => FractionallySizedBox(
      heightFactor: FormMetrics.sheetHeightFactor,
      child: builder(context),
    );
  }
  return (context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight:
          MediaQuery.sizeOf(context).height * FormMetrics.sheetHeightFactor,
    ),
    child: builder(context),
  );
}

Future<T?> _showPanel<T>(
  BuildContext context,
  FormSheetKind kind,
  WidgetBuilder builder,
) {
  // The root navigator, wherever the surface sits: a panel covers the
  // sidebar and every column, not the one it was opened from.
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    FormPanelRoute<T>(
      builder: builder,
      fills: kind._fills,
      barrierColor: Theme.of(
        context,
      ).colorScheme.scrim.withValues(alpha: ShellMetrics.panelScrimOpacity),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
    ),
  );
}

/// The Mac's stand-in for a bottom sheet: a card near the window's top, over
/// the dimmed window.
///
/// Esc and a click beside the card both reach the navigator's `maybePop`, so
/// a `FormSheetFrame`'s guard asks here exactly as it does on the phone.
class FormPanelRoute<T> extends PopupRoute<T> {
  FormPanelRoute({
    required this.builder,
    required this.fills,
    required this.barrierColor,
    required this.barrierLabel,
    required this.capturedThemes,
  });

  final WidgetBuilder builder;

  /// Whether the card takes its full height whatever [builder] returns.
  final bool fills;

  /// The opener's themes, which the root navigator sits above.
  final CapturedThemes capturedThemes;

  @override
  final Color barrierColor;

  @override
  final String barrierLabel;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => ShellMetrics.panelFade;

  /// Names the barrier. An identifier makes a container, and a barrier hides
  /// what is behind it from a screen reader only as far as the nearest one,
  /// so the window is blocked again from outside.
  @override
  Widget buildModalBarrier() => BlockSemantics(
    child: Semantics(
      identifier: SemanticsIds.panelBarrier,
      child: super.buildModalBarrier(),
    ),
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final maxHeight = math.max(
      0.0,
      MediaQuery.sizeOf(context).height - ShellMetrics.panelWindowMargin,
    );
    final panel = Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: ShellMetrics.panelTop),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: ShellMetrics.panelWidth,
            maxWidth: ShellMetrics.panelWidth,
            minHeight: fills ? maxHeight : 0,
            maxHeight: maxHeight,
          ),
          child: Semantics(
            identifier: SemanticsIds.panel,
            scopesRoute: true,
            explicitChildNodes: true,
            // The ground is the opener's theme's, as the content is, and this
            // method's context sits above the captured themes.
            child: Builder(
              builder: (context) {
                final colors = Theme.of(context).colorScheme;
                return Material(
                  color: colors.pageGround,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      ShellMetrics.panelRadius,
                    ),
                    side: BorderSide(
                      color: colors.outlineVariant,
                      width: ShellMetrics.panelEdge,
                    ),
                  ),
                  child: Builder(builder: builder),
                );
              },
            ),
          ),
        ),
      ),
    );
    // The card stands clear of the window's edges, so what the title bar
    // takes from the top is no inset of the card's.
    return capturedThemes.wrap(
      MediaQuery.removeViewPadding(
        context: context,
        removeTop: true,
        child: panel,
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(opacity: animation, child: child);
}

/// Null where the sheet has to be a panel after all: one popover is open at a
/// time, and an anchor that is gone, and was never stood beside, has no place.
Future<T?>? _showPopover<T>(
  BuildContext context,
  FormSheetKind kind,
  BuildContext anchor,
  WidgetBuilder builder,
) {
  if (FormPopoverRoute._isAnyOpen) return null;
  final navigator = Navigator.of(context, rootNavigator: true);
  final place = _AnchorPlace.of(anchor, navigator);
  if (place == null) return null;
  return navigator.push(
    FormPopoverRoute<T>._(
      builder: builder,
      fills: kind._fills,
      anchor: place,
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : ShellMetrics.panelFade,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
    ),
  );
}

/// Where a popover of [size] stands in a [window], for what was clicked at
/// [anchor]: after it, before it where that side has no room, and where
/// neither has, on the side with more of it, over a part of the anchor. An
/// anchor that lies outside the window counts as moved into it.
///
/// [top] is where the open popover already stands: a content that grows leaves
/// the header under the pointer and moves the bottom, until that is at the
/// window's margin.
@visibleForTesting
Rect placeFormPopover({
  required Size window,
  required Rect anchor,
  required Size size,
  double? top,
}) {
  const gap = ShellMetrics.popoverGap;
  const margin = ShellMetrics.popoverWindowMargin;
  final beside = _movedInto(anchor, window);
  final after = beside.right + gap;
  final before = beside.left - gap - size.width;
  // Where the start edge is furthest in with the popover whole in the window.
  final last = window.width - margin - size.width;
  final double left;
  if (after <= last) {
    left = after;
  } else if (before >= margin) {
    left = before;
  } else {
    left = window.width - beside.right >= beside.left ? last : margin;
  }
  final high = math.min(
    top ?? beside.top - ShellMetrics.popoverAnchorLift,
    window.height - margin - size.height,
  );
  // On whole pixels, which a cell of the grid is not: the line round the card
  // would be drawn over two.
  return Offset(
        math.max(margin, left).roundToDouble(),
        math.max(margin, high).roundToDouble(),
      ) &
      size;
}

Rect _movedInto(Rect rect, Size window) => rect.translate(
  math.max(0.0, math.min(rect.left, window.width - rect.width)) - rect.left,
  math.max(0.0, math.min(rect.top, window.height - rect.height)) - rect.top,
);

/// A control a popover can stand beside and that shows it: [builder] is given
/// the context to pass as the anchor, and whether its popover is open.
///
/// Only a control that has a look of its own for that needs one; any other
/// passes a context that is its own. The route tells the anchor itself, so
/// that of a page of anchors the one is built again and the others hear
/// nothing.
class FormSheetAnchor extends StatefulWidget {
  const FormSheetAnchor({super.key, required this.builder});

  final Widget Function(BuildContext anchor, bool isOpen) builder;

  @override
  State<FormSheetAnchor> createState() => _FormSheetAnchorState();
}

class _FormSheetAnchorState extends State<FormSheetAnchor> {
  bool _isOpen = false;

  void _show({required bool isOpen}) => setState(() => _isOpen = isOpen);

  @override
  Widget build(BuildContext context) => widget.builder(context, _isOpen);
}

/// An anchor's rectangle in the window, as last seen.
class _AnchorPlace {
  _AnchorPlace._(this._anchor, this._box, this._window, this.rect);

  static _AnchorPlace? of(BuildContext anchor, NavigatorState navigator) {
    final window = navigator.overlay!.context.findRenderObject()!;
    final found = anchor.mounted ? anchor.findRenderObject() : null;
    final place = _AnchorPlace._(
      anchor,
      found is RenderBox ? found : null,
      window,
      _seen[anchor],
    )..look();
    return place.rect == null ? null : place;
  }

  /// A sheet's trip closes its popover and comes back to it, and by then the
  /// anchor can have gone: another day's event has another chip.
  static final Expando<Rect> _seen = Expando('popover anchors');

  final BuildContext _anchor;

  /// And not asked of the context each time: while the window is laid out, a
  /// context on its way out of the tree answers with an error.
  final RenderBox? _box;
  final RenderObject _window;
  Rect? rect;

  void look() {
    final box = _box;
    if (box == null || !box.attached || !box.hasSize) return;
    rect = _seen[_anchor] =
        box.localToGlobal(Offset.zero, ancestor: _window) & box.size;
  }

  void show({required bool isOpen}) {
    final anchor = _anchor;
    if (!anchor.mounted || anchor is! StatefulElement) return;
    if (anchor.state case final _FormSheetAnchorState state) {
      state._show(isOpen: isOpen);
    }
  }
}

/// The Mac's small stand-in for a bottom sheet: a card beside what was clicked,
/// over the window as it is.
///
/// Its ground is clear and takes every click, so that one beside the card
/// closes it and does nothing else. It is placed as it opens and again as the
/// window is resized, never for what moves on the page beneath.
class FormPopoverRoute<T> extends PopupRoute<T> {
  FormPopoverRoute._({
    required this.builder,
    required this.fills,
    required _AnchorPlace anchor,
    required this.transitionDuration,
    required this.barrierLabel,
    required this.capturedThemes,
  }) : _anchor = anchor;

  /// The one that is open, null once it has begun to close.
  static FormPopoverRoute<dynamic>? _open;

  static bool get _isAnyOpen => _open != null;

  final WidgetBuilder builder;

  /// As [FormPanelRoute.fills].
  final bool fills;

  final _AnchorPlace _anchor;

  /// As [FormPanelRoute.capturedThemes].
  final CapturedThemes capturedThemes;

  @override
  final Duration transitionDuration;

  @override
  final String barrierLabel;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  void install() {
    super.install();
    _open = this;
    _anchor.show(isOpen: true);
  }

  @override
  void didComplete(T? result) {
    _close();
    _anchor.show(isOpen: false);
    super.didComplete(result);
  }

  /// Its navigator can go with it open; what it stood beside goes too, and is
  /// not told.
  @override
  void dispose() {
    _close();
    super.dispose();
  }

  void _close() {
    if (identical(_open, this)) _open = null;
  }

  /// As [FormPanelRoute.buildModalBarrier].
  @override
  Widget buildModalBarrier() => BlockSemantics(
    child: Semantics(
      identifier: SemanticsIds.popoverBarrier,
      child: super.buildModalBarrier(),
    ),
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final popover = _PopoverPlace(
      anchor: _anchor,
      fills: fills,
      child: Semantics(
        identifier: SemanticsIds.popover,
        scopesRoute: true,
        explicitChildNodes: true,
        child: Builder(
          builder: (context) {
            final colors = Theme.of(context).colorScheme;
            return Material(
              color: colors.pageGround,
              elevation: AppTheme.menuElevation,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ShellMetrics.popoverRadius),
                side: BorderSide(
                  color: colors.outlineVariant,
                  width: ShellMetrics.panelEdge,
                ),
              ),
              child: _FirstControlFocus(child: Builder(builder: builder)),
            );
          },
        ),
      ),
    );
    return capturedThemes.wrap(
      MediaQuery.removeViewPadding(
        context: context,
        removeTop: true,
        child: popover,
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(opacity: animation, child: child);
}

/// Names the popover [child] stands in by [title], for a screen reader that
/// says where the keys have gone. In a bottom sheet and in a panel it is
/// [child] alone, whose names are what they were.
class FormPopoverName extends StatelessWidget {
  const FormPopoverName({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => ModalRoute.of(context)
          is FormPopoverRoute
      ? Semantics(
          container: true,
          explicitChildNodes: true,
          namesRoute: true,
          label: title,
          child: child,
        )
      : child;
}

/// Gives the keys to the first control of [child], a popover's ✕: without one
/// that has them, a key that means a control would find none.
class _FirstControlFocus extends StatefulWidget {
  const _FirstControlFocus({required this.child});

  final Widget child;

  @override
  State<_FirstControlFocus> createState() => _FirstControlFocusState();
}

class _FirstControlFocusState extends State<_FirstControlFocus> {
  @override
  void initState() {
    super.initState();
    // The order of the controls is where they lie, which they do from here on.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final scope = FocusScope.of(context, createDependency: false);
      if (scope.focusedChild == null) scope.nextFocus();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _PopoverPlace extends SingleChildRenderObjectWidget {
  const _PopoverPlace({
    required this.anchor,
    required this.fills,
    required super.child,
  });

  final _AnchorPlace anchor;
  final bool fills;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPopoverPlace(anchor: anchor, fills: fills);
}

/// Lays the card out at its content's height and only then knows its place, in
/// the one frame.
class _RenderPopoverPlace extends RenderShiftedBox {
  _RenderPopoverPlace({required this.anchor, required this.fills})
    : super(null);

  final _AnchorPlace anchor;
  final bool fills;

  /// What the place was computed for, and the top it gave.
  Size? _window;
  double? _top;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    if (_window != size) {
      // The page lies under this one in the navigator's overlay and has been
      // laid out for the new window by now. A callback, for a box may ask the
      // size of another only outside its own layout.
      if (_window != null) {
        invokeLayoutCallback<BoxConstraints>((_) => anchor.look());
      }
      _window = size;
      _top = null;
    }
    const margins = 2 * ShellMetrics.popoverWindowMargin;
    final maxHeight = math.max(0.0, size.height - margins);
    final card = child!
      ..layout(
        BoxConstraints(
          minWidth: ShellMetrics.popoverWidth,
          maxWidth: ShellMetrics.popoverWidth,
          minHeight: fills ? maxHeight : 0,
          maxHeight: maxHeight,
        ),
        parentUsesSize: true,
      );
    final place = placeFormPopover(
      window: size,
      anchor: anchor.rect!,
      size: card.size,
      top: _top,
    );
    _top = place.top;
    (card.parentData! as BoxParentData).offset = place.topLeft;
  }
}

/// A [DraggableScrollableSheet] on the phone, and on the Mac a fixed box as
/// tall as the sheet could have been dragged.
///
/// A panel is not dragged, and a trackpad's scroll would otherwise resize it
/// under the pointer before it scrolled the list.
class FormSheetDraggableBody extends StatefulWidget {
  final double initialChildSize;
  final double minChildSize;
  final double maxChildSize;
  final ScrollableWidgetBuilder builder;

  const FormSheetDraggableBody({
    super.key,
    required this.initialChildSize,
    required this.minChildSize,
    required this.maxChildSize,
    required this.builder,
  });

  @override
  State<FormSheetDraggableBody> createState() => _FormSheetDraggableBodyState();
}

class _FormSheetDraggableBodyState extends State<FormSheetDraggableBody> {
  /// The panel's; the phone's sheet brings its own.
  final ScrollController? _controller = MacLayout.active
      ? ScrollController()
      : null;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller != null) {
      return FractionallySizedBox(
        heightFactor: widget.maxChildSize,
        child: widget.builder(context, controller),
      );
    }
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: widget.initialChildSize,
      minChildSize: widget.minChildSize,
      maxChildSize: widget.maxChildSize,
      builder: widget.builder,
    );
  }
}
