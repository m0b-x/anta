import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/pairing/pairing_bloc.dart';
import 'package:anta/bloc/share/share_bloc.dart';
import 'package:anta/bloc/sync/sync_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/dev_options.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/vocabulary.dart';
import 'package:anta/pages/database_settings_page.dart';
import 'package:anta/pages/developer_options_page.dart';
import 'package:anta/pages/settings_page.dart';
import 'package:anta/pages/sync_settings_page.dart';
import 'package:anta/pages/vocabulary_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/database_manager.dart';
import 'package:anta/services/dev_options_service.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/pairing_service.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/vocabulary_service.dart';
import 'package:anta/widgets/settings_panel.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../services/pairing_support.dart';
import '../support/fake_share_service.dart';
import 'support/database_settings_robot.dart';
import 'support/layout_errors.dart';
import 'support/settings_platform_fakes.dart';
import 'support/shell_harness.dart';

/// Puts the Sync page in a step, which the account fakes cannot reach.
class _SteppingSyncBloc extends SyncBloc {
  _SteppingSyncBloc({required super.authService});

  void show(SyncState state) => emit(state);
}

/// The app's own settings pages in the Mac's panel: what each of them does to
/// the window it is in, which on the phone is its route
/// (`split_panel_test.dart` has the panel itself, over stub pages).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final l10n = AppLocalizationsEn();
  late Directory tempDir;
  late ShellHarness shell;

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
    tempDir = await Directory.systemTemp.createTemp('anta_settings_panel');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
  });

  tearDownAll(() async {
    await AppDatabase.deleteAllData();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() {
    SettingsPanelRoute.forgetLastLeft();
    shell = ShellHarness();
  });

  Finder id(String identifier) => find.bySemanticsIdentifier(identifier);
  Finder panel() => id(SemanticsIds.settingsPanel);

  /// The pages read a database, which answers in real time alone.
  Future<void> settle(WidgetTester tester, {int rounds = 14}) =>
      DatabaseSettingsRobot(tester).settle(rounds: rounds);

  Future<SettingsPanelRoute> openAt(
    WidgetTester tester,
    Widget page,
    NavDestinationKind kind,
  ) async {
    unawaited(shell.open(NavDestination(kind), page: page));
    await settle(tester);
    return shell.routes.pushed.whereType<SettingsPanelRoute>().last;
  }

  NavDestinationKind? sectionOf(SettingsPanelRoute route) =>
      route.pages.section?.kind;

  group('a word list with an unsaved word', () {
    late AppDatabase db;
    late Vocabulary exercises;

    setUp(() async {
      db = await openTestDatabase();
      VocabularyService.reset();
      SettingsService.reset();
      SettingsService.forTesting(db);
      exercises = await (await VocabularyService.forTesting(
        db,
      )).createVocabulary(name: 'Exercises', terms: const ['Squat']);
    });

    tearDown(() async {
      VocabularyService.reset();
      SettingsService.reset();
      await db.close();
    });

    final close = find.byTooltip(l10n.close);
    final answers = <bool>[];

    /// Each way, whether the panel closes by it, and whether only the word
    /// list goes.
    final ways = <String, (bool, Future<void> Function(WidgetTester))>{
      '✕': (true, (tester) => tester.tap(close)),
      'Esc': (
        true,
        (tester) async {
          // From the column, as it opens; a field has an Esc of its own.
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        },
      ),
      'a click outside': (
        true,
        (tester) => tester.tapAt(const Offset(99, 700)),
      ),
      'another row': (
        false,
        (tester) => tester.tap(id(SemanticsIds.settingsHubRow('settings'))),
      ),
      'the way back': (
        false,
        (tester) => tester.tap(id(SemanticsIds.settingsPaneBack)),
      ),
      '⌘[': (false, (tester) async => unawaited(AppNavigator.goBack())),
      '⌘Q': (
        false,
        (tester) async =>
            unawaited(QuitGuard.instance.mayQuit().then(answers.add)),
      ),
      'a call from elsewhere': (
        false,
        (tester) async => unawaited(
          shell.open(
            const NavDestination(NavDestinationKind.settings),
            page: const SettingsPage(),
          ),
        ),
      ),
    };

    for (final MapEntry(key: name, value: (closes, leave)) in ways.entries) {
      testWidgets('$name asks once: keep holds the panel, the page and the '
          'word, discard lets them go', (tester) async {
        answers.clear();
        const channel = MethodChannel(MacWindow.channelName);
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (_) async => null);
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

        await shell.pump(tester);
        final route = await openAt(
          tester,
          const StubPage('editor settings'),
          NavDestinationKind.markdownSettings,
        );
        unawaited(
          AppNavigator.push<Vocabulary>(
            tester.element(find.text('page editor settings')),
            VocabularyEditorPage(initial: exercises),
            kind: UnstampedPage.vocabularyEditor,
          ),
        );
        await settle(tester);
        final field = find.descendant(
          of: id(SemanticsIds.vocabularyEditorName),
          matching: find.byType(EditableText),
          matchRoot: true,
        );
        await tester.enterText(field, 'Gym');
        await settle(tester, rounds: 3);

        await leave(tester);
        await settle(tester);
        expect(id(SemanticsIds.unsavedDialog), findsOneWidget);
        await tester.tap(id(SemanticsIds.unsavedKeepEditing));
        await settle(tester);
        expect(id(SemanticsIds.unsavedDialog), findsNothing, reason: 'once');
        expect(panel(), findsOneWidget);
        expect(route.pages.stackOf(ShellColumn.detail), hasLength(2));
        expect(tester.widget<EditableText>(field).controller.text, 'Gym');
        if (name == '⌘Q') expect(answers, [false]);

        await leave(tester);
        await settle(tester);
        await tester.tap(id(SemanticsIds.unsavedDiscard));
        await settle(tester);
        expect(id(SemanticsIds.unsavedDialog), findsNothing, reason: 'once');
        expect(find.byType(VocabularyEditorPage), findsNothing);
        expect(panel(), closes ? findsNothing : findsOneWidget);
        if (name == '⌘Q') expect(answers, [false, true]);
        if (!closes) {
          expect(
            sectionOf(route),
            name == 'another row' || name == 'a call from elsewhere'
                ? NavDestinationKind.settings
                : NavDestinationKind.markdownSettings,
          );
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });

  group('the commands on a database', () {
    late SharedPreferences prefs;
    late AppDatabase settingsDb;

    setUp(() async {
      await AppDatabase.deleteAllData();
      prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      final manager = await DatabaseManager.getInstance();
      await manager.createDatabase('gym_notes');
      await manager.createDatabase('work');
      SettingsService.reset();
      settingsDb = await openTestDatabase();
      SettingsService.forTesting(settingsDb);
    });

    tearDown(() async {
      SettingsService.reset();
      await settingsDb.close();
    });

    final commands =
        <String, Future<void> Function(WidgetTester, DatabaseSettingsRobot)>{
          'New database': (tester, robot) async {
            await _press(tester, l10n.createNewDatabase);
            await robot.enterName('travel');
            await robot.confirmDialog();
            await robot.settleUntil(() => robot.shows(l10n.databaseCreated));
          },
          'Rename': (tester, robot) async {
            await robot.openMenu('work');
            await robot.chooseFromMenu(l10n.rename);
            await robot.enterName('office');
            await robot.confirmDialog();
            await robot.settleUntil(() => robot.shows(l10n.databaseRenamed));
          },
          'Optimize': (tester, robot) async {
            await _press(tester, l10n.optimizeDatabase);
            await robot.settleUntil(
              () => robot.shows(l10n.optimizeAlreadyCompact),
            );
          },
          'Delete all': (tester, robot) async {
            await _press(tester, l10n.deleteAllData);
            await robot.confirmDialog();
            await robot.settleUntil(() => robot.shows(l10n.dataDeleted));
          },
        };
    for (final MapEntry(key: name, value: run) in commands.entries) {
      testWidgets('the ring of $name closes, and the pane is still there', (
        tester,
      ) async {
        recordMethodCalls(SystemChannels.platform);
        if (name == 'Optimize') {
          await tester.runAsync(
            () async => (await AppDatabase.getInstance())
                .customSelect('SELECT 1')
                .get(),
          );
        }
        await shell.pump(tester);
        final route = await openAt(
          tester,
          const DatabaseSettingsPage(),
          NavDestinationKind.databaseSettings,
        );
        final robot = DatabaseSettingsRobot(tester);
        await robot.settleUntil(
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        );

        await run(tester, robot);
        expect(robot.showsLoading, isFalse);
        expect(route.isActive, isTrue);
        expect(
          find.byType(DatabaseSettingsPage, skipOffstage: false),
          findsOneWidget,
        );
        expect(sectionOf(route), NavDestinationKind.databaseSettings);
        if (name == 'Delete all') {
          // Its question to start again stays, over the panel.
          expect(robot.showsDialog, isTrue);
        } else {
          expect(route.isCurrent, isTrue);
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await settle(tester, rounds: 3);
      });
    }

    testWidgets('the page fits its pane at 700 x 480 in German at zoom 2.0', (
      tester,
    ) async {
      final errors = await layoutErrorsDuring(() async {
        await shell.pump(
          tester,
          surface: const Size(700, 480),
          locale: const Locale('de'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
        );
        await openAt(
          tester,
          const DatabaseSettingsPage(),
          NavDestinationKind.databaseSettings,
        );
        await _press(tester, AppLocalizationsDe().deleteAllData, tap: false);
      });
      expect(errors, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester, rounds: 3);
    });
  });

  group('the developer options', () {
    setUp(() async {
      await AppDatabase.deleteAllData();
      DevOptions.instance.lockDeveloperMode();
      final db = await AppDatabase.getInstance();
      await db.userSettingsDao.setValue(
        'dev_options',
        jsonEncode({'developerModeUnlocked': true}),
      );
      SettingsService.reset();
      await SettingsService.getInstance();
      DevOptionsService.reset();
      await DevOptionsService.getInstance();
    });

    tearDown(() {
      DevOptions.instance.lockDeveloperMode();
      DevOptionsService.reset();
      SettingsService.reset();
    });

    for (final (name, button) in [
      ('Lock', SemanticsIds.developerOptionsLock),
      ('Reset', SemanticsIds.developerOptionsReset),
    ]) {
      testWidgets('$name leads to General, and their row goes with the mode', (
        tester,
      ) async {
        final row = SemanticsIds.settingsHubRow('developerOptions');
        await shell.pump(tester);
        final route = await openAt(
          tester,
          const DeveloperOptionsPage(),
          NavDestinationKind.developerOptions,
        );
        expect(id(row), findsOneWidget);

        await tester.scrollUntilVisible(
          id(button),
          200,
          scrollable: _scrollOf(DeveloperOptionsPage),
        );
        await settle(tester, rounds: 2);
        await tester.tap(id(button));
        await settle(tester);
        if (id(SemanticsIds.sheetConfirm).evaluate().isNotEmpty) {
          await tester.tap(id(SemanticsIds.sheetConfirm));
          await settle(tester);
        }
        expect(sectionOf(route), NavDestinationKind.settings);
        expect(route.pages.stackOf(ShellColumn.detail), hasLength(1));
        expect(find.byType(DeveloperOptionsPage), findsNothing);
        // A reset forgets the unlock, which the next launch finds.
        expect(id(row), name == 'Lock' ? findsNothing : findsOneWidget);
        expect(panel(), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await settle(tester, rounds: 3);
      });
    }
  });

  group('Sync', () {
    late AppDatabase db;
    late FakePairingGateway gateway;
    late _SteppingSyncBloc sync;

    setUp(() async {
      DatabaseLifecycle.notifyDatabaseSwitching();
      SettingsService.reset();
      PairingService.reset();
      db = await openTestDatabase();
      final auth = FakeAuthService(available: true, user: userA);
      gateway = FakePairingGateway();
      await PairingService.forTesting(
        auth: auth,
        gateway: gateway,
        settings: SettingsService.forTesting(db),
      );
      GetIt.I
        ..registerFactory<ShareBloc>(
          () => ShareBloc(
            service: () async =>
                FakeShareService(availability: const ShareNotPaired()),
            calendarChanges: const Stream.empty(),
          ),
        )
        ..registerFactory<SyncBloc>(
          () => sync = _SteppingSyncBloc(authService: auth),
        )
        ..registerFactory<PairingBloc>(
          () => PairingBloc(authService: auth, gateway: gateway),
        );
    });

    tearDown(() async {
      await GetIt.I.reset();
      DatabaseLifecycle.notifyDatabaseSwitching();
      SettingsService.reset();
      PairingService.reset();
      await gateway.dispose();
      await db.close();
    });

    testWidgets('while it brings a database in nothing closes the pane, and '
        'after that everything does', (tester) async {
      await shell.pump(tester);
      final route = await openAt(
        tester,
        const SyncSettingsPage(),
        NavDestinationKind.syncSettings,
      );
      final close = find.byTooltip(l10n.close);

      sync.show(const SyncSignedIn(userA, stepInFlight: true));
      await settle(tester, rounds: 3);
      expect(route.pages.isHeld.value, isTrue);
      await tester.tap(close, warnIfMissed: false);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.tapAt(const Offset(99, 700));
      await settle(tester);
      await tester.tap(id(SemanticsIds.settingsHubRow('settings')));
      await settle(tester);
      expect(sectionOf(route), NavDestinationKind.syncSettings);
      expect(route.isCurrent, isTrue);

      sync.show(const SyncSignedIn(userA));
      await settle(tester, rounds: 3);
      expect(route.pages.isHeld.value, isFalse);
      await tester.tap(close);
      await settle(tester);
      expect(panel(), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}

/// The list of [page], and not the line its search field scrolls.
Finder _scrollOf(Type page) => find
    .descendant(
      of: find.byType(page),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    )
    .first;

/// Presses the button [label] of the Databases page, as the robot does on the
/// phone; that one scrolls the window's first list, which here is the column.
Future<void> _press(
  WidgetTester tester,
  String label, {
  bool tap = true,
}) async {
  final robot = DatabaseSettingsRobot(tester);
  final list = tester
      .state<ScrollableState>(_scrollOf(DatabaseSettingsPage))
      .position;
  while (find.text(label).evaluate().isEmpty &&
      list.pixels < list.maxScrollExtent) {
    list.jumpTo((list.pixels + 200).clamp(0.0, list.maxScrollExtent));
    await tester.pump();
  }
  await tester.ensureVisible(find.text(label));
  await robot.settle(rounds: 2);
  if (!tap) return;
  await tester.tap(
    find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    ),
  );
  await robot.settle();
}
