import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/bloc/counter_per_note/counter_per_note_bloc.dart';
import 'package:anta/bloc/counter_per_note/counter_per_note_event.dart';
import 'package:anta/bloc/counter_per_note/counter_per_note_state.dart';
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
import 'package:anta/services/app_exit_flush.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/flat_row.dart';
import 'package:anta/widgets/form_menu_item.dart';
import 'package:anta/widgets/value_stepper.dart';
import 'package:drift/drift.dart'
    show QueryExecutor, QueryInterceptor, Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  late Directory files;
  late AppDatabase db;
  late _HeldCounters held;
  late CounterService service;
  late CounterBloc bloc;
  late UnsavedWorkRegistry unsaved;
  late ShellHarness shell;
  late int asked;

  /// Two shared counters of 7 and 4, and one per note: 9 in [log], 3 in
  /// [plan].
  late String laps, sets, reps, log, plan;

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
    // For the app's own service alone ([openNavigator]), whose database is a
    // file: every other is in memory.
    files = await Directory.systemTemp.createTemp('anta_mac_counters');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => files.path,
        );
  });

  tearDownAll(() async {
    await (await AppDatabase.getInstance()).close();
    await files.delete(recursive: true);
  });

  setUp(() async {
    SettingsService.reset();
    db = await openTestDatabase(interceptor: held = _HeldCounters());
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
    asked = 0;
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
    bool loadsNote = true,
    Size surface = const Size(1280, 800),
    ThemeData? theme,
    Locale locale = const Locale('en'),
    double textScale = 1,
  }) async {
    useMacLayout(tester, surface: surface);
    bloc.add(LoadCounters(noteId: loadsNote ? noteId : null));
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
          held.release();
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

  /// A quit's flush under way, in the page's own time; whether it is over.
  ValueGetter<bool> quitting() {
    var isOver = false;
    unawaited(unsaved.flushAll(isQuit: true).then((_) => isOver = true));
    return () => isOver;
  }

  /// A whole quit, whose question is answered with a no; what it answers the
  /// system. [asked] counts the questions.
  Future<AppExitResponse?> quit(WidgetTester tester) async {
    AppExitResponse? answer;
    unawaited(
      flushBeforeAppExit(
        unsavedWork: unsaved,
        afterwards: [service.flush],
        guard: QuitGuard(),
        quitAnyway: () async {
          asked++;
          return false;
        },
      ).then((response) => answer = response),
    );
    await settle(tester);
    return answer;
  }

  /// What another device did to the counters, and this page shows.
  Future<void> pulled(
    WidgetTester tester,
    Future<void> Function() change,
  ) async {
    await tester.runAsync(change);
    // As in [flush]: it can stand behind what the page's clock has begun.
    var isRead = false;
    await tester.runAsync(() async {
      unawaited(service.reload().then((_) => isRead = true));
    });
    for (var i = 0; i < 100 && !isRead; i++) {
      await settle(tester, rounds: 1);
    }
    expect(isRead, isTrue);
    await settle(tester);
  }

  Future<void> rescope(String counter, CounterScope scope) =>
      db.counterDao.updateCounter(
        CountersCompanion(id: Value(counter), scope: Value(scope.name)),
      );

  /// Has every read of the values fail, and puts them [back].
  Future<void> loseValues(WidgetTester tester, {bool back = false}) =>
      tester.runAsync(
        () => db.customStatement(
          back
              ? 'ALTER TABLE away RENAME TO counter_values'
              : 'ALTER TABLE counter_values RENAME TO away',
        ),
      );

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sheetConfirm));
    await settle(tester);
  }

  /// Opens Add note's picker of [reps] over a third note, and answers its id.
  Future<String> openPicker(WidgetTester tester) async {
    GetIt.I.registerSingleton(
      NoteStorageService(repository: GetIt.I<NoteRepository>()),
    );
    final swim = await tester.runAsync(
      () => db.noteDao.createNote(folderId: 'f', title: 'Swim'),
    );
    await pumpValues(tester);
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.counterNoteAdd));
    await settle(tester);
    return swim!.id;
  }

  Future<void> pick(WidgetTester tester, String title) =>
      tester.tap(find.widgetWithText(ListTile, title));

  List<String> order(WidgetTester tester) => [
    for (final flat in tester.widgetList<FlatRowNode>(find.byType(FlatRowNode)))
      flat.flat.id,
  ];

  RingedRows ringsOf(WidgetTester tester) =>
      tester.widget<FlatRowNode>(find.byType(FlatRowNode).first).flat.rings;

  /// Whether all of the row [id] is in what the list shows.
  bool isInView(WidgetTester tester, String id) {
    if (row(id).evaluate().isEmpty) return false;
    final list = tester.getRect(find.byType(CustomScrollView));
    final box = tester.getRect(row(id));
    return box.top >= list.top && box.bottom <= list.bottom;
  }

  /// Whether the [text] of one line is drawn with an ellipsis.
  bool isCut(WidgetTester tester, Finder text) => tester
      .renderObject<RenderParagraph>(
        find.descendant(of: text, matching: find.byType(RichText)),
      )
      .didExceedMaxLines;

  /// Counters under those of the set-up, for a list longer than its window.
  Future<List<String>> addMany(WidgetTester tester, int count) async =>
      (await tester.runAsync(
        () async => [
          for (var i = 0; i < count; i++)
            await service.addCounter(name: 'Counter $i'),
        ],
      ))!;

  /// Has `AppNavigator` open Values per Note, which waits for the app's own
  /// service: without one no click opens the page, whatever it was on.
  Future<void> openNavigator(WidgetTester tester) =>
      tester.runAsync(CounterService.getInstance);

  /// A click on the name of the row [id] opens Values per Note, which says that
  /// one that opened nothing was not heard by the row.
  Future<void> expectNameOpens(
    WidgetTester tester,
    String id,
    String name,
  ) async {
    await tester.tap(inRow(id, find.text(name)));
    await settle(tester);
    expect(find.byType(CounterPerNotePage), findsOneWidget);
  }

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
      await openNavigator(tester);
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
      await expectNameOpens(tester, reps, 'Reps');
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

    for (final what in ['Reset', 'Reset All']) {
      testPage('$what confirmed while the values cannot be read says that '
          'nothing was changed', (tester) async {
        await pumpValues(tester);
        final values = tester
            .element(find.byType(ValueStepper).first)
            .read<CounterPerNoteBloc>();
        if (what == 'Reset') {
          await choose(tester, log, l10n.resetCounter);
        } else {
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.counterNotesReset),
          );
          await tester.pumpAndSettle();
        }
        await loseValues(tester);
        values.add(const CounterPerNoteRefreshed());
        await settle(tester);
        expect(find.text(l10n.counterLoadError), findsOneWidget);
        await confirm(tester);
        expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
        await loseValues(tester, back: true);
      });
    }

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

    /// The other device of the same person, which had this one's value of
    /// [sets] as the last sync left it.
    late AppDatabase other;

    Future<void> ship(AppDatabase from, AppDatabase to) async {
      final rows = await from.counterDao.getValuesByKeysIncludingDeleted([
        (counterId: sets, noteId: ''),
      ]);
      await to.counterDao.mergeRemoteCounterValue(rows.single);
    }

    /// Counts [by] there and has the result come in here.
    Future<void> countThere(WidgetTester tester, int by) =>
        pulled(tester, () async {
          await other.counterDao.applyCount(sets, '', delta: by, startValue: 1);
          await ship(other, db);
        });

    setUp(() async {
      final warns = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      addTearDown(
        () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warns,
      );
      other = AppDatabase.forTesting(
        NativeDatabase.memory(),
        deviceId: 'other-device',
      );
      await ship(db, other);
    });
    tearDown(() => other.close());

    testPage('by its own taps: Esc shows both counted', (tester) async {
      await pumpCounters(tester);
      await tester.tap(more(sets));
      await flush(tester);
      await type(tester, sets, '20');
      await countThere(tester, 6);
      await press(tester, LogicalKeyboardKey.escape);
      expectValue(sets, 12);
      await flush(tester);
      expect(await stored(tester, sets), 12);
    });

    testPage('by its own taps: the typed number is over them on both', (
      tester,
    ) async {
      await pumpCounters(tester);
      await type(tester, sets, '20');
      await countThere(tester, 6);
      await press(tester, LogicalKeyboardKey.enter);
      await flush(tester);
      expect(await stored(tester, sets), 20);

      // A tap made there before the set arrived is under it, as a set is.
      await countThere(tester, 1);
      expectValue(sets, 20);
      await tester.runAsync(() => ship(db, other));
      expect(
        await tester.runAsync(() => other.counterDao.getValue(sets, '')),
        20,
      );
    });

    testPage('by its own taps: + adds to them', (tester) async {
      await pumpCounters(tester);
      await countThere(tester, 6);
      expectValue(sets, 10);
      await tester.tap(more(sets));
      await settle(tester);
      await countThere(tester, 1);
      expectValue(sets, 13);
      await flush(tester);
      expect(await stored(tester, sets), 13);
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
      expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
      expect(unsaved.hasUnwritten, isFalse);
      await flush(tester);
      expect(await stored(tester, sets), isNot(20));
    });
  });

  testPage('a quit while a value is typed writes it', (tester) async {
    await pumpCounters(tester, noteId: log);
    await type(tester, reps, '12');
    expect(unsaved.hasUnwritten, isTrue);
    final isOver = quitting();
    await settle(tester, rounds: 4);
    expect(isOver(), isTrue);
    expect(await stored(tester, reps, noteId: log), 12);
    expect(unsaved.hasUnwritten, isFalse);
  });

  testPage('a window that hides leaves a half-typed value in its field, and '
      'the quit after it writes it', (tester) async {
    await pumpCounters(tester, noteId: log);
    await type(tester, reps, '1');
    var isHidden = false;
    unawaited(unsaved.flushAll().then((_) => isHidden = true));
    await settle(tester, rounds: 3);
    expect(isHidden, isTrue);
    expect(fieldOf(reps), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    await flush(tester);
    expect(await stored(tester, reps, noteId: log), 9);

    quitting();
    await settle(tester, rounds: 4);
    expect(await stored(tester, reps, noteId: log), 1);
    expect(fieldOf(reps), findsNothing);
  });

  testPage('a quit right after the Return waits until the table has the '
      'number, and no longer', (tester) async {
    await pumpCounters(tester, noteId: log);
    await type(tester, reps, '12');
    held.gate = Completer();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    final isOver = quitting();
    await settle(tester);
    expect((bloc.state as CounterLoaded).counterValues[reps], 12);
    expect(isOver(), isFalse);
    expect(unsaved.hasUnwritten, isTrue);

    held.release();
    // Well within what a quit gives a write that never ends.
    await settle(tester, rounds: 4);
    expect(isOver(), isTrue);
    expect(await stored(tester, reps, noteId: log), 12);
    expect(unsaved.hasUnwritten, isFalse);
  });

  testPage('a quit asks where the table refused what was counted, and not once '
      'it has it', (tester) async {
    await pumpCounters(tester);
    await tester.runAsync(
      () => db.customStatement(
        'CREATE TRIGGER refuse BEFORE UPDATE ON counter_values '
        "BEGIN SELECT RAISE(ABORT, 'no'); END",
      ),
    );
    await type(tester, sets, '40');
    await press(tester, LogicalKeyboardKey.enter);
    await tester.tap(more(laps));
    await settle(tester);
    expect(await quit(tester), AppExitResponse.cancel);
    expect(asked, 1);
    expectValue(sets, 40);
    expect(await stored(tester, sets), 4);

    await tester.runAsync(() => db.customStatement('DROP TRIGGER refuse'));
    expect(await quit(tester), AppExitResponse.exit);
    expect(asked, 1);
    expect(await stored(tester, sets), 40);
    expect(await stored(tester, laps), 8);
  });

  testPage('a quit asks once where what was counted is gone for good, the disk '
      'being full', (tester) async {
    await pumpCounters(tester);
    await type(tester, sets, '40');
    held.refusesWith = 13;
    await press(tester, LogicalKeyboardKey.enter);
    expect(await quit(tester), AppExitResponse.cancel);
    expect(asked, 1);
    expect(await stored(tester, sets), 4);
    expectValue(sets, 4);

    held.refusesWith = null;
    expect(await quit(tester), AppExitResponse.exit);
    expect(asked, 1);
  });

  testPage('a quit asks over a count that was lost before it too, and counts '
      'made since do not take that back', (tester) async {
    await pumpCounters(tester);
    held.refusesWith = 13;
    await tester.tap(more(sets));
    await flush(tester);
    await settle(tester);
    held.refusesWith = null;
    expectValue(sets, 4);
    await tester.tap(more(laps));
    await flush(tester);
    expect(await stored(tester, laps), 8);
    expect(await quit(tester), AppExitResponse.cancel);
    expect(asked, 1);
  });

  testPage('a quit stores a tap that waits and the number typed after it', (
    tester,
  ) async {
    await pumpCounters(tester);
    await tester.tap(more(laps));
    await tester.pump();
    await type(tester, sets, '20');
    expect(await quit(tester), AppExitResponse.exit);
    expect(asked, 0);
    expect(await stored(tester, laps), 8);
    expect(await stored(tester, sets), 20);
  });

  for (final (sign, value) in [('+', 10), ('−', 8)]) {
    testPage('a quit waits for the first $sign of a note whose value is read '
        'for it', (tester) async {
      await tester.runAsync(service.reload);
      await pumpValues(tester);
      held.gate = Completer();
      await tester.tap(
        inRow(
          log,
          find.byIcon(sign == '+' ? Icons.add_rounded : Icons.remove_rounded),
        ),
      );
      await tester.pump();
      expect(unsaved.hasUnwritten, isTrue);
      final isOver = quitting();
      await settle(tester, rounds: 4);
      expect(isOver(), isFalse);
      held.release();
      await settle(tester, rounds: 6);
      expect(isOver(), isTrue);
      expect(await stored(tester, reps, noteId: log), value);
      expect(unsaved.hasUnwritten, isFalse);
    });
  }

  group('A quit waits for', () {
    /// The writes are held from before [act] until a quit has begun.
    Future<void> quitDuring(
      WidgetTester tester,
      Future<void> Function() act,
    ) async {
      held.gate = Completer();
      await act();
      await settle(tester, rounds: 3);
      final isOver = quitting();
      await settle(tester, rounds: 3);
      expect(isOver(), isFalse);
      expect(unsaved.hasUnwritten, isTrue);
      held.release();
      await settle(tester, rounds: 6);
      expect(isOver(), isTrue);
      expect(unsaved.hasUnwritten, isFalse);
    }

    testPage('Reset', (tester) async {
      await pumpCounters(tester);
      await choose(tester, sets, l10n.resetCounter);
      await quitDuring(tester, () => confirm(tester));
      expect(await stored(tester, sets), 1);
    });

    testPage('Reset All, over every note of it', (tester) async {
      // No note's values in memory: each is read before it is reset.
      await tester.runAsync(service.reload);
      await pumpValues(tester);
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.counterNotesReset),
      );
      await tester.pumpAndSettle();
      await quitDuring(tester, () => confirm(tester));
      expect(await stored(tester, reps, noteId: log), 2);
      expect(await stored(tester, reps, noteId: plan), 2);
    });

    testPage('the reset of a note', (tester) async {
      await tester.runAsync(service.reload);
      await pumpValues(tester);
      await choose(tester, log, l10n.resetCounter);
      await quitDuring(tester, () => confirm(tester));
      expect(await stored(tester, reps, noteId: log), 2);
    });

    testPage('Delete', (tester) async {
      await pumpCounters(tester);
      await choose(tester, sets, l10n.deleteCounter);
      await quitDuring(tester, () => confirm(tester));
      final left = await tester.runAsync(db.counterDao.getAllCounters);
      expect([for (final row in left!) row.id], [laps, reps]);
    });

    testPage('Save of a new counter', (tester) async {
      await pumpCounters(tester);
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.counterAdd));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Swims');
      await tester.pump();
      await quitDuring(tester, () => tester.tap(find.text(l10n.save)));
      final all = await tester.runAsync(db.counterDao.getAllCounters);
      expect([for (final row in all!) row.name], contains('Swims'));
    });

    testPage('Save of an edit', (tester) async {
      await pumpCounters(tester);
      await choose(tester, sets, l10n.editCounter);
      await tester.enterText(find.byType(TextField).first, 'Rounds');
      await tester.pump();
      await quitDuring(tester, () => tester.tap(find.text(l10n.save)));
      final all = await tester.runAsync(db.counterDao.getAllCounters);
      expect([for (final row in all!) row.name], contains('Rounds'));
    });

    testPage('Remove note', (tester) async {
      await pumpValues(tester);
      await choose(tester, log, l10n.removeNote);
      await quitDuring(tester, () => confirm(tester));
      expect(await stored(tester, reps, noteId: log), isNull);
      expect(await stored(tester, reps, noteId: plan), 3);
    });

    testPage('Add note', (tester) async {
      final swim = await openPicker(tester);
      await quitDuring(tester, () => pick(tester, 'Swim'));
      expect(await stored(tester, reps, noteId: swim), 2);
      expect(row(swim), findsOneWidget);
    });
  });

  group('A value half typed', () {
    /// The field of [sets] as it was left, its keys and its caret too.
    Future<void> expectTypedOn(WidgetTester tester) async {
      expect(fieldOf(sets), findsOneWidget);
      final field = tester.widget<TextField>(fieldOf(sets));
      expect(field.controller!.text, '2');
      expect(
        field.controller!.selection,
        const TextSelection.collapsed(offset: 1),
      );
      expect(field.focusNode!.hasPrimaryFocus, isTrue);
      await flush(tester);
      expect(await stored(tester, sets), 4);

      tester.testTextInput.enterText('25');
      await tester.pump();
      await press(tester, LogicalKeyboardKey.enter);
      expectValue(sets, 25);
      await flush(tester);
      expect(await stored(tester, sets), 25);
    }

    testPage('is typed on when a counter above it goes', (tester) async {
      await pumpCounters(tester);
      await type(tester, sets, '2');
      await pulled(tester, () => db.counterDao.deleteCounter(laps));
      expect(order(tester), [sets, reps]);
      await expectTypedOn(tester);
    });

    testPage('is typed on when a counter is pinned above it', (tester) async {
      await pumpCounters(tester);
      await type(tester, sets, '2');
      await pulled(tester, () => db.counterDao.setCounterPinned(reps, true));
      expect(order(tester), [reps, laps, sets]);
      await expectTypedOn(tester);
    });

    testPage('outlives a refresh that fails, is no one\'s to write '
        'meanwhile, and is there with the rows', (tester) async {
      await pumpValues(tester);
      final values = tester
          .element(find.byType(ValueStepper).first)
          .read<CounterPerNoteBloc>();
      await type(tester, log, '33');
      await loseValues(tester);
      values.add(const CounterPerNoteRefreshed());
      await settle(tester);
      expect(find.text(l10n.counterLoadError), findsOneWidget);
      expect(row(log), findsNothing);
      await loseValues(tester, back: true);

      quitting();
      await settle(tester, rounds: 3);
      expect(unsaved.hasUnwritten, isTrue, reason: 'a quit has to ask');

      await tester.tap(find.text(l10n.counterRetry));
      await settle(tester);
      final field = tester.widget<TextField>(fieldOf(log));
      expect(field.controller!.text, '33');
      expect(field.focusNode!.hasFocus, isFalse, reason: 'it takes no keys');
      await flush(tester);
      expect(await stored(tester, reps, noteId: log), 9);
      await press(tester, LogicalKeyboardKey.enter);
      expectValue(log, 33);
      await flush(tester);
      expect(await stored(tester, reps, noteId: log), 33);
    });

    testPage('is written as its page goes', (tester) async {
      await pumpCounters(tester, noteId: log);
      await type(tester, reps, '33');
      await tester.pumpWidget(const SizedBox.shrink());
      await flush(tester);
      expect(await stored(tester, reps, noteId: log), 33);
    });

    for (final (what, change) in <(String, Future<void> Function())>[
      ('is one per note now', () => rescope(sets, CounterScope.perNote)),
      ('is gone', () => db.counterDao.deleteCounter(sets)),
      (
        'is gone with every other',
        () async {
          for (final id in [laps, sets, reps]) {
            await db.counterDao.deleteCounter(id);
          }
        },
      ),
    ]) {
      testPage('for a counter that $what ends, is said once, and no quit asks '
          'about it', (tester) async {
        await pumpCounters(tester);
        await type(tester, sets, '40');
        await pulled(tester, change);
        expect(find.byType(TextField), findsNothing);
        expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
        expect(unsaved.hasUnwritten, isFalse);
        expect(await quit(tester), AppExitResponse.exit);
        expect(asked, 0);
        expect(await stored(tester, sets), isNot(40));
      });
    }

    for (final isPerNote in [false, true]) {
      testPage('is said as it is stored where the counter is gone by then, and '
          '${isPerNote ? 'Values per Note' : 'the page'} has not read that '
          'yet', (tester) async {
        isPerNote ? await pumpValues(tester) : await pumpCounters(tester);
        final (id, counter) = isPerNote ? (log, reps) : (sets, sets);
        await type(tester, id, '40');
        // Tells nobody, unlike the reload after a pull.
        await tester.runAsync(() => service.deleteCounter(counter));
        await press(tester, LogicalKeyboardKey.enter);
        expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
        expect(unsaved.hasUnwritten, isFalse);
        await flush(tester);
        expect(
          await stored(tester, counter, noteId: isPerNote ? log : ''),
          isNot(40),
        );
      });
    }

    testPage('with the number there was, for a counter that changed, ends '
        'without a word', (tester) async {
      await pumpCounters(tester, noteId: log);
      await type(tester, sets, '4');
      await pulled(tester, () => rescope(sets, CounterScope.perNote));
      expect(fieldOf(sets), findsNothing);
      expect(find.text(l10n.categoryChangeFailed), findsNothing);
    });

    for (final (what, x) in [('beside', 4.0), ('on', null)]) {
      testPage('takes a right-click $what the number for itself: it stores '
          'nothing and opens no menu of the row', (tester) async {
        await pumpCounters(tester);
        await type(tester, sets, '1');
        final less = tester.getRect(
          inRow(sets, find.byTooltip(l10n.counterSubtractStep(2))),
        );
        await tester.tapAt(
          x == null
              ? tester.getCenter(fieldOf(sets))
              : Offset(less.right + x, less.center.dy),
          buttons: kSecondaryButton,
        );
        await settle(tester);
        expect(find.byType(FormMenuItemRow), findsNothing);
        expect(fieldOf(sets), findsOneWidget);
        expect(find.text('1'), findsOneWidget);
        await flush(tester);
        expect(await stored(tester, sets), 4);
      });
    }

    group('in a row that lost its field out of view', () {
      /// 55 typed in [sets], and the list scrolled to its end as another row
      /// comes to stand above it.
      Future<void> typeAndLeave(WidgetTester tester) async {
        await tester.runAsync(() async {
          for (var i = 0; i < 60; i++) {
            await service.addCounter(name: 'Counter $i');
          }
        });
        await pumpCounters(tester);
        await type(tester, sets, '55');
        final list = tester.state<ScrollableState>(
          find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        list.position.jumpTo(list.position.maxScrollExtent);
        await settle(tester, rounds: 3);
        await pulled(tester, () => db.counterDao.setCounterPinned(reps, true));
        expect(fieldOf(sets), findsNothing);
        await flush(tester);
        expect(await stored(tester, sets), 4);
      }

      for (final (what, leave) in <(String, WidgetTesterCallback)>[
        ('a click', (tester) => tester.tapAt(const Offset(1000, 700))),
        ('Tab', (tester) => tester.sendKeyEvent(LogicalKeyboardKey.tab)),
        ('Return', (tester) => tester.sendKeyEvent(LogicalKeyboardKey.enter)),
      ]) {
        testPage('is stored by $what', (tester) async {
          await typeAndLeave(tester);
          await leave(tester);
          await settle(tester, rounds: 3);
          expect(unsaved.hasUnwritten, isTrue, reason: 'counted, not stored');
          await flush(tester);
          expect(await stored(tester, sets), 55);
          expect(unsaved.hasUnwritten, isFalse);
        });
      }

      testPage('is neither stored nor given up by Esc', (tester) async {
        await typeAndLeave(tester);
        await press(tester, LogicalKeyboardKey.escape);
        expect(unsaved.hasUnwritten, isTrue, reason: 'typed still');
        await flush(tester);
        expect(await stored(tester, sets), 4);
        await press(tester, LogicalKeyboardKey.tab);
        await flush(tester);
        expect(await stored(tester, sets), 55);
      });

      testPage('is there as the row comes back, which takes the keys from '
          'nobody, and is stored by a click still', (tester) async {
        await typeAndLeave(tester);
        final keys = tester
            .widget<FlatRowNode>(find.byType(FlatRowNode).first)
            .flat
            .rings;
        keys.onFocusAsked!(
          tester.widget<FlatRowNode>(find.byType(FlatRowNode).first).flat.id,
        );
        await tester.pump();
        final holder = FocusManager.instance.primaryFocus;
        final list = tester.state<ScrollableState>(
          find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        list.position.jumpTo(0);
        await settle(tester, rounds: 3);
        expect(tester.widget<TextField>(fieldOf(sets)).controller!.text, '55');
        expect(FocusManager.instance.primaryFocus, holder);
        await tester.tapAt(const Offset(1000, 700));
        await flush(tester);
        expect(await stored(tester, sets), 55);
      });
    });

    for (final (what, x) in [('before', 8.0), ('after', -8.0)]) {
      testPage('takes a press in its box $what the number, and the row none of '
          'it', (tester) async {
        await openNavigator(tester);
        await pumpCounters(tester, noteId: log);
        await type(tester, reps, '7');
        final less = tester.getRect(
          inRow(reps, find.byTooltip(l10n.counterSubtractStep(1))),
        );
        final more = tester.getRect(
          inRow(reps, find.byTooltip(l10n.counterAddStep(1))),
        );
        await tester.tapAt(
          Offset(x > 0 ? less.right + x : more.left + x, less.center.dy),
        );
        await settle(tester);
        expect(find.byType(CounterPerNotePage), findsNothing);
        expect(fieldOf(reps), findsOneWidget);
        final field = tester.widget<TextField>(fieldOf(reps));
        expect(field.focusNode!.hasPrimaryFocus, isTrue);
        expect(
          field.controller!.selection,
          isA<TextSelection>()
              .having((s) => s.isCollapsed, 'collapsed', isTrue)
              .having((s) => s.baseOffset, 'caret', x > 0 ? 0 : 1),
        );
        await expectNameOpens(tester, reps, 'Reps');
      });
    }
  });

  group('A scope that changed', () {
    testPage('by Edit shows the value there at once, and a number typed over '
        'it that was the old one is written', (tester) async {
      await pumpCounters(tester, noteId: log);
      expectValue(sets, 4);
      await choose(tester, sets, l10n.editCounter);
      await tester.tap(find.text(l10n.perNote));
      await tester.pump();
      await tester.tap(find.text(l10n.save));
      await tester.pumpAndSettle();
      await settle(tester);
      expectValue(sets, 1);

      await type(tester, sets, '4');
      await press(tester, LogicalKeyboardKey.enter);
      await flush(tester);
      expect(await stored(tester, sets, noteId: log), 4);
    });

    testPage('by a pull while Reset asks leaves the value of no note alone', (
      tester,
    ) async {
      await pumpCounters(tester);
      await choose(tester, sets, l10n.resetCounter);
      await pulled(tester, () => rescope(sets, CounterScope.perNote));
      await confirm(tester);
      await flush(tester);
      expect(await stored(tester, sets), 4);
      expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
      expect(find.text(l10n.counterResetSuccess), findsNothing);
    });

    testPage('by a pull while a note\'s value is typed does not write it for '
        'everyone', (tester) async {
      await pumpCounters(tester, noteId: log);
      await type(tester, reps, '12');
      await pulled(tester, () => rescope(reps, CounterScope.global));
      await press(tester, LogicalKeyboardKey.enter);
      await flush(tester);
      expect(await stored(tester, reps), 2);
      expect(await stored(tester, reps, noteId: log), 9);
      expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
    });

    testPage('under Values per Note writes neither a number nor a Reset All '
        'for everyone', (tester) async {
      await pumpValues(tester);
      await type(tester, log, '12');
      await pulled(tester, () => rescope(reps, CounterScope.global));
      await press(tester, LogicalKeyboardKey.enter);
      await pulled(tester, () => rescope(reps, CounterScope.perNote));
      await pulled(tester, () => db.counterDao.upsertValue(reps, '', 5));
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.counterNotesReset),
      );
      await tester.pumpAndSettle();
      await pulled(tester, () => rescope(reps, CounterScope.global));
      await confirm(tester);
      await flush(tester);
      expect(await stored(tester, reps), 5);
      expect(await stored(tester, reps, noteId: log), 9);
    });

    for (final what in ['a typed value', '+', '−', 'Reset', 'Reset All']) {
      testPage('before $what in Values per Note leaves everyone\'s value and '
          'the note\'s alone', (tester) async {
        await pumpValues(tester);
        await pulled(tester, () async {
          await db.counterDao.upsertValue(reps, '', 5);
          await rescope(reps, CounterScope.global);
        });
        switch (what) {
          case 'a typed value':
            await type(tester, log, '12');
            await press(tester, LogicalKeyboardKey.enter);
          case '+':
            await tester.tap(more(log));
          case '−':
            await tester.tap(inRow(log, find.byIcon(Icons.remove_rounded)));
          case 'Reset':
            await choose(tester, log, l10n.resetCounter);
            await confirm(tester);
          default:
            await tester.tap(
              find.bySemanticsIdentifier(SemanticsIds.counterNotesReset),
            );
            await tester.pumpAndSettle();
            await confirm(tester);
        }
        await settle(tester);
        await flush(tester);
        expect(await stored(tester, reps), 5);
        expect(await stored(tester, reps, noteId: log), 9);
        expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
        expect(find.text(l10n.counterResetSuccess), findsNothing);
        expect(find.text(l10n.counterResetAllSuccess), findsNothing);
      });
    }

    testPage('by Edit, and the note\'s values cannot be read: the value is '
        'blank, and read as the app is in front again', (tester) async {
      await pumpCounters(tester, noteId: log);
      await choose(tester, sets, l10n.editCounter);
      await tester.tap(find.text(l10n.perNote));
      await tester.pump();
      await tester.runAsync(service.reload);
      await loseValues(tester);
      await tester.tap(find.text(l10n.save));
      await settle(tester);
      expect(service.getCounterById(sets)!.scope, CounterScope.perNote);
      expect(valueOf(sets), findsNothing);
      expect(inRow(sets, find.text('4')), findsNothing);
      await loseValues(tester, back: true);

      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      await type(tester, sets, '4');
      await press(tester, LogicalKeyboardKey.enter);
      await flush(tester);
      expect(await stored(tester, sets, noteId: log), 4);
    });

    testPage('under Add note\'s picker leaves everyone\'s value alone', (
      tester,
    ) async {
      final swim = await openPicker(tester);
      await pulled(tester, () async {
        await db.counterDao.upsertValue(reps, '', 5);
        await rescope(reps, CounterScope.global);
      });
      await pick(tester, 'Swim');
      await settle(tester);
      await flush(tester);
      expect(await stored(tester, reps), 5);
      expect(await stored(tester, reps, noteId: swim), isNull);
      expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
    });
  });

  testPage('a note\'s values that could not be read are blank, and read as the '
      'app is in front again', (tester) async {
    await tester.runAsync(service.reload);
    await loseValues(tester);
    await pumpCounters(tester, noteId: log, loadsNote: false);
    expect((bloc.state as CounterLoaded).loadedNoteId, log);
    expect(valueOf(reps), findsNothing);
    expect(inRow(reps, find.text('2')), findsNothing, reason: 'its start');
    await loseValues(tester, back: true);

    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expectValue(reps, 9);
    await tester.tap(more(reps));
    await settle(tester);
    expectValue(reps, 10);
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
      // Return has the ring on the row, so the first press counts.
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
      expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
      expect(unsaved.hasUnwritten, isFalse);
      await flush(tester);
      expect(await stored(tester, reps, noteId: log), isNot(33));
    });

    testPage(
      'a value typed for a counter that goes meanwhile is said once, and '
      'no quit asks about it',
      (tester) async {
        await pumpValues(tester);
        await type(tester, log, '33');
        await pulled(tester, () => db.counterDao.deleteCounter(reps));
        expect(find.text(l10n.counterNotFound), findsOneWidget);
        expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
        expect(await quit(tester), AppExitResponse.exit);
        expect(asked, 0);
      },
    );

    testPage(
      'a merge under a typed number: Esc shows it, Return puts the number '
      'over it, and no other note hears of either',
      (tester) async {
        await pumpValues(tester);
        await type(tester, log, '20');
        await pulled(tester, () => db.counterDao.upsertValue(reps, log, 50));
        expect(fieldOf(log), findsOneWidget);
        await press(tester, LogicalKeyboardKey.escape);
        expectValue(log, 50);
        await type(tester, log, '20');
        await pulled(tester, () => db.counterDao.upsertValue(reps, log, 60));
        await press(tester, LogicalKeyboardKey.enter);
        expectValue(log, 20);
        await flush(tester);
        expect(await stored(tester, reps, noteId: log), 20);
        expect(await stored(tester, reps, noteId: plan), 3);
      },
    );

    testPage('a typed number whose write fails as its page is left is said on '
        'the page beneath', (tester) async {
      await tester.runAsync(service.reload);
      await pumpValues(tester);
      await type(tester, log, '33');
      held.unreadNote = log;
      unawaited(AppNavigator.goBack());
      await settle(tester);
      expect(find.byType(CounterPerNotePage), findsNothing);
      expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
      held.unreadNote = null;
      await flush(tester);
      expect(await stored(tester, reps, noteId: log), 9);
    });

    testPage(
      'Reset All that fails for one note never says it worked, and leaves '
      'that one as it was',
      (tester) async {
        await tester.runAsync(service.reload);
        await pumpValues(tester);
        held.unreadNote = plan;
        await tester.tap(
          find.bySemanticsIdentifier(SemanticsIds.counterNotesReset),
        );
        await tester.pumpAndSettle();
        await confirm(tester);
        expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
        expect(find.text(l10n.counterResetAllSuccess), findsNothing);
        held.unreadNote = null;
        await flush(tester);
        expect(await stored(tester, reps, noteId: plan), 3);
        expectValue(plan, 3);
      },
    );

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

  group('The keys', () {
    bool hasKeys(WidgetTester tester, String id) => ringsOf(tester).hasKeys(id);
    bool isRinged(WidgetTester tester, String id) =>
        ringsOf(tester).isRinged(id);

    for (final (key, value) in [
      (LogicalKeyboardKey.enter, 20),
      (LogicalKeyboardKey.tab, 20),
      (LogicalKeyboardKey.escape, 4),
    ]) {
      testPage('${key.keyLabel} out of a field a click opened shows the ring, '
          'and the first + counts', (tester) async {
        await pumpCounters(tester);
        await type(tester, sets, '20');
        await press(tester, key);
        expectValue(sets, value);
        expect(isRinged(tester, sets), isTrue);
        await press(tester, LogicalKeyboardKey.equal);
        expectValue(sets, value + 2);
      });
    }

    testPage('a click out of a field shows no ring', (tester) async {
      await pumpCounters(tester);
      await type(tester, sets, '20');
      await tester.tapAt(const Offset(1000, 700));
      await settle(tester, rounds: 3);
      expectValue(sets, 20);
      expect(hasKeys(tester, sets), isTrue);
      expect(isRinged(tester, sets), isFalse);
    });

    testPage(
      'a field left by Return leaves the list where it was scrolled to',
      (tester) async {
        final many = await addMany(tester, 40);
        await pumpCounters(tester);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
        await settle(tester, rounds: 3);
        final id = many.firstWhere(
          (id) => isInView(tester, id) && tester.getCenter(row(id)).dy > 400,
        );
        final at = tester.getTopLeft(row(id));
        await type(tester, id, '20');
        await press(tester, LogicalKeyboardKey.enter);
        expectValue(id, 20);
        expect(isRinged(tester, id), isTrue);
        expect(tester.getTopLeft(row(id)), at);
      },
    );

    group('of the menu bar', () {
      bool isOn(AppCommandId id) =>
          AppCommands.instance.bindingOf(id)?.isEnabled() ?? false;
      const both = [AppCommandId.rename, AppCommandId.delete];

      testPage('leave a row alone while its value is typed, and are on again '
          'after it', (tester) async {
        await pumpCounters(tester);
        await press(tester, LogicalKeyboardKey.home);
        await press(tester, LogicalKeyboardKey.enter);
        tester.testTextInput.enterText('15');
        await tester.pump();
        for (final id in both) {
          expect(isOn(id), isFalse, reason: '$id');
          AppCommands.instance.invoke(id);
          await tester.pumpAndSettle();
        }
        expect(find.byType(AlertDialog), findsNothing);
        expect(fieldOf(laps), findsOneWidget);

        await press(tester, LogicalKeyboardKey.enter);
        expectValue(laps, 15);
        expect([for (final id in both) isOn(id)], [true, true]);
      });

      testPage('hear of a field that opens and closes', (tester) async {
        await pumpCounters(tester);
        await press(tester, LogicalKeyboardKey.home);
        final heard = <bool>[];
        void hear() => heard.add(isOn(AppCommandId.delete));
        AppCommands.instance.addListener(hear);
        addTearDown(() => AppCommands.instance.removeListener(hear));
        await press(tester, LogicalKeyboardKey.enter);
        expect(heard.last, isFalse);
        await press(tester, LogicalKeyboardKey.escape);
        expect(heard.last, isTrue);
      });

      for (final id in both) {
        testPage('${id.name} only brings back a closed window', (tester) async {
          await pumpCounters(tester);
          await press(tester, LogicalKeyboardKey.home);
          tester.binding
            ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
            ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
          expect(isOn(id), isTrue);
          AppCommands.instance.invoke(id);
          tester.binding
            ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
            ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          await settle(tester);
          expect(find.byType(AlertDialog), findsNothing);
          expect(isRinged(tester, laps), isTrue);
          AppCommands.instance.invoke(id);
          await settle(tester);
          expect(find.byType(AlertDialog), findsOneWidget);
        });
      }
    });

    testPage('come to the row whose ⋮ is pressed, and go with it', (
      tester,
    ) async {
      await pumpCounters(tester);
      await press(tester, LogicalKeyboardKey.home);
      expect(hasKeys(tester, laps), isTrue);
      await choose(tester, sets, l10n.vocabularyMoveDown);
      expect(order(tester), [laps, reps, sets]);
      expect(hasKeys(tester, sets), isTrue);
      // The first press after a click shows the ring.
      await press(tester, LogicalKeyboardKey.equal);
      await press(tester, LogicalKeyboardKey.equal);
      expectValue(sets, 6);
      expectValue(laps, 7);
    });

    testPage('⋮ gives them back to the list by Shift+Tab, and Tab takes them '
        'out of the rows', (tester) async {
      bool isIn(Finder what) => find
          .ancestor(
            of: find.byElementPredicate(
              (e) => e == FocusManager.instance.primaryFocus?.context,
            ),
            matching: what,
          )
          .evaluate()
          .isNotEmpty;
      await pumpCounters(tester);
      await press(tester, LogicalKeyboardKey.home);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.tab);
      expect(isIn(row(sets)), isTrue);
      await press(
        tester,
        LogicalKeyboardKey.tab,
        held: LogicalKeyboardKey.shiftLeft,
      );
      expect(isIn(row(sets)), isFalse);
      expect(isRinged(tester, sets), isTrue);

      await press(tester, LogicalKeyboardKey.tab);
      expect(isIn(row(sets)), isTrue);
      await press(tester, LogicalKeyboardKey.tab);
      expect(isIn(find.byType(FlatRowNode)), isFalse);
      expect(hasKeys(tester, sets), isFalse);
    });

    /// The row [id] of [ids] is in view with them, and the one on either side
    /// of it is whole too, as after a step of the arrows.
    void expectShownWithNext(WidgetTester tester, List<String> ids, String id) {
      final at = ids.indexOf(id);
      for (final near in [at - 1, at, at + 1]) {
        if (near < 0 || near >= ids.length) continue;
        expect(
          isInView(tester, ids[near]),
          isTrue,
          reason: 'row $near, by the moved one at $at',
        );
      }
      expect(hasKeys(tester, id), isTrue);
    }

    testPage('a counter moved down step by step past the fold stays in view '
        'with them', (tester) async {
      await addMany(tester, 30);
      await pumpCounters(tester, surface: const Size(1280, 480));
      await press(tester, LogicalKeyboardKey.home);
      for (var i = 0; i < 12; i++) {
        await press(
          tester,
          LogicalKeyboardKey.enter,
          held: LogicalKeyboardKey.controlLeft,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.vocabularyMoveDown));
        await tester.pumpAndSettle();
        await settle(tester, rounds: 4);
        final ids = [for (final counter in service.counters) counter.id];
        expect(ids.indexOf(laps), i + 1);
        expectShownWithNext(tester, ids, laps);
      }
      expect(isInView(tester, sets), isFalse, reason: 'it went past the fold');
      await press(tester, LogicalKeyboardKey.equal);
      await press(tester, LogicalKeyboardKey.equal);
      expectValue(laps, 8);
    });

    testPage('a note moved up past the top of the list does too', (
      tester,
    ) async {
      await tester.runAsync(() async {
        for (var i = 0; i < 20; i++) {
          final note = await db.noteDao.createNote(
            folderId: 'f',
            title: 'Day $i',
          );
          await service.setValueForNote(reps, i, noteId: note.id);
        }
        await service.flush();
      });
      await pumpValues(tester, surface: const Size(1280, 480));
      await press(tester, LogicalKeyboardKey.end);
      final id = order(tester).lastWhere(ringsOf(tester).isRinged);
      for (var i = 0; i < 12; i++) {
        await choose(tester, id, l10n.vocabularyMoveUp);
        final values =
            tester
                    .element(find.byType(ValueStepper).first)
                    .read<CounterPerNoteBloc>()
                    .state
                as CounterPerNoteLoaded;
        final ids = [for (final entry in values.entries) entry.note.id];
        expect(ids.indexOf(id), 20 - i);
        expectShownWithNext(tester, ids, id);
      }
    });

    for (final (what, count) in [('a long list', 40), ('no list at all', 0)]) {
      testPage('a counter added to $what is in view with them', (tester) async {
        if (count == 0) {
          await tester.runAsync(() async {
            for (final id in [laps, sets, reps]) {
              await service.deleteCounter(id);
            }
          });
        }
        await addMany(tester, count);
        await pumpCounters(tester);
        await tester.tap(find.bySemanticsIdentifier(SemanticsIds.counterAdd));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, 'Swims');
        await press(tester, LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        await settle(tester);
        final swims = service.counters.last;
        expect(swims.name, 'Swims');
        expect(isInView(tester, swims.id), isTrue);
        expect(hasKeys(tester, swims.id), isTrue);
      });
    }
  });

  testPage(
    'the longest number, at a zoom of 2.0 in the smallest window, leaves '
    'the name its room, shown and typed',
    (tester) async {
      final errors = await layoutErrorsDuring(() async {
        await pumpCounters(tester, surface: const Size(700, 480), textScale: 2);
        final name = inRow(sets, find.text('Sets'));
        final short = tester.getRect(name);
        final more = tester.getRect(
          inRow(sets, find.byIcon(Icons.add_rounded)),
        );
        final longest = '-${'9' * 18}';
        await type(tester, sets, longest);
        await tester.enterText(fieldOf(sets), '${longest}9');
        await tester.pump();
        expect(
          tester.widget<TextField>(fieldOf(sets)).controller!.text,
          longest,
        );
        for (final isTyped in [true, false]) {
          if (!isTyped) await press(tester, LogicalKeyboardKey.enter);
          expect(tester.getRect(name), short, reason: 'typed: $isTyped');
          expect(
            tester.getRect(inRow(sets, find.byIcon(Icons.add_rounded))),
            more,
            reason: 'typed: $isTyped',
          );
        }
        expectValue(sets, int.parse(longest));
        await flush(tester);
        expect(await stored(tester, sets), int.parse(longest));
      });
      expect([for (final e in errors) e.exceptionAsString()], isEmpty);
    },
  );

  testPage('a click on the value of a note that is not read yet opens nothing, '
      'and one on its name does', (tester) async {
    await openNavigator(tester);
    await tester.runAsync(service.reload);
    await loseValues(tester);
    await pumpCounters(tester, noteId: log, loadsNote: false);
    final stepper = tester.getRect(inRow(reps, find.byType(ValueStepper)));
    for (final at in [
      stepper.centerLeft + const Offset(14, 0),
      stepper.center,
      stepper.centerRight - const Offset(14, 0),
    ]) {
      await tester.tapAt(at);
      await settle(tester);
      expect(find.byType(CounterPerNotePage), findsNothing);
    }
    await tester.tapAt(stepper.center, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(menuLabels(tester), contains(l10n.counterManageNoteValues));
    await press(tester, LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await loseValues(tester, back: true);
    await expectNameOpens(tester, reps, 'Reps');
  });

  group('A screen reader', () {
    SemanticsNode node(WidgetTester tester, String id) => tester.getSemantics(
      find.bySemanticsIdentifier(SemanticsIds.counterRow(id)),
    );

    testPage('has the number with the row, and the next as the keys count it', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpCounters(tester, noteId: log);
      await press(tester, LogicalKeyboardKey.home);
      expect(node(tester, laps), isSemantics(value: '7', isFocused: true));
      expect(node(tester, laps).label, startsWith('Laps'));
      await press(tester, LogicalKeyboardKey.equal);
      expect(node(tester, laps), isSemantics(value: '8', isFocused: true));
      expect(node(tester, reps), isSemantics(value: '9'));
      handle.dispose();
    });

    testPage('has no number of a row that shows none', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpCounters(tester);
      expect(node(tester, reps), isSemantics(value: ''));
      handle.dispose();
    });

    testPage('finds a button where a click opens something alone', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpCounters(tester, noteId: log);
      expect(
        node(tester, sets),
        isSemantics(isButton: false, hasTapAction: false, isFocusable: true),
      );
      expect(
        node(tester, reps),
        isSemantics(isButton: true, hasTapAction: true),
      );
      handle.dispose();
    });
  });

  group('A row is as the spec draws it', () {
    /// All of it but the line under it.
    Rect inkOf(WidgetTester tester, String id) =>
        tester.getRect(inRow(id, find.byType(InkWell)).first);
    Rect iconIn(WidgetTester tester, String id, IconData icon) =>
        tester.getRect(inRow(id, find.byIcon(icon)));

    for (final (zoom, ofTwoLines, ofOne) in [
      (1.0, 50.0, 40.0),
      (1.3, 56.0, 40.0),
      (2.0, 81.0, 46.0),
    ]) {
      testPage('at a zoom of $zoom: $ofTwoLines and $ofOne high, in a column '
          'of 640 under the title', (tester) async {
        /// The spec's zoomed heights are the least, and hang on the letters.
        void expectHeight(String id, double height) {
          final ink = inkOf(tester, id);
          expect(
            ink.height,
            inInclusiveRange(height, zoom == 1 ? height : height + 3),
          );
          for (final part in [
            inRow(id, find.byType(Text)),
            menuButton(id),
            inRow(id, find.byType(FlatRowHandle)),
          ]) {
            for (var i = 0; i < part.evaluate().length; i++) {
              final box = tester.getRect(part.at(i));
              expect(ink.expandToInclude(box), ink, reason: '$box in $ink');
            }
          }
        }

        await pumpValues(tester, noteId: log, textScale: zoom);
        expectHeight(log, ofOne);
        unawaited(AppNavigator.goBack());
        await settle(tester);
        for (final id in [laps, sets, reps]) {
          expectHeight(id, ofTwoLines);
        }
        final page = tester.getRect(find.byType(CustomScrollView));
        final title = tester.getRect(find.text(l10n.countersCount(3)));
        expect(iconIn(tester, laps, Icons.public_rounded).left, title.left);
        expect(title.left, page.left + 22);
        expect(inkOf(tester, laps).left, page.left + 12);
        expect(inkOf(tester, laps).right, page.left + 640 - 12);
      });
    }

    testPage('its + stands still while the number grows, and its − up to '
        '99,999', (tester) async {
      await pumpCounters(tester);
      final row = inkOf(tester, sets);
      final more = iconIn(tester, sets, Icons.add_rounded);
      final less = iconIn(tester, sets, Icons.remove_rounded);
      for (final value in [99998, 999998, 999999999998]) {
        await type(tester, sets, '${value - 2}');
        await press(tester, LogicalKeyboardKey.enter);
        await tester.tap(inRow(sets, find.byIcon(Icons.add_rounded)));
        await settle(tester, rounds: 3);
        expectValue(sets, value);
        expect(iconIn(tester, sets, Icons.add_rounded), more, reason: '$value');
        expect(
          iconIn(tester, sets, Icons.remove_rounded).left,
          value < 100000 ? less.left : lessThan(less.left),
          reason: '$value',
        );
        expect(inkOf(tester, sets), row);
      }
    });

    testPage('its chevron stands under the + of the others', (tester) async {
      await pumpCounters(tester);
      expect(
        iconIn(tester, reps, Icons.chevron_right).center.dx,
        iconIn(tester, sets, Icons.add_rounded).center.dx,
      );
    });

    testPage('a name that is cut has the whole of it in its tooltip, and one '
        'that is not has none', (tester) async {
      const long =
          'Push-ups, sit-ups and squats of every morning before breakfast, and '
          'those of the evening with them';
      final id = (await tester.runAsync(
        () => service.addCounter(name: long, startValue: 12345),
      ))!;
      await pumpCounters(tester);
      expect(isCut(tester, inRow(id, find.text(long))), isTrue);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      for (final (name, times) in [(long, 2), ('Sets', 1)]) {
        await mouse.moveTo(tester.getCenter(find.text(name)));
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text(name), findsNWidgets(times));
      }
    });
  });

  for (final (locale, zoom, theme, name) in [
    (const Locale('en'), 2.0, AppTheme.light, 'light'),
    (const Locale('de'), 1.3, AppTheme.dark, 'dark'),
    for (final locale in const [Locale('de'), Locale('ro')]) ...[
      (locale, 2.0, AppTheme.light, 'light'),
      (locale, 2.0, AppTheme.dark, 'dark'),
    ],
  ]) {
    testPage('$locale at a zoom of $zoom in the smallest window, $name: every '
        'name and number of both pages is there whole', (tester) async {
      await tester.runAsync(() async {
        await service.setGlobalValue(laps, 12345);
        await service.setGlobalValue(sets, -98765);
        await service.setValueForNote(reps, 54321, noteId: log);
        await service.flush();
      });

      /// What the page says at its top, and in the rows the name and the number
      /// of each, whole and clear of each other.
      void expectWhole(List<String> ofBar, Map<String, (String, int)> rows) {
        for (final text in ofBar) {
          expect(isCut(tester, find.text(text)), isFalse, reason: text);
        }
        for (final MapEntry(key: id, value: (name, value)) in rows.entries) {
          final itsName = inRow(id, find.text(name));
          final itsValue = inRow(id, find.text('$value'));
          expect(isCut(tester, itsName), isFalse, reason: name);
          final number = tester.renderObject<RenderParagraph>(
            find.descendant(of: itsValue, matching: find.byType(RichText)),
          );
          expect(
            number.size.width,
            greaterThanOrEqualTo(number.getMaxIntrinsicWidth(double.infinity)),
            reason: '$value',
          );
          final less = tester.getRect(
            inRow(id, find.byIcon(Icons.remove_rounded)),
          );
          final more = tester.getRect(
            inRow(id, find.byIcon(Icons.add_rounded)),
          );
          expect(tester.getRect(itsName).right, lessThan(less.left));
          expect(tester.getRect(itsValue).left, greaterThan(less.right));
          expect(tester.getRect(itsValue).right, lessThan(more.left));
        }
      }

      final errors = await layoutErrorsDuring(() async {
        await pumpValues(
          tester,
          noteId: log,
          surface: const Size(700, 480),
          theme: theme(),
          locale: locale,
          textScale: zoom,
        );
        final itsWords = await AppLocalizations.delegate.load(locale);
        expectWhole(
          ['Reps', itsWords.counterPerNoteValues],
          {log: ('Log', 54321), plan: ('Plan', 3)},
        );
        await tester.tap(inRow(log, find.byTooltip(itsWords.counterSetValue)));
        await tester.pump();
        unawaited(AppNavigator.goBack());
        await settle(tester);
        expectWhole(
          [itsWords.countersCount(3)],
          {laps: ('Laps', 12345), sets: ('Sets', -98765)},
        );
      });
      expect([for (final e in errors) e.exceptionAsString()], isEmpty);
    });
  }
}

/// Holds every statement about counters while it has a [gate], as a database
/// that is busy would.
class _HeldCounters extends QueryInterceptor {
  Completer<void>? gate;

  /// The code of SQLite's that every write of a value fails with.
  int? refusesWith;

  /// The note whose values cannot be read.
  String? unreadNote;

  void release() {
    gate?.complete();
    gate = refusesWith = unreadNote = null;
  }

  Future<void> _wait(String statement) async {
    if (gate case final gate? when statement.contains('counter')) {
      await gate.future;
    }
  }

  void _refuse(String statement) {
    if (refusesWith case final code? when statement.contains('counter_val')) {
      throw SqliteException(extendedResultCode: code, message: 'refused');
    }
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    await _wait(statement);
    if (statement.contains('counter_val') && args.contains(unreadNote)) {
      throw StateError('not read');
    }
    return super.runSelect(executor, statement, args);
  }

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    await _wait(statement);
    _refuse(statement);
    return super.runInsert(executor, statement, args);
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    await _wait(statement);
    _refuse(statement);
    return super.runUpdate(executor, statement, args);
  }
}
