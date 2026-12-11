import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/utils/calendar_check_periods.dart';
import 'package:anta/widgets/calendar_check_list_row.dart';
import 'package:anta/widgets/calendar_check_strip.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/report_category_group.dart'
    show reportCaptionLines, reportCaptionStyleOf;

import '../goldens/support/golden_fonts.dart';

/// A check's row on the Checks page (`docs/calendar-checks-specs/pages.md`
/// §2.4, §5, §7.2): each state's glyph and colour role, the meter and the
/// strip, paused by parts, a caption whose value never moves the row, the
/// wired and the unwired row, and its one spoken node.
void main() {
  setUpAll(initializeDateFormatting);
  final en = AppLocalizationsEn();
  final labels = CheckLabels(en, categories: const []);
  final light = AppTheme.light().colorScheme;

  final today = DateTime.utc(2026, 12, 9); // a Wednesday
  final week = CheckTimeframe.holding(
    CheckScale.week,
    today,
    weekStart: DateTime.monday,
  );
  final year = CheckTimeframe.holding(
    CheckScale.year,
    today,
    weekStart: DateTime.monday,
  );

  CalendarCheck check({
    String id = 'w',
    TargetPeriod period = TargetPeriod.week,
    bool enabled = true,
    bool readable = true,
  }) => CalendarCheck(
    id: id,
    period: period,
    rules: readable ? const [CheckRule(target: 5)] : const [],
    enabled: enabled,
    isReadable: readable,
    createdAt: DateTime.utc(2026),
  );

  CheckPeriodResult period(
    CalendarCheck of, {
    CheckPeriodState state = CheckPeriodState.open,
    bool running = true,
    CheckHint hint = CheckHint.none,
    num value = 3,
    DateTime? start,
  }) {
    final from = start ?? week.start;
    final end = of.period == TargetPeriod.day ? from : week.end;
    return CheckPeriodResult(
      start: from,
      end: end,
      state: state,
      running: running,
      hint: hint,
      rules: [
        CheckRuleResult(
          rule: of.rules.first,
          value: value,
          target: 5,
          state: switch (state) {
            CheckPeriodState.kept => CheckRuleState.satisfied,
            CheckPeriodState.missed => CheckRuleState.unsatisfied,
            _ => CheckRuleState.open,
          },
        ),
      ],
      fraction: value / 5,
    );
  }

  CheckSummary summary(
    CalendarCheck of, {
    CheckPeriodState state = CheckPeriodState.open,
    bool running = true,
    CheckHint hint = CheckHint.none,
    num value = 3,
    CheckBlock? block,
  }) {
    if (block != null) return CheckSummary(check: of, block: block);
    final only = period(
      of,
      state: state,
      running: running,
      hint: hint,
      value: value,
    );
    return CheckSummary(
      check: of,
      since: week.start,
      periods: [only],
      focus: only,
      kept: state == CheckPeriodState.kept ? 1 : 0,
      missed: state == CheckPeriodState.missed ? 1 : 0,
      open: state == CheckPeriodState.open ? 1 : 0,
    );
  }

  Future<void> pump(
    WidgetTester tester,
    CheckSummary of, {
    CheckTimeframe? timeframe,
    VoidCallback? onOpen,
    bool opensEditor = false,
    int captionLines = 1,
    ThemeData? theme,
    DateTime? on,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 328,
              child: FormRowShell(
                first: true,
                last: true,
                child: CalendarCheckListRow(
                  summary: of,
                  timeframe: timeframe ?? week,
                  today: on ?? today,
                  weekStart: DateTime.monday,
                  labels: labels,
                  captionLines: captionLines,
                  onOpen: onOpen,
                  opensEditor: opensEditor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Finder row() => find.byType(CalendarCheckListRow);
  FormMeterRow meter(WidgetTester tester) => tester.widget<FormMeterRow>(
    find.descendant(of: row(), matching: find.byType(FormMeterRow)),
  );
  Icon? glyph(WidgetTester tester) {
    final found = find.descendant(
      of: find.byType(FormTrailingGlyph),
      matching: find.byType(Icon),
    );
    return found.evaluate().isEmpty ? null : tester.widget<Icon>(found);
  }

  group('states', () {
    final weekly = check();
    for (final (name, of, icon, color) in [
      (
        'kept',
        summary(weekly, state: CheckPeriodState.kept, value: 5),
        Icons.check_circle_rounded,
        light.primary,
      ),
      (
        'missed',
        summary(weekly, state: CheckPeriodState.missed, running: false),
        Icons.error_outline_rounded,
        light.onSurface,
      ),
      (
        'open',
        summary(weekly),
        Icons.radio_button_unchecked_rounded,
        light.onSurfaceVariant,
      ),
      (
        'on course',
        summary(weekly, hint: CheckHint.onCourse),
        Icons.timelapse_rounded,
        light.onSurfaceVariant,
      ),
      (
        'behind',
        summary(weekly, hint: CheckHint.behind),
        Icons.hourglass_bottom_rounded,
        light.onSurfaceVariant,
      ),
      (
        'not counted',
        summary(weekly, state: CheckPeriodState.excused, running: false),
        Icons.remove_circle_outline_rounded,
        light.onSurfaceVariant,
      ),
      (
        'paused',
        summary(check(enabled: false)),
        Icons.pause_circle_outline_rounded,
        light.onSurfaceVariant,
      ),
      (
        'needs a category',
        summary(weekly, block: CheckBlock.needsCategory),
        Icons.link_off_rounded,
        light.error,
      ),
      (
        'a pattern that cannot be read',
        summary(weekly, block: CheckBlock.pattern),
        Icons.warning_amber_rounded,
        light.error,
      ),
      (
        'a pattern that takes too long',
        summary(weekly, block: CheckBlock.slowPattern),
        Icons.warning_amber_rounded,
        light.error,
      ),
      (
        'made by a newer version',
        summary(check(readable: false), block: CheckBlock.unreadable),
        Icons.system_update_alt_rounded,
        light.onSurfaceVariant,
      ),
    ]) {
      testWidgets('$name: its glyph in its colour role, its words', (
        tester,
      ) async {
        await pump(tester, of);
        final drawn = glyph(tester)!;
        expect(drawn.icon, icon);
        expect(drawn.color, color);
        expect(meter(tester).caption, labels.caption(of, week, today: today));
        expect(meter(tester).label, labels.displayName(of.check));
      });
    }

    testWidgets('a timeframe before the check began wears no glyph and says '
        'when it counts from', (tester) async {
      final daily = check(period: TargetPeriod.day);
      final before = CheckSummary(check: daily, since: today);
      await pump(tester, before);
      expect(glyph(tester), isNull);
      expect(meter(tester).caption, labels.caption(before, week, today: today));
      expect(meter(tester).caption, startsWith('Counts from Dec'));
      expect(
        tester
            .widget<CalendarCheckStrip>(find.byType(CalendarCheckStrip))
            .marks,
        isEmpty,
        reason: 'the strip\'s slots blank',
      );
    });
  });

  group('the meter', () {
    testWidgets('form 1: the period\'s fill in primary; a missed period\'s '
        'in onSurfaceVariant', (tester) async {
      final weekly = check();
      await pump(tester, summary(weekly, value: 2));
      expect(meter(tester).fraction, closeTo(0.4, 1e-9));
      expect(meter(tester).meterColor, light.primary);
      expect(meter(tester).chart, isNull);

      await pump(
        tester,
        summary(weekly, state: CheckPeriodState.missed, running: false),
      );
      expect(meter(tester).meterColor, light.onSurfaceVariant);
    });

    testWidgets('a period not counted wears a paused check\'s fill, dimmed '
        'once when the check is paused too; the name keeps full ink', (
      tester,
    ) async {
      final quiet = light.primary.withValues(
        alpha: light.primary.a * CheckMetrics.quietMeterAlpha,
      );
      for (final (enabled, state, fill) in [
        (true, CheckPeriodState.kept, light.primary),
        (true, CheckPeriodState.missed, light.onSurfaceVariant),
        (true, CheckPeriodState.excused, quiet),
        (false, CheckPeriodState.open, quiet),
        (false, CheckPeriodState.excused, quiet),
      ]) {
        await pump(
          tester,
          summary(check(enabled: enabled), state: state, running: false),
        );
        expect(meter(tester).meterColor, fill, reason: '$enabled $state');
        if (enabled) expect(meter(tester).labelColor, isNull);
      }
    });

    test('a quiet fill keeps 3 : 1 against its track in both themes, and '
        'reads lighter than a full one', () {
      double ratio(Color a, Color b) {
        final la = a.computeLuminance(), lb = b.computeLuminance();
        return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
      }

      for (final scheme in [AppTheme.lightScheme, AppTheme.darkScheme]) {
        final track = scheme.rowDivider;
        for (final fill in [scheme.primary, scheme.onSurfaceVariant]) {
          final quiet = Color.alphaBlend(
            fill.withValues(alpha: fill.a * CheckMetrics.quietMeterAlpha),
            track,
          );
          final reason = '${scheme.brightness.name} $fill';
          expect(ratio(quiet, track), greaterThanOrEqualTo(3), reason: reason);
          expect(
            ratio(quiet, track),
            lessThan(ratio(fill, track)),
            reason: reason,
          );
        }
      }
    });

    testWidgets('a newer version\'s row is form 1 on a bare track, even in '
        'a group of strips', (tester) async {
      final unreadable = CalendarCheck(
        id: 'n',
        period: TargetPeriod.day,
        isReadable: false,
        createdAt: DateTime.utc(2026),
      );
      await pump(
        tester,
        CheckSummary(check: unreadable, block: CheckBlock.unreadable),
      );
      expect(meter(tester).fraction, 0);
      expect(find.byType(CalendarCheckStrip), findsNothing);
    });

    testWidgets('forms 2 and 3: a strip of the scale\'s fixed slots, no '
        'meter', (tester) async {
      final daily = check(id: 'd', period: TargetPeriod.day);
      await pump(
        tester,
        CheckSummary(
          check: daily,
          since: week.start,
          periods: [
            period(daily, state: CheckPeriodState.kept, running: false),
            period(daily, start: today, state: CheckPeriodState.open),
          ],
          focus: period(daily, start: today),
          kept: 1,
          open: 1,
        ),
      );
      final strip = tester.widget<CalendarCheckStrip>(
        find.byType(CalendarCheckStrip),
      );
      expect(meter(tester).fraction, isNull);
      expect(strip.slots, DateTime.daysPerWeek);
      expect(strip.marks, const [
        CheckMark(0, CheckMarkKind.kept),
        CheckMark(2, CheckMarkKind.running),
      ]);
      expect(strip.dimmed, isFalse);

      await pump(
        tester,
        CheckSummary(check: check(), since: year.start, monthShares: const []),
        timeframe: year,
      );
      expect(
        tester
            .widget<CalendarCheckStrip>(find.byType(CalendarCheckStrip))
            .slots,
        DateTime.monthsPerYear,
      );
    });
  });

  group('paused', () {
    testWidgets('dimmed by parts — the name and the fill — never by an '
        'Opacity, the caption and the glyph at full ink', (tester) async {
      final paused = check(enabled: false);
      await pump(tester, summary(paused, value: 2));
      final drawn = meter(tester);
      expect(
        drawn.labelColor,
        light.onSurface.withValues(
          alpha: light.onSurface.a * FormMetrics.switchedOffTextAlpha,
        ),
      );
      expect(
        drawn.meterColor,
        light.primary.withValues(
          alpha: light.primary.a * CheckMetrics.quietMeterAlpha,
        ),
      );
      expect(
        find.descendant(of: row(), matching: find.byType(Opacity)),
        findsNothing,
      );
      expect(glyph(tester)!.color, light.onSurfaceVariant);
      final caption = tester.widget<Text>(
        find.descendant(of: row(), matching: find.text(drawn.caption!)),
      );
      expect(caption.style?.color, light.onSurfaceVariant);
    });

    testWidgets('a paused strip is dimmed', (tester) async {
      final daily = check(id: 'd', period: TargetPeriod.day, enabled: false);
      final kept = period(daily, state: CheckPeriodState.kept, running: false);
      await pump(
        tester,
        CheckSummary(
          check: daily,
          since: week.start,
          periods: [kept],
          focus: kept,
          kept: 1,
        ),
      );
      expect(
        tester
            .widget<CalendarCheckStrip>(find.byType(CalendarCheckStrip))
            .dimmed,
        isTrue,
      );
      expect(
        find.descendant(of: row(), matching: find.byType(Opacity)),
        findsNothing,
      );
    });
  });

  testWidgets('a caption that changes value keeps the row\'s height', (
    tester,
  ) async {
    final weekly = check();
    await pump(tester, summary(weekly, value: 1), captionLines: 2);
    final before = tester.getSize(row()).height;
    final first = meter(tester).caption;
    await pump(tester, summary(weekly, value: 4), captionLines: 2);
    expect(meter(tester).caption, isNot(first));
    expect(tester.getSize(row()).height, before);
  });

  group('wired and unwired', () {
    testWidgets('unwired: no chevron, no hint, not a button — one node with '
        'its spoken label and id', (tester) async {
      final handle = tester.ensureSemantics();
      final of = summary(check());
      await pump(tester, of);
      expect(find.byType(FormChevron), findsNothing);
      final node = tester.getSemantics(
        find.bySemanticsIdentifier(SemanticsIds.checksRow('w')),
      );
      final data = node.getSemanticsData();
      expect(data.label, labels.spoken(of, week, today: today));
      expect(data.flagsCollection.isButton, isFalse);
      expect(data.hint, isEmpty);
      expect(node.childrenCount, 0, reason: 'one node');
      handle.dispose();
    });

    testWidgets('wired: the chevron after the glyph, a button with "Opens '
        'details", and a tap opens', (tester) async {
      final handle = tester.ensureSemantics();
      var opened = 0;
      await pump(tester, summary(check()), onOpen: () => opened++);
      expect(find.byType(FormChevron), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(FormChevron)).dx,
        greaterThan(tester.getTopLeft(find.byType(FormTrailingGlyph)).dx),
      );
      final data = tester
          .getSemantics(find.bySemanticsIdentifier(SemanticsIds.checksRow('w')))
          .getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hint, en.reportDetailOpensHint);
      await tester.tap(row());
      expect(opened, 1);
      handle.dispose();
    });

    testWidgets('a row that opens the editor says so', (tester) async {
      final handle = tester.ensureSemantics();
      final of = summary(check(), block: CheckBlock.needsCategory);
      expect(CalendarCheckListRow.editsOnOpen(of), isTrue);
      await pump(
        tester,
        of,
        onOpen: () {},
        opensEditor: CalendarCheckListRow.editsOnOpen(of),
      );
      expect(
        tester
            .getSemantics(
              find.bySemanticsIdentifier(SemanticsIds.checksRow('w')),
            )
            .getSemanticsData()
            .hint,
        en.calendarCheckOpensEditorHint,
      );
      handle.dispose();
    });
  });

  test('which rows open the editor', () {
    final weekly = check();
    for (final (block, edits) in [
      (null, false),
      (CheckBlock.needsCategory, true),
      (CheckBlock.pattern, true),
      (CheckBlock.slowPattern, true),
      (CheckBlock.unreadable, false),
    ]) {
      expect(
        CalendarCheckListRow.editsOnOpen(
          CheckSummary(check: weekly, block: block),
        ),
        edits,
        reason: '$block',
      );
    }
  });

  testWidgets('the name wraps the same with and without a state glyph: the '
      'label-end slot always exists', (tester) async {
    final past = week.stepped(-1);
    CalendarCheck named(String name) => CalendarCheck(
      id: 'd',
      name: name,
      period: TargetPeriod.day,
      rules: const [CheckRule(target: 1)],
      createdAt: DateTime.utc(2026),
    );
    CheckSummary running(CalendarCheck of) {
      final open = period(of, start: today);
      return CheckSummary(
        check: of,
        since: DateTime.utc(2026),
        periods: [open],
        focus: open,
        open: 1,
      );
    }

    CheckSummary pastWeek(CalendarCheck of) {
      final days = [
        for (var i = 0; i < DateTime.daysPerWeek; i++)
          period(
            of,
            start: DateTime.utc(
              past.start.year,
              past.start.month,
              past.start.day + i,
            ),
            state: CheckPeriodState.kept,
            running: false,
          ),
      ];
      return CheckSummary(
        check: of,
        since: DateTime.utc(2026),
        periods: days,
        focus: days.last,
        kept: days.length,
      );
    }

    Size nameOf(String name) =>
        tester.getSize(find.descendant(of: row(), matching: find.text(name)));

    // The shortest name that wraps beside the glyph: one short word more
    // than one that fits, so it fits on one line in the glyph's room.
    await pump(tester, running(named('Stretch')));
    final oneLine = nameOf('Stretch').height;
    var name = 'Stretch';
    for (var i = 0; nameOf(name).height <= oneLine; i++) {
      expect(i, lessThan(80), reason: 'a name long enough to wrap');
      name = '$name ${String.fromCharCode(0x61 + i % 26)}';
      await pump(tester, running(named(name)));
    }
    expect(glyph(tester), isNotNull);
    final height = tester.getSize(row()).height;
    final box = nameOf(name);

    await pump(tester, pastWeek(named(name)), timeframe: past);
    expect(glyph(tester), isNull, reason: 'a past strip wears no glyph');
    expect(tester.getSize(row()).height, height);
    expect(nameOf(name), box);
  });

  testWidgets('a strip with nothing to judge is a row of track tiles: a '
      'needs-a-category row, a "Counts from …" row', (tester) async {
    final daily = check(id: 'd', period: TargetPeriod.day);
    for (final of in [
      CheckSummary(check: daily, block: CheckBlock.needsCategory),
      CheckSummary(check: daily, since: today),
    ]) {
      await pump(tester, of);
      final strip = find.descendant(
        of: find.byType(CalendarCheckStrip),
        matching: find.byType(CustomPaint),
      );
      var tiles = paints;
      for (var slot = 0; slot < DateTime.daysPerWeek; slot++) {
        tiles = tiles..rrect(color: light.rowDivider);
      }
      expect(strip, tiles, reason: '${of.block}');
    }
  });

  testWidgets('a needs-a-category row says so once: in its caption and its '
      'glyph, not in its name (BE)', (tester) async {
    final handle = tester.ensureSemantics();
    final gone = CalendarCheck(
      id: 'w',
      period: TargetPeriod.week,
      rules: const [
        CheckRule(categoryIds: {'gone'}, target: 5),
      ],
      createdAt: DateTime.utc(2026),
    );
    final of = CheckSummary(check: gone, block: CheckBlock.needsCategory);
    await pump(tester, of);
    final words = en.calendarCheckNeedsCategory;
    expect(meter(tester).label, isNot(contains(words)));
    expect(meter(tester).label.replaceAll(' ', ' '), 'At least 5 times a week');
    expect(meter(tester).caption, words);
    expect(glyph(tester)!.icon, Icons.link_off_rounded);
    final spoken = tester
        .getSemantics(find.bySemanticsIdentifier(SemanticsIds.checksRow('w')))
        .getSemanticsData()
        .label;
    expect(words.allMatches(spoken), hasLength(1), reason: spoken);
    handle.dispose();
  });

  testWidgets('a running "at most" period already lost: the missed glyph in '
      'onSurface, the meter in onSurfaceVariant, "Missed · 2 · limit 1"', (
    tester,
  ) async {
    final limit = CalendarCheck(
      id: 'w',
      period: TargetPeriod.week,
      rules: const [
        CheckRule(
          measure: CheckMeasure.missed,
          comparison: CheckComparison.atMost,
          target: 1,
        ),
      ],
      createdAt: DateTime.utc(2026),
    );
    final lost = CheckPeriodResult(
      start: week.start,
      end: week.end,
      state: CheckPeriodState.missed,
      running: true,
      rules: [
        CheckRuleResult(
          rule: limit.rules.single,
          value: 2,
          target: 1,
          state: CheckRuleState.lost,
        ),
      ],
      fraction: 1,
    );
    await pump(
      tester,
      CheckSummary(
        check: limit,
        since: week.start,
        periods: [lost],
        focus: lost,
        missed: 1,
      ),
    );
    final drawn = glyph(tester)!;
    expect(drawn.icon, Icons.error_outline_rounded);
    expect(drawn.color, light.onSurface);
    expect(meter(tester).meterColor, light.onSurfaceVariant);
    expect(meter(tester).caption!.replaceAll(' ', ' '), 'Missed · 2 · limit 1');
  });

  testWidgets('dark: the name in onSurface (paused at the switched-off '
      'alpha), the caption in full onSurfaceVariant', (tester) async {
    final dark = AppTheme.dark().colorScheme;
    Color textColor(String text) => tester
        .widget<Text>(find.descendant(of: row(), matching: find.text(text)))
        .style!
        .color!;
    for (final enabled in [true, false]) {
      final of = summary(check(enabled: enabled), value: 2);
      await pump(tester, of, theme: AppTheme.dark());
      final drawn = meter(tester);
      expect(
        textColor(drawn.label),
        enabled
            ? dark.onSurface
            : dark.onSurface.withValues(
                alpha: dark.onSurface.a * FormMetrics.switchedOffTextAlpha,
              ),
        reason: 'enabled $enabled',
      );
      expect(textColor(drawn.caption!), dark.onSurfaceVariant);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    }
  });

  testWidgets('the caption lines are laid out once per distinct template '
      'set: two checks alike once, a step between past weeks never, a new '
      'scale, locale or width again (BC)', (tester) async {
    late BuildContext context;
    Future<void> at({double scale = 1}) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
    }

    await at();
    final memo = CalendarCheckCaptionLines();
    int lines(
      CalendarCheck of, {
      CheckTimeframe? over,
      CheckLabels? using,
      double width = 328,
    }) => memo.linesFor(
      context,
      summary: CheckSummary(check: of),
      timeframe: over ?? week,
      today: today,
      labels: using ?? labels,
      groupWidth: width,
    );

    final one = lines(check());
    expect(one, greaterThanOrEqualTo(1));
    expect(lines(check(id: 'x')), one);
    expect(memo.layoutsDone, 1, reason: 'identical templates, one layout');

    lines(check(), over: week.stepped(-1));
    final pastWeeks = memo.layoutsDone;
    expect(lines(check(), over: week.stepped(-2)), isPositive);
    expect(
      memo.layoutsDone,
      pastWeeks,
      reason: 'two past weeks hold the same strings',
    );

    expect(
      lines(
        check(),
        width: RowMetrics.groupInset + FormMetrics.rowEndPadding + 40,
      ),
      greaterThan(one),
    );
    expect(memo.layoutsDone, pastWeeks + 1, reason: 'a new width');

    lines(
      check(),
      using: CheckLabels(
        lookupAppLocalizations(const Locale('de')),
        categories: const [],
      ),
    );
    expect(memo.layoutsDone, pastWeeks + 2, reason: 'a new locale');

    await at(scale: 2);
    lines(check());
    expect(memo.layoutsDone, pastWeeks + 3, reason: 'a new text scale');
    expect(
      CalendarCheckListRow.captionWidthOf(328),
      328 - RowMetrics.groupInset - FormMetrics.rowEndPadding,
    );
  });

  group('laid out with real fonts', () {
    setUpAll(loadGoldenFonts);

    CheckLabels labelsIn(String locale) => CheckLabels(
      lookupAppLocalizations(Locale(locale)),
      categories: const [],
    );

    /// A phone [phone] wide less the page's margins, as the page measures.
    double groupOf(double phone) => phone - 2 * RowMetrics.groupInset;

    late BuildContext context;
    Future<void> app(
      WidgetTester tester, {
      String locale = 'en',
      double scale = 1,
      double phone = 360,
      List<Widget> rows = const [],
    }) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = Size(phone, 2000);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (c) {
                context = c;
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: RowMetrics.groupInset,
                  ),
                  child: Column(children: rows),
                );
              },
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }

    Widget rowOf(
      CheckSummary of,
      int lines, {
      required CheckLabels using,
      CheckTimeframe? over,
    }) => FormRowShell(
      first: true,
      last: true,
      child: CalendarCheckListRow(
        summary: of,
        timeframe: over ?? week,
        today: today,
        weekStart: DateTime.monday,
        labels: using,
        captionLines: lines,
      ),
    );

    /// Each row's caption paragraph, found in one walk of the tree.
    List<(CalendarCheckListRow, RenderParagraph)> captions(
      WidgetTester tester,
    ) => [
      for (final element in find.byType(CalendarCheckListRow).evaluate())
        (
          element.widget as CalendarCheckListRow,
          () {
            final row = element.widget as CalendarCheckListRow;
            final text = row.labels.caption(
              row.summary,
              row.timeframe,
              today: row.today,
            );
            RenderParagraph? found;
            void visit(Element child) {
              if (found != null) return;
              final widget = child.widget;
              if (widget is RichText && widget.text.toPlainText() == text) {
                found = child.renderObject! as RenderParagraph;
                return;
              }
              child.visitChildren(visit);
            }

            element.visitChildren(visit);
            return found!;
          }(),
        ),
    ];

    /// The caption of [row] is drawn whole, on no more than its lines.
    void expectWhole(
      CalendarCheckListRow row,
      RenderParagraph paragraph,
      TextScaler scaler,
      String at,
    ) {
      final text = row.labels.caption(
        row.summary,
        row.timeframe,
        today: row.today,
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: '$at: "$text"');
      expect(
        (paragraph.size.height / scaler.scale(FormMetrics.captionLineHeight))
            .round(),
        lessThanOrEqualTo(row.captionLines),
        reason: '$at: "$text"',
      );
    }

    CheckSummary judged(
      CalendarCheck of, {
      required CheckPeriodState state,
      required bool running,
      CheckTimeframe? over,
      CheckHint hint = CheckHint.none,
      num? value,
      num? planned,
      int streak = 0,
    }) {
      final frame = over ?? week;
      final rule = of.rules.single;
      final end = switch (of.period) {
        TargetPeriod.day => frame.start,
        TargetPeriod.week => frame.end,
        TargetPeriod.month => DateTime.utc(
          frame.end.year,
          frame.end.month + 1,
          0,
        ),
        _ => DateTime.utc(frame.end.year, 12, 31),
      };
      final focus = CheckPeriodResult(
        start: frame.start,
        end: end,
        state: state,
        running: running,
        hint: hint,
        rules: [
          CheckRuleResult(
            rule: rule,
            value: value,
            target: rule.target,
            planned: planned,
            state: switch (state) {
              CheckPeriodState.kept =>
                running ? CheckRuleState.secured : CheckRuleState.satisfied,
              CheckPeriodState.missed =>
                running ? CheckRuleState.lost : CheckRuleState.unsatisfied,
              _ => CheckRuleState.open,
            },
          ),
        ],
        fraction: 0,
      );
      return CheckSummary(
        check: of,
        since: DateTime.utc(2026),
        periods: [focus],
        focus: focus,
        kept: state == CheckPeriodState.kept ? 1 : 0,
        missed: state == CheckPeriodState.missed ? 1 : 0,
        excused: state == CheckPeriodState.excused ? 1 : 0,
        open: state == CheckPeriodState.open ? 1 : 0,
        streak: streak,
      );
    }

    CalendarCheck ruled(
      CheckRule rule, {
      String id = 'c',
      String name = '',
      TargetPeriod period = TargetPeriod.week,
      bool enabled = true,
    }) => CalendarCheck(
      id: id,
      name: name,
      period: period,
      rules: [rule],
      enabled: enabled,
      createdAt: DateTime.utc(2026),
    );

    testWidgets('a text number a hundred times its target, or far past it, '
        'is drawn whole: its row takes a line more only where that caption '
        'wraps further (item 2)', (tester) async {
      final en = labelsIn('en');
      final past = week.stepped(-1);
      final number = ruled(
        const CheckRule(
          measure: CheckMeasure.number,
          target: 12.5,
          number: CheckNumber(key: 'km'),
        ),
      );
      CheckSummary kept(num value) => judged(
        number,
        state: CheckPeriodState.kept,
        running: false,
        over: past,
        value: value,
      );
      final small = kept(3);
      await app(tester, scale: 1.3);
      final scaler = MediaQuery.textScalerOf(context);
      final memo = CalendarCheckCaptionLines();
      int linesOf(CheckSummary of, double group) => memo.linesFor(
        context,
        summary: of,
        timeframe: past,
        today: today,
        labels: en,
        groupWidth: group,
      );
      for (final (value, wrapsFurther) in const [
        (1250, false),
        (125000000.25, true),
      ]) {
        final shownOf = kept(value);
        var grows = 0;
        for (var group = 120.0; group <= groupOf(412); group += 2) {
          final within = linesOf(small, group);
          final shown = reportCaptionLines(
            [en.caption(shownOf, past, today: today)],
            style: reportCaptionStyleOf(context),
            scaler: scaler,
            direction: TextDirection.ltr,
            width: CalendarCheckListRow.captionWidthOf(group),
          );
          final lines = linesOf(shownOf, group);
          expect(
            lines,
            within > shown ? within : shown,
            reason: '$value at $group',
          );
          if (lines > within) grows++;
        }
        if (wrapsFurther) {
          expect(grows, isPositive, reason: 'a width where it wraps further');
        }

        await app(
          tester,
          scale: 1.3,
          rows: [
            rowOf(
              shownOf,
              linesOf(shownOf, groupOf(360)),
              using: en,
              over: past,
            ),
          ],
        );
        final [(row, paragraph)] = captions(tester);
        expectWhole(row, paragraph, scaler, 'en 1.3, $value');
      }

      final layouts = memo.layoutsDone;
      linesOf(kept(4), groupOf(360));
      linesOf(kept(4), groupOf(360));
      expect(
        memo.layoutsDone,
        layouts + 1,
        reason: 'a value inside the templates lays out once, then never',
      );
    });

    testWidgets('the templates are built once per check instance: a second '
        'build and a new summary build none, an edited check its own '
        '(item 3)', (tester) async {
      final en = labelsIn('en');
      await app(tester);
      final memo = CalendarCheckCaptionLines();
      final checks = [
        for (final (i, period) in TargetPeriod.values.indexed)
          ruled(const CheckRule(target: 5), id: '$i', period: period),
      ];
      List<CheckSummary> list() => [
        for (final of in checks)
          judged(of, state: CheckPeriodState.open, running: true, value: 2),
      ];
      void build(List<CheckSummary> summaries) {
        for (final of in summaries) {
          memo.linesFor(
            context,
            summary: of,
            timeframe: week,
            today: today,
            labels: en,
            groupWidth: groupOf(360),
          );
        }
      }

      final first = list();
      build(first);
      expect(memo.templatesBuilt, checks.length);
      final layouts = memo.layoutsDone;
      build(first);
      expect(memo.templatesBuilt, checks.length, reason: 'a second build');
      expect(memo.layoutsDone, layouts, reason: 'a second build');
      build(list());
      expect(memo.templatesBuilt, checks.length, reason: 'new summaries');
      expect(memo.layoutsDone, layouts, reason: 'new summaries');
      checks[0] = checks[0].copyWith(name: checks[0].name);
      build(list());
      expect(
        memo.templatesBuilt,
        checks.length + 1,
        reason: 'an edited check is a new instance',
      );
      expect(memo.layoutsDone, layouts, reason: 'its strings are known');
    });

    testWidgets('a "by …" template names the drawn-widest date and weekday '
        '(L1), and every real ending fits the lines reserved', (tester) async {
      for (final (locale, format, of, widest, year) in [
        // Every month ties at three letters; Jan 28 came first.
        (
          'en',
          DateFormat.MMMd('en'),
          ruled(const CheckRule(target: 5), period: TargetPeriod.month),
          'May 28',
          2026,
        ),
        // "miercuri" and "duminică" tie at eight letters; in a year that
        // begins on a Wednesday "miercuri" came first.
        (
          'ro',
          DateFormat.EEEE('ro'),
          ruled(const CheckRule(target: 5)),
          'duminică',
          2025,
        ),
      ]) {
        final labels = labelsIn(locale);
        final day = DateTime.utc(year, 12, 3);
        final frame = CheckTimeframe.holding(
          CheckScale.week,
          day,
          weekStart: DateTime.monday,
        );
        await app(tester, locale: locale, scale: 1.3);
        final style = reportCaptionStyleOf(context);
        final scaler = MediaQuery.textScalerOf(context);
        double drawn(DateTime of) {
          final painter = TextPainter(
            text: TextSpan(text: format.format(of), style: style),
            textScaler: scaler,
            textDirection: TextDirection.ltr,
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width;
        }

        final candidates = of.period == TargetPeriod.week
            ? [
                for (var i = 0; i < DateTime.daysPerWeek; i++)
                  DateTime.utc(year, 1, 1 + i),
              ]
            : [
                for (var m = 1; m <= DateTime.monthsPerYear; m++)
                  DateTime.utc(year, m, 28),
              ];
        final byWidth = candidates.reduce(
          (a, b) => drawn(b) > drawn(a) ? b : a,
        );
        expect(format.format(byWidth), widest, reason: locale);
        final byLength = candidates.reduce(
          (a, b) => format.format(b).length > format.format(a).length ? b : a,
        );
        expect(byLength, isNot(byWidth), reason: '$locale: the case L1 fixes');

        List<String> templatesWith(DateTime pick) => labels.captionTemplates(
          of,
          frame,
          today: day,
          widest: (_, _) => pick,
        );
        final memo = CalendarCheckCaptionLines();
        var told = 0;
        for (var group = 120.0; group <= groupOf(412); group += 0.5) {
          int linesOf(List<String> templates) => reportCaptionLines(
            templates,
            style: style,
            scaler: scaler,
            direction: TextDirection.ltr,
            width: CalendarCheckListRow.captionWidthOf(group),
          );
          final wide = linesOf(templatesWith(byWidth));
          if (wide == linesOf(templatesWith(byLength))) continue;
          told++;
          expect(
            memo.linesFor(
              context,
              summary: CheckSummary(check: of),
              timeframe: frame,
              today: day,
              labels: labels,
              groupWidth: group,
            ),
            wide,
            reason: '$locale at $group',
          );
        }
        expect(told, isPositive, reason: '$locale: a width that tells');

        // Every real ending at 360: no caption wraps past the reserve.
        final reserved = memo.linesFor(
          context,
          summary: CheckSummary(check: of),
          timeframe: frame,
          today: day,
          labels: labels,
          groupWidth: groupOf(360),
        );
        for (final end in [
          for (var i = 0; i < DateTime.daysPerWeek; i++)
            DateTime.utc(year, 1, 1 + i),
          for (var m = 1; m <= DateTime.monthsPerYear; m++)
            DateTime.utc(year, m, 28),
        ]) {
          for (final value in const [1, 4]) {
            final open = CheckPeriodResult(
              start: frame.start,
              end: end,
              state: CheckPeriodState.open,
              running: true,
              rules: [
                CheckRuleResult(
                  rule: of.rules.single,
                  value: value,
                  target: 5,
                  state: CheckRuleState.open,
                ),
              ],
              fraction: 0,
            );
            final text = labels.caption(
              CheckSummary(
                check: of,
                since: DateTime.utc(year),
                periods: [open],
                focus: open,
                open: 1,
                streak: 88,
              ),
              frame,
              today: day,
            );
            expect(
              reportCaptionLines(
                [text],
                style: style,
                scaler: scaler,
                direction: TextDirection.ltr,
                width: CalendarCheckListRow.captionWidthOf(groupOf(360)),
              ),
              lessThanOrEqualTo(reserved),
              reason: '$locale: "$text"',
            );
          }
        }
      }
    });

    testWidgets('a two-line name keeps one height across every state of its '
        'row, forms 1 to 3, at en 1.3 and de 2.0 (item 4)', (tester) async {
      const name = 'Cardio, running and swimming at least five times';
      for (final (locale, scale) in const [('en', 1.3), ('de', 2.0)]) {
        final labels = labelsIn(locale);
        await app(tester, locale: locale, scale: scale);
        final memo = CalendarCheckCaptionLines();
        int lines(CheckSummary of, CheckTimeframe over) => memo.linesFor(
          context,
          summary: of,
          timeframe: over,
          today: today,
          labels: labels,
          groupWidth: groupOf(360),
        );
        final weekly = ruled(const CheckRule(target: 5), name: name);
        final daily = ruled(
          const CheckRule(target: 1),
          name: name,
          period: TargetPeriod.day,
        );
        CheckSummary strip(
          CalendarCheck of, {
          required int kept,
          required int missed,
          required bool running,
        }) {
          final open = CheckPeriodResult(
            start: today,
            end: today,
            state: CheckPeriodState.open,
            running: running,
            rules: const [],
            fraction: 0,
          );
          return CheckSummary(
            check: of,
            since: DateTime.utc(2026),
            periods: [open],
            focus: open,
            monthShares: const [],
            kept: kept,
            missed: missed,
            open: running ? 1 : 0,
            streak: running ? 4 : 0,
          );
        }

        for (final (form, over, states) in [
          (
            1,
            week,
            [
              for (final value in const [0, 1, 3])
                judged(
                  weekly,
                  state: CheckPeriodState.open,
                  running: true,
                  value: value,
                  streak: 4,
                ),
              judged(
                weekly,
                state: CheckPeriodState.open,
                running: true,
                hint: CheckHint.onCourse,
                value: 2,
                planned: 9,
                streak: 4,
              ),
              judged(
                weekly,
                state: CheckPeriodState.open,
                running: true,
                hint: CheckHint.behind,
                value: 1,
              ),
              judged(
                weekly,
                state: CheckPeriodState.kept,
                running: true,
                value: 5,
                streak: 12,
              ),
              judged(weekly, state: CheckPeriodState.excused, running: true),
              CheckSummary(check: weekly, since: today),
            ],
          ),
          (
            2,
            week,
            [
              strip(daily, kept: 0, missed: 0, running: true),
              strip(daily, kept: 1, missed: 1, running: true),
              strip(daily, kept: 2, missed: 0, running: false),
            ],
          ),
          (
            3,
            year,
            [
              strip(daily, kept: 0, missed: 0, running: true),
              strip(daily, kept: 120, missed: 200, running: true),
              strip(daily, kept: 300, missed: 0, running: false),
            ],
          ),
        ]) {
          double? height;
          for (final of in states) {
            await app(
              tester,
              locale: locale,
              scale: scale,
              rows: [rowOf(of, lines(of, over), using: labels, over: over)],
            );
            final label = tester.getSize(
              find.descendant(of: row(), matching: find.text(name)),
            );
            expect(
              label.height,
              closeTo(
                2 *
                    MediaQuery.textScalerOf(
                      context,
                    ).scale(FormMetrics.labelLineHeight),
                0.01,
              ),
              reason: 'a two-line name',
            );
            final drawn = tester.getSize(row()).height;
            height ??= drawn;
            expect(
              drawn,
              height,
              reason:
                  '$locale $scale, '
                  'form $form: "${meter(tester).caption}"',
            );
          }
        }
      }
    });

    testWidgets('no caption is cut: every measure × at least / at most × '
        'each period × each scale, in every state a row can reach, at en '
        '1.0, ro 1.3 and de 2.0 on 360 and 412 (item 6)', (tester) async {
      final clock = Stopwatch()..start();
      const rules = [
        CheckRule(target: 5),
        CheckRule(measure: CheckMeasure.days, target: 3),
        CheckRule(measure: CheckMeasure.hours, target: 2.5),
        CheckRule(measure: CheckMeasure.minutes, target: 90),
        CheckRule(measure: CheckMeasure.missed, target: 1),
        CheckRule(measure: CheckMeasure.tasks, target: 12),
        CheckRule(
          measure: CheckMeasure.number,
          target: 12.5,
          number: CheckNumber(key: 'km'),
        ),
      ];
      final checks = [
        for (final rule in rules)
          for (final comparison in CheckComparison.values)
            for (final period in TargetPeriod.values)
              for (final enabled in const [true, false])
                ruled(
                  rule.copyWith(comparison: comparison),
                  id:
                      '${rule.measure.name}-${comparison.name}-'
                      '${period.name}-$enabled',
                  period: period,
                  enabled: enabled,
                ),
      ];
      List<(CheckSummary, CheckTimeframe)> casesOf(CheckScale scale) {
        final running = CheckTimeframe.holding(
          scale,
          today,
          weekStart: DateTime.monday,
        );
        final past = running.stepped(-1);
        return [
          for (final of in checks) ...[
            (CheckSummary(check: of, since: today), running),
            (CheckSummary(check: of, block: CheckBlock.needsCategory), running),
            for (final over in [running, past])
              if (CheckTimeframe.formOf(of.period, scale) ==
                  CheckRowForm.onePeriod) ...[
                for (final (state, hint) in [
                  (CheckPeriodState.kept, CheckHint.none),
                  (CheckPeriodState.missed, CheckHint.none),
                  (CheckPeriodState.excused, CheckHint.none),
                  if (over == running) ...[
                    (CheckPeriodState.open, CheckHint.none),
                    (CheckPeriodState.open, CheckHint.onCourse),
                    (CheckPeriodState.open, CheckHint.behind),
                  ],
                ])
                  for (final value in <num>[
                    of.rules.single.target / 2,
                    of.rules.single.target * 100,
                  ])
                    (
                      judged(
                        of,
                        state: state,
                        running: over == running,
                        over: over,
                        hint: hint,
                        value: value,
                        planned: hint == CheckHint.onCourse
                            ? of.rules.single.target * 100
                            : null,
                        streak: over == running ? 150 : 0,
                      ),
                      over,
                    ),
              ] else
                for (final (kept, missed) in const [(0, 0), (3, 1), (300, 60)])
                  (
                    CheckSummary(
                      check: of,
                      since: DateTime.utc(2026),
                      periods: [
                        CheckPeriodResult(
                          start: over.start,
                          end: over.start,
                          state: CheckPeriodState.open,
                          running: over == running,
                          rules: const [],
                          fraction: 0,
                        ),
                      ],
                      monthShares: const [],
                      kept: kept,
                      missed: missed,
                      open: over == running ? 1 : 0,
                      streak: over == running ? 150 : 0,
                    ),
                    over,
                  ),
          ],
        ];
      }

      var laidOut = 0;
      for (final (locale, scale, phone) in const [
        ('en', 1.0, 360.0),
        ('en', 1.0, 412.0),
        ('ro', 1.3, 360.0),
        ('ro', 1.3, 412.0),
        ('de', 2.0, 360.0),
        ('de', 2.0, 412.0),
      ]) {
        final labels = labelsIn(locale);
        await app(tester, locale: locale, scale: scale, phone: phone);
        final memo = CalendarCheckCaptionLines();
        final scaler = MediaQuery.textScalerOf(context);
        for (final timeframeScale in CheckScale.values) {
          final cases = casesOf(timeframeScale);
          final rows = [
            for (final (of, over) in cases)
              rowOf(
                of,
                memo.linesFor(
                  context,
                  summary: of,
                  timeframe: over,
                  today: today,
                  labels: labels,
                  groupWidth: groupOf(phone),
                ),
                using: labels,
                over: over,
              ),
          ];
          await app(
            tester,
            locale: locale,
            scale: scale,
            phone: phone,
            rows: rows,
          );
          for (final (row, paragraph) in captions(tester)) {
            expectWhole(
              row,
              paragraph,
              scaler,
              '$locale $scale $phone ${timeframeScale.name} '
              '${row.summary.check.id}',
            );
          }
          laidOut += rows.length;
        }
      }
      // ignore: avoid_print
      print('item 6: $laidOut rows in ${clock.elapsedMilliseconds} ms');
    });

    testWidgets('the reviewer\'s two: "On course" on a check of 5 a year '
        'with 150 planned, at 412 en 1.5 and 360 en 1.8', (tester) async {
      final en = labelsIn('en');
      final yearly = ruled(
        const CheckRule(target: 5),
        period: TargetPeriod.year,
      );
      final of = judged(
        yearly,
        state: CheckPeriodState.open,
        running: true,
        over: year,
        hint: CheckHint.onCourse,
        value: 0,
        planned: 150,
        streak: 88,
      );
      for (final (phone, scale) in const [(412.0, 1.5), (360.0, 1.8)]) {
        await app(tester, scale: scale, phone: phone);
        final lines = CalendarCheckCaptionLines().linesFor(
          context,
          summary: of,
          timeframe: year,
          today: today,
          labels: en,
          groupWidth: groupOf(phone),
        );
        await app(
          tester,
          scale: scale,
          phone: phone,
          rows: [rowOf(of, lines, using: en, over: year)],
        );
        final [(row, paragraph)] = captions(tester);
        expectWhole(
          row,
          paragraph,
          MediaQuery.textScalerOf(context),
          '$phone en $scale',
        );
        expect(
          paragraph.text.toPlainText().replaceAll(' ', ' '),
          startsWith('On course · 5 of 5 planned'),
        );
      }
    });

    group('custom timeframes (FA, FE, the timeframes spec §4)', () {
      final month = CheckTimeframe.holding(
        CheckScale.month,
        today,
        weekStart: DateTime.monday,
      );
      final dimmedInk = light.onSurface.withValues(
        alpha: light.onSurface.a * FormMetrics.switchedOffTextAlpha,
      );
      Color quiet(Color fill) =>
          fill.withValues(alpha: fill.a * CheckMetrics.quietMeterAlpha);
      // A date's spaces are bound (the timeframes spec's H).
      String plain(String text) => text.replaceAll(' ', ' ');

      CalendarCheck shaped({
        String name = '',
        TargetPeriod unit = TargetPeriod.day,
        int every = 1,
        bool once = false,
        DateTime? startDay,
        DateTime? endDay,
      }) => CalendarCheck(
        id: 's',
        name: name,
        period: unit,
        every: every,
        once: once,
        rules: const [CheckRule(target: 5)],
        start: CheckStart.date,
        startDay: startDay ?? DateTime.utc(2026, 12, 1),
        endDay: endDay,
        createdAt: DateTime.utc(2026),
      );

      CheckPeriodResult result(
        CalendarCheck of,
        DateTime start,
        DateTime end, {
        required CheckPeriodState state,
        required bool running,
        num value = 3,
      }) => CheckPeriodResult(
        start: start,
        end: end,
        state: state,
        running: running,
        rules: [
          CheckRuleResult(
            rule: of.rules.single,
            value: value,
            target: 5,
            state: switch (state) {
              CheckPeriodState.kept => CheckRuleState.satisfied,
              CheckPeriodState.missed => CheckRuleState.unsatisfied,
              _ => CheckRuleState.open,
            },
          ),
        ],
        fraction: value / 5,
      );

      /// [of] over [over] as the service lists it: kept before today, the
      /// period holding today running, the later ones to come; none past
      /// [until].
      CheckSummary listed(
        CalendarCheck of,
        CheckTimeframe over, {
        num value = 3,
        DateTime? until,
        bool ended = false,
      }) {
        final periods = CalendarCheckPeriods.of(of, weekStart: DateTime.monday);
        final results = [
          for (final start in over.periodsIn(periods, today: today))
            if (until == null || !start.isAfter(until))
              result(
                of,
                start,
                periods.endOf(start),
                state: periods.holds(start, today)
                    ? CheckPeriodState.open
                    : start.isAfter(today)
                    ? CheckPeriodState.future
                    : CheckPeriodState.kept,
                running: periods.holds(start, today),
                value: periods.holds(start, today) ? value : 5,
              ),
        ];
        final running = results.where((r) => r.running);
        return CheckSummary(
          check: of,
          since: of.startDay,
          periods: results,
          focus: running.isEmpty ? results.lastOrNull : running.single,
          kept: results.where((r) => r.state == CheckPeriodState.kept).length,
          open: running.length,
          monthShares:
              CheckTimeframe.formOf(of.shape, over.scale) ==
                  CheckRowForm.monthShares
              ? const []
              : null,
          until: until,
          ended: ended,
        );
      }

      CalendarCheckStrip? stripOf(WidgetTester tester) {
        final found = find.byType(CalendarCheckStrip);
        return found.evaluate().isEmpty
            ? null
            : tester.widget<CalendarCheckStrip>(found);
      }

      testWidgets('a 3-day and a 2-day check on the week and the month: the '
          'most periods a timeframe of the scale lists, a mark per own '
          'period', (tester) async {
        for (final (every, over, slots) in [
          (3, week, 3),
          (2, week, 4),
          (3, month, 11),
          (2, month, 16),
        ]) {
          final of = listed(shaped(every: every), over);
          await pump(tester, of, timeframe: over);
          final at = '$every days on ${over.scale.name}';
          expect(
            CalendarCheckListRow.formFor(of.check, over.scale),
            CheckRowForm.marks,
            reason: at,
          );
          final strip = stripOf(tester)!;
          expect(strip.slots, slots, reason: at);
          expect(strip.dimmed, isFalse, reason: at);
          expect(of.periods, isNotEmpty, reason: at);
          expect(strip.marks, [
            for (var i = 0; i < of.periods.length; i++)
              CheckMark(i, CheckMark.kindOf(of.periods[i])),
          ], reason: at);
          expect(meter(tester).fraction, isNull, reason: at);
        }

        // 1 – 3, 4 – 6, 7 – 9 and 10 – 12 December: the week of the 7th
        // lists the two whose middle day it holds, at its first two slots.
        await pump(tester, listed(shaped(every: 3), week));
        expect(stripOf(tester)!.marks, const [
          CheckMark(0, CheckMarkKind.running),
          CheckMark(1, CheckMarkKind.future),
        ]);
      });

      testWidgets('a 2-week check is one period on the week, marks on the '
          'month and month shares on the year; a 2-month check marks the '
          'year', (tester) async {
        final twoWeeks = shaped(
          unit: TargetPeriod.week,
          every: 2,
          startDay: DateTime.utc(2026, 11, 30),
        );
        await pump(tester, listed(twoWeeks, week, value: 2));
        expect(stripOf(tester), isNull);
        expect(meter(tester).fraction, closeTo(0.4, 1e-9));
        expect(glyph(tester)!.icon, Icons.radio_button_unchecked_rounded);

        await pump(tester, listed(twoWeeks, month), timeframe: month);
        expect(stripOf(tester)!.slots, 3);
        expect(stripOf(tester)!.marks, isNotEmpty);

        await pump(tester, listed(twoWeeks, year), timeframe: year);
        expect(
          CalendarCheckListRow.formFor(twoWeeks, CheckScale.year),
          CheckRowForm.monthShares,
        );
        expect(stripOf(tester)!.slots, DateTime.monthsPerYear);

        final twoMonths = shaped(
          unit: TargetPeriod.month,
          every: 2,
          startDay: DateTime.utc(2026, 11, 1),
        );
        final onYear = listed(twoMonths, year);
        await pump(tester, onYear, timeframe: year);
        expect(
          CalendarCheckListRow.formFor(twoMonths, CheckScale.year),
          CheckRowForm.marks,
        );
        expect(stripOf(tester)!.slots, 7);
        // January – February to November – December.
        expect(onYear.periods, hasLength(6));
        expect(
          [for (final mark in stripOf(tester)!.marks) mark.slot],
          [0, 1, 2, 3, 4, 5],
        );
        expect(stripOf(tester)!.marks.last.kind, CheckMarkKind.running);
      });

      testWidgets('a daily check ended in August draws no month after its end '
          'on the year', (tester) async {
        final ended = shaped(
          startDay: DateTime.utc(2026, 3, 1),
          endDay: DateTime.utc(2026, 8, 14),
        );
        await pump(
          tester,
          CheckSummary(
            check: ended,
            since: DateTime.utc(2026, 3, 1),
            periods: [
              result(
                ended,
                DateTime.utc(2026, 8, 14),
                DateTime.utc(2026, 8, 14),
                state: CheckPeriodState.kept,
                running: false,
              ),
            ],
            monthShares: [
              for (var month = 1; month <= 12; month++)
                CheckMonthShare(
                  month: month,
                  kept: month >= 3 && month <= 8 ? 10 : 0,
                  decided: month >= 3 && month <= 8 ? 20 : 0,
                  running: month == 12,
                  afterToday: false,
                  beforeStart: month < 3,
                  afterEnd: month > 8,
                ),
            ],
            until: DateTime.utc(2026, 8, 14),
            ended: true,
          ),
          timeframe: year,
        );
        expect(
          [for (final mark in stripOf(tester)!.marks) mark.slot],
          [2, 3, 4, 5, 6, 7],
        );
      });

      testWidgets('a one-time check is the one period\'s meter while it runs '
          'and keeps its verdict on every later timeframe, dimmed by parts', (
        tester,
      ) async {
        final running = shaped(once: true, endDay: DateTime.utc(2027, 2, 28));
        for (final over in [week, month, year]) {
          final of = listed(running, over, value: 1);
          await pump(tester, of, timeframe: over);
          expect(stripOf(tester), isNull, reason: over.scale.name);
          expect(meter(tester).fraction, closeTo(0.2, 1e-9));
          expect(meter(tester).labelColor, isNull);
          expect(meter(tester).meterColor, light.primary);
          expect(glyph(tester)!.icon, Icons.radio_button_unchecked_rounded);
          expect(meter(tester).caption, labels.caption(of, over, today: today));
        }

        final october = shaped(
          once: true,
          startDay: DateTime.utc(2026, 10, 1),
          endDay: DateTime.utc(2026, 10, 31),
        );
        for (final (state, icon, ink, fill, word) in [
          (
            CheckPeriodState.kept,
            Icons.check_circle_rounded,
            light.primary,
            light.primary,
            'Kept',
          ),
          (
            CheckPeriodState.missed,
            Icons.error_outline_rounded,
            light.onSurface,
            light.onSurfaceVariant,
            'Missed',
          ),
        ]) {
          final judged = result(
            october,
            DateTime.utc(2026, 10, 1),
            DateTime.utc(2026, 10, 31),
            state: state,
            running: false,
            value: state == CheckPeriodState.kept ? 5 : 2,
          );
          final of = CheckSummary(
            check: october,
            since: october.startDay,
            focus: judged,
            until: DateTime.utc(2026, 10, 31),
            ended: true,
          );
          await pump(tester, of, onOpen: () {});
          expect(glyph(tester)!.icon, icon, reason: word);
          expect(glyph(tester)!.color, ink, reason: word);
          expect(meter(tester).fraction, judged.fraction, reason: word);
          expect(meter(tester).meterColor, quiet(fill), reason: word);
          expect(meter(tester).labelColor, dimmedInk, reason: word);
          expect(meter(tester).caption, labels.caption(of, week, today: today));
          expect(plain(meter(tester).caption!), startsWith('$word · '));
          expect(
            meter(tester).semanticsLabel,
            labels.spoken(of, week, today: today),
          );
          expect(
            plain(meter(tester).semanticsLabel!),
            startsWith(plain('${labels.displayName(october)}. Ended. $word: ')),
          );
        }
      });

      testWidgets('a repeating check that has ended: past its end the stop '
          'glyph, a bare track and the day it ended, dimmed by parts and '
          'still a button; over its periods its own form', (tester) async {
        final ended = shaped(
          unit: TargetPeriod.week,
          startDay: DateTime.utc(2026, 9, 1),
          endDay: DateTime.utc(2026, 11, 20),
        );
        final until = DateTime.utc(2026, 11, 22);
        for (final over in [week, month, year]) {
          final of = CheckSummary(
            check: ended,
            since: ended.startDay,
            until: until,
            ended: true,
          );
          await pump(tester, of, timeframe: over, onOpen: () {});
          final at = over.scale.name;
          expect(stripOf(tester), isNull, reason: at);
          expect(meter(tester).fraction, 0, reason: at);
          expect(meter(tester).meterColor, quiet(light.primary), reason: at);
          expect(meter(tester).labelColor, dimmedInk, reason: at);
          expect(glyph(tester)!.icon, Icons.stop_circle_outlined, reason: at);
          expect(glyph(tester)!.color, light.onSurfaceVariant, reason: at);
          expect(
            plain(meter(tester).caption!),
            'Ended Nov 22, 2026',
            reason: at,
          );
          expect(
            plain(meter(tester).semanticsLabel!),
            plain('${labels.displayName(ended)}. Ended November 22, 2026.'),
            reason: at,
          );
          expect(meter(tester).onTap, isNotNull, reason: at);
          expect(
            find.descendant(of: row(), matching: find.byType(Opacity)),
            findsNothing,
          );
        }

        final november = CheckTimeframe.holding(
          CheckScale.month,
          DateTime.utc(2026, 11, 15),
          weekStart: DateTime.monday,
        );
        final over = listed(ended, november, until: until, ended: true);
        await pump(tester, over, timeframe: november);
        final strip = stripOf(tester)!;
        expect(strip.dimmed, isTrue);
        expect(
          strip.slots,
          CheckTimeframe.slotsOf(ended.shape, november.scale),
        );
        expect(strip.marks, hasLength(over.periods.length));
        expect(glyph(tester), isNull, reason: 'a past strip');
        expect(meter(tester).labelColor, dimmedInk);
        expect(
          meter(tester).caption,
          labels.caption(over, november, today: today),
        );
        expect(meter(tester).caption, isNot(startsWith('Ended')));
      });

      testWidgets('through the service, a weekly check whose last day is '
          'Wednesday 25 November, on 11 December: its last week wears its '
          'verdict, the week after says when it ended', (tester) async {
        CalendarCategories.updateCache([
          for (final (i, seed) in CalendarCategories.builtInSeeds.indexed)
            CalendarCategory(
              id: seed.id,
              name: CalendarCategories.builtInSeedName(seed.kind),
              colorValue: seed.colorValue,
              iconKey: seed.iconKey,
              sortOrder: i,
              isBuiltIn: true,
            ),
        ]);
        addTearDown(() => CalendarCategories.updateCache(const []));
        final on = DateTime.utc(2026, 12, 11);
        final weekly = shaped(
          unit: TargetPeriod.week,
          startDay: DateTime.utc(2026, 9, 7),
          endDay: DateTime.utc(2026, 11, 25),
        );
        final input = CheckReportInput(
          events: [
            CalendarEvent(
              id: 'gym',
              title: 'Gym',
              categoryId: 'gym',
              startDate: DateTime.utc(2026),
              rule: const DailyRecurrence(),
              time: const EventTime(startMinute: 1080, durationMinutes: 60),
            ),
          ],
          today: on,
          weekStart: CalendarWeekStart.monday,
          occurrenceRevision: 0,
          membershipRevision: 0,
          presenceRevision: 0,
          isMissed: (_, _) => false,
          skipsFor: (_) => const {},
          descriptionsFor: (_) => const {},
        );
        CheckTimeframe weekOf(DateTime day) => CheckTimeframe.holding(
          CheckScale.week,
          day,
          weekStart: DateTime.monday,
        );

        final last = weekOf(DateTime.utc(2026, 11, 23));
        final lastWeek = CalendarCheckReportService()
            .summaries([weekly], last, input)
            .single;
        expect(lastWeek.ended, isTrue);
        expect(lastWeek.periods.map((p) => p.start), [last.start]);
        expect(lastWeek.periods.single.state, CheckPeriodState.kept);
        await pump(tester, lastWeek, timeframe: last, on: on);
        expect(stripOf(tester), isNull);
        expect(meter(tester).fraction, 1);
        expect(
          meter(tester).caption,
          labels.caption(lastWeek, last, today: on),
        );
        expect(plain(meter(tester).caption!), isNot(startsWith('Ended')));
        expect(glyph(tester)!.icon, Icons.check_circle_rounded);

        final after = weekOf(DateTime.utc(2026, 11, 30));
        final afterWeek = CalendarCheckReportService()
            .summaries([weekly], after, input)
            .single;
        expect(afterWeek.periods, isEmpty);
        await pump(tester, afterWeek, timeframe: after, on: on);
        expect(meter(tester).fraction, 0);
        expect(plain(meter(tester).caption!), 'Ended Nov 29, 2026');
        expect(glyph(tester)!.icon, Icons.stop_circle_outlined);
      });

      testWidgets('every caption whole and one height across a row\'s '
          'states, en / de / ro at 1.0 and 2.0, 360 wide', (tester) async {
        const name = 'Cardio';
        final october = shaped(
          name: name,
          once: true,
          startDay: DateTime.utc(2026, 10, 1),
          endDay: DateTime.utc(2026, 10, 31),
        );
        CheckSummary verdict(CheckPeriodState state) => CheckSummary(
          check: october,
          since: october.startDay,
          focus: result(
            october,
            DateTime.utc(2026, 10, 1),
            DateTime.utc(2026, 10, 31),
            state: state,
            running: false,
            value: state == CheckPeriodState.kept ? 5 : 2,
          ),
          until: DateTime.utc(2026, 10, 31),
          ended: true,
        );
        final threeDays = shaped(name: name, every: 3);
        final twoWeeks = shaped(
          name: name,
          unit: TargetPeriod.week,
          every: 2,
          startDay: DateTime.utc(2026, 11, 30),
        );
        final running = shaped(
          name: name,
          once: true,
          endDay: DateTime.utc(2027, 2, 28),
        );
        final weekly = shaped(
          name: name,
          unit: TargetPeriod.week,
          startDay: DateTime.utc(2026, 9, 1),
          endDay: DateTime.utc(2026, 11, 20),
        );
        final ended = CheckSummary(
          check: weekly,
          since: weekly.startDay,
          until: DateTime.utc(2026, 11, 22),
          ended: true,
        );
        final cases = [
          (
            '3 days on the month',
            month,
            [
              for (final value in const [0, 3, 5])
                listed(threeDays, month, value: value),
              CheckSummary(check: threeDays, since: DateTime.utc(2026, 12, 20)),
            ],
          ),
          (
            '2 weeks on the week',
            week,
            [
              for (final value in const [0, 2, 5])
                listed(twoWeeks, week, value: value),
            ],
          ),
          (
            'one-time, running',
            week,
            [
              for (final value in const [0, 1, 5])
                listed(running, week, value: value),
            ],
          ),
          (
            'one-time, ended',
            week,
            [verdict(CheckPeriodState.kept), verdict(CheckPeriodState.missed)],
          ),
          ('ended', month, [ended]),
        ];
        for (final locale in const ['en', 'de', 'ro']) {
          final using = labelsIn(locale);
          for (final scale in const [1.0, 2.0]) {
            await app(tester, locale: locale, scale: scale);
            final memo = CalendarCheckCaptionLines();
            for (final (what, over, states) in cases) {
              double? height;
              for (final of in states) {
                final lines = memo.linesFor(
                  context,
                  summary: of,
                  timeframe: over,
                  today: today,
                  labels: using,
                  groupWidth: groupOf(360),
                );
                await app(
                  tester,
                  locale: locale,
                  scale: scale,
                  rows: [rowOf(of, lines, using: using, over: over)],
                );
                final at = '$locale $scale $what';
                final [(drawn, paragraph)] = captions(tester);
                expectWhole(
                  drawn,
                  paragraph,
                  MediaQuery.textScalerOf(context),
                  at,
                );
                final size = tester.getSize(row()).height;
                height ??= size;
                expect(size, height, reason: '$at: "${meter(tester).caption}"');
              }
            }
          }
        }
        expect(
          plain(labelsIn('de').caption(ended, month, today: today)),
          'Beendet am 22. Nov. 2026',
        );
        expect(
          plain(labelsIn('ro').caption(ended, month, today: today)),
          startsWith('Încheiată pe 22 '),
        );
      });
    });
  });
}
