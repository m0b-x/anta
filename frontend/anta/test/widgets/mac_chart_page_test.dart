import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/chart_bloc.dart';
import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/pages/chart_page.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/shell_back_button.dart';
import 'package:anta/widgets/unified_app_bars.dart';

import 'support/chart_page_robot.dart';
import 'support/layout_errors.dart';
import 'support/seated_list_harness.dart';
import 'support/series_plot_robot.dart';
import 'support/shell_harness.dart';

/// A chart's page in the detail of the Mac's shell: the ranges in its toolbar,
/// the period under it, what ⋮ holds, and when it counts as in front
/// (`docs/macos-counters-charts-spec.md` §2 and §3, K9, K12 and K26).
void main() {
  final l10n = AppLocalizationsEn();
  final weight = weightChart();
  final measurements = measurementsChart();

  late FakeChartService service;
  late RecordingChartsBloc charts;
  late FakeChartBloc chart;
  late SeatedListHarness seated;

  /// How often the page has read the calendar's look.
  late int looksRead;

  setUpAll(() async {
    for (final language in ['en', 'de', 'ro']) {
      await initializeDateFormatting(language);
    }
  });

  /// The chart alone in the detail, beside the notes of Training.
  Future<void> pump(
    WidgetTester tester, {
    SavedChart? shown,
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    bool isOverNote = false,
  }) async {
    final asked = shown ?? weight;
    looksRead = 0;
    service = FakeChartService([asked, measurements]);
    charts = RecordingChartsBloc(service)..add(const ChartsOpened());
    chart = FakeChartBloc(readyOf(asked, chartDataOf([weightYear()])));
    addTearDown(
      () => tester.runAsync(() async {
        await chart.close();
        await charts.close();
        await service.dispose();
      }),
    );
    await tester.runAsync(pumpEventQueue);
    seated = SeatedListHarness();
    await seated.pump(
      tester,
      surface: surface,
      locale: locale,
      textScale: textScale,
      brightness: brightness,
    );
    await seated.openFolder(tester, 'training');
    if (isOverNote) {
      unawaited(
        AppNavigator.rootPush<void>(
          const Scaffold(appBar: SettingsAppBar(title: 'Morning weigh-ins')),
          destination: SeatedListHarness.notePlace('s1', folderId: 'training'),
          from: ShellColumn.list,
        ),
      );
      await SeatedListHarness.settle(tester);
    }
    unawaited(
      AppNavigator.rootPush<void>(
        ChartPage.forTesting(
          chart: asked,
          chartBloc: chart,
          chartsBloc: charts,
          flow: FakeChartSetupFlow(),
          calendarAppearance: () async {
            looksRead++;
            return const CalendarAppearance();
          },
        ),
        destination: NavDestination.chart(chartId: asked.id),
        from: isOverNote ? ShellColumn.detail : ShellColumn.list,
      ),
    );
    await SeatedListHarness.settle(tester);
    chart.events.clear();
  }

  Finder byId(String id) => find.bySemanticsIdentifier(id);
  final ranges = find.byType(SegmentedButton<ChartRange>);
  Rect detailOf(WidgetTester tester) => tester.getRect(find.byType(ChartPage));
  Rect buttonOf(WidgetTester tester, String id) => tester.getRect(
    find.descendant(of: byId(id), matching: find.byType(IconButton)),
  );
  Rect chipOf(WidgetTester tester) => tester.getRect(
    find.ancestor(
      of: byId(SemanticsIds.chartRangeCustom),
      matching: find.byType(FormCaptionSlot),
    ),
  );

  Future<void> flush(WidgetTester tester) async {
    await tester.runAsync(pumpEventQueue);
    await SeatedListHarness.settle(tester);
  }

  Future<void> openMore(WidgetTester tester) async {
    await tester.tap(byId(SemanticsIds.chartMore));
    await SeatedListHarness.settle(tester);
  }

  PopupMenuItem<Object?> itemOf(WidgetTester tester, String id) =>
      tester.widget<PopupMenuItem<Object?>>(
        find.ancestor(
          of: byId(id),
          matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
        ),
      );

  group('the toolbar', () {
    testWidgets('has the ranges in the middle of the detail, 320 by 28, and '
        'Edit and More at its end', (tester) async {
      await pump(tester);
      final detail = detailOf(tester);
      final switchAt = tester.getRect(ranges);
      expect(switchAt.width, ChartMetrics.rangeSegmentWidth * 5);
      expect(switchAt.height, ShellMetrics.toolbarButtonSize);
      expect(
        switchAt.center.dx,
        moreOrLessEquals(detail.center.dx, epsilon: 1),
      );
      final edit = buttonOf(tester, SemanticsIds.chartEdit);
      final more = buttonOf(tester, SemanticsIds.chartMore);
      expect(edit.size, const Size.square(ShellMetrics.toolbarButtonSize));
      expect(more.left - edit.right, ShellMetrics.toolbarDetailGap);
      expect(detail.right - more.right, ShellMetrics.toolbarDetailPadding.end);
      expect(
        tester.getRect(byId(SemanticsIds.chartTitle)).left - detail.left,
        ShellMetrics.toolbarDetailPadding.start,
      );
    });

    testWidgets('a press on a range shows it, and a step of the period selects '
        'none', (tester) async {
      await pump(tester);
      await tester.tap(byId(SemanticsIds.chartRange3M));
      expect(chart.events, [const ChartRangeChanged(ChartRange.m3)]);
      chart.show(
        readyOf(weight, chartDataOf([weightYear()]), range: ChartRange.m3),
      );
      await SeatedListHarness.settle(tester);
      await tester.tap(byId(SemanticsIds.chartWindowPrevious));
      await tester.pump();
      expect(
        chart.events.last,
        isA<ChartRangeChanged>().having(
          (event) => event.range,
          'range',
          ChartRange.custom,
        ),
      );
    });

    testWidgets('is worked by the keys alone', (tester) async {
      await pump(tester);
      bool isOn(String id) {
        final focused = FocusManager.instance.primaryFocus?.context;
        if (focused == null) return false;
        return find
            .descendant(
              of: find.byElementPredicate((e) => e == focused),
              matching: byId(id),
            )
            .evaluate()
            .isNotEmpty;
      }

      var steps = 0;
      while (!isOn(SemanticsIds.chartRange6M) && steps++ < 40) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(isOn(SemanticsIds.chartRange6M), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(chart.events.last, const ChartRangeChanged(ChartRange.m6));
    });

    for (final (width, isNamed) in [
      (700.0, false),
      (900.0, false),
      (1280.0, true),
    ]) {
      testWidgets('over a note ${isNamed ? 'names' : 'does not name'} it on '
          'the way back in a window of ${width.round()}, and the ranges stay '
          'whole', (tester) async {
        await pump(tester, isOverNote: true, surface: Size(width, 480));
        final back = tester.widget<ShellBackButton>(
          find.descendant(
            of: find.byType(ChartPage),
            matching: find.byType(ShellBackButton),
          ),
        );
        expect(back.title, 'Morning weigh-ins');
        expect(back.labelWidth, isNamed ? greaterThan(0) : 0);
        expect(
          tester.getSize(ranges).width,
          greaterThanOrEqualTo(ChartMetrics.rangeSegmentMinWidth * 5),
        );
      });
    }

    for (final language in ['en', 'de', 'ro']) {
      for (final scale in [1.0, 1.3, 2.0]) {
        testWidgets('has room in $language at $scale in the least window, and '
            'the page keeps its heading', (tester) async {
          const name = 'A chart whose name is longer than any toolbar';
          final errors = await layoutErrorsDuring(
            () => pump(
              tester,
              shown: weightChart(name: name),
              surface: const Size(700, 480),
              locale: Locale(language),
              textScale: scale,
              brightness: scale == 2 ? Brightness.dark : Brightness.light,
            ),
          );
          expect(errors, isEmpty);
          final title = byId(SemanticsIds.chartTitle);
          expect(
            tester.getSemantics(title),
            isSemantics(label: name, isHeader: true),
          );
          final detail = detailOf(tester);
          final switchAt = tester.getRect(ranges);
          expect(switchAt.left, greaterThanOrEqualTo(detail.left));
          expect(
            switchAt.right,
            lessThanOrEqualTo(buttonOf(tester, SemanticsIds.chartEdit).left),
          );
        });
      }
    }
  });

  group('the period', () {
    testWidgets('is one group of 48 in the middle, with its arrows 6 from the '
        'chip, and a shorter window moves neither', (tester) async {
      await pump(tester);
      Rect back() => buttonOf(tester, SemanticsIds.chartWindowPrevious);
      Rect on() => buttonOf(tester, SemanticsIds.chartWindowNext);
      final (before, after) = (back(), on());
      final chip = chipOf(tester);
      expect(chip.left - before.right, ChartMetrics.periodGap);
      expect(after.left - chip.right, ChartMetrics.periodGap);
      expect(before.size, const Size.square(ShellMetrics.toolbarButtonSize));
      expect(
        chip.center.dx,
        moreOrLessEquals(detailOf(tester).center.dx, epsilon: 1),
      );
      expect(
        tester.getRect(ChartPageRobot(tester).card).top -
            detailOf(tester).top -
            AppBarMetrics.toolbarHeight,
        48,
      );

      chart.show(
        readyOf(
          weight,
          chartDataOf([weightYear()]),
          span: ChartSpan(
            firstDay: chartDayOfDate(DateTime.utc(2026, 5, 1)),
            lastDay: chartDayOfDate(DateTime.utc(2026, 5, 1)),
          ),
        ),
      );
      await SeatedListHarness.settle(tester);
      expect((back(), on()), (before, after));
      expect(
        tester.widget<SegmentedButton<ChartRange>>(ranges).selected,
        isEmpty,
      );
    });

    testWidgets('has an arrow that leads nowhere stay, off', (tester) async {
      await pump(tester);
      final next = tester.widget<IconButton>(
        find.descendant(
          of: byId(SemanticsIds.chartWindowNext),
          matching: find.byType(IconButton),
        ),
      );
      expect(next.onPressed, isNull);
    });
  });

  testWidgets(
    'the card stands 22 in from the detail, and the values stop where '
    'its numbers do',
    (tester) async {
      await pump(tester, surface: const Size(1800, 1000));
      final detail = detailOf(tester);
      final card = tester.getRect(ChartPageRobot(tester).card);
      final inset = ShellMetrics.toolbarDetailPadding.start;
      expect(card.left - detail.left, inset);
      expect(detail.right - card.right, inset);
      final row = tester.getRect(find.byType(FormRowShell).first);
      expect(row.left, card.left);
      expect(
        row.width,
        ChartMetrics.readMaxWidth + 2 * ChartMetrics.cardPaddingHorizontal,
      );
    },
  );

  group('More', () {
    testWidgets('has Rename, the moves and Delete, each in its place', (
      tester,
    ) async {
      await pump(tester);
      await openMore(tester);
      expect(itemOf(tester, SemanticsIds.chartMoreRename).enabled, isTrue);
      expect(itemOf(tester, SemanticsIds.chartMoreUp).enabled, isFalse);
      expect(itemOf(tester, SemanticsIds.chartMoreDown).enabled, isTrue);
      expect(itemOf(tester, SemanticsIds.chartDelete).enabled, isTrue);
      await tester.tap(byId(SemanticsIds.chartMoreDown));
      await flush(tester);
      expect(service.reordered.last, ['c2', 'c1']);

      await openMore(tester);
      expect(itemOf(tester, SemanticsIds.chartMoreUp).enabled, isTrue);
      expect(itemOf(tester, SemanticsIds.chartMoreDown).enabled, isFalse);
    });

    testWidgets('renames the chart the page shows', (tester) async {
      await pump(tester);
      await openMore(tester);
      await tester.tap(byId(SemanticsIds.chartMoreRename));
      await SeatedListHarness.settle(tester);
      await tester.enterText(find.byType(TextField).last, 'Mass');
      await tester.tap(byId(SemanticsIds.sheetConfirm));
      await flush(tester);
      expect(
        charts.events.whereType<ChartsRenameRequested>().single,
        const ChartsRenameRequested('c1', 'Mass'),
      );
    });

    testWidgets('asks before a delete, and says one the store did not take', (
      tester,
    ) async {
      await pump(tester);
      service.failWrites = true;
      await openMore(tester);
      await tester.tap(byId(SemanticsIds.chartDelete));
      await SeatedListHarness.settle(tester);
      expect(find.text(l10n.chartDeleteTitle), findsOneWidget);
      await tester.tap(find.text(l10n.delete).last);
      await flush(tester);
      expect(find.text(l10n.chartSaveFailed), findsOneWidget);
      expect(find.byType(ChartPage), findsOneWidget);
    });
  });

  group('the app behind another', () {
    void become(WidgetTester tester, AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);

    Future<void> open(WidgetTester tester) async {
      await pump(tester);
      addTearDown(() => become(tester, AppLifecycleState.resumed));
    }

    const shown = ChartVisibilityChanged(true);
    const away = ChartVisibilityChanged(false);

    testWidgets('leaves a chart in front, and a window that is away does '
        'not', (tester) async {
      await open(tester);
      become(tester, AppLifecycleState.inactive);
      await tester.pump();
      expect(chart.events, isEmpty);
      become(tester, AppLifecycleState.hidden);
      await tester.pump();
      expect(chart.events, [away]);
    });

    testWidgets('has the chart ask its day anew as the app comes back, in '
        'view all the while', (tester) async {
      await open(tester);
      become(tester, AppLifecycleState.inactive);
      await tester.pump();
      become(tester, AppLifecycleState.resumed);
      await tester.pump();
      expect(chart.events, [shown]);
      expect(looksRead, 2, reason: 'and the calendar its look');
    });

    testWidgets('has a window that was away tell the chart once as it comes '
        'back', (tester) async {
      await open(tester);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        become(tester, state);
        await tester.pump();
      }
      expect(chart.events, [away, shown]);
    });
  });

  group('a chart in view as the day turns', () {
    const longerThanADay = Duration(hours: 25);

    testWidgets('asks the day, and again the day after', (tester) async {
      await pump(tester);
      await tester.pump(longerThanADay);
      expect(chart.events.toSet(), {const ChartVisibilityChanged(true)});
      final asked = chart.events.length;
      await tester.pump(longerThanADay);
      expect(chart.events.length, greaterThan(asked));
    });

    testWidgets('does not once its window is away', (tester) async {
      await pump(tester);
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      chart.events.clear();
      await tester.pump(longerThanADay);
      expect(chart.events, isEmpty);
    });

    testWidgets('does not under another page, nor once it is gone', (
      tester,
    ) async {
      await pump(tester);
      unawaited(
        AppNavigator.rootPush<void>(
          const StubPage('note'),
          destination: SeatedListHarness.notePlace('s1', folderId: 'training'),
          from: ShellColumn.detail,
        ),
      );
      await SeatedListHarness.settle(tester);
      expect(chart.events, [const ChartVisibilityChanged(false)]);
      await tester.pump(longerThanADay);
      expect(chart.events, hasLength(1));

      await seated.openAllNotes(tester);
      expect(find.byType(ChartPage, skipOffstage: false), findsNothing);
      await tester.pump(longerThanADay);
      expect(chart.events, hasLength(1));
    });
  });
}
