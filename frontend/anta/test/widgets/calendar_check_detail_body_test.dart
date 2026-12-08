import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar_checks/calendar_check_detail_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/l10n/app_localizations_ro.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/widgets/calendar_check_detail_body.dart';
import 'package:anta/widgets/event_avatar.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';

/// A check's page's body (`docs/calendar-checks-specs/pages.md` §3.1–§3.3,
/// §5, §7.2; the record's §4.9): what each state of the bloc draws, the Now
/// group rule by rule with both forms of the period sheet's seam, So far
/// whose figures land without moving a row, the heights at every scale,
/// and the spoken nodes. States are built by hand here; the page's suite
/// drives the real bloc.
void main() {
  final en = AppLocalizationsEn();
  final de = AppLocalizationsDe();
  final ro = AppLocalizationsRo();

  final today = DateTime.utc(2026, 12, 9); // a Wednesday
  final weekStart = DateTime.utc(2026, 12, 7);
  final weekEnd = DateTime.utc(2026, 12, 13);
  const gym = CalendarCategory(
    id: 'gym',
    name: 'Gym',
    colorValue: 0xFF3366CC,
    iconKey: 'fitness_center',
    sortOrder: 0,
    isBuiltIn: false,
  );
  // Two more, so a rule can name two categories and a "+1".
  const strength = CalendarCategory(
    id: 'strength',
    name: 'Krafttraining im Studio',
    colorValue: 0xFF884400,
    iconKey: 'fitness_center',
    sortOrder: 1,
    isBuiltIn: false,
  );
  const swim = CalendarCategory(
    id: 'swim',
    name: 'Schwimmen',
    colorValue: 0xFF006688,
    iconKey: 'fitness_center',
    sortOrder: 2,
    isBuiltIn: false,
  );

  setUpAll(() async {
    await initializeDateFormatting();
    await loadGoldenFonts();
  });

  setUp(() => CalendarCategories.updateCache(const [gym, strength, swim]));

  final labelsBy = <String, CheckLabels>{};
  CheckLabels labelsOf(AppLocalizations l10n) => labelsBy.putIfAbsent(
    l10n.localeName,
    () => CheckLabels(l10n, categories: const [gym, strength, swim]),
  );

  CalendarCheck check({
    List<CheckRule> rules = const [
      CheckRule(categoryIds: {'gym'}, target: 5),
    ],
    bool enabled = true,
    TargetPeriod period = TargetPeriod.week,
  }) => CalendarCheck(
    id: 'c',
    period: period,
    rules: rules,
    enabled: enabled,
    createdAt: DateTime.utc(2026),
  );

  CheckRuleResult result(
    CheckRule rule, {
    num? value = 3,
    CheckRuleState state = CheckRuleState.open,
    num? planned,
    bool behind = false,
  }) => CheckRuleResult(
    rule: rule,
    value: value,
    target: rule.target,
    planned: planned,
    state: state,
    behind: behind,
  );

  CheckPeriodResult running(
    List<CheckRuleResult> rules, {
    CheckPeriodState state = CheckPeriodState.open,
    CheckHint hint = CheckHint.none,
  }) => CheckPeriodResult(
    start: weekStart,
    end: weekEnd,
    state: state,
    running: true,
    hint: hint,
    rules: rules,
    fraction: rules.first.fraction,
  );

  CheckDetailShown shown(
    CalendarCheck of, {
    CheckPeriodResult? now,
    bool noNow = false,
    CheckBlock? block,
    DateTime? since,
    bool noSince = false,
    int streak = 4,
    int? bestStreak,
    int? kept,
    int? decided,
    double? shareKept,
    TargetPeriod? kind,
  }) => CheckDetailShown(
    check: of,
    kind: kind ?? of.period,
    today: today,
    appearance: const CalendarAppearance(),
    hapticFeedback: false,
    categoriesRevision: 0,
    block: block,
    now: block != null || noNow
        ? null
        : now ?? running([result(of.rules.first)]),
    since: block != null || noSince ? null : since ?? DateTime.utc(2026, 3, 2),
    streak: streak,
    bestStreak: bestStreak,
    kept: kept,
    decided: decided,
    shareKept: shareKept,
  );

  /// The body alone on a page, as the page lays it out.
  Future<void> pump(
    WidgetTester tester,
    CheckDetailState state, {
    Locale locale = const Locale('en'),
    double scale = 1.0,
    Size surface = const Size(360, 780),
    Brightness brightness = Brightness.light,
    void Function(CheckPeriodResult period)? onOpen,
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

  /// [text] with its no-break spaces plain, as a reader takes it.
  String plain(String text) => text.replaceAll(' ', ' ');

  /// The `Text` drawing [words], whichever binds its row gave back to fit
  /// its line (EA).
  Finder drawnText(String words) => find.byWidgetPredicate(
    (w) => w is Text && w.data != null && plain(w.data!) == plain(words),
  );

  /// A caption as read, its no-break spaces plain.
  String captionOf(WidgetTester tester, String id) =>
      meterRow(tester, id).caption!.replaceAll(' ', ' ');

  double heightOf(WidgetTester tester, String id) => tester
      .getSize(
        find.byWidgetPredicate((w) => w is FormMeterRow && w.identifier == id),
      )
      .height;

  Finder heading(String text) => find.text(FormSectionLabel.capitals(text));

  group('what each state draws', () {
    testWidgets('loading: empty until the delay, then the reading line as a '
        'live region; gone once the state lands', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, const CheckDetailLoading());
      await tester.pump(
        CheckMetrics.readingCueDelay - const Duration(milliseconds: 1),
      );
      expect(find.text(en.calendarCheckReading), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text(en.calendarCheckReading), findsOneWidget);
      expect(
        tester
            .getSemantics(find.text(en.calendarCheckReading))
            .getSemanticsData()
            .flagsCollection
            .isLiveRegion,
        isTrue,
      );
      await pump(tester, shown(check()));
      expect(find.text(en.calendarCheckReading), findsNothing);
      handle.dispose();
    });

    testWidgets('loading: a state that lands inside the delay never shows '
        'the reading line', (tester) async {
      await pump(tester, const CheckDetailLoading());
      await tester.pump(const Duration(milliseconds: 200));
      await pump(tester, shown(check()));
      await tester.pump(CheckMetrics.readingCueDelay * 2);
      expect(find.text(en.calendarCheckReading), findsNothing);
      // A Shown state draws no cue whatever the timer did, so the proof is
      // a Loading after it: the cue is armed afresh, not set by the first
      // Loading's timer, which landing must have cancelled.
      await pump(tester, const CheckDetailLoading());
      expect(find.text(en.calendarCheckReading), findsNothing);
      await tester.pump(CheckMetrics.readingCueDelay);
      expect(find.text(en.calendarCheckReading), findsOneWidget);
    });

    for (final (block, icon, word) in [
      (
        CheckBlock.needsCategory,
        Icons.link_off_rounded,
        en.calendarCheckNeedsCategory,
      ),
      (
        CheckBlock.unreadable,
        Icons.system_update_alt_rounded,
        en.calendarCheckNewerVersion,
      ),
      (
        CheckBlock.pattern,
        Icons.warning_amber_rounded,
        en.calendarCheckPatternInvalid,
      ),
      (
        CheckBlock.slowPattern,
        Icons.warning_amber_rounded,
        en.calendarCheckPatternRanOut,
      ),
    ]) {
      testWidgets('blocked (${block.name}): one row, its glyph and words, and '
          'nothing else', (tester) async {
        await pump(tester, shown(check(), block: block));
        expect(find.byType(FormMeterRow), findsOneWidget);
        expect(find.text(word), findsOneWidget);
        expect(find.byIcon(icon), findsOneWidget);
        final glyph = tester.widget<Icon>(find.byIcon(icon));
        final scheme = AppTheme.light().colorScheme;
        expect(
          glyph.color,
          block == CheckBlock.needsCategory ||
                  block == CheckBlock.pattern ||
                  block == CheckBlock.slowPattern
              ? scheme.error
              : scheme.onSurfaceVariant,
        );
        expect(heading(en.calendarCheckSoFar), findsNothing);
        expect(byId(SemanticsIds.checkDetailRule(0)), findsNothing);
      });
    }

    testWidgets('not started: from when it counts, and nothing else', (
      tester,
    ) async {
      await pump(
        tester,
        shown(check(), noNow: true, since: DateTime.utc(2027, 1, 4)),
      );
      expect(find.byType(FormMeterRow), findsOneWidget);
      expect(find.text(en.calendarCheckCountsFrom), findsOneWidget);
      expect(
        meterRow(tester, SemanticsIds.checkDetailSince).caption,
        DateFormat.yMMMMd('en').format(DateTime.utc(2027, 1, 4)),
      );
      expect(heading(en.calendarCheckSoFar), findsNothing);
    });

    testWidgets('not started, from a first event still to come', (
      tester,
    ) async {
      await pump(tester, shown(check(), noNow: true, noSince: true));
      expect(
        meterRow(tester, SemanticsIds.checkDetailSince).caption,
        en.calendarCheckStartFirstEvent,
      );
      expect(heading(en.calendarCheckSoFar), findsNothing);
    });
  });

  group('Now', () {
    const rule = CheckRule(categoryIds: {'gym'}, target: 5);
    final rules = [
      rule,
      const CheckRule(target: 3),
      const CheckRule(
        categoryIds: {'gym'},
        measure: CheckMeasure.missed,
        comparison: CheckComparison.atMost,
        target: 1,
      ),
      const CheckRule(
        categoryIds: {'gym'},
        measure: CheckMeasure.days,
        target: 2,
      ),
    ];

    testWidgets('one rule: the period\'s name with the state word, the '
        'category\'s avatar, the sentence and the caption', (tester) async {
      await pump(tester, shown(check()));
      expect(heading(en.overviewPeriodThisWeek), findsOneWidget);
      expect(
        find.text(FormSectionLabel.capitals(en.calendarCheckStateOpen)),
        findsOneWidget,
      );
      expect(byId(SemanticsIds.checkDetailRule(0)), findsOneWidget);
      expect(byId(SemanticsIds.checkDetailRule(1)), findsNothing);
      expect(find.byType(EventAvatar), findsOneWidget);
      expect(
        tester.widget<EventAvatar>(find.byType(EventAvatar)).color,
        gym.color,
      );
      expect(
        meterRow(tester, SemanticsIds.checkDetailRule(0)).label,
        labelsOf(en).sentence(rule),
      );
      expect(
        captionOf(tester, SemanticsIds.checkDetailRule(0)),
        '3 of 5 · 2 more by Sunday',
      );
      expect(meterRow(tester, SemanticsIds.checkDetailRule(0)).fraction, 0.6);
    });

    testWidgets('four rules: one row each, in order, "Every category" on '
        'its glyph', (tester) async {
      final of = check(rules: rules);
      await pump(
        tester,
        shown(of, now: running([for (final r in rules) result(r, value: 1)])),
      );
      for (var i = 0; i < 4; i++) {
        expect(
          meterRow(tester, SemanticsIds.checkDetailRule(i)).label,
          labelsOf(en).sentence(rules[i]),
        );
      }
      expect(find.byType(EventAvatar), findsNWidgets(3));
      expect(find.byIcon(Icons.category_rounded), findsOneWidget);
      final top = [
        for (var i = 0; i < 4; i++)
          tester.getTopLeft(byId(SemanticsIds.checkDetailRule(i))).dy,
      ];
      expect(top, orderedEquals([...top]..sort()));
    });

    for (final (name, now, word) in [
      ('open', running([result(rule)]), en.calendarCheckStateOpen),
      (
        'on course',
        running([result(rule, planned: 4)], hint: CheckHint.onCourse),
        en.calendarCheckStateOnCourse,
      ),
      (
        'behind',
        running([result(rule, value: 1, behind: true)], hint: CheckHint.behind),
        en.calendarCheckStateBehind,
      ),
      (
        'kept',
        running([
          result(rule, value: 5, state: CheckRuleState.secured),
        ], state: CheckPeriodState.kept),
        en.calendarCheckStateKept,
      ),
      (
        'missed',
        running([
          result(rule, value: 0, state: CheckRuleState.lost),
        ], state: CheckPeriodState.missed),
        en.reportGoalMissed,
      ),
      (
        'not counted',
        running([result(rule)], state: CheckPeriodState.excused),
        en.calendarCheckStateNotCounted,
      ),
    ]) {
      testWidgets('the state word: $name', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(tester, shown(check(), now: now));
        expect(find.text(FormSectionLabel.capitals(word)), findsOneWidget);
        final data = tester
            .getSemantics(heading(en.overviewPeriodThisWeek))
            .getSemanticsData();
        expect(data.label, '${en.overviewPeriodThisWeek}, $word');
        expect(data.headingLevel, 2);
        handle.dispose();
      });
    }

    testWidgets('the caption per rule: open, secured, lost, on course, '
        'behind', (tester) async {
      const limit = CheckRule(
        categoryIds: {'gym'},
        measure: CheckMeasure.missed,
        comparison: CheckComparison.atMost,
        target: 1,
      );
      final of = check(rules: [rule, rule, limit, rule, rule]);
      // Five rules exceed the limit of four; the body draws what it is
      // handed, so the five forms share one frame.
      await pump(
        tester,
        shown(
          of,
          now: running([
            result(rule),
            result(rule, value: 5, state: CheckRuleState.secured),
            result(limit, value: 2, state: CheckRuleState.lost),
            result(rule, value: 1, planned: 4),
            result(rule, value: 1, behind: true),
          ]),
        ),
      );
      expect(
        [
          for (var i = 0; i < 5; i++)
            captionOf(tester, SemanticsIds.checkDetailRule(i)),
        ],
        [
          '3 of 5 · 2 more by Sunday',
          '5 of 5 · done for the week',
          '2 · limit 1 · Missed',
          '1 of 5 · On course',
          '1 of 5 · Behind',
        ],
      );
      final scheme = AppTheme.light().colorScheme;
      expect(
        meterRow(tester, SemanticsIds.checkDetailRule(2)).meterColor,
        scheme.onSurfaceVariant,
      );
      expect(
        meterRow(tester, SemanticsIds.checkDetailRule(1)).meterColor,
        scheme.primary,
      );
    });

    testWidgets('a rule kept already says its count, past the target too, '
        'and is sized over that form (CC)', (tester) async {
      final handle = tester.ensureSemantics();
      const three = CheckRule(categoryIds: {'gym'}, target: 3);
      await pump(
        tester,
        shown(
          check(rules: const [three]),
          now: running([
            result(three, value: 5, state: CheckRuleState.secured),
          ], state: CheckPeriodState.kept),
        ),
      );
      expect(
        captionOf(tester, SemanticsIds.checkDetailRule(0)),
        '5 of 3 · done for the week',
      );
      final label = tester
          .getSemantics(byId(SemanticsIds.checkDetailRule(0)))
          .getSemanticsData()
          .label;
      expect(
        plain(label),
        '${plain(labelsOf(en).sentence(three))}: 5 of 3 times, done for the '
        'week, ${en.calendarCheckStateKept}',
      );
      expect(
        labelsOf(en)
            .ruleResultTemplates(
              three,
              TargetPeriod.week,
              today: today,
              running: true,
            )
            .map(plain),
        contains('88 of 3 · done for the week'),
      );
      handle.dispose();
    });

    testWidgets('paused: the word is PAUSED, the fills dim, the captions '
        'keep full ink', (tester) async {
      await pump(tester, shown(check(enabled: false)));
      expect(
        find.text(FormSectionLabel.capitals(en.calendarCheckStatePaused)),
        findsOneWidget,
      );
      final row = meterRow(tester, SemanticsIds.checkDetailRule(0));
      final primary = AppTheme.light().colorScheme.primary;
      expect(
        row.meterColor!.a,
        closeTo(primary.a * CheckMetrics.quietMeterAlpha, 1e-6),
      );
      expect(row.labelColor, isNull);
      expect(
        captionOf(tester, SemanticsIds.checkDetailRule(0)),
        '3 of 5 · 2 more by Sunday',
      );
      // The caption is drawn in its own role at full alpha, under no
      // Opacity: dimmed by parts, the fill alone.
      final caption = find.descendant(
        of: byId(SemanticsIds.checkDetailRule(0)),
        matching: find.text(row.caption!),
      );
      expect(
        tester.renderObject<RenderParagraph>(caption).text.style!.color,
        AppTheme.light().colorScheme.onSurfaceVariant,
      );
      expect(
        find.ancestor(of: caption, matching: find.byType(Opacity)),
        findsNothing,
      );
    });

    testWidgets('a running period left out: the fills take the quiet '
        'colour (BN)', (tester) async {
      await pump(
        tester,
        shown(
          check(),
          now: running([result(rule)], state: CheckPeriodState.excused),
        ),
      );
      final primary = AppTheme.light().colorScheme.primary;
      expect(
        meterRow(tester, SemanticsIds.checkDetailRule(0)).meterColor,
        primary.withValues(alpha: primary.a * CheckMetrics.quietMeterAlpha),
      );
    });

    testWidgets('the seam unwired: the state glyph alone, no button, no '
        'chevron', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, shown(check()));
      expect(find.byType(FormChevron), findsNothing);
      final data = tester
          .getSemantics(byId(SemanticsIds.checkDetailRule(0)))
          .getSemanticsData();
      expect(data.flagsCollection.isButton, isFalse);
      expect(data.hint, isEmpty);
      expect(
        find.descendant(
          of: byId(SemanticsIds.checkDetailRule(0)),
          matching: find.byIcon(Icons.radio_button_unchecked_rounded),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the seam wired: the chevron, a button, and a tap hands the '
        'running period', (tester) async {
      final handle = tester.ensureSemantics();
      final now = running([result(rule)]);
      final opened = <CheckPeriodResult>[];
      await pump(tester, shown(check(), now: now), onOpen: opened.add);
      expect(find.byType(FormChevron), findsOneWidget);
      final data = tester
          .getSemantics(byId(SemanticsIds.checkDetailRule(0)))
          .getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      await tester.tap(byId(SemanticsIds.checkDetailRule(0)));
      expect(opened, [now]);
      handle.dispose();
    });

    testWidgets('a rule row speaks its sentence, its progress and its '
        'state', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, shown(check()));
      final label = tester
          .getSemantics(byId(SemanticsIds.checkDetailRule(0)))
          .getSemanticsData()
          .label
          .replaceAll(' ', ' ');
      expect(
        label,
        '${plain(labelsOf(en).sentence(rule))}: 3 of 5 times, 2 more by '
        'Sunday, ${en.calendarCheckStateOpen}',
      );
      handle.dispose();
    });
  });

  group('So far', () {
    testWidgets('the streak alone, then with the best part: one height', (
      tester,
    ) async {
      await pump(tester, shown(check()));
      expect(captionOf(tester, SemanticsIds.checkDetailStreak), '4 weeks');
      final before = heightOf(tester, SemanticsIds.checkDetailStreak);
      await pump(tester, shown(check(), bestStreak: 11));
      expect(
        captionOf(tester, SemanticsIds.checkDetailStreak),
        '4 weeks · best 11',
      );
      expect(heightOf(tester, SemanticsIds.checkDetailStreak), before);
      await pump(tester, shown(check(), streak: 0, bestStreak: 0));
      expect(captionOf(tester, SemanticsIds.checkDetailStreak), '0 weeks');
    });

    testWidgets('kept: blank until read, then filled: one height', (
      tester,
    ) async {
      await pump(tester, shown(check()));
      expect(captionOf(tester, SemanticsIds.checkDetailKept), isEmpty);
      final before = heightOf(tester, SemanticsIds.checkDetailKept);
      await pump(
        tester,
        shown(check(), kept: 31, decided: 40, shareKept: 31 / 40),
      );
      expect(
        captionOf(tester, SemanticsIds.checkDetailKept),
        '31 of 40 weeks · 78 %',
      );
      expect(heightOf(tester, SemanticsIds.checkDetailKept), before);
    });

    testWidgets('kept: nothing decided yet says the running period is '
        'open; zero of three is a figure', (tester) async {
      await pump(tester, shown(check(), kept: 0, decided: 0));
      expect(captionOf(tester, SemanticsIds.checkDetailKept), 'This week open');
      await pump(tester, shown(check(), kept: 0, decided: 3, shareKept: 0));
      expect(
        captionOf(tester, SemanticsIds.checkDetailKept),
        '0 of 3 weeks · 0 %',
      );
    });

    testWidgets('kept: nothing decided under a running period left out or a '
        'paused check says "Not counted", as the heading does', (tester) async {
      await pump(
        tester,
        shown(
          check(),
          now: running([
            result(check().rules.first),
          ], state: CheckPeriodState.excused),
          kept: 0,
          decided: 0,
        ),
      );
      expect(
        captionOf(tester, SemanticsIds.checkDetailKept),
        en.calendarCheckStateNotCounted,
      );
      await pump(tester, shown(check(enabled: false), kept: 0, decided: 0));
      expect(
        captionOf(tester, SemanticsIds.checkDetailKept),
        en.calendarCheckStateNotCounted,
      );
    });

    testWidgets('German at 2.0: the best part arriving and the kept figures '
        'landing move no row', (tester) async {
      Future<List<double>> heights(CheckDetailShown state) async {
        await pump(tester, state, locale: const Locale('de'), scale: 2.0);
        return [
          for (final id in [
            SemanticsIds.checkDetailStreak,
            SemanticsIds.checkDetailKept,
            SemanticsIds.checkDetailSince,
          ])
            tester.getTopLeft(byId(id)).dy,
          heightOf(tester, SemanticsIds.checkDetailSince),
        ];
      }

      final before = await heights(shown(check(), streak: 4));
      final after = await heights(
        shown(
          check(),
          streak: 4,
          bestStreak: 11,
          kept: 31,
          decided: 40,
          shareKept: 31 / 40,
        ),
      );
      expect(after, before);
    });

    testWidgets('since: the first period\'s start, written long', (
      tester,
    ) async {
      await pump(tester, shown(check()));
      expect(
        meterRow(tester, SemanticsIds.checkDetailSince).caption,
        DateFormat.yMMMMd('en').format(DateTime.utc(2026, 3, 2)),
      );
    });

    testWidgets('the label is a level-2 heading', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, shown(check()));
      final data = tester
          .getSemantics(heading(en.calendarCheckSoFar))
          .getSemanticsData();
      expect(data.label, en.calendarCheckSoFar);
      expect(data.headingLevel, 2);
      handle.dispose();
    });
  });

  // The spec's rule rows read 66 / 103 / 144–180: at 1.3 the row takes two
  // caption lines (its widest template, "3 of 5 · one more by Wednesday",
  // wraps there) and measures 100.8, 2.2 under the spec's 103, which
  // counted a taller label line; at 2.0 it is the spec's upper bound. A
  // read row is 130 at 2.0 where its widest template takes two lines and
  // 94 where it keeps one — the English streak ("888 weeks · best 888"),
  // the date in both — sized by its templates, as the spec's 130 is. The
  // German rule row is 220 at 2.0: "Gym · mindestens 5 Mal" takes three
  // lines there, which the label's old two-line cap cut (T2).
  group('heights (§3.2, §3.3 at 360 × 780)', () {
    for (final (locale, scale, rule, streak, kept, since) in [
      (const Locale('en'), 1.0, 66.0, 62.0, 62.0, 62.0),
      (const Locale('en'), 1.3, 100.8, 67.4, 67.4, 67.4),
      (const Locale('en'), 2.0, 180.0, 94.0, 130.0, 94.0),
      (const Locale('de'), 2.0, 220.0, 130.0, 130.0, 94.0),
    ]) {
      testWidgets('${locale.languageCode} at $scale', (tester) async {
        await pump(
          tester,
          shown(
            check(),
            kept: 31,
            decided: 40,
            shareKept: 0.78,
            bestStreak: 11,
          ),
          locale: locale,
          scale: scale,
        );
        expect(
          heightOf(tester, SemanticsIds.checkDetailRule(0)),
          moreOrLessEquals(rule, epsilon: 1),
        );
        for (final (id, height) in [
          (SemanticsIds.checkDetailStreak, streak),
          (SemanticsIds.checkDetailKept, kept),
          (SemanticsIds.checkDetailSince, since),
        ]) {
          expect(
            heightOf(tester, id),
            moreOrLessEquals(height, epsilon: 1),
            reason: id,
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('after an edit to the period, before its read (T11)', () {
    testWidgets('the old figures keep the old period\'s words: the heading, '
        'the rule\'s "by …", So far\'s units', (tester) async {
      await pump(
        tester,
        shown(check(period: TargetPeriod.month), kind: TargetPeriod.week),
      );
      expect(heading(en.overviewPeriodThisWeek), findsOneWidget);
      expect(heading(en.overviewPeriodThisMonth), findsNothing);
      expect(
        captionOf(tester, SemanticsIds.checkDetailRule(0)),
        '3 of 5 · 2 more by Sunday',
      );
      expect(captionOf(tester, SemanticsIds.checkDetailStreak), '4 weeks');
    });
  });

  group('a rule\'s sentence is never cut (T2)', () {
    // Two categories and a "+1", a number read from a label, a filter: as
    // long as a sentence gets but for the user's own words' length.
    const long = CheckRule(
      categoryIds: {'gym', 'strength', 'swim'},
      measure: CheckMeasure.number,
      number: CheckNumber(key: 'Gewicht', use: CheckNumberUse.timesAtLeast),
      target: 5,
      contains: 'Beine und Rücken, schwer',
    );
    const short = CheckRule(categoryIds: {'gym'}, target: 5);

    Finder sentence(int i, CheckRule rule) => find.descendant(
      of: byId(SemanticsIds.checkDetailRule(i)),
      matching: drawnText(labelsOf(de).sentence(rule)),
    );

    testWidgets('German at 2.0 on 360 × 780: the shortest and the longest '
        'draw whole', (tester) async {
      final of = check(rules: const [short, long]);
      await pump(
        tester,
        shown(of, now: running([for (final r in of.rules) result(r)])),
        locale: const Locale('de'),
        scale: 2.0,
      );
      expect(tester.takeException(), isNull);
      expect(plain(labelsOf(de).sentence(short)), 'Gym · mindestens 5 Mal');
      for (final (i, rule) in [(0, short), (1, long)]) {
        final paragraph = tester.renderObject<RenderParagraph>(
          sentence(i, rule),
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: 'rule $i');
      }
      final lines = tester
          .renderObject<RenderParagraph>(sentence(1, long))
          .getBoxesForSelection(
            TextSelection(
              baseOffset: 0,
              extentOffset: labelsOf(de).sentence(long).length,
            ),
          )
          .map((box) => box.top)
          .toSet()
          .length;
      expect(lines, greaterThan(2), reason: 'a sentence past the old cap');
    });

    testWidgets('one rule\'s row is one height across its states, its meter '
        'where the caption\'s reserve leaves it', (tester) async {
      final of = check(rules: const [long]);
      final heights = <String, double>{};
      final meters = <String, double>{};
      for (final (name, now) in [
        ('open', running([result(long)])),
        (
          'on course',
          running([result(long, planned: 4)], hint: CheckHint.onCourse),
        ),
        ('behind', running([result(long, value: 1, behind: true)])),
        (
          'kept',
          running([
            result(long, value: 5, state: CheckRuleState.secured),
          ], state: CheckPeriodState.kept),
        ),
        (
          'missed',
          running([
            result(long, value: 0, state: CheckRuleState.lost),
          ], state: CheckPeriodState.missed),
        ),
        (
          'not counted',
          running([result(long)], state: CheckPeriodState.excused),
        ),
      ]) {
        await pump(
          tester,
          shown(of, now: now),
          locale: const Locale('de'),
          scale: 2.0,
        );
        final row = byId(SemanticsIds.checkDetailRule(0));
        heights[name] = tester.getSize(row).height;
        // The meter is the primitive's own private box: found by its type's
        // name, its top measured from the row's.
        final meter = find.descendant(
          of: row,
          matching: find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_FormMeter',
          ),
        );
        meters[name] = tester.getTopLeft(meter).dy - tester.getTopLeft(row).dy;
      }
      expect(heights.values.toSet(), hasLength(1), reason: '$heights');
      expect(meters.values.toSet(), hasLength(1), reason: '$meters');
    });
  });

  group('the Now heading reserves its lines (look review 3)', () {
    double headingHeight(WidgetTester tester, String name) =>
        tester.getSize(find.bySemanticsLabel(RegExp('^$name, '))).height;

    testWidgets('German at 2.0, a monthly check: one height whatever word '
        'it shows', (tester) async {
      final handle = tester.ensureSemantics();
      final monthly = check(period: TargetPeriod.month);
      final rule = monthly.rules.single;
      final month = (
        start: DateTime.utc(2026, 12),
        end: DateTime.utc(2026, 12, 31),
      );
      CheckPeriodResult inMonth(CheckPeriodState state) => CheckPeriodResult(
        start: month.start,
        end: month.end,
        state: state,
        running: true,
        rules: [result(rule)],
        fraction: 0.6,
      );
      final heights = <String, double>{};
      for (final (word, state) in [
        (
          de.calendarCheckStateOpen,
          shown(monthly, now: inMonth(CheckPeriodState.open)),
        ),
        (
          de.calendarCheckStateNotCounted,
          shown(monthly, now: inMonth(CheckPeriodState.excused)),
        ),
        (
          de.calendarCheckStatePaused,
          shown(
            check(period: TargetPeriod.month, enabled: false),
            now: inMonth(CheckPeriodState.open),
          ),
        ),
        (
          de.calendarCheckStateKept,
          shown(monthly, now: inMonth(CheckPeriodState.kept)),
        ),
        (
          de.reportGoalMissed,
          shown(monthly, now: inMonth(CheckPeriodState.missed)),
        ),
      ]) {
        await pump(tester, state, locale: const Locale('de'), scale: 2.0);
        expect(find.text(FormSectionLabel.capitals(word)), findsOneWidget);
        heights[word] = headingHeight(tester, de.overviewPeriodThisMonth);
      }
      expect(heights.values.toSet(), hasLength(1), reason: '$heights');
      handle.dispose();
    });

    testWidgets('German at 2.0, across a width change (360 ↔ 412): the kept '
        'height follows the width, as a fresh body measures it', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final state = shown(
        check(period: TargetPeriod.month),
        now: running([
          result(check().rules.single),
        ], state: CheckPeriodState.excused),
      );
      Future<double> at(double width) async {
        await pump(
          tester,
          state,
          locale: const Locale('de'),
          scale: 2.0,
          surface: Size(width, 780),
        );
        return headingHeight(tester, de.overviewPeriodThisMonth);
      }

      final narrow = await at(360);
      final wide = await at(412);
      final back = await at(360);
      await tester.pumpWidget(const SizedBox.shrink());
      final fresh = await at(412);
      expect(wide, isNot(narrow), reason: 'one line at 412, two at 360');
      expect(wide, fresh);
      expect(back, narrow);
      handle.dispose();
    });

    // One line is the label's 14 dp line scaled, over its 6 dp foot: 20 at
    // 1.0, 34 at 2.0; German's two at 2.0 are 62.
    for (final (scale, height) in [(1.0, 20.0), (2.0, 34.0)]) {
      testWidgets('English at $scale stays one line', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(
          tester,
          shown(
            check(period: TargetPeriod.month),
            now: running([
              result(check().rules.single),
            ], state: CheckPeriodState.excused),
          ),
          scale: scale,
        );
        expect(
          headingHeight(tester, en.overviewPeriodThisMonth),
          moreOrLessEquals(height, epsilon: 0.01),
        );
        handle.dispose();
      });
    }
  });

  group('locales and access', () {
    for (final (locale, l10n) in [
      (const Locale('de'), de),
      (const Locale('ro'), ro),
    ]) {
      testWidgets('${locale.languageCode}: its words', (tester) async {
        await pump(
          tester,
          shown(
            check(),
            kept: 31,
            decided: 40,
            shareKept: 0.78,
            bestStreak: 11,
          ),
          locale: locale,
        );
        expect(heading(l10n.calendarCheckSoFar), findsOneWidget);
        expect(heading(l10n.overviewPeriodThisWeek), findsOneWidget);
        expect(find.text(l10n.calendarCheckStreak), findsOneWidget);
        expect(
          meterRow(tester, SemanticsIds.checkDetailKept).caption,
          labelsOf(l10n).keptValue(
            kept: 31,
            decided: 40,
            share: 0.78,
            period: TargetPeriod.week,
            open: true,
          ),
        );
      });
    }

    testWidgets('German at 2.0 on 360 × 780: no overflow, four rules', (
      tester,
    ) async {
      const long = CheckRule(
        categoryIds: {'gym'},
        measure: CheckMeasure.hours,
        target: 12.5,
      );
      final of = check(rules: const [long, long, long, long]);
      await pump(
        tester,
        shown(of, now: running([for (final r in of.rules) result(r)])),
        locale: const Locale('de'),
        scale: 2.0,
      );
      expect(tester.takeException(), isNull);
      for (var i = 0; i < of.rules.length; i++) {
        final sentence = find.descendant(
          of: byId(SemanticsIds.checkDetailRule(i)),
          matching: drawnText(labelsOf(de).sentence(long)),
        );
        expect(
          tester.renderObject<RenderParagraph>(sentence).didExceedMaxLines,
          isFalse,
          reason: 'rule $i',
        );
      }
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(byId(SemanticsIds.checkDetailSince), findsOneWidget);
    });

    for (final brightness in Brightness.values) {
      testWidgets('guidelines, ${brightness.name}', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(
          tester,
          shown(check(), kept: 31, decided: 40, shareKept: 0.78),
          brightness: brightness,
          onOpen: (_) {},
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }
  });
}
