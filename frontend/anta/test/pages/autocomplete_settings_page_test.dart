import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/markdown_bar_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/constants/vocabularies.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/vocabulary_match_options.dart';
import 'package:anta/pages/autocomplete_settings_page.dart';
import 'package:anta/pages/vocabularies_page.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/vocabulary_service.dart';
import 'package:anta/utils/vocabulary_trigger.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/settings_section_list.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../widgets/support/autocomplete_settings_robot.dart';
import '../widgets/support/settings_page_whole.dart';

/// The Autocomplete page (record §4.8, §10.2 C): every row writes its
/// setting at once, rows 2–8 and the try-it field are disabled in place
/// while the switch is off and the lists row is not (ruling 2), the Forget
/// row follows what is learned, and the try-it field runs the real
/// suggestion controller and bar over a real `Vocabularies` cache — the
/// options as they stand, nothing learned from its picks.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final en = AppLocalizationsEn();
  late AppDatabase db;
  late SettingsService settings;
  late VocabularyService service;

  /// Fourteen terms that all start with "b", so `@b` fills the bar at every
  /// count it offers.
  const exercises = [
    'Bench Press',
    'Bent-over Row',
    'Bicep Curl',
    'Box Jump',
    'Burpee',
    'Back Squat',
    'Barbell Row',
    'Battle Ropes',
    'Bear Crawl',
    'Bird Dog',
    'Bulgarian Split Squat',
    'Butterfly',
    'Bridge',
    'Bike',
  ];

  setUpAll(loadGoldenFonts);

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    VocabularyService.reset();
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
    service = await VocabularyService.forTesting(db);
  });

  tearDown(() async {
    VocabularyService.reset();
    SettingsService.reset();
    DatabaseLifecycle.notifyDatabaseSwitching();
    await db.close();
  });

  Future<void> createList(
    WidgetTester tester,
    String name, {
    List<String> terms = exercises,
  }) async {
    await tester.runAsync(
      () => service.createVocabulary(name: name, terms: terms),
    );
  }

  /// A pick made in an editor, written through before the page opens:
  /// [term] picked for [query], the first cached term by default.
  Future<void> learnPick(
    WidgetTester tester, {
    String query = 'be',
    String? term,
  }) async {
    await tester.runAsync(() async {
      VocabularyService.recordPick(
        query,
        term == null
            ? Vocabularies.candidates.first
            : Vocabularies.candidates.firstWhere((c) => c.term == term),
      );
      for (var i = 0; i < 50; i++) {
        if (await SettingsService.vocabularyLearningOf(db) != null) return;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    });
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    Size surface = const Size(412, 2000),
    Locale locale = const Locale('en'),
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = surface;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        theme: AppTheme.light().copyWith(visualDensity: VisualDensity.standard),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const AutocompleteSettingsPage(),
      ),
    );
    await AutocompleteSettingsRobot(tester).settle();
  }

  Future<void> teardownApp(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox.shrink());

  group('every row writes its setting', () {
    testWidgets('the switches', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await pumpPage(tester);

      await robot.toggle(SemanticsIds.autocompleteWithoutTrigger);
      expect(
        await tester.runAsync(settings.getVocabularySuggestWhileTyping),
        isTrue,
      );
      await robot.toggle(SemanticsIds.autocompleteSpace);
      expect(
        await tester.runAsync(settings.getVocabularySpaceAfterInsert),
        isFalse,
      );
      await robot.toggle(SemanticsIds.autocompleteEnabled);
      expect(
        await tester.runAsync(settings.getVocabularySuggestionsEnabled),
        isFalse,
      );
      await teardownApp(tester);
    });

    testWidgets('the choices', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await pumpPage(tester);

      await robot.choose(SemanticsIds.autocompleteCount, '12');
      expect(await tester.runAsync(settings.getVocabularyMaxSuggestions), 12);
      expect(robot.segments<int>(SemanticsIds.autocompleteCount).selected, {
        12,
      });

      await robot.choose(
        SemanticsIds.autocompleteMatching,
        en.vocabularyMatchingLoose,
      );
      expect(
        await tester.runAsync(settings.getVocabularyMatching),
        VocabularyMatching.loose,
      );

      await robot.choose(
        SemanticsIds.autocompleteOrder,
        en.vocabularyOrderListed,
      );
      expect(
        await tester.runAsync(settings.getVocabularyOrder),
        VocabularyOrder.listed,
      );
      await teardownApp(tester);
    });

    testWidgets('the trigger row offers exactly the available triggers, '
        'each by its id; a pick is stored and both the row under it and the '
        "try-it field's hint say it", (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await pumpPage(tester);

      final button = robot.segments<String>(SemanticsIds.autocompleteTrigger);
      expect([
        for (final segment in button.segments) segment.value,
      ], VocabularyTrigger.availableTriggers);
      expect(button.selected, {SettingsKeys.defaultVocabularyTriggerChar});
      for (final (index, _) in VocabularyTrigger.availableTriggers.indexed) {
        expect(
          find.bySemanticsIdentifier(
            SemanticsIds.autocompleteTriggerSegment(index),
          ),
          findsOneWidget,
        );
      }
      expect(find.text(en.vocabularySuggestWithoutTrigger('@')), findsOne);

      final picked = VocabularyTrigger.availableTriggers[1];
      await robot.tapRow(SemanticsIds.autocompleteTriggerSegment(1));

      expect(await tester.runAsync(settings.getVocabularyTriggerChar), picked);
      expect(
        robot.segments<String>(SemanticsIds.autocompleteTrigger).selected,
        {picked},
      );
      expect(find.text(en.vocabularySuggestWithoutTrigger(picked)), findsOne);
      expect(find.text(en.vocabularySuggestWithoutTrigger('@')), findsNothing);
      expect(robot.entryRow.hint, en.vocabularyTryHint(picked));
      await teardownApp(tester);
    });
  });

  testWidgets('with the switch off, rows 2–8 and the try-it field are '
      'disabled in place, and the lists row is not', (tester) async {
    final robot = AutocompleteSettingsRobot(tester);
    await createList(tester, 'Exercises');
    await learnPick(tester);
    await tester.runAsync(
      () => settings.setVocabularySuggestionsEnabled(false),
    );
    await pumpPage(tester);

    expect(
      robot.switchTile(SemanticsIds.autocompleteEnabled).onChanged,
      isNotNull,
    );
    for (final id in [
      SemanticsIds.autocompleteWithoutTrigger,
      SemanticsIds.autocompleteSpace,
    ]) {
      expect(robot.row(id), findsOneWidget, reason: id);
      expect(robot.switchTile(id).onChanged, isNull, reason: id);
    }
    expect(
      robot
          .segments<String>(SemanticsIds.autocompleteTrigger)
          .onSelectionChanged,
      isNull,
    );
    expect(
      robot.segments<int>(SemanticsIds.autocompleteCount).onSelectionChanged,
      isNull,
    );
    expect(
      robot
          .segments<VocabularyMatching>(SemanticsIds.autocompleteMatching)
          .onSelectionChanged,
      isNull,
    );
    expect(
      robot
          .segments<VocabularyOrder>(SemanticsIds.autocompleteOrder)
          .onSelectionChanged,
      isNull,
    );
    expect(VocabularyService.hasLearned.value, isTrue);
    expect(robot.tile(SemanticsIds.autocompleteForget).enabled, isFalse);
    expect(robot.tile(SemanticsIds.autocompleteLists).enabled, isTrue);
    expect(robot.tile(SemanticsIds.autocompleteLists).onTap, isNotNull);
    expect(robot.entryRow.enabled, isFalse);
    expect(tester.widget<TextField>(robot.field).enabled, isFalse);
    expect(robot.bar, findsNothing);

    // Switched on again, every row takes its taps.
    await robot.toggle(SemanticsIds.autocompleteEnabled);
    expect(
      robot.switchTile(SemanticsIds.autocompleteSpace).onChanged,
      isNotNull,
    );
    expect(robot.tile(SemanticsIds.autocompleteForget).enabled, isTrue);
    expect(robot.entryRow.enabled, isTrue);
    await teardownApp(tester);
  });

  group('opening', () {
    testWidgets('a failed open still shows the page, on the default options '
        'with no lists: Forget disabled, the count none', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      // The settings are bound to the database closed here.
      await tester.runAsync(db.close);
      VocabularyService.reset();
      VocabularyService.activeDatabase = () =>
          Future.error(StateError('no database'));
      addTearDown(
        () => VocabularyService.activeDatabase = AppDatabase.getInstance,
      );
      final logged = <String>[];
      final printer = debugPrint;
      debugPrint = (message, {wrapWidth}) => logged.add('$message');
      try {
        await pumpPage(tester);
      } finally {
        debugPrint = printer;
      }

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(
        logged.where((line) => line.startsWith('[AutocompleteSettingsPage]')),
        hasLength(2),
      );
      expect(
        robot.switchTile(SemanticsIds.autocompleteEnabled).value,
        SettingsKeys.defaultVocabularySuggestionsEnabled,
      );
      expect(robot.tile(SemanticsIds.autocompleteForget).enabled, isFalse);
      expect(
        find.descendant(
          of: robot.row(SemanticsIds.autocompleteLists),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
      expect(robot.entryRow.enabled, isTrue);
      await teardownApp(tester);
    });

    testWidgets('closed while it still loads, the page leaves nothing behind', (
      tester,
    ) async {
      await createList(tester, 'Exercises');
      tester.view.physicalSize = const Size(412, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AutocompleteSettingsPage(),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await teardownApp(tester);
      await AutocompleteSettingsRobot(tester).settle();
      expect(tester.takeException(), isNull);
    });
  });

  group('Forget most used', () {
    testWidgets('is disabled while nothing is learned and enables itself '
        'after a pick', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await createList(tester, 'Exercises');
      await pumpPage(tester);
      expect(robot.tile(SemanticsIds.autocompleteForget).enabled, isFalse);

      await learnPick(tester);
      await tester.pump();
      expect(robot.tile(SemanticsIds.autocompleteForget).enabled, isTrue);
      await teardownApp(tester);
    });

    testWidgets('asks first; a cancel forgets nothing, a confirm forgets '
        'and disables the row', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await createList(tester, 'Exercises');
      await learnPick(tester);
      await pumpPage(tester);
      expect(robot.tile(SemanticsIds.autocompleteForget).enabled, isTrue);

      await robot.tapRow(SemanticsIds.autocompleteForget);
      expect(find.text(en.vocabularyForgetUsageConfirm), findsOneWidget);
      expect(
        find.descendant(
          of: find.bySemanticsIdentifier(SemanticsIds.sheetConfirm),
          matching: find.text(en.reset),
        ),
        findsOneWidget,
      );
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sheetCancel));
      await robot.settle();
      expect(VocabularyService.hasLearned.value, isTrue);
      expect(
        await tester.runAsync(() => SettingsService.vocabularyLearningOf(db)),
        isNotNull,
      );

      await robot.tapRow(SemanticsIds.autocompleteForget);
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sheetConfirm));
      await robot.settle();

      expect(VocabularyService.hasLearned.value, isFalse);
      expect(
        await tester.runAsync(() => SettingsService.vocabularyLearningOf(db)),
        isNull,
      );
      expect(robot.tile(SemanticsIds.autocompleteForget).enabled, isFalse);
      await teardownApp(tester);
    });

    testWidgets('an open try-it bar takes the forgotten order at once, with '
        'no keystroke', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await createList(tester, 'Exercises');
      await learnPick(tester, query: 'b', term: 'Bike');
      await pumpPage(tester);
      await robot.type('@b');
      expect(robot.pills.first, 'Bike');

      await robot.tapRow(SemanticsIds.autocompleteForget);
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sheetConfirm));
      await robot.settle();

      expect(VocabularyService.hasLearned.value, isFalse);
      expect(robot.pills.first, 'Bench Press');
      expect(
        robot.pills,
        hasLength(SettingsKeys.defaultVocabularyMaxSuggestions),
      );
      final forgotten = robot.pills;
      await robot.type('@');
      await robot.type('@b');
      expect(robot.pills, forgotten, reason: 'what a keystroke shows');
      await teardownApp(tester);
    });
  });

  testWidgets('the lists row counts the lists, opens the lists page and '
      'counts again on the way back and on a change beneath it', (
    tester,
  ) async {
    final robot = AutocompleteSettingsRobot(tester);
    await createList(tester, 'Exercises');
    await createList(tester, 'Meals', terms: ['Oats']);
    await pumpPage(tester);
    Finder count(int n) => find.descendant(
      of: robot.row(SemanticsIds.autocompleteLists),
      matching: find.text('$n'),
    );
    expect(count(2), findsOneWidget);

    await robot.tapRow(SemanticsIds.autocompleteLists);
    expect(find.byType(VocabulariesPage), findsOneWidget);
    await createList(tester, 'People', terms: ['Ana']);
    await tester.binding.handlePopRoute();
    await robot.settle();
    expect(find.byType(VocabulariesPage), findsNothing);
    expect(count(3), findsOneWidget);

    // A pull's reload fires the service's changes.
    await tester.runAsync(() async {
      await service.deleteVocabulary(service.vocabularies.last.id);
      await service.reload();
    });
    await robot.settle();
    expect(count(2), findsOneWidget);
    await teardownApp(tester);
  });

  group('the try-it field', () {
    testWidgets('the trigger and letters open the real bar on the cached '
        'terms; the count option changes the pills at once', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await createList(tester, 'Exercises');
      await pumpPage(tester);
      expect(robot.bar, findsNothing);

      await robot.type('@ben');
      expect(robot.pills.first, 'Bench Press');

      await robot.type('@b');
      expect(
        robot.pills,
        hasLength(SettingsKeys.defaultVocabularyMaxSuggestions),
      );
      await robot.choose(SemanticsIds.autocompleteCount, '4');
      expect(robot.pills, hasLength(4));
      await robot.choose(SemanticsIds.autocompleteCount, '12');
      expect(robot.pills, hasLength(12));
      await teardownApp(tester);
    });

    for (final spaceAfter in [true, false]) {
      testWidgets('a pill writes its term into the field '
          '${spaceAfter ? 'with' : 'without'} the space, and teaches '
          'nothing', (tester) async {
        final robot = AutocompleteSettingsRobot(tester);
        await createList(tester, 'Exercises');
        await tester.runAsync(
          () => settings.setVocabularySpaceAfterInsert(spaceAfter),
        );
        await pumpPage(tester);

        await robot.type('Today @ben');
        await robot.tapPill('Bench Press');

        expect(
          robot.fieldText,
          spaceAfter ? 'Today Bench Press ' : 'Today Bench Press',
        );
        expect(robot.bar, findsNothing, reason: 'the completion is no typing');
        await robot.settle();
        expect(VocabularyService.hasLearned.value, isFalse);
        expect(
          await tester.runAsync(() => SettingsService.vocabularyLearningOf(db)),
          isNull,
        );
        await teardownApp(tester);
      });
    }

    testWidgets('with a pick already remembered, a pill tapped here records '
        'nothing and leaves that pick as it was', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await createList(tester, 'Exercises');
      await learnPick(tester, query: 'b', term: 'Bike');
      final before = await tester.runAsync(
        () => SettingsService.vocabularyLearningOf(db),
      );
      expect(before, isNotNull);
      await pumpPage(tester);

      await robot.type('@b');
      expect(robot.pills.first, 'Bike');
      await robot.tapPill('Bench Press');
      expect(robot.fieldText, 'Bench Press ');
      await robot.settle();

      expect(
        await tester.runAsync(() => SettingsService.vocabularyLearningOf(db)),
        before,
      );
      await robot.type('@b');
      expect(robot.pills.first, 'Bike', reason: 'the remembered pick leads');
      await teardownApp(tester);
    });

    group('an option flipped with a session open re-runs it at once', () {
      testWidgets('the order', (tester) async {
        final robot = AutocompleteSettingsRobot(tester);
        await createList(tester, 'Exercises');
        await learnPick(tester, query: 'b', term: 'Bike');
        await pumpPage(tester);
        await robot.type('@b');
        expect(robot.pills.first, 'Bike');

        await robot.choose(
          SemanticsIds.autocompleteOrder,
          en.vocabularyOrderListed,
        );
        expect(robot.pills.first, 'Bench Press');
        await teardownApp(tester);
      });

      testWidgets('the matching mode', (tester) async {
        final robot = AutocompleteSettingsRobot(tester);
        await createList(tester, 'Exercises');
        await pumpPage(tester);
        await robot.type('@bnech');
        expect(robot.pills, contains('Bench Press'));

        await robot.choose(
          SemanticsIds.autocompleteMatching,
          en.vocabularyMatchingStarts,
        );
        expect(robot.pills, isNot(contains('Bench Press')));
        await teardownApp(tester);
      });

      testWidgets('"Suggest without @" switched off closes a word session', (
        tester,
      ) async {
        final robot = AutocompleteSettingsRobot(tester);
        await createList(tester, 'Exercises');
        await pumpPage(tester);
        await robot.toggle(SemanticsIds.autocompleteWithoutTrigger);
        await robot.type('Benc');
        expect(robot.pills, contains('Bench Press'));

        await robot.toggle(SemanticsIds.autocompleteWithoutTrigger);
        expect(robot.bar, findsNothing);
        await teardownApp(tester);
      });

      testWidgets('the trigger character', (tester) async {
        final robot = AutocompleteSettingsRobot(tester);
        await createList(tester, 'Exercises');
        await pumpPage(tester);
        await robot.type('@ben');
        expect(robot.bar, findsOneWidget);

        await robot.tapRow(SemanticsIds.autocompleteTriggerSegment(1));
        expect(robot.bar, findsNothing, reason: '@ is no trigger now');

        await robot.tapRow(SemanticsIds.autocompleteTriggerSegment(0));
        expect(robot.pills.first, 'Bench Press');
        await teardownApp(tester);
      });
    });

    testWidgets('nothing is offered while the field composes; the bar opens '
        'when the composition is committed', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await createList(tester, 'Exercises');
      await pumpPage(tester);
      await tester.showKeyboard(robot.field);

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'x @ben',
          selection: TextSelection.collapsed(offset: 6),
          composing: TextRange(start: 3, end: 6),
        ),
      );
      await tester.pump();
      expect(robot.bar, findsNothing);

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'x @ben',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      await tester.pump();
      expect(robot.pills, contains('Bench Press'));
      await teardownApp(tester);
    });

    testWidgets('a tag opens nothing here', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await createList(tester, 'Exercises');
      await pumpPage(tester);

      await robot.type('x #le');
      expect(robot.bar, findsNothing);
      await teardownApp(tester);
    });

    testWidgets("the field's row is rebuilt only when the field's having "
        'text flips, not on every keystroke', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await createList(tester, 'Exercises');
      await pumpPage(tester);
      final empty = robot.entryRow;

      await robot.type('@');
      final typed = robot.entryRow;
      expect(identical(typed, empty), isFalse);
      expect(typed.trailingButton, isNotNull);

      await robot.type('@b');
      await robot.type('@be');
      expect(identical(robot.entryRow, typed), isTrue);

      await robot.type('');
      expect(identical(robot.entryRow, typed), isFalse);
      expect(robot.entryRow.trailingButton, isNull);
      await teardownApp(tester);
    });

    testWidgets("the dock's bottom padding is the navigation bar's with the "
        'keyboard down and none with it up', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await createList(tester, 'Exercises');
      tester.view.padding = const FakeViewPadding(bottom: 24);
      tester.view.viewPadding = const FakeViewPadding(bottom: 24);
      await pumpPage(tester, surface: const Size(360, 780));
      EdgeInsetsGeometry? padding() =>
          tester.widget<Container>(robot.dock).padding;

      expect(padding(), const EdgeInsets.only(bottom: 24));
      expect(tester.getRect(robot.dock).bottom, 780);

      // What Android reports with the keyboard up: the inset is the
      // keyboard's, the padding under it gone.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      tester.view.padding = FakeViewPadding.zero;
      await tester.pump();
      expect(padding(), EdgeInsets.zero);
      expect(tester.getRect(robot.dock).bottom, 780 - 300);
      await teardownApp(tester);
    });

    testWidgets('a bare word opens the bar only with "Suggest without @" on', (
      tester,
    ) async {
      final robot = AutocompleteSettingsRobot(tester);
      await createList(tester, 'Exercises');
      await pumpPage(tester);

      await robot.type('Ben');
      expect(robot.bar, findsNothing);

      await robot.toggle(SemanticsIds.autocompleteWithoutTrigger);
      await robot.type('Benc');
      expect(robot.pills, contains('Bench Press'));
      await teardownApp(tester);
    });

    testWidgets("the bar's ✕ dismisses; the field's ✕ shows only with text "
        'and clears it', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await createList(tester, 'Exercises');
      await pumpPage(tester);
      expect(robot.entryRow.trailingButton, isNull);
      expect(robot.entryRow.reserveTrailingSlot, isTrue);

      await robot.type('@ben');
      expect(robot.bar, findsOneWidget);
      await tester.tap(find.byTooltip(en.vocabularySuggestionsDismiss));
      await tester.pump();
      expect(robot.bar, findsNothing);
      expect(robot.fieldText, '@ben');

      await tester.tap(find.byTooltip(en.vocabularyTryClear));
      await tester.pump();
      expect(robot.fieldText, isEmpty);
      expect(robot.entryRow.trailingButton, isNull);
      await teardownApp(tester);
    });

    testWidgets("the bar's slot keeps its height with and without a session, "
        'and the dock sits on the keyboard, its height the same with the '
        'keyboard up and down', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await createList(tester, 'Exercises');
      await pumpPage(tester, surface: const Size(360, 780));
      const slot =
          MarkdownBar.rowHeight + 2 * MarkdownBarMetrics.verticalPadding;

      final idle = tester.getRect(robot.dock);
      final fieldIdle = tester.getRect(robot.field);
      expect(idle.bottom, 780);

      await robot.type('@ben');
      expect(robot.bar, findsOneWidget);
      expect(tester.getRect(robot.dock), idle);
      expect(tester.getRect(robot.field), fieldIdle);
      expect(tester.getSize(robot.bar).height, slot);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      final up = tester.getRect(robot.dock);
      expect(up.bottom, 780 - 300);
      expect(up.height, idle.height);

      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump();
      expect(tester.getRect(robot.dock), idle);
      await teardownApp(tester);
    });
  });

  for (final locale in const [Locale('de'), Locale('ro')]) {
    testWidgets('${locale.languageCode} at 2.0 on a 360 × 780 phone: every '
        'row whole, no overflow; matching and order stack, the trigger and '
        'the count stay side by side', (tester) async {
      final robot = AutocompleteSettingsRobot(tester);
      await createList(tester, 'Exercises');
      await pumpPage(
        tester,
        surface: const Size(360, 780),
        locale: locale,
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);

      final german = locale == const Locale('de');
      if (german) {
        await robot.reveal(SemanticsIds.autocompleteTrigger);
        expect(
          robot.segments<String>(SemanticsIds.autocompleteTrigger).direction,
          Axis.horizontal,
        );
        await robot.reveal(SemanticsIds.autocompleteCount);
        expect(
          robot.segments<int>(SemanticsIds.autocompleteCount).direction,
          Axis.horizontal,
        );
      }

      // The rows, scrolled to the end; the bar's title ellipsizes at 2.0
      // and the one-line field's hint is cut at its end, as any one-line
      // field's is.
      await expectPageWhole(tester, within: find.byType(SettingsSectionList));

      if (german) {
        await robot.reveal(SemanticsIds.autocompleteMatching);
        expect(
          robot
              .segments<VocabularyMatching>(SemanticsIds.autocompleteMatching)
              .direction,
          Axis.vertical,
        );
        await robot.reveal(SemanticsIds.autocompleteOrder);
        expect(
          robot
              .segments<VocabularyOrder>(SemanticsIds.autocompleteOrder)
              .direction,
          Axis.vertical,
        );
        final de = AppLocalizationsDe();
        expect(find.text(de.vocabularySectionRanking.toUpperCase()), findsOne);
      }
      await teardownApp(tester);
    });
  }
}
