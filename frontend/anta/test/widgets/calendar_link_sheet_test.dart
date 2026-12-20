import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_link_plan.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/widgets/calendar_link_sheet.dart';
import 'package:anta/widgets/form_rows.dart' show FormCaptionSlot;

import '../goldens/support/golden_fonts.dart';
import 'support/link_sheet_robot.dart';

class _Outcome {
  CalendarLinkSheetResult? result;
  bool returned = false;
}

const _calendar = CalendarViewPage.calendar;
const _overview = CalendarViewPage.overview;
const _report = CalendarViewPage.report;
const _checks = CalendarViewPage.checks;

/// The link sheet (§10.3 of `docs/calendar-linked-views-roadmap.md`)
/// through [LinkSheetRobot]: the four pages and when each is disabled, the
/// two parts and Filters held off by Checks, the three captions and their
/// fixed slots, Start with exactly when the planner would take a side,
/// Remove, Save's hold and its hints, the leave guard on every exit, and
/// what each exit hands back.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = AppLocalizationsEn();

  CalendarLinkFilters stored({
    CalendarGridFilters grid = const CalendarGridFilters(),
    CalendarGridFilters overview = const CalendarGridFilters(),
  }) => (
    grid: grid,
    overview: overview,
    overviewLegacy: const <String>{},
    report: const <String>{},
  );

  Future<_Outcome> open(
    WidgetTester tester, {
    CalendarViewLinks links = CalendarViewLinks.none,
    CalendarLinkFilters? filters,
    CalendarViewLink? initial,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    Size size = const Size(800, 1400),
    Future<void> Function()? categoriesReady,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final outcome = _Outcome();
    await tester.pumpWidget(
      MaterialApp(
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
            builder: (context) => TextButton(
              onPressed: () async {
                outcome.result = await CalendarLinkSheet.show(
                  context,
                  links: links,
                  filters: filters ?? stored(),
                  initial: initial,
                  categoriesReady: categoriesReady ?? () async {},
                );
                outcome.returned = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return outcome;
  }

  CalendarLinkSaved savedFrom(_Outcome outcome) {
    expect(outcome.returned, isTrue);
    expect(outcome.result, isA<CalendarLinkSaved>());
    return outcome.result! as CalendarLinkSaved;
  }

  group('a new link', () {
    testWidgets('opens on four enabled pages, both parts ticked, Pick two '
        'pages, and Save held with that reason; no Start with, no Remove', (
      tester,
    ) async {
      await open(tester);
      final robot = LinkSheetRobot(tester);

      expect(robot.title, l10n.linkSheetNew);
      for (final page in CalendarViewPage.values) {
        expect(robot.isChecked(LinkSheetRobot.page(page)), isFalse);
        expect(robot.isEnabled(LinkSheetRobot.page(page)), isTrue);
      }
      expect(robot.isChecked(LinkSheetRobot.filters), isTrue);
      expect(robot.isChecked(LinkSheetRobot.period), isTrue);
      expect(robot.pagesCaption, l10n.linkSheetPickTwo);
      expect(robot.shareCaption, l10n.linkSheetBothWays);
      expect(robot.canSave, isFalse);
      expect(robot.saveHint, l10n.linkSheetPickTwo);
      expect(robot.startWithRows, isEmpty);
      expect(robot.has(LinkSheetRobot.startWith(_calendar)), isFalse);
      expect(robot.has('link-sheet-remove'), isFalse);
      expect(robot.has('link-sheet-pair'), isFalse);
    });

    testWidgets('one page: Pick one more page; two: the others disabled, '
        'Save enabled, and it hands back the pair with both parts', (
      tester,
    ) async {
      final outcome = await open(tester);
      final robot = LinkSheetRobot(tester);

      await robot.tick(_report);
      expect(robot.pagesCaption, l10n.linkSheetPickOne);
      expect(robot.saveHint, l10n.linkSheetPickOne);
      expect(robot.canSave, isFalse);

      await robot.tick(_calendar);
      expect(robot.pagesCaption, l10n.linkSheetTwoPages);
      expect(robot.canSave, isTrue);
      expect(robot.saveHint, isNull);
      expect(robot.shareCaption, l10n.linkSheetNoOtherPage);
      expect(robot.isEnabled(LinkSheetRobot.page(_overview)), isFalse);
      expect(robot.isEnabled(LinkSheetRobot.page(_checks)), isFalse);
      // A ticked row is never disabled.
      expect(robot.isEnabled(LinkSheetRobot.page(_report)), isTrue);

      await robot.save();
      final saved = savedFrom(outcome);
      expect(
        saved.link,
        CalendarViewLink(_calendar, _report, filters: true, period: true),
      );
      expect(saved.startWith, isNull);
    });

    testWidgets('a page ticked disables the pages it is linked with already, '
        'and the caption names them', (tester) async {
      await open(
        tester,
        links: CalendarViewLinks.of([
          CalendarViewLink(_calendar, _overview, period: true),
          CalendarViewLink(_calendar, _checks, period: true),
        ]),
      );
      final robot = LinkSheetRobot(tester);

      await robot.tick(_calendar);

      expect(robot.isEnabled(LinkSheetRobot.page(_overview)), isFalse);
      expect(robot.isEnabled(LinkSheetRobot.page(_checks)), isFalse);
      expect(robot.isEnabled(LinkSheetRobot.page(_report)), isTrue);
      // The ticked page stays enabled, so it can always be unticked.
      expect(robot.isEnabled(LinkSheetRobot.page(_calendar)), isTrue);
      expect(
        robot.pagesCaption,
        l10n.linkSheetAlreadyLinked('Calendar', 'Overview and Checks'),
      );
    });

    testWidgets('a disabled page row says why on its own node; an enabled one '
        'carries no hint', (tester) async {
      final handle = tester.ensureSemantics();
      await open(
        tester,
        links: CalendarViewLinks.of([
          CalendarViewLink(_calendar, _overview, period: true),
        ]),
      );
      final robot = LinkSheetRobot(tester);
      String hintOf(CalendarViewPage page) => tester
          .getSemantics(find.bySemanticsIdentifier(LinkSheetRobot.page(page)))
          .getSemanticsData()
          .hint;

      await robot.tick(_calendar);
      expect(robot.isEnabled(LinkSheetRobot.page(_overview)), isFalse);
      expect(hintOf(_overview), robot.pagesCaption);
      expect(hintOf(_report), isEmpty);
      expect(hintOf(_calendar), isEmpty);

      await robot.tick(_report);
      expect(hintOf(_checks), l10n.linkSheetTwoPages);
      handle.dispose();
    });

    testWidgets('with nothing ticked, a page linked with all three others is '
        'disabled and the caption says why', (tester) async {
      await open(
        tester,
        links: CalendarViewLinks.of([
          CalendarViewLink(_calendar, _overview, period: true),
          CalendarViewLink(_calendar, _report, period: true),
          CalendarViewLink(_calendar, _checks, period: true),
        ]),
      );
      final robot = LinkSheetRobot(tester);

      expect(robot.isEnabled(LinkSheetRobot.page(_calendar)), isFalse);
      expect(robot.isEnabled(LinkSheetRobot.page(_overview)), isTrue);
      expect(robot.pagesCaption, l10n.linkSheetLinkedWithAll('Calendar'));
    });

    testWidgets('Checks holds Filters off and unticked, says so, and gives '
        'the wish back when it is unticked; Save never shares Filters with '
        'Checks', (tester) async {
      final outcome = await open(tester);
      final robot = LinkSheetRobot(tester);

      await robot.tick(_report);
      await robot.tick(_checks);
      expect(robot.isChecked(LinkSheetRobot.filters), isFalse);
      expect(robot.isEnabled(LinkSheetRobot.filters), isFalse);
      expect(
        robot.shareCaption,
        '${l10n.linkSheetChecksPeriodOnly} ${l10n.linkSheetNoOtherPage}',
      );

      await robot.tick(_checks);
      expect(robot.isChecked(LinkSheetRobot.filters), isTrue);
      expect(robot.isEnabled(LinkSheetRobot.filters), isTrue);

      await robot.tick(_checks);
      await robot.save();
      expect(
        savedFrom(outcome).link,
        CalendarViewLink(_report, _checks, period: true),
      );
    });

    testWidgets('Checks with only Filters wished for has no part: Save held, '
        'and both the caption and the hint name the period, never the '
        'Filters row that cannot be ticked', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      final robot = LinkSheetRobot(tester);
      await robot.tap(LinkSheetRobot.period);
      await robot.tick(_overview);
      await robot.tick(_checks);

      expect(robot.canSave, isFalse);
      expect(robot.saveHint, l10n.linkSheetChecksPeriodOnly);
      expect(robot.shareCaption, l10n.linkSheetChecksPeriodOnly);
      expect(robot.isEnabled(LinkSheetRobot.filters), isFalse);
      expect(
        tester
            .getSemantics(find.bySemanticsIdentifier(LinkSheetRobot.filters))
            .getSemanticsData()
            .hint,
        l10n.linkSheetChecksPeriodOnly,
      );
      handle.dispose();
    });

    testWidgets('no part ticked: Save held with Tick Filters or Period', (
      tester,
    ) async {
      await open(tester);
      final robot = LinkSheetRobot(tester);
      await robot.tick(_calendar);
      await robot.tick(_overview);
      await robot.tap(LinkSheetRobot.filters);
      await robot.tap(LinkSheetRobot.period);

      expect(robot.canSave, isFalse);
      expect(robot.saveHint, l10n.linkSheetPickPart);
      expect(robot.shareCaption, l10n.linkSheetPickPart);
    });

    testWidgets('the share caption names who else the chain joins, each '
        'with what it shares', (tester) async {
      await open(
        tester,
        links: CalendarViewLinks.of([
          CalendarViewLink(_calendar, _overview, filters: true, period: true),
          CalendarViewLink(_overview, _checks, period: true),
        ]),
      );
      final robot = LinkSheetRobot(tester);

      await robot.tick(_overview);
      await robot.tick(_report);

      expect(
        robot.shareCaption,
        l10n.linkSheetAlsoJoins(
          '${l10n.linkSheetJoinedPage('Calendar', l10n.linkPartsBothInline)}, '
          '${l10n.linkSheetJoinedPage('Checks', l10n.linkPartPeriodInline)}',
        ),
      );

      await robot.tap(LinkSheetRobot.period);
      expect(
        robot.shareCaption,
        l10n.linkSheetAlsoJoins(
          l10n.linkSheetJoinedPage('Calendar', l10n.linkPartFiltersInline),
        ),
      );
    });

    for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
      for (final scale in const [1.0, 2.0]) {
        testWidgets('${locale.languageCode} at $scale: both caption slots keep '
            'one height through the longest texts a draft can reach, and are '
            'no taller than those', (tester) async {
          // Real glyphs: the test font's square ones wrap where a phone's
          // Roboto does not, and the share slot is pinned in dp below.
          await tester.runAsync(loadGoldenFonts);
          List<double>? first;
          // The tallest caption each slot has drawn, by its identifier.
          final drawn = <String, double>{};
          void check(String state) {
            final now = [
              for (final element in find.byType(FormCaptionSlot).evaluate())
                tester.getSize(find.byWidget(element.widget)).height,
            ];
            first ??= now;
            expect(now, hasLength(2), reason: state);
            expect(now, first, reason: state);
            for (final id in const [
              SemanticsIds.linkSheetPagesCaption,
              SemanticsIds.linkSheetShareCaption,
            ]) {
              final height = tester
                  .getSize(find.bySemanticsIdentifier(id))
                  .height;
              drawn[id] = math.max(drawn[id] ?? 0, height);
            }
          }

          Future<LinkSheetRobot> openOn(List<CalendarViewLink> links) async {
            await tester.pumpWidget(const SizedBox.shrink());
            await open(
              tester,
              links: CalendarViewLinks.of(links),
              locale: locale,
              textScale: scale,
              size: const Size(360, 1400),
            );
            return LinkSheetRobot(tester);
          }

          var robot = await openOn(const []);
          check('Pick two pages');
          await robot.tick(_overview);
          check('Pick one more page');

          // Every pair but Report–Checks: the Calendar and the Overview, the
          // two longest names, are linked with every page — the most a new
          // link can meet.
          robot = await openOn([
            CalendarViewLink(_calendar, _overview, period: true),
            CalendarViewLink(_calendar, _report, period: true),
            CalendarViewLink(_calendar, _checks, period: true),
            CalendarViewLink(_overview, _report, period: true),
            CalendarViewLink(_overview, _checks, period: true),
          ]);
          check('linked with every page: two pages');
          await robot.tick(_report);
          check('already linked: two pages');
          await robot.tick(_checks);
          check('two pages');

          // Two pages joined, one for both parts, the other for its period.
          robot = await openOn([
            CalendarViewLink(_overview, _report, filters: true, period: true),
            CalendarViewLink(_report, _checks, period: true),
          ]);
          await robot.tick(_calendar);
          await robot.tick(_overview);
          check('also joins two pages');

          // With Checks a side: two pages joined for the period, after the
          // Checks sentence; then no part at all.
          robot = await openOn([
            CalendarViewLink(_calendar, _report, period: true),
            CalendarViewLink(_overview, _report, period: true),
          ]);
          await robot.tick(_report);
          await robot.tick(_checks);
          check('Checks joins two pages');
          await robot.tap(LinkSheetRobot.period);
          check('Checks with no part');

          final [pages, share] = first!;
          expect(pages, drawn[SemanticsIds.linkSheetPagesCaption]);
          expect(share, drawn[SemanticsIds.linkSheetShareCaption]);
          // ignore: avoid_print
          print('slots ${locale.languageCode} $scale: $first');
          // The longest share caption, Checks joining two pages, takes two
          // lines on a 360-wide phone: the record's 26 and 116 dp were
          // sized over a shorter one.
          if (locale.languageCode == 'en' && scale == 1.0) {
            expect(share, moreOrLessEquals(44, epsilon: 1));
          }
          if (locale.languageCode == 'de' && scale == 2.0) {
            expect(share, moreOrLessEquals(188, epsilon: 1));
          }
        });
      }
    }

    testWidgets('a page row is 48 dp', (tester) async {
      await open(tester);
      for (final page in CalendarViewPage.values) {
        expect(
          tester
              .getSize(
                LinkSheetRobot(tester).checkRow(LinkSheetRobot.page(page)),
              )
              .height,
          FormMetrics.rowMinHeight,
        );
      }
    });
  });

  group('Start with', () {
    testWidgets('shown when Filters would join sides that differ, preset to '
        'the side holding the Calendar when both filter (M), each row naming '
        'its side and what it filters', (tester) async {
      await open(
        tester,
        filters: stored(
          grid: const CalendarGridFilters(trackedOnly: true),
          overview: const CalendarGridFilters(moneyOnly: true),
        ),
      );
      final robot = LinkSheetRobot(tester);
      await robot.tick(_calendar);
      await robot.tick(_overview);

      final rows = robot.startWithRows;
      expect(rows.map((row) => row.label), ['Calendar', 'Overview']);
      expect(rows.map((row) => row.caption), [
        l10n.calendarFilterTracked,
        l10n.calendarFilterWithMoney,
      ]);
      expect(robot.isChecked(LinkSheetRobot.startWith(_calendar)), isTrue);
      expect(robot.isChecked(LinkSheetRobot.startWith(_overview)), isFalse);
      for (final page in const [_calendar, _overview]) {
        expect(
          tester.getSize(robot.checkRow(LinkSheetRobot.startWith(page))).height,
          FormMetrics.twoLineRowMinHeight,
        );
      }
    });

    testWidgets('the pick is handed back with the link', (tester) async {
      final outcome = await open(
        tester,
        filters: stored(
          grid: const CalendarGridFilters(trackedOnly: true),
          overview: const CalendarGridFilters(moneyOnly: true),
        ),
      );
      final robot = LinkSheetRobot(tester);
      await robot.tick(_calendar);
      await robot.tick(_overview);

      await robot.tap(LinkSheetRobot.startWith(_overview));
      expect(robot.isChecked(LinkSheetRobot.startWith(_overview)), isTrue);
      expect(robot.isChecked(LinkSheetRobot.startWith(_calendar)), isFalse);

      await robot.save();
      final saved = savedFrom(outcome);
      expect(
        saved.link,
        CalendarViewLink(_calendar, _overview, filters: true, period: true),
      );
      expect(saved.startWith, _overview);
    });

    testWidgets('the preset is the one side that filters; the other reads '
        'No filters', (tester) async {
      final outcome = await open(
        tester,
        filters: stored(overview: const CalendarGridFilters(moneyOnly: true)),
      );
      final robot = LinkSheetRobot(tester);
      await robot.tick(_calendar);
      await robot.tick(_overview);

      expect(
        robot.captionOf(LinkSheetRobot.startWith(_calendar)),
        l10n.linkSheetNoFilters,
      );
      expect(robot.isChecked(LinkSheetRobot.startWith(_overview)), isTrue);

      await robot.save();
      expect(savedFrom(outcome).startWith, _overview);
    });

    testWidgets('gone with Filters unticked, and never shown when the sides '
        'agree', (tester) async {
      final outcome = await open(
        tester,
        filters: stored(grid: const CalendarGridFilters(trackedOnly: true)),
      );
      final robot = LinkSheetRobot(tester);
      await robot.tick(_calendar);
      await robot.tick(_overview);
      expect(robot.startWithRows, hasLength(2));

      await robot.tap(LinkSheetRobot.filters);
      expect(robot.startWithRows, isEmpty);

      await robot.save();
      final saved = savedFrom(outcome);
      expect(saved.link, CalendarViewLink(_calendar, _overview, period: true));
      expect(saved.startWith, isNull);
    });

    testWidgets('sides that show the same are not asked about', (tester) async {
      await open(
        tester,
        filters: stored(
          grid: const CalendarGridFilters(trackedOnly: true),
          overview: const CalendarGridFilters(trackedOnly: true),
        ),
      );
      final robot = LinkSheetRobot(tester);
      await robot.tick(_calendar);
      await robot.tick(_overview);

      expect(robot.startWithRows, isEmpty);
    });

    testWidgets('a side of two pages is named by both', (tester) async {
      await open(
        tester,
        links: CalendarViewLinks.of([
          CalendarViewLink(_calendar, _report, filters: true),
        ]),
        filters: stored(
          grid: const CalendarGridFilters(trackedOnly: true),
          overview: const CalendarGridFilters(moneyOnly: true),
        ),
      );
      final robot = LinkSheetRobot(tester);
      await robot.tick(_overview);
      await robot.tick(_report);

      expect(robot.startWithRows.map((row) => row.label), [
        'Calendar and Report',
        'Overview',
      ]);
    });

    testWidgets('a change of the parts or the pages clears the pick, so Start '
        'with comes back on its preset', (tester) async {
      await open(
        tester,
        links: CalendarViewLinks.of([
          CalendarViewLink(_overview, _report, period: true),
        ]),
        filters: stored(
          grid: const CalendarGridFilters(trackedOnly: true),
          overview: const CalendarGridFilters(moneyOnly: true),
        ),
      );
      final robot = LinkSheetRobot(tester);
      await robot.tick(_calendar);
      await robot.tick(_overview);

      await robot.tap(LinkSheetRobot.startWith(_overview));
      expect(robot.isChecked(LinkSheetRobot.startWith(_overview)), isTrue);
      await robot.tap(LinkSheetRobot.period);
      expect(robot.startWithRows, hasLength(2));
      expect(robot.isChecked(LinkSheetRobot.startWith(_calendar)), isTrue);

      await robot.tap(LinkSheetRobot.startWith(_overview));
      await robot.tick(_overview);
      await robot.tick(_overview);
      expect(robot.isChecked(LinkSheetRobot.startWith(_calendar)), isTrue);
    });

    testWidgets('a pick undone, and a pick cleared with the pages it asked '
        'about, leave nothing to discard', (tester) async {
      await open(
        tester,
        filters: stored(
          grid: const CalendarGridFilters(trackedOnly: true),
          overview: const CalendarGridFilters(moneyOnly: true),
        ),
      );
      final robot = LinkSheetRobot(tester);
      await robot.tick(_calendar);
      await robot.tick(_overview);
      await robot.tap(LinkSheetRobot.startWith(_overview));
      await robot.tap(LinkSheetRobot.startWith(_calendar));
      await robot.tick(_calendar);
      await robot.tick(_overview);
      await robot.close();
      expect(robot.isAskingToDiscard, isFalse);
      expect(robot.isOpen, isFalse);

      await open(
        tester,
        filters: stored(
          grid: const CalendarGridFilters(trackedOnly: true),
          overview: const CalendarGridFilters(moneyOnly: true),
        ),
      );
      await robot.tick(_calendar);
      await robot.tick(_overview);
      await robot.tap(LinkSheetRobot.startWith(_overview));
      await robot.tick(_overview);
      await robot.tick(_calendar);
      await robot.close();
      expect(robot.isAskingToDiscard, isFalse);
      expect(robot.isOpen, isFalse);
    });

    testWidgets('an edit that turns Filters on between sides that differ asks '
        'Start with, and hands the pick back', (tester) async {
      final link = CalendarViewLink(_calendar, _overview, period: true);
      final outcome = await open(
        tester,
        links: CalendarViewLinks.of([link]),
        initial: link,
        filters: stored(
          grid: const CalendarGridFilters(trackedOnly: true),
          overview: const CalendarGridFilters(moneyOnly: true),
        ),
      );
      final robot = LinkSheetRobot(tester);
      expect(robot.startWithRows, isEmpty);

      await robot.tap(LinkSheetRobot.filters);
      expect(robot.startWithRows.map((row) => row.label), [
        'Calendar',
        'Overview',
      ]);
      await robot.tap(LinkSheetRobot.startWith(_overview));
      await robot.save();

      final saved = savedFrom(outcome);
      expect(
        saved.link,
        CalendarViewLink(_calendar, _overview, filters: true, period: true),
      );
      expect(saved.startWith, _overview);
    });
  });

  group('an edited link', () {
    final link = CalendarViewLink(_calendar, _overview, period: true);

    testWidgets('names its pair in a read row and offers Remove', (
      tester,
    ) async {
      await open(tester, links: CalendarViewLinks.of([link]), initial: link);
      final robot = LinkSheetRobot(tester);

      expect(robot.title, l10n.linkSheetEdit);
      expect(robot.has('link-sheet-pair'), isTrue);
      expect(find.text('Calendar and Overview'), findsOneWidget);
      expect(robot.has(LinkSheetRobot.page(_calendar)), isFalse);
      expect(robot.isChecked(LinkSheetRobot.filters), isFalse);
      expect(robot.isChecked(LinkSheetRobot.period), isTrue);
      expect(robot.has('link-sheet-remove'), isTrue);
      expect(robot.canSave, isTrue);
    });

    testWidgets('an edited Checks link draws Filters disabled and unticked', (
      tester,
    ) async {
      final checksLink = CalendarViewLink(_report, _checks, period: true);
      await open(
        tester,
        links: CalendarViewLinks.of([checksLink]),
        initial: checksLink,
      );
      final robot = LinkSheetRobot(tester);

      expect(robot.isChecked(LinkSheetRobot.filters), isFalse);
      expect(robot.isEnabled(LinkSheetRobot.filters), isFalse);
      expect(robot.isChecked(LinkSheetRobot.period), isTrue);
      expect(
        robot.shareCaption,
        '${l10n.linkSheetChecksPeriodOnly} ${l10n.linkSheetNoOtherPage}',
      );
    });

    testWidgets('Save with nothing changed hands back nothing (N)', (
      tester,
    ) async {
      final outcome = await open(
        tester,
        links: CalendarViewLinks.of([link]),
        initial: link,
      );

      await LinkSheetRobot(tester).save();

      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
    });

    testWidgets('a part changed is handed back', (tester) async {
      final outcome = await open(
        tester,
        links: CalendarViewLinks.of([link]),
        initial: link,
      );
      final robot = LinkSheetRobot(tester);

      await robot.tap(LinkSheetRobot.filters);
      await robot.save();

      expect(
        savedFrom(outcome).link,
        CalendarViewLink(_calendar, _overview, filters: true, period: true),
      );
    });

    testWidgets('Remove asks; a cancel stays, a yes hands the link back', (
      tester,
    ) async {
      final outcome = await open(
        tester,
        links: CalendarViewLinks.of([link]),
        initial: link,
      );
      final robot = LinkSheetRobot(tester);

      await robot.tap('link-sheet-remove');
      expect(robot.isAskingToRemove, isTrue);
      expect(find.text(l10n.linkRemoveConfirmTitle), findsOneWidget);
      expect(
        find.text(l10n.linkRemoveConfirmBody('Calendar and Overview')),
        findsOneWidget,
      );
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sheetCancel));
      await tester.pumpAndSettle();
      expect(robot.isOpen, isTrue);
      expect(outcome.returned, isFalse);

      await robot.remove(confirm: false);
      expect(robot.isAskingToRemove, isFalse);
      expect(robot.isOpen, isTrue);
      expect(outcome.returned, isFalse);

      await robot.remove();
      expect(outcome.returned, isTrue);
      expect(outcome.result, isA<CalendarLinkRemoved>());
      expect((outcome.result! as CalendarLinkRemoved).link, link);
    });
  });

  group('leaving', () {
    testWidgets('a clean sheet closes at once by ✕, back, the scrim and a '
        'drag, with nothing', (tester) async {
      for (final exit in <Future<void> Function(LinkSheetRobot)>[
        (robot) => robot.close(),
        (robot) => robot.systemBack(),
        (robot) => robot.tapBarrier(),
        (robot) => robot.dragDown(),
      ]) {
        final outcome = await open(tester);
        final robot = LinkSheetRobot(tester);
        await exit(robot);
        expect(robot.isAskingToDiscard, isFalse);
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull);
      }
    });

    testWidgets('a dirty sheet asks on ✕, back, the scrim and a drag; Keep '
        'editing stays with the draft, Discard leaves with nothing', (
      tester,
    ) async {
      final outcome = await open(tester);
      final robot = LinkSheetRobot(tester);
      await robot.tick(_overview);

      for (final exit in <Future<void> Function()>[
        robot.close,
        robot.systemBack,
        robot.tapBarrier,
        robot.dragDown,
      ]) {
        await exit();
        expect(robot.isAskingToDiscard, isTrue);
        await robot.keepEditing();
        expect(robot.isOpen, isTrue);
        expect(robot.isChecked(LinkSheetRobot.page(_overview)), isTrue);
      }

      await robot.close();
      await robot.discard();
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
    });

    testWidgets('a part unticked and ticked again is clean again', (
      tester,
    ) async {
      final outcome = await open(tester);
      final robot = LinkSheetRobot(tester);
      await robot.tap(LinkSheetRobot.period);
      await robot.tap(LinkSheetRobot.period);

      await robot.close();
      expect(robot.isAskingToDiscard, isFalse);
      expect(outcome.returned, isTrue);
    });
  });

  group('Save and the catalogue', () {
    testWidgets('Save is held until the catalogue the sheet asked for at its '
        'open has loaded, then hands the link back at the tap', (tester) async {
      final catalogue = Completer<void>();
      var asked = 0;
      final outcome = await open(
        tester,
        categoriesReady: () {
          asked++;
          return catalogue.future;
        },
      );
      final robot = LinkSheetRobot(tester);
      await robot.tick(_calendar);
      await robot.tick(_report);
      expect(robot.canSave, isFalse);

      catalogue.complete();
      await tester.pumpAndSettle();
      expect(robot.canSave, isTrue);

      await robot.save();
      expect(asked, 1);
      expect(savedFrom(outcome).link.second, _report);
    });

    testWidgets('a catalogue that fails to load still lets Save through', (
      tester,
    ) async {
      final outcome = await open(
        tester,
        categoriesReady: () => Future<void>.error(StateError('no catalogue')),
      );
      final robot = LinkSheetRobot(tester);
      await robot.tick(_calendar);
      await robot.tick(_report);
      expect(robot.canSave, isTrue);

      await robot.save();
      expect(savedFrom(outcome).link.second, _report);
    });

    testWidgets('two fast taps on Save pop the sheet once and leave the page '
        'under it', (tester) async {
      final outcome = _Outcome();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => Scaffold(
                    body: Column(
                      children: [
                        const Text('under'),
                        TextButton(
                          onPressed: () async {
                            outcome.result = await CalendarLinkSheet.show(
                              context,
                              links: CalendarViewLinks.none,
                              filters: stored(),
                              categoriesReady: () async {},
                            );
                            outcome.returned = true;
                          },
                          child: const Text('open'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              child: const Text('push'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final robot = LinkSheetRobot(tester);
      await robot.tick(_calendar);
      await robot.tick(_report);

      final save = find.bySemanticsIdentifier(SemanticsIds.linkSheetSave);
      // Both inside one frame, before the leaving route ignores pointers.
      await tester.tap(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(savedFrom(outcome).link.second, _report);
      expect(find.text('under'), findsOneWidget);
    });
  });

  for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
    testWidgets('${locale.languageCode} at 200 % on a 360-wide phone lays out '
        'every state clean', (tester) async {
      await open(
        tester,
        locale: locale,
        textScale: 2.0,
        size: const Size(360, 780),
        links: CalendarViewLinks.of([
          CalendarViewLink(_calendar, _report, period: true),
        ]),
        filters: stored(
          grid: const CalendarGridFilters(trackedOnly: true),
          overview: const CalendarGridFilters(moneyOnly: true),
        ),
      );
      final robot = LinkSheetRobot(tester);
      expect(tester.takeException(), isNull);
      await robot.tick(_calendar);
      expect(tester.takeException(), isNull);
      await robot.tick(_overview);
      expect(robot.startWithRows, hasLength(2));
      expect(tester.takeException(), isNull);
      await robot.tick(_overview);
      await robot.tick(_checks);
      expect(tester.takeException(), isNull);
    });

    testWidgets('${locale.languageCode} at 200 % on a 360-wide phone lays out '
        'an edited link clean', (tester) async {
      final link = CalendarViewLink(_overview, _report, filters: true);
      await open(
        tester,
        locale: locale,
        textScale: 2.0,
        size: const Size(360, 780),
        links: CalendarViewLinks.of([link]),
        initial: link,
      );
      expect(tester.takeException(), isNull);
      await LinkSheetRobot(tester).tap('link-sheet-remove');
      expect(tester.takeException(), isNull);
    });
  }
}
