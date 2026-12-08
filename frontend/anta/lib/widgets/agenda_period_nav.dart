import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../constants/form_metrics.dart';
import '../utils/lru_cache.dart';
import 'automation_id.dart';

/// Everything the height of a nav's candidate titles depends on: the strings
/// (the locale's `yMMMM` of each month of [year] when there is one, and the
/// caller's templates joined by [AgendaPeriodNav._templateSeparator], `''`
/// on a month nav) and how they are laid out — the width they wrap in, the
/// text scale, the style, the direction and the line limit.
typedef _YearTitlesKey = ({
  String locale,
  int? year,
  String templates,
  double width,
  TextScaler scaler,
  TextStyle? style,
  TextDirection direction,
  int maxLines,
});

/// The navigation row above a month grid or a year overview: a chevron each
/// side, the period's title and count in the middle, and a button back to the
/// current period in a fixed slot so the title never shifts when it is
/// disabled. With [onTitleTap] the title becomes a control — the day list's
/// date picker, the overview's period menu — and wears a drop-down glyph to
/// say so.
///
/// The title may take two lines rather than drop its year ("Oktober 20…" at
/// 200 % on the device, Tier 3 D6), and it sits in a box as tall as the
/// tallest title the row will show — the twelve month titles of [month]'s
/// year, the Dates sheet's idiom — so paging from "Juli 2026" to "September
/// 2026" never grows the row and moves the grid under the finger.
class AgendaPeriodNav extends StatelessWidget {
  /// Side of the square slots the buttons sit in — a full Material touch
  /// target, matching the chevrons.
  static const double slot = FormMetrics.trailingButtonSize;

  /// How many entries [_yearTitleHeights] keeps: one per year shown at one
  /// locale, width, text scale and theme. A few dozen hold every year a
  /// session pages through at its one or two widths; the bound keeps
  /// rotations, scale changes and far jumps from growing the map for the
  /// life of the app.
  static const int yearTitleCacheSize = 32;

  /// The tallest of a year's twelve month titles, per everything that layout
  /// depends on ([_YearTitlesKey]).
  ///
  /// The row is rebuilt by every `setState` of the sheet or page above it —
  /// a day tap in the day list, a scope change, a page inside the year — and
  /// the twelve titles of one year lay out the same way each time, so their
  /// twelve formats and twelve `TextPainter` layouts are paid once per key
  /// rather than on every build. A static rather than a `State` field: a
  /// field would die with the day list and be measured again by its next
  /// opening and by the overview's nav, where one map serves every month nav
  /// of the session. The key holds every input of the layout — the line
  /// limit too, because a static outlives a hot reload that edits it — so an
  /// entry is never stale, only dropped, least recently used first.
  static final LruCache<_YearTitlesKey, double> _yearTitleHeights = LruCache(
    maxSize: yearTitleCacheSize,
  );

  static int _yearMeasurements = 0;

  /// How many times a year's twelve titles have been laid out — the misses
  /// of [_yearTitleHeights] — so a test can pin that a rebuild lays out none.
  @visibleForTesting
  static int get measurementCount => _yearMeasurements;

  final String title;

  /// The month [title] names, when the row heads a month grid. With it the
  /// title's box is measured over that year's twelve `yMMMM` titles; without
  /// it — a year nav, whose title is a bare year — over the title alone.
  final DateTime? month;

  /// The other titles this row will show, when they are not one year's
  /// months — the overview's list nav steps between a year, the presets and
  /// date spans — so the box is as tall as the tallest of them and the title
  /// itself, and a step never moves the list below. Measured and cached as
  /// [month]'s twelve are.
  final List<String>? titleTemplates;
  final String? subtitle;

  /// What the count's line says in place of [subtitle] when
  /// [subtitleTemplate] would shrink below its 1.0 size; null keeps
  /// [subtitle] either way.
  final String? compactSubtitle;

  /// The widest [subtitle] this row can show, written in 8s (the report's
  /// "888 events · 3 of 3 goals on pace", S4 Q): [subtitle] is drawn only
  /// when this template's width at the ambient scale fits the count's box
  /// without the shrink taking it below the 1.0 size, else
  /// [compactSubtitle]. The template decides, never the value, so stepping
  /// to a month with more events never swaps the line's form. Measured at
  /// 360: en 1.0 fits (185.9 of 208), de 1.0 just (207.5); en 1.3 shrinks
  /// to 0.86 and 2.0 to 0.56, de 2.0 to 0.50 — all at or above 1.0's size;
  /// ro at 1.0 (0.79) does not. Null draws [subtitle] as it always has.
  final String? subtitleTemplate;

  /// Makes the count's node a polite live region, so a screen reader speaks
  /// the line when it changes. Off by default: a nav whose count follows
  /// every step would speak on every step; the Checks page turns it on only
  /// while a slow read is said and answered (BM).
  final bool subtitleLive;
  final String previousTooltip;
  final String nextTooltip;
  final String todayTooltip;

  /// Null disables the button.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onToday;

  /// Called with the title's own context, so a caller can anchor a menu to
  /// the title.
  final ValueChanged<BuildContext>? onTitleTap;
  final String? titleTooltip;

  /// `SemanticsIds` for the four controls, each on the control's own node.
  /// Null leaves the node without an id, as every nav outside the day list:
  /// "Previous month" and "This year" repeat across surfaces, so a flow that
  /// walks the day list addresses its row by these.
  final String? previousIdentifier;
  final String? nextIdentifier;
  final String? todayIdentifier;
  final String? titleIdentifier;

  const AgendaPeriodNav({
    super.key,
    required this.title,
    this.month,
    this.titleTemplates,
    this.subtitle,
    this.compactSubtitle,
    this.subtitleTemplate,
    this.subtitleLive = false,
    required this.previousTooltip,
    required this.nextTooltip,
    required this.todayTooltip,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
    this.onTitleTap,
    this.titleTooltip,
    this.previousIdentifier,
    this.nextIdentifier,
    this.todayIdentifier,
    this.titleIdentifier,
  });

  /// Android 9 and later speak a tooltip beside a label only on a long
  /// press, so there the title's words ride in its hint too — the header
  /// menus' gate (`CalendarViewMenu`); iOS folds the tooltip into the label.
  static String? _hintFor(String? tooltip) =>
      defaultTargetPlatform == TargetPlatform.android ? tooltip : null;

  static Widget _identified(String? identifier, Widget child) =>
      identifier == null
      ? child
      : AutomationId(identifier: identifier, child: child);

  /// [text]'s height in [style] within [maxWidth], on at most the title's
  /// lines.
  static double _measure(
    String text,
    TextStyle? style,
    TextScaler scaler,
    TextDirection direction,
    double maxWidth,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: FormMetrics.periodTitleMaxLines,
    )..layout(maxWidth: maxWidth);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// Joins [titleTemplates] into the cache key's one string; no title holds
  /// a unit separator.
  static const String _templateSeparator = '\u001F';

  /// The box's height at the ambient text scale: the shown title's, and
  /// under a month grid at least the tallest of its year's twelve titles, so
  /// no month is taller than the box — the Dates sheet's `_monthTitleHeight`
  /// — and with [titleTemplates] at least the tallest of those. The shown
  /// title is one layout per build; the candidates come from
  /// [_yearTitleHeights].
  double _titleHeight(BuildContext context, TextStyle? style, double maxWidth) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final shown = _measure(title, style, scaler, direction, maxWidth);
    final shownMonth = month;
    final templates = titleTemplates;
    if (shownMonth == null && (templates == null || templates.isEmpty)) {
      return shown;
    }
    final tallestOfYear = _yearTitlesHeight((
      locale: Localizations.localeOf(context).toString(),
      year: shownMonth?.year,
      templates: templates?.join(_templateSeparator) ?? '',
      width: maxWidth,
      scaler: scaler,
      style: style,
      direction: direction,
      maxLines: FormMetrics.periodTitleMaxLines,
    ));
    return math.max(shown, tallestOfYear);
  }

  /// The tallest of the titles [key] names — a year's twelve `yMMMM` titles,
  /// the templates, or both — laid out on the first build that asks and
  /// remembered after.
  static double _yearTitlesHeight(_YearTitlesKey key) {
    final cached = _yearTitleHeights.get(key);
    if (cached != null) return cached;
    _yearMeasurements++;
    final format = DateFormat.yMMMM(key.locale);
    final candidates = <String>[
      if (key.year case final year?)
        for (var m = DateTime.january; m <= DateTime.december; m++)
          format.format(DateTime(year, m)),
      if (key.templates.isNotEmpty) ...key.templates.split(_templateSeparator),
    ];
    var height = 0.0;
    for (final candidate in candidates) {
      height = math.max(
        height,
        _measure(candidate, key.style, key.scaler, key.direction, key.width),
      );
    }
    _yearTitleHeights.put(key, height);
    return height;
  }

  /// The count's one-line height at the ambient scale, laid out unbounded:
  /// the box it shrinks inside (see [build]), so the row is as tall with a
  /// count that had to shrink as with one that did not.
  double _subtitleHeight(BuildContext context, String text, TextStyle? style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// [shown] or [compactSubtitle], by [subtitleTemplate]'s rule: the
  /// template laid out unbounded at the ambient scale, as the count's
  /// `FittedBox` lays it out, must fit [maxWidth] times the scale — a
  /// shrink that leaves the line at least as large as at 1.0.
  String _subtitleFor(
    BuildContext context,
    String shown,
    TextStyle? style,
    double maxWidth,
  ) {
    final template = subtitleTemplate;
    final compact = compactSubtitle;
    if (template == null || compact == null) return shown;
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      text: TextSpan(text: template, style: style),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    final scale =
        scaler.scale(FormMetrics.captionSize) / FormMetrics.captionSize;
    return width <= maxWidth * scale ? shown : compact;
  }

  /// The count's line: [text] shrinks rather than cuts ("32 Einträge · 1
  /// verpa…" at German 200 % between the chevrons and the today slot)
  /// inside a box of its one-line height at the current text scale, so a
  /// month with a longer count is no taller than one without — D7's idiom
  /// for the day numbers.
  Widget _count(BuildContext context, String text, TextStyle? style) =>
      SizedBox(
        height: _subtitleHeight(context, text, style),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, style: style, maxLines: 1, softWrap: false),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    // The sheet header's title role and the caption role: the nav heads its
    // surface the way a header does, and the count reads as a row's caption.
    final titleStyle = theme.textTheme.titleMedium?.copyWith(
      fontSize: FormMetrics.headerTitleSize,
      fontWeight: FontWeight.w500,
    );
    final subtitleStyle = theme.textTheme.bodyMedium?.copyWith(
      fontSize: FormMetrics.captionSize,
      height: FormMetrics.captionLineHeight / FormMetrics.captionSize,
      fontWeight: FontWeight.w400,
      color: colorScheme.onSurfaceVariant,
    );
    // The builder's constraints are exactly the text's — inside the jump
    // control, what the drop-down glyph leaves it — which is why the measure
    // happens here and not outside the row.
    Widget heading = LayoutBuilder(
      builder: (context, constraints) => SizedBox(
        height: _titleHeight(context, titleStyle, constraints.maxWidth),
        child: Center(
          widthFactor: 1,
          child: Text(
            title,
            style: titleStyle,
            textAlign: TextAlign.center,
            softWrap: true,
            maxLines: FormMetrics.periodTitleMaxLines,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
    if (onTitleTap case final onTap?) {
      final label = heading;
      heading = Tooltip(
        message: titleTooltip ?? '',
        child: Semantics(
          button: true,
          hint: _hintFor(titleTooltip),
          child: Builder(
            builder: (titleContext) => InkWell(
              onTap: () => onTap(titleContext),
              borderRadius: BorderRadius.circular(FormMetrics.chipRadius),
              child: Padding(
                padding: FormMetrics.periodNavTitlePadding,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: label),
                    Icon(
                      Icons.arrow_drop_down_rounded,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    heading = _identified(titleIdentifier, heading);
    return Padding(
      padding: FormMetrics.periodNavPadding,
      child: Row(
        children: [
          _identified(
            previousIdentifier,
            IconButton(
              tooltip: previousTooltip,
              iconSize: FormMetrics.periodNavGlyphSize,
              icon: const Icon(Icons.chevron_left_rounded),
              onPressed: onPrevious,
            ),
          ),
          Expanded(
            child: Column(
              children: [
                heading,
                if (subtitle case final subtitle?)
                  // Its own node whatever encloses the row: a loose text is
                  // absorbed by the nearest node above it, and under the day
                  // list's `day-list-body` container the count was announced
                  // as the body's label, before the scope chips, while under
                  // a sliver it had a node to itself (the simulator,
                  // 2026-10-03).
                  Semantics(
                    container: true,
                    // Null rather than false off it: the node every other nav
                    // builds stays exactly as it was.
                    liveRegion: subtitleLive ? true : null,
                    child: subtitleTemplate == null
                        ? _count(context, subtitle, subtitleStyle)
                        // The box's width decides the form, so it is read
                        // where the count is laid out.
                        : LayoutBuilder(
                            builder: (context, constraints) => _count(
                              context,
                              _subtitleFor(
                                context,
                                subtitle,
                                subtitleStyle,
                                constraints.maxWidth,
                              ),
                              subtitleStyle,
                            ),
                          ),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: slot,
            child: _identified(
              todayIdentifier,
              IconButton(
                tooltip: todayTooltip,
                iconSize: FormMetrics.periodNavGlyphSize,
                icon: const Icon(Icons.today_rounded),
                onPressed: onToday,
              ),
            ),
          ),
          _identified(
            nextIdentifier,
            IconButton(
              tooltip: nextTooltip,
              iconSize: FormMetrics.periodNavGlyphSize,
              icon: const Icon(Icons.chevron_right_rounded),
              onPressed: onNext,
            ),
          ),
        ],
      ),
    );
  }
}
