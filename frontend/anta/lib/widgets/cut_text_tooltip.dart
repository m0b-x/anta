import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// [child], a [Text] that may be cut at its end, with the whole of it in a
/// tooltip where it is.
///
/// Whether it is cut is looked at as the pointer comes to it: a list measures
/// nothing for the rows nobody points at, and what can be read as it stands is
/// not said a second time. A pointer whose button is held brings something to
/// the row and asks for no words. A screen reader has the whole of it either
/// way.
class CutTextTooltip extends StatefulWidget {
  final Text child;

  /// The text that [child] is only a part of, where whoever draws it has cut
  /// it at its start.
  final String? whole;

  const CutTextTooltip({super.key, this.whole, required this.child});

  @override
  State<CutTextTooltip> createState() => _CutTextTooltipState();
}

class _CutTextTooltipState extends State<CutTextTooltip> {
  bool _isCut = false;

  void _look(PointerEnterEvent event) {
    var isCut = false;
    void visit(RenderObject object) {
      if (object is RenderParagraph) {
        isCut = object.didExceedMaxLines;
      } else {
        object.visitChildren(visit);
      }
    }

    if (!event.down) context.findRenderObject()?.visitChildren(visit);
    if (isCut != _isCut) setState(() => _isCut = isCut);
  }

  /// Without what is drawn in the text and is no letter, a face before it.
  String get _whole =>
      widget.whole ??
      widget.child.data ??
      widget.child.textSpan!.toPlainText(includePlaceholders: false);

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: _look,
    child: Tooltip(
      message: _isCut || widget.whole != null ? _whole : '',
      excludeFromSemantics: true,
      child: widget.child,
    ),
  );
}
