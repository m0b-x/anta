import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/report_metrics.dart';
import 'package:anta/core/mac_layout.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/category_profile.dart';
import 'package:anta/models/overview_period.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/report_cards.dart';
import 'package:anta/models/report_detail.dart';
import 'package:anta/services/calendar_report_service.dart';
import 'package:anta/utils/calendar_report_builder.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/report_body.dart';
import 'package:anta/widgets/report_group_stack.dart';

/// A report on 2026 as read on 30 October of that year, with something in
/// every card, for a suite that draws the Report or measures it: every date in
/// it is fixed, and it shows the same on any day.
///
/// The categories are the built-in ones, which [publishReportCategories]
/// publishes first.
abstract final class ReportFixture {
  static final DateTime today = DateTime.utc(2026, 10, 30);
  static const OverviewPeriod period = OverviewYearPeriod(2026);
  static const ({int first, int last}) years = (first: 2020, last: 2026);

  /// The category of [_daily], whose group is the longest.
  static String get dailyCategory => CalendarCategories.builtInSeeds.first.id;

  /// A daily routine nobody marks from the fixture's own marks: assumed
  /// absent, so the year so far has Missed rows and the rest of it Ahead ones.
  static final CalendarEvent _daily = CalendarEvent(
    id: 'e-daily',
    title: 'Stretch',
    categoryId: dailyCategory,
    startDate: DateTime.utc(2025, 1, 1),
    rule: const DailyRecurrence(),
    time: const EventTime(startMinute: 7 * 60, durationMinutes: 30),
    tracksPresence: true,
    assumeAbsent: true,
  );

  /// Forty visits in the routine's category: its group has an "n more" well
  /// over a screen long.
  static final List<CalendarEvent> _visits = [
    for (var i = 0; i < 40; i++)
      CalendarEvent(
        id: 'e-visit-$i',
        title: 'Visit ${i + 1}',
        categoryId: dailyCategory,
        startDate: DateTime.utc(2026, 1, 5 + 7 * i),
        time: const EventTime(startMinute: 18 * 60, durationMinutes: 60),
      ),
  ];

  /// One event in every category, so Categories is past its cap.
  static final List<CalendarEvent> _ones = [
    for (final (index, seed) in CalendarCategories.builtInSeeds.indexed)
      CalendarEvent(
        id: 'e-$index',
        title: 'Event ${index + 1}',
        categoryId: seed.id,
        startDate: DateTime.utc(2026, 3, 1 + index),
      ),
  ];

  /// An insight about [categoryId], which takes one row of its card.
  static ReportInsight insight(String categoryId) => ReportInsight(
    rule: InsightRule.t1,
    severity: 1,
    categoryId: categoryId,
    target: InsightTarget.categoryGroup,
    n1: 8,
    n2: 5,
    ratio: 0.6,
  );

  static ReportTag _tag(String key) => ReportTag(
    key: key,
    label: key,
    events: 1,
    count: 2,
    minutes: 60,
    categoryIds: [dailyCategory],
    rows: [
      for (var day = 1; day <= 2; day++)
        ReportDatedRow(eventId: _daily.id, day: DateTime.utc(2026, 10, day)),
    ],
  );

  /// The report. The analytics are laid on by hand, each card's content a
  /// parameter a case can change or empty; the rest is folded. [besideView]
  /// reads it beside a saved view of the same numbers.
  static CalendarReport report({
    List<String> insights = const ['work'],
    bool goals = true,
    bool dueSoon = true,
    bool trend = true,
    bool when = true,
    Map<LifeArea, int> balance = const {
      LifeArea.health: 900,
      LifeArea.work: 2400,
      LifeArea.people: 300,
    },
    List<ReportCategoryGroup>? missed,
    List<ReportCategoryGroup>? ahead,
    List<String> tags = const ['ana', 'bob', 'evening', 'morning', 'trip'],
    bool besideView = false,
  }) {
    final folded = CalendarReportBuilder.fold(
      CalendarReportService.sampleInput(
        ReportRequest(
          span: period.resolve(today: today, yearBounds: years),
          previousSpan: const OverviewYearPeriod(
            2025,
          ).resolve(today: today, yearBounds: years),
          events: [..._ones, ..._visits, _daily],
          today: today,
          weekStart: CalendarWeekStart.monday,
        ),
      ),
    );
    return CalendarReport(
      span: folded.span,
      today: folded.today,
      tense: folded.tense,
      countedTo: folded.countedTo,
      previousSpan: folded.previousSpan,
      previousCounted: folded.previousCounted,
      events: folded.events,
      tiles: folded.tiles,
      skippedDays: folded.skippedDays,
      aheadCount: folded.aheadCount,
      categories: folded.categories,
      trend: trend ? folded.trend : null,
      missed: missed ?? folded.missed,
      ahead: ahead ?? folded.ahead,
      measures: folded.measures,
      goals: [
        if (goals)
          ReportGoal(
            categoryId: dailyCategory,
            measure: ReportMeasure.count,
            target: const ReportTarget(
              kind: TargetKind.atLeast,
              value: 5,
              period: TargetPeriod.week,
            ),
            periods: [
              ReportGoalPeriod(
                start: DateTime.utc(2026, 10, 26),
                end: DateTime.utc(2026, 11, 1),
                value: 2,
                expected: 4,
                state: GoalState.behind,
              ),
            ],
          ),
      ],
      insights: [for (final id in insights) insight(id)],
      dueSoon: [
        if (dueSoon)
          ReportDueRow(
            categoryId: dailyCategory,
            eventId: _daily.id,
            day: DateTime.utc(2026, 10, 29),
            kind: ReportDueKind.unmarked,
            state: ReportDueState.unmarked,
            days: 1,
          ),
      ],
      tags: [for (final key in tags) _tag(key)],
      compare: besideView ? ReportCompare.view : ReportCompare.previous,
      compared: besideView ? folded : null,
      when: when
          ? ReportWhen(
              cells: [
                for (var i = 0; i < ReportWhen.cellCount; i++)
                  switch (i % ReportWhen.hoursPerDay) {
                    7 => 30,
                    18 => 4 * (i ~/ ReportWhen.hoursPerDay),
                    _ => 0,
                  },
              ],
              timedDays: 60,
              busiestWeekday: 1,
              busiestHour: 7,
            )
          : null,
      balance: balance,
      year: ReportYear(
        records: [
          ReportRecord(
            kind: ReportRecordKind.busiestMonth,
            value: 31,
            start: DateTime.utc(2026, 3, 1),
            end: DateTime.utc(2026, 3, 31),
          ),
        ],
        months: {
          dailyCategory: const [31, 28, 31, 30, 31, 30, 31, 31, 30, 30, 0, 0],
        },
        spans: {
          dailyCategory: (
            first: DateTime.utc(2026, 1, 1),
            last: DateTime.utc(2026, 10, 30),
          ),
        },
      ),
    );
  }
}

/// Publishes the built-in categories under their English names; a suite
/// clears them again with `CalendarCategories.updateCache(const [])`.
void publishReportCategories() => CalendarCategories.updateCache([
  for (final (index, seed) in CalendarCategories.builtInSeeds.indexed)
    CalendarCategory(
      id: seed.id,
      name: seed.kind.name,
      colorValue: seed.colorValue,
      iconKey: seed.iconKey,
      sortOrder: index,
      isBuiltIn: true,
    ),
]);

/// The Report as its page draws it, over plain inputs: the period's band and
/// the body, every control of both live, with no bloc and no bar but the one
/// handed over.
class ReportScreen extends StatelessWidget {
  const ReportScreen({
    super.key,
    required this.report,
    required this.folds,
    this.cards = ReportCards.defaults,
    this.scroll,
    this.slack,
    this.onShrink,
    this.onCompare,
    this.bar,
    this.layout,
  });

  /// Null is the page before its first report.
  final CalendarReport? report;
  final ReportGroupFolds folds;
  final ReportCards cards;
  final ScrollController? scroll;
  final ValueNotifier<({int arms, int releases})>? slack;
  final VoidCallback? onShrink;
  final ValueChanged<ReportCompare>? onCompare;
  final PreferredSizeWidget? bar;

  /// Null is the page's own choice, by the app it runs in.
  final ReportLayout? layout;

  @override
  Widget build(BuildContext context) {
    final labels = ReportLabels(AppLocalizations.of(context)!);
    // The rows are told the clock and the charts ask for it: one answer.
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.pageGround,
        appBar: bar,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReportBand(
              period: ReportFixture.period,
              home: ReportFixture.period,
              report: report,
              today: ReportFixture.today,
              years: ReportFixture.years,
              labels: labels,
              onTitleTap: (_) {},
              onStep: (_) {},
              onHome: () {},
            ),
            Expanded(
              child: ReportBody(
                report: report,
                period: report == null ? null : ReportFixture.period,
                today: ReportFixture.today,
                years: ReportFixture.years,
                weekStart: CalendarWeekStart.monday,
                labels: labels,
                folds: folds,
                scroll: scroll,
                slack: slack,
                bottomClearance: 0,
                use24Hour: true,
                onDatedTap: (_) {},
                onRoutineTap: (_) {},
                onDueTap: (_) {},
                onReveal: () {},
                onPresence: (_, _) {},
                onShowAsList:
                    ({required start, required end, required categoryIds}) {},
                onMoreCategories:
                    (_, {required largest, required spansMonths}) {},
                onShare:
                    (
                      _, {
                      required periodName,
                      required against,
                      required beside,
                    }) {},
                onSend: (_, _) {},
                onShrink: onShrink,
                onCompare: (compare, _) => onCompare?.call(compare),
                onDetail: (ReportDetailSubject _) {},
                cards: cards,
                layout:
                    layout ??
                    (MacLayout.active ? ReportLayout.mac : ReportLayout.phone),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
