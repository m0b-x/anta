import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:anta/bloc/charts/chart_bloc.dart';
import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/counter.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/pages/chart_page.dart';
import 'package:anta/pages/counter_management_page.dart';
import 'package:anta/pages/counter_per_note_page.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/counter_picker_dialog.dart';
import 'package:anta/widgets/markdown_bar.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/chart_page_robot.dart';
import 'support/seated_editor_harness.dart';
import 'support/shell_harness.dart';

/// What a note's own doors lay over it on the Mac, its chart and the counters,
/// over the real editor: the note is there again as it was left, and the
/// counters are those of the note they were asked for from
/// (`docs/macos-counters-charts.md`, K8 and K20).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = AppLocalizationsEn();
  const settle = SeatedEditorHarness.settle;
  final chart = weightChart(noteIds: const ['a']);

  late SeatedEditorHarness app;
  late FakeChartService charts;
  late ChartsBloc chartsBloc;
  late FakeChartBloc chartBloc;
  late String sets;

  setUpAll(() async {
    await initializeDateFormatting('en');
    await loadGoldenFonts();
    await loadMacFontStandIn();
    app = await SeatedEditorHarness.open();
  });
  tearDownAll(() => app.close());

  setUp(() async {
    await app.begin(notes: {'a': 'one two', 'b': 'beta'});
    charts = FakeChartService([chart]);
    chartsBloc = ChartsBloc(service: charts, resolve: () => charts);
    chartBloc = FakeChartBloc(ChartLoading(chart: chart, range: chart.range));
    final service = await CounterService.getInstance();
    sets = await service.addCounter(
      name: 'Sets',
      startValue: 0,
      scope: CounterScope.perNote,
    );
    await service.setValueForNote(sets, 3, noteId: 'a');
    await service.setValueForNote(sets, 8, noteId: 'b');
    await service.flush();
    app.counters.add(const LoadCounters());
    await pumpEventQueue();
  });
  tearDown(() async {
    await (await CounterService.getInstance()).deleteCounter(sets);
    await chartBloc.close();
    await chartsBloc.close();
    await charts.dispose();
  });

  void testNote(String name, WidgetTesterCallback body) =>
      testWidgets(name, (tester) async {
        try {
          await body(tester);
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });

  Future<Editor> openA(WidgetTester tester) async {
    await app.pump(tester, surface: const Size(1402, 800));
    return app.openNote(tester, id: 'a');
  }

  List<(NavDestinationKind?, String?)> inColumn(ShellColumn column) => [
    for (final entry in app.shell.controller.stackOf(column))
      (entry.destination?.kind, entry.destination?.noteId),
  ];
  List<(NavDestinationKind?, String?)> detail() => inColumn(ShellColumn.detail);

  const noteA = (NavDestinationKind.note, 'a');
  const countersOfA = (NavDestinationKind.counterManagement, 'a');

  CounterLoaded counted() => app.counters.state as CounterLoaded;

  final countersPage = find.byType(CounterManagementPage);

  group('a chart', () {
    testNote('lies over its note, which has the word just typed when it is '
        'back', (tester) async {
      final editor = await openA(tester);
      await editor.type(tester, ' three');
      expect(app.shelf.bodyOf('a'), 'one two');
      unawaited(
        AppNavigator.push<void>(
          editor.page,
          ChartPage.forTesting(
            chart: chart,
            chartBloc: chartBloc,
            chartsBloc: chartsBloc,
            flow: FakeChartSetupFlow(),
          ),
          destination: NavDestination.chart(chartId: chart.id),
        ),
      );
      await settle(tester);
      expect(detail(), [noteA, (NavDestinationKind.chart, null)]);
      expect(find.byType(ChartPage), findsOneWidget);
      expect(editor.isMounted, isTrue);
      expect(app.shelf.bodyOf('a'), 'one two three');

      await AppNavigator.goBack();
      await settle(tester);
      expect(detail(), [noteA]);
      expect(find.byType(ChartPage, skipOffstage: false), findsNothing);
      expect(editor.text, 'one two three');
      expect(app.shelf.writes, ['one two three']);
    });
  });

  group('the counters', () {
    testNote("of the picker's Manage counters lie over the note, in its "
        'column, with its values', (tester) async {
      final editor = await openA(tester);
      await editor.type(tester, ' three');
      tester.widget<MarkdownBar>(find.byType(MarkdownBar)).onCounter!();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text(l10n.manageCounters));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(CounterPickerDialog), findsNothing);
      expect(detail(), [noteA, countersOfA]);
      expect(tester.widget<CounterManagementPage>(countersPage).noteId, 'a');
      expect(counted().loadedNoteId, 'a');
      expect(counted().counterValues[sets], 3);
      expect(app.shelf.bodyOf('a'), 'one two three');

      await AppNavigator.goBack();
      await settle(tester);
      expect(detail(), [noteA]);
      expect(editor.text, 'one two three');
      expect(find.byType(CounterPickerDialog), findsNothing);
    });

    testNote('of the sidebar are a section of no note, whichever note was '
        'counted in last', (tester) async {
      final editor = await openA(tester);
      expect(counted().loadedNoteId, 'a');
      unawaited(AppNavigator.toCounterManagement(app.shell.navigator.context));
      await settle(tester);
      expect(editor.isMounted, isFalse);
      expect(
        app.shell.controller.section?.kind,
        NavDestinationKind.counterManagement,
      );
      expect(inColumn(ShellColumn.list), isEmpty);
      expect(tester.widget<CounterManagementPage>(countersPage).noteId, isNull);
      expect(counted().loadedNoteId, isNull);

      // As an edit of that note would have left it.
      app.counters.add(const SetNoteContext(noteId: 'b'));
      await settle(tester);
      expect(counted().loadedNoteId, isNull);
      expect(counted().counterValues[sets], isNot(8));
    });

    testNote('of no note open the values of a counter per note by its row, '
        'over them', (tester) async {
      final database = await tester.runAsync(AppDatabase.getInstance);
      GetIt.I.registerSingleton(NoteRepository(database: database!));
      addTearDown(GetIt.I.unregister<NoteRepository>);
      await app.pump(tester, surface: const Size(1402, 800));
      unawaited(AppNavigator.toCounterManagement(app.shell.navigator.context));
      await settle(tester);
      await tester.tap(find.text('Sets'));
      await settle(tester);
      expect(find.byType(CounterPerNotePage), findsOneWidget);
      expect(find.text(l10n.counterPerNoteValues), findsOneWidget);
      expect(countersPage, findsNothing);

      await AppNavigator.goBack();
      await settle(tester);
      expect(countersPage, findsOneWidget);
      // By the key as by the click.
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(find.byType(CounterPerNotePage), findsOneWidget);
    });

    testNote('built over a note that was never shown, as by a launch, count '
        'in that note', (tester) async {
      await app.pump(tester, surface: const Size(1402, 800));
      final list = tester.element(find.text('page list'));
      app.counters.add(const SetNoteContext(noteId: 'b'));
      await settle(tester);
      unawaited(
        AppNavigator.toNoteEditor(list, folderId: editorFolder, noteId: 'a'),
      );
      unawaited(
        AppNavigator.rootPush<void>(
          const CounterManagementPage(noteId: 'a'),
          destination: NavDestination.counterManagement(noteId: 'a'),
          from: ShellColumn.detail,
        ),
      );
      await settle(tester);
      expect(detail(), [noteA, countersOfA]);
      expect(counted().loadedNoteId, 'a');
      expect(counted().counterValues[sets], 3);
    });

    testNote('count in their note again once another, opened from over them, '
        'is left', (tester) async {
      final editor = await openA(tester);
      unawaited(AppNavigator.toCounterManagement(editor.page, noteId: 'a'));
      await settle(tester);
      final other = await app.openNote(tester, id: 'b', from: countersPage);
      expect(detail(), [noteA, countersOfA, (NavDestinationKind.note, 'b')]);
      expect(counted().loadedNoteId, 'b');
      await AppNavigator.goBack();
      await settle(tester);
      expect(other.isMounted, isFalse);
      expect(detail(), [noteA, countersOfA]);
      expect(counted().loadedNoteId, 'a');
      expect(counted().counterValues[sets], 3);
    });

    testNote("a counter's notes lie over the counters, with the way back "
        'through them to the note', (tester) async {
      final editor = await openA(tester);
      unawaited(AppNavigator.toCounterManagement(editor.page, noteId: 'a'));
      await settle(tester);
      unawaited(
        AppNavigator.push<void>(
          tester.element(countersPage),
          const StubPage('its notes'),
          destination: NavDestination.counterPerNote(counterId: sets),
        ),
      );
      await settle(tester);
      expect(detail(), [
        noteA,
        countersOfA,
        (NavDestinationKind.counterPerNote, null),
      ]);
      expect(find.text('page its notes'), findsOneWidget);
      await AppNavigator.goBack();
      await settle(tester);
      expect(detail(), [noteA, countersOfA]);
      expect(counted().loadedNoteId, 'a');
      await AppNavigator.goBack();
      await settle(tester);
      expect(detail(), [noteA]);
    });
  });
}
