part of '../chart_page.dart';

/// One item of Values, built only when it scrolls into view: a month's
/// label with its count, or a day's row in that month's card — its value,
/// or with several series each series' value in words (L22).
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

  @override
  Widget build(BuildContext context) {
    final l10n = view.l10n;
    final date = chartDateOfDay(entry.day);
    if (entry.header) {
      return Semantics(
        header: true,
        headingLevel: 2,
        child: FormSectionLabel(
          text: view.monthLabel.format(date),
          trailing: l10n.chartValuesCount(entry.count),
        ),
      );
    }
    final words = view.words;
    final series = view.series;
    final String? value;
    final String? caption;
    if (series.length == 1) {
      final one = _valueOn(series.single, entry.day);
      value = one == null ? null : words.value(one);
      caption = null;
    } else {
      value = null;
      caption = [
        for (final one in series)
          '${one.name} ${switch (_valueOn(one, entry.day)) {
            final v? => words.value(v),
            null => _noFact,
          }}',
      ].join(' · ');
    }
    return FormRowShell(
      first: entry.first,
      last: entry.last,
      child: FormPickerRow(
        label: view.dayLabel.format(date),
        value: value,
        // A row without a leading widget wraps its caption as far as it
        // needs: the stacked shape's `captionWraps` is not this one's.
        caption: caption,
        dividerIndent: FormMetrics.dividerIndentPlain,
        semanticsLabel: '${view.fullDate.format(date)}, ${value ?? caption}',
        semanticsHint: l10n.chartOpensNote,
        identifier: SemanticsIds.chartValueDay(entry.day),
        onTap: () => onOpenDay(entry.day),
      ),
    );
  }
}
