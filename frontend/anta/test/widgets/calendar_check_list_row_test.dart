import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/utils/calendar_check_periods.dart';
import 'package:anta/widgets/calendar_check_list_row.dart';
import 'package:anta/widgets/calendar_check_strip.dart';
import 'package:anta/widgets/form_rows.dart';

/// A check's row on the Checks page (`docs/calendar-checks-specs/pages.md`
/// §2.4, §5, §7.2): each state's glyph and colour role, the meter and the
/// strip, paused by parts, a caption whose value never moves the row, the
/// wired and the unwired row, and its one spoken node.
void main() {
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
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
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
                  today: today,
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
          alpha: light.primary.a * FormMetrics.switchedOffTextAlpha,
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

  testWidgets('the caption lines are one count per group, measured from '
      'templates: a new width measures again, a new value does not', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    final memo = CalendarCheckCaptionLines();
    final checks = [check(), check(id: 'x')];
    int lines(double width, List<CalendarCheck> of) => memo.linesFor(
      context,
      group: TargetPeriod.week,
      checks: of,
      timeframe: week,
      today: today,
      labels: labels,
      groupWidth: width,
    );
    final wide = lines(328, checks);
    expect(wide, greaterThanOrEqualTo(1));
    expect(lines(328, [check(), check(id: 'x')]), wide);
    expect(
      lines(RowMetrics.groupInset + FormMetrics.rowEndPadding + 40, checks),
      greaterThan(wide),
    );
    expect(
      CalendarCheckListRow.captionWidthOf(328),
      328 - RowMetrics.groupInset - FormMetrics.rowEndPadding,
    );
  });
}
