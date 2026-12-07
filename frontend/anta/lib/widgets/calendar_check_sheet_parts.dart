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
