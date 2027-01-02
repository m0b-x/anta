import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/counter.dart';
import 'package:anta/pages/counter_management_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/settings_service.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';

/// The counters page's reset and delete, pinned against today's behaviour
/// before S6 of the settings rework (`docs/settings-rework-roadmap.md`, §6
/// "Pinned in S0") touches the page: each is read back from the service and
/// the table, not only from the row, and each dialog's cancel is a no-op.
void main() {
  late AppDatabase db;
  late CounterService service;
  late CounterBloc bloc;
  late String laps;
  late String sets;

  final l10n = AppLocalizationsEn();

  setUp(() async {
    SettingsService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
    service = await CounterService.forTesting(db);
    laps = await service.addCounter(name: 'Laps', startValue: 0);
    sets = await service.addCounter(name: 'Sets', startValue: 1);
    await service.setGlobalValue(laps, 7);
    await service.setGlobalValue(sets, 4);
    await service.flush();
    bloc = CounterBloc(counterService: service);
  });

  tearDown(() async {
    await bloc.close();
    await service.flush();
    CounterService.reset();
    SettingsService.reset();
    await db.close();
  });

  /// Drift answers on futures `FakeAsync` alone never completes, so real time
  /// and pumped frames are interleaved rather than `pumpAndSettle` used.
  Future<void> settle(WidgetTester tester, {int rounds = 14}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// The page over [bloc] as it is now, and no more than its first frame.
  Future<void> pumpCounters(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    String? noteId,
  }) => tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      navigatorObservers: [AppNavigator.routeObserver],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: BlocProvider<CounterBloc>.value(
        value: bloc,
        child: CounterManagementPage(noteId: noteId),
      ),
    ),
  );

  Future<void> pumpPage(
    WidgetTester tester, {
    Size size = const Size(412, 915),
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    String? noteId,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    bloc.add(LoadCounters(noteId: noteId));
    await pumpCounters(
      tester,
      locale: locale,
      textScale: textScale,
      noteId: noteId,
    );
    await settle(tester);
  }

  Finder card(String id) => find.byKey(ValueKey(id));

  /// Opens [id]'s ⋮ and picks [action] — the menu item's own label, the one
  /// place it is shown while the menu is open.
  Future<void> chooseFromMenu(
    WidgetTester tester,
    String id,
    String action,
  ) async {
    await tester.tap(
      find.descendant(of: card(id), matching: find.byIcon(Icons.more_vert)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(action));
    await tester.pumpAndSettle();
  }

  Future<void> answerDialog(WidgetTester tester, String id) async {
    await tester.tap(find.bySemanticsIdentifier(id));
    await settle(tester);
    // A reset is written by the service's debounced flush; the app forces it
    // on pause, and so does the suite before it reads the table.
    await tester.runAsync(service.flush);
  }

  Map<String, int> shownValues() => (bloc.state as CounterLoaded).counterValues;

  group('Reset', () {
    testWidgets('confirmed puts the global value back to its start and keeps '
        'the counter', (tester) async {
      await pumpPage(tester);
      expect(
        find.descendant(of: card(laps), matching: find.text('7')),
        findsOneWidget,
      );

      await chooseFromMenu(tester, laps, l10n.resetCounter);
      expect(find.text(l10n.resetCounterConfirm), findsOneWidget);
      await answerDialog(tester, SemanticsIds.sheetConfirm);

      expect(find.text(l10n.counterResetSuccess), findsOneWidget);
      expect(service.getGlobalValue(laps), 0);
      expect(await tester.runAsync(() => db.counterDao.getValue(laps, '')), 0);
      expect(shownValues()[laps], 0);
      expect(
        find.descendant(of: card(laps), matching: find.text('0')),
        findsOneWidget,
      );
      // The counter itself and its neighbour are untouched.
      final rows = await tester.runAsync(db.counterDao.getAllCounters);
      expect(rows!.map((r) => r.id), containsAll([laps, sets]));
      expect(await tester.runAsync(() => db.counterDao.getValue(sets, '')), 4);
      expect(service.getGlobalValue(sets), 4);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('cancelled changes nothing', (tester) async {
      await pumpPage(tester);

      await chooseFromMenu(tester, laps, l10n.resetCounter);
      await answerDialog(tester, SemanticsIds.sheetCancel);

      expect(find.text(l10n.counterResetSuccess), findsNothing);
      expect(service.getGlobalValue(laps), 7);
      expect(await tester.runAsync(() => db.counterDao.getValue(laps, '')), 7);
      expect(shownValues()[laps], 7);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a Reset that failed says so, never that it worked', (
      tester,
    ) async {
      await pumpPage(tester);
      // Gone beneath the page, as a sync pull can do: the card is still drawn.
      await tester.runAsync(() => service.deleteCounter(laps));

      await chooseFromMenu(tester, laps, l10n.resetCounter);
      await answerDialog(tester, SemanticsIds.sheetConfirm);

      expect(find.text(l10n.counterResetSuccess), findsNothing);
      expect(find.text(l10n.categoryChangeFailed), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('opened for a note, confirmed resets the note\'s own value '
        'row and leaves the global row alone', (tester) async {
      const note = 'note-1';
      final reps = await tester.runAsync(() async {
        final id = await service.addCounter(
          name: 'Reps',
          startValue: 2,
          scope: CounterScope.perNote,
        );
        await service.setGlobalValue(id, 5);
        await service.setValueForNote(id, 9, noteId: note);
        await service.flush();
        return id;
      });
      await pumpPage(tester, noteId: note);
      expect(shownValues()[reps], 9);

      await chooseFromMenu(tester, reps!, l10n.resetCounter);
      await answerDialog(tester, SemanticsIds.sheetConfirm);

      expect(find.text(l10n.counterResetSuccess), findsOneWidget);
      expect(
        await tester.runAsync(() => db.counterDao.getValue(reps, note)),
        2,
      );
      expect(shownValues()[reps], 2);
      expect(await tester.runAsync(() => db.counterDao.getValue(reps, '')), 5);
      expect(service.getGlobalValue(reps), 5);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Reset without a note', () {
    // The card's line in place of a stepper does not fit 412 in the test
    // font's square glyphs.
    setUpAll(loadGoldenFonts);

    // The reset would be of the value under no note, which no note shows.
    testWidgets('is not offered for a per-note counter while the page has no '
        'note', (tester) async {
      final reps = await tester.runAsync(() async {
        final id = await service.addCounter(
          name: 'Reps',
          startValue: 2,
          scope: CounterScope.perNote,
        );
        await service.setGlobalValue(id, 5);
        await service.flush();
        return id;
      });
      await pumpPage(tester);

      await tester.tap(
        find.descendant(
          of: card(reps!),
          matching: find.byIcon(Icons.more_vert),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.counterManageNoteValues), findsOneWidget);
      expect(find.text(l10n.deleteCounter), findsOneWidget);
      expect(find.text(l10n.resetCounter), findsNothing);
      await tester.runAsync(service.flush);
      expect(await tester.runAsync(() => db.counterDao.getValue(reps, '')), 5);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('The scope changed', () {
    setUpAll(loadGoldenFonts);

    const note = 'note-1';

    /// A pull made the counter [id] one of the other [scope] under the page.
    Future<void> rescope(
      WidgetTester tester,
      String id,
      CounterScope scope,
    ) async {
      await tester.runAsync(() async {
        await db.counterDao.updateCounter(
          CountersCompanion(id: Value(id), scope: Value(scope.name)),
        );
        await service.reload();
      });
      await settle(tester);
    }

    Future<String> addReps(WidgetTester tester) async {
      final id = await tester.runAsync(() async {
        final id = await service.addCounter(
          name: 'Reps',
          startValue: 2,
          scope: CounterScope.perNote,
        );
        await service.setValueForNote(id, 9, noteId: note);
        await service.flush();
        return id;
      });
      return id!;
    }

    testWidgets('by Edit: the card shows the value there at once', (
      tester,
    ) async {
      await pumpPage(tester, noteId: note);
      await chooseFromMenu(tester, sets, l10n.editCounter);
      await tester.tap(find.text(l10n.perNote));
      await tester.pump();
      await tester.tap(find.text(l10n.save));
      await settle(tester);

      expect(service.getCounterById(sets)!.scope, CounterScope.perNote);
      expect(shownValues()[sets], 1);
      expect(
        find.descendant(of: card(sets), matching: find.text('1')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets("by Edit, and the note's values cannot be read: the card does "
        'not show the shared one', (tester) async {
      await pumpPage(tester, noteId: note);
      await chooseFromMenu(tester, sets, l10n.editCounter);
      await tester.tap(find.text(l10n.perNote));
      await tester.pump();
      await tester.runAsync(() async {
        await service.reload();
        await db.customStatement('ALTER TABLE counter_values RENAME TO away');
      });
      await tester.tap(find.text(l10n.save));
      await settle(tester);

      expect(service.getCounterById(sets)!.scope, CounterScope.perNote);
      expect(shownValues(), {laps: 7});
      expect(
        find.descendant(of: card(sets), matching: find.text('4')),
        findsNothing,
      );
      await tester.runAsync(
        () => db.customStatement('ALTER TABLE away RENAME TO counter_values'),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('while Reset asks: what has no value here is not reset', (
      tester,
    ) async {
      await pumpPage(tester);
      await chooseFromMenu(tester, sets, l10n.resetCounter);
      await rescope(tester, sets, CounterScope.perNote);
      await answerDialog(tester, SemanticsIds.sheetConfirm);

      expect(await tester.runAsync(() => db.counterDao.getValue(sets, '')), 4);
      expect(find.text(l10n.counterResetSuccess), findsNothing);
      expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets("while Reset asks: a note's own is not reset for everyone", (
      tester,
    ) async {
      final reps = await addReps(tester);
      await tester.runAsync(() => db.counterDao.upsertValue(reps, '', 5));
      await pumpPage(tester, noteId: note);
      await chooseFromMenu(tester, reps, l10n.resetCounter);
      await rescope(tester, reps, CounterScope.global);
      await answerDialog(tester, SemanticsIds.sheetConfirm);

      expect(await tester.runAsync(() => db.counterDao.getValue(reps, '')), 5);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets("while its value is typed: a note's own is not stored for "
        'everyone', (tester) async {
      final reps = await addReps(tester);
      await pumpPage(tester, noteId: note);
      await tester.tap(
        find.descendant(
          of: card(reps),
          matching: find.byTooltip(l10n.counterSetValue),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '12');
      await rescope(tester, reps, CounterScope.global);
      await answerDialog(tester, SemanticsIds.sheetConfirm);

      expect(await tester.runAsync(() => db.counterDao.getValue(reps, '')), 2);
      expect(
        await tester.runAsync(() => db.counterDao.getValue(reps, note)),
        9,
      );
      expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  testWidgets('Edit writes what was changed in the form alone: a name the '
      'partner gave it meanwhile stays', (tester) async {
    await pumpPage(tester);
    await chooseFromMenu(tester, sets, l10n.editCounter);
    await tester.runAsync(() async {
      await db.counterDao.updateCounter(
        CountersCompanion(id: Value(sets), name: const Value('Rounds')),
      );
      await service.reload();
    });
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, l10n.step), '5');
    await tester.pump();
    await tester.tap(find.text(l10n.save));
    await settle(tester);

    final rows = await tester.runAsync(db.counterDao.getAllCounters);
    final row = rows!.singleWhere((row) => row.id == sets);
    expect((row.name, row.step), ('Rounds', 5));
    expect(
      find.descendant(of: card(sets), matching: find.text('Rounds')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  group('Delete', () {
    testWidgets('confirmed tombstones the counter and its value, and the page '
        'and the service drop it', (tester) async {
      await pumpPage(tester);

      await chooseFromMenu(tester, laps, l10n.deleteCounter);
      expect(find.text(l10n.deleteCounterConfirm), findsOneWidget);
      await answerDialog(tester, SemanticsIds.sheetConfirm);

      expect(find.text(l10n.counterDeleteSuccess), findsOneWidget);
      expect(card(laps), findsNothing);
      expect(card(sets), findsOneWidget);
      expect(service.counters.map((c) => c.id), [sets]);
      expect(shownValues().containsKey(laps), isFalse);

      final live = await tester.runAsync(db.counterDao.getAllCounters);
      expect(live!.map((r) => r.id), [sets]);
      // A soft delete: the row stays as a tombstone for sync, and so does the
      // global value row (`noteId == ''`).
      final tombstones = await tester.runAsync(
        () => db.counterDao.getCountersByIdsIncludingDeleted([laps]),
      );
      expect(tombstones!.single.isDeleted, isTrue);
      expect(tombstones.single.deletedAt, isNotNull);
      expect(
        await tester.runAsync(() => db.counterDao.getValue(laps, '')),
        isNull,
      );
      final valueRows = await tester.runAsync(
        () => db.counterDao.getValuesByKeysIncludingDeleted([
          (counterId: laps, noteId: ''),
        ]),
      );
      expect(valueRows!.single.isDeleted, isTrue);
      expect(await tester.runAsync(() => db.counterDao.getValue(sets, '')), 4);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('cancelled changes nothing', (tester) async {
      await pumpPage(tester);

      await chooseFromMenu(tester, laps, l10n.deleteCounter);
      await answerDialog(tester, SemanticsIds.sheetCancel);

      expect(find.text(l10n.counterDeleteSuccess), findsNothing);
      expect(card(laps), findsOneWidget);
      expect(service.counters.map((c) => c.id), containsAll([laps, sets]));
      final live = await tester.runAsync(db.counterDao.getAllCounters);
      expect(live!.map((r) => r.id), containsAll([laps, sets]));
      expect(await tester.runAsync(() => db.counterDao.getValue(laps, '')), 7);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('not attempted', () {
    // The real bloc answers false only when its counters are not loaded,
    // and the card that offers a Reset or a Delete is drawn only over loaded
    // counters: this bloc gives that answer to a loaded page.
    setUp(() async {
      await bloc.close();
      bloc = _UnattemptedCounterBloc(counterService: service);
    });

    for (final (what, label, success) in [
      ('a Reset', l10n.resetCounter, l10n.counterResetSuccess),
      ('a Delete', l10n.deleteCounter, l10n.counterDeleteSuccess),
    ]) {
      testWidgets('$what says nothing at all', (tester) async {
        await pumpPage(tester);

        await chooseFromMenu(tester, laps, label);
        await answerDialog(tester, SemanticsIds.sheetConfirm);

        expect(find.text(success), findsNothing);
        expect(find.text(l10n.categoryChangeFailed), findsNothing);
        expect(service.getGlobalValue(laps), 7);

        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });

  group('On the Mac, before the page\'s note is read', () {
    setUpAll(loadGoldenFonts);

    testWidgets('a per-note counter takes no step and no value, and a shared '
        'one does', (tester) async {
      useMacLayout(tester);
      const note = 'note-1';
      final reps = await tester.runAsync(() async {
        final id = await service.addCounter(
          name: 'Reps',
          startValue: 2,
          scope: CounterScope.perNote,
        );
        await service.setValueForNote(id, 9, noteId: note);
        await service.flush();
        bloc.add(const LoadCounters());
        await pumpEventQueue();
        return id;
      });
      expect((bloc.state as CounterLoaded).loadedNoteId, isNull);

      bool takesSteps(String id) => tester
          .widgetList<IconButton>(
            find.descendant(
              of: card(id),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is IconButton &&
                    w.icon is Icon &&
                    {
                      Icons.add_rounded,
                      Icons.remove_rounded,
                    }.contains((w.icon as Icon).icon),
              ),
            ),
          )
          .every((button) => button.onPressed != null);

      await pumpCounters(tester, noteId: note);
      // The bloc was made in real time, and answers in no frame alone.
      await tester.pump();
      expect(takesSteps(reps!), isFalse);
      expect(takesSteps(laps), isTrue);
      expect(
        find.descendant(
          of: card(reps),
          matching: find.byTooltip(l10n.counterSetValue),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: card(reps), matching: find.text('2')),
        findsNothing,
        reason: 'the start value is not what the note has',
      );

      await settle(tester);
      expect(takesSteps(reps), isTrue);
      expect(
        find.descendant(of: card(reps), matching: find.text('9')),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Return', () {
    // The per-note counter page writes through the service, which announces
    // no single value change: only the re-read on return can show it, and a
    // restored chain pops that page with no one awaiting its push.
    testWidgets('a value changed while another route is on top is shown '
        'once that route pops', (tester) async {
      await pumpPage(tester);
      expect(
        find.descendant(of: card(laps), matching: find.text('7')),
        findsOneWidget,
      );

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const Text('above')),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() => service.setGlobalValue(laps, 11));
      await settle(tester);

      navigator.pop();
      await settle(tester);

      expect(shownValues()[laps], 11);
      expect(
        find.descendant(of: card(laps), matching: find.text('11')),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('smoke', () {
    // Measured with Roboto: the test font's square glyphs are about twice as
    // wide, and would report overflows no device shows.
    setUpAll(loadGoldenFonts);

    testWidgets('de 2.0 on 360 × 780 fits with no exception', (tester) async {
      final errors = await layoutErrorsDuring(
        () => pumpPage(
          tester,
          size: const Size(360, 780),
          locale: const Locale('de'),
          textScale: 2.0,
        ),
      );

      expect(errors.map((e) => e.exceptionAsString()), isEmpty);
      expect(tester.takeException(), isNull);
      expect(card(laps), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}

/// The real [CounterBloc], answering every Reset and Delete that nothing was
/// attempted, as it does when its counters are not loaded.
class _UnattemptedCounterBloc extends CounterBloc {
  _UnattemptedCounterBloc({required super.counterService});

  @override
  void add(CounterEvent event) {
    switch (event) {
      case ResetCounter(:final done) || DeleteCounter(:final done):
        done?.complete(false);
      default:
        super.add(event);
    }
  }
}
