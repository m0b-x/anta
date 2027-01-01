import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueListenable, precisionErrorTolerance, setEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart'
    show
        HitTestEntry,
        PipelineOwner,
        RenderAbstractViewport,
        RenderSliverMainAxisGroup,
        RenderSliverToBoxAdapter,
        RenderViewportBase,
        SliverGeometry;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;

import '../constants/alert_constants.dart';
import '../constants/analytics_metrics.dart';
import '../constants/category_kinds.dart' show CategoryKind;
import '../constants/category_profiles.dart';
import '../constants/event_digests.dart';
import '../constants/report_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/agenda_day_list.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_report.dart';
import '../models/overview_period.dart';
import '../models/overview_view.dart';
import '../models/report_breakdown.dart';
import '../models/report_cards.dart';
import '../models/report_detail.dart';
import '../models/report_period_choice.dart';
import '../utils/date_span_label.dart';
import '../utils/report_insight_filter.dart';
import '../utils/report_labels.dart';
import 'agenda_period_nav.dart';
import 'card_columns.dart';
import 'form_rows.dart';
import 'report_analytics_cards.dart';
import 'report_group_stack.dart';
import 'report_totals_card.dart';
import 'report_trend_chart.dart';
import 'report_when_chart.dart';
import 'report_year_cards.dart';

/// Hands the overview a span and an allowlist to list: a group's Show as
/// list, and the footer's.
typedef ReportShowAsList =
    void Function({
      required DateTime start,
      required DateTime end,
      required Set<String> categoryIds,
    });

/// The Report view's band: the period's title — the Period menu — with its
/// counts, the steps and the Today slot, drawn by the report page and by the
/// guide's screen stage over plain inputs, so the two never drift (D74, the
/// owner's one-copy rule D59).
///
/// A null callback disables its control where it stands, never hides it:
/// the stage draws the range this way.
class ReportBand extends StatefulWidget {
  const ReportBand({
    super.key,
    required this.period,
    this.home,
    this.report,
    this.folding = false,
    required this.today,
    this.years,
    required this.labels,
    this.onTitleTap,
    this.onStep,
    this.onHome,
    this.navIdentifier,
  });

  /// The nav's ids, handed `previous`, `next`, `today` or `title`; null
  /// keeps the report page's own (`report-nav-*`). The guide's stage gives
  /// its own, so a flow never finds the page's ids on the guide (D86).
  final String Function(String control)? navIdentifier;

  /// The period titled — the pick, while a refold runs too; null until the
  /// settings have loaded.
  final OverviewPeriod? period;

  /// The period as picked, which the Today slot returns to and names.
  final OverviewPeriod? home;

  /// The report whose counts the subtitle reads; null before the first.
  final CalendarReport? report;

  /// Whether a refold runs: the subtitle is blank, so the new title never
  /// reads the old counts.
  final bool folding;

  /// Date-only UTC today, which a step and the titles' year are read from.
  final DateTime today;

  /// The years a step may reach; null steps nowhere.
  final AgendaYearBounds? years;

  final ReportLabels labels;

  /// The title's tap, handed the title as the menu's anchor.
  final ValueChanged<BuildContext>? onTitleTap;

  /// A step by the period's own length, handed −1 or 1; offered only in a
  /// direction the period can step to.
  final ValueChanged<int>? onStep;

  /// The Today slot's tap; offered only while the period is not the home.
  final VoidCallback? onHome;

  /// [choice]'s name in the Period menu, which the band measures its title
  /// against too.
  static String choiceLabel(AppLocalizations l10n, ReportPeriodChoice c) {
    return switch (c) {
      ReportPeriodChoice.thisWeek => l10n.overviewPeriodThisWeek,
      ReportPeriodChoice.lastWeek => l10n.reportPeriodLastWeek,
      ReportPeriodChoice.nextWeek => l10n.reportPeriodNextWeek,
      ReportPeriodChoice.thisMonth => l10n.overviewPeriodThisMonth,
      ReportPeriodChoice.lastMonth => l10n.reportPeriodLastMonth,
      ReportPeriodChoice.nextMonth => l10n.reportPeriodNextMonth,
      ReportPeriodChoice.thisYear => l10n.upcomingPeriodWholeYear,
      ReportPeriodChoice.lastYear => l10n.reportPeriodLastYear,
      ReportPeriodChoice.last12Months => l10n.overviewPeriodLast12Months,
      ReportPeriodChoice.last90Days => l10n.overviewPeriodLast90Days,
      ReportPeriodChoice.custom => l10n.upcomingPeriodCustom,
    };
  }

  @override
  State<ReportBand> createState() => _ReportBandState();
}

class _ReportBandState extends State<ReportBand> {
  String? _templatesKey;
  List<String> _templates = const [];

  /// Every title the band may show — the menu's labels, the year, the twelve
  /// month names, and for every month a same-year and a cross-year span with
  /// two-digit days, which a week is titled with too — so a step never moves
  /// the body (the overview's list nav rule). Built once per locale and year.
  List<String> _titleTemplates(AppLocalizations l10n, DateTime today) {
    final year = today.year;
    final key = '${l10n.localeName} $year';
    if (key == _templatesKey) return _templates;
    _templatesKey = key;
    return _templates = List.unmodifiable([
      for (final choice in ReportPeriodChoice.values)
        ReportBand.choiceLabel(l10n, choice),
      '$year',
      for (var m = DateTime.january; m <= DateTime.december; m++) ...[
        OverviewMonthPeriod(year, m).menuValue(l10n),
        dateSpanLabel(
          l10n,
          DateTime.utc(year, m, 10),
          DateTime.utc(year, m, 28),
        ),
        dateSpanLabel(
          l10n,
          DateTime.utc(year - 1, m, 28),
          DateTime.utc(year, m, 28),
        ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final labels = widget.labels;
    final period = widget.period;
    final home = widget.home;
    final report = widget.report;
    final years = widget.years;
    final onStep = widget.onStep;
    final onHome = widget.onHome;
    bool canStep(int direction) =>
        period != null &&
        years != null &&
        period.stepped(
              direction: direction,
              today: widget.today,
              yearBounds: years,
            ) !=
            null;
    final settled = report != null && !widget.folding;
    // The goals form only where it fits at the 1.0 size (Q); the nav owns
    // the box, so it decides between the two forms handed to it.
    final goalsForm =
        settled &&
        report.goals.isNotEmpty &&
        report.tense != ReportTense.future;
    return AgendaPeriodNav(
      title: period == null ? '' : labels.periodName(period),
      titleTemplates: _titleTemplates(l10n, widget.today),
      // Never null: a null subtitle drops the count's line, and the band
      // would grow under the finger when the first report lands. Blank
      // while a refold runs, so the new title never reads the old counts —
      // a no-break space, whose line is a word's height at every scale
      // where an empty string's fell a pixel short at 1.3.
      subtitle: report == null || widget.folding
          ? ' '
          : labels.subtitle(report),
      compactSubtitle: goalsForm ? labels.subtitle(report, goals: false) : null,
      subtitleTemplate: goalsForm
          ? labels.subtitleTemplate(
              report.goals.length,
              past: report.tense == ReportTense.past,
            )
          : null,
      previousTooltip: l10n.overviewPeriodPrevious,
      nextTooltip: l10n.overviewPeriodNext,
      todayTooltip: l10n.overviewPeriodHome(
        home == null ? '' : labels.periodName(home),
      ),
      titleTooltip: l10n.overviewPeriod,
      previousIdentifier:
          widget.navIdentifier?.call('previous') ??
          SemanticsIds.reportNavPrevious,
      nextIdentifier:
          widget.navIdentifier?.call('next') ?? SemanticsIds.reportNavNext,
      todayIdentifier:
          widget.navIdentifier?.call('today') ?? SemanticsIds.reportNavToday,
      titleIdentifier:
          widget.navIdentifier?.call('title') ?? SemanticsIds.reportNavTitle,
      onTitleTap: widget.onTitleTap,
      onPrevious: onStep != null && canStep(-1) ? () => onStep(-1) : null,
      onNext: onStep != null && canStep(1) ? () => onStep(1) : null,
      onToday: onHome == null || home == null || period == home ? null : onHome,
    );
  }
}

/// The Report view's body — Goals, Insights, Due soon, Totals, on a whole
/// year Records and Months, Categories, By tag, Over time, When, Balance,
/// Missed and Ahead in [cards]' order, then the footer, ending in
/// the [EndSlackSliver] — drawn by the report page and by the guide's screen
/// stage over plain inputs, so the two never drift (D74, the owner's
/// one-copy rule D59). It writes nothing and owns no data.
///
/// Under [ReportLayout.mac] the cards stand in two columns of the one scroll,
/// each kind always on the same side, where the body has the width for two
/// ([SliverCardColumns]); elsewhere in one, in [cards]' order.
///
/// Every callback is what leaves the body; null leaves its control inert —
/// a row with no tap, a footer action disabled at 38 % — while the folds
/// stay live, since they are the body's own; [onCompare] and [onDetail] are
/// the exceptions. Before the first report it draws the Totals frame with
/// dashes, so a page never opens on a spinner.
class ReportBody extends StatefulWidget {
  const ReportBody({
    super.key,
    required this.report,
    required this.period,
    this.categoryIds = const {},
    required this.today,
    required this.years,
    required this.weekStart,
    required this.labels,
    required this.folds,
    this.scroll,
    this.slack,
    required this.bottomClearance,
    required this.use24Hour,
    this.onDatedTap,
    this.onRoutineTap,
    this.onDueTap,
    this.onReveal,
    this.onPresence,
    this.onShowAsList,
    this.onMoreCategories,
    this.onShare,
    this.onSend,
    this.onShrink,
    this.compare = ReportCompare.previous,
    this.compareView,
    this.foldedCompareView,
    this.views = const [],
    this.onCompare,
    this.onDetail,
    this.cards = ReportCards.defaults,
    this.layout = ReportLayout.phone,
  });

  /// Whose measures the body is drawn at: the sides, the columns, the Totals'
  /// figure. The phone's unless the surface asks for the Mac's, so the guide's
  /// stage draws the phone's Report on either.
  final ReportLayout layout;

  /// The cards drawn, in their order, as Settings → Calendar → Report cards
  /// holds them (W): an off card is absent with its label and its gap,
  /// never collapsed, and a tap that would land in it has none. The footer
  /// is no card and always closes the body.
  final ReportCards cards;

  /// The report drawn; null before the first.
  final CalendarReport? report;

  /// The period [report] was folded for — the caption, the comparison and
  /// the footer read it, never the pick a refold is running for (D36.9);
  /// null with [report].
  final OverviewPeriod? period;

  /// The allowlist [report] was folded over; empty is every category.
  final Set<String> categoryIds;

  /// Date-only UTC today, which the comparison's step and the rows read.
  final DateTime today;

  /// The years a step may reach, for the comparison's previous period.
  final AgendaYearBounds years;

  /// The calendar's first weekday, the trend's columns.
  final CalendarWeekStart weekStart;

  final ReportLabels labels;

  /// Which groups are open and which show every row; kept by the surface,
  /// per visit (X).
  final ReportGroupFolds folds;

  /// The surface's one scroll, which "Show less" moves so "n more" stays
  /// under the finger (S); null gives the body one of its own.
  final ScrollController? scroll;

  /// The arms and releases of the body's [EndSlackSliver], counted by the
  /// surface (D40); null never arms it.
  final ValueListenable<({int arms, int releases})>? slack;

  /// The larger of the keyboard and the system inset, which the body pads
  /// its bottom by.
  final double bottomClearance;

  /// Whether the phone is on the 24-hour clock: a row's start reads as
  /// every other calendar time does.
  final bool use24Hour;

  /// A dated row's tap.
  final void Function(ReportDatedRow row)? onDatedTap;

  /// A routine aggregate's tap.
  final void Function(ReportRoutineRow row)? onRoutineTap;

  /// A Due soon row's tap (M); the surface picks the day it opens on.
  final void Function(ReportDueRow row)? onDueTap;

  /// Called when an insight's tap moves the body to one of its
  /// own cards — a group opened and scrolled to, the Due soon card scrolled
  /// to — so the surface can click. Null leaves those rows with no tap, as
  /// the guide's stage draws them; a tap that leaves the body reads
  /// [onMoreCategories] or [onShowAsList] instead.
  final VoidCallback? onReveal;

  /// A Missed row's presence button, handed the status to write; null draws
  /// no button.
  final void Function(ReportDatedRow row, bool missed)? onPresence;

  /// A group's or the footer's Show as list, and a Records row's tap — the
  /// record's days (D14).
  final ReportShowAsList? onShowAsList;

  /// "n more categories", handed the report, the card's [largest] group's
  /// count — the sheet's meters compare with it — and whether the period
  /// crosses a month.
  final void Function(
    CalendarReport report, {
    required int largest,
    required bool spansMonths,
  })?
  onMoreCategories;

  /// Share report, handed the report shown, the period's name and what the
  /// caption compares it against — [against] a period, or [beside] a saved
  /// view's name, never both.
  final void Function(
    CalendarReport report, {
    required String periodName,
    required String? against,
    required String? beside,
  })?
  onShare;

  /// Send me this report, handed the period and allowlist the report was
  /// folded for.
  final void Function(OverviewPeriod period, Set<String> categoryIds)? onSend;

  /// Called before a frame that may shrink the content under the finger —
  /// a header close, "Show less" — so the surface can arm [slack].
  final VoidCallback? onShrink;

  /// The comparison asked for, which the Compare with row names. What the
  /// body draws — deltas, the second Totals card, the caption — reads
  /// [CalendarReport.compare] instead: the fold's truth, which falls back
  /// to the previous period where the asked one could not fold.
  final ReportCompare compare;

  /// The saved view asked for under [ReportCompare.view], which the row
  /// names.
  final OverviewView? compareView;

  /// The saved view [report] was folded beside, which the second Totals
  /// card and the caption name: while a refold runs it is still the old
  /// report's, so the card never wears the new pick's name over the old
  /// numbers (D36.9). Null under a view names it as the row's no-view word.
  final OverviewView? foldedCompareView;

  /// The saved views in their stored order: the Compare with menu's items.
  final List<OverviewView> views;

  /// A pick in the Compare with menu, handed the choice and, for a saved
  /// view, the view. Null draws no Compare with row at all — the one
  /// control here a null callback hides rather than disables (S5 A): the
  /// guide's stage has no comparison to offer, so a dimmed row would only
  /// teach a dead control.
  final void Function(ReportCompare compare, OverviewView? view)? onCompare;

  /// A card's way to the numbers behind it, handed the subject to open
  /// (`docs/calendar-report-details-roadmap.md` §5.1). Null leaves every
  /// detail target inert and cue-less — the family of controls here that a
  /// null callback hides rather than disables, as [onCompare] is, for the
  /// same reason (D15): the guide's stage has no page to open, so a chevron
  /// there would only teach a dead control.
  final void Function(ReportDetailSubject subject)? onDetail;

  /// The categories [report]'s Months card draws a strip for — a group with
  /// both a year of months and a kept span — which the page's slack rule
  /// compares too: a strip set that changes moves Categories.
  static Set<String> stripIds(CalendarReport report) {
    final year = report.year;
    if (year == null) return const {};
    return {
      for (final group in report.categories)
        if (year.months[group.categoryId] != null &&
            year.spans[group.categoryId] != null)
          group.categoryId,
    };
  }

  /// The insights the Insights card draws: the page's filter, which drops
  /// what Goals and Due soon already say when [cards] draws them; none in a
  /// plan, where nothing has happened to remark on. The page's slack rule
  /// compares them too: a row's height follows its sentence.
  static List<ReportInsight> pageInsights(
    CalendarReport report,
    ReportCards cards,
  ) => report.tense == ReportTense.future
      ? const []
      : ReportInsightFilter.forPage(report, cards: cards);

  @override
  State<ReportBody> createState() => _ReportBodyState();
}

class _ReportBodyState extends State<ReportBody> {
  ScrollController? _ownScroll;

  ScrollController get _scroll =>
      widget.scroll ?? (_ownScroll ??= ScrollController());

  /// The Categories card's stack, which an insight's tap opens a group of
  /// and scrolls to (G); a goal's opens its Goal page (D14).
  final GlobalKey<ReportGroupStackState> _categories = GlobalKey();

  /// The By tag card's stack, which an insight about a tag opens the tag of
  /// and scrolls to.
  final GlobalKey<ReportGroupStackState> _tags = GlobalKey();

  /// The Due soon card's label, which an insight's tap scrolls to the top.
  final GlobalKey _dueSoonLabel = GlobalKey();

  /// How many reports of the same look have replaced the one drawn; the
  /// refold anchor acts on a count that moved, so a build only hands it
  /// over (R).
  int _refolds = 0;

  /// The section labels laid out, which the refold anchor is picked from.
  final _LabelAnchors _anchors = _LabelAnchors();

  /// The label of the card last acted in since the report drawn arrived, which
  /// the next one holds: with two columns in one scroll the label nearest the
  /// top may be across, and what changes above it would take the card under
  /// the pointer along. Told by the Mac's cards alone ([_ActedCard]); null
  /// leaves the choice to where the reader is.
  Object? _acted;

  /// The marks whose report is still to come. Each arrives as one of its own,
  /// so a mark made while the one before it is being counted is not answered
  /// by that one's report, and its card stays the one held.
  int _marksDue = 0;

  /// One key per card of the Mac's body, and one for the last group: a card
  /// that changes column when the body's width does keeps its state, the focus
  /// in it and the menu open from it.
  final Map<Object, GlobalKey> _cardKeys = {};

  /// The Totals block as last built, and the side-by-side choice it was
  /// built for: its [SliverLayoutBuilder] calls back on every scroll frame
  /// — the constraints carry the offset — and the same widget handed back
  /// rebuilds nothing. Dropped by every build of the body.
  ({bool sideBySide, Widget block})? _totalsBlock;

  /// Whether the last layout put the cards in two columns; null before the
  /// first, and for the phone's body, which has no columns.
  bool? _inColumns;

  /// Whether the frame being built holds a label for a new report already, so
  /// that a change of columns in the same frame does not pick another.
  bool _refolding = false;

  /// Only a refold — a new report for the same period and allowlist, a
  /// compare pick's included — moves the anchor (§2.6). A step, a pick or a
  /// category change is another report altogether: it keeps the raw
  /// offset, and the page releases its end slack for it, which a correction
  /// would then spring back from. The anchor is decided here, from the
  /// labels' last layout, before the frame that lays the new report out
  /// (S6 H): the label of the card last acted in, else the nearest label at or
  /// above the viewport's top, or, when its card leaves with the new report,
  /// the next label that stays.
  @override
  void didUpdateWidget(ReportBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    final report = widget.report;
    if (report == null || identical(oldWidget.report, report)) return;
    if (oldWidget.report != null &&
        oldWidget.period == widget.period &&
        setEquals(oldWidget.categoryIds, widget.categoryIds)) {
      _refolds++;
      _refolding = true;
      _anchors.held = _labelToHold(
        oldWidget.report!,
        oldWidget.cards,
        among: _labelIds(report, widget.cards),
        acted: _acted,
      );
    }
    _marksDue = math.max(0, _marksDue - 1);
    if (_marksDue == 0) _acted = null;
  }

  /// The label of [among] to keep in place, by the last layout, which drew
  /// [drawn] under [cards]; null holds none.
  Object? _labelToHold(
    CalendarReport drawn,
    ReportCards cards, {
    required Set<Object> among,
    Object? acted,
  }) {
    final scroll = _scroll;
    if (!scroll.hasClients) return null;
    return _anchors.heldFor(
      scroll.position.pixels,
      among: among,
      acted: acted,
      endColumn: _inColumns ?? false
          ? _labelIds(drawn, cards, where: _inEndColumn)
          : const {},
    );
  }

  /// Keeps what is read in place while the cards go from one column to two, or
  /// back, under a scroll that moved by nothing: the label nearest the top
  /// stays where it is on screen, whichever column it goes to. Never the saved
  /// view's label: side by side with the page's it is no label of its own, and
  /// that turns with the columns. Called before the layout that moves the
  /// cards.
  void _holdAcrossColumns() {
    final report = widget.report;
    if (report == null || _refolding) return;
    final held = _labelToHold(
      report,
      widget.cards,
      among: _labelIds(report, widget.cards)..remove(#view),
    );
    if (held != null) _anchors.keepOnScreen(held, _scroll.position.pixels);
  }

  /// Remembers the first label [where] finds as the card acted in, or with
  /// [last] the last one.
  void _actedIn(
    bool Function(ReportCardKind kind)? where, {
    bool last = false,
  }) {
    final report = widget.report;
    if (report == null) return;
    final labels = _labelIds(report, widget.cards, where: where);
    _acted = last ? labels.lastOrNull : labels.firstOrNull;
  }

  /// The ids of the section labels a build of [report] under [cards]
  /// draws, in its order and by the same conditions the build reads. A
  /// saved view's label is listed whenever one is folded: side by side it
  /// shares the Totals row and is never laid out on its own, so it can
  /// never be picked. [where] keeps the labels of some kinds alone.
  static Set<Object> _labelIds(
    CalendarReport report,
    ReportCards cards, {
    bool Function(ReportCardKind kind)? where,
  }) => {
    for (final kind in where == null ? cards.shown : cards.shown.where(where))
      ...switch (kind) {
        ReportCardKind.goals => [if (report.goals.isNotEmpty) #goals],
        ReportCardKind.insights => [
          if (ReportBody.pageInsights(report, cards).isNotEmpty) #insights,
        ],
        ReportCardKind.dueSoon => [if (report.dueSoon.isNotEmpty) #dueSoon],
        ReportCardKind.totals => [
          #totals,
          if (report.compare == ReportCompare.view && report.compared != null)
            #view,
        ],
        ReportCardKind.records => [
          if (report.year?.records.isNotEmpty ?? false) #records,
        ],
        ReportCardKind.months => [
          if (ReportBody.stripIds(report).isNotEmpty) #months,
        ],
        ReportCardKind.categories => [
          if (report.categories.isNotEmpty) ReportCard.categories,
        ],
        ReportCardKind.tags => [if (report.tags.isNotEmpty) #tags],
        ReportCardKind.overTime => [if (report.trend != null) #overTime],
        ReportCardKind.when => [if (report.when?.busiestWeekday != null) #when],
        ReportCardKind.balance => [
          if (report.balance.length >= AnalyticsMetrics.balanceMinAreas)
            #balance,
        ],
        ReportCardKind.missed => [
          if (report.missed.isNotEmpty) ReportCard.missed,
        ],
        ReportCardKind.ahead => [if (report.ahead.isNotEmpty) ReportCard.ahead],
      },
  };

  /// Whether [kind] stands in the second of two columns: the charts and what
  /// was missed or is to come, beside the goals, the figures and the groups.
  /// By kind and never by height, or a card would change sides when the
  /// period does (`docs/macos-overview.md` V4).
  static bool _inEndColumn(ReportCardKind kind) => switch (kind) {
    ReportCardKind.goals ||
    ReportCardKind.insights ||
    ReportCardKind.dueSoon ||
    ReportCardKind.totals ||
    ReportCardKind.records ||
    ReportCardKind.months ||
    ReportCardKind.categories ||
    ReportCardKind.tags => false,
    ReportCardKind.overTime ||
    ReportCardKind.when ||
    ReportCardKind.balance ||
    ReportCardKind.missed ||
    ReportCardKind.ahead => true,
  };

  /// Whether the owner's cards draw [kind].
  bool _shows(ReportCardKind kind) => !widget.cards.off.contains(kind);

  @override
  void dispose() {
    _ownScroll?.dispose();
    super.dispose();
  }

  /// Before the first report: the Totals frame with dashes, so the page
  /// never opens on a spinner.
  static const List<ReportTileValue> _placeholderTiles = [
    ReportTileValue(tile: ReportTile.events, value: 0),
    ReportTileValue(tile: ReportTile.hours, value: 0),
  ];

  /// From this body width a saved view's Totals card stands beside the
  /// page's rather than under it (S5 §2.5): Material 3's compact window
  /// ends here, and two half cards narrower than this wrap their tiles.
  static const double _compareSideBySideWidth = 600;

  /// [tiles] with no deltas: a saved view's two cards are the comparison,
  /// so neither draws one (S5 I).
  static List<ReportTileValue> _withoutDeltas(List<ReportTileValue> tiles) => [
    for (final tile in tiles)
      ReportTileValue(tile: tile.tile, value: tile.value, of: tile.of),
  ];

  /// The report [_bareTiles] last stripped, and its two cards' tiles.
  CalendarReport? _bareFor;
  ({List<ReportTileValue> shown, List<ReportTileValue> compared})? _bare;

  /// [report]'s and its saved view's tiles with no deltas, once per report.
  ({List<ReportTileValue> shown, List<ReportTileValue> compared}) _bareTiles(
    CalendarReport report,
    CalendarReport compared,
  ) {
    final bare = _bare;
    if (bare != null && identical(report, _bareFor)) return bare;
    _bareFor = report;
    return _bare = (
      shown: _withoutDeltas(report.tiles),
      compared: _withoutDeltas(compared.tiles),
    );
  }

  /// What the caption and the spoken deltas compare [report] against: the
  /// previous period by its name, the shown one stepped back, or the span of
  /// its days counted (D36.3); last year by the compared span itself, as
  /// the insights name it — a whole month or year by its name, anything
  /// else, a month so far included, by its counted days (D28).
  String? _againstName(
    CalendarReport report,
    OverviewPeriod period,
    ReportLabels labels,
  ) {
    if (report.compare == ReportCompare.lastYear) {
      return report.previousSpan == null
          ? null
          : labels.comparedSpanName(report);
    }
    return labels.comparisonName(
      report,
      previous: period.stepped(
        direction: -1,
        today: widget.today,
        yearBounds: widget.years,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final labels = widget.labels;
    final report = widget.report;
    final period = widget.period;
    // A saved view's fold, drawn as a second Totals card; the last year's
    // and the previous period's are read through the tiles' deltas.
    final compared = report?.compare == ReportCompare.view
        ? report?.compared
        : null;
    final viewName =
        widget.foldedCompareView?.name ??
        labels.compareName(ReportCompare.view);
    final beside = compared == null ? null : viewName;
    final against = report == null || period == null || compared != null
        ? null
        : _againstName(report, period, labels);
    final caption = report == null || period == null
        ? null
        : labels.caption(
            report,
            periodName: labels.periodName(period),
            against: against,
            beside: beside,
          );
    final clearance = widget.bottomClearance;
    final slack = widget.slack;
    final mac = widget.layout == ReportLayout.mac;
    final side = mac ? SliverCardColumns.sideInset : RowMetrics.groupInset;
    // The body's own width, not the screen's, decides how a saved view's
    // card stands (S5 §2.5); read around the Totals block alone, so a
    // change of height rebuilds no other card. Keyed: the cards above may
    // change their count of slivers, and the anchors inside keep their last
    // layout (R).
    final totals = SliverLayoutBuilder(
      key: const ValueKey(#totals),
      builder: (context, constraints) {
        final sideBySide =
            constraints.crossAxisExtent + 2 * side >= _compareSideBySideWidth;
        final built = _totalsBlock;
        if (built != null && built.sideBySide == sideBySide) {
          return built.block;
        }
        final block = SliverMainAxisGroup(
          slivers: _totalsCards(
            l10n,
            labels,
            report,
            compared: compared,
            viewName: viewName,
            against: against,
            caption: caption,
            sideBySide: sideBySide,
          ),
        );
        _totalsBlock = (sideBySide: sideBySide, block: block);
        return block;
      },
    );
    _totalsBlock = null;
    final footer = period == null || report == null
        ? const <Widget>[]
        : [
            SliverToBoxAdapter(
              child: RepaintBoundary(
                child: _buildFooter(
                  l10n,
                  labels,
                  report,
                  period: period,
                  categoryIds: widget.categoryIds,
                  against: against,
                  beside: beside,
                ),
              ),
            ),
          ];
    // Before the first report only the Totals frame with dashes, whatever the
    // cards say: the loading look is not a card the owner turned off, and a
    // page opening on dashes, then blank, then the report would flicker.
    final cards = report == null
        ? [
            (kind: ReportCardKind.totals, slivers: [totals]),
          ]
        : [
            for (final kind in widget.cards.shown)
              (
                kind: kind,
                slivers: _card(kind, l10n, labels, report, totals: totals),
              ),
          ];
    Widget scrollView(Widget cards) => CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            side,
            FormMetrics.bodyTop,
            side,
            FormMetrics.bodyBottom + clearance,
          ),
          sliver: cards,
        ),
        if (slack == null)
          EndSlackSliver(arms: 0, clearance: clearance)
        else
          ValueListenableBuilder(
            valueListenable: slack,
            builder: (_, slack, _) => EndSlackSliver(
              arms: slack.arms,
              releases: slack.releases,
              clearance: clearance,
            ),
          ),
      ],
    );
    return Semantics(
      container: true,
      identifier: SemanticsIds.reportBody,
      child: mac
          ? _inCardColumns(cards, footer: footer, scrollView: scrollView)
          : scrollView(
              SliverMainAxisGroup(
                slivers: _spaced([
                  for (final card in cards) card.slivers,
                  footer,
                ]),
              ),
            ),
    );
  }

  /// The Mac's [cards] in the [scrollView]: two columns where the body fits
  /// two, whatever the cards, the page's last group ending the second; else
  /// one, in the phone's order. A side with no card keeps its column, so no
  /// card changes its width because a row of another came or went.
  Widget _inCardColumns(
    List<({ReportCardKind kind, List<Widget> slivers})> cards, {
    required List<Widget> footer,
    required Widget Function(Widget cards) scrollView,
  }) {
    final columns = [
      for (final (:kind, :slivers) in cards)
        (
          inEnd: _inEndColumn(kind),
          slivers: _kept(
            kind,
            slivers,
            onActed: () => _actedIn((other) => other == kind),
          ),
        ),
      // The last group is no card and has no label: it hangs from the card
      // above it, whose label is the one that holds it.
      (
        inEnd: true,
        slivers: _kept(
          #footer,
          footer,
          onActed: () =>
              _actedIn(_inColumns ?? false ? _inEndColumn : null, last: true),
        ),
      ),
    ];
    Widget column(bool Function(bool inEnd) where) => SliverMainAxisGroup(
      slivers: _spaced([
        for (final card in columns)
          if (where(card.inEnd)) card.slivers,
      ]),
    );
    final one = SliverCardColumns(start: column((_) => true));
    final two = SliverCardColumns(
      start: column((inEnd) => !inEnd),
      end: column((inEnd) => inEnd),
    );
    return LayoutBuilder(
      builder: (_, constraints) {
        final inColumns = SliverCardColumns.fitsTwo(constraints.maxWidth);
        if (_inColumns case final before? when before != inColumns) {
          _holdAcrossColumns();
        }
        _inColumns = inColumns;
        _refolding = false;
        return scrollView(inColumns ? two : one);
      },
    );
  }

  /// [slivers] as one card of the Mac's body under the key of [id], none for
  /// a card with nothing to show; [onActed] hears what is done in it.
  List<Widget> _kept(
    Object id,
    List<Widget> slivers, {
    required VoidCallback onActed,
  }) => [
    if (slivers.isNotEmpty)
      _ActedCard(
        key: _cardKeys.putIfAbsent(id, GlobalKey.new),
        onActed: onActed,
        slivers: slivers,
      ),
  ];

  /// [child], a section label's sliver, as a refold anchor candidate under
  /// [id] — the one the last refold holds when [id] is [_LabelAnchors.held]
  /// (R, S6 H).
  Widget _anchored(Object id, Widget child) => _AnchoredLabel(
    id: id,
    anchors: _anchors,
    refolds: _refolds,
    child: child,
  );

  /// The section label [text] as a refold anchor candidate under [id].
  Widget _sectionLabel(Object id, String text) =>
      _anchored(id, FormSectionLabel(text: text));

  /// The Totals card under its label, then the caption. Beside a saved
  /// view (S5 §2.5) the view's card joins it under the view's name —
  /// stacked on a phone, side by side from [_compareSideBySideWidth] — with
  /// no deltas on either and the one caption under both. Both labels are
  /// anchor candidates (R); side by side, their row is one.
  List<Widget> _totalsCards(
    AppLocalizations l10n,
    ReportLabels labels,
    CalendarReport? report, {
    required CalendarReport? compared,
    required String viewName,
    required String? against,
    required String? caption,
    required bool sideBySide,
  }) {
    final totalsLabel = FormSectionLabel(text: l10n.reportSectionTotals);
    final bare = report == null || compared == null
        ? null
        : _bareTiles(report, compared);
    final onDetail = widget.onDetail;
    final card = ReportTotalsCard(
      tiles: bare?.shown ?? report?.tiles ?? _placeholderTiles,
      labels: labels,
      layout: widget.layout,
      against: against,
      muted: report?.isEmpty ?? false,
      nominalMinutes: report?.nominalMinutes ?? 0,
      // The dashes and an empty period have no numbers behind them (D14).
      onTileTap: onDetail == null || report == null || report.isEmpty
          ? null
          : (tile) => onDetail(
              ReportTimeDetail(
                const ReportScopeAll(),
                measure: ReportTimeDetail.measureOfTile(tile),
              ),
            ),
      // A tile opens only where its page's measure has something to show.
      opensTile: switch (report?.totals) {
        final totals? => (tile) => ReportBreakdownCell(
          totals: totals,
          ahead: report!.aheadCount,
        ).hasData(ReportTimeDetail.measureOfTile(tile)),
        null => null,
      },
    );
    final captionSliver = caption == null
        ? null
        : SliverToBoxAdapter(
            child: FormCaption(
              text: caption,
              padding: FormMetrics.groupCaptionPadding,
            ),
          );
    if (compared == null) {
      return [
        _anchored(#totals, totalsLabel),
        SliverToBoxAdapter(child: RepaintBoundary(child: card)),
        ?captionSliver,
      ];
    }
    // A compared fold has no categories, so it always reads as empty: the
    // view's card is never muted. Its tiles never open (D14): the detail
    // pages count the page's report, not the view beside it.
    final viewCard = ReportTotalsCard(
      tiles: bare!.compared,
      labels: labels,
      layout: widget.layout,
      nominalMinutes: compared.nominalMinutes,
      tileIdentifier: SemanticsIds.reportViewTile,
    );
    final viewLabel = FormSectionLabel(text: viewName);
    if (!sideBySide) {
      return [
        _anchored(#totals, totalsLabel),
        SliverToBoxAdapter(child: RepaintBoundary(child: card)),
        SliverToBoxAdapter(child: SizedBox(height: RowMetrics.groupGap)),
        _anchored(#view, viewLabel),
        SliverToBoxAdapter(child: RepaintBoundary(child: viewCard)),
        ?captionSliver,
      ];
    }
    // The labels share one row, so a name that wraps lowers both cards
    // alike and their tile rows stay level (J).
    return [
      _anchored(
        #totals,
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: totalsLabel),
            SizedBox(width: RowMetrics.groupGap),
            Expanded(child: viewLabel),
          ],
        ),
      ),
      SliverToBoxAdapter(
        child: RepaintBoundary(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: card),
              SizedBox(width: RowMetrics.groupGap),
              Expanded(child: viewCard),
            ],
          ),
        ),
      ),
      ?captionSliver,
    ];
  }

  /// The gap between two cards, and between the last card and the footer.
  static Widget get _gap =>
      SliverToBoxAdapter(child: SizedBox(height: RowMetrics.groupGap));

  /// [blocks] with the gap before every one but the first drawn: an absent
  /// card, or the first one shown, carries none (W).
  static List<Widget> _spaced(Iterable<List<Widget>> blocks) => [
    for (final (index, block) in blocks.where((b) => b.isNotEmpty).indexed) ...[
      if (index > 0) _gap,
      ...block,
    ],
  ];

  /// [kind]'s slivers, its label first, with no gap; none when the card has
  /// nothing to show (H), so a label never stands over an empty card.
  List<Widget> _card(
    ReportCardKind kind,
    AppLocalizations l10n,
    ReportLabels labels,
    CalendarReport report, {
    required Widget totals,
  }) {
    return switch (kind) {
      ReportCardKind.goals => _goalsCard(l10n, labels, report),
      ReportCardKind.insights => _insightsCard(l10n, labels, report),
      ReportCardKind.dueSoon => _dueSoonCard(l10n, labels, report),
      ReportCardKind.totals => [totals],
      ReportCardKind.records => _recordsCard(l10n, labels, report),
      ReportCardKind.months => _monthsCard(l10n, labels, report),
      ReportCardKind.categories => _buildCard(
        ReportCard.categories,
        l10n.reportSectionCategories,
        report,
        labels,
      ),
      ReportCardKind.tags => _tagsCard(l10n, labels, report),
      // The builder already left the trend out below the threshold and for
      // a plan (Q, T).
      ReportCardKind.overTime => [
        if (report.trend case final trend?)
          ..._labelled(
            #overTime,
            l10n.reportSectionOverTime,
            ReportTrendChart(
              trend: trend,
              labels: labels,
              weekStart: widget.weekStart,
              span: report.span,
              onTap: switch (widget.onDetail) {
                final onDetail? => () => onDetail(
                  const ReportTimeDetail(ReportScopeAll()),
                ),
                null => null,
              },
            ),
          ),
      ],
      // Under the model's timed-day threshold, and in a plan, which keeps
      // no day, When has no busiest day (S5 §2.1).
      ReportCardKind.when => [
        if (report.when case final hours? when hours.busiestWeekday != null)
          ..._labelled(
            #when,
            l10n.reportSectionWhen,
            ReportWhenChart(
              when: hours,
              labels: labels,
              weekStart: widget.weekStart,
              onTap: switch (widget.onDetail) {
                final onDetail? => () => onDetail(const ReportWhenDetail()),
                null => null,
              },
            ),
          ),
      ],
      // An unprofiled calendar counts no area's hours, so it inserts no
      // Balance.
      ReportCardKind.balance => [
        if (report.balance.length >= AnalyticsMetrics.balanceMinAreas)
          ..._labelled(
            #balance,
            l10n.reportSectionBalance,
            ReportBalanceCard(
              report: report,
              labels: labels,
              onAreaTap: switch (widget.onDetail) {
                final onDetail? => (area) => onDetail(
                  ReportTimeDetail(
                    ReportScopeArea(area),
                    measure: ReportBreakdownMeasure.hours,
                  ),
                ),
                null => null,
              },
            ),
          ),
      ],
      // A plan has no Missed and no Ahead (T): the builder leaves both
      // empty, and an empty card is not drawn (H).
      ReportCardKind.missed => _buildCard(
        ReportCard.missed,
        l10n.reportSectionMissed,
        report,
        labels,
      ),
      ReportCardKind.ahead => _buildCard(
        ReportCard.ahead,
        l10n.reportSectionAhead,
        report,
        labels,
      ),
    };
  }

  /// [card] under the section [label], an anchor candidate under [id].
  List<Widget> _labelled(
    Object id,
    String label,
    Widget card, {
    Key? labelKey,
  }) => [
    _anchored(id, FormSectionLabel(key: labelKey, text: label)),
    SliverToBoxAdapter(child: RepaintBoundary(child: card)),
  ];

  /// The year in review's Records (S6 §2.1), absent when it would draw
  /// nothing. The model folds no year for a month, a week or a plan (A):
  /// they insert nothing. A record's tap lists its days (D14) — over its
  /// category, else the page's allowlist — through [ReportBody.onShowAsList];
  /// with none wired, as on the guide's stage, the rows are read rows.
  List<Widget> _recordsCard(
    AppLocalizations l10n,
    ReportLabels labels,
    CalendarReport report,
  ) {
    if (!(report.year?.records.isNotEmpty ?? false)) return const [];
    final onShowAsList = widget.onShowAsList;
    return _labelled(
      #records,
      l10n.reportSectionRecords,
      ReportRecordsCard(
        report: report,
        labels: labels,
        folds: widget.folds,
        onShrink: widget.onShrink,
        scroll: _scroll,
        onRecordTap: onShowAsList == null
            ? null
            : (record) => onShowAsList(
                start: record.start,
                end: record.end ?? record.start,
                categoryIds: switch (record) {
                  ReportRecord(:final categoryId?) => {categoryId},
                  ReportRecord(kind: ReportRecordKind.socialMonth) =>
                    _socialCategoryIds(report) ?? widget.categoryIds,
                  _ => widget.categoryIds,
                },
              ),
      ),
    );
  }

  /// The report's categories the builder counts as Social for the most
  /// social month — its year tally's test, the category's effective kind —
  /// so that record's list holds the meetings it counted; null when none
  /// is, and the list falls back to the page's allowlist.
  static Set<String>? _socialCategoryIds(CalendarReport report) {
    final ids = {
      for (final id in report.measures.keys)
        if (CategoryProfiles.effectiveFor(id).kind == CategoryKind.social) id,
    };
    return ids.isEmpty ? null : ids;
  }

  /// The year in review's Months (S6 §2.1), absent with no strip — the
  /// card's own rule. A strip's tap opens its category's Over time page by
  /// month, on the category's primary (D14); with no [ReportBody.onDetail],
  /// as on the guide's stage, the strips are read rows.
  List<Widget> _monthsCard(
    AppLocalizations l10n,
    ReportLabels labels,
    CalendarReport report,
  ) {
    if (ReportBody.stripIds(report).isEmpty) return const [];
    return _labelled(
      #months,
      l10n.reportSectionMonths,
      ReportMonthsCard(
        report: report,
        labels: labels,
        folds: widget.folds,
        onShrink: widget.onShrink,
        scroll: _scroll,
        onCategoryTap: switch (widget.onDetail) {
          final onDetail? => (categoryId) => onDetail(
            ReportTimeDetail.ofCategory(
              categoryId,
              report.measures,
              unit: ReportTrendUnit.month,
            ),
          ),
          null => null,
        },
      ),
    );
  }

  /// The By tag card under its label (S5 §2.2): its tags are slivers of
  /// the page's one scroll, opened closed, with the card's own "n more";
  /// nothing when no event carries a tag.
  List<Widget> _tagsCard(
    AppLocalizations l10n,
    ReportLabels labels,
    CalendarReport report,
  ) {
    if (report.tags.isEmpty) return const [];
    final tags = {for (final tag in report.tags) tag.key: tag};
    final span = report.span;
    final onShowAsList = widget.onShowAsList;
    return [
      _sectionLabel(#tags, l10n.reportSectionTags),
      ReportGroupStack(
        key: _tags,
        scroll: _scroll,
        folds: widget.folds,
        card: ReportCard.tags,
        groups: ReportGroupStack.tagGroups(report.tags),
        tags: tags,
        preview: ReportMetrics.groupPreviewRows,
        events: report.events,
        labels: labels,
        onDatedTap: widget.onDatedTap,
        // A tag's group stands under its key, always one of [tags]: the
        // list is over the tag's categories.
        onShowAsList: onShowAsList == null
            ? null
            : (group) => onShowAsList(
                start: span.start,
                end: span.end,
                categoryIds: tags[group.categoryId]!.categoryIds.toSet(),
              ),
        // A tag's page counts its events (the details record §5.1).
        onDetail: switch (widget.onDetail) {
          final onDetail? => (group) => onDetail(
            ReportTimeDetail(ReportScopeTag(group.categoryId)),
          ),
          null => null,
        },
        today: widget.today,
        spansMonths: _spansMonths(report),
        use24Hour: widget.use24Hour,
        onShrink: widget.onShrink,
      ),
    ];
  }

  /// Goals (S4 §2.1), absent with nothing to show (H), so an unprofiled
  /// report inserts no sliver and opens on Totals as it always has. A
  /// goal's tap opens its Goal page (D14); with no [ReportBody.onDetail],
  /// as on the guide's stage, the rows are read rows.
  List<Widget> _goalsCard(
    AppLocalizations l10n,
    ReportLabels labels,
    CalendarReport report,
  ) {
    if (report.goals.isEmpty) return const [];
    return _labelled(
      #goals,
      l10n.reportSectionGoals,
      ReportGoalsCard(
        report: report,
        labels: labels,
        onGoalTap: switch (widget.onDetail) {
          final onDetail? => (goal) => onDetail(
            ReportGoalDetail(goal.categoryId),
          ),
          null => null,
        },
      ),
    );
  }

  /// Insights (S4 §2.1): [ReportBody.pageInsights], absent when the filter
  /// leaves none.
  List<Widget> _insightsCard(
    AppLocalizations l10n,
    ReportLabels labels,
    CalendarReport report,
  ) {
    final insights = ReportBody.pageInsights(report, widget.cards);
    if (insights.isEmpty) return const [];
    return _labelled(
      #insights,
      l10n.reportSectionInsights,
      ReportInsightsCard(
        insights: insights,
        report: report,
        labels: labels,
        weekStart: widget.weekStart,
        canTap: (insight) => _toInsight(report, insight) != null,
        onInsightTap: (insight) => _toInsight(report, insight)?.call(),
      ),
    );
  }

  /// Due soon (S4 §2.1), its label keyed for an insight's scroll to it.
  List<Widget> _dueSoonCard(
    AppLocalizations l10n,
    ReportLabels labels,
    CalendarReport report,
  ) {
    if (report.dueSoon.isEmpty) return const [];
    return _labelled(
      #dueSoon,
      l10n.reportSectionDueSoon,
      labelKey: _dueSoonLabel,
      ReportDueSoonCard(
        report: report,
        labels: labels,
        folds: widget.folds,
        onDueTap: widget.onDueTap,
        onShrink: widget.onShrink,
        scroll: _scroll,
      ),
    );
  }

  /// Where a tap about [categoryId]'s group lands (G): a group the card
  /// shows opens and scrolls to the top; one past the cap opens the "n more
  /// categories" sheet, as the cap row does. Null — a row with no tap —
  /// when the category has no group, when the owner turned Categories off,
  /// or when the surface wired no way there.
  VoidCallback? _toGroup(CalendarReport report, String? categoryId) {
    if (categoryId == null || !_shows(ReportCardKind.categories)) return null;
    final groups = report.categories;
    final index = groups.indexWhere((group) => group.categoryId == categoryId);
    if (index < 0) return null;
    if (index < ReportMetrics.maxCategoryRows) {
      final onReveal = widget.onReveal;
      if (onReveal == null) return null;
      return () {
        onReveal();
        _categories.currentState?.reveal(categoryId);
      };
    }
    final onMoreCategories = widget.onMoreCategories;
    if (onMoreCategories == null) return null;
    return () => onMoreCategories(
      report,
      largest: groups.first.count,
      spansMonths: _spansMonths(report),
    );
  }

  /// Where [insight]'s tap lands, by its target (§2.3): its category's
  /// group, the Due soon card's label at the top, or the overview's list on
  /// its days — over its category, else the page's allowlist. A tag's rows
  /// are its header in the By tag card, opened and scrolled to; a tag past
  /// the card's [AnalyticsMetrics.tagRows] has none there, and neither has
  /// any tag with By tag turned off, so it reads its first category's
  /// group. Null when the target cannot be reached, a card turned off
  /// included.
  VoidCallback? _toInsight(CalendarReport report, ReportInsight insight) {
    switch (insight.target) {
      case InsightTarget.categoryGroup:
        return _toGroup(report, insight.categoryId);
      case InsightTarget.tagRows:
        final index = report.tags.indexWhere(
          (tag) => tag.key == insight.tagKey,
        );
        if (index < 0) return null;
        final tag = report.tags[index];
        if (index >= AnalyticsMetrics.tagRows || !_shows(ReportCardKind.tags)) {
          return _toGroup(report, tag.categoryIds.firstOrNull);
        }
        final onReveal = widget.onReveal;
        if (onReveal == null) return null;
        return () {
          onReveal();
          _tags.currentState?.reveal(tag.key);
        };
      case InsightTarget.dueSoon:
        final onReveal = widget.onReveal;
        if (onReveal == null ||
            report.dueSoon.isEmpty ||
            !_shows(ReportCardKind.dueSoon)) {
          return null;
        }
        return () {
          onReveal();
          revealAtTop(
            _scroll,
            () => _dueSoonLabel.currentContext?.findRenderObject(),
          );
        };
      case InsightTarget.overviewDays:
        final day = insight.day;
        final onShowAsList = widget.onShowAsList;
        if (day == null || onShowAsList == null) return null;
        final categoryId = insight.categoryId;
        return () => onShowAsList(
          start: day,
          end: insight.dayEnd ?? day,
          categoryIds: categoryId == null ? widget.categoryIds : {categoryId},
        );
    }
  }

  /// Whether [report]'s span crosses a month: a row's day names it (U).
  static bool _spansMonths(CalendarReport report) {
    final span = report.span;
    return span.start.year != span.end.year ||
        span.start.month != span.end.month;
  }

  /// [card]'s groups under their [label]; nothing when the card has no
  /// group (H). Categories shows its first
  /// [ReportMetrics.maxCategoryRows] groups and a row for the rest (V). The
  /// groups are a [ReportGroupStack], keyed by card so a card leaving never
  /// hands its fold machinery to the next one.
  List<Widget> _buildCard(
    ReportCard card,
    String label,
    CalendarReport report,
    ReportLabels labels,
  ) {
    final all = switch (card) {
      ReportCard.categories => report.categories,
      ReportCard.missed => report.missed,
      ReportCard.ahead => report.ahead,
      ReportCard.tags => throw StateError('the tags card is _tagsCard\'s'),
    };
    if (all.isEmpty) return const [];
    final capped =
        card == ReportCard.categories &&
        all.length > ReportMetrics.maxCategoryRows;
    final groups = capped ? all.sublist(0, ReportMetrics.maxCategoryRows) : all;
    final span = report.span;
    final spansMonths = _spansMonths(report);
    // Ahead's rows are the days after the counted end, so its list starts
    // there; Categories and Missed list the folded span.
    final counted = report.countedTo;
    final listStart = card == ReportCard.ahead
        ? DateTime.utc(counted.year, counted.month, counted.day + 1)
        : span.start;
    final onShowAsList = widget.onShowAsList;
    return [
      _sectionLabel(card, label),
      ReportGroupStack(
        // Still one key per card: Categories' is the one a goal reaches.
        key: card == ReportCard.categories ? _categories : ValueKey(card),
        scroll: _scroll,
        folds: widget.folds,
        card: card,
        groups: groups,
        events: report.events,
        labels: labels,
        measures: report.measures,
        onDatedTap: widget.onDatedTap,
        onRoutineTap: widget.onRoutineTap,
        onPresence: card == ReportCard.missed ? _onPresence : null,
        onShowAsList: onShowAsList == null
            ? null
            : (group) => onShowAsList(
                start: listStart,
                end: span.end,
                categoryIds: {group.categoryId},
              ),
        // Categories alone: a Missed or Ahead group's category opens from
        // its Categories group.
        onDetail: switch (widget.onDetail) {
          final onDetail? when card == ReportCard.categories =>
            (group) => onDetail(
              ReportTimeDetail.ofCategory(group.categoryId, report.measures),
            ),
          _ => null,
        },
        today: widget.today,
        spansMonths: spansMonths,
        use24Hour: widget.use24Hour,
        // The page's gap follows the card; the cap's row is a card of its
        // own and keeps the air above it.
        trailingGap: capped,
        onShrink: widget.onShrink,
      ),
      if (capped)
        SliverToBoxAdapter(
          child: _moreCategories(
            labels,
            report,
            groups: groups,
            spansMonths: spansMonths,
          ),
        ),
    ];
  }

  /// [ReportBody.onPresence], on the Mac remembering its card: a mark is an
  /// act in it whatever pressed the button, and has a report to come.
  void Function(ReportDatedRow row, bool missed)? get _onPresence {
    final onPresence = widget.onPresence;
    if (onPresence == null || widget.layout == ReportLayout.phone) {
      return onPresence;
    }
    return (row, missed) {
      _acted = ReportCard.missed;
      _marksDue++;
      onPresence(row, missed);
    };
  }

  /// "n more categories ›" under the Categories card's last group (V): the
  /// rest of [report]'s categories, past the [groups] the card shows.
  Widget _moreCategories(
    ReportLabels labels,
    CalendarReport report, {
    required List<ReportCategoryGroup> groups,
    required bool spansMonths,
  }) {
    final onMoreCategories = widget.onMoreCategories;
    return FormRowShell(
      first: true,
      last: true,
      trailingGap: false,
      child: FormActionRow.disclosure(
        glyph: Icons.chevron_right_rounded,
        label: labels.l10n.reportMoreCategories(
          report.categories.length - groups.length,
        ),
        identifier: SemanticsIds.reportCategoriesMore,
        onTap: onMoreCategories == null
            ? null
            : () => onMoreCategories(
                report,
                largest: groups.first.count,
                spansMonths: spansMonths,
              ),
      ),
    );
  }

  /// The footer of [report], folded over [period] and [categoryIds]:
  /// Compare with first where the surface offers it; Show as list hands the
  /// overview the span the service folded — clamped past 366 days (D33) —
  /// not the period's own; Share writes the report shown, with [against] or
  /// [beside] as the caption names it.
  Widget _buildFooter(
    AppLocalizations l10n,
    ReportLabels labels,
    CalendarReport report, {
    required OverviewPeriod period,
    required Set<String> categoryIds,
    required String? against,
    required String? beside,
  }) {
    final onShowAsList = widget.onShowAsList;
    final onShare = widget.onShare;
    final onSend = widget.onSend;
    final onCompare = widget.onCompare;
    return FormRowGroup(
      trailingGap: false,
      children: [
        if (onCompare != null) _compareRow(l10n, labels, report, onCompare),
        FormActionRow(
          glyph: Icons.view_list_rounded,
          label: l10n.reportShowAsList,
          identifier: SemanticsIds.reportShowList,
          onTap: onShowAsList == null
              ? null
              : () => onShowAsList(
                  start: report.span.start,
                  end: report.span.end,
                  categoryIds: categoryIds,
                ),
        ),
        // An empty period has nothing to share: disabled at 38 %, never
        // hidden.
        FormActionRow(
          glyph: Icons.share_rounded,
          label: l10n.reportShare,
          identifier: SemanticsIds.reportShare,
          onTap: report.isEmpty || onShare == null
              ? null
              : () => onShare(
                  report,
                  periodName: labels.periodName(period),
                  against: against,
                  beside: beside,
                ),
        ),
        // At the digest cap there is nothing to send to: disabled, as the
        // hub hides its Add row there, rather than a sheet that refuses.
        FormActionRow(
          glyph: Icons.notifications_rounded,
          label: period is OverviewWeekPeriod
              ? l10n.reportSendWeekly
              : l10n.reportSendMonthly,
          identifier: SemanticsIds.reportSend,
          onTap:
              onSend == null ||
                  EventDigests.all.length >= kDigestHorizon.maxDigests
              ? null
              : () => onSend(period, categoryIds),
        ),
      ],
    );
  }

  /// "Compare with … ›", the footer's first row (S5 A): the previous
  /// period, the same period last year — disabled where the calendar's
  /// first year does not reach back — and every saved view by name, picked
  /// in one tap (G); with no saved view one disabled item says so, never
  /// hidden. Its value is the choice asked for, not the one folded.
  Widget _compareRow(
    AppLocalizations l10n,
    ReportLabels labels,
    CalendarReport report,
    void Function(ReportCompare compare, OverviewView? view) onCompare,
  ) {
    final compare = widget.compare;
    final views = widget.views;
    return FormMenuRow<_CompareChoice>(
      glyph: Icons.compare_arrows_rounded,
      label: l10n.reportCompareWith,
      value: labels.compareName(compare, viewName: widget.compareView?.name),
      selected: (
        compare: compare,
        viewId: compare == ReportCompare.view ? widget.compareView?.id : null,
      ),
      items: [
        FormMenuItem(
          value: (compare: ReportCompare.previous, viewId: null),
          label: l10n.reportComparePrevious,
          icon: Icons.history_rounded,
          identifier: SemanticsIds.reportComparePrevious,
        ),
        FormMenuItem(
          value: (compare: ReportCompare.lastYear, viewId: null),
          label: l10n.reportCompareLastYear,
          icon: Icons.event_repeat_rounded,
          identifier: SemanticsIds.reportCompareLastYear,
          enabled: report.span.start.year - 1 >= widget.years.first,
        ),
        if (views.isEmpty)
          FormMenuItem(
            value: (compare: ReportCompare.view, viewId: null),
            label: l10n.reportCompareNoViews,
            icon: Icons.bookmark_border_rounded,
            identifier: SemanticsIds.reportCompareNone,
            enabled: false,
          )
        else
          for (final view in views)
            FormMenuItem(
              value: (compare: ReportCompare.view, viewId: view.id),
              label: view.name,
              icon: Icons.bookmark_border_rounded,
              identifier: SemanticsIds.reportCompareView(view.id),
            ),
      ],
      onSelected: (choice) => onCompare(
        choice.compare,
        views.where((view) => view.id == choice.viewId).firstOrNull,
      ),
      menuWidth: FormMetrics.menuWidth,
      identifier: SemanticsIds.reportCompare,
    );
  }
}

/// A Compare with menu item: the mode, and the saved view's id under
/// [ReportCompare.view]. A record, so the menu's selection compares by
/// value.
typedef _CompareChoice = ({ReportCompare compare, String? viewId});

/// The section labels laid out, by id: a refold holds the one nearest above
/// the viewport's top (R, S6 H), read from their last layout before the
/// frame that lays the new report out.
class _LabelAnchors {
  final Map<Object, _RenderAnchoredLabel> _labels = {};

  /// The label the last refold holds, by its id; null holds none.
  Object? held;

  /// Has the label [id] laid out next where it stands on screen now, with the
  /// scroll at [pixels].
  void keepOnScreen(Object id, double pixels) {
    final label = _labels[id];
    final start = label?._preceding;
    if (label != null && start != null) label._keepAt(start - pixels);
  }

  /// The label a refold to a report drawing the labels [among] holds, by
  /// their starts at the last layout: the one nearest at or above [top],
  /// the viewport's scroll offset — at the top counts, a label a reveal
  /// left there is where the reader reads; null when [top] lies above every
  /// label, as at offset 0. When that label's card leaves with the new
  /// report, the first label of [among] after it, where the reading goes
  /// on, so nothing below the leaving card moves; with none after it, the
  /// nearest of [among] above it.
  ///
  /// [acted], the label of the card last acted in, is held in place of the
  /// nearest wherever it stands, and hands over the same way while its own
  /// column keeps a label.
  ///
  /// [endColumn] are the labels of the second of two columns, empty in one:
  /// what follows a leaving card is read down its own column, and across to
  /// the other only where its own keeps no label.
  Object? heldFor(
    double top, {
    required Set<Object> among,
    Set<Object> endColumn = const {},
    Object? acted,
  }) {
    final starts = [
      for (final MapEntry(key: id, value: label) in _labels.entries)
        if (label._preceding case final start?) (id: id, start: start),
    ]..sort((a, b) => a.start.compareTo(b.start));
    // The label at [at], or the nearest that stays in place of it: down one
    // column and then up it.
    Object? holding(int at, {required bool across}) {
      final leaving = starts[at].id;
      if (among.contains(leaving)) return leaving;
      final inEnd = endColumn.contains(leaving);
      return [...starts.skip(at + 1), ...starts.take(at).toList().reversed]
          .where((label) => among.contains(label.id))
          .where((label) => (endColumn.contains(label.id) != inEnd) == across)
          .firstOrNull
          ?.id;
    }

    final actedAt = starts.indexWhere((label) => label.id == acted);
    if (actedAt >= 0) {
      if (holding(actedAt, across: false) case final held?) return held;
    }
    final at = starts.lastIndexWhere(
      (label) => label.start <= top + precisionErrorTolerance,
    );
    if (at < 0) return null;
    return holding(at, across: false) ?? holding(at, across: true);
  }
}

/// A section label's sliver, a candidate for the page's anchor on a refold
/// (R, §2.6, S6 H): the cards above the reader's place change height with
/// the report — Insights, Due soon, a saved view's Totals card, the year's
/// Records and Months, a group — and everything under the finger would move
/// by that change. Still a [SliverToBoxAdapter], so the body's slivers read
/// as they always have.
/// Keyed by [id], so a refold that changes the count of slivers above it
/// keeps its last layout to compare against.
class _AnchoredLabel extends SliverToBoxAdapter {
  _AnchoredLabel({
    required this.id,
    required this.anchors,
    required this.refolds,
    required Widget super.child,
  }) : super(key: ValueKey((#anchor, id)));

  /// The label's section, which [anchors] knows it by.
  final Object id;

  final _LabelAnchors anchors;

  /// How many reports have replaced the one drawn; a count that moved arms
  /// the next layout.
  final int refolds;

  @override
  _RenderAnchoredLabel createRenderObject(BuildContext context) =>
      _RenderAnchoredLabel(id: id, anchors: anchors, refolds: refolds);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderAnchoredLabel renderObject,
  ) {
    renderObject.refolds = refolds;
  }
}

/// Armed by a new report, the anchor's next layout compares its preceding
/// extent — everything above it — with the last one laid, and corrects the
/// scroll offset by the difference inside that layout, so the new report's
/// first frame already holds the label, and all below it, where it was:
/// never a post-frame jump, never a frame drawn off the finger. With no
/// label at or above the top there is no anchor, so at offset 0 the page
/// still opens on the first card. Only a new report arms it: "Show less" on
/// the Due soon card carries its own compensation.
///
/// A body that goes from one column to two, or back, tells the label it reads
/// by where on screen to come to stand instead ([_LabelAnchors.keepOnScreen]).
class _RenderAnchoredLabel extends RenderSliverToBoxAdapter {
  _RenderAnchoredLabel({
    required Object id,
    required _LabelAnchors anchors,
    required int refolds,
  }) : _id = id,
       _anchors = anchors,
       _refolds = refolds;

  final Object _id;
  final _LabelAnchors _anchors;
  int _refolds;
  bool _armed = false;

  /// How far under the viewport's top the next layout has to leave the label;
  /// null leaves it where it comes to stand.
  double? _keptAt;

  /// The extent above the label at the last layout — its start in the
  /// scroll; null before the first.
  double? _preceding;

  set refolds(int value) {
    if (value == _refolds) return;
    _refolds = value;
    _armed = true;
    markNeedsLayout();
  }

  void _keepAt(double top) {
    _keptAt = top;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _anchors._labels[_id] = this;
  }

  @override
  void detach() {
    if (identical(_anchors._labels[_id], this)) _anchors._labels.remove(_id);
    super.detach();
  }

  @override
  void performLayout() {
    final preceding = constraints.precedingScrollExtent;
    final old = _preceding;
    final armed = _armed;
    _armed = false;
    if (_keptAt case final top?) {
      if (RenderAbstractViewport.maybeOf(this)
          case final RenderViewportBase viewport) {
        final correction =
            math.max(0.0, preceding - top) - viewport.offset.pixels;
        if (correction.abs() > precisionErrorTolerance) {
          // Kept until a layout agrees: the cards moved far, and the lists
          // above only estimate their rows until the offset is past them.
          geometry = SliverGeometry(scrollOffsetCorrection: correction);
          return;
        }
      }
      _keptAt = null;
    } else if (armed &&
        _anchors.held == _id &&
        old != null &&
        preceding != old) {
      // Never past the scroll's start: a label held below the top, after a
      // card that left, would otherwise pull the offset under 0 and spring.
      final viewport = RenderAbstractViewport.maybeOf(this);
      final correction = viewport is RenderViewportBase
          ? math.max(preceding - old, -viewport.offset.pixels)
          : preceding - old;
      if (correction != 0) {
        // The viewport lays every sliver out again at the corrected offset.
        geometry = SliverGeometry(scrollOffsetCorrection: correction);
        return;
      }
    }
    super.performLayout();
    _preceding = preceding;
  }
}

/// One card of the Mac's body, or its last group, which tells [onActed] of a
/// click in it and of a key that presses what has the focus in it: what the
/// body holds in place on the next report.
class _ActedCard extends StatelessWidget {
  const _ActedCard({
    required GlobalKey super.key,
    required this.onActed,
    required this.slivers,
  });

  final VoidCallback onActed;
  final List<Widget> slivers;

  /// The keys the app's shortcuts press a control with.
  static final Set<LogicalKeyboardKey> _pressing = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.space,
  };

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    // A box of semantics could not stand around slivers.
    includeSemantics: false,
    onKeyEvent: (_, event) {
      if (event is KeyDownEvent && _pressing.contains(event.logicalKey)) {
        onActed();
      }
      return KeyEventResult.ignored;
    },
    child: _ClickedSlivers(onClick: onActed, slivers: slivers),
  );
}

/// A group of slivers that hears a pointer go down on any of them: there is no
/// `Listener` for a sliver.
class _ClickedSlivers extends SliverMainAxisGroup {
  const _ClickedSlivers({required this.onClick, required super.slivers});

  final VoidCallback onClick;

  @override
  RenderSliverMainAxisGroup createRenderObject(BuildContext context) =>
      _RenderClickedSlivers(onClick);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderClickedSlivers renderObject,
  ) => renderObject.onClick = onClick;
}

class _RenderClickedSlivers extends RenderSliverMainAxisGroup {
  _RenderClickedSlivers(this.onClick);

  VoidCallback onClick;

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (event is PointerDownEvent) onClick();
  }
}
