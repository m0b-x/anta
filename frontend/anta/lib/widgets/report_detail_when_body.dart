import 'package:material_ui/material_ui.dart';

import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../models/calendar_appearance.dart' show CalendarWeekStart;
import '../models/calendar_report.dart';
import '../utils/report_detail_labels.dart';
import '../utils/report_labels.dart';
import 'form_rows.dart';
import 'report_detail_scroll.dart';
import 'report_when_chart.dart';

/// The When page's body (`docs/calendar-report-details-spec.md` §8): the
/// heatmap as the report draws it, the picture the two tables read, then
/// the hours by weekday from the week start and by hour of the day, each
/// with its share — read rows, since a weekday or an hour has no list to
/// open.
///
/// Every figure is a sum of [when]'s cells, so the weekday rows and the hour
/// rows each add up to the heatmap's minutes, and the shares of each table
/// sum to 100 ([ReportLabels.shares]).
class ReportDetailWhenBody extends StatefulWidget {
  const ReportDetailWhenBody({
    super.key,
    required this.when,
    required this.labels,
    required this.weekStart,
    required this.bottomClearance,
  });

  /// The report's heatmap; it holds at least one minute.
  final ReportWhen when;

  final ReportDetailLabels labels;

  /// The app's week start, the weekday of the heatmap's first row.
  final CalendarWeekStart weekStart;

  /// The larger of the keyboard and the system inset, padded under the
  /// last row.
  final double bottomClearance;

  @override
  State<ReportDetailWhenBody> createState() => _ReportDetailWhenBodyState();
}

class _ReportDetailWhenBodyState extends State<ReportDetailWhenBody> {
  /// Every row's caption lines: one template set for both tables.
  final _lines = ReportDetailCaptionLines();

  ReportDetailLabels get labels => widget.labels;

  @override
  Widget build(BuildContext context) {
    final l10n = labels.l10n;
    final scheme = Theme.of(context).colorScheme;
    final use24Hour = MediaQuery.alwaysUse24HourFormatOf(context);
    final cells = widget.when.cells;
    int cell(int row, int hour) {
      final index = row * ReportWhen.hoursPerDay + hour;
      return index < cells.length ? cells[index] : 0;
    }

    final byWeekday = [
      for (var row = 0; row < DateTime.daysPerWeek; row++)
        [
          for (var hour = 0; hour < ReportWhen.hoursPerDay; hour++)
            cell(row, hour),
        ].fold(0, (sum, minutes) => sum + minutes),
    ];
    final byHour = [
      for (var hour = 0; hour < ReportWhen.hoursPerDay; hour++)
        [
          for (var row = 0; row < DateTime.daysPerWeek; row++) cell(row, hour),
        ].fold(0, (sum, minutes) => sum + minutes),
    ];
    final hours = [
      for (var hour = 0; hour < ReportWhen.hoursPerDay; hour++)
        if (byHour[hour] > 0) hour,
    ];
    final weekdayShares = ReportLabels.shares(byWeekday);
    final hourShares = ReportLabels.shares([
      for (final hour in hours) byHour[hour],
    ]);
    final fullestWeekday = byWeekday.reduce((a, b) => a > b ? a : b);
    final fullestHour = byHour.reduce((a, b) => a > b ? a : b);

    Widget row({
      required String label,
      required int minutes,
      required int percent,
      required int fullest,
      required int lines,
      required String identifier,
    }) => FormMeterRow(
      label: label,
      caption: labels.whenCaption(minutes, percent),
      captionLines: lines,
      fraction: fullest == 0 ? 0 : minutes / fullest,
      meterColor: scheme.primary,
      onTap: null,
      semanticsLabel: labels.whenSpoken(label, minutes, percent),
      identifier: identifier,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final lines = _lines.measure(
          context,
          width: ReportDetailScroll.rowTextWidth(constraints.maxWidth),
          subject: l10n.localeName,
          templates: labels.whenTemplates,
        );
        return ReportDetailScroll(
          bottomClearance: widget.bottomClearance,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: RowMetrics.groupGap),
                child: ReportWhenChart(
                  when: widget.when,
                  labels: labels.labels,
                  weekStart: widget.weekStart,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: FormSectionLabel(text: l10n.reportDetailByWeekday),
            ),
            SliverToBoxAdapter(
              child: FormRowGroup(
                children: [
                  for (var i = 0; i < DateTime.daysPerWeek; i++)
                    row(
                      label: labels.weekdayName(widget.weekStart, i),
                      minutes: byWeekday[i],
                      percent: weekdayShares[i],
                      fullest: fullestWeekday,
                      lines: lines,
                      identifier: SemanticsIds.reportDetailWeekday(i + 1),
                    ),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: FormSectionLabel(text: l10n.reportDetailByHour),
            ),
            SliverList.builder(
              itemCount: hours.length,
              itemBuilder: (context, i) {
                final hour = hours[i];
                return FormRowShell(
                  first: i == 0,
                  last: i == hours.length - 1,
                  trailingGap: false,
                  child: row(
                    label: labels.hourLabel(hour, use24Hour: use24Hour),
                    minutes: byHour[hour],
                    percent: hourShares[i],
                    fullest: fullestHour,
                    lines: lines,
                    identifier: SemanticsIds.reportDetailHour(hour),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
