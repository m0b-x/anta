import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/chart_limits.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/controllers/chart_setup_flow.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/chart_note_entry.dart';
import 'package:anta/models/chart_preview.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/services/chart_service.dart';

/// The store, scripted: what it was asked to write, and what it answers.
/// No database: the flow's part is the sheet and the bloc between them.
class _FakeChartService implements ChartService {
  final List<SavedChart> created = [];
  final List<SavedChart> saved = [];

  /// The base each [save] was handed, in step with [saved].
  final List<SavedChart?> bases = [];

  List<SavedChart> listed = const [];

  /// Whether [create] refuses, as a full store or an unreadable draft does.
  bool refuseCreate = false;
  ChartWriteOutcome saveAnswer = ChartWriteOutcome.written;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  List<SavedChart> get charts => listed;

  @override
  bool get isFull => listed.length >= ChartLimits.maxCharts;

  @override
  Future<SavedChart?> create(SavedChart draft) async {
    created.add(draft);
    if (refuseCreate) return null;
    final made = draft.copyWith(id: 'c${listed.length + 1}');
    listed = [...listed, made];
    return made;
  }

  @override
  Future<ChartWriteOutcome> save(SavedChart chart, {SavedChart? base}) async {
    saved.add(chart);
    bases.add(base);
    if (saveAnswer == ChartWriteOutcome.written) {
      listed = [for (final one in listed) one.id == chart.id ? chart : one];
    }
    return saveAnswer;
  }

  @override
  Future<ChartWriteOutcome> rename(String id, String name) =>
      throw UnsupportedError('the list renames, never the setup');

  @override
  Future<void> delete(String id) async {}

  @override
  Future<void> reorder(
    List<String> orderedIds, {
    required String moved,
    int? by,
  }) async {}

  @override
  Future<void> reload() async {}

  @override
  Future<List<Map<String, dynamic>>> exportData() async => const [];

  @override
  Future<int> importData(
    List<dynamic> data, {
    Map<String, String> noteIdMap = const {},
  }) async => 0;
}

Future<List<ChartNoteEntry>> _notes(List<String> ids) =>
    Future.value([for (final id in ids) ChartNoteEntry(id: id, title: id)]);

Future<NoteMetadata?> _noPick(BuildContext context) => Future.value(null);

Future<ChartPreview> _preview(ChartSeries series, NotesChartSource source) =>
    Future.value(const ChartPreviewFound());

final _stored = SavedChart(
  id: 'c1',
  name: 'Weight',
  source: const NotesChartSource(noteIds: ['a']),
  average: true,
  series: const [ChartSeries(name: 'Weight', key: 'kg')],
  createdAt: DateTime(2026, 12, 1),
);

/// A chart's trip through its setup (`docs/note-charts-roadmap.md` §4.8):
/// the sheet's draft reaches the list's bloc, a refusal is said once, and a
/// second open meanwhile opens nothing.
void main() {
  Finder byId(String id) => find.bySemanticsIdentifier(id);

  late _FakeChartService service;
  late ChartSetupFlow flow;

  // Built in `setUp` and closed in `tearDown`, on the real zone: one built in
  // a test body lives on its fake clock, and its close never finishes. Its
  // handlers run on the real zone too, so [tap] lets that turn after every
  // press (`tester.runAsync`).
  late ChartsBloc built;
  ChartsBloc charts() => built;

  setUp(() {
    service = _FakeChartService();
    built = ChartsBloc(service: service, resolve: () => service);
    flow = ChartSetupFlow(
      resolveNotes: _notes,
      pickNote: _noPick,
      readPreview: _preview,
    );
  });

  tearDown(() => built.close());

  /// The flow's answer, once its call returned.
  late SavedChart? answer;
  late bool returned;
  late BuildContext host;

  Future<void> open(WidgetTester tester, {SavedChart? editing}) async {
    returned = false;
    final bloc = charts();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              host = context;
              return TextButton(
                onPressed: () async {
                  answer = editing == null
                      ? await flow.create(context, charts: bloc)
                      : await flow.edit(context, charts: bloc, chart: editing);
                  returned = true;
                },
                child: const Text('open'),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String id, String text) async {
    await tester.enterText(
      find.descendant(of: byId(id), matching: find.byType(EditableText)),
      text,
    );
    await tester.pumpAndSettle();
  }

  /// A name and one value: what Save waits for on a new chart.
  Future<void> fillNew(WidgetTester tester) async {
    await type(tester, SemanticsIds.chartSetupName, 'Weight');
    await tap(tester, byId(SemanticsIds.chartSetupAddValue));
    await type(tester, SemanticsIds.chartValueName, 'Weight');
    await type(tester, SemanticsIds.chartValueKey, 'kg');
    await tap(tester, byId(SemanticsIds.chartValueDone));
  }

  testWidgets('a create answers the stored chart, and the list holds it', (
    tester,
  ) async {
    await open(tester);
    await fillNew(tester);
    await tap(tester, byId(SemanticsIds.chartSetupSave));

    expect(returned, isTrue);
    expect(answer?.id, 'c1');
    expect(answer?.name, 'Weight');
    expect(service.created.single.id, '', reason: 'the store gives the id');
    expect((charts().state as ChartsReady).charts, [answer]);
  });

  testWidgets('a sheet left writes nothing', (tester) async {
    await open(tester);
    await tap(tester, byId(SemanticsIds.chartSetupClose));

    expect(returned, isTrue);
    expect(answer, isNull);
    expect(service.created, isEmpty);
    expect(charts().state, isA<ChartsLoading>(), reason: 'nothing was sent');
  });

  testWidgets('a refused create answers null and says so once', (tester) async {
    service.refuseCreate = true;
    await open(tester);
    await fillNew(tester);
    await tap(tester, byId(SemanticsIds.chartSetupSave));

    expect(returned, isTrue);
    expect(answer, isNull);
    expect(service.created, hasLength(1));
    expect(find.text("Couldn't save the chart"), findsOneWidget);
  });

  testWidgets('an edit saves the change and answers the chart as stored', (
    tester,
  ) async {
    service.listed = [_stored];
    await open(tester, editing: _stored);
    await type(tester, SemanticsIds.chartSetupName, 'Body');
    await tap(tester, byId(SemanticsIds.chartSetupSave));

    expect(returned, isTrue);
    expect(service.saved.single, _stored.copyWith(name: 'Body'));
    expect(answer, _stored.copyWith(name: 'Body'));
    expect(find.text("Couldn't save the chart"), findsNothing);
  });

  testWidgets('an edit hands the chart it opened on as the base, and keeps '
      'what this build does not read (§16 DM, DN)', (tester) async {
    final newer = SavedChart.fromRow(
      id: _stored.id,
      name: _stored.name,
      payload: _stored
          .encodePayload()
          .replaceFirst('"ids":', '"tag":"x","ids":')
          .replaceFirst('"fold":', '"unit":"kg","fold":')
          .replaceFirst(RegExp(r'}$'), ',"stack":true}'),
      sortOrder: _stored.sortOrder,
      createdAt: _stored.createdAt,
    );
    expect(newer.unread, {'stack': true});
    service.listed = [newer];
    await open(tester, editing: newer);
    await type(tester, SemanticsIds.chartSetupName, 'Body');
    await tap(tester, byId(SemanticsIds.chartSetupSave));

    expect(service.bases.single, same(newer));
    final draft = service.saved.single;
    expect(draft, newer.copyWith(name: 'Body'));
    expect((draft.source as NotesChartSource).unread, {'tag': 'x'});
    expect(draft.series.first.unread, {'unit': 'kg'});
  });

  testWidgets('an unchanged edit answers the chart; a refused one null', (
    tester,
  ) async {
    service.listed = [_stored];
    service.saveAnswer = ChartWriteOutcome.unchanged;
    await open(tester, editing: _stored);
    await type(tester, SemanticsIds.chartSetupName, 'Body');
    await tap(tester, byId(SemanticsIds.chartSetupSave));
    expect(answer, _stored, reason: 'the store holds it as it was');

    service.saveAnswer = ChartWriteOutcome.refused;
    await open(tester, editing: _stored);
    await type(tester, SemanticsIds.chartSetupName, 'Body');
    await tap(tester, byId(SemanticsIds.chartSetupSave));
    expect(returned, isTrue);
    expect(answer, isNull);
    expect(find.text("Couldn't save the chart"), findsOneWidget);
  });

  testWidgets('a second create while the sheet is open answers null', (
    tester,
  ) async {
    await open(tester);

    SavedChart? second = _stored;
    var secondReturned = false;
    unawaited(
      flow.create(host, charts: charts()).then((chart) {
        second = chart;
        secondReturned = true;
      }),
    );
    await tester.pumpAndSettle();

    expect(secondReturned, isTrue);
    expect(second, isNull);
    expect(byId(SemanticsIds.chartSetupSave), findsOneWidget);
    expect(returned, isFalse, reason: 'the first sheet is still open');

    await tap(tester, byId(SemanticsIds.chartSetupClose));
    expect(returned, isTrue);
  });
}
