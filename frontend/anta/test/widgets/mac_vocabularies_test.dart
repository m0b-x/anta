import 'dart:async';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/vocabulary.dart';
import 'package:anta/models/vocabulary_editor_mode.dart';
import 'package:anta/pages/settings_page.dart';
import 'package:anta/pages/vocabularies_page.dart';
import 'package:anta/pages/vocabulary_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/shell_controller.dart' show ShellColumn;
import 'package:anta/services/vocabulary_service.dart';
import 'package:anta/widgets/column_empty_state.dart';
import 'package:anta/widgets/settings_panel.dart';
import 'package:anta/widgets/settings_reorder.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/pane_guidelines.dart';
import 'support/shell_harness.dart';

/// The word lists and the page of one in the pane of the Mac's Settings (§8 of
/// `docs/macos-counters-charts-spec.md`): Add and Save in the header, the
/// right-click, ⌘↩, and what leaving a changed list asks. What the two pages do
/// on either layout is in their own suites, `test/pages/`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final l10n = AppLocalizationsEn();
  late AppDatabase db;
  late VocabularyService service;
  late ShellHarness shell;
  late Vocabulary exercises;
  late Vocabulary foods;

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  setUp(() async {
    SettingsPanelRoute.forgetLastLeft();
    VocabularyService.reset();
    SettingsService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
    service = await VocabularyService.forTesting(db);
    exercises = await service.createVocabulary(
      name: 'Exercises',
      terms: const ['Squat', ';; Legs', 'Lunge'],
    );
    foods = await service.createVocabulary(name: 'Foods', terms: const ['Oat']);
    shell = ShellHarness();
  });

  tearDown(() async {
    VocabularyService.reset();
    SettingsService.reset();
    await db.close();
  });

  Finder id(String identifier) => find.bySemanticsIdentifier(identifier);
  Finder row(Vocabulary list) => id(SemanticsIds.vocabularyRow(list.id));
  Finder fieldOf(String identifier) => find.descendant(
    of: id(identifier),
    matching: find.byType(EditableText),
    matchRoot: true,
  );
  Finder name() => fieldOf(SemanticsIds.vocabularyEditorName);
  Finder composer() => fieldOf(SemanticsIds.vocabularyComposerField);
  Finder save() => find.descendant(
    of: id(SemanticsIds.vocabularyEditorSave),
    matching: find.byType(TextButton),
  );
  Finder panel() => id(SemanticsIds.settingsPanel);
  Finder question() => id(SemanticsIds.unsavedDialog);
  final page = find.byType(VocabularyEditorPage);

  /// The pages read a database, which answers in real time alone.
  Future<void> settle(WidgetTester tester, {int rounds = 14}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// The lists over a page of the column.
  Future<SettingsPanelRoute> openLists(
    WidgetTester tester, {
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double textScale = 1,
    ThemeData? theme,
  }) async {
    useMacLayout(tester, surface: surface);
    await tester.pumpWidget(
      shell.app(
        theme: theme,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    );
    unawaited(
      shell.open(
        const NavDestination(NavDestinationKind.markdownSettings),
        page: const StubPage('editor settings'),
      ),
    );
    await settle(tester);
    unawaited(
      AppNavigator.toVocabularies(
        tester.element(find.text('page editor settings')),
      ),
    );
    await settle(tester);
    expect(find.byType(VocabulariesPage), findsOneWidget);
    return shell.routes.pushed.whereType<SettingsPanelRoute>().last;
  }

  /// [openLists] with [exercises] opened by a click on its row.
  Future<SettingsPanelRoute> openList(
    WidgetTester tester, {
    VocabularyEditorMode mode = VocabularyEditorMode.list,
  }) async {
    await tester.runAsync(
      () async =>
          (await SettingsService.getInstance()).setVocabularyEditorMode(mode),
    );
    final route = await openLists(tester);
    await tester.tap(row(exercises));
    await settle(tester);
    expect(page, findsOneWidget);
    return route;
  }

  Vocabulary held(Vocabulary list) =>
      service.vocabularies.singleWhere((other) => other.id == list.id);
  List<String> termsOf(Vocabulary list) => [
    for (final item in held(list).items) item.term,
  ];

  /// The lists and their terms as the tables hold them: a write moves a row's
  /// version and clock, so equal means none happened.
  Future<List<Object>> stored(WidgetTester tester) async =>
      (await tester.runAsync<List<Object>>(
        () async => [
          ...await db.vocabularyDao.getAllVocabularies(),
          ...await db.vocabularyDao.getAllItems(),
        ],
      ))!;

  Future<void> openComposer(WidgetTester tester) async {
    await tester.ensureVisible(id(SemanticsIds.vocabularyAddTerm));
    await tester.pumpAndSettle();
    await tester.tap(id(SemanticsIds.vocabularyAddTerm));
    await settle(tester, rounds: 3);
  }

  Future<void> commandReturn(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await settle(tester);
  }

  Future<void> rightClick(WidgetTester tester, Finder of) async {
    await tester.tap(of, buttons: kSecondaryButton);
    await settle(tester, rounds: 6);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester, rounds: 3);
  }

  group('the lists', () {
    testWidgets('have Add at the end of the header and nothing floating: a new '
        'list opens over them and is there once saved', (tester) async {
      final route = await openLists(tester);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip(l10n.createVocabulary), findsOneWidget);
      final add = id(SemanticsIds.vocabulariesAdd);
      expect(
        tester.getRect(panel()).right - tester.getRect(add).right,
        ShellMetrics.paneHeaderEnd,
      );

      await tester.tap(add);
      await settle(tester);
      expect(tester.widget<VocabularyEditorPage>(page).initial, isNull);
      expect(route.pages.stackOf(ShellColumn.detail), hasLength(3));
      await tester.enterText(name(), 'Tools');
      await tester.pump();
      await tester.tap(save());
      await settle(tester);
      expect(page, findsNothing);
      expect(row(service.vocabularies.last), findsOneWidget);
      expect(find.text('Tools'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('show a list\'s new name once it is saved', (tester) async {
      await openList(tester);
      await tester.enterText(name(), 'Gym');
      await tester.pump();
      await tester.tap(save());
      await settle(tester);
      expect(
        tester.getSemantics(row(exercises)).getSemanticsData().label,
        startsWith('Gym\n'),
      );
      await leave(tester);
    });

    testWidgets('have on a right-click what ⋮ has, at the pointer', (
      tester,
    ) async {
      await openLists(tester);
      const entries = [
        SemanticsIds.vocabularyMenuEdit,
        SemanticsIds.vocabularyMenuToggle,
        SemanticsIds.vocabularyMenuByName,
        SemanticsIds.vocabularyMenuUp,
        SemanticsIds.vocabularyMenuDown,
        SemanticsIds.vocabularyMenuDelete,
      ];
      await tester.tap(id(SemanticsIds.vocabularyRowMenu(exercises.id)));
      await settle(tester, rounds: 6);
      for (final entry in entries) {
        expect(id(entry), findsOneWidget);
      }
      final underButton = tester.getTopLeft(
        id(SemanticsIds.vocabularyMenuEdit),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester, rounds: 6);

      await rightClick(tester, row(exercises));
      for (final entry in entries) {
        expect(id(entry), findsOneWidget);
      }
      expect(
        tester.getTopLeft(id(SemanticsIds.vocabularyMenuEdit)).dx,
        lessThan(underButton.dx),
      );
      await tester.tap(id(SemanticsIds.vocabularyMenuDown));
      await settle(tester);
      expect(
        [for (final list in service.vocabularies) list.id],
        [foods.id, exercises.id],
      );

      await rightClick(tester, row(exercises));
      await tester.tap(id(SemanticsIds.vocabularyMenuToggle));
      await settle(tester);
      expect(held(exercises).isEnabled, isFalse);

      await rightClick(tester, row(exercises));
      await tester.tap(id(SemanticsIds.vocabularyMenuEdit));
      await settle(tester);
      expect(
        tester.widget<VocabularyEditorPage>(page).initial?.id,
        exercises.id,
      );
      await leave(tester);
    });

    testWidgets('a right-click\'s Delete asks: a no keeps the list, a yes '
        'takes it', (tester) async {
      await openLists(tester);
      for (final answer in [l10n.cancel, l10n.delete]) {
        await rightClick(tester, row(foods));
        await tester.tap(id(SemanticsIds.vocabularyMenuDelete));
        await settle(tester);
        expect(
          find.text(l10n.deleteVocabularyConfirm('Foods')),
          findsOneWidget,
        );
        await tester.tap(find.text(answer).last);
        await settle(tester);
        expect(
          row(foods),
          answer == l10n.cancel ? findsOneWidget : findsNothing,
        );
      }
      expect(service.vocabularies.single.id, exercises.id);
      await tester.pump(const Duration(seconds: 10));
      await leave(tester);
    });

    testWidgets('are redrawn for a pull, and a menu open on a list that went '
        'does nothing', (tester) async {
      await openLists(tester);
      await rightClick(tester, row(foods));
      await tester.runAsync(() async {
        await db.vocabularyDao.importVocabulary(
          VocabulariesCompanion(
            id: const Value('pulled'),
            name: const Value('Pulled'),
            createdAt: Value(DateTime.utc(2026)),
            updatedAt: Value(DateTime.utc(2026)),
          ),
        );
        await service.deleteVocabulary(foods.id);
        await service.reload();
      });
      await settle(tester, rounds: 3);
      await tester.tap(id(SemanticsIds.vocabularyMenuEdit));
      await settle(tester);
      expect(page, findsNothing);
      expect(row(foods), findsNothing);
      expect(id(SemanticsIds.vocabularyRow('pulled')), findsOneWidget);
      await leave(tester);
    });

    testWidgets('a row is lifted by its handle and not by a held press', (
      tester,
    ) async {
      await openLists(tester);
      final far = Offset(0, tester.getSize(row(exercises)).height * 1.5);
      List<String> order() => [
        for (final list in service.vocabularies) list.id,
      ];

      Future<void> drag(Offset from, {required Duration held}) async {
        final gesture = await tester.startGesture(
          from,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump(held);
        for (var i = 0; i < 6; i++) {
          await gesture.moveBy(far / 6);
          await tester.pump(const Duration(milliseconds: 30));
        }
        await gesture.up();
        await settle(tester);
      }

      await drag(
        tester.getCenter(row(exercises)),
        held: const Duration(seconds: 1),
      );
      expect(order(), [exercises.id, foods.id]);

      await drag(
        tester.getCenter(
          find.descendant(
            of: row(exercises),
            matching: find.byType(ReorderHandle),
          ),
        ),
        held: const Duration(milliseconds: 20),
      );
      expect(order(), [foods.id, exercises.id]);
      await leave(tester);
    });
  });

  /// Each way, and whether the panel closes by it.
  final ways = <String, (bool, Future<void> Function(WidgetTester))>{
    'the way back': (
      false,
      (tester) => tester.tap(id(SemanticsIds.settingsPaneBack)),
    ),
    'a row of the column': (
      false,
      (tester) => tester.tap(id(SemanticsIds.settingsHubRow('settings'))),
    ),
    '✕': (true, (tester) => tester.tap(find.byTooltip(l10n.close))),
    'Esc': (true, (tester) => tester.sendKeyEvent(LogicalKeyboardKey.escape)),
    'a click outside': (true, (tester) => tester.tapAt(const Offset(99, 700))),
  };

  group('leaving a list', () {
    for (final MapEntry(key: way, value: (closes, go)) in ways.entries) {
      testWidgets(
        '$way asks once over a word still in the composer: a no keeps '
        'it, a yes writes nothing',
        (tester) async {
          final before = await stored(tester);
          final route = await openList(tester);
          await openComposer(tester);
          await tester.enterText(composer(), 'Press');
          await settle(tester, rounds: 3);

          await go(tester);
          await settle(tester);
          expect(question(), findsOneWidget);
          await tester.tap(id(SemanticsIds.unsavedKeepEditing));
          await settle(tester);
          expect(question(), findsNothing, reason: 'once');
          expect(route.pages.stackOf(ShellColumn.detail), hasLength(3));
          expect(
            tester.widget<EditableText>(composer()).controller.text,
            'Press',
          );

          await go(tester);
          await settle(tester);
          await tester.tap(id(SemanticsIds.unsavedDiscard));
          await settle(tester);
          expect(question(), findsNothing, reason: 'once');
          expect(page, findsNothing);
          expect(panel(), closes ? findsNothing : findsOneWidget);
          expect(await stored(tester), before);
          expect(tester.takeException(), isNull);
          await leave(tester);
        },
      );

      testWidgets('$way asks nothing while nothing differs', (tester) async {
        await openList(tester);
        await tester.enterText(name(), 'Gym');
        await tester.enterText(name(), 'Exercises');
        await settle(tester, rounds: 3);
        await go(tester);
        await settle(tester);
        expect(question(), findsNothing);
        expect(page, findsNothing);
        expect(panel(), closes ? findsNothing : findsOneWidget);
        await leave(tester);
      });
    }

    for (final (way, go) in <(String, VoidCallback)>[
      ('the way back', () => unawaited(AppNavigator.goBack())),
      ('a pop of the panel', () => unawaited(shell.navigator.maybePop())),
    ]) {
      testWidgets('a road from elsewhere takes the place of the question of '
          '$way, and opens nothing over it', (tester) async {
        final route = await openList(tester);
        await tester.enterText(name(), 'Gym');
        await settle(tester, rounds: 3);
        final openRoutes = shell.routes.pushed.length;

        go();
        await settle(tester);
        expect(question(), findsOneWidget);
        unawaited(
          shell.open(
            const NavDestination(NavDestinationKind.settings),
            page: const SettingsPage(),
          ),
        );
        await settle(tester);
        expect(question(), findsOneWidget);
        expect(shell.routes.pushed, hasLength(openRoutes));
        await tester.tap(id(SemanticsIds.unsavedDiscard));
        await settle(tester);
        expect(question(), findsNothing, reason: 'once');
        expect(route.pages.section?.kind, NavDestinationKind.settings);
        await leave(tester);
      });
    }

    testWidgets('as a page over the window the way back asks as well', (
      tester,
    ) async {
      await openLists(tester);
      unawaited(
        shell.navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => VocabularyEditorPage(initial: exercises),
          ),
        ),
      );
      await settle(tester);
      await tester.enterText(name(), 'Gym');
      await tester.pump();
      unawaited(shell.navigator.maybePop());
      await settle(tester);
      expect(question(), findsOneWidget);
      await tester.tap(id(SemanticsIds.unsavedDiscard));
      await settle(tester);
      expect(page, findsNothing);
      await leave(tester);
    });
  });

  group('Save', () {
    testWidgets('is a header\'s text button, 28 high, and off without a name', (
      tester,
    ) async {
      await openList(tester);
      expect(tester.getSize(save()).height, ShellMetrics.toolbarButtonSize);
      final style = tester.widget<TextButton>(save()).style!;
      expect(style.textStyle!.resolve({})!.fontSize, 13);
      expect(style.textStyle!.resolve({})!.fontWeight, FontWeight.w600);

      await tester.enterText(name(), ' ');
      await tester.pump();
      expect(tester.widget<TextButton>(save()).onPressed, isNull);
      await commandReturn(tester);
      expect(page, findsOneWidget);
      expect(held(exercises).name, 'Exercises');
      await leave(tester);
    });

    testWidgets('by ⌘↩ from the composer adds the word that is in it, and '
        'leaves unasked', (tester) async {
      final route = await openList(tester);
      await openComposer(tester);
      await tester.enterText(composer(), 'Press');
      await tester.pump();
      await commandReturn(tester);
      expect(question(), findsNothing);
      expect(page, findsNothing);
      expect(route.pages.stackOf(ShellColumn.detail), hasLength(2));
      expect(termsOf(exercises), contains('Press'));
      await leave(tester);
    });

    testWidgets('by ⌘↩ with the keys in no field', (tester) async {
      await openList(tester);
      await tester.enterText(name(), 'Gym');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await commandReturn(tester);
      expect(page, findsNothing);
      expect(held(exercises).name, 'Gym');
      await leave(tester);
    });

    testWidgets('by ⌘↩ from the Text view writes its lines and no new one', (
      tester,
    ) async {
      await openList(tester, mode: VocabularyEditorMode.text);
      await tester.enterText(
        fieldOf(SemanticsIds.vocabularyEditorText),
        'Squat\nPress',
      );
      await tester.pump();
      await commandReturn(tester);
      expect(page, findsNothing);
      expect(termsOf(exercises), ['Squat', 'Press']);
      await leave(tester);
    });

    testWidgets('of an unchanged list leaves and writes nothing, once for ⌘↩ '
        'and a click in one frame', (tester) async {
      final before = await stored(tester);
      final route = await openList(tester);
      final click = tester.widget<TextButton>(save()).onPressed!;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      click();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await settle(tester);
      expect(route.pages.stackOf(ShellColumn.detail), hasLength(2));
      expect(await stored(tester), before);
      await leave(tester);
    });

    testWidgets('that fails says so and keeps the page and what was typed', (
      tester,
    ) async {
      await openList(tester);
      await tester.enterText(name(), 'Gym');
      await tester.pump();
      await tester.runAsync(
        () => db.customStatement('ALTER TABLE vocabularies RENAME TO gone'),
      );
      await commandReturn(tester);
      expect(find.text(l10n.vocabularySaveFailed), findsOneWidget);
      expect(tester.widget<EditableText>(name()).controller.text, 'Gym');
      expect(tester.widget<TextButton>(save()).onPressed, isNotNull);
      await tester.pump(const Duration(seconds: 10));
      await leave(tester);
    });

    testWidgets('on its way refuses every way out, unasked', (tester) async {
      final route = await openList(tester);
      await tester.enterText(name(), 'Gym');
      await tester.pump();
      // The write waits for a database that is not open yet.
      final opened = Completer<AppDatabase>();
      final active = VocabularyService.activeDatabase;
      addTearDown(() => VocabularyService.activeDatabase = active);
      VocabularyService.activeDatabase = () => opened.future;
      VocabularyService.reset();

      await tester.tap(save());
      await settle(tester, rounds: 3);
      expect(tester.widget<TextButton>(save()).onPressed, isNull);
      for (final (_, go) in ways.values) {
        await go(tester);
        await settle(tester, rounds: 3);
        expect(question(), findsNothing);
        expect(route.pages.stackOf(ShellColumn.detail), hasLength(3));
      }

      opened.complete(db);
      await settle(tester);
      expect(page, findsNothing);
      expect(panel(), findsOneWidget);
      final saved = (await tester.runAsync(VocabularyService.getInstance))!;
      expect(saved.vocabularies.first.name, 'Gym');
      await leave(tester);
    });
  });

  testWidgets(
    'Return in the composer adds the word and keeps the caret there',
    (tester) async {
      await openList(tester);
      await openComposer(tester);
      final dock = tester.getRect(composer());
      for (final word in ['Press', 'Row']) {
        await tester.enterText(composer(), word);
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await settle(tester, rounds: 3);
        final field = tester.widget<EditableText>(composer());
        expect(field.controller.text, isEmpty);
        expect(field.focusNode.hasFocus, isTrue);
        expect(tester.getRect(composer()).top, dock.top);
      }
      await tester.tap(save());
      await settle(tester);
      expect(termsOf(exercises).take(3), ['Squat', 'Press', 'Row']);
      await leave(tester);
    },
  );

  testWidgets('a term is lifted by its handle and not by a held press', (
    tester,
  ) async {
    await openList(tester);
    final term = id(SemanticsIds.vocabularyTerm(0));
    await tester.ensureVisible(term);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getCenter(term),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(seconds: 1));
    await gesture.moveBy(const Offset(0, 90));
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await settle(tester, rounds: 6);
    await tester.tap(id(SemanticsIds.settingsPaneBack));
    await settle(tester);
    expect(question(), findsNothing, reason: 'nothing moved');
    await leave(tester);
  });

  for (final (locale, isDark) in [('en', true), ('de', false), ('ro', true)]) {
    testWidgets(
      '$locale at 2.0 in 700 × 480, ${isDark ? 'dark' : 'light'}: the '
      'lists, one of them and no list fit',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await openLists(
          tester,
          surface: const Size(700, 480),
          locale: Locale(locale),
          textScale: 2,
          theme: isDark ? AppTheme.dark() : AppTheme.light(),
        );
        Finder listOf(Finder page) =>
            find.descendant(of: page, matching: find.byType(Scrollable)).first;
        final lists = find.byType(VocabulariesPage);
        expect(tester.takeException(), isNull);
        await expectPaneGuidelines(tester, listOf(lists));

        tester.state<ScrollableState>(listOf(lists)).position.jumpTo(0);
        await tester.pump();
        await tester.tap(row(exercises));
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(save().hitTestable(), findsOneWidget);
        await expectPaneGuidelines(tester, listOf(page));
        await openComposer(tester);
        expect(tester.takeException(), isNull);
        expect(composer().hitTestable(), findsOneWidget);

        await tester.tap(id(SemanticsIds.settingsPaneBack));
        await settle(tester);
        await tester.runAsync(() async {
          await service.deleteVocabulary(exercises.id);
          await service.deleteVocabulary(foods.id);
          await service.reload();
        });
        await settle(tester, rounds: 3);
        expect(
          find.descendant(of: lists, matching: find.byType(ColumnEmptyState)),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await leave(tester);
        semantics.dispose();
      },
    );
  }
}
