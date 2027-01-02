import 'dart:async';

import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/counter.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/pages/counter_management_page.dart';
import 'package:anta/pages/counter_per_note_page.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/flat_row.dart';
import 'package:anta/widgets/form_menu_item.dart';
import 'package:anta/widgets/value_stepper.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';
import 'support/shell_harness.dart';

/// Counters and Values per Note in the Mac's window, over the real service and
/// table: what each row writes, under which note, and what is kept where a
/// write fails or another device changed the same counter.
void main() {
  final l10n = AppLocalizationsEn();

  late AppDatabase db;
  late CounterService service;
  late CounterBloc bloc;
  late UnsavedWorkRegistry unsaved;
  late ShellHarness shell;

  /// Two shared counters of 7 and 4, and one per note: 9 in [log], 3 in
  /// [plan].
  late String laps, sets, reps, log, plan;

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  setUp(() async {
    SettingsService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
    service = await CounterService.forTesting(db);
    log = (await db.noteDao.createNote(folderId: 'f', title: 'Log')).id;
    plan = (await db.noteDao.createNote(folderId: 'f', title: 'Plan')).id;
    laps = await service.addCounter(name: 'Laps', startValue: 0);
    sets = await service.addCounter(name: 'Sets', startValue: 1, step: 2);
    reps = await service.addCounter(
      name: 'Reps',
      startValue: 2,
      scope: CounterScope.perNote,
    );
    await service.setGlobalValue(laps, 7);
    await service.setGlobalValue(sets, 4);
    await service.setValueForNote(reps, 9, noteId: log);
    await service.setValueForNote(reps, 3, noteId: plan);
    await service.flush();
    bloc = CounterBloc(counterService: service);
    unsaved = UnsavedWorkRegistry();
    GetIt.I
      ..registerSingleton(unsaved)
      ..registerSingleton(service)
      ..registerSingleton(NoteRepository(database: db));
    shell = ShellHarness();
  });

  tearDown(() async {
    await bloc.close();
    await service.flush();
    CounterService.reset();
    SettingsService.reset();
    await GetIt.I.reset();
    await db.close();
  });

  /// Drift answers in real time, and the page draws what it answered.
  Future<void> settle(WidgetTester tester, {int rounds = 10}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpCounters(
    WidgetTester tester, {
    String? noteId,
    Size surface = const Size(1280, 800),
    ThemeData? theme,
    Locale locale = const Locale('en'),
    double textScale = 1,
  }) async {
    useMacLayout(tester, surface: surface);
    bloc.add(LoadCounters(noteId: noteId));
    await tester.pumpWidget(
      shell.app(
        theme: theme,
        locale: locale,
        builder: (context, child) => BlocProvider<CounterBloc>.value(
          value: bloc,
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    );
    unawaited(
      shell.open(
        const NavDestination(NavDestinationKind.counterManagement),
        page: CounterManagementPage(noteId: noteId),
      ),
    );
    await settle(tester);
  }

  /// Values per Note of [reps], over Counters.
  Future<void> pumpValues(
    WidgetTester tester, {
    String? noteId,
    Size surface = const Size(1280, 800),
    ThemeData? theme,
    Locale locale = const Locale('en'),
    double textScale = 1,
  }) async {
    await pumpCounters(
      tester,
      noteId: noteId,
      surface: surface,
      theme: theme,
      locale: locale,
      textScale: textScale,
    );
    shell.cover(CounterPerNotePage(counter: service.getCounterById(reps)!));
    await settle(tester);
  }

  /// Waited for with frames in between: it stands in line behind a flush that
  /// the page's own clock may have begun. In real time itself, for the next one
  /// stands behind it, and the tear-down's has no frames.
  Future<void> flush(WidgetTester tester) async {
    var isDone = false;
    await tester.runAsync(() async {
      unawaited(service.flush().then((_) => isDone = true));
    });
    for (var i = 0; i < 100 && !isDone; i++) {
      await settle(tester, rounds: 1);
    }
    expect(isDone, isTrue);
  }

  void testPage(String what, WidgetTesterCallback body) =>
      testWidgets(what, (tester) async {
        try {
          await body(tester);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await flush(tester);
        }
      });

  Finder row(String id) => find.byKey(ValueKey(id));
  Finder inRow(String id, Finder what) =>
      find.descendant(of: row(id), matching: what);
  Finder valueOf(String id) => inRow(id, find.byTooltip(l10n.counterSetValue));
  Finder fieldOf(String id) => inRow(id, find.byType(TextField));
  Finder more(String id) => inRow(id, find.byIcon(Icons.add_rounded));
  Finder menuButton(String id) => inRow(id, find.byIcon(Icons.more_vert));

  void expectValue(String id, int value) =>
      expect(inRow(id, find.text('$value')), findsOneWidget);

  Future<void> type(WidgetTester tester, String id, String text) async {
    await tester.tap(valueOf(id));
    await tester.pump();
    await tester.enterText(fieldOf(id), text);
    await tester.pump();
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    LogicalKeyboardKey? held,
  }) async {
    if (held != null) await tester.sendKeyDownEvent(held);
    await tester.sendKeyEvent(key);
    if (held != null) await tester.sendKeyUpEvent(held);
    await settle(tester, rounds: 3);
  }

  Future<void> openMenu(WidgetTester tester, String id) async {
    await tester.tap(menuButton(id));
    await tester.pumpAndSettle();
  }

  List<String> menuLabels(WidgetTester tester) => [
    for (final item in tester.widgetList<FormMenuItemRow>(
      find.byType(FormMenuItemRow),
    ))
      item.label,
  ];

  List<String> offLabels(WidgetTester tester) => [
    for (final item in tester.widgetList<FormMenuItemRow>(
      find.byType(FormMenuItemRow),
    ))
      if (!item.enabled) item.label,
  ];

  Future<void> choose(WidgetTester tester, String id, String label) async {
    await openMenu(tester, id);
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    await settle(tester);
  }

  /// What the table has for [counter] under [noteId], with nothing flushed.
  Future<int?> stored(
    WidgetTester tester,
    String counter, {
    String noteId = '',
  }) => tester.runAsync<int?>(() => db.counterDao.getValue(counter, noteId));

  List<String> order(WidgetTester tester) => [
    for (final flat in tester.widgetList<FlatRowNode>(find.byType(FlatRowNode)))
      flat.flat.id,
  ];

  group('Counters of no note', () {
    testPage('shows a shared value, and of a counter per note its chevron '
        'alone', (tester) async {
      await pumpCounters(tester);

      expect(find.text(l10n.countersCount(3)), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expectValue(laps, 7);
      expectValue(sets, 4);
      expect(inRow(reps, find.byType(ValueStepper)), findsNothing);
      expect(inRow(reps, find.byIcon(Icons.chevron_right)), findsOneWidget);
      await openMenu(tester, reps);
      expect(menuLabels(tester), [
        l10n.pinCounter,
        l10n.counterManageNoteValues,
        l10n.editCounter,
        l10n.vocabularyMoveUp,
        l10n.vocabularyMoveDown,
        l10n.deleteCounter,
      ]);
    });

    testPage('the keys count the ringed row, type its value, open its menu '
        'and ask before they delete', (tester) async {
      await pumpCounters(tester);
      await press(tester, LogicalKeyboardKey.home);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.equal);
      expectValue(sets, 6);
      await press(tester, LogicalKeyboardKey.minus);
      await press(tester, LogicalKeyboardKey.minus);
      expectValue(sets, 2);
      expectValue(laps, 7);

      await press(tester, LogicalKeyboardKey.enter);
      tester.testTextInput.enterText('15');
      await tester.pump();
      await press(tester, LogicalKeyboardKey.enter);
      expectValue(sets, 15);
      // The keys are the row's again.
      await press(tester, LogicalKeyboardKey.equal);
      expectValue(sets, 17);

      await press(
        tester,
        LogicalKeyboardKey.enter,
        held: LogicalKeyboardKey.controlLeft,
      );
      await tester.pumpAndSettle();
      expect(menuLabels(tester), contains(l10n.resetCounter));
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      await press(
        tester,
        LogicalKeyboardKey.backspace,
        held: LogicalKeyboardKey.metaLeft,
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.deleteCounterConfirm), findsOneWidget);
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sheetConfirm));
      await settle(tester);
      expect(row(sets), findsNothing);
      expect(service.getCounterById(sets), isNull);
      expect(service.getCounterById(laps), isNotNull);
    });

    testPage('keys on a counter per note count nothing', (tester) async {
      await pumpCounters(tester);
      await press(tester, LogicalKeyboardKey.end);
      await press(tester, LogicalKeyboardKey.equal);
      await flush(tester);
      expect(await stored(tester, reps), 2, reason: 'its start, of no note');
      expect(await stored(tester, reps, noteId: log), 9);
    });

    testPage('⋮ of the row with the keys is the one stop after the list', (
      tester,
    ) async {
      await pumpCounters(tester);
      await press(tester, LogicalKeyboardKey.home);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.tab);
      expect(
        find.ancestor(
          of: find.byElementPredicate(
            (e) => e == FocusManager.instance.primaryFocus?.context,
          ),
          matching: row(sets),
        ),
        findsOneWidget,
      );
      await press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(menuLabels(tester), contains(l10n.deleteCounter));
    });

    testPage('a click on a shared row takes the keys and opens nothing', (
      tester,
    ) async {
      await pumpCounters(tester);
      await tester.tap(inRow(sets, find.text('Sets')));
      await settle(tester);
      expect(find.byType(CounterPerNotePage), findsNothing);
      expect(fieldOf(sets), findsNothing);
      // No ring yet, so the first press shows it and counts nothing.
      await press(tester, LogicalKeyboardKey.equal);
      expectValue(sets, 4);
      await press(tester, LogicalKeyboardKey.equal);
      expectValue(sets, 6);
    });

    testPage('a typed value, and a + clicked right after it, add up', (
      tester,
    ) async {
      await pumpCounters(tester);
      await type(tester, sets, '20');
      await tester.tap(more(sets));
      await settle(tester);
      expectValue(sets, 22);
      await flush(tester);
      expect(await stored(tester, sets), 22);
    });

    testPage('Edit and Delete of the menu bar are those of the ringed row', (
      tester,
    ) async {
      await pumpCounters(tester);
      final commands = AppCommands.instance;
      bool isOn(AppCommandId id) =>
          commands.bindingOf(id)?.isEnabled() ?? false;
      expect(isOn(AppCommandId.rename), isFalse);
      expect(isOn(AppCommandId.delete), isFalse);

      await press(tester, LogicalKeyboardKey.home);
      expect(isOn(AppCommandId.rename), isTrue);
      expect(isOn(AppCommandId.delete), isTrue);
      commands.invoke(AppCommandId.rename);
      await tester.pumpAndSettle();
      expect(find.text(l10n.editCounter), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Laps'), findsOneWidget);
    });

    testPage('Move stops at the ends and between the pinned and the others', (
      tester,
    ) async {
      await pumpCounters(tester);
      await choose(tester, sets, l10n.pinCounter);
      expect(order(tester), [sets, laps, reps]);
      expect(inRow(sets, find.byIcon(Icons.push_pin_rounded)), findsOneWidget);

      await openMenu(tester, sets);
      expect(offLabels(tester), [
        l10n.vocabularyMoveUp,
        l10n.vocabularyMoveDown,
      ]);
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await openMenu(tester, laps);
      expect(offLabels(tester), [l10n.vocabularyMoveUp]);
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      await choose(tester, laps, l10n.vocabularyMoveDown);
      expect(order(tester), [sets, reps, laps]);
      final read = await tester.runAsync(db.counterDao.getAllCounters);
      expect([for (final row in read!) row.id], [sets, reps, laps]);
      await choose(tester, laps, l10n.vocabularyMoveUp);
      expect(order(tester), [sets, laps, reps]);
    });

    testPage('a row is put elsewhere by its handle', (tester) async {
      await pumpCounters(tester);
      final drag = await tester.startGesture(
        tester.getCenter(inRow(laps, find.byType(FlatRowHandle))),
      );
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await drag.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await drag.up();
      await tester.pumpAndSettle();
      await settle(tester);
      expect(order(tester), [sets, laps, reps]);
    });

    testPage('+ in the bar opens the form and adds the counter', (
      tester,
    ) async {
      await pumpCounters(tester);
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.counterAdd));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Swims');
      await tester.pump();
      await tester.tap(find.text(l10n.save));
      await tester.pumpAndSettle();
      await settle(tester);
      expect(find.text('Swims'), findsOneWidget);
      expect(find.text(l10n.countersCount(4)), findsOneWidget);
    });

    testPage('without any counter says how to make one', (tester) async {
      await tester.runAsync(() async {
        for (final id in [laps, sets, reps]) {
          await service.deleteCounter(id);
        }
      });
      await pumpCounters(tester);
      expect(find.text(l10n.counterEmptyStateMac), findsOneWidget);
    });
  });

  group('Counters of a note', () {
    testPage('count, type and reset under that note alone', (tester) async {
      await pumpCounters(tester, noteId: log);
      expectValue(reps, 9);

      await tester.tap(more(reps));
      await settle(tester);
      expectValue(reps, 10);
      await type(tester, reps, '-4');
      await press(tester, LogicalKeyboardKey.enter);
      expectValue(reps, -4);
      await type(tester, sets, '40');
      await press(tester, LogicalKeyboardKey.enter);
      await flush(tester);
      expect(await stored(tester, reps, noteId: log), -4);
      expect(await stored(tester, reps, noteId: plan), 3);
      expect(await stored(tester, reps), 2, reason: 'its start, of no note');
      expect(await stored(tester, sets), 40, reason: 'shared, under no note');
      expect(await stored(tester, sets, noteId: log), isNull);

      await choose(tester, reps, l10n.resetCounter);
      expect(find.text(l10n.resetCounterConfirm), findsOneWidget);
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sheetConfirm));
      await settle(tester);
      await flush(tester);
      expectValue(reps, 2);
      expect(await stored(tester, reps, noteId: log), 2);
      expect(await stored(tester, reps, noteId: plan), 3);
    });
  });

  group('A write that fails', () {
    testPage('of a typed value is said, and the value is the old one', (
      tester,
    ) async {
      // Without the note's values in memory, so that they are to be read.
      await tester.runAsync(service.reload);
      await pumpValues(tester);
      await tester.runAsync(
        () => db.customStatement('ALTER TABLE counter_values RENAME TO away'),
      );
      await type(tester, log, '20');
      await press(tester, LogicalKeyboardKey.enter);
      await settle(tester);

      expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
      expectValue(log, 9);
      expect(unsaved.hasUnwritten, isFalse);
      await tester.runAsync(
        () => db.customStatement('ALTER TABLE away RENAME TO counter_values'),
      );
      await flush(tester);
      expect(await stored(tester, reps, noteId: log), 9);
    });

    testPage('half-way through several leaves the table as it was, and the '
        'next one writes them all', (tester) async {
      await pumpCounters(tester);
      await tester.runAsync(
        () => db.customStatement(
          'CREATE TRIGGER refuse BEFORE UPDATE ON counter_values '
          "WHEN new.counter_id = '$sets' "
          "BEGIN SELECT RAISE(ABORT, 'no'); END",
        ),
      );
      await type(tester, laps, '70');
      await press(tester, LogicalKeyboardKey.enter);
      await type(tester, sets, '40');
      await press(tester, LogicalKeyboardKey.enter);
      await flush(tester);
      expect(await stored(tester, laps), 7);
      expect(await stored(tester, sets), 4);
      expectValue(laps, 70);
      expectValue(sets, 40);

      await tester.runAsync(() => db.customStatement('DROP TRIGGER refuse'));
      await flush(tester);
      expect(await stored(tester, laps), 70);
      expect(await stored(tester, sets), 40);
    });
  });

  group('The other device changed the counter that is typed', () {
    Future<void> merge(WidgetTester tester, int value) async {
      await tester.runAsync(() async {
        await db.counterDao.upsertValue(sets, '', value);
        await service.reload();
      });
      await settle(tester);
    }

    testPage('Esc shows what came in', (tester) async {
      await pumpCounters(tester);
      await type(tester, sets, '20');
      await merge(tester, 50);
      expect(fieldOf(sets), findsOneWidget, reason: 'it is typed on');
      await press(tester, LogicalKeyboardKey.escape);
      expectValue(sets, 50);
      await flush(tester);
      expect(await stored(tester, sets), 50);
    });

    testPage('Return puts the typed number over it, and + adds to it', (
      tester,
    ) async {
      await pumpCounters(tester);
      await type(tester, sets, '20');
      await merge(tester, 50);
      await press(tester, LogicalKeyboardKey.enter);
      expectValue(sets, 20);
      await flush(tester);
      await merge(tester, 60);
      await tester.tap(more(sets));
      await settle(tester);
      expectValue(sets, 62);
      await flush(tester);
      expect(await stored(tester, sets), 62);
    });

    testPage('a counter that is gone takes what was typed with it', (
      tester,
    ) async {
      await pumpCounters(tester);
      await type(tester, sets, '20');
      await tester.runAsync(() async {
        await db.counterDao.deleteCounter(sets);
        await service.reload();
      });
      await settle(tester);
      expect(row(sets), findsNothing);
      expect(find.text(l10n.categoryChangeFailed), findsNothing);
      await flush(tester);
      expect(await stored(tester, sets), isNot(20));
    });
  });

  testPage('a quit while a value is typed writes it', (tester) async {
    await pumpCounters(tester, noteId: log);
    await type(tester, reps, '12');
    expect(unsaved.hasUnwritten, isTrue);
    await tester.runAsync(unsaved.flushAll);
    await flush(tester);
    expect(await stored(tester, reps, noteId: log), 12);
    expect(unsaved.hasUnwritten, isFalse);
  });

  testPage('a quit right after the Return waits for the number to be counted', (
    tester,
  ) async {
    await pumpCounters(tester, noteId: log);
    await type(tester, reps, '12');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(unsaved.hasUnwritten, isTrue);
    await tester.runAsync(unsaved.flushAll);
    expect((bloc.state as CounterLoaded).counterValues[reps], 12);
    await settle(tester);
    expect(unsaved.hasUnwritten, isFalse);
  });

  group('Values per Note', () {
    testPage('is under the counter\'s name, a row for each note', (
      tester,
    ) async {
      await pumpValues(tester);
      expect(find.text('Reps'), findsOneWidget);
      expect(find.text(l10n.counterPerNoteValues), findsOneWidget);
      expect(order(tester), unorderedEquals([log, plan]));
      expectValue(log, 9);
      expectValue(plan, 3);
      await openMenu(tester, log);
      expect(menuLabels(tester), [
        l10n.pinCounter,
        l10n.counterSetValue,
        l10n.resetCounter,
        l10n.vocabularyMoveUp,
        l10n.vocabularyMoveDown,
        l10n.removeNote,
      ]);
    });

    testPage('each row writes under its own note', (tester) async {
      await pumpValues(tester);
      await tester.tap(more(log));
      await settle(tester);
      expectValue(log, 10);
      await choose(tester, plan, l10n.counterSetValue);
      tester.testTextInput.enterText('30');
      await tester.pump();
      await press(tester, LogicalKeyboardKey.enter);
      expectValue(plan, 30);
      // No ring yet, as after any click: the first press shows it.
      await press(tester, LogicalKeyboardKey.minus);
      expectValue(plan, 30);
      await press(tester, LogicalKeyboardKey.minus);
      expectValue(plan, 29);
      await flush(tester);
      expect(await stored(tester, reps, noteId: log), 10);
      expect(await stored(tester, reps, noteId: plan), 29);
      expect(await stored(tester, reps), 2, reason: 'its start, of no note');
    });

    testPage('left by a key with a value typed, writes it first: the page '
        'beneath has it', (tester) async {
      await pumpValues(tester, noteId: log);
      await type(tester, log, '33');
      unawaited(AppNavigator.goBack());
      await settle(tester);
      expect(find.byType(CounterPerNotePage), findsNothing);
      expectValue(reps, 33);
      await flush(tester);
      expect(await stored(tester, reps, noteId: log), 33);
    });

    testPage('a value typed for a note that goes meanwhile is not written', (
      tester,
    ) async {
      await pumpValues(tester);
      await type(tester, log, '33');
      await tester.runAsync(() async {
        await service.deleteNoteValue(reps, log);
        await service.reload();
      });
      await settle(tester);
      expect(row(log), findsNothing);
      await flush(tester);
      expect(await stored(tester, reps, noteId: log), isNot(33));
    });

    testPage('⌘⌫ removes the note once that is confirmed, and Reset All is '
        'off when none is left', (tester) async {
      await pumpValues(tester);
      VoidCallback? resetAll() => tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byIcon(Icons.restart_alt_rounded),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed;
      expect(resetAll(), isNotNull);
      for (var left = 2; left > 0; left--) {
        await press(tester, LogicalKeyboardKey.home);
        expect(order(tester), hasLength(left));
        await press(
          tester,
          LogicalKeyboardKey.backspace,
          held: LogicalKeyboardKey.metaLeft,
        );
        await tester.pumpAndSettle();
        expect(find.text(l10n.removeNoteConfirm), findsOneWidget);
        await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sheetConfirm));
        await settle(tester);
      }
      expect(find.text(l10n.counterPerNoteEmpty), findsOneWidget);
      expect(resetAll(), isNull);
    });

    testPage('Reset All asks, and resets every note', (tester) async {
      await pumpValues(tester);
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.counterNotesReset),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.counterResetAllConfirm), findsOneWidget);
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sheetConfirm));
      await settle(tester);
      expectValue(log, 2);
      expectValue(plan, 2);
    });
  });

  for (final (locale, strings) in [
    (const Locale('de'), 'de'),
    (const Locale('ro'), 'ro'),
  ]) {
    for (final (theme, name) in [
      (AppTheme.light, 'light'),
      (AppTheme.dark, 'dark'),
    ]) {
      testPage('$strings at a zoom of 2.0 in the smallest window, $name: both '
          'pages fit', (tester) async {
        final errors = await layoutErrorsDuring(() async {
          await pumpValues(
            tester,
            noteId: log,
            surface: const Size(700, 480),
            theme: theme(),
            locale: locale,
            textScale: 2,
          );
          final itsWords = await AppLocalizations.delegate.load(locale);
          expect(find.text(itsWords.counterPerNoteValues), findsOneWidget);
          await tester.tap(
            inRow(log, find.byTooltip(itsWords.counterSetValue)),
          );
          await tester.pump();
          unawaited(AppNavigator.goBack());
          await settle(tester);
          expectValue(laps, 7);
        });
        expect([for (final e in errors) e.exceptionAsString()], isEmpty);
      });
    }
  }
}
