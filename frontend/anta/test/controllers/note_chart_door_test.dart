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
import 'package:anta/models/chart_note_entry.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/services/chart_service.dart';

/// The list, scripted: [ChartsOpened] is answered with [answer] at once —
/// or, with none, only when a case says [reply] — and nothing reaches a
/// store: the one it was built over never resolves.
class _ScriptedChartsBloc extends ChartsBloc {
  _ScriptedChartsBloc(this.answer)
    : super(service: Completer<ChartService>().future);

  final ChartsState? answer;

  /// What the door hears, apart from the bloc's own states so that [end]
  /// does not wait on a bloc whose store never resolves.
  final _states = StreamController<ChartsState>.broadcast();

  /// Whether the door closed it.
  bool closed = false;

  @override
  Stream<ChartsState> get stream => _states.stream;

  @override
  void add(ChartsEvent event) {
    if (event is ChartsOpened && answer != null) _states.add(answer!);
  }

  void reply(ChartsState state) => _states.add(state);

  /// Ends the list's stream without an answer, as a store torn down under
  /// it would.
  void end() => unawaited(_states.close());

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

  /// Thrown by the next trip, once.
  Object? error;

  @override
  Future<SavedChart?> create(
    BuildContext context, {
    required ChartsBloc charts,
    ({String id, String title})? fromNote,
  }) async {
    opened.add(fromNote);
    over.add(charts);
    await hold?.future;
    if (error case final thrown?) {
      error = null;
      throw thrown;
    }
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
  late ChartsState? answer;
  late _FakeSetupFlow setup;
  late List<SavedChart> pushed;
  late Map<String, ChartNoteState> noteStates;
  late List<List<String>> asked;
  late NoteChartDoor door;

  _ScriptedChartsBloc buildCharts() {
    final bloc = _ScriptedChartsBloc(answer);
    built.add(bloc);
    return bloc;
  }

  /// The door over these fakes; [charts] stands in for the list's factory.
  NoteChartDoor doorOver({ChartsBloc Function()? charts}) => NoteChartDoor(
    charts: charts ?? buildCharts,
    setup: setup,
    openChart: (context, chart) => pushed.add(chart),
    notes: (ids) async {
      asked.add(ids);
      return [
        for (final id in ids)
          ChartNoteEntry(id: id, state: noteStates[id] ?? ChartNoteState.found),
      ];
    },
  );

  setUp(() {
    built = [];
    answer = const ChartsReady(charts: [], full: false);
    setup = _FakeSetupFlow();
    pushed = [];
    noteStates = {};
    asked = [];
    door = doorOver();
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

  testWidgets('a second open after a completed one takes its way again', (
    tester,
  ) async {
    final weight = _chart('c1', name: 'Weight');
    answer = _ready([weight]);

    final host = await pumpHost(tester);
    await door.open(host, noteId: 'n1', title: 'Weigh-ins');
    await tester.pumpAndSettle();
    await door.open(host, noteId: 'n1', title: 'Weigh-ins');
    await tester.pumpAndSettle();

    expect(pushed, [weight, weight]);
    expect(built, hasLength(2));
    expect(built.every((bloc) => bloc.closed), isTrue);
  });

  group('the note is asked about first (M)', () {
    testWidgets('a note that is not the person\'s own, or is gone, opens '
        'nothing and says so', (tester) async {
      noteStates['n1'] = ChartNoteState.missing;

      final ended = await openDoor(tester);

      expect(asked, [
        ['n1'],
      ]);
      expect(find.text(l10n.chartNoteNotFound), findsOneWidget);
      expect(built, isEmpty, reason: 'no list is asked for');
      expect(setup.opened, isEmpty);
      expect(find.text(l10n.charts), findsNothing);
      expect(pushed, isEmpty);
      expect(ended(), isTrue);
    });

    testWidgets('a note whose text has not arrived yet still opens the '
        'setup', (tester) async {
      noteStates['n1'] = ChartNoteState.notAvailable;

      await openDoor(tester);

      expect(setup.opened, [(id: 'n1', title: 'Weigh-ins')]);
      expect(find.text(l10n.chartNoteNotFound), findsNothing);
      expectClosed();
    });
  });

  group('no error leaves the door', () {
    testWidgets('a list that cannot be built is said, and the door opens '
        'again', (tester) async {
      var throws = true;
      door = doorOver(
        charts: () {
          if (throws) {
            throws = false;
            throw StateError('no store');
          }
          return buildCharts();
        },
      );

      final ended = await openDoor(tester);

      expect(tester.takeException(), isNull);
      expect(find.text(l10n.launchOpenFailed), findsOneWidget);
      expect(ended(), isTrue);

      final host = await pumpHost(tester);
      await door.open(host, noteId: 'n1', title: 'Weigh-ins');
      await tester.pumpAndSettle();
      expect(setup.opened, hasLength(1));
      expectClosed();
    });

    testWidgets('a setup that throws is said once, the list is closed, and '
        'the door opens again', (tester) async {
      setup.error = StateError('the setup broke');

      final ended = await openDoor(tester);

      expect(tester.takeException(), isNull);
      expect(find.text(l10n.launchOpenFailed), findsOneWidget);
      expect(pushed, isEmpty);
      expect(ended(), isTrue);
      expectClosed();

      final host = await pumpHost(tester);
      await door.open(host, noteId: 'n1', title: 'Weigh-ins');
      await tester.pumpAndSettle();
      expect(setup.opened, hasLength(2));
      expect(built, hasLength(2));
    });

    testWidgets('a notes check that throws is said, and nothing opens', (
      tester,
    ) async {
      door = NoteChartDoor(
        charts: buildCharts,
        setup: setup,
        openChart: (context, chart) => pushed.add(chart),
        notes: (ids) async => throw StateError('no census'),
      );

      final ended = await openDoor(tester);

      expect(tester.takeException(), isNull);
      expect(find.text(l10n.launchOpenFailed), findsOneWidget);
      expect(built, isEmpty);
      expect(setup.opened, isEmpty);
      expect(ended(), isTrue);
    });
  });

  testWidgets('the host leaving while the list is awaited closes it and '
      'frees the door', (tester) async {
    answer = null;

    final ended = await openDoor(tester);
    expect(built, hasLength(1));
    await tester.pumpWidget(const SizedBox());
    built.single.reply(_ready([_chart('c1')]));
    await tester.pumpAndSettle();

    expect(ended(), isTrue);
    expect(pushed, isEmpty);
    expect(setup.opened, isEmpty);
    expectClosed();

    answer = _ready([]);
    final host = await pumpHost(tester);
    await door.open(host, noteId: 'n1', title: 'Weigh-ins');
    await tester.pumpAndSettle();
    expect(setup.opened, hasLength(1));
  });

  testWidgets('a list that ends without an answer ends the open, and shows '
      'nothing', (tester) async {
    answer = null;

    final ended = await openDoor(tester);
    expect(ended(), isFalse, reason: 'the list is still awaited');
    built.single.end();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(ended(), isTrue);
    expect(find.text(l10n.launchOpenFailed), findsNothing);
    expect(setup.opened, isEmpty);
    expect(pushed, isEmpty);
    expectClosed();

    answer = _ready([]);
    final host = await pumpHost(tester);
    await door.open(host, noteId: 'n1', title: 'Weigh-ins');
    await tester.pumpAndSettle();
    expect(setup.opened, hasLength(1));
  });
}
