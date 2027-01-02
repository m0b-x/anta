import 'package:flutter/gestures.dart' show PointerDeviceKind;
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
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/widgets/calendar_check_detail_body.dart';
import 'package:anta/widgets/calendar_check_strip.dart';
import 'package:anta/widgets/calendar_check_year_list.dart';
import 'package:anta/widgets/calendar_check_year_strip.dart';
import 'package:anta/widgets/card_columns.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/check_detail_fixture.dart';
import 'support/layout_errors.dart';

/// A check's body on the Mac (`docs/macos-overview.md` §6, slice 5a): this
/// week, So far and the year at the start, its weeks at the end, where the
/// detail fits two columns; the phone's order in one where it does not.
void main() {
  /// The detail of a window 1280 and of one 700 wide.
  const wide = 739.0;
  const narrow = 400.0;

  setUpAll(() async {
    await initializeDateFormatting();
    await loadGoldenFonts();
  });
  setUp(publishCheckCategories);
  tearDown(() => CalendarCategories.updateCache(const []));

  final asked = <DateTime>[];
  final steps = <int>[];
  setUp(() {
    asked.clear();
    steps.clear();
  });

  Future<void> show(
    WidgetTester tester, {
    CheckDetailShown? state,
    double width = wide,
    double height = 900,
    Locale locale = const Locale('en'),
    double scale = 1,
  }) async {
    useMacLayout(tester, surface: Size(width, height));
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
        home: CheckDetailScreen(
          state: state ?? CheckDetailFixture.shown(),
          onOpenPeriod: (period) => asked.add(period.start),
          onYearStepped: steps.add,
        ),
      ),
    );
    await tester.pump();
  }

  Finder byId(String id) => find.bySemanticsIdentifier(id);
  Finder now() => byId(SemanticsIds.checkDetailRule(0));
  Finder since() => byId(SemanticsIds.checkDetailSince);
  Finder year() => byId(SemanticsIds.checkDetailNavTitle);
  Finder strip() => byId(SemanticsIds.checkDetailStrip);
  Finder week() =>
      byId(SemanticsIds.checkDetailPeriod(DateTime.utc(2026, 12, 7)));
  final body = find.byType(CalendarCheckDetailBody);

  int columnsOf(WidgetTester tester) =>
      tester.widget<SliverCardColumns>(find.byType(SliverCardColumns)).end ==
          null
      ? 1
      : 2;

  group('two columns', () {
    testWidgets('this week, So far and the year stand at the start, the weeks '
        'at the end, from one top', (tester) async {
      await show(tester);
      expect(columnsOf(tester), 2);
      final start = tester.getRect(now());
      final end = tester.getRect(week());
      expect((start.left, start.width), (22, 335));
      expect((end.left, end.width), (22 + 335 + 25, 335));
      expect(end.top, start.top);
      for (final group in [since(), strip()]) {
        final rect = tester.getRect(group);
        expect((rect.left, rect.width), (start.left, start.width));
      }
      expect(
        tester.getTopLeft(since()).dy,
        lessThan(tester.getTopLeft(year()).dy),
      );
      expect(
        tester.getTopLeft(year()).dy,
        lessThan(tester.getTopLeft(strip()).dy),
      );
    });

    testWidgets('from 708 of width, in columns of at most 520', (tester) async {
      await show(tester, width: 707);
      expect(columnsOf(tester), 1);
      await show(tester, width: 708);
      expect(columnsOf(tester), 2);
      expect(tester.getSize(week()).width, 320);
      await show(tester, width: 1500);
      expect(tester.getSize(week()).width, 520);
      expect(tester.getTopLeft(week()).dx, 22 + 520 + 24);
    });

    for (final width in [narrow, 640.0, 708.0, wide, 901.0, 1500.0]) {
      testWidgets('the captions are measured by the column they are in, in a '
          'body of $width', (tester) async {
        await show(tester, width: width);
        expect(
          tester
              .widget<CalendarCheckYearStripRow>(
                find.byType(CalendarCheckYearStripRow),
              )
              .captionWidth,
          tester
              .getSize(
                find.descendant(
                  of: strip(),
                  matching: find.byType(CalendarCheckStrip),
                ),
              )
              .width,
        );
      });
    }

    testWidgets('scroll as one', (tester) async {
      await show(tester, height: 500);
      final before = (tester.getRect(since()).top, tester.getRect(week()).top);
      await tester.drag(body, const Offset(0, -30));
      await tester.pump();
      final after = (tester.getRect(since()).top, tester.getRect(week()).top);
      expect(after.$1, lessThan(before.$1));
      expect(after.$1 - before.$1, moreOrLessEquals(after.$2 - before.$2));
    });

    testWidgets('Tab goes down the start column, its strip the last of it, '
        'then to the weeks', (tester) async {
      await show(tester);
      for (var i = 0; i < 20; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        if (FocusManager.instance.primaryFocus?.debugLabel == 'Check strip') {
          break;
        }
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(asked, [DateTime.utc(2026, 12, 7)]);
    });

    testWidgets('a daily check\'s month comes to the top of the end column', (
      tester,
    ) async {
      await show(
        tester,
        state: CheckDetailFixture.shown(
          of: CheckDetailFixture.check(period: TargetPeriod.day),
          year: CheckDetailFixture.days,
        ),
      );
      final marks = tester.getRect(
        find.descendant(of: strip(), matching: find.byType(CalendarCheckStrip)),
      );
      await tester.tapAt(
        Offset(
          marks.left +
              (DateTime.october - 0.5) * marks.width / DateTime.monthsPerYear,
          marks.center.dy,
        ),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      final label = tester.getRect(
        find.text(FormSectionLabel.capitals('October')),
      );
      expect(label.left, greaterThan(wide / 2));
      expect(label.top, inInclusiveRange(0, tester.getTopLeft(body).dy + 48));
    });
  });

  group('one column', () {
    testWidgets('in the smallest window has the phone\'s order', (
      tester,
    ) async {
      await show(tester, width: narrow);
      expect(columnsOf(tester), 1);
      final tops = [
        for (final group in [now(), since(), year(), strip(), week()])
          tester.getTopLeft(group).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(tester.getRect(week()).width, narrow - 2 * 22);
      expect(tester.getRect(week()).left, 22);
    });

    final check = CheckDetailFixture.check();
    CheckDetailShown without({
      CheckBlock? block,
      CalendarCheck? of,
      CheckPeriodResult? now,
    }) => CheckDetailShown(
      check: of ?? check,
      kind: (of ?? check).shape,
      today: CheckDetailFixture.today,
      appearance: const CalendarAppearance(),
      hapticFeedback: false,
      categoriesRevision: 0,
      block: block,
      now: now,
      since: DateTime.utc(2027, 1, 4),
    );
    final once = CalendarCheck(
      id: 'o',
      once: true,
      start: CheckStart.date,
      startDay: DateTime.utc(2026, 12),
      endDay: DateTime.utc(2026, 12, 30),
      rules: const [CheckDetailFixture.rule],
      createdAt: CheckDetailFixture.since,
    );
    for (final (name, state) in [
      ('one that has to be repaired', without(block: CheckBlock.pattern)),
      ('one still to begin', without()),
      (
        'a one-time one',
        without(of: once, now: CheckDetailFixture.weeks.periods.last),
      ),
    ]) {
      testWidgets('is all a check without a year has: $name', (tester) async {
        await show(tester, state: state, width: 1500);
        expect(columnsOf(tester), 1);
        expect(find.byType(CalendarCheckYearStripRow), findsNothing);
        final group = tester.getRect(find.byType(FormRowGroup).first);
        expect((group.left, group.width), (22, 640));
      });
    }
  });

  group('a read under way in two columns', () {
    testWidgets('dims both but the year and the weeks\' label, and moves '
        'nothing to another parent', (tester) async {
      await show(tester);
      final kept = [
        for (final finder in [now(), since(), year(), strip(), week()])
          tester.element(finder),
      ];
      final rects = [
        for (final finder in [now(), since(), year(), strip(), week()])
          tester.getRect(finder),
      ];
      await show(tester, state: CheckDetailFixture.shown(reading: true));
      await tester.pump(ReportMetrics.refoldDimDelay);
      await tester.pump(CheckMetrics.readingCueDelay);
      final dimmed = find.byWidgetPredicate(
        (w) => w is SliverOpacity && w.opacity == ReportMetrics.refoldOpacity,
      );
      expect(dimmed, findsNWidgets(3));
      bool isDim(Finder finder) =>
          find.ancestor(of: finder, matching: dimmed).evaluate().isNotEmpty;
      expect(
        [now(), since(), strip(), week()].map(isDim),
        everyElement(isTrue),
      );
      expect(isDim(year()), isFalse);
      final cue = find.text(FormSectionLabel.capitals('Reading…'));
      expect(cue, findsOneWidget);
      expect(isDim(cue), isFalse);
      expect(tester.getTopLeft(cue).dx, greaterThan(wide / 2));
      expect(columnsOf(tester), 2);

      await tester.tap(week(), warnIfMissed: false);
      expect(asked, isEmpty);
      await tester.tap(byId(SemanticsIds.checkDetailNavPrevious));
      expect(steps, [-1]);

      await show(tester);
      expect(dimmed, findsNothing);
      expect([
        for (final finder in [now(), since(), year(), strip(), week()])
          tester.element(finder),
      ], kept);
      expect([
        for (final finder in [now(), since(), year(), strip(), week()])
          tester.getRect(finder),
      ], rects);
    });

    testWidgets('the year keeps its column before its first read', (
      tester,
    ) async {
      final shown = CheckDetailFixture.shown();
      await show(
        tester,
        state: CheckDetailShown(
          check: shown.check,
          kind: shown.kind,
          today: shown.today,
          appearance: shown.appearance,
          hapticFeedback: false,
          categoriesRevision: 0,
          now: shown.now,
          since: shown.since,
          reading: true,
        ),
      );
      expect(columnsOf(tester), 2);
      final before = tester.getRect(since());
      await show(tester);
      expect(tester.getRect(since()), before);
    });
  });

  testWidgets('crossing the width of two columns keeps the mark the keys are '
      'on', (tester) async {
    await show(tester);
    for (
      var i = 0;
      i < 20 && FocusManager.instance.primaryFocus?.debugLabel != 'Check strip';
      i++
    ) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    final first = byId(SemanticsIds.checkDetailMark(CheckDetailFixture.since));
    expect(first, findsOneWidget);
    await show(tester, width: narrow);
    expect(columnsOf(tester), 1);
    expect(first, findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'Check strip');
    await show(tester);
    expect(first, findsOneWidget);
  });

  for (final locale in ['en', 'de', 'ro']) {
    for (final width in [narrow, wide]) {
      testWidgets('at 2.0 in $locale a body of $width holds its year', (
        tester,
      ) async {
        final errors = await layoutErrorsDuring(() async {
          await show(
            tester,
            locale: Locale(locale),
            scale: 2,
            width: width,
            height: 1600,
          );
          await tester.drag(body, const Offset(0, -900));
          await tester.pump();
        });
        expect(errors, isEmpty);
        expect(columnsOf(tester), width == wide ? 2 : 1);
        expect(find.byType(CalendarCheckPeriodRow), findsWidgets);
      });
    }
  }
}
