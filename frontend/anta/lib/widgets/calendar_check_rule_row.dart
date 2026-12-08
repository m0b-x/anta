import 'dart:math' as math;

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../constants/calendar_categories.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/calendar_icons.dart';
import '../constants/category_kinds.dart';
import '../constants/row_metrics.dart';
import '../models/calendar_check_report.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_row_state.dart';
import '../utils/lru_cache.dart';
import '../utils/report_labels.dart';
import 'calendar_check_list_row.dart' show CheckStateGlyph;
import 'event_avatar.dart';
import 'form_rows.dart';
import 'report_category_group.dart'
    show ReportTagCaptions, reportCaptionLines, reportCaptionStyleOf;
import 'report_detail_cues.dart';
import 'report_detail_scroll.dart' show ReportDetailScroll;

/// One rule of a check over one period (`docs/calendar-checks-specs/pages.md`
/// §3.2): the look of the rule's first category, its sentence, the state
/// glyph at the sentence's end, its progress as a one-rule check row says
/// it, and the meter of value ÷ target. A check's page's Now group draws
/// one per rule; the period sheet reuses it.
///
/// A paused check is dimmed by parts — the meter's fill — never by an
/// `Opacity` over the row, so the caption keeps full ink (default M).
class CalendarCheckRuleRow extends FormDividedRow {
  const CalendarCheckRuleRow({
    super.key,
    required this.result,
    required this.period,
    required this.kind,
    required this.today,
    required this.labels,
    required this.captionLines,
    required this.paused,
    required this.identifier,
    this.onTap,
  });

  final CheckRuleResult result;

  /// The period [result] was judged over.
  final CheckPeriodResult period;

  /// What the check is judged per: "2 more by Sunday" or "by Dec 31".
  final TargetPeriod kind;

  /// Date-only UTC: the running period's last day says "today".
  final DateTime today;

  final CheckLabels labels;

  /// From [CalendarCheckRuleCaptionLines]: the lines this rule's captions
  /// can take, so the row never follows its value.
  final int captionLines;

  /// The check is paused: the fill wears the paused dim.
  final bool paused;

  final String identifier;

  /// What a tap opens. Null draws the state glyph alone, speaks no hint and
  /// is no button: a row that opens nothing must not look as if it did.
  final VoidCallback? onTap;

  @override
  double get dividerIndent => FormMetrics.dividerIndentTitle;

  @override
  double dividerIndentIn(BuildContext context) =>
      FormMeterRow.isCompact(MediaQuery.textScalerOf(context))
      ? RowMetrics.dividerIndentWithGlyph
      : FormMetrics.dividerIndentTitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rule = result.rule;
    final glyph = CheckStateGlyph.of(checkRuleRowState(result, period));
    final categoryId = labels.firstCategoryId(rule);
    final Widget leading;
    final Widget compactLeading;
    if (categoryId == null) {
      leading = compactLeading = FormGlyph(
        icon: Icons.category_rounded,
        color: scheme.onSurfaceVariant,
      );
    } else {
      final category = CalendarCategories.resolve(categoryId);
      final icon =
          CalendarIcons.forKey(category.iconKey) ?? Icons.event_rounded;
      leading = EventAvatar(icon: icon, color: category.color);
      compactLeading = FormGlyph(icon: icon, color: category.color);
    }
    // A full primary bar on a missed "at most" read as success (default E).
    final fill =
        result.state == CheckRuleState.lost ||
            result.state == CheckRuleState.unsatisfied
        ? scheme.onSurfaceVariant
        : scheme.primary;
    // A period left out wears a paused check's fill, as the list's row and
    // the year's period rows do (BN).
    final quiet = paused || period.state == CheckPeriodState.excused;
    final opens = onTap != null;
    return FormMeterRow(
      leading: leading,
      compactLeading: compactLeading,
      label: labels.sentence(rule),
      // The one place the rule is spelled out: never cut (T2).
      labelMaxLines: null,
      // A bound run too wide for its line breaks at its binds, never inside
      // a word (EA).
      unbindLabelToFit: true,
      labelTrailing: reportLabelEnd(
        state: FormTrailingGlyph(
          icon: glyph.icon,
          color: glyph.colorIn(scheme),
        ),
        opens: opens,
      ),
      caption: labels.ruleResultCaption(result, period, kind, today: today),
      captionLines: captionLines,
      reserveUnderLabel: true,
      fraction: result.fraction,
      meterColor: quiet
          ? fill.withValues(alpha: fill.a * CheckMetrics.quietMeterAlpha)
          : fill,
      onTap: onTap,
      semanticsLabel: labels.ruleResultSpoken(
        result,
        period,
        kind,
        today: today,
      ),
      semanticsHint: reportDetailHint(ReportLabels(labels.l10n), opens: opens),
      identifier: identifier,
    );
  }
}

/// The caption lines of a check's rule rows (BC, BL): the most any caption
/// a rule can take over its period wraps to at the caption width, or the
/// caption it shows where a value its templates did not foresee wraps
/// further — cut words are worse than a row a line taller. Within its
/// templates neither a value nor another rule moves a row.
///
/// Kept by the page across rebuilds: a template set is built once per
/// rule, kind, day and layout, and laid out once per set of strings.
class CalendarCheckRuleCaptionLines {
  final LruCache<Object, int> _templates = LruCache(
    maxSize: CheckMetrics.captionLayoutCacheSize,
  );
  final LruCache<Object, int> _shown = LruCache(
    maxSize: CheckMetrics.captionLayoutCacheSize,
  );

  /// The widest of a list of dates' names, by the names joined, under the
  /// style it was measured in.
  final Map<String, String> _widest = {};
  Object? _widestIn;

  /// The caption's width in a body [bodyWidth] wide at [scaler]: the text
  /// column of a row with a glyph in its leading box.
  static double widthOf(double bodyWidth, TextScaler scaler) =>
      ReportDetailScroll.glyphRowTextWidth(bodyWidth, scaler);

  /// [CheckLabels]' `widest:` for dates drawn in [context]'s caption style,
  /// so a row sized over dates picks its widest by drawn width rather than
  /// by characters — the page's read rows share it with the rule rows.
  DateTime Function(List<DateTime> days, DateFormat format) widestIn(
    BuildContext context,
  ) {
    final style = reportCaptionStyleOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return (days, format) => _widestDay(days, format, style, scaler, direction);
  }

  /// [result]'s row's line count over [period] in a body [bodyWidth] wide;
  /// [context] gives the caption's style, the scaler and the direction.
  int linesFor(
    BuildContext context, {
    required CheckRuleResult result,
    required CheckPeriodResult period,
    required TargetPeriod kind,
    required DateTime today,
    required CheckLabels labels,
    required double bodyWidth,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = reportCaptionStyleOf(context);
    final direction = Directionality.of(context);
    final width = widthOf(bodyWidth, scaler);
    final layout = (
      width: width,
      scaler: scaler,
      style: style,
      direction: direction,
      labels: labels,
    );
    final templateKey = (
      layout: layout,
      rule: result.rule,
      kind: kind,
      today: today,
      running: period.running,
    );
    var lines = _templates.get(templateKey);
    if (lines == null) {
      lines = _measure(
        labels.ruleResultTemplates(
          result.rule,
          kind,
          today: today,
          running: period.running,
          widest: (days, format) =>
              _widestDay(days, format, style, scaler, direction),
        ),
        layout,
      );
      _templates.put(templateKey, lines);
    }
    final caption = labels.ruleResultCaption(
      result,
      period,
      kind,
      today: today,
    );
    final shownKey = (layout: layout, caption: caption);
    var shown = _shown.get(shownKey);
    if (shown == null) {
      shown = _measure([caption], layout);
      _shown.put(shownKey, shown);
    }
    return math.max(lines, shown);
  }

  static int _measure(
    List<String> templates,
    ({
      double width,
      TextScaler scaler,
      TextStyle style,
      TextDirection direction,
      CheckLabels labels,
    })
    layout,
  ) => reportCaptionLines(
    templates,
    style: layout.style,
    scaler: layout.scaler,
    direction: layout.direction,
    width: layout.width,
  );

  /// The day of [days] whose date in [format] draws widest in the caption's
  /// style (L1), each list measured once per scale, style and direction.
  DateTime _widestDay(
    List<DateTime> days,
    DateFormat format,
    TextStyle style,
    TextScaler scaler,
    TextDirection direction,
  ) {
    final measuredIn = (scaler: scaler, style: style, direction: direction);
    if (measuredIn != _widestIn) {
      _widestIn = measuredIn;
      _widest.clear();
    }
    final names = [for (final day in days) format.format(day)];
    final widest = _widest.putIfAbsent(
      names.join('\n'),
      () => ReportTagCaptions.widestOf(names, style, scaler, direction),
    );
    return days[names.indexOf(widest)];
  }
}
