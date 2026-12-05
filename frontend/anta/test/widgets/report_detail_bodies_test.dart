import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:anta/bloc/calendar_report/calendar_report_state.dart';
import 'package:anta/bloc/calendar_report/report_detail_state.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/category_profile.dart';
import 'package:anta/models/date_range.dart';
import 'package:anta/models/report_breakdown.dart';
import 'package:anta/models/report_detail.dart';
import 'package:anta/utils/report_detail_labels.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/report_analytics_cards.dart';
import 'package:anta/widgets/report_detail_goal_body.dart';
import 'package:anta/widgets/report_detail_scroll.dart';
import 'package:anta/widgets/report_detail_time_body.dart';
import 'package:anta/widgets/report_detail_when_body.dart';
import 'package:anta/widgets/report_when_chart.dart';

import '../goldens/support/golden_fonts.dart';

/// The Goal and the When bodies of the Report detail page (the details
/// spec §7, §8) drawn alone over hand-built reports, with Roboto loaded so
/// the templates measure the real font: every goal kind and gap state, the
/// rows' words, glyphs, meters, taps and heights; the When tables' sums and
/// shares from either week start; German at 2.0 on a 360 × 780 phone.
/// 28 October 2026 is a Wednesday; its week runs Monday 26 to Sunday 1.
void main() {
  setUpAll(() async {
    await loadGoldenFonts();
    await initializeDateFormatting();
  });

  setUp(() {
    CalendarCategories.updateCache([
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
  });

  tearDown(() => CalendarCategories.updateCache(const []));

  // A figure is bound to its words by a no-break space (W).
  String plain(String text) => text.replaceAll(' ', ' ');

  final today = DateTime.utc(2026, 10, 28);
  final october = (
    start: DateTime.utc(2026, 10, 1),
    end: DateTime.utc(2026, 10, 31),
  );

  CalendarReport reportOf(
    DateRange span,
    List<ReportGoal> goals, {
    Map<String, ReportMeasures> measures = const {},
    ReportYear? year,
    List<CalendarEvent> events = const [],
  }) => CalendarReport(
    span: span,
    today: today,
    tense: CalendarReport.tenseOf(span: span, today: today),
    countedTo: CalendarReport.countedToOf(span: span, today: today),
    events: {for (final event in events) event.id: event},
    tiles: const [],
    skippedDays: 0,
    aheadCount: 0,
    categories: const [],
    missed: const [],
    ahead: const [],
    goals: goals,
    measures: measures,
    year: year,
  );

  ReportGoalPeriod week(int day, int value, GoalState state) {
    final start = DateTime.utc(2026, 9, 28 + day * 7);
    return ReportGoalPeriod(
      start: start,
      end: DateTime.utc(start.year, start.month, start.day + 6),
      value: value,
      expected: 0,
      state: state,
    );
  }

  /// Five weeks over October, the first starting in September.
  final weeks = [
    week(0, 3, GoalState.met),
    week(1, 2, GoalState.missed),
    week(2, 5, GoalState.met),
    week(3, 0, GoalState.missed),
    week(4, 1, GoalState.behind),
  ];
  final weekly = ReportGoal(
    categoryId: 'gym',
    measure: ReportMeasure.count,
    target: const ReportTarget(
      kind: TargetKind.atLeast,
      value: 3,
      period: TargetPeriod.week,
    ),
    periods: weeks,
  );

  ReportGoal maxGap(ReportGapState? gap) => ReportGoal(
    categoryId: 'gym',
    measure: ReportMeasure.lastSeen,
    target: const ReportTarget(kind: TargetKind.maxGap, value: 14),
    gap: gap,
  );

  final gapMeasures = {
    'gym': ReportMeasures(
      categoryId: 'gym',
      primary: ReportMeasure.lastSeen,
      lastSeenDay: DateTime.utc(2026, 10, 25),
      lastSeenDays: 3,
      longestGapDays: 9,
    ),
  };

  /// Ten hours on the first row at 18:00, five on the third at 07:00 and
  /// two minutes on the last at 23:00: 67 %, 33 % and under one.
  ReportWhen whenOf() {
    final cells = List.filled(ReportWhen.cellCount, 0);
    cells[0 * ReportWhen.hoursPerDay + 18] = 600;
    cells[2 * ReportWhen.hoursPerDay + 7] = 300;
    cells[6 * ReportWhen.hoursPerDay + 23] = 2;
    return ReportWhen(
      cells: cells,
      timedDays: 30,
      busiestWeekday: 0,
      busiestHour: 18,
    );
  }

  final opened = <ReportGoalPeriod>[];
  var overTime = 0;
  var showList = 0;

  Widget app(
    Widget Function(ReportDetailLabels labels) body, {
    Locale locale = const Locale('en'),
    double textScale = 1.0,
  }) => MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: locale,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Scaffold(
      body: Builder(
        builder: (context) => body(
          ReportDetailLabels(
            ReportLabels(
              AppLocalizations.of(context)!,
              currencySymbol: 'lei',
              currencySuffix: true,
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> pumpGoal(
    WidgetTester tester,
    CalendarReport report,
    ReportGoal goal, {
    Locale locale = const Locale('en'),
    double textScale = 1.0,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);
    opened.clear();
    overTime = 0;
    showList = 0;
    await tester.pumpWidget(
      app(
        (labels) => ReportDetailGoalBody(
          report: report,
          goal: goal,
          labels: labels,
          bottomClearance: 0,
          onPeriod: opened.add,
          onOverTime: () => overTime++,
          onShowList: () => showList++,
        ),
        locale: locale,
        textScale: textScale,
      ),
    );
    await tester.pumpAndSettle();
  }

  ReportBreakdownCell cellOf({
    int occurrences = 0,
    int missed = 0,
    int ahead = 0,
    int minutes = 0,
    bool tracked = false,
  }) => ReportBreakdownCell(
    totals: ReportTotals(
      occurrences: occurrences,
      kept: occurrences - missed,
      missed: missed,
      attended: tracked ? occurrences - missed : 0,
      tracked: tracked ? occurrences : 0,
      minutesKept: minutes,
      minutesAll: minutes,
      tasksTicked: 0,
      tasksTotal: 0,
    ),
    ahead: ahead,
  );

  /// October to December 2026 by month, a current span counted through
  /// October: October holds [october], November [november], December
  /// nothing.
  ReportBreakdown quarterOf({
    required ReportBreakdownCell october,
    required ReportBreakdownCell november,
    ReportBreakdownCell? total,
    ReportScope scope = const ReportScopeAll(),
    List<ReportBreakdownPart> parts = const [],
    Set<ReportTrendUnit> units = const {ReportTrendUnit.month},
  }) {
    ReportBreakdownBucket month(int m, ReportBreakdownCell cell, int counted) {
      final start = DateTime.utc(2026, m, 1);
      final end = DateTime.utc(2026, m + 1, 0);
      return ReportBreakdownBucket(
        start: start,
        end: end,
        countedDays: counted,
        unitDays: end.day,
        cell: cell,
      );
    }

    final buckets = [
      month(10, october, 31),
      month(11, november, 0),
      month(12, const ReportBreakdownCell(totals: ReportTotals.empty), 0),
    ];
    return ReportBreakdown(
      scope: scope,
      unit: ReportTrendUnit.month,
      units: units,
      tense: ReportTense.current,
      buckets: buckets,
      total:
          total ??
          ReportBreakdownCell(
            totals: october.totals,
            ahead: october.ahead + november.ahead,
          ),
      parts: parts,
      categoryIds: const [],
    );
  }

  Future<void> pumpTime(
    WidgetTester tester,
    ReportBreakdown breakdown, {
    ReportBreakdownMeasure measure = ReportBreakdownMeasure.events,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    bool lists = true,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpWidget(
      app(
        (labels) => ReportDetailTimeBody(
          state: ReportDetailState(
            subject: ReportTimeDetail(breakdown.scope),
            report: const ReportLoading(),
            breakdown: breakdown,
            measure: measure,
            unit: null,
          ),
          labels: labels,
          bottomClearance: 0,
          onMeasure: (_) {},
          onUnit: (_) {},
          onPeriod: lists ? (_) {} : null,
          onPart: (_) {},
          onShowList: lists ? () {} : null,
        ),
        locale: locale,
        textScale: textScale,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpWhen(
    WidgetTester tester,
    ReportWhen when, {
    CalendarWeekStart weekStart = CalendarWeekStart.monday,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpWidget(
      app(
        (labels) => ReportDetailWhenBody(
          when: when,
          labels: labels,
          weekStart: weekStart,
          bottomClearance: 0,
        ),
        locale: locale,
        textScale: textScale,
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  FormMeterRow meter(WidgetTester tester, String id) =>
      tester.widget<FormMeterRow>(
        find.byWidgetPredicate((w) => w is FormMeterRow && w.identifier == id),
      );

  String periodId(ReportGoalPeriod period) =>
      SemanticsIds.reportDetailPeriod(period.start);

  /// Every built row's caption is laid out whole on the lines its row
  /// reserves (D22): none ran past them into the ellipsis.
  void expectNoCaptionCut(WidgetTester tester) {
    final rows = tester.widgetList<FormMeterRow>(
      find.byWidgetPredicate(
        (w) => w is FormMeterRow && w.captionLines != null,
      ),
    );
    expect(rows, isNotEmpty);
    for (final row in rows) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byWidget(row),
          matching: find.text(row.caption!),
        ),
      );
      expect(
        paragraph.didExceedMaxLines,
        isFalse,
        reason: '${row.identifier}: "${row.caption}" on ${row.captionLines}',
      );
    }
  }

  ReportBreakdownPart partOf(String categoryId, ReportBreakdownCell cell) =>
      ReportBreakdownPart(categoryId: categoryId, cell: cell);

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
  }

  group('the Over time body', () {
    final timed = cellOf(occurrences: 20, minutes: 600);
    final untimed = cellOf(occurrences: 20);
    final ahead = cellOf(ahead: 34);
    final novemberId = SemanticsIds.reportDetailPeriod(DateTime.utc(2026, 11));
    final octoberId = SemanticsIds.reportDetailPeriod(DateTime.utc(2026, 10));

    for (final measure in [
      ReportBreakdownMeasure.hours,
      ReportBreakdownMeasure.tasks,
    ]) {
      testWidgets('under ${measure.name} a future month and a month of '
          'untimed events read Nothing and are read rows', (tester) async {
        // A month of tasks or hours beside them keeps the measure offered.
        final withData = ReportBreakdownCell(
          totals: ReportTotals(
            occurrences: 20,
            kept: 20,
            missed: 0,
            attended: 0,
            tracked: 0,
            minutesKept: 600,
            minutesAll: 600,
            tasksTicked: 1,
            tasksTotal: 2,
          ),
        );
        await pumpTime(
          tester,
          quarterOf(october: untimed, november: ahead, total: withData),
          measure: measure,
        );
        for (final id in [octoberId, novemberId]) {
          final row = meter(tester, id);
          expect(row.caption, 'Nothing', reason: id);
          expect(row.onTap, isNull, reason: id);
          expect(row.labelTrailing, isNull, reason: id);
        }
        // Under Events the same rows hold figures and open.
        await pumpTime(
          tester,
          quarterOf(october: untimed, november: ahead, total: withData),
        );
        expect(meter(tester, octoberId).onTap, isNotNull);
        expect(plain(meter(tester, novemberId).caption!), '34 ahead');
        expect(meter(tester, novemberId).onTap, isNotNull);
      });
    }

    testWidgets('a button only where the caption holds a figure, in '
        'semantics too', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpTime(
        tester,
        quarterOf(october: timed, november: ahead),
        measure: ReportBreakdownMeasure.hours,
      );
      final october = tester.getSemantics(byId(octoberId)).getSemanticsData();
      final november = tester.getSemantics(byId(novemberId)).getSemanticsData();
      expect(october.flagsCollection.isButton, isTrue);
      expect(november.flagsCollection.isButton, isFalse);
      handle.dispose();
    });

    testWidgets('the empty page: the caption and the footer, no period rows', (
      tester,
    ) async {
      const nothing = ReportBreakdownCell(totals: ReportTotals.empty);
      await pumpTime(tester, quarterOf(october: nothing, november: nothing));
      expect(byId(SemanticsIds.reportDetailEmpty), findsOneWidget);
      expect(find.byType(FormMeterRow), findsNothing);
      expect(find.text('MONTHS'), findsNothing);
      expect(byId(SemanticsIds.reportDetailShowList), findsOneWidget);
    });

    testWidgets('a category that is gone: the nameless sentence', (
      tester,
    ) async {
      const nothing = ReportBreakdownCell(totals: ReportTotals.empty);
      await pumpTime(
        tester,
        quarterOf(
          october: nothing,
          november: nothing,
          scope: const ReportScopeCategory('c-deleted'),
        ),
      );
      expect(find.text('Nothing in this period.'), findsOneWidget);
      expect(find.textContaining('Other'), findsNothing);
    });

    for (final (locale, scale) in [
      (const Locale('en'), 1.0),
      (const Locale('en'), 1.3),
      (const Locale('de'), 2.0),
    ]) {
      testWidgets('Total and Average keep one height for a small and a large '
          'total, ${locale.languageCode} at $scale', (tester) async {
        Future<(double, double)> heights(int occurrences, int ahead) async {
          await pumpTime(
            tester,
            quarterOf(
              october: cellOf(
                occurrences: occurrences,
                missed: 1,
                tracked: true,
                ahead: ahead,
              ),
              november: cellOf(ahead: ahead),
            ),
            locale: locale,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          return (
            tester.getSize(byId(SemanticsIds.reportDetailTotal)).height,
            tester.getSize(byId(SemanticsIds.reportDetailAverage)).height,
          );
        }

        final small = await heights(32, 1);
        final large = await heights(339, 36);
        expect(
          plain(meter(tester, SemanticsIds.reportDetailTotal).caption!),
          locale.languageCode == 'en'
              ? '338 events · 1 missed · 72 ahead'
              : isNotEmpty,
        );
        expect(large, small);
      });
    }

    group('parts are listed by what they say (D21)', () {
      // Nothing tracked: events under Events, nothing under Attendance.
      final untracked = cellOf(occurrences: 4);
      // Every one of five missed: "0 of 5 attended", "0 · 5 missed".
      final allMissed = cellOf(occurrences: 5, missed: 5, tracked: true);
      final kept = cellOf(occurrences: 4, missed: 1, tracked: true);
      ReportBreakdown withParts() => quarterOf(
        october: cellOf(occurrences: 13, missed: 6, tracked: true),
        november: cellOf(),
        parts: [
          partOf('gym', allMissed),
          partOf('work', untracked),
          partOf('other', kept),
        ],
      );
      final gym = SemanticsIds.reportDetailPart('gym');
      final work = SemanticsIds.reportDetailPart('work');
      final other = SemanticsIds.reportDetailPart('other');

      List<String> listed(WidgetTester tester) => [
        for (final row in tester.widgetList<FormMeterRow>(
          find.byWidgetPredicate(
            (w) =>
                w is FormMeterRow &&
                (w.identifier?.startsWith(SemanticsIds.reportDetailPart('')) ??
                    false),
          ),
        ))
          row.identifier!,
      ];

      testWidgets('under Attendance "0 of 5 attended" is listed and opens; '
          'a part with nothing tracked is absent', (tester) async {
        await pumpTime(
          tester,
          withParts(),
          measure: ReportBreakdownMeasure.attendance,
        );
        await reveal(tester, byId(gym));
        expect(listed(tester), [other, gym], reason: 'the larger first');
        final row = meter(tester, gym);
        expect(plain(row.caption!), '0 of 5 · 0 %');
        expect(row.onTap, isNotNull);
        expect(row.labelTrailing, isA<FormChevron>());
        expect(listed(tester), isNot(contains(work)));
      });

      testWidgets('under Events an all-missed part stays, after the parts '
          'that kept more, ties in the breakdown\'s order', (tester) async {
        await pumpTime(tester, withParts());
        await reveal(tester, byId(gym));
        expect(listed(tester), [work, other, gym]);
        expect(plain(meter(tester, gym).caption!), '0 · 5 missed');
        expect(meter(tester, gym).onTap, isNotNull);
      });

      testWidgets('under Hours a part with nothing is absent', (tester) async {
        await pumpTime(
          tester,
          quarterOf(
            october: cellOf(occurrences: 9, minutes: 600),
            november: cellOf(),
            parts: [
              partOf('gym', cellOf(occurrences: 5, minutes: 600)),
              partOf('work', cellOf(occurrences: 4)),
            ],
          ),
          measure: ReportBreakdownMeasure.hours,
        );
        await reveal(tester, byId(gym));
        expect(listed(tester), [gym]);
      });
    });

    group('captions are never cut (D22)', () {
      for (final scale in [1.0, 2.0]) {
        testWidgets('a year of rent on a part row, ro at $scale on 360', (
          tester,
        ) async {
          const rent = ReportBreakdownCell(
            totals: ReportTotals.empty,
            spentCents: 1234567,
            receivedCents: 1000000,
          );
          await pumpTime(
            tester,
            quarterOf(
              october: rent,
              november: const ReportBreakdownCell(totals: ReportTotals.empty),
              total: rent,
              parts: [partOf('other', rent)],
            ),
            measure: ReportBreakdownMeasure.money,
            locale: const Locale('ro'),
            textScale: scale,
          );
          final part = SemanticsIds.reportDetailPart('other');
          await reveal(tester, byId(part));
          expect(
            plain(meter(tester, part).caption!),
            '12.346 lei cheltuiți · 10.000 lei primiți',
          );
          expectNoCaptionCut(tester);
          await reveal(tester, byId(SemanticsIds.reportDetailTotal));
          expectNoCaptionCut(tester);
        });

        testWidgets('a four-digit count beside missed and ahead, en at '
            '$scale on 360', (tester) async {
          final busy = cellOf(
            occurrences: 1472,
            missed: 12,
            tracked: true,
            ahead: 34,
          );
          await pumpTime(
            tester,
            quarterOf(
              october: busy,
              november: cellOf(ahead: 34),
              total: busy,
              parts: [partOf('other', busy)],
            ),
            textScale: scale,
          );
          final part = SemanticsIds.reportDetailPart('other');
          final october = SemanticsIds.reportDetailPeriod(
            DateTime.utc(2026, 10),
          );
          expect(
            plain(meter(tester, october).caption!),
            '1,460 · 12 missed · 34 ahead',
          );
          expectNoCaptionCut(tester);
          await reveal(tester, byId(part));
          expectNoCaptionCut(tester);
        });
      }
    });

    testWidgets('the empty page: Show and By disabled where they stand', (
      tester,
    ) async {
      const nothing = ReportBreakdownCell(totals: ReportTotals.empty);
      await pumpTime(
        tester,
        quarterOf(
          october: nothing,
          november: nothing,
          units: const {ReportTrendUnit.week, ReportTrendUnit.month},
        ),
        measure: ReportBreakdownMeasure.hours,
      );
      final show = tester.widget<FormMenuRow<ReportBreakdownMeasure>>(
        find.byType(FormMenuRow<ReportBreakdownMeasure>),
      );
      expect(show.onSelected, isNull);
      expect(show.value, 'Hours', reason: 'the asked measure, named');
      final by = tester.widget<FormMenuRow<ReportTrendUnit>>(
        find.byType(FormMenuRow<ReportTrendUnit>),
      );
      expect(by.onSelected, isNull);
      // With data the two are live.
      await pumpTime(
        tester,
        quarterOf(
          october: timed,
          november: ahead,
          units: const {ReportTrendUnit.week, ReportTrendUnit.month},
        ),
      );
      expect(
        tester
            .widget<FormMenuRow<ReportBreakdownMeasure>>(
              find.byType(FormMenuRow<ReportBreakdownMeasure>),
            )
            .onSelected,
        isNotNull,
      );
    });

    testWidgets('a page whose list would be asked for no category: every '
        'period a read row, the footer disabled', (tester) async {
      await pumpTime(
        tester,
        quarterOf(
          october: timed,
          november: ahead,
          scope: const ReportScopeCategory('gym'),
        ),
        lists: false,
      );
      for (final id in [octoberId, novemberId]) {
        expect(meter(tester, id).onTap, isNull, reason: id);
        expect(meter(tester, id).labelTrailing, isNull, reason: id);
      }
      await reveal(tester, byId(SemanticsIds.reportDetailShowList));
      expect(
        tester
            .widget<FormActionRow>(
              find.byWidgetPredicate(
                (w) =>
                    w is FormActionRow &&
                    w.identifier == SemanticsIds.reportDetailShowList,
              ),
            )
            .onTap,
        isNull,
      );
    });

    testWidgets('German at 2.0 on 360: a one-figure and a three-piece '
        'caption keep one row height, and neither is cut', (tester) async {
      await pumpTime(
        tester,
        quarterOf(
          october: cellOf(occurrences: 20, missed: 1, tracked: true, ahead: 3),
          november: cellOf(ahead: 34),
        ),
        locale: const Locale('de'),
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);
      final december = SemanticsIds.reportDetailPeriod(DateTime.utc(2026, 12));
      final heights = <double>{};
      for (final id in [octoberId, novemberId, december]) {
        await reveal(tester, byId(id));
        heights.add(tester.getSize(byId(id)).height);
        expectNoCaptionCut(tester);
      }
      expect(heights, hasLength(1));
    });
  });

  test('a gone category names its section and its empty caption has no '
      'name', () {
    final labels = ReportDetailLabels(
      ReportLabels(lookupAppLocalizations(const Locale('en'))),
    );
    expect(
      labels.title(const ReportTimeDetail(ReportScopeCategory('c-gone')), null),
      'Over time',
    );
    expect(labels.title(const ReportGoalDetail('c-gone'), null), 'Goals');
    for (final subject in const [
      ReportTimeDetail(ReportScopeCategory('c-gone')),
      ReportGoalDetail('c-gone'),
    ]) {
      expect(
        labels.emptyCaption(subject, null),
        'Nothing in this period.',
        reason: '$subject',
      );
    }
    expect(
      labels.title(const ReportTimeDetail(ReportScopeCategory('gym')), null),
      isNot('Over time'),
    );
    expect(
      labels.emptyCaption(
        const ReportTimeDetail(ReportScopeCategory('gym')),
        null,
      ),
      endsWith('has nothing in this period.'),
    );
  });

  group('the Goal body', () {
    testWidgets('a weekly goal over a month: the Now row is the card\'s, read; '
        'one row per period, the first whole, today\'s in primary', (
      tester,
    ) async {
      final report = reportOf(october, [weekly]);
      await pumpGoal(tester, report, weekly);
      final now = tester.widget<ReportGoalRow>(
        find.descendant(
          of: byId(SemanticsIds.reportDetailGoalNow),
          matching: find.byType(ReportGoalRow),
        ),
      );
      expect(now.goal, weekly);
      expect(now.onTap, isNull);
      expect(
        plain(meter(tester, SemanticsIds.reportDetailGoalTarget).caption!),
        'At least 3 a week',
      );
      expect(byId(SemanticsIds.reportDetailGoalYear), findsNothing);

      final primary = AppTheme.light().colorScheme.primary;
      final captions = [
        '3 of 3 · met',
        '2 of 3 · missed',
        '5 of 3 · met',
        '0 of 3 · missed',
        '1 of 3 · behind',
      ];
      for (final (i, period) in weeks.indexed) {
        await reveal(tester, byId(periodId(period)));
        final row = meter(tester, periodId(period));
        expect(plain(row.caption!), captions[i]);
        expect(row.labelColor, i == 4 ? primary : isNull);
        expect(row.fraction, (period.value / 3).clamp(0.0, 1.0));
        expect(
          tester
              .widget<ReportGoalStateGlyph>(
                find.descendant(
                  of: find.byWidget(row),
                  matching: find.byType(ReportGoalStateGlyph),
                ),
              )
              .state,
          period.state,
        );
        expect(
          find.descendant(
            of: find.byWidget(row),
            matching: find.byType(FormChevron),
          ),
          findsOneWidget,
        );
      }
      expect(
        plain(meter(tester, periodId(weeks.first)).label),
        'Sep 28 – Oct 4',
        reason: 'the lookback\'s days are the goal\'s: the week is whole',
      );
      await tester.tap(byId(periodId(weeks[2])));
      expect(opened, [weeks[2]]);
    });

    testWidgets('a whole year with a closed period: This year reads the '
        'card\'s year words', (tester) async {
      final year = (
        start: DateTime.utc(2026, 1, 1),
        end: DateTime.utc(2026, 12, 31),
      );
      const tally = ReportGoalTally(met: 31, closed: 43, longestStreak: 11);
      final report = reportOf(year, [
        weekly,
      ], year: const ReportYear(goalTallies: {'gym': tally}));
      await pumpGoal(tester, report, weekly);
      final value = meter(tester, SemanticsIds.reportDetailGoalYear).caption!;
      final labels = ReportLabels(lookupAppLocalizations(const Locale('en')));
      expect(
        value,
        labels.goalYearWords(weekly, tally, report, name: '').caption,
      );
      expect(plain(value), startsWith('31 of 43 weeks met'));

      await pumpGoal(
        tester,
        reportOf(
          year,
          [weekly],
          year: const ReportYear(
            goalTallies: {
              'gym': ReportGoalTally(met: 0, closed: 0, longestStreak: 0),
            },
          ),
        ),
        weekly,
      );
      expect(byId(SemanticsIds.reportDetailGoalYear), findsNothing);
    });

    testWidgets('an at-most and a budget goal write the card\'s units', (
      tester,
    ) async {
      final hours = ReportGoal(
        categoryId: 'gym',
        measure: ReportMeasure.hours,
        target: const ReportTarget(
          kind: TargetKind.atMost,
          value: 40 * 60,
          period: TargetPeriod.week,
        ),
        periods: [
          week(3, 38 * 60, GoalState.met),
          week(4, 44 * 60, GoalState.over),
        ],
      );
      await pumpGoal(tester, reportOf(october, [hours]), hours);
      expect(
        plain(meter(tester, periodId(hours.periods[0])).caption!),
        '38 h of 40 · met',
      );
      expect(
        plain(meter(tester, periodId(hours.periods[1])).caption!),
        '44 h of 40 · over',
      );
      expect(meter(tester, periodId(hours.periods[1])).fraction, 1.0);

      final budget = ReportGoal(
        categoryId: 'gym',
        measure: ReportMeasure.money,
        target: const ReportTarget(
          kind: TargetKind.budget,
          value: 120000,
          period: TargetPeriod.month,
        ),
        periods: [
          ReportGoalPeriod(
            start: october.start,
            end: october.end,
            value: 24000,
            expected: 0,
            state: GoalState.onPace,
          ),
        ],
      );
      await pumpGoal(tester, reportOf(october, [budget]), budget);
      final row = meter(tester, periodId(budget.periods.single));
      expect(plain(row.caption!), '240 lei of 1,200 · on pace');
      expect(row.label, 'October');
      expect(find.text('MONTHS'), findsOneWidget);
    });

    for (final (name, gap) in [
      (
        'within',
        const ReportGapState(daysSince: 3, limit: 14, state: GapState.within),
      ),
      (
        'due',
        const ReportGapState(daysSince: 12, limit: 14, state: GapState.due),
      ),
      (
        'overdue',
        const ReportGapState(daysSince: 23, limit: 14, state: GapState.overdue),
      ),
    ]) {
      testWidgets('a max gap goal $name: the target said once, the last '
          'time, the longest gap and no period rows', (tester) async {
        final goal = maxGap(gap);
        await pumpGoal(
          tester,
          reportOf(october, [goal], measures: gapMeasures),
          goal,
        );
        expect(
          plain(meter(tester, SemanticsIds.reportDetailGoalTarget).caption!),
          'At most 14 days between',
        );
        expect(find.textContaining('every 14 days'), findsNothing);
        expect(
          plain(meter(tester, SemanticsIds.reportDetailGapLast).caption!),
          'Oct 25 · 3 days ago',
        );
        expect(
          meter(tester, SemanticsIds.reportDetailGapLongest).caption,
          '9 days',
        );
        expect(
          find.byWidgetPredicate(
            (w) => w is FormMeterRow && w.fraction != null,
          ),
          findsOneWidget,
          reason: 'the Now row\'s meter alone: no period rows',
        );
        expect(byId(SemanticsIds.reportDetailGoalNow), findsOneWidget);
      });
    }

    for (final (locale, scale) in [
      (const Locale('en'), 1.0),
      (const Locale('en'), 1.3),
      (const Locale('de'), 2.0),
    ]) {
      testWidgets('This year and the gap rows keep one height whatever their '
          'figures, ${locale.languageCode} at $scale', (tester) async {
        final year = (
          start: DateTime.utc(2026, 1, 1),
          end: DateTime.utc(2026, 12, 31),
        );
        Future<double> yearRow(ReportGoalTally tally) async {
          await pumpGoal(
            tester,
            reportOf(year, [
              weekly,
            ], year: ReportYear(goalTallies: {'gym': tally})),
            weekly,
            locale: locale,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          return tester.getSize(byId(SemanticsIds.reportDetailGoalYear)).height;
        }

        expect(
          await yearRow(
            const ReportGoalTally(met: 1, closed: 2, longestStreak: 0),
          ),
          await yearRow(
            const ReportGoalTally(met: 41, closed: 52, longestStreak: 11),
          ),
        );

        Future<(double, double)> gapRows(ReportMeasures measures) async {
          final goal = maxGap(
            const ReportGapState(
              daysSince: 3,
              limit: 14,
              state: GapState.within,
            ),
          );
          await pumpGoal(
            tester,
            reportOf(october, [goal], measures: {'gym': measures}),
            goal,
            locale: locale,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          return (
            tester.getSize(byId(SemanticsIds.reportDetailGapLast)).height,
            tester.getSize(byId(SemanticsIds.reportDetailGapLongest)).height,
          );
        }

        expect(
          await gapRows(
            ReportMeasures(
              categoryId: 'gym',
              primary: ReportMeasure.lastSeen,
              lastSeenDay: DateTime.utc(2026, 10, 25),
              lastSeenDays: 3,
              longestGapDays: 2,
            ),
          ),
          await gapRows(
            ReportMeasures(
              categoryId: 'gym',
              primary: ReportMeasure.lastSeen,
              lastSeenDay: DateTime.utc(2025, 9, 30),
              lastSeenDays: 393,
              longestGapDays: 393,
            ),
          ),
        );
      });
    }

    testWidgets('a max gap goal beyond the lookback reads over a year ago; '
        'one never kept has no Last time', (tester) async {
      final beyond = maxGap(
        const ReportGapState(
          daysSince: 366,
          limit: 14,
          state: GapState.overdue,
          beyondLookback: true,
        ),
      );
      await pumpGoal(
        tester,
        reportOf(october, [beyond], measures: gapMeasures),
        beyond,
      );
      expect(
        meter(tester, SemanticsIds.reportDetailGapLast).caption,
        'over a year ago',
      );
      final never = maxGap(null);
      await pumpGoal(tester, reportOf(october, [never]), never);
      expect(byId(SemanticsIds.reportDetailGoalTarget), findsOneWidget);
      expect(byId(SemanticsIds.reportDetailGapLast), findsNothing);
      expect(byId(SemanticsIds.reportDetailGapLongest), findsNothing);
    });

    testWidgets('the footer: Over time, then Show as list', (tester) async {
      await pumpGoal(tester, reportOf(october, [weekly]), weekly);
      await reveal(tester, byId(SemanticsIds.reportDetailShowList));
      final overTimeRow = tester.getTopLeft(
        byId(SemanticsIds.reportDetailOverTime),
      );
      expect(
        tester.getTopLeft(byId(SemanticsIds.reportDetailShowList)).dy,
        greaterThan(overTimeRow.dy),
      );
      await tester.tap(byId(SemanticsIds.reportDetailOverTime));
      await tester.tap(byId(SemanticsIds.reportDetailShowList));
      expect((overTime, showList), (1, 1));
    });

    testWidgets('the period rows keep one height whatever their value', (
      tester,
    ) async {
      await pumpGoal(tester, reportOf(october, [weekly]), weekly);
      final heights = <double>{};
      for (final period in weeks) {
        await reveal(tester, byId(periodId(period)));
        heights.add(tester.getSize(byId(periodId(period))).height);
      }
      expect(heights, hasLength(1));
    });

    group('on a whole year (D24)', () {
      const tally = ReportGoalTally(met: 31, closed: 43, longestStreak: 11);
      String nowCaption(WidgetTester tester) => tester
          .widget<FormMeterRow>(
            find.descendant(
              of: byId(SemanticsIds.reportDetailGoalNow),
              matching: find.byType(FormMeterRow),
            ),
          )
          .caption!;

      testWidgets('a year still running: the row reads the current period, '
          'This year the tally', (tester) async {
        final report = reportOf(
          (start: DateTime.utc(2026, 1, 1), end: DateTime.utc(2026, 12, 31)),
          [weekly],
          year: const ReportYear(goalTallies: {'gym': tally}),
        );
        await pumpGoal(tester, report, weekly);
        final labels = ReportLabels(lookupAppLocalizations(const Locale('en')));
        final year = meter(tester, SemanticsIds.reportDetailGoalYear).caption!;
        expect(
          year,
          labels.goalYearWords(weekly, tally, report, name: '').caption,
        );
        expect(nowCaption(tester), labels.goalCaption(weekly, report));
        expect(nowCaption(tester), isNot(year));
      });

      testWidgets('a finished year: one row, the tally, as the card reads '
          'it', (tester) async {
        final report = reportOf(
          (start: DateTime.utc(2025, 1, 1), end: DateTime.utc(2025, 12, 31)),
          [weekly],
          year: const ReportYear(goalTallies: {'gym': tally}),
        );
        expect(report.tense, ReportTense.past);
        await pumpGoal(tester, report, weekly);
        final labels = ReportLabels(lookupAppLocalizations(const Locale('en')));
        expect(
          nowCaption(tester),
          labels.goalYearWords(weekly, tally, report, name: '').caption,
        );
        expect(byId(SemanticsIds.reportDetailGoalYear), findsNothing);
      });

      testWidgets('a month: no This year row', (tester) async {
        await pumpGoal(tester, reportOf(october, [weekly]), weekly);
        expect(byId(SemanticsIds.reportDetailGoalYear), findsNothing);
      });
    });

    testWidgets('the Now row is measured once: a rebuild over an equal '
        'report and a keyboard inset measure nothing', (tester) async {
      await pumpGoal(tester, reportOf(october, [weekly]), weekly);
      final measured = ReportDetailCaptionLines.measurementCount;
      await pumpGoal(tester, reportOf(october, [weekly]), weekly);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(ReportDetailCaptionLines.measurementCount, measured);
    });

    for (final (locale, scale) in [
      (const Locale('en'), 1.0),
      (const Locale('en'), 2.0),
      (const Locale('ro'), 2.0),
    ]) {
      testWidgets('a budget period 60 times over its target is drawn whole, '
          '${locale.languageCode} at $scale', (tester) async {
        final budget = ReportGoal(
          categoryId: 'gym',
          measure: ReportMeasure.money,
          target: const ReportTarget(
            kind: TargetKind.budget,
            value: 20000,
            period: TargetPeriod.month,
          ),
          periods: [
            ReportGoalPeriod(
              start: october.start,
              end: october.end,
              value: 1200000,
              expected: 0,
              state: GoalState.over,
            ),
          ],
        );
        await pumpGoal(
          tester,
          reportOf(october, [budget]),
          budget,
          locale: locale,
          textScale: scale,
        );
        await reveal(tester, byId(periodId(budget.periods.single)));
        expect(
          plain(meter(tester, periodId(budget.periods.single)).caption!),
          startsWith(locale.languageCode == 'en' ? '12,000 lei' : '12.000 lei'),
        );
        expectNoCaptionCut(tester);
      });
    }

    group('the periods of the goal\'s life', () {
      final thisYear = (
        start: DateTime.utc(2026, 1, 1),
        end: DateTime.utc(2026, 12, 31),
      );

      /// A monthly *at least 3* over [year]: nothing kept before October,
      /// so every closed month before it is a miss in the model.
      ReportGoal monthlyOf(int year) => ReportGoal(
        categoryId: 'gym',
        measure: ReportMeasure.count,
        target: const ReportTarget(
          kind: TargetKind.atLeast,
          value: 3,
          period: TargetPeriod.month,
        ),
        periods: [
          for (var month = 1; month <= 12; month++)
            ReportGoalPeriod(
              start: DateTime.utc(year, month),
              end: DateTime.utc(year, month + 1, 0),
              value: month == 10 ? 2 : 0,
              expected: 0,
              state: switch (month) {
                < 10 => GoalState.missed,
                10 => GoalState.behind,
                _ => GoalState.onPace,
              },
            ),
        ],
      );

      CalendarEvent eventOn(String id, String categoryId, DateTime start) =>
          CalendarEvent(
            id: id,
            title: id,
            categoryId: categoryId,
            startDate: start,
          );

      String monthId(int year, int month) =>
          SemanticsIds.reportDetailPeriod(DateTime.utc(year, month));

      /// The first listed row's id, and that no earlier month is listed.
      Future<void> expectListedFrom(WidgetTester tester, int month) async {
        await reveal(tester, byId(monthId(2026, month)));
        final shell = tester.widget<FormRowShell>(
          find.ancestor(
            of: byId(monthId(2026, month)),
            matching: find.byType(FormRowShell),
          ),
        );
        expect(shell.first, isTrue, reason: 'month $month opens the list');
        for (var earlier = 1; earlier < month; earlier++) {
          expect(byId(monthId(2026, earlier)), findsNothing);
        }
      }

      testWidgets('a category whose first event is on 20 October: the list '
          'opens on October, judged; no January … September', (tester) async {
        final goal = monthlyOf(2026);
        await pumpGoal(
          tester,
          reportOf(
            thisYear,
            [goal],
            events: [
              eventOn('late', 'gym', DateTime.utc(2026, 10, 20, 23, 30)),
            ],
          ),
          goal,
        );
        await expectListedFrom(tester, 10);
        expect(
          plain(meter(tester, monthId(2026, 10)).caption!),
          '2 of 3 · behind',
        );
      });

      testWidgets('a first event before the span: every period is listed', (
        tester,
      ) async {
        final goal = monthlyOf(2026);
        await pumpGoal(
          tester,
          reportOf(
            thisYear,
            [goal],
            events: [eventOn('old', 'gym', DateTime.utc(2025, 5, 1))],
          ),
          goal,
        );
        await expectListedFrom(tester, 1);
        expect(
          plain(meter(tester, monthId(2026, 1)).caption!),
          '0 of 3 · missed',
        );
      });

      testWidgets('two events in the category: the earlier one bounds', (
        tester,
      ) async {
        final goal = monthlyOf(2026);
        await pumpGoal(
          tester,
          reportOf(
            thisYear,
            [goal],
            events: [
              eventOn('late', 'gym', DateTime.utc(2026, 10, 20)),
              eventOn('early', 'gym', DateTime.utc(2026, 8, 5)),
            ],
          ),
          goal,
        );
        await expectListedFrom(tester, 8);
      });

      testWidgets('an earlier event of another category does not bound it', (
        tester,
      ) async {
        final goal = monthlyOf(2026);
        await pumpGoal(
          tester,
          reportOf(
            thisYear,
            [goal],
            events: [
              eventOn('run', 'cardio', DateTime.utc(2026, 2, 1)),
              eventOn('late', 'gym', DateTime.utc(2026, 10, 20)),
            ],
          ),
          goal,
        );
        await expectListedFrom(tester, 10);
      });

      testWidgets('a year before the category existed: no section label and '
          'no rows; the Now and the Goal rows stay', (tester) async {
        final goal = monthlyOf(2025);
        await pumpGoal(
          tester,
          reportOf(
            (start: DateTime.utc(2025, 1, 1), end: DateTime.utc(2025, 12, 31)),
            [goal],
            events: [eventOn('late', 'gym', DateTime.utc(2026, 10, 20))],
          ),
          goal,
        );
        expect(find.byType(FormSectionLabel), findsNothing);
        expect(find.byType(FormRowShell), findsNothing);
        expect(byId(SemanticsIds.reportDetailGoalNow), findsOneWidget);
        expect(byId(SemanticsIds.reportDetailGoalTarget), findsOneWidget);
        await reveal(tester, byId(SemanticsIds.reportDetailShowList));
        expect(byId(SemanticsIds.reportDetailShowList), findsOneWidget);
      });
    });
  });

  group('the When body', () {
    for (final (start, first, third) in [
      (CalendarWeekStart.monday, 'Monday', 'Wednesday'),
      (CalendarWeekStart.sunday, 'Sunday', 'Tuesday'),
    ]) {
      testWidgets('seven weekday rows from a ${start.name} week start, '
          'summing to the heatmap; shares to 100, under one percent', (
        tester,
      ) async {
        await pumpWhen(tester, whenOf(), weekStart: start);
        expect(find.byType(ReportWhenChart), findsOneWidget);
        expect(
          tester.widget<ReportWhenChart>(find.byType(ReportWhenChart)).onTap,
          isNull,
        );
        final rows = [
          for (var n = 1; n <= DateTime.daysPerWeek; n++)
            meter(tester, SemanticsIds.reportDetailWeekday(n)),
        ];
        expect(rows.first.label, first);
        expect(rows[2].label, third);
        expect(plain(rows.first.caption!), '10 h · 67 %');
        expect(plain(rows[2].caption!), '5 h · 33 %');
        expect(plain(rows[6].caption!), '2 min · < 1 %');
        for (final i in [1, 3, 4, 5]) {
          expect(rows[i].caption, 'Nothing');
          expect(rows[i].fraction, 0);
        }
        expect(rows.first.fraction, 1.0);
        expect(rows[2].fraction, 0.5);
        for (final row in rows) {
          expect(row.onTap, isNull);
          expect(row.labelTrailing, isNull);
        }
      });
    }

    testWidgets('only the hours that hold time, in clock order, as the '
        'phone writes them', (tester) async {
      await pumpWhen(tester, whenOf());
      final hours = [
        for (var hour = 0; hour < ReportWhen.hoursPerDay; hour++)
          if (find
              .byWidgetPredicate(
                (w) =>
                    w is FormMeterRow &&
                    w.identifier == SemanticsIds.reportDetailHour(hour),
                skipOffstage: false,
              )
              .evaluate()
              .isNotEmpty)
            hour,
      ];
      expect(hours, [7, 18, 23]);
      await reveal(tester, byId(SemanticsIds.reportDetailHour(23)));
      final evening = meter(tester, SemanticsIds.reportDetailHour(18));
      expect(evening.label.replaceAll(' ', ' '), '6 PM');
      expect(plain(evening.caption!), '10 h · 67 %');
      expect(
        plain(meter(tester, SemanticsIds.reportDetailHour(7)).caption!),
        '5 h · 33 %',
      );
      expect(
        plain(meter(tester, SemanticsIds.reportDetailHour(23)).caption!),
        '2 min · < 1 %',
      );
    });

    testWidgets('no row is a button and every row keeps one height', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpWhen(tester, whenOf());
      final heights = <double>{};
      for (var n = 1; n <= DateTime.daysPerWeek; n++) {
        final row = byId(SemanticsIds.reportDetailWeekday(n));
        await reveal(tester, row);
        heights.add(tester.getSize(row).height);
        final data = tester.getSemantics(row).getSemanticsData();
        expect(data.flagsCollection.isButton, isFalse);
      }
      expect(heights, hasLength(1));
      handle.dispose();
    });
  });

  testWidgets('German at 2.0 on 360 × 780: neither body overflows', (
    tester,
  ) async {
    await pumpGoal(
      tester,
      reportOf(october, [weekly]),
      weekly,
      locale: const Locale('de'),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    await reveal(tester, byId(SemanticsIds.reportDetailShowList));
    expect(tester.takeException(), isNull);

    final gap = maxGap(
      const ReportGapState(daysSince: 23, limit: 14, state: GapState.overdue),
    );
    await pumpGoal(
      tester,
      reportOf(october, [gap], measures: gapMeasures),
      gap,
      locale: const Locale('de'),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);

    await pumpWhen(
      tester,
      whenOf(),
      locale: const Locale('de'),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    await reveal(tester, byId(SemanticsIds.reportDetailHour(23)));
    expect(tester.takeException(), isNull);
  });
}
