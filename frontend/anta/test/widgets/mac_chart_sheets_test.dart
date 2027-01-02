import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/chart_bloc.dart';
import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/controllers/chart_setup_flow.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/chart_note_entry.dart';
import 'package:anta/models/chart_preview.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/pages/chart_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/chart_dates_sheet.dart';
import 'package:anta/widgets/chart_line_sheet.dart';
import 'package:anta/widgets/chart_setup_sheet.dart';
import 'package:anta/widgets/chart_timeframe_sheet.dart';
import 'package:anta/widgets/chart_value_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/form_sheet_presenter.dart';

import 'support/chart_page_robot.dart';
import 'support/layout_errors.dart';
import 'support/seated_list_harness.dart';
import 'support/series_plot_robot.dart';

/// What a chart's page opens over the Mac's window: each sheet beside what it
/// was asked for from, what a click outside, ⌘↩, ✕, Escape and a quit do to it,
/// and that it goes with a chart deleted elsewhere (K31 of
/// `docs/macos-counters-charts.md`).
void main() {
  final l10n = AppLocalizationsEn();
  final weight = weightChart();
  final measurements = measurementsChart();

  late FakeChartService service;
  late RecordingChartsBloc charts;
  late FakeChartBloc chart;
  late SeatedListHarness seated;

  setUpAll(() async {
    for (final language in ['en', 'de', 'ro']) {
      await initializeDateFormatting(language);
    }
  });

  Future<void> flush(WidgetTester tester) async {
    await tester.runAsync(pumpEventQueue);
    await SeatedListHarness.settle(tester);
  }

  /// The chart in the detail, with the setup the app opens and its notes' seams
  /// scripted.
  Future<void> pump(
    WidgetTester tester, {
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    Future<CalendarAppearance> Function() look = _plainLook,
  }) async {
    service = FakeChartService([weight, measurements]);
    charts = RecordingChartsBloc(service)..add(const ChartsOpened());
    chart = FakeChartBloc(readyOf(weight, chartDataOf([weightYear()])));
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
    unawaited(
      AppNavigator.rootPush<void>(
        ChartPage.forTesting(
          chart: weight,
          chartBloc: chart,
          chartsBloc: charts,
          calendarAppearance: look,
          flow: ChartSetupFlow(
            resolveNotes: (ids) async => [
              for (final id in ids) ChartNoteEntry(id: id, title: 'Body log'),
            ],
            pickNote: (_) async => null,
            readPreview: (_, _) async => const ChartPreviewFound(),
            countDates: (_) async => const {},
            calendarAppearance: () async => const CalendarAppearance(),
          ),
        ),
        destination: NavDestination.chart(chartId: weight.id),
        from: ShellColumn.list,
      ),
    );
    await flush(tester);
    chart.events.clear();
  }

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  Future<void> tap(WidgetTester tester, String id) async {
    final found = byId(id);
    await tester.ensureVisible(found);
    await SeatedListHarness.settle(tester);
    await tester.tap(found);
    await flush(tester);
  }

  bool isPopover(WidgetTester tester, Type sheet) =>
      ModalRoute.of(tester.element(find.byType(sheet))) is FormPopoverRoute;

  Future<void> clickOutside(WidgetTester tester) async {
    await tester.tapAt(const Offset(4, 400));
    await flush(tester);
  }

  Future<void> confirmByKeys(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await flush(tester);
  }

  final lastMonth = SemanticsIds.chartTimeframeShortcut(
    ChartShortcut.lastMonth,
  );
  final customShown = isA<ChartRangeChanged>().having(
    (event) => event.range,
    'range',
    ChartRange.custom,
  );

  group('the timeframe', () {
    Future<void> open(WidgetTester tester) async {
      await pump(tester);
      await tap(tester, SemanticsIds.chartRangeCustom);
      expect(isPopover(tester, ChartTimeframeSheet), isTrue);
    }

    testWidgets('hangs below the period', (tester) async {
      await open(tester);
      expect(
        tester.getTopLeft(find.byType(ChartTimeframeSheet)).dy,
        greaterThan(tester.getRect(byId(SemanticsIds.chartWindowNext)).bottom),
      );
    });

    testWidgets('left untouched by a click outside shows nothing else', (
      tester,
    ) async {
      await open(tester);
      await clickOutside(tester);
      expect(find.byType(ChartTimeframeSheet), findsNothing);
      expect(chart.events, isEmpty);
    });

    testWidgets('is kept by a click outside', (tester) async {
      await open(tester);
      await tap(tester, lastMonth);
      await clickOutside(tester);
      expect(find.byType(ChartTimeframeSheet), findsNothing);
      expect(chart.events.single, customShown);
    });

    testWidgets('is kept by ⌘↩', (tester) async {
      await open(tester);
      await tap(tester, lastMonth);
      await confirmByKeys(tester);
      expect(find.byType(ChartTimeframeSheet), findsNothing);
      expect(chart.events.single, customShown);
    });

    for (final isByKeys in [false, true]) {
      testWidgets('left untouched by ${isByKeys ? '⌘↩' : 'Done'} shows nothing '
          'else', (tester) async {
        await open(tester);
        if (isByKeys) {
          await confirmByKeys(tester);
        } else {
          await tap(tester, SemanticsIds.chartTimeframeDone);
        }
        expect(find.byType(ChartTimeframeSheet), findsNothing);
        expect(chart.events, isEmpty);
      });
    }

    testWidgets('is fixed on the very days shown by a pick of them', (
      tester,
    ) async {
      await open(tester);
      final window = readyOf(weight, chartDataOf([weightYear()])).window;
      await tap(tester, SemanticsIds.chartTimeframeFrom);
      await tester.tap(
        find.descendant(
          of: find.byType(CalendarDatePickerSheet),
          matching: find.text('${chartDateOfDay(window.firstDay).day}'),
        ),
      );
      await flush(tester);
      expect(find.byType(CalendarDatePickerSheet), findsNothing);
      await tap(tester, SemanticsIds.chartTimeframeDone);
      expect(
        chart.events.single,
        ChartRangeChanged(ChartRange.custom, span: window),
      );
    });

    for (final isEscape in [false, true]) {
      testWidgets('is dropped by ${isEscape ? 'Escape' : '✕'}', (tester) async {
        await open(tester);
        await tap(tester, lastMonth);
        if (isEscape) {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await flush(tester);
        } else {
          await tap(tester, SemanticsIds.chartTimeframeClose);
        }
        expect(find.byType(ChartTimeframeSheet), findsNothing);
        expect(chart.events, isEmpty);
      });
    }

    testWidgets('has its day picker in its own place, and comes back with the '
        'day', (tester) async {
      await open(tester);
      await tap(tester, SemanticsIds.chartTimeframeFrom);
      expect(isPopover(tester, CalendarDatePickerSheet), isTrue);
      await tester.tap(
        find.descendant(
          of: find.byType(CalendarDatePickerSheet),
          matching: find.text('15'),
        ),
      );
      await flush(tester);
      expect(find.byType(CalendarDatePickerSheet), findsNothing);
      await tap(tester, SemanticsIds.chartTimeframeDone);
      final window = readyOf(weight, chartDataOf([weightYear()])).window;
      final from = chartDateOfDay(window.firstDay);
      expect(
        chart.events.single,
        ChartRangeChanged(
          ChartRange.custom,
          span: ChartSpan(
            firstDay: chartDayOfDate(DateTime.utc(from.year, from.month, 15)),
            lastDay: window.lastDay,
          ),
        ),
      );
    });
  });

  group('the setup', () {
    Future<void> open(WidgetTester tester) async {
      await pump(tester);
      await tap(tester, SemanticsIds.chartEdit);
      expect(find.byType(ChartSetupSheet), findsOneWidget);
    }

    final sheets = <String, Type>{
      SemanticsIds.chartSetupValue(0): ChartValueSheet,
      SemanticsIds.chartSetupAddValue: ChartValueSheet,
      SemanticsIds.chartSetupAddLine: ChartLineSheet,
      SemanticsIds.chartSetupDates: ChartDatesSheet,
    };
    for (final MapEntry(key: id, value: sheet) in sheets.entries) {
      testWidgets('has the sheet of $id beside its row, and untouched it is '
          'left by a click outside', (tester) async {
        await open(tester);
        await tap(tester, id);
        expect(isPopover(tester, sheet), isTrue);
        await clickOutside(tester);
        expect(find.byType(sheet), findsNothing);
        expect(find.byType(ChartSetupSheet), findsOneWidget);
        // Nothing was kept, so the form is clean and goes without a question.
        await tap(tester, SemanticsIds.chartSetupClose);
        expect(find.byType(ChartSetupSheet), findsNothing);
      });
    }

    testWidgets('has the timeframe beside Opens on', (tester) async {
      await open(tester);
      await tap(tester, SemanticsIds.chartSetupRange);
      await tap(tester, SemanticsIds.chartSetupRangeCustom);
      expect(isPopover(tester, ChartTimeframeSheet), isTrue);
    });

    testWidgets('takes a timeframe Done left as it was opened', (tester) async {
      await open(tester);
      await tap(tester, SemanticsIds.chartSetupRange);
      await tap(tester, SemanticsIds.chartSetupRangeCustom);
      await tap(tester, SemanticsIds.chartTimeframeDone);
      await tap(tester, SemanticsIds.chartSetupSave);
      final saved = charts.events.whereType<ChartsSaveRequested>().single.chart;
      expect(saved.range, ChartRange.custom);
      expect(saved.span, isNotNull);
    });

    testWidgets('keeps a value renamed by a click outside, and ⌘↩ saves it', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, SemanticsIds.chartSetupValue(0));
      await tester.enterText(
        find.descendant(
          of: byId(SemanticsIds.chartValueName),
          matching: find.byType(EditableText),
        ),
        'Mass',
      );
      await tester.pump();
      await clickOutside(tester);
      expect(find.byType(ChartValueSheet), findsNothing);
      expect(
        charts.events.whereType<ChartsSaveRequested>(),
        isEmpty,
        reason: 'a popover kept is the form’s, and not the store’s yet',
      );
      await confirmByKeys(tester);
      expect(find.byType(ChartSetupSheet), findsNothing);
      expect(
        charts.events
            .whereType<ChartsSaveRequested>()
            .single
            .chart
            .series
            .first
            .name,
        'Mass',
      );
    });

    testWidgets('drops a value renamed at ✕', (tester) async {
      await open(tester);
      await tap(tester, SemanticsIds.chartSetupValue(0));
      await tester.enterText(
        find.descendant(
          of: byId(SemanticsIds.chartValueName),
          matching: find.byType(EditableText),
        ),
        'Mass',
      );
      await tester.pump();
      await tap(tester, SemanticsIds.chartValueClose);
      await tap(tester, SemanticsIds.chartSetupClose);
      expect(find.byType(ChartSetupSheet), findsNothing);
      expect(charts.events.whereType<ChartsSaveRequested>(), isEmpty);
    });

    for (final language in ['en', 'de', 'ro']) {
      testWidgets('and a value have room in $language at 2.0 in the least '
          'window', (tester) async {
        final errors = await layoutErrorsDuring(() async {
          await pump(
            tester,
            surface: const Size(700, 480),
            locale: Locale(language),
            textScale: 2,
            brightness: Brightness.dark,
          );
          await tap(tester, SemanticsIds.chartEdit);
          await tap(tester, SemanticsIds.chartSetupValue(0));
        });
        expect(errors, isEmpty);
        expect(find.byType(ChartValueSheet), findsOneWidget);
      });
    }
  });

  testWidgets('Edit by the keys has them back as its panel is left', (
    tester,
  ) async {
    await pump(tester);
    final edit = find.descendant(
      of: byId(SemanticsIds.chartEdit),
      matching: find.byType(IconButton),
    );
    bool hasKeys() {
      final focused = FocusManager.instance.primaryFocus?.context;
      return focused?.findAncestorWidgetOfExactType<IconButton>() ==
          tester.widget(edit);
    }

    for (var steps = 0; !hasKeys() && steps < 40; steps++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(hasKeys(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await flush(tester);
    expect(find.byType(ChartSetupSheet), findsOneWidget);
    expect(hasKeys(), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await flush(tester);
    expect(find.byType(ChartSetupSheet), findsNothing);
    expect(hasKeys(), isTrue);
  });

  group('a page that leaves', () {
    testWidgets('opens nothing for what it still waited for', (tester) async {
      final look = Completer<CalendarAppearance>();
      await pump(tester, look: () => look.future);
      await tap(tester, SemanticsIds.chartRangeCustom);
      expect(find.byType(ChartTimeframeSheet), findsNothing);
      service.relist([measurements]);
      await tester.runAsync(pumpEventQueue);
      // Before the frame in which it goes.
      expect(find.byType(ChartPage), findsOneWidget);
      final navigator = Navigator.of(
        tester.element(find.byType(ChartPage)),
        rootNavigator: true,
      );
      final top = topRouteOf(navigator);
      look.complete(const CalendarAppearance());
      await tester.runAsync(pumpEventQueue);
      expect(topRouteOf(navigator), same(top));
      await flush(tester);
      expect(find.byType(ChartPage), findsNothing);
      expect(find.byType(ChartTimeframeSheet), findsNothing);
      expect(seated.controller.isInFront, isTrue);
    });

    testWidgets('takes its setup with it by any road', (tester) async {
      await pump(tester);
      await tap(tester, SemanticsIds.chartEdit);
      expect(find.byType(ChartSetupSheet), findsOneWidget);
      ShellSeat.of(tester.element(find.byType(ChartPage)))!.seat.leave();
      await flush(tester);
      expect(find.byType(ChartPage), findsNothing);
      expect(find.byType(ChartSetupSheet), findsNothing);
      expect(seated.controller.isInFront, isTrue);
    });
  });

  group('a chart deleted elsewhere takes with it', () {
    Future<void> delete(WidgetTester tester) async {
      service.relist([measurements]);
      await flush(tester);
      await flush(tester);
      expect(find.byType(ChartPage), findsNothing);
    }

    void expectNothingOver(WidgetTester tester) {
      expect(seated.controller.isInFront, isTrue);
      expect(tester.takeException(), isNull);
    }

    testWidgets('its menu', (tester) async {
      await pump(tester);
      await tap(tester, SemanticsIds.chartMore);
      await delete(tester);
      expect(byId(SemanticsIds.chartMoreRename), findsNothing);
      expectNothingOver(tester);
    });

    for (final id in [SemanticsIds.chartMoreRename, SemanticsIds.chartDelete]) {
      testWidgets('the dialog of $id', (tester) async {
        await pump(tester);
        await tap(tester, SemanticsIds.chartMore);
        await tap(tester, id);
        expect(seated.controller.isInFront, isFalse);
        await delete(tester);
        expectNothingOver(tester);
        expect(service.deleted, isEmpty);
        expect(charts.events.whereType<ChartsRenameRequested>(), isEmpty);
      });
    }

    testWidgets('the timeframe with its day picker', (tester) async {
      await pump(tester);
      await tap(tester, SemanticsIds.chartRangeCustom);
      await tap(tester, SemanticsIds.chartTimeframeFrom);
      await delete(tester);
      expect(find.byType(CalendarDatePickerSheet), findsNothing);
      expect(find.byType(ChartTimeframeSheet), findsNothing);
      expectNothingOver(tester);
    });

    testWidgets('the setup with the value it has open, and writes nothing', (
      tester,
    ) async {
      await pump(tester);
      await tap(tester, SemanticsIds.chartEdit);
      await tap(tester, SemanticsIds.chartSetupValue(0));
      await delete(tester);
      expect(find.byType(ChartValueSheet), findsNothing);
      expect(find.byType(ChartSetupSheet), findsNothing);
      expectNothingOver(tester);
      expect(charts.events.whereType<ChartsSaveRequested>(), isEmpty);
    });

    testWidgets('the question of its setup', (tester) async {
      await pump(tester);
      await tap(tester, SemanticsIds.chartEdit);
      await tester.enterText(
        find.descendant(
          of: byId(SemanticsIds.chartSetupName),
          matching: find.byType(EditableText),
        ),
        'Mass',
      );
      await tester.pump();
      await tap(tester, SemanticsIds.chartSetupClose);
      expect(find.text(l10n.unsavedChanges), findsOneWidget);
      await delete(tester);
      expect(find.text(l10n.unsavedChanges), findsNothing);
      expectNothingOver(tester);
    });

    testWidgets('no notice that came over its setup by itself', (tester) async {
      await pump(tester);
      await tap(tester, SemanticsIds.chartEdit);
      unawaited(
        showDialog<void>(
          context: AppNavigator.navigatorKey.currentContext!,
          builder: (_) => const Text('an alert'),
        ),
      );
      await flush(tester);
      await delete(tester);
      expect(find.byType(ChartSetupSheet), findsNothing);
      expect(find.text('an alert'), findsOneWidget);
    });
  });
}

Future<CalendarAppearance> _plainLook() async => const CalendarAppearance();
