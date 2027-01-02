import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/chart_limits.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/pages/charts_page.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/column_empty_state.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/toolbar_title.dart';

import 'support/chart_page_robot.dart';
import 'support/layout_errors.dart';
import 'support/seated_list_harness.dart';
import 'support/shell_harness.dart';

/// The Charts list in the Mac's list column: flat rows, the open chart's
/// filled, a menu at the pointer and the keys of the notes lists
/// (`docs/macos-counters-charts-spec.md` §4).
void main() {
  final l10n = AppLocalizationsEn();
  final weight = weightChart();
  final measurements = measurementsChart();
  final newer = SavedChart(
    id: 'c3',
    name: 'Steps',
    source: const NotesChartSource(noteIds: []),
    createdAt: DateTime.utc(2026),
    isReadable: false,
  );

  late FakeChartService service;
  late RecordingChartsBloc charts;
  late FakeChartSetupFlow flow;
  late List<String> opened;
  late SeatedListHarness seated;

  setUpAll(() async {
    for (final language in ['en', 'de', 'ro']) {
      await initializeDateFormatting(language);
    }
  });

  Future<void> pump(
    WidgetTester tester, {
    List<SavedChart>? listed,
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    service = FakeChartService(listed ?? [weight, measurements, newer]);
    charts = RecordingChartsBloc(service)..add(const ChartsOpened());
    flow = FakeChartSetupFlow();
    opened = [];
    addTearDown(
      () => tester.runAsync(() async {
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
    unawaited(
      seated.shell.open(
        const NavDestination(NavDestinationKind.charts),
        page: ChartsPage.forTesting(
          bloc: charts,
          flow: flow,
          openChart: (context, chart) async => opened.add(chart.id),
        ),
      ),
    );
    await SeatedListHarness.settle(tester);
  }

  Finder byId(String id) => find.bySemanticsIdentifier(id);
  Finder row(String id) => byId(SemanticsIds.chartRow(id));
  ContentRowShell shellOf(WidgetTester tester, String id) =>
      tester.widget<ContentRowShell>(
        find.ancestor(of: row(id), matching: find.byType(ContentRowShell)),
      );

  Future<void> flush(WidgetTester tester) async {
    await tester.runAsync(pumpEventQueue);
    await SeatedListHarness.settle(tester);
  }

  /// A chart beside the list, as its row puts one there.
  Future<void> stand(WidgetTester tester, String id) async {
    unawaited(
      seated.shell.open(
        NavDestination.chart(chartId: id),
        page: StubPage('chart $id'),
      ),
    );
    await SeatedListHarness.settle(tester);
  }

  PopupMenuItem<Object?> itemOf(WidgetTester tester, String id) =>
      tester.widget<PopupMenuItem<Object?>>(
        find.ancestor(
          of: byId(id),
          matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
        ),
      );

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    LogicalKeyboardKey? held,
  }) async {
    if (held != null) await tester.sendKeyDownEvent(held);
    await tester.sendKeyEvent(key);
    if (held != null) await tester.sendKeyUpEvent(held);
    await SeatedListHarness.settle(tester);
  }

  testWidgets('a row is flat, 50 high, without a glyph or a ⋮, and a click '
      'opens its chart', (tester) async {
    await pump(tester);
    for (final id in ['c1', 'c2', 'c3']) {
      expect(shellOf(tester, id).isFlat, isTrue);
      expect(
        tester
            .getSize(
              find.ancestor(of: row(id), matching: find.byType(InkWell)).first,
            )
            .height,
        RowMetrics.twoLineMinHeight,
      );
      expect(byId(SemanticsIds.chartRowMenu(id)), findsNothing);
    }
    expect(
      find.descendant(
        of: byId(SemanticsIds.chartsList),
        matching: find.byIcon(Icons.show_chart_rounded),
      ),
      findsNothing,
    );
    final title = tester.widget<ToolbarTitle>(find.byType(ToolbarTitle));
    expect(title.subtitle, l10n.chartsCount(3));

    await tester.tap(find.text('Weight'), kind: PointerDeviceKind.mouse);
    await SeatedListHarness.settle(tester);
    expect(opened, ['c1']);
  });

  testWidgets('the row of the open chart is filled, and stays it under a note '
      'of the chart', (tester) async {
    await pump(tester);
    bool isFilled(String id) => shellOf(tester, id).isSelected;
    expect([isFilled('c1'), isFilled('c2')], [false, false]);

    await stand(tester, 'c2');
    expect([isFilled('c1'), isFilled('c2')], [false, true]);
    expect(shellOf(tester, 'c1').flat!.isNextFilled, isTrue);
    expect(
      tester.getSemantics(row('c2')),
      isSemantics(isSelected: true, hasSelectedState: true),
    );

    seated.shell.cover(const StubPage('note'), from: ShellColumn.detail);
    await SeatedListHarness.settle(tester);
    expect(
      seated.controller.stackOf(ShellColumn.detail),
      hasLength(2),
      reason: 'the note lies over the chart',
    );
    expect(isFilled('c2'), isTrue);
  });

  testWidgets('a chart made by a newer version is dim as a whole, opens and '
      'moves nothing, and its menu has Delete alone', (tester) async {
    await pump(tester);
    expect(
      tester
          .widget<Opacity>(
            find.ancestor(of: row('c3'), matching: find.byType(Opacity)).first,
          )
          .opacity,
      FormMetrics.disabledOpacity,
    );
    await tester.tap(find.text('Steps'), kind: PointerDeviceKind.mouse);
    await SeatedListHarness.settle(tester);
    expect(opened, isEmpty);
    expect(
      find.descendant(
        of: find.ancestor(of: row('c3'), matching: find.byType(InkWell)).first,
        matching: find.byType(FlatRowHandle),
      ),
      findsNothing,
    );

    await SeatedListHarness.openRowMenu(tester, find.text('Steps'));
    expect(byId(SemanticsIds.chartMenuDelete), findsOneWidget);
    for (final id in [
      SemanticsIds.chartMenuEdit,
      SemanticsIds.chartMenuRename,
      SemanticsIds.chartMenuUp,
      SemanticsIds.chartMenuDown,
    ]) {
      expect(byId(id), findsNothing);
    }
  });

  testWidgets('a right-click has Edit, Rename, the moves and Delete, each in '
      'its place, and a move goes to the store', (tester) async {
    await pump(tester, listed: [weight, measurements]);
    await SeatedListHarness.openRowMenu(tester, find.text('Weight'));
    expect(itemOf(tester, SemanticsIds.chartMenuUp).enabled, isFalse);
    expect(itemOf(tester, SemanticsIds.chartMenuDown).enabled, isTrue);
    expect(byId(SemanticsIds.chartMenuEdit), findsOneWidget);
    expect(byId(SemanticsIds.chartMenuRename), findsOneWidget);

    await tester.tap(byId(SemanticsIds.chartMenuDown));
    await flush(tester);
    expect(service.reordered.last, ['c2', 'c1']);
    expect(
      tester.getTopLeft(row('c2')).dy,
      lessThan(tester.getTopLeft(row('c1')).dy),
    );
  });

  testWidgets('a row is moved by its handle', (tester) async {
    await pump(tester);
    final from = tester.getCenter(find.byType(FlatRowHandle).first);
    final drag = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 16));
    for (var step = 1; step <= 20; step++) {
      await drag.moveTo(from + Offset(0, 60.0 * step / 20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await drag.up();
    await flush(tester);
    expect(service.reordered.last, ['c2', 'c1', 'c3']);
    expect(opened, isEmpty);
  });

  testWidgets('by the keys alone: ↓ goes on, ↩ opens, ⌘⌫ asks and deletes, '
      'and Rename is the ringed row\'s', (tester) async {
    await pump(tester);
    final commands = AppCommands.instance;
    bool isOn(AppCommandId id) => commands.bindingOf(id)?.isEnabled() ?? false;
    expect(isOn(AppCommandId.rename), isFalse, reason: 'no row is ringed');

    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.enter);
    expect(opened, hasLength(1));
    final on = opened.single;
    expect(isOn(AppCommandId.rename), isTrue);
    expect(isOn(AppCommandId.delete), isTrue);

    commands.invoke(AppCommandId.rename);
    await SeatedListHarness.settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Mass');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await SeatedListHarness.settle(tester);
    await flush(tester);
    expect(
      charts.events.whereType<ChartsRenameRequested>().single,
      ChartsRenameRequested(on, 'Mass'),
    );

    await press(
      tester,
      LogicalKeyboardKey.backspace,
      held: LogicalKeyboardKey.metaLeft,
    );
    expect(find.text(l10n.chartDeleteTitle), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);
    expect(service.deleted, isEmpty);
    await press(
      tester,
      LogicalKeyboardKey.backspace,
      held: LogicalKeyboardKey.metaLeft,
    );
    await tester.tap(find.text(l10n.delete).last);
    await flush(tester);
    expect(service.deleted, [on]);
  });

  testWidgets('a chart of a newer version is deleted by the keys and not '
      'renamed', (tester) async {
    await pump(tester, listed: [newer]);
    await press(tester, LogicalKeyboardKey.arrowDown);
    final commands = AppCommands.instance;
    expect(
      commands.bindingOf(AppCommandId.rename)?.isEnabled() ?? false,
      isFalse,
    );
    expect(commands.bindingOf(AppCommandId.delete)?.isEnabled(), isTrue);
  });

  testWidgets('a write the store does not take is said', (tester) async {
    await pump(tester, listed: [weight, measurements]);
    service.failWrites = true;
    await SeatedListHarness.openRowMenu(tester, find.text('Weight'));
    await tester.tap(byId(SemanticsIds.chartMenuDown));
    await flush(tester);
    expect(find.text(l10n.chartSaveFailed), findsOneWidget);
  });

  testWidgets('the + is off at the limit and says why', (tester) async {
    await pump(
      tester,
      listed: [
        for (var i = 0; i < ChartLimits.maxCharts; i++) weightChart(id: 'x$i'),
      ],
    );
    final add = tester.widget<IconButton>(
      find.descendant(
        of: byId(SemanticsIds.chartsAdd),
        matching: find.byType(IconButton),
      ),
    );
    expect(add.onPressed, isNull);
    expect(add.tooltip, l10n.chartNewFull(ChartLimits.maxCharts));
  });

  testWidgets('without a chart the list says what one is', (tester) async {
    await pump(tester, listed: const []);
    final empty = tester.widget<ColumnEmptyState>(
      find.descendant(
        of: byId(SemanticsIds.chartsEmpty),
        matching: find.byType(ColumnEmptyState),
      ),
    );
    expect(empty.text, l10n.chartsEmpty);
    await tester.tap(byId(SemanticsIds.chartsAdd));
    await SeatedListHarness.settle(tester);
    expect(flow.creates, 1);
  });

  for (final language in ['en', 'de', 'ro']) {
    for (final brightness in Brightness.values) {
      testWidgets('has room at 2.0 in $language, ${brightness.name}, in the '
          'least window', (tester) async {
        final long = weightChart(
          id: 'long',
          name: 'A chart whose name goes on past the end of any row there is',
        );
        final errors = await layoutErrorsDuring(() async {
          await pump(
            tester,
            listed: [long, measurements, newer],
            surface: const Size(700, 480),
            locale: Locale(language),
            textScale: 2,
            brightness: brightness,
          );
          await SeatedListHarness.openRowMenu(tester, row('long'));
        });
        expect(errors, isEmpty);
        final words = lookupAppLocalizations(Locale(language));
        expect(find.text(words.chartNewerVersion), findsOneWidget);
      });
    }
  }
}
