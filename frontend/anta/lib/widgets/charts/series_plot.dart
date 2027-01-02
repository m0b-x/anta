import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/chart_limits.dart';
import '../../constants/chart_metrics.dart';
import '../../constants/form_metrics.dart';
import '../../constants/row_metrics.dart';
import '../../constants/semantics_ids.dart';
import '../../models/saved_chart.dart' show ChartBucket, ChartKind;
import '../focus_ring.dart';
import 'computed_line_sample.dart';
import 'device_pixel_aligned.dart';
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

/// The day a chart is read at on the Mac, for its [SeriesPlot] and its readout
/// together: the one that is held, which is the cursor they have on the phone
/// too, or else the one the pointer passes over. A pointer that moves on, or
/// away, leaves a held day alone.
class SeriesPlotReading extends ChangeNotifier
    implements ValueListenable<int?> {
  /// Over [held], which stays its owner's to clear and to dispose of, after
  /// this.
  SeriesPlotReading(this.held) {
    held.addListener(notifyListeners);
  }

  final ValueNotifier<int?> held;

  bool get isHeld => held.value != null;

  /// The day under the pointer, null while it is elsewhere.
  int? get passing => _passing;
  int? _passing;
  set passing(int? day) {
    if (day == _passing) return;
    _passing = day;
    if (!isHeld) notifyListeners();
  }

  @override
  int? get value => held.value ?? _passing;

  /// Lets go of what a chart that now shows [series] from [startDay] to [endDay]
  /// has no value on. A held day it has stays: the chart reads its notes again
  /// by itself, behind another app too (K24 of
  /// `docs/macos-counters-charts.md`), and whoever shows another period lets go
  /// of it. The day the pointer passes goes with its period
  /// ([isSamePeriod] false), for another day is under the pointer by then.
  ///
  /// For the owner of the chart's readout and plot to call before they build:
  /// after it a frame would name a day that has gone.
  void keepTo(
    List<SeriesPlotSeries> series, {
    required int startDay,
    required int endDay,
    required bool isSamePeriod,
  }) {
    bool isThere(int? day) {
      if (day == null || day < startDay || day > endDay) return false;
      return series.any((one) {
        final at = chartDayLowerBound(one.data.days, day);
        return at < one.data.days.length &&
            one.data.days[at] == day &&
            one.data.values[at].isFinite;
      });
    }

    if (!isSamePeriod || !isThere(_passing)) passing = null;
    if (isHeld && !isThere(held.value)) held.value = null;
  }

  @override
  void dispose() {
    held.removeListener(notifyListeners);
    super.dispose();
  }
}

/// The plot of a chart's series (`docs/note-charts-specs/plot.md`): the
/// painted plot, the value labels' column and the date row, in a box of
/// [ChartMetrics.plotHeight] plus one caption line at every text scale, and
/// under it the key of what the plot itself does not name (`polish.md` L96).
///
/// A kit that knows nothing of notes (T): it takes [ChartSeriesData]
/// through [series], the range as two days and the words it shows. The
/// geometry is built only when the data, the range, the size or an option
/// changes; the plot repaints only on new geometry or new inks, and the
/// cursor — a day read by a tap or a horizontal drag — is a second layer
/// driven by [cursor] alone (§4.7).
///
/// With a [reading] it is the Mac's: the pointer reads a day as it passes, a
/// click, a drag and the keys hold one, and a held day outlives new data and a
/// new size (`docs/macos-counters-charts-spec.md` §3).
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
    this.reading,
    this.readingSentence,
    this.onStep,
  });

  /// In the chart's order: the first is drawn on top.
  final List<SeriesPlotSeries> series;

  /// The chart's reference lines, in the order they were added, which breaks a
  /// tie between two at one number in the label column and in the key.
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

  /// The flat lines the chart is defined with, which several series' key names
  /// — also where [series] holds none of them, while loading or over too few
  /// values, so the plot keeps one height. One value's say their names where
  /// they end and take no entry (`polish.md` L94, L96). The trend is
  /// [average]'s to name.
  final Set<ComputedLineKind> flatLines;

  /// Data on its way: a spinner in the plot's box and nothing else.
  final bool loading;

  /// The page's message for a chart with nothing to draw (`plot.md` §4),
  /// usually a [SeriesPlotMessage]. A range that only holds no value needs
  /// none: the plot says so with [SeriesPlotWords.noneInRange].
  final Widget? message;

  /// The Mac's reading over [cursor]; null on the phone, where a day is read
  /// by a finger and every one of them is held.
  final SeriesPlotReading? reading;

  /// What the readout says on a day, or at rest for null, in a sentence: the
  /// plot's value to a screen reader, and what it is told of a day once that
  /// is held. Null where it says nothing. Read with a [reading] alone.
  final String? Function(int? day)? readingSentence;

  /// Shows the period before this one (-1) or after it (1), for Page Up and
  /// Page Down. Read with a [reading] alone.
  final ValueChanged<int>? onStep;

  @override
  State<SeriesPlot> createState() => _SeriesPlotState();
}

class _SeriesPlotState extends State<SeriesPlot> {
  SeriesAxisFit? _fit;
  SeriesPlotGeometry? _geometry;

  /// [_days], kept with the fit.
  Int32List? _kept;

  /// On the Mac, what has the keys after a click, and hears every key the plot
  /// takes: a stop of Tab lies within it, whose ring a click does not ask for.
  final FocusNode _keys = FocusNode(
    debugLabel: 'SeriesPlot keys',
    skipTraversal: true,
  );
  final FocusNode _stop = FocusNode(debugLabel: 'SeriesPlot');

  /// The day a screen reader was told of last, so that it hears of one once.
  int? _told;

  /// Where on the plot the mouse was pressed, and whether that press has
  /// travelled far enough to be a drag.
  double _pressedAt = 0;
  bool _isDrag = false;

  @override
  void dispose() {
    _stop.dispose();
    _keys.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(SeriesPlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameFit(oldWidget, widget)) {
      _fit = null;
      _kept = null;
      // New data, a range chip or an option: the read day belongs to the
      // old chart, even where no geometry is built for the new one (an
      // empty range, a load). On the Mac [SeriesPlotReading.keepTo] has said
      // what stays.
      if (widget.reading == null) _clearCursor();
    }
  }

  /// Clears the cursor after this frame: the readout listens to it too, and
  /// marking it dirty from inside this build is not allowed.
  void _clearCursor() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.cursor.value = null;
    });
  }

  /// The days of the period that have a value, in order: where the cursor may
  /// rest, as the geometry's marks have them. None while no plot is drawn.
  Int32List get _days => widget.loading || widget.message != null
      ? _noDays
      : _kept ??= _valueDays();
  static final Int32List _noDays = Int32List(0);

  Int32List _valueDays() {
    final days = <int>{};
    for (final (at, one) in widget.series.indexed) {
      final (first, end) = _currentFit.windows[at];
      for (var i = first; i < end; i++) {
        if (one.data.values[i].isFinite) days.add(one.data.days[i]);
      }
    }
    return Int32List.fromList(days.toList()..sort());
  }

  /// The period's latest day, which the readout names at rest: none that is
  /// still to come, unless there are only such.
  int? get _latest {
    if (_days.isEmpty) return null;
    int? latest;
    for (final (at, one) in widget.series.indexed) {
      final (first, end) = _currentFit.windows[at];
      for (var i = math.min(end, one.data.laterFrom) - 1; i >= first; i--) {
        if (!one.data.values[i].isFinite) continue;
        latest = math.max(latest ?? one.data.days[i], one.data.days[i]);
        break;
      }
    }
    return latest ?? _days.last;
  }

  /// The day with a value before [from] (-1) or after it (1); at an end of the
  /// period that end.
  int? _beside(int? from, int step) {
    final days = _days;
    if (days.isEmpty || from == null) return null;
    final at = chartDayLowerBound(days, from);
    final to = step < 0
        ? at - 1
        : at < days.length && days[at] == from
        ? at + 1
        : at;
    return days[to.clamp(0, days.length - 1)];
  }

  /// Holds [day], and has a screen reader told of it where [isTold]: a run of
  /// repeated keys tells of its last one, and a reader that moved the day
  /// itself says the new value by itself.
  void _hold(int day, {bool isTold = true}) {
    if (widget.cursor.value == null) _told = null;
    widget.cursor.value = day;
    if (isTold) _tell();
  }

  void _tell() {
    final day = widget.cursor.value;
    if (day == null || day == _told) return;
    _told = day;
    if (widget.readingSentence?.call(day) case final sentence?) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        sentence,
        Directionality.of(context),
      );
    }
  }

  void _letGo() => widget.cursor.value = null;

  /// The pointer passes over the plot at [x]; null once it has left.
  void _pass(double? x) =>
      widget.reading?.passing = x == null ? null : _geometry?.dayNearest(x);

  void _takeKeys() {
    if (!_keys.hasFocus) _keys.requestFocus();
  }

  void _click(double x) {
    _takeKeys();
    final day = _geometry?.dayNearest(x);
    if (day == null) return;
    day == widget.cursor.value ? _letGo() : _hold(day);
  }

  void _pressAt(double x) {
    _pressedAt = x;
    _isDrag = false;
  }

  void _dragTo(double x) {
    _isDrag = _isDrag || (x - _pressedAt).abs() >= ChartMetrics.plotClickTravel;
    if (!_isDrag) return;
    _takeKeys();
    final day = _geometry?.dayNearest(x);
    if (day != null) _hold(day, isTold: false);
  }

  /// The mouse let go at [x], [isOver] the plot or dragged off it. Once it has,
  /// the day under it is passed again, which no move told of while it dragged.
  void _dragEnd(double x, {required bool isOver}) {
    _pass(isOver ? x : null);
    _isDrag ? _tell() : _click(x);
  }

  static final Set<LogicalKeyboardKey> _dayKeys = {
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.home,
    LogicalKeyboardKey.end,
  };

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    if (keys.isMetaPressed ||
        keys.isControlPressed ||
        keys.isAltPressed ||
        keys.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (event is! KeyDownEvent || widget.cursor.value == null) {
        return KeyEventResult.ignored;
      }
      _letGo();
      return KeyEventResult.handled;
    }
    final step = switch (key) {
      LogicalKeyboardKey.pageUp => -1,
      LogicalKeyboardKey.pageDown => 1,
      _ => null,
    };
    if (step != null) {
      final onStep = widget.onStep;
      if (onStep == null) return KeyEventResult.ignored;
      if (event is KeyDownEvent) onStep(step);
      return KeyEventResult.handled;
    }
    final day = switch (key) {
      LogicalKeyboardKey.arrowLeft => _beside(_shown, -1),
      LogicalKeyboardKey.arrowRight => _beside(_shown, 1),
      LogicalKeyboardKey.home => _days.firstOrNull,
      LogicalKeyboardKey.end => _latest,
      _ => null,
    };
    // The plot takes these without a value too: passed on, an arrow would move
    // the focus off it, and Page Up could no longer step out of the period.
    if (day == null) {
      return _dayKeys.contains(key)
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    if (event is KeyUpEvent) {
      _tell();
      return KeyEventResult.handled;
    }
    if (_keys.hasPrimaryFocus) _stop.requestFocus();
    _hold(day, isTold: event is KeyDownEvent);
    return KeyEventResult.handled;
  }

  /// The day the readout is on: the one that is read, or the latest.
  int? get _shown => widget.reading?.value ?? _latest;

  /// The plot as one node. On the Mac it is a slider too, over the days that
  /// have a value: it says the held one and never one the pointer passes, but
  /// steps on from that one, as the keys do.
  Widget _spoken(Widget child) {
    if (widget.reading == null) {
      return Semantics(
        container: true,
        identifier: SemanticsIds.chartPlot,
        label: widget.semanticsLabel,
        child: child,
      );
    }
    return ValueListenableBuilder<int?>(
      valueListenable: widget.reading!,
      builder: (context, shown, child) {
        String? said(int? day) => widget.readingSentence?.call(day);
        final from = shown ?? _latest;
        final earlier = _beside(from, -1);
        final later = _beside(from, 1);
        final isSlider = earlier != null && later != null;
        // None at rest while every value is still to come; the values beside it
        // are then not said either, which semantics asks for.
        final value = isSlider ? said(widget.cursor.value) : null;
        void move(int day) {
          _hold(day, isTold: false);
          _told = day;
        }

        return Semantics(
          container: true,
          identifier: SemanticsIds.chartPlot,
          label: widget.semanticsLabel,
          slider: isSlider,
          value: value,
          decreasedValue: value == null ? null : said(earlier),
          increasedValue: value == null ? null : said(later),
          onDecrease: isSlider ? () => move(earlier) : null,
          onIncrease: isSlider ? () => move(later) : null,
          child: child,
        );
      },
      child: child,
    );
  }

  /// [plot] in its height, which has the keys on the Mac in every state: one
  /// that lost them over an empty period could not step out of it.
  Widget _keyed(Widget plot) {
    final box = SizedBox(height: ChartMetrics.plotHeight, child: plot);
    if (widget.reading == null) return box;
    return Focus(
      focusNode: _keys,
      includeSemantics: false,
      onKeyEvent: _onKey,
      child: FocusRing(
        borderRadius: const BorderRadius.all(
          Radius.circular(ChartMetrics.plotFocusRadius),
        ),
        child: Focus(focusNode: _stop, child: box),
      ),
    );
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

  SeriesPlotGeometry _geometryFor(
    Size size,
    double devicePixelRatio,
    double labelPitch,
  ) {
    final fit = _currentFit;
    final last = _geometry;
    if (last != null &&
        identical(last.fit, fit) &&
        last.size == size &&
        last.devicePixelRatio == devicePixelRatio &&
        last.labelPitch == labelPitch) {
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
      labelPitch: labelPitch,
    );
    // A day read on the old geometry — a rotation, a refold — may not
    // stand on the new one. The Mac keeps it: a window is resized by hand, and
    // a day is the same day at every width.
    if (last != null && widget.reading == null) _clearCursor();
    return _geometry = built;
  }

  void _read(double x) {
    final day = _geometry?.dayNearest(x);
    if (day != null) widget.cursor.value = day;
  }

  /// The number a flat line of [series] says where it ends, written as the
  /// facts write it: the average and the median rounded by the window's
  /// measured values, the low and the high as they are.
  String _levelNumber(
    SeriesPlotSeries series,
    SeriesPlotLevel level,
    (int, int) window,
  ) {
    final data = series.data;
    return widget.words.value(switch (level.kind) {
      SeriesPlotLevelKind.mean ||
      SeriesPlotLevelKind.median => chartRoundedAverage(
        level.value,
        data.values,
        window.$1,
        math.min(window.$2, data.laterFrom),
      ),
      SeriesPlotLevelKind.low || SeriesPlotLevelKind.high => level.value,
    });
  }

  String _levelName(SeriesPlotLevelKind kind) => switch (kind) {
    SeriesPlotLevelKind.mean => widget.words.average,
    SeriesPlotLevelKind.median => widget.words.median,
    SeriesPlotLevelKind.low => widget.words.low,
    SeriesPlotLevelKind.high => widget.words.high,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // The label column and the date row stop growing with the text (L104), and
    // the goal's glyph with them.
    final scaler = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: ChartMetrics.readoutMaxTextScale);
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final caption = seriesCaptionStyle(scheme);
    final goalStyle = caption.copyWith(
      color: scheme.onSurface,
      fontWeight: FontWeight.w500,
    );
    final ambient = DefaultTextStyle.of(context).style;
    final bold = MediaQuery.boldTextOf(context)
        ? const TextStyle(fontWeight: FontWeight.bold)
        : null;
    final measured = ambient.merge(caption).merge(bold);
    final measuredGoal = ambient.merge(goalStyle).merge(bold);
    final direction = Directionality.of(context);
    final inks = SeriesPlotInks.of(scheme);
    final fit = _currentFit;

    // Past nine lines the column's text shrinks until each has its label
    // (L112); the date row under it keeps its size.
    final lineLabels = seriesPlotLineLabels(widget.kind, widget.series, fit);
    final columnScaler = lineLabels == 0
        ? scaler
        : scaler.clamp(
            maxScaleFactor: math.min(
              ChartMetrics.readoutMaxTextScale,
              (ChartMetrics.plotHeight + ChartMetrics.axisGap) /
                  (FormMetrics.captionLineHeight * (lineLabels - 0.5)),
            ),
          );
    final lineHeight = scaler.scale(FormMetrics.captionLineHeight);
    final labelHeight = columnScaler.scale(FormMetrics.captionLineHeight);

    // One layout per distinct text and size, words in the caption's style
    // before a number in the goal's: the gutter, the fit pass and the placement
    // pass read the same widths.
    final widths = <(TextScaler, String, String), double>{};
    double widthOf(TextScaler scaler, String text, [String number = '']) =>
        widths.putIfAbsent((scaler, text, number), () {
          final painter = TextPainter(
            text: TextSpan(
              text: text,
              style: measured,
              children: [
                if (number.isNotEmpty)
                  TextSpan(text: number, style: measuredGoal),
              ],
            ),
            textScaler: scaler,
            textDirection: direction,
            maxLines: 1,
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width;
        });
    double glyphOf(TextScaler scaler) =>
        scaler.scale(ChartMetrics.goalGlyphSize);
    double bearingOf(TextScaler scaler) =>
        ChartMetrics.goalGlyphBearing *
        glyphOf(scaler) /
        ChartMetrics.goalGlyphSize;

    final message =
        widget.message ??
        (fit.isEmpty && !widget.loading
            ? SeriesPlotMessage(title: widget.words.noneInRange)
            : null);
    final quiet = widget.loading || message != null;
    final single = widget.series.length == 1;
    final keyOrder = seriesReferenceOrder(widget.references);
    // One value's flat lines are named where they end, so its key holds what
    // the plot cannot say (L96).
    final computed = [
      for (final kind in ComputedLineKind.values)
        if (kind == ComputedLineKind.trend
            ? _average
            : !single && widget.flatLines.contains(kind))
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
    // The label column's widest text: of what stands there whatever the flat
    // lines say, and of theirs with their numbers and without. The goal out of
    // reach needs the room on the date row but is none of the column's text.
    var widest = 0.0;
    var widestOutside = 0.0;
    var widestNames = 0.0;
    var widestNumbered = 0.0;
    final levelNumbers = <String>[];
    if (!quiet) {
      for (final tick in fit.ticks) {
        widest = math.max(
          widest,
          widthOf(columnScaler, widget.words.value(tick)),
        );
      }
      for (var i = 0; i < widget.series.length; i++) {
        final goal = widget.series[i].goal;
        final inReach = fit.goals[i] == SeriesGoalPlace.inReach;
        if (goal == null || !inReach && outside == null) continue;
        final on = inReach ? columnScaler : scaler;
        final labelWidth =
            glyphOf(on) -
            bearingOf(on) +
            ChartMetrics.goalGlyphGap +
            widthOf(on, '', widget.words.value(goal));
        if (inReach) {
          widest = math.max(widest, labelWidth);
        } else {
          widestOutside = labelWidth;
        }
      }
      for (final (at, reference) in widget.references.indexed) {
        if (fit.references[at] != SeriesGoalPlace.inReach) continue;
        widest = math.max(
          widest,
          widthOf(columnScaler, '', widget.words.value(reference.value)),
        );
      }
      if (single) {
        final series = widget.series.first;
        for (final level in series.levels) {
          final finite = level.value.isFinite;
          final number = finite
              ? _levelNumber(series, level, fit.windows.first)
              : '';
          levelNumbers.add(number);
          if (!finite) continue;
          final name = _levelName(level.kind);
          widestNames = math.max(widestNames, widthOf(columnScaler, name));
          widestNumbered = math.max(
            widestNumbered,
            widthOf(columnScaler, '$name ', number),
          );
        }
      }
    }

    return _spoken(
      LayoutBuilder(
        builder: (context, constraints) {
          assert(
            constraints.hasBoundedWidth,
            'SeriesPlot takes its width from its parent',
          );
          final width = constraints.maxWidth;
          final numbered =
              math.max(widest, widestNumbered) <=
              width * ChartMetrics.levelGutterShare;
          final gutter = quiet
              ? 0.0
              : math.max(
                      math.max(widest, widestOutside),
                      numbered ? widestNumbered : widestNames,
                    ) +
                    ChartMetrics.gutterGap;
          final plotWidth = math.max(0.0, width - gutter);
          final labelLeft = plotWidth + ChartMetrics.gutterGap;
          final geometry = quiet
              ? null
              : _geometryFor(
                  Size(plotWidth, ChartMetrics.plotHeight),
                  devicePixelRatio,
                  labelHeight,
                );
          final labels = <Widget>[];
          final dates = <Widget>[];
          if (geometry != null) {
            Widget textOf(TextScaler scaler, String text, TextStyle style) =>
                Text(
                  text,
                  style: style,
                  textScaler: scaler,
                  maxLines: 1,
                  softWrap: false,
                );
            Widget goalOf(
              TextScaler scaler,
              IconData icon,
              SeriesPlotSeries series,
            ) => _GoalLabel(
              icon: icon,
              size: glyphOf(scaler),
              ink: inks.of(series.slot),
              text: textOf(scaler, widget.words.value(series.goal!), goalStyle),
            );
            Widget levelOf(int index) {
              final name = _levelName(widget.series.first.levels[index].kind);
              if (!numbered) return textOf(columnScaler, name, caption);
              return Text.rich(
                TextSpan(
                  text: '$name ',
                  children: [
                    TextSpan(
                      text: levelNumbers[index],
                      style: goalStyle.merge(bold),
                    ),
                  ],
                ),
                style: caption,
                textScaler: columnScaler,
                maxLines: 1,
                softWrap: false,
              );
            }

            for (final SeriesPlotLabel(:role, :index, :placedY)
                in geometry.labels) {
              labels.add(
                Positioned(
                  left: role == SeriesPlotLabelRole.goal
                      ? labelLeft - bearingOf(columnScaler)
                      : labelLeft,
                  top: placedY - labelHeight / 2,
                  height: labelHeight,
                  child: switch (role) {
                    SeriesPlotLabelRole.goal => goalOf(
                      columnScaler,
                      Icons.flag_rounded,
                      widget.series[index],
                    ),
                    SeriesPlotLabelRole.level => levelOf(index),
                    SeriesPlotLabelRole.reference => textOf(
                      columnScaler,
                      widget.words.value(widget.references[index].value),
                      goalStyle,
                    ),
                    SeriesPlotLabelRole.zero ||
                    SeriesPlotLabelRole.tick => textOf(
                      columnScaler,
                      widget.words.value(fit.ticks[index]),
                      caption,
                    ),
                  },
                ),
              );
            }
            for (final label in chartDateLabels(
              startDay: widget.startDay,
              endDay: widget.endDay,
              width: plotWidth,
              xOf: geometry.xOf,
              measure: (text) => widthOf(scaler, text),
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
                    child: textOf(scaler, label.text, caption),
                  ),
                ),
              );
            }
            if (outside != null) {
              dates.add(
                Positioned(
                  left: labelLeft - bearingOf(scaler),
                  top: 0,
                  height: lineHeight,
                  child: goalOf(
                    scaler,
                    outside == SeriesGoalPlace.below
                        ? Icons.south_rounded
                        : Icons.north_rounded,
                    widget.series.first,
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
                  child: DevicePixelAligned(
                    child: _PlotLayers(
                      geometry: geometry,
                      inks: inks,
                      cursor: widget.reading ?? widget.cursor,
                      touch: widget.reading == null
                          ? _PlotTouch(onPress: _read, onDrag: _read)
                          : _PlotTouch(
                              onPress: _click,
                              onDragDown: _pressAt,
                              onDrag: _dragTo,
                              onDragEnd: _dragEnd,
                              dragDevices: const {PointerDeviceKind.mouse},
                            ),
                      onPass: widget.reading == null ? null : _pass,
                    ),
                  ),
                );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _keyed(
                Stack(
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
                      Center(
                        child: SizedBox.square(
                          dimension: FormMetrics.rowBusyIndicatorSize,
                          child: const CircularProgressIndicator(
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
              if (computed.isNotEmpty || keyOrder.isNotEmpty) ...[
                const SizedBox(height: ChartMetrics.referenceKeyGap),
                ExcludeSemantics(
                  child: _PlotKey(
                    computed: computed,
                    days: widget.averageDays,
                    words: widget.words,
                    // With several series a stroke names a kind alone, so it
                    // takes no series' ink.
                    trendInk: single
                        ? inks.strongOf(widget.series.first.slot)
                        : scheme.onSurfaceVariant,
                    flatInk: scheme.onSurfaceVariant,
                    references: widget.references,
                    order: keyOrder,
                    places: quiet ? null : fit.references,
                    referenceInk: inks.referenceInk(
                      overMarks: SeriesPlotGeometry.referencesOver(widget.kind),
                    ),
                    width: width,
                    nameStyle: caption,
                    numberStyle: goalStyle,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// What the plot is touched with and what comes of each, at the x it was: on
/// the phone one call reads them all.
@immutable
class _PlotTouch {
  const _PlotTouch({
    required this.onPress,
    required this.onDrag,
    this.onDragDown,
    this.onDragEnd,
    this.dragDevices,
  });

  final ValueChanged<double> onPress;
  final ValueChanged<double> onDrag;

  /// The press came down that a drag may begin with.
  final ValueChanged<double>? onDragDown;

  /// The drag ended, over the plot or dragged off it.
  final void Function(double x, {required bool isOver})? onDragEnd;

  /// What may drag, null for whatever there is. On the Mac not the trackpad's
  /// two fingers, which scroll: sideways they change nothing (K11 of
  /// `docs/macos-counters-charts.md`).
  final Set<PointerDeviceKind>? dragDevices;
}

/// The two painted layers and the touch that reads a day: the plot in its
/// own `RepaintBoundary`, repainted only on new geometry or inks; the cursor
/// in another, repainted by the notifier alone.
class _PlotLayers extends StatelessWidget {
  const _PlotLayers({
    required this.geometry,
    required this.inks,
    required this.cursor,
    required this.touch,
    required this.onPass,
  });

  final SeriesPlotGeometry geometry;
  final SeriesPlotInks inks;
  final ValueListenable<int?> cursor;
  final _PlotTouch touch;

  /// The pointer moved over the plot, to this x, or left it: null. None where
  /// there is no pointer.
  ///
  /// A move alone, never the pointer's coming: that is also what a plot says
  /// that a scroll or a new page put under a pointer at rest.
  final ValueChanged<double?>? onPass;

  @override
  Widget build(BuildContext context) {
    // The device's touch slop (8 dp on Android), as the page's own scroll
    // takes it: with the framework default the vertical scroll would win a
    // slanted drag before the plot saw it move.
    final gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
    final onDragDown = touch.onDragDown;
    final onDragEnd = touch.onDragEnd;
    final touched = RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      gestures: {
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              () => TapGestureRecognizer(debugOwner: this),
              (recognizer) => recognizer
                ..gestureSettings = gestureSettings
                ..onTapUp = (details) =>
                    touch.onPress(details.localPosition.dx),
            ),
        HorizontalDragGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<
              HorizontalDragGestureRecognizer
            >(
              () => HorizontalDragGestureRecognizer(
                debugOwner: this,
                supportedDevices: touch.dragDevices,
              ),
              (recognizer) => recognizer
                ..gestureSettings = gestureSettings
                ..onDown = onDragDown == null
                    ? null
                    : ((details) => onDragDown(details.localPosition.dx))
                ..onStart = ((details) =>
                    touch.onDrag(details.localPosition.dx))
                ..onUpdate = ((details) =>
                    touch.onDrag(details.localPosition.dx))
                ..onEnd = onDragEnd == null
                    ? null
                    : ((details) => onDragEnd(
                        details.localPosition.dx,
                        isOver: (Offset.zero & geometry.size).contains(
                          details.localPosition,
                        ),
                      )),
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
    final onPass = this.onPass;
    if (onPass == null) return touched;
    return MouseRegion(
      onHover: (event) => onPass(event.localPosition.dx),
      onExit: (_) => onPass(null),
      child: touched,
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
  });

  final IconData icon;
  final double size;
  final Color ink;
  final Widget text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: size, color: ink),
        const SizedBox(width: ChartMetrics.goalGlyphGap),
        text,
      ],
    );
  }
}

/// The key under the date row, one run of entries (`polish.md` §10): the
/// computed lines the plot does not name itself, each beside a piece of its
/// stroke, then the reference lines' names and numbers, the highest first
/// (§17 EJ), each with a piece of its solid line or an arrow where the line
/// stands above or below the plot. No computed line's number stands here: the
/// facts under the plot have them under the same words.
///
/// Its height follows the chart, the width and the text scale and never the
/// range or its data: every mark has one width, and [places] only picks the
/// glyph.
class _PlotKey extends StatelessWidget {
  const _PlotKey({
    required this.computed,
    required this.days,
    required this.words,
    required this.trendInk,
    required this.flatInk,
    required this.references,
    required this.order,
    required this.places,
    required this.referenceInk,
    required this.width,
    required this.nameStyle,
    required this.numberStyle,
  });

  final List<ComputedLineKind> computed;
  final int days;
  final SeriesPlotWords words;
  final Color trendInk;
  final Color flatInk;
  final List<SeriesPlotReference> references;

  /// The entries' indices in [references], from [seriesReferenceOrder].
  final List<int> order;

  /// Where each line stands, null while the plot draws no line.
  final List<SeriesGoalPlace>? places;
  final Color referenceInk;
  final double width;
  final TextStyle nameStyle;
  final TextStyle numberStyle;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    // The marks' own factor, from a size it is measured at: a scaler need not
    // be linear.
    final scale =
        scaler
            .clamp(maxScaleFactor: ChartMetrics.readoutMaxTextScale)
            .scale(FormMetrics.captionSize) /
        FormMetrics.captionSize;
    // Both rooms stand between words, so they grow with them.
    final numberGap = scaler.scale(ChartMetrics.referenceKeyNumberGap);
    return Wrap(
      spacing: scaler.scale(ChartMetrics.referenceKeySpacing),
      children: [
        for (final kind in computed) _computedEntry(kind, scale),
        for (final at in order)
          _referenceEntry(
            references[at],
            places?[at] ?? SeriesGoalPlace.none,
            scale,
            numberGap,
          ),
      ],
    );
  }

  Widget _computedEntry(ComputedLineKind kind, double scale) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ComputedLineSample(
        kind: kind,
        ink: kind == ComputedLineKind.trend ? trendInk : flatInk,
        scale: scale,
      ),
      const SizedBox(width: ChartMetrics.legendMarkGap),
      Flexible(
        child: _name(switch (kind) {
          ComputedLineKind.trend => words.trendOver(days),
          ComputedLineKind.mean => words.average,
          ComputedLineKind.median => words.median,
          ComputedLineKind.extremes => words.extremes,
        }),
      ),
    ],
  );

  Widget _name(String name) => Text(
    name,
    style: nameStyle,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
  );

  Widget _referenceEntry(
    SeriesPlotReference reference,
    SeriesGoalPlace place,
    double scale,
    double numberGap,
  ) {
    final named = reference.name.isNotEmpty;
    final markWidth = ChartMetrics.computedKeyMarkWidth * scale;
    final numberRoom =
        width -
        markWidth -
        ChartMetrics.legendMarkGap -
        (named ? numberGap : 0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: markWidth, child: _mark(place, scale)),
        const SizedBox(width: ChartMetrics.legendMarkGap),
        if (named) ...[
          Flexible(child: _name(reference.name)),
          SizedBox(width: numberGap),
        ],
        // The name yields to the number, which is never cut: one wider than
        // the whole line shrinks to it.
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: math.max(0, numberRoom)),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              words.value(reference.value),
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
  /// minus beside "95".
  Widget _mark(SeriesGoalPlace place, double scale) {
    final arrow = switch (place) {
      SeriesGoalPlace.above => Icons.north_rounded,
      SeriesGoalPlace.below => Icons.south_rounded,
      SeriesGoalPlace.inReach || SeriesGoalPlace.none => null,
    };
    if (arrow != null) {
      return Icon(
        arrow,
        size: ChartMetrics.goalGlyphSize * scale,
        color: referenceInk,
      );
    }
    return SizedBox(
      height: ChartMetrics.referenceKeyStroke * scale,
      child: ColoredBox(color: referenceInk),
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
