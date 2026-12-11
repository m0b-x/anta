import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar_checks/calendar_check_detail_bloc.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/report_metrics.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/widgets/calendar_check_detail_body.dart';
import 'package:anta/widgets/calendar_check_strip.dart';
import 'package:anta/widgets/calendar_check_year_list.dart';
import 'package:anta/widgets/calendar_check_year_strip.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/report_group_stack.dart' show EndSlackSliver;

import '../goldens/support/golden_fonts.dart';

/// A check's page below So far (`docs/calendar-checks-specs/pages.md`
/// §3.4; the record's CA, BM, BN, BW): the year nav and its events, the
/// strip row and its marks, the period rows newest first with the period
/// sheet's seam, a daily year's month labels, the lazy list at exact
/// extents, and what the page does while a read lasts. States are built by
/// hand; the page's suite drives the real bloc.
void main() {
  final en = AppLocalizationsEn();

  final today = DateTime.utc(2026, 12, 9); // a Wednesday
  const gym = CalendarCategory(
    id: 'gym',
    name: 'Gym',
    colorValue: 0xFF3366CC,
    iconKey: 'fitness_center',
    sortOrder: 0,
    isBuiltIn: false,
  );
  const rule = CheckRule(categoryIds: {'gym'}, target: 5);

  setUpAll(() async {
    await initializeDateFormatting();
    await loadGoldenFonts();
  });

  setUp(() => CalendarCategories.updateCache(const [gym]));

  final labelsBy = <String, CheckLabels>{};
  CheckLabels labelsOf(AppLocalizations l10n) => labelsBy.putIfAbsent(
    l10n.localeName,
    () => CheckLabels(l10n, categories: const [gym]),
  );

  CalendarCheck check({
    TargetPeriod period = TargetPeriod.week,
    bool enabled = true,
  }) => CalendarCheck(
    id: 'c',
    period: period,
    rules: const [rule],
    enabled: enabled,
    createdAt: DateTime.utc(2025),
  );

  CheckPeriodResult period(
    DateTime start,
    DateTime end,
    CheckPeriodState state, {
    num value = 5,
    bool running = false,
  }) {
    final result = CheckRuleResult(
      rule: rule,
      value: value,
      target: rule.target,
      state: switch (state) {
        CheckPeriodState.kept => CheckRuleState.satisfied,
        CheckPeriodState.missed => CheckRuleState.unsatisfied,
        _ => CheckRuleState.open,
      },
    );
    return CheckPeriodResult(
      start: start,
      end: end,
      state: state,
      running: running,
      rules: [result],
      fraction: result.fraction,
    );
  }

  CheckPeriodResult week(
    int year,
    int month,
    int day,
    CheckPeriodState state, {
    num value = 5,
    bool running = false,
  }) => period(
    DateTime.utc(year, month, day),
    DateTime.utc(year, month, day + DateTime.daysPerWeek - 1),
    state,
    value: value,
    running: running,
  );

  final running = week(
    2026,
    12,
    7,
    CheckPeriodState.open,
    value: 3,
    running: true,
  );

  /// A 2026 of weeks with every state: the week across New Year, four
  /// closed weeks in November — kept, missed, left out, kept past its
  /// target — one kept, and the running one.
  final weeks = CheckHistoryYear(
    year: 2026,
    periods: [
      week(2025, 12, 29, CheckPeriodState.kept),
      week(2026, 11, 2, CheckPeriodState.kept),
      week(2026, 11, 9, CheckPeriodState.missed, value: 2),
      week(2026, 11, 16, CheckPeriodState.excused, value: 1),
      week(2026, 11, 23, CheckPeriodState.kept, value: 6),
      week(2026, 11, 30, CheckPeriodState.kept),
      running,
    ],
    kept: 4,
    missed: 1,
    excused: 1,
  );

  /// A 2025 the check started late in: three weeks, far shorter a list.
  final lateWeeks = CheckHistoryYear(
    year: 2025,
    periods: [
      week(2025, 12, 8, CheckPeriodState.kept),
      week(2025, 12, 15, CheckPeriodState.missed, value: 2),
      week(2025, 12, 22, CheckPeriodState.kept),
    ],
    kept: 2,
    missed: 1,
    excused: 0,
  );

  /// Every day of 2026 up to today, each kept but every third missed.
  final dayPeriods = [
    for (
      var d = DateTime.utc(2026);
      !d.isAfter(today);
      d = DateTime.utc(d.year, d.month, d.day + 1)
    )
      period(
        d,
        d,
        d == today
            ? CheckPeriodState.open
            : d.day % 3 == 0
            ? CheckPeriodState.missed
            : CheckPeriodState.kept,
        value: d.day % 3 == 0 ? 0 : 5,
        running: d == today,
      ),
  ];
  final days = CheckHistoryYear(
    year: 2026,
    periods: dayPeriods,
    kept: dayPeriods.where((p) => p.state == CheckPeriodState.kept).length,
    missed: dayPeriods.where((p) => p.state == CheckPeriodState.missed).length,
    excused: 0,
  );

  /// Every month of 2026, kept but March missed and June left out, December
  /// running.
  final months = CheckHistoryYear(
    year: 2026,
    periods: [
      for (var m = 1; m <= DateTime.monthsPerYear; m++)
        period(
          DateTime.utc(2026, m),
          DateTime.utc(2026, m + 1, 0),
          m == 12
              ? CheckPeriodState.open
              : m == 3
              ? CheckPeriodState.missed
              : m == 6
              ? CheckPeriodState.excused
              : CheckPeriodState.kept,
          value: m == 12 || m == 3 ? 3 : 5,
          running: m == 12,
        ),
    ],
    kept: 9,
    missed: 1,
    excused: 1,
  );

  CheckDetailShown shown(
    CalendarCheck of, {
    CheckHistoryYear? year,
    int? yearShown = 2026,
    bool reading = false,
    bool haptics = false,
    int? kept = 30,
    int? decided = 40,
    TargetPeriod? kind,
    List<int> allYears = const [2026, 2025],
  }) => CheckDetailShown(
    check: of,
    kind: kind ?? of.period,
    today: today,
    appearance: const CalendarAppearance(),
    hapticFeedback: haptics,
    categoriesRevision: 0,
    now: running,
    since: DateTime.utc(2025, 3, 3),
    streak: 2,
    bestStreak: kept == null ? null : 9,
    kept: kept,
    decided: decided,
    shareKept: kept == null ? null : kept / decided!,
    complete: true,
    allYears: allYears,
    yearShown: (kind ?? of.period) == TargetPeriod.year ? null : yearShown,
    year: year ?? weeks,
    reading: reading,
  );

  Future<void> pump(
    WidgetTester tester,
    CheckDetailState state, {
    Locale locale = const Locale('en'),
    double scale = 1.0,
    Size surface = const Size(360, 780),
    Brightness brightness = Brightness.light,
    void Function(CheckPeriodResult period)? onOpen,
    ValueChanged<int>? onStepped,
    VoidCallback? onHome,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = surface;
    await tester.pumpWidget(
      MaterialApp(
        theme: brightness == Brightness.light
            ? AppTheme.light()
            : AppTheme.dark(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: CalendarCheckDetailBody(
              state: state,
              labels: labelsOf(AppLocalizations.of(context)!),
              bottomClearance: 0,
              onOpenPeriod: onOpen,
              onYearStepped: onStepped,
              onYearHome: onHome,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  FormMeterRow meterRow(WidgetTester tester, String id) =>
      tester.widget<FormMeterRow>(
        find.byWidgetPredicate((w) => w is FormMeterRow && w.identifier == id),
      );

  /// [text] with its bound and thin spaces plain, as a reader takes it.
  String plain(String text) => text.replaceAll(RegExp('[   ]'), ' ');

  IconButton navButton(WidgetTester tester, String id) => tester.widget(
    find.descendant(of: byId(id), matching: find.byType(IconButton)),
  );

  Future<void> scrollTo(WidgetTester tester, Finder finder) =>
      tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).first,
      );

  String periodId(int y, int m, int d) =>
      SemanticsIds.checkDetailPeriod(DateTime.utc(y, m, d));

  /// The names the strip's axis draws, left to right: each one's box and
  /// the scale it is drawn at.
  List<({String name, Rect box, double scale})> axisNames(
    WidgetTester tester,
  ) => [
    for (final element
        in find
            .descendant(
              of: find.byType(CheckYearAxis),
              matching: find.byType(Text),
            )
            .evaluate())
      () {
        final box = tester.getRect(
          find
              .ancestor(
                of: find.byWidget(element.widget),
                matching: find.byType(FittedBox),
              )
              .first,
        );
        return (
          name: (element.widget as Text).data!,
          box: box,
          scale: box.width / (element.renderObject! as RenderBox).size.width,
        );
      }(),
  ]..sort((a, b) => a.box.left.compareTo(b.box.left));

  ScrollPosition scrollOf(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable).first).position;

  double opacityAbove(WidgetTester tester, Finder finder) => find
      .ancestor(of: finder, matching: find.byType(SliverOpacity))
      .evaluate()
      .map((element) => (element.widget as SliverOpacity).opacity)
      .fold(1.0, math.min);

  double contrast(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  /// A weekly check on [day] under [start], [year] shown with the running
  /// week its one period.
  CheckDetailShown across(
    DateTime day,
    CheckHistoryYear year,
    CalendarWeekStart start,
  ) => CheckDetailShown(
    check: check(),
    kind: TargetPeriod.week,
    today: day,
    appearance: CalendarAppearance(weekStart: start),
    hapticFeedback: false,
    categoriesRevision: 0,
    now: year.periods.last,
    since: DateTime.utc(2024, 3, 3),
    allYears: [day.year, day.year - 1],
    yearShown: year.year,
    year: year,
  );

  CheckHistoryYear runningWeek(int year, DateTime start) => CheckHistoryYear(
    year: year,
    periods: [
      week(
        start.year,
        start.month,
        start.day,
        CheckPeriodState.open,
        value: 3,
        running: true,
      ),
    ],
    kept: 0,
    missed: 0,
    excused: 0,
  );

  group('the nav', () {
    testWidgets('the year shown; ◄ live back to the first year, ► and Today '
        'off on the running year', (tester) async {
      await pump(tester, shown(check()), onStepped: (_) {}, onHome: () {});
      expect(
        find.descendant(
          of: byId(SemanticsIds.checkDetailNavTitle),
          matching: find.text('2026'),
        ),
        findsOneWidget,
      );
      expect(
        navButton(tester, SemanticsIds.checkDetailNavPrevious).onPressed,
        isNotNull,
      );
      expect(
        navButton(tester, SemanticsIds.checkDetailNavNext).onPressed,
        isNull,
      );
      expect(
        navButton(tester, SemanticsIds.checkDetailNavToday).onPressed,
        isNull,
      );
    });

    testWidgets('a step back sends −1, then ► sends 1 and Today goes home; '
        'each press clicks behind the setting', (tester) async {
      final clicks = <Object?>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') clicks.add(call.arguments);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final steps = <int>[];
      var home = 0;
      await pump(
        tester,
        shown(check(), haptics: true),
        onStepped: steps.add,
        onHome: () => home++,
      );
      await tester.tap(byId(SemanticsIds.checkDetailNavPrevious));
      expect(steps, [-1]);
      expect(clicks, ['HapticFeedbackType.selectionClick']);

      await pump(
        tester,
        shown(check(), yearShown: 2025),
        onStepped: steps.add,
        onHome: () => home++,
      );
      expect(
        navButton(tester, SemanticsIds.checkDetailNavPrevious).onPressed,
        isNull,
      );
      await tester.tap(byId(SemanticsIds.checkDetailNavNext));
      await tester.tap(byId(SemanticsIds.checkDetailNavToday));
      expect(steps, [-1, 1]);
      expect(home, 1);
      expect(clicks, hasLength(1));
    });

    testWidgets('a yearly check has no nav: its rows are its years', (
      tester,
    ) async {
      final years = CheckHistoryYear(
        year: 2026,
        periods: [
          period(
            DateTime.utc(2025),
            DateTime.utc(2025, 12, 31),
            CheckPeriodState.kept,
          ),
          period(
            DateTime.utc(2026),
            DateTime.utc(2026, 12, 31),
            CheckPeriodState.open,
            value: 3,
            running: true,
          ),
        ],
        kept: 1,
        missed: 0,
        excused: 0,
      );
      await pump(tester, shown(check(period: TargetPeriod.year), year: years));
      expect(byId(SemanticsIds.checkDetailNavTitle), findsNothing);
      await scrollTo(tester, byId(periodId(2025, 1, 1)));
      expect(meterRow(tester, periodId(2026, 1, 1)).label, '2026');
      expect(
        tester
            .widget<CalendarCheckStrip>(find.byType(CalendarCheckStrip))
            .slots,
        CheckMetrics.historyYears + 1,
      );
    });

    testWidgets('a weekly year under a check just made yearly, before its '
        'read: the nav, the week slots and labels it was read under (Y3)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pump(
        tester,
        shown(
          check(period: TargetPeriod.year),
          kind: TargetPeriod.week,
          reading: true,
        ),
      );
      expect(byId(SemanticsIds.checkDetailNavTitle), findsOneWidget);
      final strip = tester.widget<CalendarCheckStrip>(
        find.byType(CalendarCheckStrip),
      );
      expect(strip.slots, CheckMetrics.yearWeekSlots);
      expect(strip.marks.map((m) => m.slot).toSet(), hasLength(10));
      final row = meterRow(tester, SemanticsIds.checkDetailStrip);
      expect(plain(row.label), 'Kept 4 of 6 weeks');
      expect(
        find.text(FormSectionLabel.capitals(en.reportDetailWeeks)),
        findsOneWidget,
      );
      await scrollTo(tester, byId(periodId(2026, 11, 9)));
      final missed = meterRow(tester, periodId(2026, 11, 9));
      expect(plain(missed.label), 'Nov 9 – 15');
      expect(
        tester
            .getSemantics(byId(periodId(2026, 11, 9)))
            .getSemanticsData()
            .label,
        labelsOf(en).periodSpoken(weeks.periods[2], check()),
      );
      handle.dispose();
    });
  });

  group('the strip row', () {
    testWidgets('a year of weeks: the tally, what was missed and left out, '
        'one mark per week at its index by its middle day', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, shown(check()));
      final row = meterRow(tester, SemanticsIds.checkDetailStrip);
      expect(plain(row.label), 'Kept 4 of 6 weeks');
      expect(plain(row.caption!), '1 missed · 1 not counted');
      expect(row.onTap, isNull);
      final strip = tester.widget<CalendarCheckStrip>(
        find.byType(CalendarCheckStrip),
      );
      expect(strip.slots, CheckMetrics.yearWeekSlots);
      expect(strip.dimmed, isFalse);
      expect(strip.marks, [
        const CheckMark(0, CheckMarkKind.kept),
        const CheckMark(44, CheckMarkKind.kept),
        const CheckMark(45, CheckMarkKind.missed),
        const CheckMark(46, CheckMarkKind.leftOut),
        const CheckMark(47, CheckMarkKind.kept),
        const CheckMark(48, CheckMarkKind.kept),
        const CheckMark(49, CheckMarkKind.running),
        const CheckMark(50, CheckMarkKind.future),
        const CheckMark(51, CheckMarkKind.future),
        const CheckMark(52, CheckMarkKind.future),
      ]);
      final data = tester
          .getSemantics(byId(SemanticsIds.checkDetailStrip))
          .getSemanticsData();
      expect(
        plain(data.label),
        '2026: 4 weeks kept, 1 missed, 1 not counted, this week open, '
        '3 to come',
      );
      expect(data.flagsCollection.isButton, isFalse);
      handle.dispose();
    });

    testWidgets('a paused check dims its strip', (tester) async {
      await pump(tester, shown(check(enabled: false)));
      expect(
        tester
            .widget<CalendarCheckStrip>(find.byType(CalendarCheckStrip))
            .dimmed,
        isTrue,
      );
    });

    testWidgets('a daily check: twelve month shares, the months after '
        'today to come', (tester) async {
      await pump(tester, shown(check(period: TargetPeriod.day), year: days));
      final strip = tester.widget<CalendarCheckStrip>(
        find.byType(CalendarCheckStrip),
      );
      expect(strip.slots, DateTime.monthsPerYear);
      expect(strip.marks, hasLength(DateTime.monthsPerYear));
      expect(strip.marks.first.kind, CheckMarkKind.share);
      expect(strip.marks.first.share, closeTo(21 / 31, 1e-9));
      expect(strip.marks[11].running, isTrue);
    });

    testWidgets('a daily year: its tally and what it missed, and its spoken '
        'line counts the days still to come, not the months', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, shown(check(period: TargetPeriod.day), year: days));
      final row = meterRow(tester, SemanticsIds.checkDetailStrip);
      // 1 January to 8 December decided, every third day missed.
      expect(plain(row.label), 'Kept 231 of 342 days');
      expect(plain(row.caption!), '111 missed');
      expect(
        plain(
          tester
              .getSemantics(byId(SemanticsIds.checkDetailStrip))
              .getSemanticsData()
              .label,
        ),
        '2026: 231 days kept, 111 missed, today open, 22 to come',
      );
      handle.dispose();
    });

    testWidgets('a monthly year: a slot per month, every month named, the '
        'tally in months, its rows newest first', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(
        tester,
        shown(check(period: TargetPeriod.month), year: months),
      );
      final strip = tester.widget<CalendarCheckStrip>(
        find.byType(CalendarCheckStrip),
      );
      expect(strip.slots, DateTime.monthsPerYear);
      expect(strip.marks, [
        for (var m = 1; m <= DateTime.monthsPerYear; m++)
          CheckMark(
            m - 1,
            m == 12
                ? CheckMarkKind.running
                : m == 3
                ? CheckMarkKind.missed
                : m == 6
                ? CheckMarkKind.leftOut
                : CheckMarkKind.kept,
          ),
      ]);
      expect([
        for (final name in axisNames(tester)) name.name,
      ], 'JFMAMJJASOND'.split(''));
      final row = meterRow(tester, SemanticsIds.checkDetailStrip);
      expect(plain(row.label), 'Kept 9 of 11 months');
      expect(plain(row.caption!), '1 missed · 1 not counted');
      expect(
        plain(
          tester
              .getSemantics(byId(SemanticsIds.checkDetailStrip))
              .getSemanticsData()
              .label,
        ),
        '2026: 9 months kept, 1 missed, 1 not counted, this month open',
      );
      expect(
        find.text(FormSectionLabel.capitals(en.reportDetailMonths)),
        findsOneWidget,
      );
      await scrollTo(tester, byId(periodId(2026, 1, 1)));
      expect(
        [
          for (final element in find.byType(CalendarCheckPeriodRow).evaluate())
            (element.widget as CalendarCheckPeriodRow).period.start,
        ],
        [for (final p in months.periods.reversed) p.start],
      );
      final now = meterRow(tester, periodId(2026, 12, 1));
      expect(now.label, 'December');
      expect(now.labelColor, AppTheme.light().colorScheme.primary);
      expect(plain(now.caption!), '3 of 5 · Open');
      expect(
        plain(meterRow(tester, periodId(2026, 3, 1)).caption!),
        '3 of 5 · Missed',
      );
      handle.dispose();
    });

    testWidgets('the marks are kept across builds over the same inputs, and '
        'computed again for another year', (tester) async {
      CheckYearMarks marks() => tester
          .widget<CalendarCheckYearStripRow>(
            find.byType(CalendarCheckYearStripRow),
          )
          .marks;
      await pump(tester, shown(check(period: TargetPeriod.day), year: days));
      final first = marks();
      await pump(
        tester,
        shown(check(period: TargetPeriod.day), year: days, haptics: true),
      );
      expect(marks(), same(first));
      await pump(
        tester,
        shown(
          check(period: TargetPeriod.day),
          year: CheckHistoryYear(
            year: 2026,
            periods: dayPeriods,
            kept: days.kept,
            missed: days.missed,
            excused: 0,
          ),
        ),
      );
      expect(marks(), isNot(same(first)));
    });

    test('a year read the day before New Year, drawn on New Year\'s Day: '
        'the week of 28 December has no slot in 2026 and no mark, the others '
        'keep theirs', () {
      final read = CheckHistoryYear(
        year: 2026,
        periods: [
          week(2026, 11, 30, CheckPeriodState.kept),
          week(2026, 12, 7, CheckPeriodState.kept),
          week(2026, 12, 21, CheckPeriodState.missed, value: 2),
          week(2026, 12, 28, CheckPeriodState.open, value: 3, running: true),
        ],
        kept: 2,
        missed: 1,
        excused: 0,
      );
      final marks = CheckYearMarks.of(
        across(DateTime.utc(2027), read, CalendarWeekStart.monday),
        read,
        locale: 'en',
      );
      expect(marks.marks, const [
        CheckMark(48, CheckMarkKind.kept),
        CheckMark(49, CheckMarkKind.kept),
        CheckMark(51, CheckMarkKind.missed),
      ]);
    });

    test('a year read on 3 January, drawn on the 4th: the week of 28 '
        'December, closed now and listed in 2026, has no slot and no mark '
        'in 2027', () {
      final read = runningWeek(2027, DateTime.utc(2026, 12, 28));
      final marks = CheckYearMarks.of(
        across(DateTime.utc(2027, 1, 4), read, CalendarWeekStart.monday),
        read,
        locale: 'en',
      );
      expect(marks.marks.where((m) => m.kind != CheckMarkKind.future), isEmpty);
      expect(marks.marks.first, const CheckMark(1, CheckMarkKind.future));
    });
  });

  group('the axis across New Year (the year review 2)', () {
    for (final (start, day, runs, next) in [
      (
        CalendarWeekStart.monday,
        DateTime.utc(2027, 1, 2),
        DateTime.utc(2026, 12, 28),
        DateTime.utc(2027, 1, 4),
      ),
      (
        CalendarWeekStart.sunday,
        DateTime.utc(2027, 1, 2),
        DateTime.utc(2026, 12, 27),
        DateTime.utc(2027, 1, 3),
      ),
    ]) {
      testWidgets('${start.name} start, on 2 January: the running week from '
          'the year before names no month, January is at slot 1, and the '
          'axis draws what it draws a week on', (tester) async {
        final year = runningWeek(2027, runs);
        final marks = CheckYearMarks.of(
          across(day, year, start),
          year,
          locale: 'en',
        );
        expect(marks.axis.first, (slot: 1, short: 'Jan', narrow: 'J'));
        expect(marks.marks.first, const CheckMark(0, CheckMarkKind.running));
        await pump(tester, across(day, year, start));
        final drawn = [for (final name in axisNames(tester)) name.name];
        expect(drawn, hasLength(DateTime.monthsPerYear));
        final later = runningWeek(2027, next);
        await pump(tester, across(next, later, start));
        expect([for (final name in axisNames(tester)) name.name], drawn);
      });
    }

    for (final (start, day, runs) in [
      (
        CalendarWeekStart.monday,
        DateTime.utc(2025, 12, 30),
        DateTime.utc(2025, 12, 29),
      ),
      (
        CalendarWeekStart.sunday,
        DateTime.utc(2024, 12, 31),
        DateTime.utc(2024, 12, 29),
      ),
    ]) {
      test('${start.name} start, on ${day.day} December: the running week '
          'whose middle is in the next year keeps its slot and its mark, and '
          'the axis ends with December', () {
        final year = runningWeek(day.year, runs);
        final marks = CheckYearMarks.of(
          across(day, year, start),
          year,
          locale: 'en',
        );
        expect(marks.axis.last.short, 'Dec');
        expect(marks.marks.single.kind, CheckMarkKind.running);
      });
    }
  });

  group('the axis once it steps (DJ)', () {
    testWidgets('English at 2.0 on 360, a weekly year: the months it keeps '
        'by their short names, scaled no further than the floor, never '
        'closer than the gap, none outside the strip', (tester) async {
      await pump(tester, shown(check()), scale: 2.0);
      final names = axisNames(tester);
      expect(
        [for (final name in names) name.name],
        ['Jan', 'Mar', 'May', 'Jul', 'Sep', 'Nov'],
      );
      final axis = tester.getRect(find.byType(CheckYearAxis));
      for (final name in names) {
        expect(
          name.scale,
          inInclusiveRange(CheckMetrics.yearAxisMinScale, 1),
          reason: name.name,
        );
        expect(name.box.left, greaterThanOrEqualTo(axis.left - 1e-6));
        expect(name.box.right, lessThanOrEqualTo(axis.right + 1e-6));
      }
      for (var i = 1; i < names.length; i++) {
        expect(
          names[i].box.left - names[i - 1].box.right,
          greaterThanOrEqualTo(ReportMetrics.axisLabelMinGap - 1e-6),
          reason: '${names[i - 1].name} ${names[i].name}',
        );
      }
    });

    testWidgets('where even the floor does not fit, the letters: English at '
        '2.0 on 320', (tester) async {
      await pump(
        tester,
        shown(check()),
        scale: 2.0,
        surface: const Size(320, 780),
      );
      expect([
        for (final name in axisNames(tester)) name.name,
      ], 'JMMJSN'.split(''));
    });

    /// The narrowest gap between two names the axis draws, once each is
    /// seen inside the strip at a scale within DJ's range.
    double drawnGap(WidgetTester tester, String reason) {
      final names = axisNames(tester);
      final axis = tester.getRect(find.byType(CheckYearAxis));
      for (final name in names) {
        final where = '$reason ${name.name}';
        expect(
          name.box.left,
          greaterThanOrEqualTo(axis.left - 1e-6),
          reason: where,
        );
        expect(
          name.box.right,
          lessThanOrEqualTo(axis.right + 1e-6),
          reason: where,
        );
        expect(
          name.scale,
          inInclusiveRange(CheckMetrics.yearAxisMinScale - 1e-9, 1 + 1e-9),
          reason: where,
        );
      }
      var gap = double.infinity;
      for (var i = 1; i < names.length; i++) {
        gap = math.min(gap, names[i].box.left - names[i - 1].box.right);
      }
      return gap;
    }

    testWidgets('German at 2.0 on 360, a weekly year: the short names scaled '
        'where "Jan" pushed inside the strip would reach "Mär" (N1)', (
      tester,
    ) async {
      await pump(
        tester,
        shown(check()),
        locale: const Locale('de'),
        scale: 2.0,
      );
      final names = axisNames(tester);
      expect(
        [for (final name in names) name.name],
        ['Jan', 'Mär', 'Mai', 'Jul', 'Sep', 'Nov'],
      );
      expect(
        drawnGap(tester, 'de'),
        greaterThanOrEqualTo(ReportMetrics.axisLabelMinGap - 1e-6),
      );
      expect(names.first.scale, lessThan(1));
    });

    testWidgets('a monthly year at English 2.0 on 360: the twelve letters, '
        'the gap kept', (tester) async {
      await pump(
        tester,
        shown(check(period: TargetPeriod.month), year: months),
        scale: 2.0,
      );
      expect([
        for (final name in axisNames(tester)) name.name,
      ], 'JFMAMJJASOND'.split(''));
      expect(
        drawnGap(tester, 'en'),
        greaterThanOrEqualTo(ReportMetrics.axisLabelMinGap - 1e-6),
      );
    });

    for (final language in const ['en', 'de', 'ro']) {
      for (final kind in const [
        TargetPeriod.week,
        TargetPeriod.month,
        TargetPeriod.day,
      ]) {
        testWidgets('$language, a ${kind.name}ly year, at 1.0 to 2.0 on 360 '
            'and 412: no two names closer than the gap where drawn, none '
            'outside the strip', (tester) async {
          for (final scale in const [1.0, 1.3, 1.6, 2.0]) {
            for (final width in const [360.0, 412.0]) {
              await pump(
                tester,
                shown(
                  check(period: kind),
                  year: switch (kind) {
                    TargetPeriod.month => months,
                    TargetPeriod.day => days,
                    _ => weeks,
                  },
                ),
                locale: Locale(language),
                scale: scale,
                surface: Size(width, 780),
              );
              final where = '$language ${kind.name} $scale $width';
              expect(
                drawnGap(tester, where),
                greaterThanOrEqualTo(ReportMetrics.axisLabelMinGap - 1e-6),
                reason: where,
              );
            }
          }
        });
      }
    }

    for (final (start, day, first, count) in [
      // 2026 under a Monday start holds 53 weeks: 29 December 2025 to the
      // week across the next New Year, whose Thursday is 31 December.
      (
        CalendarWeekStart.monday,
        DateTime.utc(2026, 12, 31),
        DateTime.utc(2025, 12, 29),
        CheckMetrics.yearWeekSlots,
      ),
      (
        CalendarWeekStart.saturday,
        DateTime.utc(2026, 12, 9),
        DateTime.utc(2026, 1, 3),
        CheckMetrics.yearWeekSlots - 1,
      ),
    ]) {
      testWidgets('a ${start.name} start, $count weeks: a mark per week, an '
          'axis whose slots rise inside the strip\'s, no name drawn outside '
          'it', (tester) async {
        final periods = [
          for (var i = 0; i < count; i++)
            if (!DateTime.utc(
              first.year,
              first.month,
              first.day + i * DateTime.daysPerWeek,
            ).isAfter(day))
              week(
                first.year,
                first.month,
                first.day + i * DateTime.daysPerWeek,
                CheckPeriodState.kept,
              ),
        ];
        final year = CheckHistoryYear(
          year: 2026,
          periods: [
            ...periods.take(periods.length - 1),
            week(
              periods.last.start.year,
              periods.last.start.month,
              periods.last.start.day,
              CheckPeriodState.open,
              running: true,
            ),
          ],
          kept: periods.length - 1,
          missed: 0,
          excused: 0,
        );
        final state = across(day, year, start);
        final marks = CheckYearMarks.of(state, year, locale: 'en');
        expect(marks.slots, CheckMetrics.yearWeekSlots);
        expect([for (final mark in marks.marks) mark.slot]..sort(), [
          for (var i = 0; i < count; i++) i,
        ]);
        expect(marks.axis, hasLength(DateTime.monthsPerYear));
        for (var i = 0; i < marks.axis.length; i++) {
          expect(marks.axis[i].slot, inInclusiveRange(0, marks.slots - 1));
          if (i > 0) {
            expect(marks.axis[i].slot, greaterThan(marks.axis[i - 1].slot));
          }
        }
        for (final scale in const [1.0, 2.0]) {
          await pump(tester, state, scale: scale);
          expect(
            drawnGap(tester, '${start.name} $scale'),
            greaterThanOrEqualTo(ReportMetrics.axisLabelMinGap - 1e-6),
          );
        }
      });
    }

    for (final (kind, locale, scale, width, names) in [
      (TargetPeriod.week, 'en', 1.0, 360.0, 'J F M A M J J A S O N D'),
      (TargetPeriod.month, 'en', 1.0, 360.0, 'J F M A M J J A S O N D'),
      (
        TargetPeriod.month,
        'en',
        1.0,
        412.0,
        'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec',
      ),
    ]) {
      testWidgets('what it drew before: ${kind.name}, $locale at $scale on '
          '$width', (tester) async {
        await pump(
          tester,
          shown(
            check(period: kind),
            year: kind == TargetPeriod.month ? months : weeks,
          ),
          locale: Locale(locale),
          scale: scale,
          surface: Size(width, 780),
        );
        final drawn = axisNames(tester);
        expect([for (final name in drawn) name.name].join(' '), names);
        for (final name in drawn) {
          expect(name.scale, closeTo(1, 1e-9), reason: name.name);
        }
      });
    }
  });

  group('the period rows', () {
    testWidgets('newest first, the running one in primary, each caption by '
        'its state, the meters by theirs', (tester) async {
      await pump(tester, shown(check()));
      await scrollTo(tester, byId(periodId(2025, 12, 29)));
      final ids = [
        for (final element in find.byType(CalendarCheckPeriodRow).evaluate())
          (element.widget as CalendarCheckPeriodRow).period.start,
      ];
      expect(ids, [for (final p in weeks.periods.reversed) p.start]);
      final scheme = AppTheme.light().colorScheme;
      final now = meterRow(tester, periodId(2026, 12, 7));
      expect(now.labelColor, scheme.primary);
      expect(plain(now.caption!), '3 of 5 · Open');
      expect(meterRow(tester, periodId(2026, 11, 30)).labelColor, isNull);
      expect(
        plain(meterRow(tester, periodId(2026, 11, 23)).caption!),
        '6 of 5 · Kept',
      );
      final missed = meterRow(tester, periodId(2026, 11, 9));
      expect(plain(missed.caption!), '2 of 5 · Missed');
      expect(missed.meterColor, scheme.onSurfaceVariant);
      final leftOut = meterRow(tester, periodId(2026, 11, 16));
      expect(plain(leftOut.caption!), '1 of 5 · Not counted');
      expect(
        leftOut.meterColor!.a,
        closeTo(scheme.primary.a * CheckMetrics.quietMeterAlpha, 1e-6),
      );
      expect(plain(missed.label), 'Nov 9 – 15');
    });

    testWidgets('the seam unwired: the state glyph alone, no button', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pump(tester, shown(check()));
      await scrollTo(tester, byId(periodId(2026, 11, 30)));
      expect(find.byType(FormChevron), findsNothing);
      final data = tester
          .getSemantics(byId(periodId(2026, 11, 30)))
          .getSemanticsData();
      expect(data.flagsCollection.isButton, isFalse);
      expect(
        plain(data.label),
        'from November 30 to December 6: 5 of 5 times, Kept',
      );
      handle.dispose();
    });

    testWidgets('the seam wired: a tap hands its period', (tester) async {
      final opened = <CheckPeriodResult>[];
      await pump(tester, shown(check()), onOpen: opened.add);
      await scrollTo(tester, byId(periodId(2026, 11, 30)));
      await tester.tap(byId(periodId(2026, 11, 30)));
      expect(opened, [weeks.periods[5]]);
    });

    testWidgets('a daily year: a label per month with its tally, built '
        'lazily', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, shown(check(period: TargetPeriod.day), year: days));
      await scrollTo(tester, byId(periodId(2026, 12, 1)));
      // December's nine days: the 3rd, 6th missed, the 9th open.
      final december = find.text(
        FormSectionLabel.capitals(en.calendarCheckKeptCount(6, 8)),
      );
      expect(december, findsOneWidget);
      final built = find
          .byType(CalendarCheckPeriodRow, skipOffstage: false)
          .evaluate()
          .length;
      expect(built, lessThan(40));
      final heading = tester
          .getSemantics(
            find.ancestor(
              of: december,
              matching: find.byType(CheckDetailHeading),
            ),
          )
          .getSemanticsData();
      expect(heading.headingLevel, 3);
      handle.dispose();
    });
  });

  group('exact extents (§3.4)', () {
    // Android's own font-size steps and the 1.6 between them, where the
    // engine lays a caption line out on a whole pixel above its reserve.
    const androidSteps = [1.15, 1.5, 1.6, 1.8];
    for (final (locale, scale) in [
      (const Locale('en'), 1.0),
      (const Locale('en'), 1.3),
      (const Locale('de'), 2.0),
      for (final language in const ['en', 'de', 'ro'])
        for (final step in androidSteps) (Locale(language), step),
    ]) {
      for (final (width, opens) in const [
        (360.0, false),
        (412.0, false),
        (360.0, true),
        (412.0, true),
      ]) {
        testWidgets('${locale.languageCode} at $scale, $width wide, the rows '
            '${opens ? '' : 'un'}wired: the tallest row fills its slot, none '
            'outgrows it, a label is its slot', (tester) async {
          await pump(
            tester,
            shown(check()),
            locale: locale,
            scale: scale,
            surface: Size(width, 780),
            onOpen: opens ? (_) {} : null,
          );
          await scrollTo(tester, byId(periodId(2025, 12, 29)));
          final shells = find.byType(FormRowShell);
          final listed = [
            for (final element
                in find.byType(CalendarCheckPeriodRow).evaluate())
              element.widget as CalendarCheckPeriodRow,
          ];
          final slot = listed.first.height!;
          // The list gives a row its slot and the hairline under it.
          expect(
            tester.getSize(shells.first).height,
            closeTo(slot + RowMetrics.dividerThickness, 1e-6),
          );
          // Every week a label can name — the templates' inside each month
          // and across its end, others inside and across it, and the one
          // across New Year — and the year's own, laid out alone at the
          // group's width at their own heights.
          final candidates = [
            ...listed.map((row) => row.period),
            for (var m = 1; m <= DateTime.monthsPerYear; m++)
              for (final day in const [21, 24, 28, 30])
                week(2026, m, day, CheckPeriodState.kept),
            week(2026, 12, 29, CheckPeriodState.kept),
          ];
          final first = listed.first;
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: locale,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Material(
                child: SingleChildScrollView(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: width - 2 * RowMetrics.groupInset,
                      child: Column(
                        children: [
                          for (final p in candidates)
                            CalendarCheckPeriodRow(
                              period: p,
                              check: first.check,
                              kind: first.kind,
                              labels: first.labels,
                              captionLines: first.captionLines,
                              onTap: opens ? () {} : null,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          final natural = [
            for (final element
                in find.byType(FormMeterRow, skipOffstage: false).evaluate())
              element.size!.height,
          ];
          expect(natural, hasLength(candidates.length));
          expect(natural.reduce((a, b) => a > b ? a : b), closeTo(slot, 1e-6));
        });
      }
    }

    testWidgets('Romanian at 1.6 on 280: a caption on one line under two '
        'reserved fills its slot, to the hairline, and overflows nothing', (
      tester,
    ) async {
      const scale = 1.6;
      await pump(
        tester,
        shown(check()),
        locale: const Locale('ro'),
        scale: scale,
        surface: const Size(280, 780),
      );
      final id = periodId(2026, 11, 16);
      await scrollTo(tester, byId(id));
      final row = tester.widget<CalendarCheckPeriodRow>(
        find.ancestor(
          of: byId(id),
          matching: find.byType(CalendarCheckPeriodRow),
        ),
      );
      // "Nu se numără" is the widest state word: its template takes two
      // lines here, its row's caption one.
      expect(row.captionLines, 2);
      final caption = find.descendant(
        of: find.byType(CalendarCheckPeriodRow),
        matching: find.text(meterRow(tester, id).caption!),
      );
      expect(
        tester.getSize(caption).height,
        lessThanOrEqualTo(
          TextScaler.linear(scale).scale(FormMetrics.captionLineHeight) + 1,
        ),
      );
      final slot = row.height!;
      final shell = tester.getRect(
        find.ancestor(of: byId(id), matching: find.byType(FormRowShell)),
      );
      final meter = tester.getRect(
        find.ancestor(of: byId(id), matching: find.byType(FormMeterRow)),
      );
      expect(shell.height, closeTo(slot + RowMetrics.dividerThickness, 1e-6));
      expect(meter.top, closeTo(shell.top, 1e-6));
      expect(meter.height, closeTo(slot, 1e-6));
      expect(tester.takeException(), isNull);
    });

    for (final (locale, scale, lines) in <(Locale, double, int?)>[
      (const Locale('en'), 1.0, 1),
      (const Locale('de'), 2.0, 2),
      // At Android's steps the label takes one line or two by the locale.
      for (final language in const ['en', 'de', 'ro'])
        for (final step in androidSteps) (Locale(language), step, null),
    ]) {
      testWidgets('a daily year, ${locale.languageCode} at $scale: a month '
          'label fills its slot on ${lines ?? 'one or two'} line(s), its '
          'name never cut', (tester) async {
        await pump(
          tester,
          shown(check(period: TargetPeriod.day), year: days),
          locale: locale,
          scale: scale,
        );
        await scrollTo(tester, byId(periodId(2026, 12, 9)));
        final name = find.text(switch (locale.languageCode) {
          'de' => 'DEZEMBER',
          'ro' => 'DECEMBRIE',
          _ => 'DECEMBER',
        });
        final heading = find.ancestor(
          of: name,
          matching: find.byType(CheckDetailHeading),
        );
        final slot = tester.getRect(
          find.ancestor(of: heading, matching: find.byType(Column)).first,
        );
        final line = tester.getSize(name).height;
        double tall(int lines) =>
            lines * line +
            (lines - 1) * FormMetrics.pairRunSpacing +
            RowMetrics.sectionLabelBottomPadding;
        if (lines == null) {
          // December's tally may fit beside its name where the widest pair
          // takes two lines: it sits on the slot's foot, by its rows.
          expect(
            slot.height,
            anyOf(closeTo(tall(1), 1e-6), closeTo(tall(2), 1e-6)),
          );
          expect(
            tester.getSize(heading).height,
            lessThanOrEqualTo(slot.height + 1e-6),
          );
          expect(tester.getRect(heading).bottom, closeTo(slot.bottom, 1e-6));
        } else {
          expect(tester.getSize(heading).height, closeTo(slot.height, 1e-6));
          expect(tester.getSize(heading).height, closeTo(tall(lines), 1e-6));
        }
        expect(tester.takeException(), isNull);
        expect(
          tester.renderObject<RenderParagraph>(name).didExceedMaxLines,
          isFalse,
        );
      });
    }
  });

  group('a read that lasts (CA)', () {
    Finder dimmed() => find.byWidgetPredicate(
      (w) => w is SliverOpacity && w.opacity == ReportMetrics.refoldOpacity,
    );

    testWidgets('the body dims after the delay but the nav, takes no taps, '
        'and un-dims at once when the read lands', (tester) async {
      final opened = <CheckPeriodResult>[];
      final steps = <int>[];
      await pump(tester, shown(check()), onOpen: opened.add);
      await pump(
        tester,
        shown(check(), reading: true, yearShown: 2025),
        onOpen: opened.add,
        onStepped: steps.add,
      );
      await tester.pump(
        ReportMetrics.refoldDimDelay - const Duration(milliseconds: 1),
      );
      expect(dimmed(), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      expect(dimmed(), findsNWidgets(3));
      expect(
        find.ancestor(
          of: byId(SemanticsIds.checkDetailNavTitle),
          matching: find.byType(SliverOpacity),
        ),
        findsNothing,
      );
      await tester.tap(
        byId(SemanticsIds.checkDetailStrip),
        warnIfMissed: false,
      );
      await tester.tap(byId(periodId(2026, 12, 7)), warnIfMissed: false);
      expect(opened, isEmpty);
      await tester.tap(byId(SemanticsIds.checkDetailNavNext));
      expect(steps, [1]);
      await pump(tester, shown(check()), onOpen: opened.add);
      expect(dimmed(), findsNothing);
      await tester.tap(byId(periodId(2026, 12, 7)));
      expect(opened, hasLength(1));
    });

    testWidgets('past the cue\'s delay the list\'s label says so as a live '
        'region, on its own line; a quick read says nothing', (tester) async {
      final handle = tester.ensureSemantics();
      final reading = FormSectionLabel.capitals(en.calendarCheckReading);
      await pump(tester, shown(check()));
      final label = find.ancestor(
        of: find.text(FormSectionLabel.capitals(en.reportDetailWeeks)),
        matching: find.byType(CheckDetailHeading),
      );
      final before = tester.getRect(label);
      await pump(tester, shown(check(), reading: true));
      await tester.pump(
        CheckMetrics.readingCueDelay - const Duration(milliseconds: 1),
      );
      expect(find.text(reading), findsNothing);
      await pump(tester, shown(check()));
      await tester.pump(CheckMetrics.readingCueDelay);
      expect(find.text(reading), findsNothing);

      await pump(tester, shown(check(), reading: true));
      await tester.pump(CheckMetrics.readingCueDelay);
      expect(find.text(reading), findsOneWidget);
      expect(tester.getRect(label), before);
      final data = tester.getSemantics(label).getSemanticsData();
      expect(data.flagsCollection.isLiveRegion, isTrue);
      expect(data.label, '${en.reportDetailWeeks}, ${en.calendarCheckReading}');
      await pump(tester, shown(check()));
      expect(find.text(reading), findsNothing);
      expect(
        tester
            .getSemantics(label)
            .getSemanticsData()
            .flagsCollection
            .isLiveRegion,
        isFalse,
      );
      handle.dispose();
    });

    testWidgets('a stepped year whose figures are not read moves no row of '
        'Now or So far (BW)', (tester) async {
      final ids = [
        SemanticsIds.checkDetailRule(0),
        SemanticsIds.checkDetailStreak,
        SemanticsIds.checkDetailKept,
        SemanticsIds.checkDetailSince,
        SemanticsIds.checkDetailNavTitle,
        SemanticsIds.checkDetailStrip,
      ];
      await pump(tester, shown(check()));
      final before = [for (final id in ids) tester.getRect(byId(id))];
      await pump(
        tester,
        shown(check(), reading: true, yearShown: 2025, kept: null),
      );
      await tester.pump(CheckMetrics.readingCueDelay);
      expect([for (final id in ids) tester.getRect(byId(id))], before);
      await pump(
        tester,
        shown(check(), yearShown: 2025, year: lateWeeks, kept: null),
      );
      expect([for (final id in ids) tester.getRect(byId(id))], before);
    });

    testWidgets('past the delays the list\'s label keeps its ink while the '
        'strip and the rows dim (DF)', (tester) async {
      await pump(tester, shown(check()));
      await pump(tester, shown(check(), reading: true));
      await tester.pump(ReportMetrics.refoldDimDelay);
      await tester.pump(CheckMetrics.readingCueDelay);
      final cue = find.text(FormSectionLabel.capitals(en.calendarCheckReading));
      expect(cue, findsOneWidget);
      final label = find.ancestor(
        of: cue,
        matching: find.byType(CheckDetailHeading),
      );
      expect(opacityAbove(tester, label), 1);
      expect(
        opacityAbove(tester, byId(SemanticsIds.checkDetailStrip)),
        ReportMetrics.refoldOpacity,
      );
      expect(
        opacityAbove(tester, byId(periodId(2026, 12, 7))),
        ReportMetrics.refoldOpacity,
      );
    });

    for (final brightness in Brightness.values) {
      testWidgets('the reading line reads 4.5 : 1 on the page\'s ground, '
          '${brightness.name}', (tester) async {
        await pump(tester, shown(check()), brightness: brightness);
        await pump(
          tester,
          shown(check(), reading: true),
          brightness: brightness,
        );
        await tester.pump(CheckMetrics.readingCueDelay);
        final ink = tester
            .renderObject<RenderParagraph>(
              find.text(FormSectionLabel.capitals(en.calendarCheckReading)),
            )
            .text
            .style!
            .color!;
        final scheme = brightness == Brightness.light
            ? AppTheme.lightScheme
            : AppTheme.darkScheme;
        expect(contrast(ink, scheme.pageGround), greaterThanOrEqualTo(4.5));
      });
    }

    testWidgets('a shorter year landing keeps the nav under the finger; the '
        'room it keeps drains back to the content\'s end, and a longer year '
        'leaves none (the year review 1)', (tester) async {
      final long = CheckHistoryYear(
        year: 2026,
        periods: [
          for (var i = 0; i < 49; i++)
            week(
              2025,
              12,
              29 + i * DateTime.daysPerWeek,
              CheckPeriodState.kept,
            ),
          running,
        ],
        kept: 49,
        missed: 0,
        excused: 0,
      );
      CheckDetailShown on(
        CheckHistoryYear year,
        int yearShown, {
        bool reading = false,
      }) => shown(
        check(),
        year: year,
        yearShown: yearShown,
        reading: reading,
        allYears: const [2026, 2025, 2024],
      );
      Future<double> endOf(CheckDetailShown state) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await pump(tester, state);
        return scrollOf(tester).maxScrollExtent;
      }

      // Where the oldest row sits once the list is scrolled as far as it
      // goes: the lazy list settles its extent as it builds, so jump until
      // the end stops moving.
      Future<Rect> oldestAtEnd() async {
        var end = double.nan;
        while (scrollOf(tester).maxScrollExtent != end) {
          end = scrollOf(tester).maxScrollExtent;
          scrollOf(tester).jumpTo(end);
          await tester.pump();
        }
        return tester.getRect(byId(periodId(2025, 12, 29)));
      }

      final lateEnd = await endOf(on(lateWeeks, 2025));
      await endOf(on(long, 2026));
      final longEnd = await oldestAtEnd();
      final steps = <int>[];
      final previous = byId(SemanticsIds.checkDetailNavPrevious);
      Future<Rect> landLate() async {
        await pump(tester, on(long, 2026), onStepped: steps.add);
        final position = scrollOf(tester)..jumpTo(0);
        await tester.pump();
        position.jumpTo(tester.getRect(previous).top - 60);
        await tester.pump();
        final at = tester.getRect(previous);
        expect(at.top, closeTo(60, 1e-6));
        await tester.tap(previous);
        await pump(tester, on(long, 2025, reading: true), onStepped: steps.add);
        expect(tester.getRect(previous), at);
        await pump(tester, on(lateWeeks, 2025), onStepped: steps.add);
        expect(tester.getRect(previous), at);
        return at;
      }

      final at = await landLate();
      await tester.tapAt(at.center);
      expect(steps, [-1, -1]);

      await pump(
        tester,
        on(lateWeeks, 2026, reading: true),
        onStepped: steps.add,
      );
      await pump(tester, on(long, 2026), onStepped: steps.add);
      expect(await oldestAtEnd(), longEnd);

      await landLate();
      scrollOf(tester).jumpTo(0);
      await tester.pump();
      expect(scrollOf(tester).maxScrollExtent, closeTo(lateEnd, 1e-6));
    });

    final longYear = CheckHistoryYear(
      year: 2026,
      periods: [
        for (var i = 0; i < 49; i++)
          week(2025, 12, 29 + i * DateTime.daysPerWeek, CheckPeriodState.kept),
        running,
      ],
      kept: 49,
      missed: 0,
      excused: 0,
    );
    final blocked = CheckDetailShown(
      check: check(),
      kind: TargetPeriod.week,
      today: today,
      appearance: const CalendarAppearance(),
      hapticFeedback: false,
      categoriesRevision: 0,
      block: CheckBlock.needsCategory,
    );

    // The blocked body's own end, laid out in a tree of its own.
    Future<double> blockedEnd(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await pump(tester, blocked);
      final end = scrollOf(tester).maxScrollExtent;
      await tester.pumpWidget(const SizedBox.shrink());
      return end;
    }

    void expectBlockOnScreen(WidgetTester tester) {
      final row = tester.getRect(
        find.byType(FormMeterRow, skipOffstage: false),
      );
      expect(row.top, greaterThanOrEqualTo(0));
      expect(row.bottom, lessThanOrEqualTo(780));
    }

    testWidgets('a block landing at the end of a long year keeps no room: '
        'its row is on screen at the body\'s own end', (tester) async {
      final end = await blockedEnd(tester);
      await pump(tester, shown(check(), year: longYear));
      var reached = double.nan;
      while (scrollOf(tester).maxScrollExtent != reached) {
        reached = scrollOf(tester).maxScrollExtent;
        scrollOf(tester).jumpTo(reached);
        await tester.pump();
      }
      await pump(tester, blocked);
      expect(scrollOf(tester).maxScrollExtent, end);
      expectBlockOnScreen(tester);
    });

    testWidgets('room kept after a step to a shorter year is dropped when a '
        'block lands', (tester) async {
      final end = await blockedEnd(tester);
      const years = [2026, 2025, 2024];
      await pump(tester, shown(check(), year: longYear, allYears: years));
      final previous = byId(SemanticsIds.checkDetailNavPrevious);
      scrollOf(tester).jumpTo(tester.getRect(previous).top - 60);
      await tester.pump();
      await pump(
        tester,
        shown(check(), year: lateWeeks, yearShown: 2025, allYears: years),
      );
      expect(tester.getRect(previous).top, closeTo(60, 1e-6));
      await pump(tester, blocked);
      expect(scrollOf(tester).maxScrollExtent, end);
      expectBlockOnScreen(tester);
    });

    testWidgets('room kept after a step to a shorter year is released when '
        'the year goes away to a loading state, and a reading state that '
        'puts the identical year back arms nothing (the review 6d)', (
      tester,
    ) async {
      const years = [2026, 2025, 2024];
      final late = shown(
        check(),
        year: lateWeeks,
        yearShown: 2025,
        allYears: years,
      );
      Future<double> ownEnd(CheckDetailState state) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await pump(tester, state);
        final end = scrollOf(tester).maxScrollExtent;
        await tester.pumpWidget(const SizedBox.shrink());
        return end;
      }

      final loadingEnd = await ownEnd(const CheckDetailLoading());
      final lateEnd = await ownEnd(late);
      EndSlackSliver slack() =>
          tester.widget(find.byType(EndSlackSliver, skipOffstage: false));

      await pump(tester, shown(check(), year: longYear, allYears: years));
      final previous = byId(SemanticsIds.checkDetailNavPrevious);
      scrollOf(tester).jumpTo(tester.getRect(previous).top - 60);
      await tester.pump();
      await pump(tester, late);
      expect(tester.getRect(previous).top, closeTo(60, 1e-6));
      expect(scrollOf(tester).maxScrollExtent, greaterThan(lateEnd));

      final releases = slack().releases;
      await pump(tester, const CheckDetailLoading());
      expect(slack().releases, releases + 1);
      expect(scrollOf(tester).maxScrollExtent, closeTo(loadingEnd, 1e-6));

      await pump(tester, late);
      expect(scrollOf(tester).maxScrollExtent, closeTo(lateEnd, 1e-6));
      final arms = slack().arms;
      await pump(
        tester,
        shown(
          check(),
          year: lateWeeks,
          yearShown: 2025,
          allYears: years,
          reading: true,
        ),
      );
      expect(slack().arms, arms);
      expect(slack().releases, releases + 1);
      expect(scrollOf(tester).maxScrollExtent, closeTo(lateEnd, 1e-6));
    });

    // The lazy list estimates its extent past what it has built: a shorter
    // year landing under a scroll deep in a long one must not let that
    // estimate move the offset or the nav (the review's finding 2).
    for (final (where, offset, keep) in const [
      ('in the middle of', 1500.0, 40),
      ('at the estimated end of', null, 46),
    ]) {
      testWidgets('scrolled $where a long year, a shorter year of $keep weeks '
          'lands: the offset is kept and the nav does not move', (
        tester,
      ) async {
        const years = [2026, 2025, 2024];
        final shorter = CheckHistoryYear(
          year: 2025,
          periods: [
            for (var i = 0; i < keep; i++)
              week(
                2024,
                12,
                30 + i * DateTime.daysPerWeek,
                CheckPeriodState.kept,
              ),
          ],
          kept: keep,
          missed: 0,
          excused: 0,
        );
        await pump(tester, shown(check(), year: longYear, allYears: years));
        final position = scrollOf(tester);
        final previous = byId(SemanticsIds.checkDetailNavPrevious);
        final navAtTop = tester.getRect(previous).top;
        position.jumpTo(offset ?? position.maxScrollExtent);
        await tester.pump();
        final before = position.pixels;
        await pump(
          tester,
          shown(check(), year: shorter, yearShown: 2025, allYears: years),
        );
        expect(position.pixels, closeTo(before, 1e-6));
        position.jumpTo(0);
        await tester.pump();
        expect(tester.getRect(previous).top, closeTo(navAtTop, 1e-6));
      });
    }
  });

  group('states that draw no year', () {
    testWidgets('blocked or not started: no nav, no strip, no rows', (
      tester,
    ) async {
      await pump(
        tester,
        CheckDetailShown(
          check: check(),
          kind: TargetPeriod.week,
          today: today,
          appearance: const CalendarAppearance(),
          hapticFeedback: false,
          categoriesRevision: 0,
          block: CheckBlock.needsCategory,
        ),
      );
      expect(byId(SemanticsIds.checkDetailNavTitle), findsNothing);
      expect(byId(SemanticsIds.checkDetailStrip), findsNothing);
      await pump(
        tester,
        CheckDetailShown(
          check: check(),
          kind: TargetPeriod.week,
          today: today,
          appearance: const CalendarAppearance(),
          hapticFeedback: false,
          categoriesRevision: 0,
          since: DateTime.utc(2026, 12, 14),
        ),
      );
      expect(byId(SemanticsIds.checkDetailNavTitle), findsNothing);
      expect(byId(SemanticsIds.checkDetailStrip), findsNothing);
      expect(find.byType(CalendarCheckPeriodRow), findsNothing);
    });
  });

  group('locales and access', () {
    for (final brightness in Brightness.values) {
      testWidgets('guidelines, ${brightness.name}', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(tester, shown(check()), brightness: brightness);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        handle.dispose();
      });
    }

    testWidgets('tap targets with the rows wired to open', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(
        tester,
        shown(check()),
        onOpen: (_) {},
        onStepped: (_) {},
        onHome: () {},
      );
      await scrollTo(tester, byId(periodId(2026, 11, 9)));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('Romanian at 2.0 on 360: its words, no overflow through the '
        'year', (tester) async {
      await pump(
        tester,
        shown(check()),
        locale: const Locale('ro'),
        scale: 2.0,
      );
      final row = meterRow(tester, SemanticsIds.checkDetailStrip);
      expect(plain(row.label), 'Respectat 4 din 6 săptămâni');
      expect(plain(row.caption!), '1 ratată · 1 nu se numără');
      expect(
        find.text(FormSectionLabel.capitals('Săptămâni'), skipOffstage: false),
        findsOneWidget,
      );
      await scrollTo(tester, byId(periodId(2025, 12, 29)));
      expect(
        plain(meterRow(tester, periodId(2026, 11, 9)).caption!),
        '2 din 5 · Ratat',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('German at 2.0 on 360: no overflow through the year', (
      tester,
    ) async {
      await pump(
        tester,
        shown(check()),
        locale: const Locale('de'),
        scale: 2.0,
      );
      await scrollTo(tester, byId(periodId(2025, 12, 29)));
      expect(tester.takeException(), isNull);
    });
  });

  group('a custom shape (T6)', () {
    // Two-week blocks from the week of 5 January 2026: the one of 7
    // December holds today, the 25th of the year; the next, to 3 January,
    // is still this year's by its middle day.
    final twoWeeks = CalendarCheck(
      id: 'c',
      every: 2,
      startDay: DateTime.utc(2026, 1, 5),
      rules: const [rule],
      createdAt: DateTime.utc(2025),
    );

    CheckPeriodResult block(
      DateTime start,
      CheckPeriodState state, {
      bool running = false,
    }) => CheckPeriodResult(
      start: start,
      end: DateTime.utc(start.year, start.month, start.day + 13),
      state: state,
      running: running,
      rules: [
        CheckRuleResult(
          rule: rule,
          value: 3,
          target: rule.target,
          state: CheckRuleState.open,
        ),
      ],
      fraction: 0.6,
    );

    CheckHistoryYear yearOf(List<CheckPeriodResult> periods) =>
        CheckHistoryYear(
          year: 2026,
          periods: periods,
          kept: 1,
          missed: 1,
          excused: 0,
        );

    final late2026 = yearOf([
      block(DateTime.utc(2026, 11, 9), CheckPeriodState.kept),
      block(DateTime.utc(2026, 11, 23), CheckPeriodState.missed),
      block(DateTime.utc(2026, 12, 7), CheckPeriodState.open, running: true),
    ]);
    final early2026 = yearOf([
      block(DateTime.utc(2026, 1, 5), CheckPeriodState.kept),
      block(DateTime.utc(2026, 1, 19), CheckPeriodState.missed),
      block(DateTime.utc(2026, 12, 7), CheckPeriodState.open, running: true),
    ]);

    CheckDetailShown state(CheckHistoryYear year) => CheckDetailShown(
      check: twoWeeks,
      kind: twoWeeks.shape,
      judged: twoWeeks,
      today: today,
      appearance: const CalendarAppearance(),
      hapticFeedback: false,
      categoriesRevision: 0,
      now: year.periods.last,
      since: DateTime.utc(2026, 1, 5),
      complete: true,
      allYears: const [2026],
      yearShown: 2026,
      year: year,
    );

    test('marks: one per period on its own slot of the year\'s listing, '
        'oldest first, the periods to come after it, under the weekly '
        "strip's month axis", () {
      final marks = CheckYearMarks.of(state(late2026), late2026, locale: 'en');
      // The most two-week periods a year lists, so 2026's 26 nearly fill it.
      expect(marks.slots, 27);
      // A month at the first period whose middle day — its Sunday — it holds.
      expect(marks.axis.map((a) => (a.slot, a.short)), [
        (0, 'Jan'),
        (2, 'Feb'),
        (4, 'Mar'),
        (6, 'Apr'),
        (8, 'May'),
        (11, 'Jun'),
        (13, 'Jul'),
        (15, 'Aug'),
        (17, 'Sep'),
        (19, 'Oct'),
        (21, 'Nov'),
        (24, 'Dec'),
      ]);
      expect(marks.toCome, 1);
      expect(
        {for (final m in marks.marks) m.slot: m.kind},
        {
          22: CheckMarkKind.kept,
          23: CheckMarkKind.missed,
          24: CheckMark.kindOf(late2026.periods.last),
          25: CheckMarkKind.future,
        },
      );
    });

    test('marks follow the read\'s check, not a newer copy counted from '
        'another day', () {
      final moved = state(
        late2026,
      ).copyWith(check: twoWeeks.copyWith(startDay: DateTime.utc(2026, 1, 12)));
      expect(
        CheckYearMarks.of(
          moved,
          late2026,
          locale: 'en',
        ).marks.map((m) => m.slot),
        containsAll([22, 23, 24]),
      );
    });

    for (final (locale, scale) in const [
      (Locale('en'), 1.0),
      (Locale('de'), 2.0),
      (Locale('ro'), 2.0),
    ]) {
      testWidgets('${locale.languageCode} at $scale: rows by period, headed '
          'Periods, one height from the templates whatever ranges they '
          'show; the strip row stands as tall as a weekly check\'s', (
        tester,
      ) async {
        Future<double> stripHeight(CheckDetailState state) async {
          await pump(tester, state, locale: locale, scale: scale);
          await scrollTo(tester, byId(SemanticsIds.checkDetailStrip));
          expect(
            find.descendant(
              of: find.byType(CalendarCheckYearStripRow),
              matching: find.byType(CheckYearAxis),
            ),
            findsOneWidget,
          );
          return tester.getSize(find.byType(CalendarCheckYearStripRow)).height;
        }

        expect(
          await stripHeight(state(late2026)),
          await stripHeight(shown(check())),
        );
        final slots = <double>{};
        for (final year in [late2026, early2026]) {
          await pump(tester, state(year), locale: locale, scale: scale);
          expect(tester.takeException(), isNull);
          final labels = labelsOf(
            AppLocalizations.of(tester.element(find.byType(Scaffold)))!,
          );
          await scrollTo(tester, byId(SemanticsIds.checkDetailStrip));
          final heading = find.text(
            FormSectionLabel.capitals(labels.periodsHeading),
          );
          await scrollTo(tester, heading);
          expect(heading, findsOneWidget);
          final strip = tester.widget<CalendarCheckYearStripRow>(
            find.byType(CalendarCheckYearStripRow),
          );
          expect(strip.marks.slots, 27);
          final start = year.periods.first.start;
          await scrollTo(tester, byId(SemanticsIds.checkDetailPeriod(start)));
          final row = tester.widget<CalendarCheckPeriodRow>(
            find.byWidgetPredicate(
              (w) => w is CalendarCheckPeriodRow && w.period.start == start,
            ),
          );
          expect(
            meterRow(tester, SemanticsIds.checkDetailPeriod(start)).label,
            labels.periodLabel(row.period, twoWeeks.shape),
          );
          for (final element
              in find.byType(CalendarCheckPeriodRow).evaluate()) {
            slots.add((element.widget as CalendarCheckPeriodRow).height!);
          }
        }
        expect(slots, hasLength(1));
      });
    }
  });

  group('a custom shape: the axis line and the start (FX)', () {
    CheckPeriodResult closed(DateTime start, DateTime end) => CheckPeriodResult(
      start: start,
      end: end,
      state: CheckPeriodState.kept,
      running: false,
      rules: [
        CheckRuleResult(
          rule: rule,
          value: 5,
          target: rule.target,
          state: CheckRuleState.satisfied,
        ),
      ],
      fraction: 1,
    );

    CheckDetailShown stateOf(
      CalendarCheck of,
      CheckHistoryYear year, {
      required DateTime today,
      required DateTime since,
      CheckPeriodResult? now,
      List<int> allYears = const [2026],
    }) => CheckDetailShown(
      check: of,
      kind: of.shape,
      judged: of,
      today: today,
      appearance: const CalendarAppearance(),
      hapticFeedback: false,
      categoriesRevision: 0,
      now: now,
      since: since,
      complete: true,
      allYears: allYears,
      yearShown: year.year,
      year: year,
    );

    testWidgets('every 40 weeks: a year that names no month keeps the axis '
        "line, as tall as the year beside's", (tester) async {
      // The running period, May 4, 2026 to Feb 7, 2027, is listed under
      // 2027, where today is; the one before has its middle day in 2025 and
      // the one after in 2027, so 2026 lists no period and names no month.
      final start = DateTime.utc(2026, 5, 4);
      final forty = CalendarCheck(
        id: 'c',
        every: 40,
        start: CheckStart.date,
        startDay: start,
        rules: const [rule],
        createdAt: DateTime.utc(2026, 5, 4),
      );
      final today = DateTime.utc(2027, 1, 10);
      final runs = CheckPeriodResult(
        start: start,
        end: DateTime.utc(2027, 2, 7),
        state: CheckPeriodState.open,
        running: true,
        rules: [
          CheckRuleResult(
            rule: rule,
            value: 3,
            target: rule.target,
            state: CheckRuleState.open,
          ),
        ],
        fraction: 0.6,
      );
      CheckDetailShown yearState(int year, List<CheckPeriodResult> periods) =>
          stateOf(
            forty,
            CheckHistoryYear(
              year: year,
              periods: periods,
              kept: 0,
              missed: 0,
              excused: 0,
            ),
            today: today,
            since: start,
            now: runs,
            allYears: const [2027, 2026],
          );

      final in2026 = yearState(2026, const []);
      expect(
        CheckYearMarks.of(in2026, in2026.year!, locale: 'en').axis,
        isEmpty,
      );
      final heights = <double>[];
      for (final state in [
        yearState(2027, [runs]),
        in2026,
      ]) {
        await pump(tester, state);
        await scrollTo(tester, byId(SemanticsIds.checkDetailStrip));
        expect(
          find.descendant(
            of: find.byType(CalendarCheckYearStripRow),
            matching: find.byType(CheckYearAxis),
          ),
          findsOneWidget,
        );
        heights.add(
          tester.getSize(find.byType(CalendarCheckYearStripRow)).height,
        );
      }
      expect(heights[1], heights[0]);
    });

    test('every 6 days from Jan 30: January is before the start, as the '
        "service's month shares say — the first period counts in February", () {
      final since = DateTime.utc(2026, 1, 30);
      final sixDays = CalendarCheck(
        id: 'c',
        period: TargetPeriod.day,
        every: 6,
        start: CheckStart.date,
        startDay: since,
        rules: const [rule],
        createdAt: since,
      );
      final state = stateOf(
        sixDays,
        CheckHistoryYear(
          year: 2026,
          periods: [closed(since, DateTime.utc(2026, 2, 4))],
          kept: 1,
          missed: 0,
          excused: 0,
        ),
        today: today,
        since: since,
      );
      final marks = CheckYearMarks.of(state, state.year!, locale: 'en');
      final slots = [for (final m in marks.marks) m.slot];
      expect(slots, isNot(contains(DateTime.january - 1)));
      expect(slots.first, DateTime.february - 1);
      final february = marks.marks.first;
      expect(february.kind, CheckMarkKind.share);
    });
  });

  group('a check ended in August, on its year (§11.3.3)', () {
    final since = DateTime.utc(2026, 3, 1);
    final until = DateTime.utc(2026, 8, 14);

    CheckPeriodResult closed(DateTime start, DateTime end) => CheckPeriodResult(
      start: start,
      end: end,
      state: CheckPeriodState.kept,
      running: false,
      rules: [
        CheckRuleResult(
          rule: rule,
          value: 5,
          target: rule.target,
          state: CheckRuleState.satisfied,
        ),
      ],
      fraction: 1,
    );

    CheckDetailShown endedState(
      CalendarCheck of,
      List<CheckPeriodResult> in2026, {
      DateTime? lastPeriodEnd,
    }) {
      final year = CheckHistoryYear(
        year: 2026,
        periods: in2026,
        kept: in2026.length,
        missed: 0,
        excused: 0,
      );
      return CheckDetailShown(
        check: of,
        kind: of.shape,
        judged: of,
        today: today,
        appearance: const CalendarAppearance(),
        hapticFeedback: false,
        categoriesRevision: 0,
        since: since,
        complete: true,
        allYears: const [2026],
        yearShown: 2026,
        year: year,
        until: lastPeriodEnd ?? until,
        ended: true,
      );
    }

    for (final (name, every, periods) in [
      (
        'daily',
        1,
        [
          closed(DateTime.utc(2026, 3, 5), DateTime.utc(2026, 3, 5)),
          closed(until, until),
        ],
      ),
      (
        'every 3 days',
        3,
        [
          closed(since, DateTime.utc(2026, 3, 3)),
          closed(DateTime.utc(2026, 8, 10), DateTime.utc(2026, 8, 12)),
        ],
      ),
    ]) {
      test('$name: no mark on a month after its end, a share on the month '
          'holding its last day', () {
        final of = CalendarCheck(
          id: 'ended',
          period: TargetPeriod.day,
          every: every,
          rules: const [rule],
          start: CheckStart.date,
          startDay: since,
          endDay: until,
          createdAt: DateTime.utc(2026),
        );
        final state = endedState(of, periods);
        final marks = CheckYearMarks.of(state, state.year!, locale: 'en');
        expect([for (final m in marks.marks) m.slot], [2, 3, 4, 5, 6, 7]);
        expect(marks.marks.last.kind, CheckMarkKind.share);
        expect(marks.toCome, 0);
      });

      test('$name, ended on 5 December: the month holding today is no '
          'longer running on the 9th', () {
        final lastDay = DateTime.utc(2026, 12, 5);
        final of = CalendarCheck(
          id: 'ended',
          period: TargetPeriod.day,
          every: every,
          rules: const [rule],
          start: CheckStart.date,
          startDay: since,
          endDay: lastDay,
          createdAt: DateTime.utc(2026),
        );
        final state = endedState(of, [
          closed(DateTime.utc(2026, 12, 3), lastDay),
        ], lastPeriodEnd: lastDay);
        final marks = CheckYearMarks.of(state, state.year!, locale: 'en');
        final december = marks.marks.singleWhere(
          (m) => m.slot == DateTime.december - 1,
        );
        expect(december.kind, CheckMarkKind.share);
        expect(december.running, isFalse);
      });
    }
  });
}
