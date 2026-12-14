import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/controllers/chart_setup_flow.dart';
import 'package:anta/controllers/note_chart_door.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/services/chart_service.dart';

/// The list, scripted: [ChartsOpened] is answered with [answer] at once,
/// and nothing reaches a store — the one it was built over never resolves.
class _ScriptedChartsBloc extends ChartsBloc {
  _ScriptedChartsBloc(this.answer)
    : super(service: Completer<ChartService>().future);

  final ChartsState answer;
  bool closed = false;

  @override
  void add(ChartsEvent event) {
    // ignore: invalid_use_of_visible_for_testing_member
    if (event is ChartsOpened) emit(answer);
  }

  @override
  Future<void> close() {
    closed = true;
    return super.close();
  }
}

/// The setup's trip, scripted: what it was opened on, over which list, and
/// the chart it answers — held until [hold] completes when one is set.
class _FakeSetupFlow implements ChartSetupFlow {
  final List<({String id, String title})?> opened = [];
  final List<ChartsBloc> over = [];
  SavedChart? answer;
  Completer<void>? hold;

  @override
  Future<SavedChart?> create(
    BuildContext context, {
    required ChartsBloc charts,
    ({String id, String title})? fromNote,
  }) async {
    opened.add(fromNote);
    over.add(charts);
    await hold?.future;
    return answer;
  }

  @override
  Future<SavedChart?> edit(
    BuildContext context, {
    required ChartsBloc charts,
    required SavedChart chart,
  }) async => null;
}

SavedChart _chart(
  String id, {
  String name = '',
  List<String> notes = const ['n1'],
  bool readable = true,
}) => SavedChart(
  id: id,
  name: name.isEmpty ? id : name,
  source: NotesChartSource(noteIds: notes),
  series: const [ChartSeries(name: 'Weight', key: 'kg')],
  createdAt: DateTime.utc(2026, 1, 1),
  isReadable: readable,
);

/// [charts] listed by a store that is not full.
ChartsReady _ready(List<SavedChart> charts) =>
    ChartsReady(charts: charts, full: false);

void main() {
  final l10n = AppLocalizationsEn();

  late List<_ScriptedChartsBloc> built;
  late ChartsState answer;
  late _FakeSetupFlow setup;
  late List<SavedChart> pushed;
  late NoteChartDoor door;

  setUp(() {
    built = [];
    answer = const ChartsReady(charts: [], full: false);
    setup = _FakeSetupFlow();
    pushed = [];
    door = NoteChartDoor(
      charts: () {
        final bloc = _ScriptedChartsBloc(answer);
        built.add(bloc);
        return bloc;
      },
      setup: setup,
      openChart: (context, chart) => pushed.add(chart),
    );
  });

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext host;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              host = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    return host;
  }

  /// Opens the door on note n1 and settles; answers whether [open] ended.
  Future<bool Function()> openDoor(WidgetTester tester) async {
    final host = await pumpHost(tester);
    var ended = false;
    unawaited(
      door
          .open(host, noteId: 'n1', title: 'Weigh-ins')
          .whenComplete(() => ended = true),
    );
    await tester.pumpAndSettle();
    return () => ended;
  }

  List<String> sheetRows(WidgetTester tester) => tester
      .widgetList<ListTile>(find.byType(ListTile))
      .map((tile) => (tile.title! as Text).data!)
      .toList();

  void expectClosed() {
    expect(built, hasLength(1));
    expect(built.single.closed, isTrue, reason: 'the list is closed');
  }

  group('no chart reads the note', () {
    testWidgets('the setup opens with the note filled in, and the chart it '
        'saves opens its page', (tester) async {
      final made = _chart('c9');
      setup.answer = made;

      final ended = await openDoor(tester);

      expect(setup.opened, [(id: 'n1', title: 'Weigh-ins')]);
      expect(setup.over.single, same(built.single));
      expect(pushed, [made]);
      expect(ended(), isTrue);
      expectClosed();
    });

    testWidgets('a setup left without saving opens nothing', (tester) async {
      final ended = await openDoor(tester);

      expect(setup.opened, hasLength(1));
      expect(pushed, isEmpty);
      expect(ended(), isTrue);
      expectClosed();
    });

    testWidgets('a full store opens nothing and says why', (tester) async {
      answer = const ChartsReady(charts: [], full: true);

      await openDoor(tester);

      expect(setup.opened, isEmpty);
      expect(pushed, isEmpty);
      expect(find.text(l10n.chartNewFull(ChartMetrics.maxCharts)), findsOne);
      expectClosed();
    });
  });

  testWidgets('one chart reads it: its page, and no sheet', (tester) async {
    final weight = _chart('c1', name: 'Weight');
    answer = _ready([weight]);

    await openDoor(tester);

    expect(pushed, [weight]);
    expect(find.text(l10n.charts), findsNothing);
    expect(setup.opened, isEmpty);
    expectClosed();
  });

  testWidgets('a chart this build cannot read, and one of other notes only, '
      'are not the note\'s', (tester) async {
    final weight = _chart('c3', name: 'Weight', notes: ['n2', 'n1']);
    answer = _ready([
      _chart('c1', name: 'Newer', readable: false),
      _chart('c2', name: 'Sleep', notes: ['n2']),
      weight,
    ]);

    await openDoor(tester);

    expect(pushed, [weight]);
    expect(find.text(l10n.charts), findsNothing);
  });

  group('several read it: the chooser', () {
    final weight = _chart('c1', name: 'Weight');
    final sleep = _chart('c2', name: 'Sleep', notes: ['n3', 'n1']);

    testWidgets('lists them in the list\'s order with New chart last, each '
        'with its id', (tester) async {
      answer = _ready([
        weight,
        _chart('c5', notes: ['n4']),
        sleep,
      ]);

      await openDoor(tester);

      expect(find.text(l10n.charts), findsOneWidget);
      expect(sheetRows(tester), ['Weight', 'Sleep', l10n.chartNew]);
      for (final id in [
        SemanticsIds.chartChooser('c1'),
        SemanticsIds.chartChooser('c2'),
        SemanticsIds.chartChooserNew,
      ]) {
        expect(find.bySemanticsIdentifier(id), findsOneWidget, reason: id);
      }
      expect(built.single.closed, isFalse, reason: 'held while choosing');
    });

    testWidgets('a pick opens that chart', (tester) async {
      answer = _ready([weight, sleep]);

      final ended = await openDoor(tester);
      await tester.tap(find.text('Sleep'));
      await tester.pumpAndSettle();

      expect(pushed, [sleep]);
      expect(setup.opened, isEmpty);
      expect(ended(), isTrue);
      expectClosed();
    });

    testWidgets('New chart opens the setup with the note filled in', (
      tester,
    ) async {
      final made = _chart('c9');
      setup.answer = made;
      answer = _ready([weight, sleep]);

      await openDoor(tester);
      await tester.tap(find.text(l10n.chartNew));
      await tester.pumpAndSettle();

      expect(setup.opened, [(id: 'n1', title: 'Weigh-ins')]);
      expect(pushed, [made]);
      expectClosed();
    });

    testWidgets('on a full store New chart is off in place, the reason '
        'under it', (tester) async {
      answer = ChartsReady(charts: [weight, sleep], full: true);

      await openDoor(tester);

      final tile = tester.widget<ListTile>(
        find.ancestor(
          of: find.text(l10n.chartNew),
          matching: find.byType(ListTile),
        ),
      );
      expect(tile.enabled, isFalse);
      expect(find.text(l10n.chartNewFull(ChartMetrics.maxCharts)), findsOne);
    });

    testWidgets('dismissed, it opens nothing', (tester) async {
      answer = _ready([weight, sleep]);

      final ended = await openDoor(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(pushed, isEmpty);
      expect(setup.opened, isEmpty);
      expect(ended(), isTrue);
      expectClosed();
    });
  });

  testWidgets('a list the store cannot give is said, and nothing opens', (
    tester,
  ) async {
    answer = const ChartsFailed();

    final ended = await openDoor(tester);

    expect(find.text(l10n.launchOpenFailed), findsOneWidget);
    expect(setup.opened, isEmpty);
    expect(pushed, isEmpty);
    expect(ended(), isTrue);
    expectClosed();
  });

  testWidgets('a second open while the first is deciding does nothing', (
    tester,
  ) async {
    setup.hold = Completer<void>();

    final host = await pumpHost(tester);
    unawaited(door.open(host, noteId: 'n1', title: 'Weigh-ins'));
    await tester.pump();
    await door.open(host, noteId: 'n1', title: 'Weigh-ins');
    await tester.pump();

    expect(built, hasLength(1));
    expect(setup.opened, hasLength(1));

    setup.hold!.complete();
    await tester.pumpAndSettle();
    expectClosed();

    // Once decided, the door opens again.
    await door.open(host, noteId: 'n1', title: 'Weigh-ins');
    await tester.pumpAndSettle();
    expect(built, hasLength(2));
  });
}
