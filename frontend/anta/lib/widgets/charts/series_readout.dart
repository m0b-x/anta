import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../constants/chart_metrics.dart';
import '../../constants/semantics_ids.dart';
import '../../models/chart_series_data.dart';
import '../form_rows.dart';
import 'series_plot.dart';
import 'series_plot_geometry.dart';
import 'series_plot_painters.dart';
import 'series_plot_words.dart';

/// The readout above the plot (`plot.md` §5, L8): one slot that shows the
/// latest value at rest ([restingDays]) and the read day while the cursor
/// holds one. It knows nothing of notes.
///
/// The one widget a drag rebuilds, and in a box of one height in both
/// states: nothing on the page moves while a day is read.
///
/// It lays out the card's content [padding] inside its own box, so its
/// close button's 48 dp box — which overhangs the content edge to keep the
/// glyph flush with it (several series) — stays inside the readout and takes
/// every tap on it. The card gives the readout no padding of its own. With
/// several series the box needs `(48 − caption line) / 2` above the content
/// (15 at a text scale of 1.0) and 14 beside it; less pulls the button in
/// rather than let it hang out.
class SeriesReadout extends StatefulWidget {
  const SeriesReadout({
    super.key,
    required this.series,
    required this.cursor,
    required this.startDay,
    required this.endDay,
    required this.words,
    this.average = true,
    this.padding = EdgeInsets.zero,
    this.restingDays,
  });

  final List<SeriesPlotSeries> series;

  /// Per series, in [series]' order, the day the readout names at rest: the
  /// shown window's latest value (`timeframe.md` L51), so a past window does
  /// not sit under a number its plot contradicts. Null — for the whole list
  /// or a series — or a day with no value names the chart's latest (L9).
  final List<int?>? restingDays;

  /// The read day, shared with [SeriesPlot]; the close button clears it.
  final ValueNotifier<int?> cursor;

  /// The range's first day: with [endDay], the window in which a day is on
  /// the trend or not.
  final int startDay;

  /// The range's last day: the reading caption's template is laid out for
  /// it, so the caption block has the same height in both states.
  final int endDay;

  final SeriesPlotWords words;

  /// Whether the reading caption names the trend at a day its line reaches:
  /// one series only, since four more numbers do not fit the slot
  /// (`lines.md` L89).
  final bool average;

  /// The card's content padding, laid out inside the readout's box.
  final EdgeInsets padding;

  /// How many texts the readouts laid out to measure, so a suite can pin
  /// that a drag measures no template it has already measured (§16 DU).
  @visibleForTesting
  static int layouts = 0;

  @override
  State<SeriesReadout> createState() => _SeriesReadoutState();
}

class _SeriesReadoutState extends State<SeriesReadout> {
  final _ReadoutMeasures _measures = _ReadoutMeasures();

  @override
  void didUpdateWidget(SeriesReadout oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new state of the page brings new templates: what was measured for
    // the last one is let go, so the measures never outgrow one readout's.
    _measures.clear();
  }

  @override
  Widget build(BuildContext context) {
    final widget = this.widget;
    return ValueListenableBuilder<int?>(
      valueListenable: widget.cursor,
      builder: (context, day, _) => widget.series.length == 1
          ? _OneSeries(
              series: widget.series.first,
              day: day,
              startDay: widget.startDay,
              endDay: widget.endDay,
              words: widget.words,
              average: widget.average,
              padding: widget.padding,
              restingDay: _restingDayOf(0),
              measures: _measures,
              onClear: _clear,
            )
          : _SeveralSeries(
              series: widget.series,
              day: day,
              endDay: widget.endDay,
              words: widget.words,
              padding: widget.padding,
              restingDayOf: _restingDayOf,
              measures: _measures,
              onClear: _clear,
            ),
    );
  }

  int? _restingDayOf(int at) {
    final days = widget.restingDays;
    return days == null || at >= days.length ? null : days[at];
  }

  void _clear() => widget.cursor.value = null;
}

/// What the readout measured of its fixed texts — the caption templates,
/// the names, the widest values — kept per text and style while the text
/// scale, the bold setting and the direction stand: the readout rebuilds on
/// every cursor day, and none of these move with the day (§16 DU).
class _ReadoutMeasures {
  TextScaler? _scaler;
  bool? _bold;
  TextDirection? _direction;

  /// The one width [_lines] holds counts for: a window dragged wider asks
  /// a new width each frame, and the counts of the last are let go.
  double? _linesWidth;
  final Map<(String, TextStyle), int> _lines = {};
  final Map<(String, TextStyle), double> _widths = {};

  void clear() {
    _lines.clear();
    _widths.clear();
  }

  /// [context]'s scale, bold setting and direction, the measures dropped
  /// where one of them moved.
  ({TextScaler scaler, bool bold, TextDirection direction}) _standFor(
    BuildContext context,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    final bold = MediaQuery.boldTextOf(context);
    final direction = Directionality.of(context);
    if (scaler != _scaler || bold != _bold || direction != _direction) {
      clear();
      _scaler = scaler;
      _bold = bold;
      _direction = direction;
    }
    return (scaler: scaler, bold: bold, direction: direction);
  }

  /// [style] as `Text` paints it under [context]: over the default style,
  /// and bold where the system asks for bold text, as `Text` merges it — a
  /// caption measured without the weight could wrap when painted.
  static TextStyle _paintedOf(
    BuildContext context,
    TextStyle style, {
    required bool bold,
  }) {
    final merged = DefaultTextStyle.of(context).style.merge(style);
    return bold
        ? merged.merge(const TextStyle(fontWeight: FontWeight.bold))
        : merged;
  }

  /// The lines [text] takes at [maxWidth]: the reading caption's guard, so
  /// an unusually long day still keeps the block's height.
  int lines(
    BuildContext context,
    String text,
    TextStyle style,
    double maxWidth,
  ) {
    final (:scaler, :bold, :direction) = _standFor(context);
    if (maxWidth != _linesWidth) {
      _lines.clear();
      _linesWidth = maxWidth;
    }
    final merged = _paintedOf(context, style, bold: bold);
    return _lines[(text, merged)] ??= () {
      SeriesReadout.layouts++;
      final painter = TextPainter(
        text: TextSpan(text: text, style: merged),
        textScaler: scaler,
        textDirection: direction,
      )..layout(maxWidth: maxWidth);
      final lines = painter.computeLineMetrics().length;
      painter.dispose();
      return math.max(1, lines);
    }();
  }

  /// [text]'s width on one line.
  double width(BuildContext context, String text, TextStyle style) {
    final (:scaler, :bold, :direction) = _standFor(context);
    final merged = _paintedOf(context, style, bold: bold);
    return _widths[(text, merged)] ??= () {
      SeriesReadout.layouts++;
      final painter = TextPainter(
        text: TextSpan(text: text, style: merged),
        textScaler: scaler,
        textDirection: direction,
        maxLines: 1,
      )..layout();
      final textWidth = painter.width;
      painter.dispose();
      return textWidth;
    }();
  }
}

/// A series' mark (L14): a circle for slots 1 and 3, a rounded square for
/// slots 2 and 4, in the series ink — what tells the series apart without
/// colour, beside its name in the readout and its facts. It grows with the
/// text scale, as the name beside it does.
class SeriesLegendMark extends StatelessWidget {
  const SeriesLegendMark({super.key, required this.slot});

  final int slot;

  @override
  Widget build(BuildContext context) {
    final ink = SeriesPlotInks.of(Theme.of(context).colorScheme).of(slot);
    final square = slot.isOdd;
    final scaler = MediaQuery.textScalerOf(context);
    return SizedBox.square(
      dimension: scaler.scale(ChartMetrics.legendMarkSize),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ink,
          shape: square ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: square
              ? BorderRadius.circular(
                  scaler.scale(ChartMetrics.legendMarkRadius),
                )
              : null,
        ),
      ),
    );
  }
}

/// The readout's close button (Back to latest): a node of its own, the one
/// part of the readout a screen reader reaches (§8).
FormTrailingButton _closeButton(SeriesPlotWords words, VoidCallback onClear) =>
    FormTrailingButton(
      icon: Icons.close_rounded,
      tooltip: words.backToLatest,
      identifier: SemanticsIds.chartReadoutLatest,
      onPressed: onClear,
    );

TextStyle _numberStyle(
  ColorScheme scheme,
  double size,
  double lineHeight,
  FontWeight weight,
) => TextStyle(
  fontSize: size,
  height: lineHeight / size,
  fontWeight: weight,
  color: scheme.onSurface,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// The index of [day] in [data], or null when the day has no value — a
/// value that is not a finite number is none.
int? _indexOf(ChartSeriesData data, int day) {
  final i = chartDayLowerBound(data.days, day);
  return i < data.days.length && data.days[i] == day && data.values[i].isFinite
      ? i
      : null;
}

/// The index of [data]'s latest finite measured value, or null when it has
/// none: the chart's latest, whatever the range (L9), and never a value
/// dated after today (CI).
int? _latestIndex(ChartSeriesData data) {
  for (var i = data.laterFrom - 1; i >= 0; i--) {
    if (data.values[i].isFinite) return i;
  }
  return null;
}

final Expando<bool> _holdsValues = Expando('chart holds a value');

/// Whether [data] holds any finite value, a later one included: what the
/// cursor can read (CL) and what a cell is sized for. Kept per data
/// instance, as [_widestValue] is: the readout rebuilds on every cursor move.
bool _holdsValue(ChartSeriesData data) =>
    _holdsValues[data] ??= data.values.any((value) => value.isFinite);

/// The index the readout names at rest: [restingDay]'s value where it has
/// one, else [data]'s latest; null only when [data] has no measured value.
int? _restIndex(ChartSeriesData data, int? restingDay) =>
    (restingDay == null ? null : _indexOf(data, restingDay)) ??
    _latestIndex(data);

class _OneSeries extends StatelessWidget {
  const _OneSeries({
    required this.series,
    required this.day,
    required this.startDay,
    required this.endDay,
    required this.words,
    required this.average,
    required this.padding,
    required this.restingDay,
    required this.measures,
    required this.onClear,
  });

  final SeriesPlotSeries series;
  final int? day;
  final int startDay;
  final int endDay;
  final SeriesPlotWords words;
  final bool average;
  final EdgeInsets padding;
  final int? restingDay;
  final _ReadoutMeasures measures;
  final VoidCallback onClear;

  /// The reading caption of [day], its value at [index]; the template for
  /// the caption block's height is the same caption for the range's last day.
  /// A day the trend's line does not reach is its date alone (`lines.md` §8):
  /// a later one (CL), or one alone between two gaps.
  String _readingCaption(int day, int? index) {
    final date = words.date(day);
    final data = series.data;
    final reached =
        average &&
        index != null &&
        chartOnTrend(
          data,
          index,
          chartDayLowerBound(data.days, startDay),
          chartDayLowerBound(data.days, endDay + 1),
        );
    final mean = reached ? chartTrendAt(data, index) : null;
    return mean == null ? date : words.readingTrend(date, words.value(mean));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final caption = seriesCaptionStyle(scheme);
    final data = series.data;
    final latestIndex = _restIndex(data, restingDay);
    final hasValue = latestIndex != null;
    // A chart of only later values has nothing to name at rest, and is
    // still read under the cursor (CL).
    final day = hasValue || _holdsValue(data) ? this.day : null;
    final reading = day != null;
    final index = day == null ? null : _indexOf(data, day);
    final latest = hasValue ? data.values[latestIndex] : null;
    final goal = series.goal;

    final String value;
    if (day != null) {
      value = index == null ? '—' : words.value(data.values[index]);
    } else if (latest != null) {
      value = words.value(latest);
    } else {
      // Only later values: nothing measured to name, said as a fact with no
      // value is, rather than a blank band over a drawn line.
      value = _holdsValue(data) ? '—' : '';
    }
    final toGoal = !reading && goal != null && latest != null
        ? words.signed(goal - latest)
        : null;

    // L15: the large number and the figure beside it stop at 1.3, and the
    // line's height with them; never under the close button's 48 dp.
    final clamped = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: ChartMetrics.readoutMaxTextScale);
    final lineHeight = math.max(
      ChartMetrics.readoutValueHeight,
      clamped.scale(ChartMetrics.readoutValueHeight),
    );
    final valueLine = MediaQuery.withClampedTextScaling(
      maxScaleFactor: ChartMetrics.readoutMaxTextScale,
      child: SizedBox(
        height: lineHeight,
        child: Stack(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(
                      value,
                      maxLines: 1,
                      softWrap: false,
                      style: _numberStyle(
                        scheme,
                        FormMetrics.heroValueSize,
                        FormMetrics.heroValueLineHeight,
                        FontWeight.w400,
                      ),
                    ),
                  ),
                ),
                if (toGoal != null)
                  ExcludeSemantics(
                    child: Text(
                      toGoal,
                      maxLines: 1,
                      style: _numberStyle(
                        scheme,
                        ChartMetrics.factValueSize,
                        ChartMetrics.factValueLineHeight,
                        FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),
            // Out of the baseline row, centred on the line, so the whole
            // 48 dp box lies inside it.
            if (reading)
              Positioned(
                right: 0,
                top: (lineHeight - FormMetrics.trailingButtonSize) / 2,
                child: _closeButton(words, onClear),
              ),
          ],
        ),
      ),
    );

    // The block is as tall as the resting caption or a reading caption for
    // the range's last day, whichever is taller, in both states.
    final lastDay = hasValue ? data.days[latestIndex] : endDay;
    final resting = Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: FormMetrics.gap,
      children: [
        Text(words.latestOn(words.date(lastDay)), style: caption),
        if (goal != null)
          Text(words.toGoalOf(words.value(goal)), style: caption),
      ],
    );
    // With the trend on, the template is the long caption with or without
    // a value: laid out as the bare date while the notes are read, it grew
    // the card by a caption line when the data landed (L20). A mean written
    // longer than the stand-in is laid out as itself.
    final String template;
    if (average) {
      final mean = hasValue ? chartTrendAt(data, latestIndex) : null;
      final standIn = words.value(ChartMetrics.readoutTemplateMean);
      final written = mean == null ? standIn : words.value(mean);
      template = words.readingTrend(
        words.date(endDay),
        written.length > standIn.length ? written : standIn,
      );
    } else {
      // Over weeks or months the widest bucket name: a New-Year week is
      // wider than the last one (L74).
      template = words.widestDate?.call(endDay) ?? words.date(endDay);
    }
    final captionBlock = LayoutBuilder(
      builder: (context, constraints) {
        final lines = measures.lines(
          context,
          template,
          caption,
          constraints.maxWidth,
        );
        return Stack(
          // The full width, so the goal caption stands at the trailing end.
          fit: StackFit.passthrough,
          children: [
            Visibility(
              visible: hasValue && !reading,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: resting,
            ),
            Visibility(
              visible: false,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Text(template, style: caption),
            ),
            if (day != null)
              Positioned.fill(
                child: Text(
                  _readingCaption(day, index),
                  style: caption,
                  maxLines: lines,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        );
      },
    );

    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          valueLine,
          ExcludeSemantics(child: captionBlock),
        ],
      ),
    );
  }
}

final Expando<double> _widestValues = Expando('chart widest value');

/// The value of [data] whose text is longest — the most digits, decimals
/// and sign — so the cells fold by what any day could show and never
/// between rest and reading. Kept per data instance: a drag measures it
/// once.
double _widestValue(ChartSeriesData data) => _widestValues[data] ??= () {
  var widest = 0.0;
  var widestLength = -1;
  for (final value in data.values) {
    if (!value.isFinite) continue;
    final magnitude = value.abs();
    final digits = magnitude < 1
        ? 1
        : (math.log(magnitude) / math.ln10).floor() + 1;
    // In doubles: a finite value can still lie past an int's range.
    final hundredths = (magnitude * 100).roundToDouble();
    final decimals = hundredths % 100 == 0
        ? 0
        : hundredths % 10 == 0
        ? 1
        : 2;
    final length =
        digits + (decimals > 0 ? decimals + 1 : 0) + (value < 0 ? 1 : 0);
    if (length > widestLength) {
      widestLength = length;
      widest = value;
    }
  }
  return widest;
}();

class _SeveralSeries extends StatelessWidget {
  const _SeveralSeries({
    required this.series,
    required this.day,
    required this.endDay,
    required this.words,
    required this.padding,
    required this.restingDayOf,
    required this.measures,
    required this.onClear,
  });

  final List<SeriesPlotSeries> series;
  final int? day;
  final int endDay;
  final SeriesPlotWords words;
  final EdgeInsets padding;
  final int? Function(int at) restingDayOf;
  final _ReadoutMeasures measures;
  final VoidCallback onClear;

  String _valueOf(ChartSeriesData data, int at, int? day) {
    final index = day == null
        ? _restIndex(data, restingDayOf(at))
        : _indexOf(data, day);
    return index == null ? '—' : words.value(data.values[index]);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final caption = seriesCaptionStyle(scheme);
    final valueStyle = _numberStyle(
      scheme,
      ChartMetrics.multiValueSize,
      ChartMetrics.multiValueLineHeight,
      FontWeight.w400,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final day = this.day;
    final lineHeight = scaler.scale(FormMetrics.captionLineHeight);

    // The glyph flush with the content's edge and the 48 dp box over the
    // padding, so the cells keep the full width; the box is clamped inside
    // the readout, where every tap on it lands.
    final overhang =
        (FormMetrics.trailingButtonSize - FormMetrics.trailingIconSize) / 2;
    // The caption as one series' (`bars.md` §5): as many lines as "Latest"
    // or the widest name a read can show take — a New-Year week at 2.0 —
    // in both states, and short of the close button's box on every line.
    final template = words.widestDate?.call(endDay) ?? words.date(endDay);
    final captionLine = Padding(
      padding: EdgeInsets.only(
        right:
            FormMetrics.trailingButtonSize - math.min(padding.right, overhang),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final lines = math.max(
            measures.lines(context, template, caption, constraints.maxWidth),
            measures.lines(
              context,
              words.latest,
              caption,
              constraints.maxWidth,
            ),
          );
          return SizedBox(
            height: lines * lineHeight,
            child: ExcludeSemantics(
              child: Text(
                day == null ? words.latest : words.date(day),
                style: caption,
                maxLines: lines,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          );
        },
      ),
    );

    final cells = LayoutBuilder(
      builder: (context, constraints) {
        final n = series.length;
        final width = constraints.maxWidth;
        final across = (width - (n - 1) * ChartMetrics.factGap) / n;
        // Folded by the names and the widest values any day could show,
        // never by the day read: rest and reading fold alike.
        final markRoom =
            scaler.scale(ChartMetrics.legendMarkSize) +
            ChartMetrics.legendMarkGap;
        final fits = series.every((s) {
          final value = _holdsValue(s.data)
              ? words.value(_widestValue(s.data))
              : '—';
          return measures.width(context, value, valueStyle) <= across &&
              markRoom + measures.width(context, s.name, caption) <= across;
        });
        final cellWidth = fits ? across : (width - ChartMetrics.factGap) / 2;
        return Wrap(
          spacing: ChartMetrics.factGap,
          runSpacing: ChartMetrics.factGap,
          children: [
            for (final (at, s) in series.indexed)
              SizedBox(
                width: cellWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        SeriesLegendMark(slot: s.slot),
                        const SizedBox(width: ChartMetrics.legendMarkGap),
                        Flexible(
                          child: Text(
                            s.name,
                            style: caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      _valueOf(s.data, at, day),
                      style: valueStyle,
                      maxLines: 1,
                      softWrap: false,
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );

    return Stack(
      children: [
        Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              captionLine,
              const SizedBox(height: ChartMetrics.multiCaptionGap),
              ExcludeSemantics(child: cells),
            ],
          ),
        ),
        if (day != null)
          Positioned(
            right: math.max(0.0, padding.right - overhang),
            top: math.max(
              0.0,
              padding.top + (lineHeight - FormMetrics.trailingButtonSize) / 2,
            ),
            child: _closeButton(words, onClear),
          ),
      ],
    );
  }
}
