import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/calendar_colors.dart';
import '../models/calendar_appearance.dart';
import '../models/day_bar.dart';
import '../utils/marker_contrast.dart';

/// Renders the per-day event markers inside a calendar day cell, either as a
/// vertical stack of thin colored bars or as a centered row of colored dots
/// (selected by [style]).
///
/// Designed to be cheap: plain `Container`s with no animations. Use through
/// `TableCalendar.calendarBuilders.markerBuilder`.
///
/// When [bars] contains more than [maxBars] entries, the first
/// `maxBars - 1` markers are rendered followed by a compact "+N" overflow
/// indicator that takes the slot of the last marker. The widget never grows
/// beyond [maxBars] visual slots so calendar cells keep a stable height.
class CalendarDayBars extends StatelessWidget {
  final List<DayBar> bars;
  final int maxBars;
  final CalendarMarkerStyle style;
  final double barHeight;
  final double spacing;
  final double horizontalInset;

  /// How far the strip insets from the cell's edges when nothing overrides it.
  ///
  /// Named because it is **narrower than the rail's lane**: the strip and
  /// `CalendarDayRail` both start inside the cell's left gutter, and since the
  /// strip is built in table_calendar's `markerBuilder` — a sibling subtree
  /// painted after the cell — it wins wherever they meet. `CalendarDayCell`
  /// keeps them apart vertically via `railBottomInset`; see the test that
  /// pins the clearance.
  static const double defaultHorizontalInset = 6;

  /// Alpha multiplier applied to every painted colour, used by the grid to
  /// fade the markers of days belonging to an adjacent month.
  ///
  /// A parameter rather than an `Opacity` wrapper at the call site: `Opacity`
  /// allocates an offscreen compositing layer per outside day, and this is
  /// only ever a colour change. Multiplies rather than sets, so a marker
  /// colour that already carries alpha keeps its relative weight.
  final double opacity;

  /// The rail's merged label for this day, announced by this node rather than
  /// by `CalendarDayRail`; `null` when the rail says nothing.
  final String? railLabel;

  /// What the strip actually sits on — the cell's wash over the surface on a
  /// tinted day — for the hollow markers' contrast; null is the theme's
  /// surface. Filled markers keep their hairline rule against the surface.
  final Color? ground;

  /// Whether the markers past [maxBars] are counted in a "+N" that takes the
  /// last place. Without it they are named in the label alone: in a cell with
  /// titles, where a "+N" is a count of events.
  final bool countsHidden;

  const CalendarDayBars({
    super.key,
    required this.bars,
    this.maxBars = 3,
    this.style = CalendarMarkerStyle.bars,
    this.barHeight = _defaultBarHeight,
    this.spacing = _defaultSpacing,
    this.horizontalInset = defaultHorizontalInset,
    this.opacity = 1.0,
    this.railLabel,
    this.ground,
    this.countsHidden = true,
  });

  /// Diameter of a single dot in [CalendarMarkerStyle.dots] mode.
  static const double dotSize = 5;

  /// The stroke of a hollow bar: a 3 dp bar keeps a 1 dp hole, the least
  /// that still reads as a hole rather than a darker bar.
  static const double hollowBarStroke = 1.0;

  /// The stroke of a hollow dot, heavier than the bar's: a 1.0 ring around a
  /// 5 dp dot carried too little ink to tell the colour by.
  static const double hollowDotStroke = 1.25;

  /// The colour a cell's strip sits on: [wash] as `CalendarDayCell` paints
  /// it under [cellStyle], over [surface]. `fade` counts at full strength —
  /// its gradient peaks at the strip — and `outline` at its scaled wash.
  static Color groundOn(
    Color surface,
    Color? wash,
    CalendarCellStyle cellStyle,
  ) {
    if (wash == null) return surface;
    final painted = cellStyle == CalendarCellStyle.outline
        ? wash.withValues(alpha: wash.a * CalendarColors.outlineStyleWashScale)
        : wash;
    return Color.alphaBlend(painted, surface);
  }

  /// Height of the marker strip for [maxBars] markers in the given [style],
  /// used by the calendar page to compute a collision-free row height. The
  /// "+N" overflow chip (9px text) is taller than a dot/bar, so both styles
  /// reserve room for it.
  static double stripHeight(int maxBars, CalendarMarkerStyle style) {
    if (maxBars <= 0) return 0;
    return switch (style) {
      CalendarMarkerStyle.bars => maxBars * 3 + (maxBars - 1) * 1.5 + 4,
      CalendarMarkerStyle.dots => 9,
    };
  }

  /// The most the strip of [maxBars] markers takes as it is drawn, with "+N",
  /// [overflowHeight] high, for the last of them: what a row of a given height
  /// has to hold, where [stripHeight] is what a row is made from.
  static double drawnHeight(
    int maxBars,
    CalendarMarkerStyle style, {
    required double overflowHeight,
  }) {
    if (maxBars <= 0) return 0;
    return switch (style) {
      CalendarMarkerStyle.bars =>
        (maxBars - 1) * (_defaultBarHeight + _defaultSpacing) + overflowHeight,
      CalendarMarkerStyle.dots => overflowHeight,
    };
  }

  /// How high a "+N" is drawn at [context]. Laid out rather than reckoned from
  /// its size: a line takes whole pixels, and at a scaled size one more.
  static double overflowHeightOf(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: '+9',
        style: DefaultTextStyle.of(context).style.merge(_overflowStyle),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final height = painter.height;
    painter.dispose();
    return height;
  }

  static const double _defaultBarHeight = 3;
  static const double _defaultSpacing = 1.5;

  static const TextStyle _overflowStyle = TextStyle(
    fontSize: 9,
    fontWeight: FontWeight.w600,
    height: 1.0,
  );

  Color _fade(Color color) =>
      opacity == 1.0 ? color : color.withValues(alpha: color.a * opacity);

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty || maxBars <= 0) {
      if (railLabel == null) return const SizedBox.shrink();
      return Semantics(
        container: true,
        label: railLabel,
        child: SizedBox(width: double.infinity, height: stripHeight(1, style)),
      );
    }

    final theme = Theme.of(context);
    final hasOverflow = countsHidden && bars.length > maxBars;
    // Reserve the last slot for the "+N" indicator when overflowing.
    final visibleCount = hasOverflow
        ? maxBars - 1
        : math.min(bars.length, maxBars);
    final hiddenCount = hasOverflow ? bars.length - visibleCount : 0;
    // Reference luminance of the calendar cell background, resolved once per
    // cell and shared by every marker in it.
    final surfaceLum = MarkerContrast.luminanceOf(theme.colorScheme.surface);
    final outlineColor = _fade(
      theme.colorScheme.onSurface.withValues(alpha: 0.4),
    );

    Border? outlineFor(Color color) => MarkerContrast.outlineFor(
      color,
      surfaceLuminance: surfaceLum,
      outlineColor: outlineColor,
    );

    // A hollow marker is its ring alone, so the ring takes the graphics floor
    // against the ground it sits on and needs no hairline of its own.
    final hollowGround = ground ?? theme.colorScheme.surface;
    BoxDecoration decorationFor(
      DayBar bar,
      double stroke, {
      BoxShape shape = BoxShape.rectangle,
      BorderRadius? borderRadius,
    }) {
      if (!bar.hollow) {
        return BoxDecoration(
          color: _fade(bar.color),
          shape: shape,
          borderRadius: borderRadius,
          border: outlineFor(bar.color),
        );
      }
      return BoxDecoration(
        shape: shape,
        borderRadius: borderRadius,
        border: Border.all(
          width: stroke,
          color: _fade(MarkerContrast.atLeast(bar.color, hollowGround)),
        ),
      );
    }

    // One semantics node for the whole strip, not one per marker (**5.6**).
    //
    // Primarily an accessibility fix and only incidentally a render-object
    // saving: a 3px bar inside a calendar cell is not a useful focus target,
    // so a screen reader used to stop on each of up to `maxBars` unlabelled
    // slivers per cell — 42 cells' worth — and read them one at a time with
    // no sense of which day they belonged to. Merged, the cell announces
    // "Leg day, Dentist, +2" once.
    //
    // The overflow chip's own `Text` semantics is folded into the same label
    // rather than dropped: `+N` is exactly what it announced before, so
    // nothing a user could hear has been lost, and no invented string needs
    // localizing. [ExcludeSemantics] is what stops that `Text` from also
    // surfacing as a second node inside this one.
    final label = [
      ?railLabel,
      for (final bar in countsHidden ? bars.take(visibleCount) : bars)
        bar.semanticLabel,
      if (hasOverflow) '+$hiddenCount',
    ].join(', ');

    Widget labelled(Widget strip) => Semantics(
      container: true,
      label: label,
      child: ExcludeSemantics(child: strip),
    );

    if (style == CalendarMarkerStyle.dots) {
      return labelled(
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < visibleCount; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Container(
                width: dotSize,
                height: dotSize,
                decoration: decorationFor(
                  bars[i],
                  hollowDotStroke,
                  shape: BoxShape.circle,
                ),
              ),
            ],
            if (hasOverflow) ...[
              if (visibleCount > 0) const SizedBox(width: 3),
              _OverflowChip(
                count: hiddenCount,
                color: _fade(theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ],
        ),
      );
    }

    return labelled(
      Padding(
        padding: EdgeInsets.symmetric(horizontal: horizontalInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < visibleCount; i++) ...[
              if (i > 0) SizedBox(height: spacing),
              Container(
                height: barHeight,
                decoration: decorationFor(
                  bars[i],
                  hollowBarStroke,
                  borderRadius: BorderRadius.circular(barHeight),
                ),
              ),
            ],
            if (hasOverflow) ...[
              if (visibleCount > 0) SizedBox(height: spacing),
              _OverflowChip(
                count: hiddenCount,
                color: _fade(theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OverflowChip extends StatelessWidget {
  final int count;
  final Color color;

  const _OverflowChip({required this.count, required this.color});

  @override
  Widget build(BuildContext context) {
    return Text(
      '+$count',
      textAlign: TextAlign.center,
      style: CalendarDayBars._overflowStyle.copyWith(color: color),
    );
  }
}
