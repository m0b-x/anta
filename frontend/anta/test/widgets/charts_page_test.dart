import 'package:flutter/semantics.dart'
    show CustomSemanticsAction, SemanticsAction, SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/chart_limits.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/saved_list_name.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/pages/charts_page.dart';
import 'package:anta/services/chart_service.dart';
import 'package:anta/widgets/settings_reorder.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/chart_page_robot.dart';

/// The Charts list (`docs/note-charts-specs/pages.md` §2 and §7): rows in
/// the stored order, each opening its chart; the ⋮'s five items, listed
/// always and disabled in place; the drag; the row a newer version wrote;
/// the empty state and the full bar; what a refused write says.
void main() {
  setUpAll(loadGoldenFonts);

  final en = AppLocalizationsEn();
  final weight = weightChart(noteIds: const ['n1', 'n2']);
  final measurements = weightChart(
    id: 'c2',
    name: 'Measurements',
    noteIds: const ['n3'],
    series: const [
      ChartSeries(name: 'Chest', key: 'chest'),
      ChartSeries(name: 'Waist', key: 'waist'),
      ChartSeries(name: 'Hips', key: 'hips'),
      ChartSeries(name: 'Thigh', key: 'thigh'),
    ],
  );
  final future = SavedChart.fromRow(
    id: 'c3',
    name: 'From the future',
    payload: '{"v":99}',
    createdAt: DateTime.utc(2026),
  );

  late FakeChartService service;
  late RecordingChartsBloc charts;
  late ChartsBloc failing;
  late FakeChartSetupFlow flow;
  late List<SavedChart> opened;

  // The blocs are built here and closed in `tearDown`, on the real zone: one
  // built in a test body lives on its fake clock and never finishes its
  // close. A press is flushed with `tester.runAsync(pumpEventQueue)`.
  setUp(() async {
    service = FakeChartService([weight, measurements, future]);
    charts = RecordingChartsBloc(service)..add(const ChartsOpened());
    failing = ChartsBloc(
      service: Future<ChartService>.error(StateError('no database')),
      resolve: () => service,
    )..add(const ChartsOpened());
    await pumpEventQueue();
    flow = FakeChartSetupFlow();
    opened = [];
  });

  tearDown(() async {
    await charts.close();
    await failing.close();
    await service.dispose();
  });

  Future<ChartsPageRobot> open(
    WidgetTester tester, {
    ChartsBloc? bloc,
    Locale locale = const Locale('en'),
    double scale = 1.0,
    Size size = const Size(360, 780),
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: ChartsPage.forTesting(
          bloc: bloc ?? charts,
          flow: flow,
          openChart: (context, chart) async => opened.add(chart),
        ),
      ),
    );
    await tester.pump();
    return ChartsPageRobot(tester);
  }

  /// The store lists [listed] and says so, as a write elsewhere would.
  Future<void> relist(ChartsPageRobot robot, List<SavedChart> listed) async {
    service.relist(listed);
    await robot.flush();
  }

  IconButton addButton(WidgetTester tester) => tester.widget<IconButton>(
    find.descendant(
      of: find.bySemanticsIdentifier(SemanticsIds.chartsAdd),
      matching: find.byType(IconButton),
    ),
  );

  testWidgets('rows stand in the stored order, each a name over its values '
      'and its notes', (tester) async {
    final robot = await open(tester);

    expect(robot.topOf('c1'), lessThan(robot.topOf('c2')));
    expect(robot.topOf('c2'), lessThan(robot.topOf('c3')));
    expect(find.text('Weight\u00A0·\u00A02\u00A0notes'), findsOneWidget);
    expect(
      find.text('Chest, Waist, Hips, Thigh\u00A0·\u00A01\u00A0note'),
      findsOneWidget,
    );
    expect(robot.byId(SemanticsIds.chartsList), findsOneWidget);
    expect(robot.byId(SemanticsIds.chartsEmpty), findsNothing);
  });

  testWidgets('a tap opens the chart', (tester) async {
    final robot = await open(tester);

    await tester.tap(robot.row('c2'));
    await tester.pump();

    expect(opened.map((chart) => chart.id), ['c2']);
  });

  testWidgets('Edit opens the setup on the chart', (tester) async {
    final robot = await open(tester);

    await robot.openMenu('c1');
    await robot.pick(SemanticsIds.chartMenuEdit);

    expect(flow.edited.single.id, 'c1');
  });

  testWidgets('Move up is off on the first row and Move down on the last, '
      'both listed', (tester) async {
    final robot = await open(tester);
    await relist(robot, [weight, measurements]);

    await robot.openMenu('c1');
    expect(robot.menuItem(SemanticsIds.chartMenuUp).enabled, isFalse);
    expect(robot.menuItem(SemanticsIds.chartMenuDown).enabled, isTrue);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();

    await robot.openMenu('c2');
    expect(robot.menuItem(SemanticsIds.chartMenuUp).enabled, isTrue);
    expect(robot.menuItem(SemanticsIds.chartMenuDown).enabled, isFalse);
  });

  testWidgets('Move down and Move up send the reorder, and the list shows '
      'it', (tester) async {
    final robot = await open(tester);

    await robot.openMenu('c1');
    await robot.pick(SemanticsIds.chartMenuDown);
    await robot.flush();

    expect(charts.events.last, const ChartsReorderRequested(0, 1, id: 'c1'));
    expect(service.reordered.last, ['c2', 'c1', 'c3']);
    expect(robot.topOf('c2'), lessThan(robot.topOf('c1')));

    await robot.openMenu('c1');
    await robot.pick(SemanticsIds.chartMenuUp);
    await robot.flush();

    expect(charts.events.last, const ChartsReorderRequested(1, 0, id: 'c1'));
    expect(service.reordered.last, ['c1', 'c2', 'c3']);
  });

  testWidgets('Rename goes through the dialog', (tester) async {
    final robot = await open(tester);

    await robot.openMenu('c1');
    await robot.pick(SemanticsIds.chartMenuRename);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'Weight');
    expect(field.maxLength, kSavedListNameMaxLength);

    await tester.enterText(find.byType(TextField), 'Body weight');
    await tester.tap(robot.byId(SemanticsIds.sheetConfirm));
    await robot.flush();

    expect(
      charts.events.last,
      const ChartsRenameRequested('c1', 'Body weight'),
    );
    expect(find.text('Body weight'), findsOneWidget);
  });

  testWidgets('Delete asks first', (tester) async {
    final robot = await open(tester);
    final confirm = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(en.delete),
    );

    await robot.openMenu('c1');
    await robot.pick(SemanticsIds.chartMenuDelete);
    expect(find.text(en.chartDeleteTitle), findsOneWidget);
    expect(find.text(en.chartDeleteBody('Weight')), findsOneWidget);
    await tester.tap(find.text(en.cancel));
    await robot.flush();
    expect(charts.events.whereType<ChartsDeleteRequested>(), isEmpty);

    await robot.openMenu('c1');
    await robot.pick(SemanticsIds.chartMenuDelete);
    await tester.tap(confirm);
    await robot.flush();

    expect(charts.events.last, const ChartsDeleteRequested('c1'));
    expect(service.deleted, ['c1']);
    expect(robot.row('c1'), findsNothing);
  });

  testWidgets('a chart made by a newer version has no tap and no drag, and '
      'only Delete is live in its menu', (tester) async {
    final robot = await open(tester);

    expect(find.text(en.chartNewerVersion), findsOneWidget);
    await tester.tap(robot.row('c3'));
    await tester.pump();
    expect(opened, isEmpty);

    final node = tester.getSemantics(robot.row('c3')).getSemanticsData();
    expect(node.flagsCollection.isButton, isFalse);
    expect(node.hasAction(SemanticsAction.tap), isFalse);
    expect(node.customSemanticsActionIds ?? const [], isEmpty);
    final handle = tester.widget<ReorderHandle>(
      find.descendant(
        of: robot.row('c3'),
        matching: find.byType(ReorderHandle),
      ),
    );
    expect(handle.enabled, isFalse);
    expect(
      find.descendant(
        of: robot.row('c3'),
        matching: find.byType(ReorderableDelayedDragStartListener),
      ),
      findsNothing,
    );
    expect(
      find.descendant(of: robot.row('c3'), matching: find.byType(InkWell)),
      findsNothing,
    );
    final glyph = find.descendant(
      of: robot.row('c3'),
      matching: find.byIcon(Icons.show_chart_rounded),
    );
    expect(
      tester
          .widget<Opacity>(
            find.ancestor(of: glyph, matching: find.byType(Opacity)).first,
          )
          .opacity,
      FormMetrics.disabledOpacity,
    );

    await robot.openMenu('c3');
    for (final id in [
      SemanticsIds.chartMenuEdit,
      SemanticsIds.chartMenuRename,
      SemanticsIds.chartMenuUp,
      SemanticsIds.chartMenuDown,
    ]) {
      expect(robot.menuItem(id).enabled, isFalse, reason: id);
    }
    expect(robot.menuItem(SemanticsIds.chartMenuDelete).enabled, isTrue);
  });

  testWidgets('a readable row moves by its screen reader actions', (
    tester,
  ) async {
    final robot = await open(tester);

    final first = tester.getSemantics(robot.row('c1')).getSemanticsData();
    expect(first.flagsCollection.isButton, isTrue);
    expect(first.label, contains(en.chartReorder('Weight')));
    expect(first.customSemanticsActionIds, hasLength(1));
    final middle = tester.getSemantics(robot.row('c2')).getSemanticsData();
    expect(middle.customSemanticsActionIds, hasLength(2));
  });

  testWidgets('the list\'s own move actions leave a chart made by a newer '
      'version where it is, and move another row across it', (tester) async {
    final semantics = tester.ensureSemantics();
    final robot = await open(tester);
    const up = CustomSemanticsAction(label: 'Move up');
    const toStart = CustomSemanticsAction(label: 'Move to the start');
    const toEnd = CustomSemanticsAction(label: 'Move to the end');

    // The reorderable list wraps each row in a node of its own that carries
    // these actions, whatever the row says about itself.
    void perform(String id, CustomSemanticsAction action) {
      final wanted = CustomSemanticsAction.getIdentifier(action);
      SemanticsNode? node = tester.getSemantics(robot.row(id));
      while (node != null &&
          !(node.getSemanticsData().customSemanticsActionIds ?? const [])
              .contains(wanted)) {
        node = node.parent;
      }
      expect(node, isNotNull, reason: '$id offers ${action.label}');
      final wrapper = node!.id;
      tester.semantics.customAction(
        find.semantics.byPredicate((one) => one.id == wrapper),
        action,
      );
    }

    perform('c3', up);
    perform('c3', toStart);
    await robot.flush();
    expect(charts.events.whereType<ChartsReorderRequested>(), isEmpty);
    expect(service.reordered, isEmpty);

    perform('c2', toEnd);
    await robot.flush();
    expect(charts.events.last, const ChartsReorderRequested(1, 2, id: 'c2'));
    expect(service.reordered.last, ['c1', 'c3', 'c2']);
    semantics.dispose();
  });

  testWidgets('the empty state says what a chart is, and its action opens '
      'the setup', (tester) async {
    final robot = await open(tester);
    await relist(robot, const []);

    expect(robot.byId(SemanticsIds.chartsEmpty), findsOneWidget);
    expect(find.text(en.chartsEmpty), findsOneWidget);

    await tester.tap(robot.byId(SemanticsIds.chartsEmptyAdd));
    await tester.pumpAndSettle();

    expect(flow.creates, 1);
    expect(opened, isEmpty, reason: 'a setup left without a chart opens none');
  });

  testWidgets('a new chart opens its page at once', (tester) async {
    final robot = await open(tester);
    final made = weightChart(id: 'c9', name: 'Sleep');
    flow.created = made;

    await tester.tap(robot.byId(SemanticsIds.chartsAdd));
    await tester.pumpAndSettle();

    expect(flow.creates, 1);
    expect(opened, [made]);
  });

  testWidgets('the + stays in place, disabled, at the cap', (tester) async {
    final robot = await open(tester);
    final rect = tester.getRect(robot.byId(SemanticsIds.chartsAdd));
    expect(addButton(tester).onPressed, isNotNull);
    expect(addButton(tester).tooltip, en.chartNew);

    await relist(robot, [
      for (var i = 0; i < ChartLimits.maxCharts; i++) weightChart(id: 'full$i'),
    ]);

    expect(addButton(tester).onPressed, isNull);
    expect(addButton(tester).tooltip, en.chartNewFull(ChartLimits.maxCharts));
    expect(tester.getRect(robot.byId(SemanticsIds.chartsAdd)), rect);
  });

  testWidgets('a drag reorders', (tester) async {
    final robot = await open(tester);

    await robot.dragBy('c1', 1.6);
    await robot.flush();

    expect(charts.events.last, const ChartsReorderRequested(0, 1, id: 'c1'));
    expect(service.reordered.single, ['c2', 'c1', 'c3']);
    expect(robot.topOf('c2'), lessThan(robot.topOf('c1')));
  });

  testWidgets('a drag up, and one down across two rows, land where they '
      'were dropped', (tester) async {
    final robot = await open(tester);

    await robot.dragBy('c2', -1.6);
    await robot.flush();

    expect(charts.events.last, const ChartsReorderRequested(1, 0, id: 'c2'));
    expect(service.reordered.last, ['c2', 'c1', 'c3']);

    await robot.dragBy('c2', 2.6);
    await robot.flush();

    expect(charts.events.last, const ChartsReorderRequested(0, 2, id: 'c2'));
    expect(service.reordered.last, ['c1', 'c3', 'c2']);
    expect(robot.topOf('c3'), lessThan(robot.topOf('c2')));
  });

  testWidgets('a drop past a list that has shrunk under it is refused, and '
      'said', (tester) async {
    await open(tester);
    tester
        .widget<SliverReorderableList>(find.byType(SliverReorderableList))
        .onReorderItem!(0, 3);
    await ChartsPageRobot(tester).flush();
    expect(charts.events.last, const ChartsReorderRequested(0, 3, id: 'c1'));
    expect(service.reordered, isEmpty);
    expect(find.text(en.chartSaveFailed), findsOneWidget);
  });

  testWidgets('a list that comes while a row is in the hand has no other chart '
      'moved', (tester) async {
    final steps = weightChart(id: 'c4', name: 'Steps');
    service.listed = [weight, measurements, steps];
    charts.add(const ChartsOpened());
    await tester.runAsync(pumpEventQueue);
    final robot = await open(tester);

    Future<void> dragOver(List<SavedChart> arriving, double rows) =>
        robot.dragBy(
          'c1',
          rows,
          inTheHand: () async {
            service.relist(arriving);
            await tester.runAsync(pumpEventQueue);
          },
        );

    // Dropped behind the second row in view, where Weight stood first.
    await dragOver([measurements, weight, steps], 2.6);
    await robot.flush();
    expect(service.reordered.single, ['c2', 'c4', 'c1']);

    service.relist([weight, measurements, steps]);
    await robot.flush();
    service.reordered.clear();
    await dragOver([measurements, steps, future], 2.6);
    await robot.flush();
    expect(service.reordered, isEmpty);
    expect(find.text(en.chartSaveFailed), findsOneWidget);
  });

  testWidgets('a write the store refuses is said once, and the list keeps '
      'the store\'s order', (tester) async {
    final robot = await open(tester);
    service.failWrites = true;

    await robot.openMenu('c1');
    await robot.pick(SemanticsIds.chartMenuDown);
    await robot.flush();

    expect(find.text(en.chartSaveFailed), findsOneWidget);
    expect(robot.topOf('c1'), lessThan(robot.topOf('c2')));
  });

  testWidgets('a store that cannot be reached says so, and Retry asks '
      'again', (tester) async {
    final robot = await open(tester, bloc: failing);
    await robot.flush();

    expect(find.text(en.launchOpenFailed), findsOneWidget);
    expect(addButton(tester).onPressed, isNull);

    await tester.tap(find.text(en.retry));
    await robot.flush();

    expect(find.text(en.launchOpenFailed), findsNothing);
    expect(robot.row('c1'), findsOneWidget);
  });

  testWidgets('German at 2.0 on 360 × 780 fits with nothing cut', (
    tester,
  ) async {
    final robot = await open(tester, locale: const Locale('de'), scale: 2.0);

    expect(tester.takeException(), isNull);
    expect(
      find.text('Weight\u00A0· 2\u00A0Notizen'),
      findsOneWidget,
      reason: 'a tail wider than the row breaks after the dot, never mid-word',
    );
    expect(
      find.text('Chest, Waist, Hips, Thigh\u00A0·\u00A01\u00A0Notiz'),
      findsOneWidget,
      reason: 'a tail that fits stays held to the last name',
    );
    expect(robot.row('c2'), findsOneWidget);
    expect(
      tester.getSize(robot.row('c2')).height,
      greaterThan(tester.getSize(robot.row('c1')).height),
      reason: 'four names wrap, and the row grows with them',
    );
  });

  testWidgets('every target is at least 48 dp', (tester) async {
    await open(tester);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });
}
