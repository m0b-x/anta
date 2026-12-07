import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:material_ui/material_ui.dart';

import '../constants/calendar_check_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../models/calendar_check.dart';
import '../models/calendar_check_report.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_periods.dart';
import '../utils/calendar_check_row_state.dart';
import '../utils/lru_cache.dart';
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

  /// From [CalendarCheckCaptionLines]: the lines this row's own check can
  /// take (BC), so the row's height follows its definition, never its
  /// caption's value nor another check of its group.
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
      // The slot always exists: a row with no state holds the glyph's empty
      // box, so the name wraps the same on a past timeframe as on the
      // running one and the row never changes height with its state.
      labelTrailing: reportLabelEnd(
        state: glyph == null
            ? const SizedBox.square(dimension: FormMetrics.trailingIconSize)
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

/// The caption lines of each row of the Checks page (§2.5 "Templates", BC):
/// the most any caption the row's own check can take wraps to at the
/// caption width, so a row is as tall as its name and its definition let
/// it be, and neither a value nor a neighbour moves it.
///
/// The templates are strings built every call; what is kept is their
/// layout, keyed on exactly what a layout reads — the width, the text
/// scaler, the style, the direction and the strings themselves — in one
/// bounded cache for every row. So two checks with the same templates are
/// measured once, a step between timeframes whose templates are the same
/// strings lays out nothing, and nothing is keyed on a timeframe, a day or
/// a check's identity.
class CalendarCheckCaptionLines {
  final LruCache<_LayoutKey, int> _layouts = LruCache(
    maxSize: CheckMetrics.captionLayoutCacheSize,
  );

  int _layoutsDone = 0;

  /// How many template sets this memo has laid out: a suite counts what a
  /// step or a second row costs.
  @visibleForTesting
  int get layoutsDone => _layoutsDone;

  /// [summary]'s row's line count over [timeframe] in a group [groupWidth]
  /// wide.
  int linesFor(
    BuildContext context, {
    required CheckSummary summary,
    required CheckTimeframe timeframe,
    required DateTime today,
    required CheckLabels labels,
    required double groupWidth,
  }) {
    final key = _LayoutKey(
      width: CalendarCheckListRow.captionWidthOf(groupWidth),
      scaler: MediaQuery.textScalerOf(context),
      style: reportCaptionStyleOf(context),
      direction: Directionality.of(context),
      templates: labels.captionTemplates(
        summary.check,
        timeframe,
        today: today,
        block: summary.block,
      ),
    );
    if (_layouts.get(key) case final lines?) return lines;
    final lines = reportCaptionLines(
      key.templates,
      style: key.style,
      scaler: key.scaler,
      direction: key.direction,
      width: key.width,
    );
    _layoutsDone++;
    _layouts.put(key, lines);
    return lines;
  }
}

/// What one caption layout is a function of.
final class _LayoutKey {
  _LayoutKey({
    required this.width,
    required this.scaler,
    required this.style,
    required this.direction,
    required this.templates,
  });

  final double width;
  final TextScaler scaler;
  final TextStyle style;
  final TextDirection direction;
  final List<String> templates;

  @override
  bool operator ==(Object other) =>
      other is _LayoutKey &&
      other.width == width &&
      other.scaler == scaler &&
      other.style == style &&
      other.direction == direction &&
      listEquals(other.templates, templates);

  @override
  late final int hashCode = Object.hash(
    width,
    scaler,
    style,
    direction,
    Object.hashAll(templates),
  );
}
