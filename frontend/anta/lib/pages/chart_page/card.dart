part of '../chart_page.dart';

/// The facts' word and number are joined by a no-break space, so a series'
/// facts line breaks only at a dot.
const String _nbsp = '\u00A0';

/// A fact that needs a value, or two, that the range does not hold.
const String _noFact = '—';

/// Between two entries of a line that lists them: the no-break space holds
/// the dot to the entry before it, so a wrapped line never begins with it.
const String _entryJoin = '\u00A0· ';

/// The chart card (L20): the readout over the plot, a hairline and the
/// facts on `rowGroup`. Its rect is the same loading and loaded, at rest
/// and while a day is read — the readout and the plot keep their slots —
/// so nothing under it moves when data lands.
class _ChartCard extends StatefulWidget {
  const _ChartCard({
    required this.view,
    required this.cursor,
    required this.onStep,
    required this.onEdit,
    required this.onRetry,
  });

  final _ChartView view;
  final ValueNotifier<int?> cursor;
  final ValueChanged<int> onStep;
  final VoidCallback onEdit;
  final VoidCallback onRetry;

  @override
  State<_ChartCard> createState() => _ChartCardState();
}

class _ChartCardState extends State<_ChartCard> {
  /// The day the pointer passes, beside the page's held one; null on the phone.
  late final SeriesPlotReading? _reading = MacLayout.active
      ? SeriesPlotReading(widget.cursor)
      : null;

  @override
  void didUpdateWidget(_ChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final view = widget.view;
    final last = oldWidget.view;
    if (identical(view, last)) return;
    _reading?.keepTo(
      view.series,
      startDay: view.startDay,
      endDay: view.endDay,
      isSamePeriod:
          view.startDay == last.startDay && view.endDay == last.endDay,
    );
  }

  @override
  void dispose() {
    _reading?.dispose();
    super.dispose();
  }

  void _step(int direction) {
    final _ChartCard(:view, :onStep) = widget;
    if (direction < 0 ? view.canStepBack : view.canStepForward) {
      onStep(direction);
    }
  }

  @override
  Widget build(BuildContext context) {
    final _ChartCard(:view, :cursor, :onEdit, :onRetry) = widget;
    final colorScheme = Theme.of(context).colorScheme;
    final message = view.message;
    return Material(
      color: colorScheme.rowGroup,
      borderRadius: BorderRadius.circular(RowMetrics.groupRadius),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ReadWidth(
            max: ChartMetrics.readMaxWidth,
            child: SeriesReadout(
              series: view.series,
              cursor: cursor,
              reading: _reading,
              startDay: view.startDay,
              endDay: view.endDay,
              words: view.words,
              average: view.chart.drawsAverage,
              restingDays: view.restingDays,
              padding: const EdgeInsets.fromLTRB(
                ChartMetrics.cardPaddingHorizontal,
                ChartMetrics.cardPaddingTop,
                ChartMetrics.cardPaddingHorizontal,
                0,
              ),
            ),
          ),
          const SizedBox(height: ChartMetrics.readoutPlotGap),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ChartMetrics.cardPaddingHorizontal,
              0,
              ChartMetrics.cardPaddingHorizontal,
              ChartMetrics.cardPaddingBottom,
            ),
            child: SeriesPlot(
              series: view.series,
              startDay: view.startDay,
              endDay: view.endDay,
              words: view.words,
              cursor: cursor,
              reading: _reading,
              readingSentence: (day) => SeriesReadout.sentenceOf(
                view.series,
                day,
                startDay: view.startDay,
                endDay: view.endDay,
                words: view.words,
                average: view.chart.drawsAverage,
                restingDays: view.restingDays,
              ),
              onStep: _step,
              semanticsLabel: view.sentence,
              references: view.references,
              kind: view.chart.kind,
              bucket: view.chart.bucket,
              weekStart: view.data?.weekStart ?? DateTime.monday,
              average: view.chart.drawsAverage,
              averageDays: view.chart.averageDays,
              flatLines: view.flatLines,
              loading: view.loading,
              message: message == null
                  ? null
                  : SeriesPlotMessage(
                      title: message.title,
                      line: message.line,
                      action: AutomationId(
                        identifier: SemanticsIds.chartPlotAction,
                        child: TextButton(
                          onPressed: message.retry ? onRetry : onEdit,
                          child: Text(message.action),
                        ),
                      ),
                    ),
            ),
          ),
          Divider(
            height: RowMetrics.dividerThickness,
            thickness: RowMetrics.dividerThickness,
            indent: ChartMetrics.cardPaddingHorizontal,
            endIndent: 0,
            color: colorScheme.rowDivider,
          ),
          // The plot's sentence says every fact.
          ExcludeSemantics(
            child: view.series.length > 1
                ? _SeveralFacts(view: view)
                : _ReadWidth(
                    max: ChartMetrics.readMaxWidth,
                    child: _SingleFacts(view: view),
                  ),
          ),
        ],
      ),
    );
  }
}

/// On the Mac, [child] at the card's start and no wider than [max] within the
/// card's padding, which [child] lays out itself: numbers stay near their
/// names in a wide window. On the phone [child] alone.
class _ReadWidth extends StatelessWidget {
  const _ReadWidth({required this.max, required this.child});

  final double max;
  final Widget child;

  @override
  Widget build(BuildContext context) => MacLayout.active
      ? Align(
          alignment: AlignmentDirectional.topStart,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: max + 2 * ChartMetrics.cardPaddingHorizontal,
            ),
            child: child,
          ),
        )
      : child;
}

/// A series' four facts as words and numbers, "—" where the range cannot
/// say one (L10: none is coloured).
List<(String, String)> _factCells(_ChartView view, int at) {
  final l10n = view.l10n;
  final words = view.words;
  final facts = view.facts;
  final f = facts == null || at >= facts.length ? null : facts[at];
  String plain(double? value) => value == null ? _noFact : words.value(value);
  final change = f?.change;
  final lone = f == null || f.count < 2;
  return [
    (l10n.chartChange, change == null ? _noFact : words.signed(change)),
    (l10n.chartLow, lone ? _noFact : plain(f.low)),
    (l10n.chartHigh, lone ? _noFact : plain(f.high)),
    (l10n.chartFactAverage, _roundedFact(view, at, f?.average)),
  ];
}

/// A series' median as its word and number, or null where the chart draws no
/// median line (`lines.md` L84): the one home of the number that line stands
/// at, "—" exactly where the average is.
(String, String)? _medianCell(_ChartView view, int at) {
  if (!view.chart.stats.contains(ChartStat.median)) return null;
  final facts = view.facts;
  final median = facts == null || at >= facts.length ? null : facts[at].median;
  return (view.l10n.chartMedian, _roundedFact(view, at, median));
}

/// [figure], the average or the median of a series' window, rounded by the
/// window's values (L12, §18 EX); "—" over fewer than two of them.
String _roundedFact(_ChartView view, int at, double? figure) {
  final facts = view.facts;
  if (figure == null || facts == null || facts[at].count < 2) return _noFact;
  final ChartRangeFacts(:firstIndex, :count) = facts[at];
  return view.words.value(
    chartRoundedAverage(
      figure,
      view.series[at].data.values,
      firstIndex,
      firstIndex + count,
    ),
  );
}

TextStyle _factLabelStyle(ColorScheme scheme) => TextStyle(
  fontSize: FormMetrics.captionSize,
  height: FormMetrics.captionLineHeight / FormMetrics.captionSize,
  color: scheme.onSurfaceVariant,
);

TextStyle _factValueStyle(ColorScheme scheme) => TextStyle(
  fontSize: ChartMetrics.factValueSize,
  height: ChartMetrics.factValueLineHeight / ChartMetrics.factValueSize,
  fontWeight: FontWeight.w500,
  color: scheme.onSurface,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// One series: four equal cells, or two per row when any word or number is
/// wider than a quarter cell (German folds at 1.3, English at 2.0). With the
/// median five, three to a row or two (`lines.md` §7).
class _SingleFacts extends StatelessWidget {
  const _SingleFacts({required this.view});

  final _ChartView view;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final labelStyle = _factLabelStyle(scheme);
    final valueStyle = _factValueStyle(scheme);
    final cells = _factCells(view, 0);
    final median = _medianCell(view, 0);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ChartMetrics.cardPaddingHorizontal,
        vertical: ChartMetrics.factsPaddingVertical,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scaler = MediaQuery.textScalerOf(context);
          final direction = Directionality.of(context);
          final quarter = (constraints.maxWidth - 3 * ChartMetrics.factGap) / 4;
          // Measured in the theme's font, as the `Text` below draws it.
          final ambient = DefaultTextStyle.of(context).style;
          double widthOf(String text, TextStyle style) {
            final painter = TextPainter(
              text: TextSpan(text: text, style: ambient.merge(style)),
              textDirection: direction,
              textScaler: scaler,
              maxLines: 1,
            )..layout();
            final width = painter.width;
            painter.dispose();
            return width;
          }

          if (median != null) {
            final five = [...cells, median];
            final third = (constraints.maxWidth - 2 * ChartMetrics.factGap) / 3;
            final template = view.words.value(ChartMetrics.factMedianTemplate);
            final folds =
                widthOf(template, valueStyle) > third ||
                five.any((cell) => widthOf(cell.$1, labelStyle) > third);
            return _FiveFacts(
              cells: five,
              across: folds ? 2 : 3,
              labelStyle: labelStyle,
              valueStyle: valueStyle,
            );
          }

          final fold = cells.any(
            (cell) =>
                widthOf(cell.$1, labelStyle) > quarter ||
                widthOf(cell.$2, valueStyle) > quarter,
          );
          Widget cellOf((String, String) cell) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                cell.$1,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: labelStyle,
              ),
              Text(
                cell.$2,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: valueStyle,
              ),
            ],
          );
          Widget rowOf(List<(String, String)> part) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < part.length; i++) ...[
                if (i > 0) const SizedBox(width: ChartMetrics.factGap),
                Expanded(child: cellOf(part[i])),
              ],
            ],
          );
          if (!fold) return rowOf(cells);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              rowOf(cells.sublist(0, 2)),
              const SizedBox(height: ChartMetrics.factGap),
              rowOf(cells.sublist(2)),
            ],
          );
        },
      ),
    );
  }
}

/// One series' facts with the median, [across] to a row, a last row's empty
/// places kept so every cell is one width. A number wider than its cell
/// shrinks to it on a line of its own height: the band is as tall for any
/// data, since its fold is chosen without the numbers.
class _FiveFacts extends StatelessWidget {
  const _FiveFacts({
    required this.cells,
    required this.across,
    required this.labelStyle,
    required this.valueStyle,
  });

  final List<(String, String)> cells;
  final int across;
  final TextStyle labelStyle;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) {
    // The line the number's own style gives it: a scaler that is not linear
    // (Android 14's) grows the line's height less than the number, and every
    // number would shrink to that.
    final valueHeight =
        MediaQuery.textScalerOf(context).scale(ChartMetrics.factValueSize) *
        ChartMetrics.factValueLineHeight /
        ChartMetrics.factValueSize;
    Widget cellOf((String, String) cell) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          cell.$1,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: labelStyle,
        ),
        SizedBox(
          height: valueHeight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              cell.$2,
              maxLines: 1,
              softWrap: false,
              style: valueStyle,
            ),
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var from = 0; from < cells.length; from += across) ...[
          if (from > 0) const SizedBox(height: ChartMetrics.factGap),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = from; i < from + across; i++) ...[
                if (i > from) const SizedBox(width: ChartMetrics.factGap),
                Expanded(
                  child: i < cells.length
                      ? cellOf(cells[i])
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// A series' distance to its goal as the facts say it — "−0.5 to goal 92", the
/// goal's number said at full text scale as the plot's label is not (L114) — or
/// null for a series without a goal. The whole phrase holds together, so a
/// narrow line breaks before it: a distance left behind on the line above
/// read as the change of the fact before it.
String? _toGoalOf(_ChartView view, int at) {
  final goal = view.series[at].goal;
  if (goal == null) return null;
  final facts = view.facts;
  final distance = facts == null || at >= facts.length
      ? null
      : facts[at].goalDistance;
  final words = view.l10n.chartToGoalOf(view.words.value(goal));
  return '${distance == null ? _noFact : view.words.signed(distance)}$_nbsp'
      '${words.replaceAll(' ', _nbsp)}';
}

TextStyle _seriesNameStyle(ColorScheme scheme) => TextStyle(
  fontSize: FormMetrics.labelSize,
  height: FormMetrics.labelLineHeight / FormMetrics.labelSize,
  color: scheme.onSurface,
);

TextStyle _factLineStyle(ColorScheme scheme) => _factLabelStyle(
  scheme,
).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

/// The room a series' mark and its gap take before the name, at the scale
/// the mark is drawn at.
double _markRoom(TextScaler scaler) =>
    scaler.scale(ChartMetrics.legendMarkSize) +
    ChartMetrics.legendMarkGap +
    RowMetrics.lineGap;

/// Several series: one table — the facts' words over a row per series, its
/// mark and name and then its four numbers, each column right-aligned and
/// as wide as its widest word or number, and a series' distance to its goal
/// under its name — so the numbers are read down a column at a glance. The
/// median, where the chart draws its line, stands under the average in that
/// one's column: a fifth does not fit a phone's width (`lines.md` L84).
/// Where that leaves the names less than the widest of them and less than
/// [ChartMetrics.factNameMinWidth] (German at 2.0), a block per series over
/// one line of facts instead.
class _SeveralFacts extends StatefulWidget {
  const _SeveralFacts({required this.view});

  final _ChartView view;

  @override
  State<_SeveralFacts> createState() => _SeveralFactsState();
}

class _SeveralFactsState extends State<_SeveralFacts> {
  _ChartView? _measuredView;
  TextScaler? _measuredScaler;
  double? _measuredWidth;
  List<double>? _columns;

  /// Each numeric column's width, or null where the table does not fit;
  /// measured once per view (its data, range and language), text scale and
  /// width, so a rebuild of an unchanged state measures nothing.
  List<double>? _columnsFor(
    BuildContext context,
    double width,
    TextScaler scaler,
  ) {
    final view = widget.view;
    if (identical(view, _measuredView) &&
        scaler == _measuredScaler &&
        width == _measuredWidth) {
      return _columns;
    }
    final scheme = Theme.of(context).colorScheme;
    final ambient = DefaultTextStyle.of(context).style;
    final direction = Directionality.of(context);
    final headerStyle = ambient.merge(_factLabelStyle(scheme));
    final numberStyle = ambient.merge(_factNumberStyle(scheme));
    double widthOf(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final measured = painter.width;
      painter.dispose();
      return measured;
    }

    final rows = [
      for (var at = 0; at < view.series.length; at++) _factCells(view, at),
    ];
    final columns = [
      for (var column = 0; column < rows.first.length; column++)
        [
          widthOf(rows.first[column].$1, headerStyle),
          for (final cells in rows) widthOf(cells[column].$2, numberStyle),
        ].reduce(math.max).ceilToDouble(),
    ];
    final medians = [
      for (var at = 0; at < view.series.length; at++) ?_medianCell(view, at),
    ];
    if (medians.isNotEmpty) {
      final medianStyle = ambient.merge(_factLineStyle(scheme));
      columns.last = [
        columns.last,
        widthOf(medians.first.$1, headerStyle),
        for (final (_, number) in medians) widthOf(number, medianStyle),
      ].reduce(math.max).ceilToDouble();
    }
    final names =
        width -
        _markRoom(scaler) -
        columns.fold(0.0, (sum, one) => sum + one) -
        columns.length * ChartMetrics.factColumnGap;
    // Short names whole are enough: four of five letters ("Chest", "Hips")
    // leave some 55 dp in English at 1.0, under the floor a longer name
    // needs before its ellipsis says too little.
    final nameStyle = ambient.merge(_seriesNameStyle(scheme));
    final widestName = [
      for (final one in view.series) widthOf(one.name, nameStyle),
    ].reduce(math.max).ceilToDouble();
    _measuredView = view;
    _measuredScaler = scaler;
    _measuredWidth = width;
    final fits = names >= math.min(widestName, ChartMetrics.factNameMinWidth);
    return _columns = fits ? columns : null;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final content =
            constraints.maxWidth - 2 * ChartMetrics.cardPaddingHorizontal;
        final columns = _columnsFor(
          context,
          MacLayout.active
              ? math.min(content, ChartMetrics.factTableMaxWidth)
              : content,
          scaler,
        );
        if (columns == null) return _FactLines(view: widget.view);
        return _ReadWidth(
          max: ChartMetrics.factTableMaxWidth,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ChartMetrics.cardPaddingHorizontal,
              vertical: ChartMetrics.factsPaddingVertical,
            ),
            child: _FactTable(
              view: widget.view,
              columns: columns,
              markRoom: _markRoom(scaler),
            ),
          ),
        );
      },
    );
  }
}

/// A fact's number in the table: the label's size, so four columns and a
/// name fit a phone's width.
TextStyle _factNumberStyle(ColorScheme scheme) => TextStyle(
  fontSize: FormMetrics.labelSize,
  height: FormMetrics.labelLineHeight / FormMetrics.labelSize,
  fontWeight: FontWeight.w500,
  color: scheme.onSurface,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// The table [_SeveralFacts] measured: a header row, then a row per series
/// with its distance to its goal under the name where it has one, and its
/// median at the end of that line where the chart draws one — a line every
/// row then has.
class _FactTable extends StatelessWidget {
  const _FactTable({
    required this.view,
    required this.columns,
    required this.markRoom,
  });

  final _ChartView view;
  final List<double> columns;
  final double markRoom;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final headerStyle = _factLabelStyle(scheme);
    final numberStyle = _factNumberStyle(scheme);
    final nameStyle = _seriesNameStyle(scheme);
    final goalStyle = _factLineStyle(scheme);
    List<Widget> cellsOf(List<String> texts, TextStyle style) => [
      for (var column = 0; column < columns.length; column++) ...[
        const SizedBox(width: ChartMetrics.factColumnGap),
        SizedBox(
          width: columns[column],
          child: Text(
            texts[column],
            textAlign: TextAlign.end,
            maxLines: 1,
            softWrap: false,
            style: style,
          ),
        ),
      ],
    ];
    final rows = [
      for (var at = 0; at < view.series.length; at++) _factCells(view, at),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Spacer(),
            ...cellsOf([for (final cell in rows.first) cell.$1], headerStyle),
          ],
        ),
        if (_medianCell(view, 0) case (final word, _)?)
          Text(
            word,
            textAlign: TextAlign.end,
            maxLines: 1,
            softWrap: false,
            style: headerStyle,
          ),
        for (var at = 0; at < view.series.length; at++) ...[
          const SizedBox(height: ChartMetrics.factGap),
          Row(
            children: [
              SeriesLegendMark(slot: view.series[at].slot),
              const SizedBox(
                width: ChartMetrics.legendMarkGap + RowMetrics.lineGap,
              ),
              Expanded(
                child: Text(
                  view.series[at].name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: nameStyle,
                ),
              ),
              ...cellsOf([for (final cell in rows[at]) cell.$2], numberStyle),
            ],
          ),
          if (_medianCell(view, at) case (_, final median)?)
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: markRoom,
                top: RowMetrics.lineGap,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(_toGoalOf(view, at) ?? '', style: goalStyle),
                  ),
                  const SizedBox(width: ChartMetrics.factColumnGap),
                  Text(median, maxLines: 1, softWrap: false, style: goalStyle),
                ],
              ),
            )
          else if (_toGoalOf(view, at) case final toGoal?)
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: markRoom,
                top: RowMetrics.lineGap,
              ),
              child: Text(toGoal, style: goalStyle),
            ),
        ],
      ],
    );
  }
}

/// Several series where the table does not fit: per series under its own
/// hairline, its mark and name over one caption line — "Change … · Low … ·
/// High … · Average …", the median where the chart draws its line, and the
/// distance to its goal — that wraps only after a dot, or before the goal's
/// words.
class _FactLines extends StatelessWidget {
  const _FactLines({required this.view});

  final _ChartView view;

  /// A fact's own spaces hold too, so its line breaks after a dot alone.
  String _lineOf(int at) => [
    for (final (word, number) in [
      ..._factCells(view, at),
      ?_medianCell(view, at),
    ])
      '$word$_nbsp$number'.replaceAll(' ', _nbsp),
    ?_toGoalOf(view, at),
  ].join(_entryJoin);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final nameStyle = _seriesNameStyle(scheme);
    final lineStyle = _factLineStyle(scheme);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var at = 0; at < view.series.length; at++) ...[
          if (at > 0)
            Divider(
              height: RowMetrics.dividerThickness,
              thickness: RowMetrics.dividerThickness,
              indent: ChartMetrics.cardPaddingHorizontal,
              endIndent: 0,
              color: scheme.rowDivider,
            ),
          _ReadWidth(
            max: ChartMetrics.readMaxWidth,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ChartMetrics.cardPaddingHorizontal,
                vertical: ChartMetrics.factsPaddingVertical,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SeriesLegendMark(slot: view.series[at].slot),
                      const SizedBox(
                        width: ChartMetrics.legendMarkGap + RowMetrics.lineGap,
                      ),
                      Expanded(
                        child: Text(
                          view.series[at].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: nameStyle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: RowMetrics.lineGap),
                  Text(_lineOf(at), style: lineStyle),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The problems under the card (L20: never above it), a row per kind; a
/// tap opens the setup, where each is mended.
class _ChartNotices extends StatelessWidget {
  const _ChartNotices({required this.notices, required this.onTap});

  final List<_Notice> notices;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return FormRowGroup(
      children: [
        for (final notice in notices)
          FormPickerRow(
            glyph: Icons.error_outline_rounded,
            glyphColor: error,
            label: notice.label,
            identifier: notice.identifier,
            onTap: onTap,
          ),
      ],
    );
  }
}
