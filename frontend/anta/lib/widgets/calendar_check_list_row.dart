import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:intl/intl.dart' show DateFormat;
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
    show ReportTagCaptions, reportCaptionLines, reportCaptionStyleOf;
import 'report_detail_cues.dart';

/// A check's row on the Checks page (`docs/calendar-checks-specs/pages.md`
/// §2.4): one [FormMeterRow] — the name, the state glyph at the name line's
/// end, the caption, and the meter of the one period the timeframe holds
/// (form 1) or a [CalendarCheckStrip] of its periods (forms 2 and 3).
///
/// A paused check, and one that has ended, is dimmed by parts — the name
/// and the fills — never by an `Opacity` over the row, so its caption keeps
/// full ink (default M, the timeframes spec's I).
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

  /// The form [check]'s row takes on [scale], by its shape's length (FA): a
  /// check this build cannot read has no periods to draw and wears a bare
  /// track (form 1).
  static CheckRowForm formFor(CalendarCheck check, CheckScale scale) =>
      check.isReadable
      ? CheckTimeframe.formOf(check.shape, scale)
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
    final shapeForm = formFor(check, timeframe.scale);
    final state = checkRowStateOf(summary, shapeForm);
    // Past its end a check has no period here to draw: a bare track under
    // the day it ended.
    final form = state == CheckRowState.ended
        ? CheckRowForm.onePeriod
        : shapeForm;
    // An ended check is dimmed by the same parts as a paused one (I).
    final paused = !check.enabled || summary.ended;
    final focus = summary.focus;
    // A period left out wears a paused check's fill, once: a bar at full
    // ink under "Not counted" reads as progress where there is none.
    final quiet = paused || focus?.state == CheckPeriodState.excused;
    Color dim(Color color) =>
        color.withValues(alpha: color.a * FormMetrics.switchedOffTextAlpha);
    // A full primary bar on a missed "at most" read as success (default E).
    final missed = focus?.state == CheckPeriodState.missed;
    final fill = missed ? scheme.onSurfaceVariant : scheme.primary;
    final opens = onOpen != null;
    final glyph = state == null ? null : CheckStateGlyph.of(state);
    return FormMeterRow(
      label: labels.displayName(check),
      unbindLabelToFit: true,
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
      reserveUnderLabel: true,
      fraction: form == CheckRowForm.onePeriod ? focus?.fraction ?? 0 : null,
      meterColor: quiet
          ? fill.withValues(alpha: fill.a * CheckMetrics.quietMeterAlpha)
          : fill,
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
                  : CheckTimeframe.slotsOf(check.shape, timeframe.scale)!,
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
/// is `error` red but a check that cannot be judged. Shared with a check's
/// page, whose rows wear the same glyphs.
enum CheckStateGlyph {
  kept(Icons.check_circle_rounded),
  missed(Icons.error_outline_rounded),
  open(Icons.radio_button_unchecked_rounded),
  onCourse(Icons.timelapse_rounded),
  behind(Icons.hourglass_bottom_rounded),
  notCounted(Icons.remove_circle_outline_rounded),
  paused(Icons.pause_circle_outline_rounded),
  needsCategory(Icons.link_off_rounded),
  pattern(Icons.warning_amber_rounded),
  newerVersion(Icons.system_update_alt_rounded),

  /// No row state: a period sheet's event row for an occurrence still to
  /// come, told by its shape beside the missed one's rather than by a word
  /// in its caption alone.
  planned(Icons.schedule_rounded),
  ended(Icons.stop_circle_outlined);

  const CheckStateGlyph(this.icon);

  final IconData icon;

  static CheckStateGlyph of(CheckRowState state) => switch (state) {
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
    CheckRowState.ended => ended,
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
    newerVersion ||
    ended ||
    planned => scheme.onSurfaceVariant,
  };
}

/// The caption lines of each row of the Checks page (§2.5 "Templates", BC):
/// the most any caption the row's own check can take wraps to at the
/// caption width, or the caption it shows where a value the templates did
/// not foresee wraps further — a row is as tall as its templates or its
/// caption, whichever is more, since cut words are worse than a row that
/// grows. Within its templates neither a value nor a neighbour moves it.
///
/// The templates' answer is kept on the check instance with what the
/// strings are a function of — its block, the timeframe, the day, the
/// labels — and the layout's inputs, so a rebuild with the same checks
/// builds no string. Below it the layouts are kept by the strings
/// themselves in one bounded cache for every row: two checks with the same
/// templates are measured once, and a step between timeframes whose
/// templates are the same strings lays out nothing.
class CalendarCheckCaptionLines {
  final LruCache<_LayoutKey, int> _layouts = LruCache(
    maxSize: CheckMetrics.captionLayoutCacheSize,
  );

  /// The captions shown, by the same key: one per row, a page and the step
  /// before it.
  final LruCache<_LayoutKey, int> _shown = LruCache(
    maxSize: CheckMetrics.captionLayoutCacheSize,
  );

  /// Each check's last templates' answer, replaced when what it was a
  /// function of changes; it lives as long as the check instance does.
  final Expando<_KeptLines> _kept = Expando();

  /// The widest of a list of dates' names, by the names joined: the
  /// locale is in the names, the rest in [_widestIn].
  final Map<String, String> _widest = {};
  ({TextScaler scaler, TextStyle style, TextDirection direction})? _widestIn;

  int _layoutsDone = 0;
  int _templatesBuilt = 0;

  /// How many template sets and captions this memo has laid out: a suite
  /// counts what a step or a second row costs.
  @visibleForTesting
  int get layoutsDone => _layoutsDone;

  /// How many times this memo has built a check's templates.
  @visibleForTesting
  int get templatesBuilt => _templatesBuilt;

  /// [summary]'s row's line count over [timeframe] in a group [groupWidth]
  /// wide. [context] sits under the page's theme and `MediaQuery`: the
  /// caption's style, the text scaler and the direction are read from it.
  int linesFor(
    BuildContext context, {
    required CheckSummary summary,
    required CheckTimeframe timeframe,
    required DateTime today,
    required CheckLabels labels,
    required double groupWidth,
  }) {
    final check = summary.check;
    final width = CalendarCheckListRow.captionWidthOf(groupWidth);
    final scaler = MediaQuery.textScalerOf(context);
    final style = reportCaptionStyleOf(context);
    final direction = Directionality.of(context);
    final kept = _kept[check];
    final int templateLines;
    if (kept != null &&
        kept.block == summary.block &&
        kept.timeframe == timeframe &&
        kept.today == today &&
        identical(kept.labels, labels) &&
        kept.width == width &&
        kept.scaler == scaler &&
        kept.style == style &&
        kept.direction == direction) {
      templateLines = kept.lines;
    } else {
      _templatesBuilt++;
      templateLines = _linesOf(
        _layouts,
        _LayoutKey(
          width: width,
          scaler: scaler,
          style: style,
          direction: direction,
          templates: labels.captionTemplates(
            check,
            timeframe,
            today: today,
            block: summary.block,
            widest: (days, format) =>
                _widestDay(days, format, style, scaler, direction),
          ),
        ),
      );
      _kept[check] = _KeptLines(
        block: summary.block,
        timeframe: timeframe,
        today: today,
        labels: labels,
        width: width,
        scaler: scaler,
        style: style,
        direction: direction,
        lines: templateLines,
      );
    }
    final caption = labels.caption(summary, timeframe, today: today);
    if (caption.isEmpty) return templateLines;
    return math.max(
      templateLines,
      _linesOf(
        _shown,
        _LayoutKey(
          width: width,
          scaler: scaler,
          style: style,
          direction: direction,
          templates: [caption],
        ),
      ),
    );
  }

  int _linesOf(LruCache<_LayoutKey, int> cache, _LayoutKey key) {
    if (cache.get(key) case final lines?) return lines;
    final lines = reportCaptionLines(
      key.templates,
      style: key.style,
      scaler: key.scaler,
      direction: key.direction,
      width: key.width,
    );
    _layoutsDone++;
    cache.put(key, lines);
    return lines;
  }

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

/// What a check's templates' answer is a function of, and the answer.
final class _KeptLines {
  _KeptLines({
    required this.block,
    required this.timeframe,
    required this.today,
    required this.labels,
    required this.width,
    required this.scaler,
    required this.style,
    required this.direction,
    required this.lines,
  });

  final CheckBlock? block;
  final CheckTimeframe timeframe;
  final DateTime today;
  final CheckLabels labels;
  final double width;
  final TextScaler scaler;
  final TextStyle style;
  final TextDirection direction;
  final int lines;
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
