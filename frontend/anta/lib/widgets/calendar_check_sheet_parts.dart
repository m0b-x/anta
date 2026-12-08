import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'form_rows.dart';

/// A row of the checks' sheets whose value changes under the finger — a
/// menu's answer, a stepped unit — laid out over every value it can show
/// (`sheets.md` §1, decision G): the tallest of them sizes the row, so a
/// choice at a large text scale adds air and never height, and nothing
/// below it moves. A composition over [FormCaptionSlot], not a primitive.
///
/// The [candidates] are the row itself with each value and no handler;
/// they are drawn invisibly and are neither announced nor hit.
class CheckSizedRow extends FormDividedRow {
  /// The live row: the one drawn, tapped and announced.
  final Widget child;

  /// The row once per value it can show, its own value included.
  final List<Widget> candidates;

  /// The live row's own hairline indent, which the group reads off this
  /// wrapper.
  @override
  final double dividerIndent;

  const CheckSizedRow({
    super.key,
    required this.dividerIndent,
    required this.candidates,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => FormCaptionSlot(
    alignment: AlignmentDirectional.centerStart,
    candidates: candidates,
    child: child,
  );
}

/// Keeps what a check sheet's focused field needs read clear of the
/// keyboard (BY, `sheets.md` §3.5, §4.3): after the frame in which the field
/// gains the focus, or the keyboard's inset changes while it has it, the
/// sheet scrolls just far enough that the box's bottom meets the keyboard's
/// top. Not `Scrollable.ensureVisible`, nor the field's own caret reveal:
/// the clearance is padding inside the viewport, so they count the room
/// under the keyboard as visible and do nothing. The field being typed in
/// outranks what is revealed under it: the scroll stops where the field's
/// top meets the viewport's.
///
/// The sheet's state holds one, hands [controller] to its scroll view, and
/// disposes it with the rest.
class CheckKeyboardReveal {
  final ScrollController controller = ScrollController();

  double? _inset;

  /// From the sheet's `didChangeDependencies`: when the keyboard's inset
  /// has moved, reveals [focused] — the box of the field that has the
  /// focus, null when none has it — after the frame, keeping [keep] as
  /// [afterFrame] does.
  void insetChanged(
    BuildContext context,
    GlobalKey? focused, {
    BuildContext? keep,
  }) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    if (inset == _inset) return;
    _inset = inset;
    if (focused != null) afterFrame(context, focused, keep: keep);
  }

  /// Scrolls [box] above the keyboard after this frame; nothing when it is
  /// already, or when the sheet or the box is gone by then. With [keep] —
  /// the focused field, when [box] is something under it — the scroll never
  /// lifts that field's top past the viewport's.
  void afterFrame(BuildContext context, GlobalKey box, {BuildContext? keep}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted || !controller.hasClients) return;
      final render = box.currentContext?.findRenderObject();
      if (render is! RenderBox || !render.attached) return;
      final bottom = render.localToGlobal(Offset(0, render.size.height)).dy;
      final top =
          MediaQuery.sizeOf(context).height -
          MediaQuery.viewInsetsOf(context).bottom;
      var over = bottom - top;
      final position = controller.position;
      final kept = keep != null && keep.mounted
          ? keep.findRenderObject()
          : null;
      // The scroll view's own box, whose top is the viewport's: a scroll
      // position's storage context is its `Scrollable`'s.
      final viewport = position.context.storageContext.findRenderObject();
      if (kept is RenderBox && kept.attached && viewport is RenderBox) {
        over = math.min(
          over,
          kept.localToGlobal(Offset.zero).dy -
              viewport.localToGlobal(Offset.zero).dy,
        );
      }
      if (over <= 0) return;
      controller.animateTo(
        math.min(position.pixels + over, position.maxScrollExtent),
        duration: Durations.short4,
        curve: Easing.standard,
      );
    });
  }

  void dispose() => controller.dispose();
}
