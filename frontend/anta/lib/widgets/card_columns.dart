import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Cards in two equal columns of one scroll, from the start, or in one column
/// where the page is too narrow for two: how a page of cards uses the Mac's
/// width.
///
/// The page asks [fitsTwo] with its own width and hands the cards over as it
/// answers: two slivers, or [start] alone, for the order of one column is the
/// page's and not the two sides one after the other. Each side is one sliver,
/// a `SliverMainAxisGroup` of cards as a rule, laid out as if it were alone in
/// the scroll at its column's width; the scroll ends with the longer one. A
/// side with no card is handed over empty and keeps its column, so that no
/// card changes its width because another came or went.
///
/// Tab and a screen reader go down the start column and then down the end one:
/// each column is one group to both. Left to themselves both go by where
/// things stand, and would cross between the columns wherever two gaps meet.
///
/// Flutter's own `SliverCrossAxisGroup` is not used, for it drops a child's
/// scroll offset correction: see [RenderSliverCardColumns].
class SliverCardColumns extends StatelessWidget {
  const SliverCardColumns({super.key, required this.start, this.end});

  /// The start column, or the only one.
  final Widget start;

  /// The end column; null for one column alone.
  final Widget? end;

  /// A column under this would wrap a card's two facts beside each other.
  static const double minColumnWidth = 320;

  /// The widest a column grows: past it a row's name is far from its figure.
  static const double maxColumnWidth = 520;

  /// Between the two columns.
  static const double columnGap = 24;

  /// The widest a single column grows, as a page of rows does.
  static const double maxSingleWidth = 640;

  /// From the page's edges to the cards, the toolbar's own start.
  static const double sideInset = 22;

  /// Whether a page [width] wide, its [sideInset]s included, has room for two
  /// columns.
  static bool fitsTwo(double width) =>
      width >= 2 * sideInset + 2 * minColumnWidth + columnGap;

  @override
  Widget build(BuildContext context) => _CardColumns(
    children: [
      for (final column in [start, ?end])
        FocusTraversalGroup(
          child: SliverSemantics(
            container: true,
            explicitChildNodes: true,
            sliver: column,
          ),
        ),
    ],
  );
}

class _CardColumns extends MultiChildRenderObjectWidget {
  const _CardColumns({required super.children});

  @override
  RenderSliverCardColumns createRenderObject(BuildContext context) =>
      RenderSliverCardColumns();
}

/// Lays its one or two slivers side by side, each with the constraints this
/// one was given but for the width.
///
/// A column is a whole number of pixels wide and starts on one, or the end
/// column's text and hairlines would blur on a screen of one pixel to the
/// point; what an odd width leaves over goes into the gap.
///
/// A child that answers a scroll offset correction — a section label holding
/// the reader's place on a new report, a list whose rows above turned out
/// another height — is answered for at once, as `RenderSliverMainAxisGroup`
/// does: the viewport moves the offset and lays both columns out again. The
/// offset is the one scroll's, so the other column moves with it.
class RenderSliverCardColumns extends RenderSliver
    with
        ContainerRenderObjectMixin<
          RenderSliver,
          SliverPhysicalContainerParentData
        > {
  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! SliverPhysicalContainerParentData) {
      child.parentData = SliverPhysicalContainerParentData();
    }
  }

  @override
  double childMainAxisPosition(RenderSliver child) => 0;

  @override
  double childCrossAxisPosition(RenderSliver child) =>
      (child.parentData! as SliverPhysicalParentData).paintOffset.dx;

  @override
  void performLayout() {
    assert(constraints.axis == Axis.vertical);
    assert(childCount <= 2);
    final width = constraints.crossAxisExtent;
    final columnWidth = childCount < 2
        ? math.min(width.floorToDouble(), SliverCardColumns.maxSingleWidth)
        : math.min(
            ((width - SliverCardColumns.columnGap) / 2).floorToDouble(),
            SliverCardColumns.maxColumnWidth,
          );
    final gap = columnWidth < SliverCardColumns.maxColumnWidth
        ? (width - 2 * columnWidth).floorToDouble()
        : SliverCardColumns.columnGap;
    final childConstraints = constraints.copyWith(crossAxisExtent: columnWidth);

    var scrollExtent = 0.0;
    var paintExtent = 0.0;
    var maxPaintExtent = 0.0;
    var cacheExtent = 0.0;
    var hasVisualOverflow = false;
    var left = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(childConstraints, parentUsesSize: true);
      final laid = child.geometry!;
      if (laid.scrollOffsetCorrection case final correction?) {
        geometry = SliverGeometry(scrollOffsetCorrection: correction);
        return;
      }
      (child.parentData! as SliverPhysicalParentData).paintOffset = Offset(
        left,
        0,
      );
      left += columnWidth + gap;
      scrollExtent = math.max(scrollExtent, laid.scrollExtent);
      paintExtent = math.max(paintExtent, laid.paintExtent);
      maxPaintExtent = math.max(maxPaintExtent, laid.maxPaintExtent);
      cacheExtent = math.max(cacheExtent, laid.cacheExtent);
      hasVisualOverflow |= laid.hasVisualOverflow;
    }
    geometry = SliverGeometry(
      scrollExtent: scrollExtent,
      paintExtent: paintExtent,
      maxPaintExtent: maxPaintExtent,
      cacheExtent: cacheExtent,
      hasVisualOverflow: hasVisualOverflow,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (!child.geometry!.visible) continue;
      context.paintChild(
        child,
        offset + (child.parentData! as SliverPhysicalParentData).paintOffset,
      );
    }
  }

  @override
  void applyPaintTransform(RenderSliver child, Matrix4 transform) =>
      (child.parentData! as SliverPhysicalParentData).applyPaintTransform(
        transform,
      );

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) {
    for (var child = lastChild; child != null; child = childBefore(child)) {
      final isHit = result.addWithAxisOffset(
        mainAxisPosition: mainAxisPosition,
        crossAxisPosition: crossAxisPosition,
        paintOffset:
            (child.parentData! as SliverPhysicalParentData).paintOffset,
        mainAxisOffset: childMainAxisPosition(child),
        crossAxisOffset: childCrossAxisPosition(child),
        hitTest: child.hitTest,
      );
      if (isHit) return true;
    }
    return false;
  }
}
