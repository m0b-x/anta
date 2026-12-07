import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../models/calendar_check.dart';
import '../models/calendar_check_report.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_periods.dart';
import '../utils/calendar_check_row_state.dart';
import '../utils/report_labels.dart';
import 'calendar_check_strip.dart';
import 'form_rows.dart';
import 'report_category_group.dart'
    show reportCaptionLines, reportCaptionStyleOf;
import 'report_detail_cues.dart';

/// A check's row on the Checks page (`docs/calendar-checks-specs/pages.md`
/// §2.4): one [FormMeterRow] — the name, the state glyph at the name line's
/// end, the caption, and the meter of the one period the timeframe holds
/// (form 1) or a [CalendarCheckStrip] of its periods (forms 2 and 3).
///
/// A paused check is dimmed by parts — the name and the fills — never by an
/// `Opacity` over the row, so its caption keeps full ink (default M).
class CalendarCheckListRow extends FormDividedRow {
  const CalendarCheckListRow({
    super.key,
    required this.summary,
    required this.timeframe,
    required this.today,
    required this.weekStart,
    required this.labels,
    required this.captionLines,
    this.onOpen,
    this.opensEditor = false,
  });

  final CheckSummary summary;

  /// The week, month or year the page shows.
  final CheckTimeframe timeframe;

  /// Date-only UTC, the day [summary] was judged as of.
  final DateTime today;

  /// `DateTime.monday..sunday`: places a day among a week's slots.
  final int weekStart;

  final CheckLabels labels;

  /// From [CalendarCheckCaptionLines]: one count for the whole group, so
  /// the row's height never follows its caption's value.
  final int captionLines;

  /// What a tap opens. Null draws no chevron, speaks no hint and is no
  /// button: a row that opens nothing must not look as if it did.
  final VoidCallback? onOpen;

  /// [onOpen] opens the editor rather than the check's page — the hint says
  /// so ([editsOnOpen]).
  final bool opensEditor;

  /// Whether [summary]'s row opens the editor on its check rather than its
  /// page: a check that cannot be judged until edited (record §4.8, AP).
  static bool editsOnOpen(CheckSummary summary) => switch (summary.block) {
    CheckBlock.needsCategory ||
    CheckBlock.pattern ||
    CheckBlock.slowPattern => true,
    CheckBlock.unreadable || null => false,
  };

  /// The form [check]'s row takes on [scale]: a check this build cannot read
  /// has no periods to draw and wears a bare track (form 1).
  static CheckRowForm formFor(CalendarCheck check, CheckScale scale) =>
      check.isReadable
      ? CheckTimeframe.formOf(check.period, scale)
      : CheckRowForm.onePeriod;

  /// The caption's width in a group [groupWidth] wide: the text column of a
  /// row with no leading box.
  static double captionWidthOf(double groupWidth) =>
      groupWidth - RowMetrics.groupInset - FormMetrics.rowEndPadding;

  @override
  double get dividerIndent => RowMetrics.dividerIndentPlain;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final check = summary.check;
    final form = formFor(check, timeframe.scale);
    final state = checkRowStateOf(summary, form);
    final paused = !check.enabled;
    Color dim(Color color) => paused
        ? color.withValues(alpha: color.a * FormMetrics.switchedOffTextAlpha)
        : color;
    final focus = summary.focus;
    // A full primary bar on a missed "at most" read as success (default E).
    final missed = focus?.state == CheckPeriodState.missed;
    final opens = onOpen != null;
    final glyph = state == null ? null : _StateGlyph.of(state);
    return FormMeterRow(
      label: labels.displayName(check),
      labelColor: paused ? dim(scheme.onSurface) : null,
      labelTrailing: reportLabelEnd(
        state: glyph == null
            ? null
            : FormTrailingGlyph(icon: glyph.icon, color: glyph.colorIn(scheme)),
        opens: opens,
      ),
      caption: labels.caption(summary, timeframe, today: today),
      captionLines: captionLines,
      fraction: form == CheckRowForm.onePeriod ? focus?.fraction ?? 0 : null,
      meterColor: dim(missed ? scheme.onSurfaceVariant : scheme.primary),
      chart: form == CheckRowForm.onePeriod
          ? null
          : CalendarCheckStrip(
              marks: CheckMark.listOf(
                summary,
                timeframe,
                today: today,
                weekStart: weekStart,
              ),
              slots: form == CheckRowForm.monthShares
                  ? DateTime.monthsPerYear
                  : CheckTimeframe.slotsOf(check.period, timeframe.scale)!,
              dimmed: paused,
            ),
      onTap: onOpen,
      semanticsLabel: labels.spoken(summary, timeframe, today: today),
      semanticsHint: opens ? _hint() : null,
      identifier: SemanticsIds.checksRow(check.id),
    );
  }

  /// "Opens details", or "Opens the editor" for a check that must be edited
  /// first; Android only, the report's gate.
  String? _hint() {
    final details = reportDetailHint(ReportLabels(labels.l10n), opens: true);
    if (details == null || !opensEditor) return details;
    return labels.l10n.calendarCheckOpensEditorHint;
  }
}

/// A row's state as its glyph shows it (the pages spec §5): the shape and
/// the spoken word carry the state, the colour only follows it, and nothing
/// is `error` red but a check that cannot be judged.
enum _StateGlyph {
  kept(Icons.check_circle_rounded),
  missed(Icons.error_outline_rounded),
  open(Icons.radio_button_unchecked_rounded),
  onCourse(Icons.timelapse_rounded),
  behind(Icons.hourglass_bottom_rounded),
  notCounted(Icons.remove_circle_outline_rounded),
  paused(Icons.pause_circle_outline_rounded),
  needsCategory(Icons.link_off_rounded),
  pattern(Icons.warning_amber_rounded),
  newerVersion(Icons.system_update_alt_rounded);

  const _StateGlyph(this.icon);

  final IconData icon;

  static _StateGlyph of(CheckRowState state) => switch (state) {
    CheckRowState.kept => kept,
    CheckRowState.missed => missed,
    CheckRowState.open => open,
    CheckRowState.onCourse => onCourse,
    CheckRowState.behind => behind,
    CheckRowState.notCounted => notCounted,
    CheckRowState.paused => paused,
    CheckRowState.needsCategory => needsCategory,
    // A pattern that takes too long wears the unreadable pattern's glyph:
    // both are fixed in the editor; the words tell them apart.
    CheckRowState.badPattern || CheckRowState.slowPattern => pattern,
    CheckRowState.newerVersion => newerVersion,
  };

  Color colorIn(ColorScheme scheme) => switch (this) {
    kept => scheme.primary,
    missed => scheme.onSurface,
    needsCategory || pattern => scheme.error,
    open ||
    onCourse ||
    behind ||
    notCounted ||
    paused ||
    newerVersion => scheme.onSurfaceVariant,
  };
}

/// The caption lines of each group of the Checks page (§2.5 "Templates"):
/// the most any caption its checks can take wraps to at the group's caption
/// width, so every row of a group is as tall as its name lets it be and a
/// value never moves it. Measured again only when something the templates
/// read changes — the width, the text scale, the style, the locale, the
/// timeframe (and with it the week start), today, or the group's checks —
/// never on a value: the Goals card's memo.
class CalendarCheckCaptionLines {
  final Map<Object?, _Measured> _groups = {};

  /// [checks]' line count over [timeframe] in a group [groupWidth] wide;
  /// [group] names the group's entry (its period, or null for Paused).
  int linesFor(
    BuildContext context, {
    required Object? group,
    required List<CalendarCheck> checks,
    required CheckTimeframe timeframe,
    required DateTime today,
    required CheckLabels labels,
    required double groupWidth,
  }) {
    final style = reportCaptionStyleOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final width = CalendarCheckListRow.captionWidthOf(groupWidth);
    final key = (
      width: width,
      scaler: scaler,
      style: style,
      direction: direction,
      locale: labels.l10n.localeName,
      timeframe: timeframe,
      today: today,
    );
    final kept = _groups[group];
    if (kept != null && kept.key == key && listEquals(kept.checks, checks)) {
      return kept.lines;
    }
    final lines = reportCaptionLines(
      [
        for (final check in checks)
          ...labels.captionTemplates(check, timeframe, today: today),
      ],
      style: style,
      scaler: scaler,
      direction: direction,
      width: width,
    );
    _groups[group] = (key: key, checks: checks, lines: lines);
    return lines;
  }

  /// Forgets the groups not in [groups], so the memo never outgrows the
  /// page's list.
  void retain(Iterable<Object?> groups) {
    final keep = groups.toSet();
    _groups.removeWhere((group, _) => !keep.contains(group));
  }
}

typedef _Measured = ({Object key, List<CalendarCheck> checks, int lines});
