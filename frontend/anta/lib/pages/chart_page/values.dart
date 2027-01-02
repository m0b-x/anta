part of '../chart_page.dart';

/// [_ValuesItem._widestRowOf]'s answer, kept per Values index.
final Expando<
  ({TextScaler scaler, bool bold, ({String label, String value}) widest})
>
_widestRows = Expando('chart widest Values row');

/// One item of Values, built only when it scrolls into view: a month's
/// label with its count, or a day's row in that month's card — its value,
/// or with several series the value of each one measured that day, beside
/// its name (L22).
class _ValuesItem extends StatelessWidget {
  const _ValuesItem({
    required this.view,
    required this.entry,
    required this.onOpenDay,
  });

  final _ChartView view;
  final _ValuesEntry entry;
  final ValueChanged<int> onOpenDay;

  /// [series]' value on [day], or null where it has none.
  static double? _valueOn(SeriesPlotSeries series, int day) {
    final days = series.data.days;
    final at = chartDayLowerBound(days, day);
    if (at >= days.length || days[at] != day) return null;
    return series.data.values[at];
  }

  /// A bucket's row name: under its year, so without one.
  static String _bucketRowName(_ChartView view, int day) => chartBucketName(
    view.l10n,
    day,
    view.chart.bucket,
    today: view.today,
    weekStart: view.weekStart,
    row: true,
  );

  /// The widest name and value of [view]'s rows of one series over weeks
  /// or months, as a row draws them under [context]: every row takes both
  /// as its templates, so where they cannot share a line every row stacks
  /// and no value jumps between the name's line and the one under it. Ranked
  /// once per index and text scale, not per row built.
  static ({String label, String value}) _widestRowOf(
    BuildContext context,
    _ChartView view,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    final bold = MediaQuery.boldTextOf(context);
    final kept = _widestRows[view.values];
    if (kept != null && kept.scaler == scaler && kept.bold == bold) {
      return kept.widest;
    }
    final names = <String>{};
    final values = <String>{};
    for (final entry in view.values) {
      if (entry.header) continue;
      names.add(_bucketRowName(view, entry.day));
      if (_valueOn(view.series.single, entry.day) case final value?) {
        values.add(view.words.value(value));
      }
    }
    final labelStyle = FormLabelValue.labelStyle(Colors.transparent);
    var label = '';
    var labelWidth = -1.0;
    for (final name in names) {
      final painter = measureFormText(context, name, labelStyle);
      if (painter.width > labelWidth) {
        labelWidth = painter.width;
        label = name;
      }
      painter.dispose();
    }
    var value = '';
    var valueWidth = -1.0;
    for (final one in values) {
      final width = FormLabelValue.valueWidth(context, one);
      if (width > valueWidth) {
        valueWidth = width;
        value = one;
      }
    }
    final widest = (label: label, value: value);
    _widestRows[view.values] = (scaler: scaler, bold: bold, widest: widest);
    return widest;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = view.l10n;
    final date = chartDateOfDay(entry.day);
    final bucket = view.chart.bucket;
    final byDay = bucket == ChartBucket.day;
    if (entry.header) {
      // Merged, so the flag lands on the label's own node and not on the
      // Values container above it.
      return _ReadWidth(
        max: ChartMetrics.readMaxWidth,
        child: MergeSemantics(
          child: Semantics(
            header: true,
            headingLevel: 2,
            child: FormSectionLabel(
              text: (byDay ? view.monthLabel : view.yearLabel).format(date),
              trailing: l10n.chartValuesCount(entry.count),
            ),
          ),
        ),
      );
    }
    final words = view.words;
    final series = view.series;
    final several = series.length > 1;
    final String? value;
    final InlineSpan? caption;
    final String spoken;
    if (!several) {
      final one = _valueOn(series.single, entry.day);
      value = one == null ? null : words.value(one);
      caption = null;
      spoken = value ?? _noFact;
    } else {
      // Only what was measured that day: a day of one measurement out of
      // four reads as that one, not as three dashes around it.
      final measured = [
        for (final one in series)
          if (_valueOn(one, entry.day) case final v?)
            (one.name, words.value(v)),
      ];
      final number = TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontWeight: FontWeight.w500,
      );
      value = null;
      caption = TextSpan(
        children: [
          for (var at = 0; at < measured.length; at++) ...[
            if (at > 0) const TextSpan(text: _entryJoin),
            TextSpan(text: '${measured[at].$1}$_nbsp'),
            TextSpan(text: measured[at].$2, style: number),
          ],
        ],
      );
      spoken = [for (final (name, v) in measured) '$name $v'].join(', ');
    }
    final widest = several || byDay ? null : _widestRowOf(context, view);
    final spokenDay = byDay
        ? view.fullDate.format(date)
        : chartBucketSpoken(
            l10n,
            entry.day,
            bucket,
            today: view.today,
            weekStart: view.weekStart,
          );
    final row = FormRowShell(
      first: entry.first,
      last: entry.last,
      // The page's own bottom padding ends the list: the last month's gap
      // above it would leave 42 dp where the language keeps 24.
      trailingGap: entry != view.values.last,
      child: FormPickerRow(
        // A bucket's row stands under its year, so its name drops the year.
        label: byDay
            ? view.dayLabel.format(date)
            : _bucketRowName(view, entry.day),
        value: value,
        labelTemplates: widest == null ? null : [widest.label],
        valueTemplates: widest == null ? null : [widest.value],
        // The day over its one line of measurements, which wraps whole and
        // only after a dot (the no-break spaces hold a name to its number).
        captionSpan: caption,
        checkRowShape: several,
        captionWraps: several,
        dividerIndent: FormMetrics.dividerIndentPlain,
        semanticsLabel: '$spokenDay, $spoken',
        semanticsHint: l10n.chartOpensNote,
        identifier: SemanticsIds.chartValueDay(entry.day),
        onTap: () => onOpenDay(entry.day),
      ),
    );
    return _ReadWidth(max: ChartMetrics.readMaxWidth, child: row);
  }
}
