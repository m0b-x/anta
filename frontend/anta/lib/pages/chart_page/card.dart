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
class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.view,
    required this.cursor,
    required this.onEdit,
    required this.onRetry,
  });

  final _ChartView view;
  final ValueNotifier<int?> cursor;
  final VoidCallback onEdit;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final message = view.message;
    return Material(
      color: colorScheme.rowGroup,
      borderRadius: BorderRadius.circular(RowMetrics.groupRadius),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SeriesReadout(
            series: view.series,
            cursor: cursor,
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
              semanticsLabel: view.sentence,
              references: view.references,
              kind: view.chart.kind,
              bucket: view.chart.bucket,
              weekStart: view.data?.weekStart ?? DateTime.monday,
              average: view.chart.drawsAverage,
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
                : _SingleFacts(view: view),
          ),
        ],
      ),
    );
  }
}

/// A series' four facts as words and numbers, "—" where the range cannot
/// say one (L10: none is coloured).
List<(String, String)> _factCells(_ChartView view, int at) {
  final l10n = view.l10n;
  final words = view.words;
  final facts = view.facts;
  final f = facts == null || at >= facts.length ? null : facts[at];
  String plain(double? value) => value == null ? _noFact : words.value(value);
  final mean = f?.average;
  final average = f == null || mean == null || f.count < 2
      ? null
      : chartRoundedAverage(
          mean,
          view.series[at].data.values,
          f.firstIndex,
          f.firstIndex + f.count,
        );
  final change = f?.change;
  final lone = f == null || f.count < 2;
  return [
    (l10n.chartChange, change == null ? _noFact : words.signed(change)),
    (l10n.chartLow, lone ? _noFact : plain(f.low)),
    (l10n.chartHigh, lone ? _noFact : plain(f.high)),
    (l10n.chartFactAverage, plain(average)),
  ];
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
/// wider than a quarter cell (German folds at 1.3, English at 2.0).
class _SingleFacts extends StatelessWidget {
  const _SingleFacts({required this.view});

  final _ChartView view;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final labelStyle = _factLabelStyle(scheme);
    final valueStyle = _factValueStyle(scheme);
    final cells = _factCells(view, 0);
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

/// A series' distance to its goal as the facts say it — "To goal −1", the
/// word held to the number — or null for a series without a goal.
String? _toGoalOf(_ChartView view, int at) {
  if (view.series[at].goal == null) return null;
  final facts = view.facts;
  final distance = facts == null || at >= facts.length
      ? null
      : facts[at].goalDistance;
  return '${view.l10n.chartToGoal}$_nbsp'
      '${distance == null ? _noFact : view.words.signed(distance)}';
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
/// under its name — so the numbers are read down a column at a glance.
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
        final columns = _columnsFor(
          context,
          constraints.maxWidth - 2 * ChartMetrics.cardPaddingHorizontal,
          scaler,
        );
        if (columns == null) return _FactLines(view: widget.view);
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ChartMetrics.cardPaddingHorizontal,
            vertical: ChartMetrics.factsPaddingVertical,
          ),
          child: _FactTable(
            view: widget.view,
            columns: columns,
            markRoom: _markRoom(scaler),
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
/// with its distance to its goal under the name where it has one.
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
          if (_toGoalOf(view, at) case final toGoal?)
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
/// High … · Average …" and the distance to its goal — that wraps only after
/// a dot.
class _FactLines extends StatelessWidget {
  const _FactLines({required this.view});

  final _ChartView view;

  /// An entry's own spaces hold too ("To goal −1"), so the join's is the
  /// line's only place to break.
  String _lineOf(int at) => [
    for (final (word, number) in _factCells(view, at)) '$word$_nbsp$number',
    ?_toGoalOf(view, at),
  ].map((entry) => entry.replaceAll(' ', _nbsp)).join(_entryJoin);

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
          Padding(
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
