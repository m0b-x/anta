import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar_checks/calendar_check_detail_bloc.dart';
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
import 'package:anta/widgets/form_rows.dart';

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

  /// Every day of 2026 up to today, each kept but every third missed.
  final days = CheckHistoryYear(
    year: 2026,
    periods: [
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
    ],
    kept: 0,
    missed: 0,
    excused: 0,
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
    allYears: const [2026, 2025],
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
    for (final (locale, scale) in const [
      (Locale('en'), 1.0),
      (Locale('en'), 1.3),
      (Locale('de'), 2.0),
    ]) {
      for (final width in const [360.0, 412.0]) {
        testWidgets('${locale.languageCode} at $scale, $width wide: the '
            'tallest row fills its slot, none outgrows it, a label is its '
            'slot', (tester) async {
          await pump(
            tester,
            shown(check()),
            locale: locale,
            scale: scale,
            surface: Size(width, 780),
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
          // Every week a label can name — inside each month and across
          // its end — and the year's own, laid out alone at the group's
          // width at their own heights.
          final candidates = [
            ...listed.map((row) => row.period),
            for (var m = 1; m <= DateTime.monthsPerYear; m++)
              for (final day in const [21, 28])
                week(2026, m, day, CheckPeriodState.kept),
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

    for (final (locale, scale, lines) in const [
      (Locale('en'), 1.0, 1),
      (Locale('de'), 2.0, 2),
    ]) {
      testWidgets('a daily year, ${locale.languageCode} at $scale: a month '
          'label fills its slot on $lines line(s), its name never cut', (
        tester,
      ) async {
        await pump(
          tester,
          shown(check(period: TargetPeriod.day), year: days),
          locale: locale,
          scale: scale,
        );
        await scrollTo(tester, byId(periodId(2026, 12, 9)));
        final name = find.text(
          locale.languageCode == 'en' ? 'DECEMBER' : 'DEZEMBER',
        );
        final heading = find.ancestor(
          of: name,
          matching: find.byType(CheckDetailHeading),
        );
        final slot = find.ancestor(of: heading, matching: find.byType(Column));
        final line = tester.getSize(name).height;
        expect(
          tester.getSize(heading).height,
          closeTo(tester.getSize(slot.first).height, 1e-6),
        );
        expect(
          tester.getSize(heading).height,
          closeTo(
            lines * line +
                (lines - 1) * FormMetrics.pairRunSpacing +
                RowMetrics.sectionLabelBottomPadding,
            1e-6,
          ),
        );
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
      expect(dimmed(), findsNWidgets(2));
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
    });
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
}
