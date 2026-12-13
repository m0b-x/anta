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
/// chart's latest value at rest and the read day while the cursor holds
/// one. It knows nothing of notes.
///
/// The one widget a drag rebuilds, and in a box of one height in both
/// states: nothing on the page moves while a day is read.
class SeriesReadout extends StatelessWidget {
  const SeriesReadout({
    super.key,
    required this.series,
    required this.cursor,
    required this.endDay,
    required this.words,
    this.average = true,
  });

  final List<SeriesPlotSeries> series;

  /// The read day, shared with [SeriesPlot]; the close button clears it.
  final ValueNotifier<int?> cursor;

  /// The range's last day: the reading caption's template is laid out for
  /// it, so the caption block has the same height in both states.
  final int endDay;

  final SeriesPlotWords words;

  /// Whether the reading caption names the day's 7-day average.
  final bool average;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int?>(
      valueListenable: cursor,
      builder: (context, day, _) => series.length == 1
          ? _OneSeries(
              series: series.first,
              day: day,
              endDay: endDay,
              words: words,
              average: average,
              onClear: _clear,
            )
          : _SeveralSeries(
              series: series,
              day: day,
              words: words,
              onClear: _clear,
            ),
    );
  }

  void _clear() => cursor.value = null;
}

/// A series' mark (L14): a circle for slots 1 and 3, a rounded square for
/// slots 2 and 4, in the series ink — what tells the series apart without
/// colour, beside its name in the readout and its facts.
class SeriesLegendMark extends StatelessWidget {
  const SeriesLegendMark({super.key, required this.slot});

  final int slot;

  @override
  Widget build(BuildContext context) {
    final ink = SeriesPlotInks.of(Theme.of(context).colorScheme).of(slot);
    final square = slot.isOdd;
    return SizedBox.square(
      dimension: ChartMetrics.legendMarkSize,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ink,
          shape: square ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: square
              ? BorderRadius.circular(ChartMetrics.legendMarkRadius)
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

/// The index of [day] in [data], or null when the day has no value.
int? _indexOf(ChartSeriesData data, int day) {
  final i = chartDayLowerBound(data.days, day);
  return i < data.days.length && data.days[i] == day ? i : null;
}

class _OneSeries extends StatelessWidget {
  const _OneSeries({
    required this.series,
    required this.day,
    required this.endDay,
    required this.words,
    required this.average,
    required this.onClear,
  });

  final SeriesPlotSeries series;
  final int? day;
  final int endDay;
  final SeriesPlotWords words;
  final bool average;
  final VoidCallback onClear;

  /// The reading caption of [day] at [index].
  String _readingCaption(int day, int? index) {
    final date = words.date(day);
    if (!average || index == null) return date;
    final data = series.data;
    final from = chartDayLowerBound(
      data.days,
      day - (ChartSeriesData.averageDays - 1),
    );
    final mean = chartRoundedAverage(
      data.average[index],
      data.values,
      from,
      index + 1,
    );
    return words.readingAverage(date, words.value(mean));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final caption = seriesCaptionStyle(scheme);
    final data = series.data;
    final hasValue = data.days.isNotEmpty;
    final day = hasValue ? this.day : null;
    final reading = day != null;
    final index = day == null ? null : _indexOf(data, day);
    final latest = hasValue ? data.values.last : null;
    final goal = series.goal;

    final String value;
    if (day != null) {
      value = index == null ? '—' : words.value(data.values[index]);
    } else {
      value = latest == null ? '' : words.value(latest);
    }
    final toGoal = !reading && goal != null && latest != null
        ? words.signed(goal - latest)
        : null;

    // L15: the large number and the figure beside it stop at 1.3, and the
    // line's height with them.
    final clamped = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: ChartMetrics.readoutMaxTextScale);
    final valueLine = MediaQuery.withClampedTextScaling(
      maxScaleFactor: ChartMetrics.readoutMaxTextScale,
      child: SizedBox(
        height: clamped.scale(ChartMetrics.readoutValueHeight),
        child: Row(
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
            if (reading) _closeButton(words, onClear),
          ],
        ),
      ),
    );

    // The block is as tall as the resting caption or a reading caption for
    // the range's last day, whichever is taller, in both states.
    final lastDay = hasValue ? data.days.last : endDay;
    final resting = Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: FormMetrics.gap,
      children: [
        Text(words.latestOn(words.date(lastDay)), style: caption),
        if (goal != null)
          Text(words.toGoalOf(words.value(goal)), style: caption),
      ],
    );
    final template = average && hasValue
        ? words.readingAverage(
            words.date(endDay),
            words.value(
              chartRoundedAverage(
                data.average.last,
                data.values,
                math.max(0, data.days.length - ChartSeriesData.averageDays),
                data.days.length,
              ),
            ),
          )
        : words.date(endDay);
    final captionBlock = LayoutBuilder(
      builder: (context, constraints) {
        final lines = _lineCount(context, template, caption, constraints);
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        valueLine,
        ExcludeSemantics(child: captionBlock),
      ],
    );
  }

  /// The lines [text] takes at the block's width: the reading caption's
  /// guard, so an unusually long day still keeps the block's height.
  static int _lineCount(
    BuildContext context,
    String text,
    TextStyle style,
    BoxConstraints constraints,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
    )..layout(maxWidth: constraints.maxWidth);
    final lines = painter.computeLineMetrics().length;
    painter.dispose();
    return math.max(1, lines);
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
    final magnitude = value.abs();
    final digits = magnitude < 1
        ? 1
        : (math.log(magnitude) / math.ln10).floor() + 1;
    final hundredths = (magnitude * 100).round();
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
    required this.words,
    required this.onClear,
  });

  final List<SeriesPlotSeries> series;
  final int? day;
  final SeriesPlotWords words;
  final VoidCallback onClear;

  String _valueOf(ChartSeriesData data, int? day) {
    if (data.days.isEmpty) return '—';
    if (day == null) return words.value(data.values.last);
    final index = _indexOf(data, day);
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

    final captionLine = SizedBox(
      height: lineHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: Text(
                day == null ? words.latest : words.date(day),
                style: caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          if (day != null)
            // The glyph flush with the content's edge, its 48 dp box over
            // the card's padding, so the cells keep the full width.
            Positioned(
              right:
                  -(FormMetrics.trailingButtonSize -
                      FormMetrics.trailingIconSize) /
                  2,
              top: (lineHeight - FormMetrics.trailingButtonSize) / 2,
              child: _closeButton(words, onClear),
            ),
        ],
      ),
    );

    final cells = LayoutBuilder(
      builder: (context, constraints) {
        final n = series.length;
        final width = constraints.maxWidth;
        final across = (width - (n - 1) * ChartMetrics.factGap) / n;
        final measured = DefaultTextStyle.of(context).style.merge(valueStyle);
        final direction = Directionality.of(context);
        var fits = true;
        for (final s in series) {
          final text = s.data.days.isEmpty
              ? '—'
              : words.value(_widestValue(s.data));
          final painter = TextPainter(
            text: TextSpan(text: text, style: measured),
            textScaler: scaler,
            textDirection: direction,
            maxLines: 1,
          )..layout();
          final textWidth = painter.width;
          painter.dispose();
          if (textWidth > across) {
            fits = false;
            break;
          }
        }
        final cellWidth = fits ? across : (width - ChartMetrics.factGap) / 2;
        return Wrap(
          spacing: ChartMetrics.factGap,
          runSpacing: ChartMetrics.factGap,
          children: [
            for (final s in series)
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
                      _valueOf(s.data, day),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        captionLine,
        const SizedBox(height: ChartMetrics.multiCaptionGap),
        ExcludeSemantics(child: cells),
      ],
    );
  }
}
