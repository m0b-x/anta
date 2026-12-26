import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/form_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';
import '../utils/second_click.dart';
import 'click_areas.dart';

/// What a sheet is on the phone: which route flags it opens with, and who
/// bounds its height. On the Mac every kind is the same panel, and the kind
/// only says whether the body fills it.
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
}

/// Opens [builder]'s sheet the way the layout shows one: a bottom sheet with
/// [kind]'s flags on the phone, a [FormPanelRoute] over the dimmed window on
/// the Mac.
///
/// The one place in the app that opens a bottom sheet, so that no surface
/// has to know which of the two it is in. The height is the presenter's too:
/// [builder] returns the sheet's content and never a box around it.
Future<T?> showFormSheet<T>(
  BuildContext context, {
  required FormSheetKind kind,
  required WidgetBuilder builder,
}) {
  if (MacLayout.active) return _showPanel<T>(context, kind, builder);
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
///
/// The second click of the pair that opened it is swallowed wherever it lands:
/// the card fades in under the pointer, and the click would close it on its
/// ground or press the row that came to stand there. Every other click acts
/// from the first frame.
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

  /// The run of clicks the opening one is of; none of that number comes again
  /// where a key has opened it.
  final int _openingRun = SecondClick.instance.run;

  Widget _withoutOpeningClicks(Widget child) => FollowingClickArea(
    isCaught: () => SecondClick.instance.run == _openingRun,
    child: child,
  );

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
      child: _withoutOpeningClicks(super.buildModalBarrier()),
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
    final window = _withoutOpeningClicks(panel);
    // The card stands clear of the window's edges, so what the title bar
    // takes from the top is no inset of the card's.
    return capturedThemes.wrap(
      MediaQuery.removeViewPadding(
        context: context,
        removeTop: true,
        child: window,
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
