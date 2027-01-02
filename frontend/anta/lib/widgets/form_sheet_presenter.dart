import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import '../constants/form_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';
import '../services/mac_window.dart';
import '../services/quit_guard.dart';
import '../utils/second_click.dart';
import 'focus_ring.dart';

/// What a sheet is on the phone: which route flags it opens with, and who
/// bounds its height. On the Mac every kind is the same panel, and the kind
/// only says whether it has a height of its own and whether it can be a
/// popover.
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

  /// Whether the Mac gives the sheet a height whatever it holds. A [form] is
  /// as tall as its rows there and grows downwards.
  ///
  /// One whose body holds an `Expanded` still fills the panel, and every form
  /// does until its own slice makes that a `Flexible`: a description and a
  /// linked view, which are one field, keep it.
  bool get _fillsCard => this == filler;

  /// Whether the sheet can stand beside what was clicked. One with typed text
  /// or a guard cannot: a click outside closes a popover without asking.
  bool get _takesAnchor => this == subSheet || this == filler;
}

/// Where a popover stands to what was clicked for it.
enum FormPopoverSide {
  /// Beside a row, a card or a cell, which stays in sight.
  beside,

  /// Below a toolbar's button or a title that is a control, as a menu hangs.
  below,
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
/// stands at it, on [side], as a [FormPopoverRoute]; nothing else makes a
/// popover, and the phone knows no anchor. An anchor inside the open popover
/// makes its sheet a step of that one, which takes its place.
///
/// [tallest] is the height a popover is placed for where its content can grow
/// to it, so that a switch in it moves nothing under the pointer.
///
/// An opener applies the answer in the turn in which its `await` returns,
/// before any other wait. A click outside two steps confirms the second and
/// then, one turn later, the first with what its opener made of that: an answer
/// applied after a service, a setting or a frame comes too late, and is lost.
Future<T?> showFormSheet<T>(
  BuildContext context, {
  required FormSheetKind kind,
  required WidgetBuilder builder,
  BuildContext? anchor,
  FormPopoverSide side = FormPopoverSide.beside,
  double? tallest,
}) {
  if (MacLayout.active) {
    final popover = anchor == null || !kind._takesAnchor
        ? null
        : _showPopover<T>(context, kind, anchor, side, tallest, builder);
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
      fills: kind._fillsCard,
      // Over a panel that one's is the dimming: a second would darken the
      // window again for a card in the same place.
      barrierColor: topRouteOf(navigator) is FormPanelRoute
          ? Colors.transparent
          : Theme.of(context).colorScheme.scrim.withValues(
              alpha: ShellMetrics.panelScrimOpacity,
            ),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
    ),
  );
}

/// Lets a press act once however long it is held, whatever it opens or closes:
/// the window itself, or a question or a menu right over it. The repeats of an
/// Esc would else close what lies under that, and ask a form's question, drop
/// it and ask again for as long as the key is down.
mixin _OneActPerPress<T> on PopupRoute<T> {
  @override
  void install() {
    super.install();
    FormPrimaryKeys._keepRepeatsOfPress();
  }

  @override
  void didComplete(T? result) {
    FormPrimaryKeys._keepRepeatsOfPress();
    super.didComplete(result);
  }

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    super.didChangeNext(nextRoute);
    FormPrimaryKeys._keepRepeatsOfPress();
  }

  @override
  void didPopNext(Route<dynamic> nextRoute) {
    super.didPopNext(nextRoute);
    FormPrimaryKeys._keepRepeatsOfPress();
  }
}

/// The Mac's stand-in for a bottom sheet: a card near the window's top, over
/// the dimmed window.
///
/// Esc and a click beside the card both reach the navigator's `maybePop`, so
/// a `FormSheetFrame`'s guard asks here exactly as it does on the phone.
class FormPanelRoute<T> extends PopupRoute<T> with _OneActPerPress<T> {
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
          child: _Card(
            route: this,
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

/// Tells what is inside a panel or a popover which of the two it is in, and
/// where that one's card is.
///
/// Read without a dependency, for the answer never changes; a `ModalRoute`
/// would build the reader again with every menu that opens over it.
class _Card extends InheritedWidget {
  const _Card({required this.route, required super.child});

  final PopupRoute<dynamic> route;

  static PopupRoute<dynamic>? routeOf(BuildContext context) {
    final card = elementOf(context);
    return card == null ? null : (card.widget as _Card).route;
  }

  /// The card [context] is in, or was while it was there: a row can go while
  /// what it opened is open. Null once the card has gone too.
  static InheritedElement? elementOf(BuildContext context) {
    if (context.mounted) {
      _last[context] = context.getElementForInheritedWidgetOfExactType<_Card>();
    }
    final card = _last[context];
    return card != null && card.mounted ? card : null;
  }

  static final Expando<InheritedElement> _last = Expando('sheet cards');

  @override
  bool updateShouldNotify(_Card oldWidget) => false;
}

/// Null where the sheet has to be a panel after all: while a popover is open,
/// for what is asked for from elsewhere, and for an anchor that is gone and
/// was never stood at, which has no place. A row of a panel in front is not
/// elsewhere, though the panel lie over an open popover.
Future<T?>? _showPopover<T>(
  BuildContext context,
  FormSheetKind kind,
  BuildContext anchor,
  FormPopoverSide side,
  double? tallest,
  WidgetBuilder builder,
) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final open = FormPopoverRoute._open;
  final card = _Card.routeOf(anchor);
  final below = open != null && identical(card, open) ? open : null;
  final isInFront = card is FormPanelRoute && card.isCurrent;
  if (open != null && below == null && !isInFront) return null;
  final place = below?._anchor ?? _AnchorPlace.of(anchor, navigator, side);
  if (place == null) return null;
  giveKeysTo(anchor);
  return navigator.push(
    FormPopoverRoute<T>._(
      builder: builder,
      fills: kind._fillsCard,
      anchor: place,
      tallest: tallest ?? 0,
      below: below,
      transitionDuration:
          below != null || MediaQuery.disableAnimationsOf(context)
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

/// Gives the keys to the control at [anchor], which a click does not: they come
/// back to it as what it opens closes (F23 and F26 of
/// `docs/macos-calendar-forms.md`). For an opener `settleFormFocus` calls it,
/// and this file for whatever is given as an anchor.
///
/// It is the anchor's own control and never one that stands in it beside others:
/// a row whose Clear or whose switch had the keys would lose its value at ↩ or
/// flip at Space; nor does it stay with that one where that one had them. So it
/// is the well that [FocusRing] marks in the anchor, or the control round it, or
/// the only thing in it that can have the keys, whatever it is drawn in. A node
/// round it that holds other controls is no control, but a sheet or a page that
/// listens for keys.
void giveKeysTo(BuildContext anchor) {
  if (!anchor.mounted) return;
  final inside = [
    for (final node in FocusScope.of(
      anchor,
      createDependency: false,
    ).traversalDescendants)
      if (_standsIn(anchor, node)) node,
  ];
  final around = Focus.maybeOf(anchor, createDependency: false);
  final isAroundControl =
      around != null &&
      (_isWell(around) || around.traversalDescendants.isEmpty);
  final control =
      inside.where(_isWell).firstOrNull ??
      (isAroundControl ? around : null) ??
      inside.singleOrNull;
  if (control == null || control.hasPrimaryFocus) return;
  control.requestFocus();
}

bool _standsIn(BuildContext anchor, FocusNode node) {
  var isIn = false;
  node.context?.visitAncestorElements((element) {
    isIn = identical(element, anchor);
    return !isIn;
  });
  return isIn;
}

/// Whether [node] is the one a [FocusRing] marks: not a button beside it, nor a
/// control within it.
bool _isWell(FocusNode node) {
  var isWell = false;
  node.context?.visitAncestorElements((element) {
    final widget = element.widget;
    isWell = widget is FocusRing;
    return !isWell &&
        widget is! ButtonStyleButton &&
        !(widget is Focus && widget.canRequestFocus);
  });
  return isWell;
}

/// Where a popover of [size] stands in a [window], for what was clicked at
/// [anchor]: after it, before it where that side has no room, and where
/// neither has, on the side with more of it, the start one for a tie, over a
/// part of the anchor. An anchor that lies outside the window counts as moved
/// into it.
///
/// For a row of a panel, [isInPanel], the anchor is as wide as the panel, and
/// what has to cover a part of it covers the end: the labels are at the start.
///
/// [FormPopoverSide.below] it, the two start at one edge, or end at one where
/// the popover would else pass the window. Under an anchor too near the
/// window's end for a header and a row it moves up over that, as beside one.
///
/// [top] is where the open popover already stands: a content that grows leaves
/// the header under the pointer and moves the bottom, until that is at the
/// window's margin. [buttonsEnd] is as for [highestFormPopover].
@visibleForTesting
Rect placeFormPopover({
  required Size window,
  required Rect anchor,
  required Size size,
  FormPopoverSide side = FormPopoverSide.beside,
  bool isInPanel = false,
  double? top,
  double buttonsEnd = 0,
}) {
  final at = _movedInto(anchor, window);
  final left = _leftAt(at, window, size.width, side, isInPanel: isInPanel);
  final highest = _highestAt(at, window, left, side, buttonsEnd);
  final high = math.min(
    top ??
        switch (side) {
          FormPopoverSide.beside => at.top - ShellMetrics.popoverAnchorLift,
          FormPopoverSide.below => _under(at),
        },
    window.height - ShellMetrics.popoverWindowMargin - size.height,
  );
  return Offset(left, math.max(highest, high).roundToDouble()) & size;
}

/// The highest a popover at [anchor] may stand: the window's margin, and
/// under the title bar where it reaches in under the window's own buttons,
/// which end at [buttonsEnd] and are drawn over whatever the app has there.
/// One below its anchor does not cover it while a header and a row fit there.
@visibleForTesting
double highestFormPopover({
  required Size window,
  required Rect anchor,
  required double buttonsEnd,
  FormPopoverSide side = FormPopoverSide.beside,
  bool isInPanel = false,
}) {
  final at = _movedInto(anchor, window);
  return _highestAt(
    at,
    window,
    _leftAt(at, window, ShellMetrics.popoverWidth, side, isInPanel: isInPanel),
    side,
    buttonsEnd,
  );
}

double _highestAt(
  Rect at,
  Size window,
  double left,
  FormPopoverSide side,
  double buttonsEnd,
) {
  final room = window.height - ShellMetrics.popoverWindowMargin - _under(at);
  if (side == FormPopoverSide.below &&
      room >= FormMetrics.headerHeight + FormMetrics.rowMinHeight) {
    return _under(at);
  }
  return ShellMetrics.popoverWindowMargin +
      (left < buttonsEnd ? AppBarMetrics.toolbarHeight : 0);
}

double _under(Rect at) => (at.bottom + ShellMetrics.popoverGap).ceilToDouble();

double _leftAt(
  Rect at,
  Size window,
  double width,
  FormPopoverSide side, {
  required bool isInPanel,
}) => switch (side) {
  FormPopoverSide.beside => _leftBeside(
    at,
    window,
    width,
    isInPanel: isInPanel,
  ),
  FormPopoverSide.below => _leftBelow(at, window, width),
};

double _leftBelow(Rect at, Size window, double width) {
  const margin = ShellMetrics.popoverWindowMargin;
  final last = window.width - margin - width;
  final left = at.left <= last ? at.left : math.min(at.right - width, last);
  return math.max(margin, left).roundToDouble();
}

double _leftBeside(
  Rect beside,
  Size window,
  double width, {
  required bool isInPanel,
}) {
  const gap = ShellMetrics.popoverGap;
  const margin = ShellMetrics.popoverWindowMargin;
  final after = beside.right + gap;
  final before = beside.left - gap - width;
  // Where the start edge is furthest in with the popover whole in the window.
  final last = window.width - margin - width;
  final double left;
  if (after <= last) {
    left = after;
  } else if (before >= margin) {
    left = before;
  } else {
    left = isInPanel || window.width - beside.right > beside.left
        ? last
        : margin;
  }
  // On a whole pixel, as the top is, which a cell of the grid is not: the line
  // round the card would be drawn over two.
  return math.max(margin, left).roundToDouble();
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
  const FormSheetAnchor({
    super.key,
    this.isAround = false,
    required this.builder,
  });

  /// Whether it stands round one control that is made elsewhere and passes a
  /// context of its own, and is told for that one. Without, a button in a row
  /// that opens something is not the row.
  final bool isAround;

  final Widget Function(BuildContext anchor, bool isOpen) builder;

  @override
  State<FormSheetAnchor> createState() => _FormSheetAnchorState();
}

class _FormSheetAnchorState extends State<FormSheetAnchor> {
  bool _isOpen = false;

  /// The one that shows what stands beside [anchor], or null.
  static _FormSheetAnchorState? _of(BuildContext anchor) {
    if (anchor is StatefulElement) {
      if (anchor.state case final _FormSheetAnchorState own) return own;
    }
    final around = anchor.findAncestorStateOfType<_FormSheetAnchorState>();
    return around != null && around.widget.isAround ? around : null;
  }

  void _show({required bool isOpen}) => setState(() => _isOpen = isOpen);

  @override
  Widget build(BuildContext context) => widget.builder(context, _isOpen);
}

/// A [FormSheetAnchor] for a control without a look of its own for what it
/// opened: a tint lies over it, for nothing dims the window under a popover
/// and the eye has to find the way from the one to the other.
class TintedSheetAnchor extends StatelessWidget {
  const TintedSheetAnchor({
    super.key,
    this.borderRadius,
    this.isAround = false,
    required this.builder,
  });

  /// The control's corners; null where what it stands in cuts them.
  final BorderRadius? borderRadius;

  /// [FormSheetAnchor.isAround].
  final bool isAround;

  /// Builds the control, given the context to pass as the anchor.
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => FormSheetAnchor(
    isAround: isAround,
    builder: (anchor, isOpen) => DecoratedBox(
      decoration: isOpen
          ? BoxDecoration(
              borderRadius: borderRadius,
              color: Theme.of(anchor).colorScheme.onSurface.withValues(
                alpha: ShellMetrics.openerTintOpacity,
              ),
            )
          : const BoxDecoration(),
      child: builder(anchor),
    ),
  );
}

/// An anchor's rectangle in the window, as last seen, and the side of it that
/// is stood at. Beside a row of a panel it is as wide as the panel: the rows
/// stand further in from its edge than a popover does from them.
class _AnchorPlace {
  _AnchorPlace._(
    this._anchor,
    this._box,
    this._panel,
    this._window,
    this.side,
    this.rect, {
    required this.isInPanel,
  });

  static _AnchorPlace? of(
    BuildContext anchor,
    NavigatorState navigator,
    FormPopoverSide side,
  ) {
    final window = navigator.overlay!.context.findRenderObject()!;
    final isInPanel =
        side == FormPopoverSide.beside &&
        _Card.routeOf(anchor) is FormPanelRoute;
    final place = _AnchorPlace._(
      anchor,
      _boxOf(anchor),
      isInPanel ? _boxOf(_Card.elementOf(anchor)!) : null,
      window,
      side,
      _seen[anchor],
      isInPanel: isInPanel,
    )..look();
    return place.rect == null ? null : place;
  }

  static RenderBox? _boxOf(BuildContext context) {
    final found = context.mounted ? context.findRenderObject() : null;
    return found is RenderBox ? found : null;
  }

  /// A sheet's trip closes its popover and comes back to it, and by then the
  /// anchor can have gone: another day's event has another chip.
  static final Expando<Rect> _seen = Expando('popover anchors');

  final BuildContext _anchor;

  /// And not asked of the context each time: while the window is laid out, a
  /// context on its way out of the tree answers with an error.
  final RenderBox? _box;
  final RenderBox? _panel;
  final RenderObject _window;
  final FormPopoverSide side;
  final bool isInPanel;
  Rect? rect;

  void look() {
    // A row that has gone leaves its height; the panel it was in moves on.
    final row = _rectOf(_box) ?? rect;
    if (row == null) return;
    final across = _rectOf(_panel) ?? row;
    rect = _seen[_anchor] = Rect.fromLTRB(
      across.left,
      row.top,
      across.right,
      row.bottom,
    );
  }

  Rect? _rectOf(RenderBox? box) => box == null || !box.attached || !box.hasSize
      ? null
      : box.localToGlobal(Offset.zero, ancestor: _window) & box.size;

  void show({required bool isOpen}) {
    if (!_anchor.mounted) return;
    _FormSheetAnchorState._of(_anchor)?._show(isOpen: isOpen);
  }
}

/// The Mac's small stand-in for a bottom sheet: a card at what was clicked,
/// over the window as it is.
///
/// Its ground is clear and takes every click, so that one beside the card
/// closes it and does nothing else. It is placed as it opens and again as the
/// window is resized, never for what moves on the page beneath.
///
/// One is in front at a time; a panel opened from it can have one of its own
/// over it, and this one waits under that. What is opened from inside it is a
/// route of its own over it, a step: it has the place of the first, which stays
/// mounted under it, unseen, with its scroll and its draft.
class FormPopoverRoute<T> extends PopupRoute<T> with _OneActPerPress<T> {
  FormPopoverRoute._({
    required this.builder,
    required this.fills,
    required _AnchorPlace anchor,
    required double tallest,
    required FormPopoverRoute<dynamic>? below,
    required this.transitionDuration,
    required this.barrierLabel,
    required this.capturedThemes,
  }) : _anchor = anchor,
       _tallest = tallest,
       _below = below;

  /// Those that are open and have not begun to close, each step over the one
  /// before it, and one beside a panel over the one under that.
  static final List<FormPopoverRoute<dynamic>> _stack = [];

  /// The one in front.
  static FormPopoverRoute<dynamic>? get _open => _stack.lastOrNull;

  static bool get isAnyOpen => _stack.isNotEmpty;

  /// Where in the window the open one stands, null before it has been laid out.
  /// With none open it is where the last one stood, so that each that opens is
  /// told of, one in the same place too.
  static ValueListenable<Rect?> get place => _place;
  static final ValueNotifier<Rect?> _place = ValueNotifier(null);

  /// Whether [context] is in a step, which is left for the one before it.
  static bool isStepOf(BuildContext context) =>
      switch (_Card.routeOf(context)) {
        FormPopoverRoute(:final _below) => _below != null,
        _ => false,
      };

  /// Whether [context] is in a small window, a step or not.
  static bool isAround(BuildContext context) =>
      _Card.routeOf(context) is FormPopoverRoute;

  final WidgetBuilder builder;

  /// Whether the card is [ShellMetrics.popoverFillHeight] tall whatever
  /// [builder] returns.
  final bool fills;

  /// A step's is that of the first.
  final _AnchorPlace _anchor;

  final double _tallest;

  /// The step before this one, null for the first.
  final FormPopoverRoute<dynamic>? _below;

  FormPopoverRoute<dynamic> get _first => _below?._first ?? this;

  /// What the sheet has told it holds, the innermost where one of its parts
  /// tells for itself.
  final List<_FormPopoverDraftState> _drafts = [];
  _FormPopoverDraftState? get _draft => _drafts.lastOrNull;

  /// What it was opened over.
  Route<dynamic>? _previous;

  /// Where the card was last laid out.
  Rect? _card;

  /// Whether a step lies over this one, or one that has just gone with a click
  /// that takes this one too.
  final ValueNotifier<bool> _isCovered = ValueNotifier(false);

  /// Whether it was last built unseen.
  bool _isHidden = false;

  VoidCallback? _releaseQuit;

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

  /// A touched draft is one to whoever asks whether this may go unasked, such
  /// as a notice that would close it on its way, as a `PopScope`'s form is.
  @override
  RoutePopDisposition get popDisposition =>
      _holdsDraft ? RoutePopDisposition.doNotPop : super.popDisposition;

  bool get _holdsDraft => _draft?.isTouched ?? false;

  /// Its own ways out ask nothing all the same: Esc drops the draft.
  @override
  void onPopInvokedWithResult(bool didPop, T? result) {
    if (!didPop &&
        _holdsDraft &&
        super.popDisposition != RoutePopDisposition.doNotPop) {
      navigator!.pop(result);
      return;
    }
    super.onPopInvokedWithResult(didPop, result);
  }

  @override
  void install() {
    super.install();
    _stack.add(this);
    _place.value = null;
    if (_below case final below?) {
      below._isCovered.value = true;
    } else {
      _anchor.show(isOpen: true);
      _releaseQuit = QuitGuard.instance.registerDraft(_leaveForQuit);
    }
  }

  @override
  void didChangePrevious(Route<dynamic>? previousRoute) {
    _previous = previousRoute;
    super.didChangePrevious(previousRoute);
  }

  @override
  void didComplete(T? result) {
    final wasSeen = identical(_open, this);
    _stack.remove(this);
    if (wasSeen && _open != null) _place.value = _open!._card;
    if (_leaving == null) _open?._isCovered.value = false;
    _releaseQuit?.call();
    if (_below == null) _anchor.show(isOpen: false);
    super.didComplete(result);
  }

  /// Its navigator can go with it open; what it stood beside goes too, and is
  /// not told.
  @override
  void dispose() {
    _stack.remove(this);
    _releaseQuit?.call();
    _isCovered.dispose();
    super.dispose();
  }

  /// The click outside that is under way, over every step.
  static Future<bool>? _leaving;

  /// Whether a click outside, or a quit, is closing what is open. True also in
  /// the turn in which an opener has its answer, and there it says how its sheet
  /// was left: whoever clicked outside is done with all of it, so nothing is to
  /// come back in its place. Done, ←, ✕ and Esc leave one sheet alone.
  static bool get isLeftFromOutside => _leaving != null;

  /// What a click outside does: it closes every step, the last first, and each
  /// keeps what it holds, by doing what its Done would. One that holds nothing,
  /// is untouched or has its Done off closes with null. Answers whether all of
  /// them have gone.
  static Future<bool> _leaveAll() => _leaving ??= _leaveEach().whenComplete(() {
    _leaving = null;
    // One that stayed is seen again.
    _open?._isCovered.value = false;
  });

  static Future<bool> _leaveEach() async {
    for (var step = _open; step != null; step = step._below) {
      // The opener of the one before may have closed its own sheet with the
      // answer, or put something over it.
      if (!step.isActive) continue;
      if (!step.isCurrent) return false;
      if (step._draft?.toKeep case final keep?) {
        keep();
      } else {
        await step.navigator!.maybePop();
      }
      if (step.isActive) return false;
      await _openersTurn();
    }
    return true;
  }

  /// An opener applies its answer after its await, and the Done of the step
  /// before carries that on: so not in this turn, nor in its microtasks.
  static Future<void> _openersTurn() => Future<void>.delayed(Duration.zero);

  /// A quit is a click outside. Under a menu or a dialog the steps cannot be
  /// reached by one; then it waits for a draft, as it does for a form.
  ///
  /// It waits for its user too where the opener answers what was kept with a
  /// question of its own; another small window asks nothing.
  Future<bool> _leaveForQuit() async {
    if (_leaving == null && !(_open?.isCurrent ?? true)) {
      return !_stack.any(
        (step) => identical(step._first, this) && step._draft?.toKeep != null,
      );
    }
    final navigator = this.navigator!;
    if (!await _leaveAll()) return false;
    while (_previous?.isActive ?? false) {
      final top = topRouteOf(navigator);
      if (top is! PopupRoute ||
          top is FormPopoverRoute ||
          identical(top, _previous)) {
        break;
      }
      await MacWindow.instance.show();
      await top.popped;
      await _openersTurn();
    }
    return true;
  }

  /// As [FormPanelRoute.buildModalBarrier].
  @override
  Widget buildModalBarrier() => BlockSemantics(
    child: Semantics(
      identifier: SemanticsIds.popoverBarrier,
      child: ModalBarrier(
        semanticsLabel: barrierLabel,
        barrierSemanticsDismissible: semanticsDismissible,
        onDismiss: () => unawaited(_leaveAll()),
      ),
    ),
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final popover = _PopoverPlace(
      route: this,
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
                  // In dark its ground is the page's and no shadow shows: the
                  // line alone sets it off.
                  color: colors.brightness == Brightness.dark
                      ? colors.outline
                      : colors.outlineVariant,
                  width: ShellMetrics.panelEdge,
                ),
              ),
              child: ScrollbarTheme(
                // Clear of the corner, which would cut the thumb.
                data: ScrollbarTheme.of(
                  context,
                ).copyWith(mainAxisMargin: ShellMetrics.popoverScrollbarInset),
                child: _FirstControlFocus(child: Builder(builder: builder)),
              ),
            );
          },
        ),
      ),
    );
    return capturedThemes.wrap(
      MediaQuery.removeViewPadding(
        context: context,
        removeTop: true,
        child: ValueListenableBuilder<bool>(
          valueListenable: _isCovered,
          builder: (context, isCovered, child) {
            // One that goes in the turn in which it is uncovered would be seen
            // once more, fading out.
            _isHidden = isCovered || _isHidden && !isActive;
            return Offstage(offstage: _isHidden, child: child);
          },
          child: _Card(route: this, child: popover),
        ),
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

/// Tells the popover [child] stands in what it holds, so that ⌘↩ does what
/// Done does and a click outside keeps what was chosen. A sheet with a Done
/// stands in one; without, it is closed by a click outside and ⌘↩ is not its
/// key. In a bottom sheet it is [child] alone, and in a panel too unless
/// [isDoneInPanel].
///
/// Both are asked for at the key or the click, as
/// `FormSheetFrame.primaryAction` is: a choice need not build this again.
///
/// A draft is kept through two promises. Done closes the sheet before it
/// returns, which is checked in debug; and whoever opened the sheet applies the
/// answer in the turn in which its `await` returns, before any other wait,
/// which nothing can check. Where either waits, a click outside loses what was
/// chosen without a word.
class FormPopoverDraft extends StatefulWidget {
  const FormPopoverDraft({
    super.key,
    required this.primaryAction,
    required this.isClean,
    this.isDoneInPanel = false,
    this.onRefused,
    required this.child,
  });

  /// What Done calls, null while it is off, and where it would have to ask or
  /// to wait first. At one that does not close the sheet before it returns a
  /// click outside stops, and the sheet stays.
  final ValueGetter<VoidCallback?> primaryAction;

  /// Whether nothing was touched, and a click outside has nothing to keep.
  final ValueGetter<bool> isClean;

  /// Whether ⌘↩ is Done also where the sheet was opened without an anchor and
  /// stands in a panel. A click beside that one keeps nothing all the same.
  final bool isDoneInPanel;

  /// What ⌘↩ does while [primaryAction] is null, for a Done that is never off
  /// and tells instead what is wrong. A click outside does not ask for it.
  final VoidCallback? onRefused;

  final Widget child;

  @override
  State<FormPopoverDraft> createState() => _FormPopoverDraftState();
}

class _FormPopoverDraftState extends State<FormPopoverDraft> {
  PopupRoute<dynamic>? _route;
  FormPrimaryKeys? _keys;

  @override
  void initState() {
    super.initState();
    final card = _Card.routeOf(context);
    if (card is FormPopoverRoute) {
      card._drafts.add(this);
    } else if (card == null || !widget.isDoneInPanel) {
      return;
    }
    _route = card;
    _keys = FormPrimaryKeys(
      route: () => card,
      action: () => _isInner ? _action ?? widget.onRefused : null,
    )..listen();
  }

  @override
  void dispose() {
    _keys?.dispose();
    if (_route case final FormPopoverRoute<dynamic> popover) {
      popover._drafts.remove(this);
    }
    super.dispose();
  }

  bool get _isInner => switch (_route) {
    final FormPopoverRoute<dynamic> popover => identical(popover._draft, this),
    _ => true,
  };

  bool get isTouched => !widget.isClean();

  VoidCallback? get toKeep => isTouched ? _action : null;

  VoidCallback? get _action {
    final done = widget.primaryAction();
    if (done == null) return null;
    return () {
      done();
      assert(_hasClosed());
    };
  }

  /// Reported and not thrown, so that what follows goes as it does in release.
  bool _hasClosed() {
    if (_route!.isActive) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: FlutterError.fromParts([
            ErrorSummary('A FormPopoverDraft did not close with its Done.'),
            ErrorDescription(
              'Its primaryAction returned with the sheet still open, so a '
              'click outside cannot keep what was chosen and a quit is refused.',
            ),
            ErrorHint(
              'Pop the sheet with its answer before primaryAction returns, and '
              'do what has to wait in the opener. While Done would ask for '
              'more, primaryAction is null.',
            ),
          ]),
          library: 'anta sheets',
        ),
      );
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// ⌘↩ of a sheet, which calls what its header's Done or Save does.
///
/// A handler of the focus manager and not a `Shortcuts` in the sheet: with no
/// field focused the keyboard belongs to the route, which sits above everything
/// the sheet could wrap.
///
/// An early one, ahead of the focused field: the markdown editor binds ⌘↩ to a
/// new line and would keep it. For the same reason the key is taken also while
/// the action is held, and so are its repeats, which never act, and a second
/// press while the sheet plays out.
class FormPrimaryKeys {
  FormPrimaryKeys({
    required ValueGetter<ModalRoute<dynamic>?> route,
    required ValueGetter<VoidCallback?> action,
  }) : _route = route,
       _action = action;

  final ValueGetter<ModalRoute<dynamic>?> _route;
  final ValueGetter<VoidCallback?> _action;

  static const List<SingleActivator> _keys = [
    SingleActivator(LogicalKeyboardKey.enter, meta: true),
    SingleActivator(LogicalKeyboardKey.numpadEnter, meta: true),
  ];

  /// Those that listen. Every one hears each press, the oldest first, and the
  /// sheet under one that plays out is in front again.
  static final List<FormPrimaryKeys> _listening = [];

  bool get _isPlayingOut => _route()?.isActive == false;

  void listen() {
    _listening.add(this);
    FocusManager.instance.addEarlyKeyEventHandler(_onKeyEvent);
  }

  void dispose() {
    _listening.remove(this);
    FocusManager.instance.removeEarlyKeyEventHandler(_onKeyEvent);
  }

  KeyEventResult _onKeyEvent(KeyEvent event) {
    final pressed = _keys.any(
      (key) => key.accepts(event, HardwareKeyboard.instance),
    );
    if (!pressed) return KeyEventResult.ignored;
    if (_listening.any((sheet) => sheet._isPlayingOut)) {
      return KeyEventResult.handled;
    }
    if (!(_route()?.isCurrent ?? false)) return KeyEventResult.ignored;
    if (event is KeyDownEvent) {
      if (_action() case final action?) {
        _keepRepeatsOf(event.physicalKey);
        action();
      }
    }
    return KeyEventResult.handled;
  }

  /// The keys that press a control, and the one that closes what is in front.
  static final _presses = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.escape,
  };

  /// [_keepRepeatsOf] the press that is down as a sheet opens or closes: the
  /// keys go to another control then, and the one press would be that one's
  /// too. A row whose sheet ↩ has just closed would open it again.
  static void _keepRepeatsOfPress() {
    final keyboard = HardwareKeyboard.instance;
    for (final key in keyboard.physicalKeysPressed) {
      if (_presses.contains(keyboard.lookUpLayout(key))) _keepRepeatsOf(key);
    }
  }

  /// Takes the repeats of the [key] that called the action until it is up, by a
  /// handler of its own: the sheet is gone before the first of them comes, and
  /// a note under it that has the keys again would take each for a new line.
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
}

/// What lies on top in [navigator], which does not say it itself.
Route<dynamic>? topRouteOf(NavigatorState navigator) {
  Route<dynamic>? top;
  navigator.popUntil((route) {
    top = route;
    return true;
  });
  return top;
}

/// Names the popover [child] stands in by [title], for a screen reader that
/// says where the keys have gone. In a bottom sheet and in a panel it is
/// [child] alone, whose names are what they were.
class FormPopoverName extends StatelessWidget {
  const FormPopoverName({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ModalRoute.of(context) is FormPopoverRoute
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
///
/// Opened by a click, the button does not show it before a key is pressed: the
/// mark of the keys is for who uses them (D43 of `docs/macos-seam.md`), and
/// here it would be the first thing to catch the eye. The focus is there all
/// the same, for VoiceOver goes where it is.
class _FirstControlFocus extends StatefulWidget {
  const _FirstControlFocus({required this.child});

  final Widget child;

  @override
  State<_FirstControlFocus> createState() => _FirstControlFocusState();
}

class _FirstControlFocusState extends State<_FirstControlFocus> {
  bool _isMarked = !SecondClick.instance.isLastInput;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    // The order of the controls is where they lie, which they do from here on.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // After the focus manager's own, by which a field that asks for the keys
      // as it is built has them.
      scheduleMicrotask(() {
        if (!mounted) return;
        final scope = FocusScope.of(context, createDependency: false);
        if (scope.focusedChild == null) scope.nextFocus();
      });
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  /// Escape, or the mark would come as the popover goes, and the two that change
  /// what is typed next, here or in another app.
  static final _silentKeys = {
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.capsLock,
    LogicalKeyboardKey.fn,
  };

  /// Not for one of [_silentKeys], and not for a modifier alone, which goes with
  /// a click or takes the app away as often.
  bool _onKey(KeyEvent event) {
    if (!_isMarked &&
        event is KeyDownEvent &&
        !_silentKeys.contains(event.logicalKey) &&
        event.logicalKey.synonyms.isEmpty) {
      setState(() => _isMarked = true);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = IconButtonTheme.of(context);
    return IconButtonTheme(
      data: _isMarked
          ? theme
          : IconButtonThemeData(
              style: (theme.style ?? const ButtonStyle()).copyWith(
                side: const WidgetStatePropertyAll(null),
                overlayColor: WidgetStateProperty.resolveWith(
                  (states) =>
                      states.contains(WidgetState.focused) &&
                          !states.contains(WidgetState.hovered) &&
                          !states.contains(WidgetState.pressed)
                      ? Colors.transparent
                      : null,
                ),
              ),
            ),
      child: widget.child,
    );
  }
}

class _PopoverPlace extends SingleChildRenderObjectWidget {
  const _PopoverPlace({required this.route, required super.child});

  final FormPopoverRoute<dynamic> route;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPopoverPlace(route);
}

/// Lays the card out at its content's height and only then knows its place, in
/// the one frame.
class _RenderPopoverPlace extends RenderShiftedBox {
  _RenderPopoverPlace(this.route) : super(null);

  final FormPopoverRoute<dynamic> route;

  /// What the place was computed for, and the top it gave.
  Size? _window;
  double? _top;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final anchor = route._anchor;
    final below = route._below;
    if (_window != size) {
      // The page lies under this one in the navigator's overlay and has been
      // laid out for the new window by now, and so has the step before, which
      // has looked. A callback, for a box may ask the size of another only
      // outside its own layout.
      if (_window != null && below == null) {
        invokeLayoutCallback<BoxConstraints>((_) => anchor.look());
      }
      _window = size;
      _top = below?._card?.top;
    }
    final at = anchor.rect!;
    final buttonsEnd = MacWindow.instance.leadingInset.value;
    final highest = highestFormPopover(
      window: size,
      anchor: at,
      buttonsEnd: buttonsEnd,
      side: anchor.side,
      isInPanel: anchor.isInPanel,
    );
    final room = math.max(
      0.0,
      size.height - ShellMetrics.popoverWindowMargin - highest,
    );
    final maxHeight = route.fills
        ? math.min(room, ShellMetrics.popoverFillHeight)
        : room;
    final card = child!
      ..layout(
        BoxConstraints(
          minWidth: ShellMetrics.popoverWidth,
          maxWidth: ShellMetrics.popoverWidth,
          minHeight: route.fills ? maxHeight : 0,
          maxHeight: maxHeight,
        ),
        parentUsesSize: true,
      );
    final topLeft = placeFormPopover(
      window: size,
      anchor: at,
      size: Size(
        card.size.width,
        math.max(card.size.height, math.min(route._tallest, room)),
      ),
      side: anchor.side,
      isInPanel: anchor.isInPanel,
      top: _top,
      buttonsEnd: buttonsEnd,
    ).topLeft;
    _top = topLeft.dy;
    (card.parentData! as BoxParentData).offset = topLeft;
    final place = route._card = topLeft & card.size;
    if (place == FormPopoverRoute._place.value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Not for one that fades out behind the next, or lies under a step.
      if (!identical(FormPopoverRoute._open, route)) return;
      FormPopoverRoute._place.value = place;
    });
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
