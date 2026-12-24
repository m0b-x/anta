import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/chart_limits.dart';
import '../../constants/chart_metrics.dart';
import '../../constants/form_metrics.dart';
import '../../constants/row_metrics.dart';
import '../../constants/semantics_ids.dart';
import '../../models/saved_chart.dart' show ChartBucket, ChartKind;
import 'computed_line_sample.dart';
import 'series_plot_geometry.dart';
import 'series_plot_painters.dart';
import 'series_plot_words.dart';

export 'computed_line_sample.dart' show ComputedLineKind;
export 'series_plot_geometry.dart'
    show
        SeriesPlotLevel,
        SeriesPlotLevelKind,
        SeriesPlotReference,
        SeriesPlotSeries;
export 'series_plot_words.dart'
    show SeriesPlotSpeech, SeriesPlotWords, seriesPlotSentence;

/// The caption style the plot's labels and the readout's captions share:
/// `FormMetrics`' caption at the theme's `onSurfaceVariant`, with figures of
/// one width so a column of numbers lines up.
TextStyle seriesCaptionStyle(ColorScheme scheme) => TextStyle(
  fontSize: FormMetrics.captionSize,
  height: FormMetrics.captionLineHeight / FormMetrics.captionSize,
  color: scheme.onSurfaceVariant,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// The plot of a chart's series (`docs/note-charts-specs/plot.md`): the
/// painted plot, the value labels' column and the date row, in a box of
/// [ChartMetrics.plotHeight] plus one caption line at every text scale; a
/// chart with computed lines or [references] has their keys under it.
///
/// A kit that knows nothing of notes (T): it takes [ChartSeriesData]
/// through [series], the range as two days and the words it shows. The
/// geometry is built only when the data, the range, the size or an option
/// changes; the plot repaints only on new geometry or new inks, and the
/// cursor — a day read by a tap or a horizontal drag — is a second layer
/// driven by [cursor] alone (§4.7).
class SeriesPlot extends StatefulWidget {
  const SeriesPlot({
    super.key,
    required this.series,
    required this.startDay,
    required this.endDay,
    required this.words,
    required this.cursor,
    required this.semanticsLabel,
    this.references = const [],
    this.kind = ChartKind.line,
    this.bucket = ChartBucket.day,
    this.weekStart = DateTime.monday,
    this.average = true,
    this.averageDays = ChartLimits.averageDaysDefault,
    this.flatLines = const {},
    this.loading = false,
    this.message,
  });

  /// In the chart's order: the first is drawn on top.
  final List<SeriesPlotSeries> series;

  /// The chart's reference lines, in the order they were added: which of two
  /// numbers too close to print both is the earlier one's (§17 EK).
  final List<SeriesPlotReference> references;

  /// The range's first day and its last (§4.5): a preset ends today, All
  /// runs from the first value's day to today or a later last value (CJ),
  /// a custom window is its span.
  final int startDay;
  final int endDay;

  final SeriesPlotWords words;

  /// The read day (L30): set here on a tap or a drag, cleared by the
  /// readout's close button, a range chip, or new geometry; the readout
  /// listens to it too.
  final ValueNotifier<int?> cursor;

  /// The range's facts in a sentence (§8), from [seriesPlotSentence].
  final String semanticsLabel;

  final ChartKind kind;

  /// What one value of [series] stands for: a slot on x each (§14.2), a
  /// week starting on [weekStart] (a `DateTime` weekday, the calendar's).
  /// [startDay] and [endDay] are then whole buckets' days.
  final ChartBucket bucket;
  final int weekStart;

  /// Whether the trend is drawn, [ChartSeriesData.average] as a line of its
  /// own beside the values (§18 ER); a daily chart's only (DB), so it is
  /// drawn under no bucket whatever the chart keeps.
  final bool average;

  /// The days the trend means over, which its key entry names: the chart's
  /// own, never the data's, since a series without values holds the default.
  final int averageDays;

  /// The flat lines the chart is defined with, named in the key under the
  /// dates (`lines.md` L83) — also where [series] holds none of them, while
  /// loading or over too few values, so the plot keeps one height. The trend
  /// is [average]'s to name.
  final Set<ComputedLineKind> flatLines;

  /// Data on its way: a spinner in the plot's box and nothing else.
  final bool loading;

  /// The page's message for a chart with nothing to draw (`plot.md` §4),
  /// usually a [SeriesPlotMessage]. A range that only holds no value needs
  /// none: the plot says so with [SeriesPlotWords.noneInRange].
  final Widget? message;

  @override
  State<SeriesPlot> createState() => _SeriesPlotState();
}

class _SeriesPlotState extends State<SeriesPlot> {
  SeriesAxisFit? _fit;
  SeriesPlotGeometry? _geometry;

  @override
  void didUpdateWidget(SeriesPlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameFit(oldWidget, widget)) {
      _fit = null;
      // New data, a range chip or an option: the read day belongs to the
      // old chart, even where no geometry is built for the new one (an
      // empty range, a load).
      _clearCursor();
    }
  }

  /// Clears the cursor after this frame: the readout listens to it too, and
  /// marking it dirty from inside this build is not allowed.
  void _clearCursor() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.cursor.value = null;
    });
  }

  /// Whether [a] and [b] are laid out alike: the data by identity, the
  /// goals, the flat lines, the reference lines' values, slots, range and
  /// options by value. The flat lines move no axis, but a kept fit keeps the
  /// geometry their dashes are part of. The week start moves only a week's
  /// slots, so it counts under [ChartBucket.week] alone; a line's name moves
  /// nothing but the key.
  static bool _sameFit(SeriesPlot a, SeriesPlot b) {
    if (a.startDay != b.startDay ||
        a.endDay != b.endDay ||
        a.average != b.average ||
        a.kind != b.kind ||
        a.bucket != b.bucket ||
        a.bucket == ChartBucket.week && a.weekStart != b.weekStart ||
        a.series.length != b.series.length ||
        a.references.length != b.references.length) {
      return false;
    }
    for (var i = 0; i < a.series.length; i++) {
      final x = a.series[i];
      final y = b.series[i];
      if (!identical(x.data, y.data) ||
          x.goal != y.goal ||
          x.slot != y.slot ||
          x.levels.length != y.levels.length) {
        return false;
      }
      for (var k = 0; k < x.levels.length; k++) {
        if (x.levels[k].kind != y.levels[k].kind ||
            !_sameLine(x.levels[k].value, y.levels[k].value)) {
          return false;
        }
      }
    }
    for (var i = 0; i < a.references.length; i++) {
      if (!_sameLine(a.references[i].value, b.references[i].value)) {
        return false;
      }
    }
    return true;
  }

  /// Whether two lines stand at one number. Two at no finite number are the
  /// same one, off the axis: compared by `==` alone, NaN would build the axis
  /// again on every update.
  static bool _sameLine(double x, double y) =>
      x == y || !x.isFinite && !y.isFinite;

  /// The trend where it is drawn: on a daily chart (DB).
  bool get _average => widget.average && widget.bucket == ChartBucket.day;

  SeriesAxisFit get _currentFit => _fit ??= SeriesAxisFit.of(
    widget.series,
    startDay: widget.startDay,
    endDay: widget.endDay,
    average: _average,
    references: widget.references,
    fromZero: SeriesPlotGeometry.fitsFromZero(widget.kind),
  );

  SeriesPlotGeometry _geometryFor(Size size, double devicePixelRatio) {
    final fit = _currentFit;
    final last = _geometry;
    if (last != null &&
        identical(last.fit, fit) &&
        last.size == size &&
        last.devicePixelRatio == devicePixelRatio) {
      return last;
    }
    final built = SeriesPlotGeometry.build(
      widget.kind,
      series: widget.series,
      fit: fit,
      startDay: widget.startDay,
      endDay: widget.endDay,
      size: size,
      average: _average,
      references: widget.references,
      bucket: widget.bucket,
      weekStart: widget.weekStart,
      devicePixelRatio: devicePixelRatio,
    );
    // A day read on the old geometry — a rotation, a refold — may not
    // stand on the new one.
    if (last != null) _clearCursor();
    return _geometry = built;
  }

  void _read(double x) {
    final day = _geometry?.dayNearest(x);
    if (day != null) widget.cursor.value = day;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final caption = seriesCaptionStyle(scheme);
    var measured = DefaultTextStyle.of(context).style.merge(caption);
    if (MediaQuery.boldTextOf(context)) {
      measured = measured.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final goalStyle = caption.copyWith(
      color: scheme.onSurface,
      fontWeight: FontWeight.w500,
    );
    final measuredGoal = measured.merge(goalStyle);
    final direction = Directionality.of(context);
    final lineHeight = scaler.scale(FormMetrics.captionLineHeight);
    // The goal's glyph grows with the text it stands beside, up to the
    // readout's clamp: at 2.0 a 14 dp flag would read as a speck.
    final glyphSize = scaler
        .clamp(maxScaleFactor: ChartMetrics.readoutMaxTextScale)
        .scale(ChartMetrics.goalGlyphSize);
    final inks = SeriesPlotInks.of(scheme);

    // One layout per distinct text: the gutter, the fit pass and the
    // placement pass read the same widths.
    final widths = <(String, bool), double>{};
    double measure(String text, {bool goal = false}) =>
        widths.putIfAbsent((text, goal), () {
          final painter = TextPainter(
            text: TextSpan(text: text, style: goal ? measuredGoal : measured),
            textScaler: scaler,
            textDirection: direction,
            maxLines: 1,
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width;
        });

    final fit = _currentFit;
    final message =
        widget.message ??
        (fit.isEmpty && !widget.loading
            ? SeriesPlotMessage(title: widget.words.noneInRange)
            : null);
    final quiet = widget.loading || message != null;
    final single = widget.series.length == 1;
    final keyOrder = seriesReferenceOrder(widget.references);
    final computed = [
      for (final kind in ComputedLineKind.values)
        if (kind == ComputedLineKind.trend
            ? _average
            : widget.flatLines.contains(kind))
          kind,
    ];

    // The out-of-reach goal of a lone series stands on the date row (L5);
    // with several the readout and the facts carry it.
    final outside =
        single &&
            (fit.goals.first == SeriesGoalPlace.below ||
                fit.goals.first == SeriesGoalPlace.above)
        ? fit.goals.first
        : null;
    var gutter = 0.0;
    if (!quiet) {
      for (final tick in fit.ticks) {
        gutter = math.max(gutter, measure(widget.words.value(tick)));
      }
      for (var i = 0; i < widget.series.length; i++) {
        final goal = widget.series[i].goal;
        final place = fit.goals[i];
        if (goal == null ||
            !(place == SeriesGoalPlace.inReach || outside != null)) {
          continue;
        }
        gutter = math.max(
          gutter,
          glyphSize +
              ChartMetrics.goalGlyphGap +
              measure(widget.words.value(goal), goal: true),
        );
      }
      for (final (at, reference) in widget.references.indexed) {
        if (fit.references[at] != SeriesGoalPlace.inReach) continue;
        gutter = math.max(
          gutter,
          measure(widget.words.value(reference.value), goal: true),
        );
      }
      gutter += ChartMetrics.gutterGap;
    }

    return Semantics(
      container: true,
      identifier: SemanticsIds.chartPlot,
      label: widget.semanticsLabel,
      child: LayoutBuilder(
        builder: (context, constraints) {
          assert(
            constraints.hasBoundedWidth,
            'SeriesPlot takes its width from its parent',
          );
          final width = constraints.maxWidth;
          final plotWidth = math.max(0.0, width - gutter);
          final geometry = quiet
              ? null
              : _geometryFor(
                  Size(plotWidth, ChartMetrics.plotHeight),
                  devicePixelRatio,
                );
          final labels = <Widget>[];
          final dates = <Widget>[];
          if (geometry != null) {
            // Every goal's and reference line's y, and those whose number is
            // printed: a number nearer than one caption line to one already
            // printed is left out, its line drawn all the same (§17 EK).
            final levelYs = <double>[];
            final printedYs = <double>[];
            bool clear(double y, List<double> ys) =>
                ys.every((other) => (other - y).abs() >= lineHeight);
            bool prints(double y) {
              levelYs.add(y);
              if (!clear(y, printedYs)) return false;
              printedYs.add(y);
              return true;
            }

            for (var i = 0; i < geometry.marks.length; i++) {
              final line = geometry.marks[i];
              final y = line.goalY;
              final goal = line.series.goal;
              if (y == null || goal == null || !prints(y)) continue;
              labels.add(
                Positioned(
                  right: 0,
                  top: y - lineHeight / 2,
                  height: lineHeight,
                  child: _GoalLabel(
                    icon: Icons.flag_rounded,
                    size: glyphSize,
                    ink: inks.of(line.series.slot),
                    text: widget.words.value(goal),
                    style: goalStyle,
                  ),
                ),
              );
            }
            for (final (at, y) in geometry.referenceYs.indexed) {
              if (y == null || !prints(y)) continue;
              labels.add(
                Positioned(
                  right: 0,
                  top: y - lineHeight / 2,
                  height: lineHeight,
                  child: Text(
                    widget.words.value(widget.references[at].value),
                    style: goalStyle,
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              );
            }
            for (var i = 0; i < fit.ticks.length; i++) {
              final y = geometry.gridYs[i];
              if (!clear(y, levelYs)) continue;
              labels.add(
                Positioned(
                  right: 0,
                  top: y - lineHeight / 2,
                  height: lineHeight,
                  child: Text(
                    widget.words.value(fit.ticks[i]),
                    style: caption,
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              );
            }
            for (final label in chartDateLabels(
              startDay: widget.startDay,
              endDay: widget.endDay,
              width: plotWidth,
              xOf: geometry.xOf,
              measure: measure,
              month: widget.words.month,
              monthDay: widget.words.monthDay,
              bucket: widget.bucket,
              weekStart: widget.weekStart,
            )) {
              dates.add(
                Positioned(
                  left: label.left,
                  top: 0,
                  width: label.width,
                  height: lineHeight,
                  // The box is the measured width: a scale the line cannot
                  // hold shrinks the label rather than spill past it.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label.text,
                      style: caption,
                      maxLines: 1,
                      softWrap: false,
                    ),
                  ),
                ),
              );
            }
            final goal = widget.series.first.goal;
            if (outside != null && goal != null) {
              dates.add(
                Positioned(
                  right: 0,
                  top: 0,
                  height: lineHeight,
                  child: _GoalLabel(
                    icon: outside == SeriesGoalPlace.below
                        ? Icons.south_rounded
                        : Icons.north_rounded,
                    size: glyphSize,
                    ink: inks.of(widget.series.first.slot),
                    text: widget.words.value(goal),
                    style: goalStyle,
                  ),
                ),
              );
            }
          }

          final plot = geometry == null
              ? null
              : Positioned(
                  left: 0,
                  top: 0,
                  width: plotWidth,
                  height: ChartMetrics.plotHeight,
                  child: _PlotLayers(
                    geometry: geometry,
                    inks: inks,
                    cursor: widget.cursor,
                    onRead: _read,
                  ),
                );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: ChartMetrics.plotHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ?plot,
                    if (labels.isNotEmpty)
                      Positioned.fill(
                        child: ExcludeSemantics(
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: labels,
                          ),
                        ),
                      ),
                    if (widget.loading)
                      const Center(
                        child: SizedBox.square(
                          dimension: FormMetrics.rowBusyIndicatorSize,
                          child: CircularProgressIndicator(
                            strokeWidth: FormMetrics.rowBusyIndicatorStroke,
                          ),
                        ),
                      )
                    else if (message != null)
                      Center(child: message),
                  ],
                ),
              ),
              const SizedBox(height: ChartMetrics.axisGap),
              SizedBox(
                height: lineHeight,
                child: ExcludeSemantics(
                  child: Stack(clipBehavior: Clip.none, children: dates),
                ),
              ),
              if (computed.isNotEmpty || keyOrder.isNotEmpty)
                const SizedBox(height: ChartMetrics.referenceKeyGap),
              if (computed.isNotEmpty)
                ExcludeSemantics(
                  child: _ComputedKey(
                    kinds: computed,
                    days: widget.averageDays,
                    words: widget.words,
                    // With several series a stroke names a kind alone, so it
                    // takes no series' ink.
                    ink: single
                        ? inks.levelOf(
                            widget.series.first.slot,
                            filled: SeriesPlotGeometry.fillsAlone(widget.kind),
                          )
                        : scheme.onSurfaceVariant,
                    trendInk: !single
                        ? scheme.onSurfaceVariant
                        : SeriesPlotGeometry.fillsAlone(widget.kind)
                        ? inks.strongOf(widget.series.first.slot)
                        : inks.trendOf(widget.series.first.slot),
                    style: caption,
                  ),
                ),
              if (keyOrder.isNotEmpty)
                ExcludeSemantics(
                  child: _ReferenceKey(
                    references: widget.references,
                    order: keyOrder,
                    places: quiet ? null : fit.references,
                    value: widget.words.value,
                    width: width,
                    markSize: glyphSize,
                    ink: inks.referenceInk(
                      overMarks: SeriesPlotGeometry.referencesOver(widget.kind),
                    ),
                    nameStyle: caption,
                    numberStyle: goalStyle,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The two painted layers and the touch that reads a day: the plot in its
/// own `RepaintBoundary`, repainted only on new geometry or inks; the cursor
/// in another, repainted by the notifier alone.
class _PlotLayers extends StatelessWidget {
  const _PlotLayers({
    required this.geometry,
    required this.inks,
    required this.cursor,
    required this.onRead,
  });

  final SeriesPlotGeometry geometry;
  final SeriesPlotInks inks;
  final ValueNotifier<int?> cursor;
  final ValueChanged<double> onRead;

  @override
  Widget build(BuildContext context) {
    // The device's touch slop (8 dp on Android), as the page's own scroll
    // takes it: with the framework default the vertical scroll would win a
    // slanted drag before the plot saw it move.
    final gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      gestures: {
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              () => TapGestureRecognizer(debugOwner: this),
              (recognizer) => recognizer
                ..gestureSettings = gestureSettings
                ..onTapUp = (details) => onRead(details.localPosition.dx),
            ),
        HorizontalDragGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<
              HorizontalDragGestureRecognizer
            >(
              () => HorizontalDragGestureRecognizer(debugOwner: this),
              (recognizer) => recognizer
                ..gestureSettings = gestureSettings
                ..onStart = ((details) => onRead(details.localPosition.dx))
                ..onUpdate = ((details) => onRead(details.localPosition.dx)),
            ),
      },
      child: ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: SeriesPlotPainter(geometry: geometry, inks: inks),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: SeriesCursorPainter(
                  geometry: geometry,
                  inks: inks,
                  cursor: cursor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A goal's glyph in the series ink beside its value: the flag on the goal's
/// line in the labels' column, or the arrow on the date row when the goal
/// lies out of reach (L5).
class _GoalLabel extends StatelessWidget {
  const _GoalLabel({
    required this.icon,
    required this.size,
    required this.ink,
    required this.text,
    required this.style,
  });

  final IconData icon;
  final double size;
  final Color ink;
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: size, color: ink),
        const SizedBox(width: ChartMetrics.goalGlyphGap),
        Text(text, style: style, maxLines: 1, softWrap: false),
      ],
    );
  }
}

/// The computed lines' names under the date row, each beside a piece of its
/// stroke (`lines.md` §6). No number stands here: the data would size the key,
/// and the facts under the plot have them under the same words (L83).
class _ComputedKey extends StatelessWidget {
  const _ComputedKey({
    required this.kinds,
    required this.days,
    required this.words,
    required this.ink,
    required this.trendInk,
    required this.style,
  });

  final List<ComputedLineKind> kinds;
  final int days;
  final SeriesPlotWords words;

  /// The flat lines' ink, and the trend's, each as the plot draws it.
  final Color ink;
  final Color trendInk;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    // The mark's own factor, from a size it is measured at: a scaler need not
    // be linear.
    final scale =
        scaler
            .clamp(maxScaleFactor: ChartMetrics.readoutMaxTextScale)
            .scale(FormMetrics.captionSize) /
        FormMetrics.captionSize;
    return Wrap(
      spacing: scaler.scale(ChartMetrics.referenceKeySpacing),
      children: [
        for (final kind in kinds)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ComputedLineSample(
                kind: kind,
                ink: kind == ComputedLineKind.trend ? trendInk : ink,
                scale: scale,
              ),
              const SizedBox(width: ChartMetrics.legendMarkGap),
              Flexible(
                child: Text(
                  switch (kind) {
                    ComputedLineKind.trend => words.trendOver(days),
                    ComputedLineKind.mean => words.average,
                    ComputedLineKind.median => words.median,
                    ComputedLineKind.extremes => words.extremes,
                  },
                  style: style,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// The reference lines' names and numbers under the date row, the highest
/// first (§17 EJ): each with a piece of its solid line, or an arrow where
/// the line stands above or below the plot.
///
/// Its height follows the chart, the width and the text scale and never the
/// range or its data: every mark has one width, and [places] only picks the
/// glyph.
class _ReferenceKey extends StatelessWidget {
  const _ReferenceKey({
    required this.references,
    required this.order,
    required this.places,
    required this.value,
    required this.width,
    required this.markSize,
    required this.ink,
    required this.nameStyle,
    required this.numberStyle,
  });

  final List<SeriesPlotReference> references;

  /// The entries' indices in [references], from [seriesReferenceOrder].
  final List<int> order;

  /// Where each line stands, null while the plot draws no line.
  final List<SeriesGoalPlace>? places;

  final String Function(double value) value;
  final double width;
  final double markSize;
  final Color ink;
  final TextStyle nameStyle;
  final TextStyle numberStyle;

  /// Every mark's box: the glyph's, which follows the text, and never
  /// narrower than at a scale of 1.0.
  double get _markWidth => math.max(markSize, ChartMetrics.goalGlyphSize);

  @override
  Widget build(BuildContext context) {
    // Both stand between words, so they grow with them.
    final scaler = MediaQuery.textScalerOf(context);
    final numberGap = scaler.scale(ChartMetrics.referenceKeyNumberGap);
    return Wrap(
      spacing: scaler.scale(ChartMetrics.referenceKeySpacing),
      children: [
        for (final at in order)
          _entry(
            references[at],
            places?[at] ?? SeriesGoalPlace.none,
            numberGap,
          ),
      ],
    );
  }

  Widget _entry(
    SeriesPlotReference reference,
    SeriesGoalPlace place,
    double numberGap,
  ) {
    final named = reference.name.isNotEmpty;
    final numberRoom =
        width -
        _markWidth -
        ChartMetrics.legendMarkGap -
        (named ? numberGap : 0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: _markWidth, child: _mark(place)),
        const SizedBox(width: ChartMetrics.legendMarkGap),
        if (named) ...[
          Flexible(
            child: Text(
              reference.name,
              style: nameStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(width: numberGap),
        ],
        // The name yields to the number, which is never cut: one wider than
        // the whole line shrinks to it.
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: math.max(0, numberRoom)),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value(reference.value),
              style: numberStyle,
              maxLines: 1,
              softWrap: false,
            ),
          ),
        ),
      ],
    );
  }

  /// A piece of the line across the whole box: shorter, it would read as a
  /// minus beside "95". Its thickness grows with the box, or at 2.0 it would
  /// be a hair in it.
  Widget _mark(SeriesGoalPlace place) {
    final arrow = switch (place) {
      SeriesGoalPlace.above => Icons.north_rounded,
      SeriesGoalPlace.below => Icons.south_rounded,
      SeriesGoalPlace.inReach || SeriesGoalPlace.none => null,
    };
    if (arrow != null) return Icon(arrow, size: markSize, color: ink);
    return SizedBox(
      height:
          ChartMetrics.referenceKeyDashHeight *
          _markWidth /
          ChartMetrics.goalGlyphSize,
      child: ColoredBox(color: ink),
    );
  }
}

/// The plot's message when it has nothing to draw (`plot.md` §4): a title
/// of at most two lines, a line of at most three — fewer when the title and
/// the action leave less of the plot's box — and an action, so the box
/// never overflows at any text scale. It lives in that box: its height must
/// be bounded. The page brings the words — it
/// knows about notes; the plot only keeps the box.
class SeriesPlotMessage extends StatelessWidget {
  const SeriesPlotMessage({
    super.key,
    required this.title,
    this.line,
    this.action,
  });

  final String title;
  final String? line;

  /// A stock `TextButton`.
  final Widget? action;

  static const int _maxLines = 3;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final line = this.line;
    final action = this.action;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: FormMetrics.labelSize,
            height: FormMetrics.labelLineHeight / FormMetrics.labelSize,
            fontWeight: FontWeight.w500,
            color: scheme.onSurface,
          ),
        ),
        if (line != null)
          Flexible(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final lineHeight = MediaQuery.textScalerOf(
                  context,
                ).scale(FormMetrics.captionLineHeight);
                final lines = math.min(
                  _maxLines,
                  ((constraints.maxHeight - RowMetrics.lineGap) / lineHeight)
                      .floor(),
                );
                if (lines < 1) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: RowMetrics.lineGap),
                  child: Text(
                    line,
                    textAlign: TextAlign.center,
                    maxLines: lines,
                    overflow: TextOverflow.ellipsis,
                    style: seriesCaptionStyle(scheme),
                  ),
                );
              },
            ),
          ),
        ?action,
      ],
    );
  }
}
