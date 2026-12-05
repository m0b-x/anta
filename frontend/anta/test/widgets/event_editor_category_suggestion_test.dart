import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/category_suggestion_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/category_suggester.dart';
import 'package:anta/utils/marker_contrast.dart';
import 'package:anta/widgets/event_category_suggestion_row.dart';
import 'package:anta/widgets/event_editor_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/value_change_highlight.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import 'support/layout_errors.dart';

/// Counts the reads the form makes of the model it was handed.
class _CountingSuggester implements CategorySuggester {
  final CategorySuggester inner;
  int calls = 0;

  _CountingSuggester(this.inner);

  @override
  CategorySuggestion? suggest(String title) {
    calls++;
    return inner.suggest(title);
  }
}

/// The event form's category suggestion: absent unless the setting is on,
/// the event is new and the opener hands in a model; one tap applies the
/// suggestion through the pick's own code and a second puts the replaced
/// category back; the row keeps one height in every state.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late MarkdownBarBloc barBloc;
  late AppDatabase settingsDb;

  final startDate = DateTime.utc(2026, 9, 25);

  /// [kCategoryNameMaxLength] characters: the widest label the list holds.
  const longName = 'Quarterly planning and budgeting meeting';

  CalendarCategory builtIn(String id, int order) => CalendarCategory(
    id: id,
    name: '${id[0].toUpperCase()}${id.substring(1)}',
    colorValue: 0xFF1E88E5,
    iconKey: id == 'birthday' ? 'cake' : 'fitness_center',
    sortOrder: order,
    isBuiltIn: true,
  );

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_event_suggestion');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    await initializeDateFormatting('en');
    await initializeDateFormatting('de');
  });

  tearDownAll(() async {
    await (await AppDatabase.getInstance()).close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    barBloc = MarkdownBarBloc(
      barService: await MarkdownBarService.getInstance(),
    );
    SettingsService.reset();
    settingsDb = await openTestDatabase();
    SettingsService.forTesting(settingsDb);
    CalendarCategories.updateCache([
      builtIn('gym', 0),
      builtIn('birthday', 1),
      builtIn('other', 2),
      const CalendarCategory(
        id: 'planning',
        name: longName,
        colorValue: 0xFF43A047,
        iconKey: 'event',
        sortOrder: 3,
        isBuiltIn: false,
      ),
    ]);
  });

  tearDown(() async {
    await barBloc.close();
    CalendarCategories.updateCache(const []);
    SettingsService.reset();
    await settingsDb.close();
  });

  _CountingSuggester model() => _CountingSuggester(
    CategorySuggesterBuilder([
      (id: 'gym', names: ['Gym']),
      (id: 'birthday', names: ['Birthday']),
      (id: 'other', names: const []),
      (id: 'planning', names: [longName]),
    ]).build(),
  );

  /// How many times the form asked its opener for the model.
  var asked = 0;

  Future<List<EventEditorResult?>> open(
    WidgetTester tester, {
    CategorySuggester? suggester,
    CategorySuggester Function()? build,
    Future<CategorySuggester> Function()? answer,
    bool handIn = true,
    CalendarEvent? initial,
    Locale locale = const Locale('en'),
    double scale = 1.0,
  }) async {
    asked = 0;
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.reset);
    final results = <EventEditorResult?>[];
    final handed = suggester ?? model();
    await tester.pumpWidget(
      BlocProvider<MarkdownBarBloc>.value(
        value: barBloc,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  results.add(
                    await EventEditorSheet.show(
                      context,
                      defaultDate: startDate,
                      initialEvent: initial,
                      categorySuggester: handIn
                          ? () {
                              asked++;
                              if (answer != null) return answer();
                              return Future.value(build?.call() ?? handed);
                            }
                          : null,
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return results;
  }

  Future<void> storeSetting(bool on) async =>
      (await SettingsService.getInstance()).setEventCategorySuggestions(on);

  final rowFinder = find.byType(EventCategorySuggestionRow);
  final chipFinder = find.byWidgetPredicate(
    (w) =>
        w is FormChip && w.identifier == SemanticsIds.eventCategorySuggestion,
  );
  final categoryRowFinder = find.byWidgetPredicate(
    (w) => w is FormPickerRow && w.identifier == SemanticsIds.eventCategory,
  );

  FormChip chip(WidgetTester tester) => tester.widget<FormChip>(chipFinder);
  String? category(WidgetTester tester) =>
      tester.widget<FormPickerRow>(categoryRowFinder).value;
  Object? flashes(WidgetTester tester) => tester
      .widget<ValueChangeHighlight>(
        find.ancestor(
          of: categoryRowFinder,
          matching: find.byType(ValueChangeHighlight),
        ),
      )
      .value;
  TextEditingController titleOf(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField).first).controller!;
  bool titleFocused(WidgetTester tester) => tester
      .widget<EditableText>(find.byType(EditableText).first)
      .focusNode
      .hasFocus;

  Future<void> typeTitle(WidgetTester tester, String title) async {
    await tester.enterText(find.byType(TextField).first, title);
    await tester.pump(
      CategorySuggestionMetrics.typingPause + const Duration(milliseconds: 1),
    );
    await tester.pump();
  }

  Future<void> tapChip(WidgetTester tester) async {
    await tester.ensureVisible(chipFinder);
    await tester.pumpAndSettle();
    await tester.tap(chipFinder);
    await tester.pumpAndSettle();
  }

  Future<EventEditorSaved> save(
    WidgetTester tester,
    List<EventEditorResult?> results,
  ) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Save').first);
    await tester.pumpAndSettle();
    return results.single as EventEditorSaved;
  }

  group('absent', () {
    testWidgets('with the setting off (the default): no row, the opener is '
        'never asked, and typing arms nothing', (tester) async {
      await open(tester);

      expect(rowFinder, findsNothing);
      expect(chipFinder, findsNothing);
      expect(asked, 0);

      // Past the pause: a listener armed by mistake would have read the
      // suggestion by now, and a read with no model asks the opener.
      await typeTitle(tester, 'Birthday Ana');
      expect(asked, 0);
      expect(rowFinder, findsNothing);
    });

    testWidgets('with the setting on and no suggester handed in', (
      tester,
    ) async {
      await storeSetting(true);
      await open(tester, handIn: false);

      expect(rowFinder, findsNothing);
    });

    testWidgets('with the setting on, for an existing event', (tester) async {
      await storeSetting(true);
      await open(
        tester,
        initial: CalendarEvent(
          id: 'e1',
          title: 'Birthday Ana',
          categoryId: 'gym',
          startDate: startDate,
        ),
      );

      expect(rowFinder, findsNothing);
      expect(asked, 0);
    });
  });

  group('with the setting on', () {
    setUp(() => storeSetting(true));

    testWidgets('a new event shows the row with the disabled placeholder', (
      tester,
    ) async {
      await open(tester);

      expect(asked, 1);
      expect(rowFinder, findsOneWidget);
      // Once: nothing is laid out beside what is drawn to size the row.
      expect(find.text('Suggestion'), findsOneWidget);
      expect(chip(tester).label, 'None');
      expect(chip(tester).onTap, isNull);
      // Directly under the Category row.
      expect(
        tester.getRect(rowFinder).top,
        greaterThanOrEqualTo(tester.getRect(categoryRowFinder).bottom),
      );
      expect(
        tester.getRect(find.bySemanticsIdentifier(SemanticsIds.eventLook)).top,
        greaterThanOrEqualTo(tester.getRect(rowFinder).bottom),
      );
      expect(flashes(tester), 0);
    });

    testWidgets('typing suggests; a tap applies it as a pick would and keeps '
        'the keyboard; a second tap puts the category back', (tester) async {
      final results = await open(tester);
      expect(category(tester), 'Gym');

      await typeTitle(tester, 'Birthday Ana');
      expect(chip(tester).label, 'Birthday');
      expect(chip(tester).glyph, Icons.cake_rounded);
      expect(chip(tester).selected, isFalse);
      expect(chip(tester).onTap, isNotNull);
      expect(flashes(tester), 0, reason: 'a suggestion writes nothing');

      await tapChip(tester);
      expect(category(tester), 'Birthday');
      expect(chip(tester).selected, isTrue);
      expect(chip(tester).onTap, isNotNull);
      expect(titleFocused(tester), isTrue);
      expect(find.text('Yearly'), findsOneWidget, reason: 'the pre-fill');
      expect(flashes(tester), 1);

      await tapChip(tester);
      expect(category(tester), 'Gym');
      expect(chip(tester).selected, isFalse);
      expect(chip(tester).onTap, isNotNull);
      expect(find.text('Yearly'), findsNothing, reason: 'the pre-fill undone');
      expect(flashes(tester), 2);

      final saved = await save(tester, results);
      expect(saved.event.categoryId, 'gym');
      expect(saved.event.rule, const OneTimeRecurrence());
      expect(saved.event.countOccurrences, isFalse);
    });

    testWidgets('the chip\'s glyph wears the category\'s colour, kept readable '
        'on the ground under it; the label keeps its ink', (tester) async {
      const blue = Color(0xFF1E88E5);
      Icon glyph() => tester.widget<Icon>(
        find.descendant(
          of: chipFinder,
          matching: find.byIcon(Icons.cake_rounded),
        ),
      );
      double contrast(Color mark, Color ground) => MarkerContrast.contrastRatio(
        mark.computeLuminance(),
        ground.computeLuminance(),
      );

      await open(tester);
      final scheme = Theme.of(tester.element(rowFinder)).colorScheme;
      expect(chip(tester).glyph, isNull, reason: 'the placeholder');

      await typeTitle(tester, 'Birthday Ana');
      expect(glyph().color, MarkerContrast.atLeast(blue, scheme.rowGroup));
      expect(
        contrast(glyph().color!, scheme.rowGroup),
        greaterThanOrEqualTo(MarkerContrast.hollowMinContrastRatio),
      );
      expect(
        tester.widget<Text>(find.text('Birthday')).style!.color,
        scheme.onSurfaceVariant,
      );

      // Applied, the chip is filled: the glyph is fit for that ground.
      await tapChip(tester);
      expect(
        glyph().color,
        MarkerContrast.atLeast(blue, scheme.secondaryContainer),
      );
      expect(
        contrast(glyph().color!, scheme.secondaryContainer),
        greaterThanOrEqualTo(MarkerContrast.hollowMinContrastRatio),
      );
    });

    testWidgets('an applied birthday saves yearly and counting', (
      tester,
    ) async {
      final results = await open(tester);
      await typeTitle(tester, 'Birthday Ana');
      await tapChip(tester);

      final saved = await save(tester, results);
      expect(saved.event.categoryId, 'birthday');
      expect(saved.event.rule, const YearlyRecurrence());
      expect(saved.event.countOccurrences, isTrue);
      expect(saved.event.countStyle, OccurrenceCountStyle.elapsed);
    });

    Future<void> pickRepeat(WidgetTester tester, String kind) async {
      for (final text in ['Repeat', kind, 'Done']) {
        await tester.ensureVisible(find.text(text));
        await tester.pumpAndSettle();
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }
    }

    testWidgets('two applies in a row, then a put-back: the first category '
        'and the one-time event come back', (tester) async {
      final results = await open(tester);
      await typeTitle(tester, 'Birthday Ana');
      await tapChip(tester);
      expect(find.text('Yearly'), findsOneWidget);

      await typeTitle(tester, longName);
      expect(chip(tester).selected, isFalse);
      await tapChip(tester);
      expect(category(tester), longName);
      expect(
        find.text('Yearly'),
        findsNothing,
        reason: 'the first apply\'s pre-fill is undone by the second',
      );

      await tapChip(tester);
      expect(category(tester), 'Gym');
      final saved = await save(tester, results);
      expect(saved.event.categoryId, 'gym');
      expect(saved.event.rule, const OneTimeRecurrence());
      expect(saved.event.countOccurrences, isFalse);
    });

    testWidgets('a put-back after the person changed the count style keeps '
        'their repeat', (tester) async {
      final results = await open(tester);
      await typeTitle(tester, 'Birthday Ana');
      await tapChip(tester);
      await tester.ensureVisible(find.text('Count from 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Count from 1'));
      await tester.pumpAndSettle();

      await tapChip(tester);
      expect(category(tester), 'Gym');
      final saved = await save(tester, results);
      expect(saved.event.categoryId, 'gym');
      expect(saved.event.rule, const YearlyRecurrence());
      expect(saved.event.countOccurrences, isTrue);
      expect(saved.event.countStyle, OccurrenceCountStyle.numbered);
    });

    testWidgets('a put-back after the person changed the repeat in its sheet '
        'keeps their repeat', (tester) async {
      final results = await open(tester);
      await typeTitle(tester, 'Birthday Ana');
      await tapChip(tester);
      await pickRepeat(tester, 'Monthly');

      await tapChip(tester);
      expect(category(tester), 'Gym');
      final saved = await save(tester, results);
      expect(saved.event.categoryId, 'gym');
      expect(saved.event.rule, const MonthlyRecurrence());
    });

    testWidgets('a put-back of a birthday picked by hand runs no pre-fill', (
      tester,
    ) async {
      final results = await open(tester);
      await tester.tap(find.text('Category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Birthday'));
      await tester.pumpAndSettle();
      expect(find.text('Yearly'), findsOneWidget);
      await pickRepeat(tester, 'Does not repeat');

      await typeTitle(tester, 'Gym session');
      await tapChip(tester);
      expect(category(tester), 'Gym');
      await tapChip(tester);
      expect(category(tester), 'Birthday');
      expect(find.text('Yearly'), findsNothing);

      final saved = await save(tester, results);
      expect(saved.event.categoryId, 'birthday');
      expect(saved.event.rule, const OneTimeRecurrence());
    });

    // The title alone would make the form ask, so both cases empty it again:
    // what is left is what the chip wrote.
    Future<void> closeEmptied(WidgetTester tester) async {
      await typeTitle(tester, '');
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.eventClose));
      await tester.pumpAndSettle();
    }

    testWidgets('after an apply the close button asks', (tester) async {
      await open(tester);
      await typeTitle(tester, 'Birthday Ana');
      await tapChip(tester);

      await closeEmptied(tester);
      expect(find.text('Unsaved changes'), findsOneWidget);
    });

    testWidgets('after a put-back that restored everything the close button '
        'leaves without asking', (tester) async {
      final results = await open(tester);
      await typeTitle(tester, 'Birthday Ana');
      await tapChip(tester);
      await tapChip(tester);

      await closeEmptied(tester);
      expect(find.text('Unsaved changes'), findsNothing);
      expect(results, [null]);
    });

    testWidgets('the applied chip\'s node says where a tap goes; no other '
        'state carries a hint', (tester) async {
      String hint() => tester
          .getSemantics(
            find.bySemanticsIdentifier(SemanticsIds.eventCategorySuggestion),
          )
          .getSemanticsData()
          .hint;

      await open(tester);
      expect(hint(), isEmpty, reason: 'the placeholder');
      await typeTitle(tester, 'Gym session');
      expect(hint(), isEmpty, reason: 'the form\'s own category');
      await typeTitle(tester, 'Birthday Ana');
      expect(hint(), isEmpty, reason: 'offered');
      await tapChip(tester);
      expect(hint(), 'Puts back Gym');
      await tapChip(tester);
      expect(hint(), isEmpty, reason: 'put back');
    });

    testWidgets('an opener that throws leaves the row on None', (tester) async {
      await open(tester, answer: () async => throw StateError('no model'));
      expect(asked, 1);
      await typeTitle(tester, 'Birthday Ana');

      expect(chip(tester).label, 'None');
      expect(chip(tester).onTap, isNull);
      expect(asked, 1, reason: 'a failed ask waits for the catalogue to move');
      expect(tester.takeException(), isNull);
    });

    testWidgets('an overtaken answer is taken while the form has no model', (
      tester,
    ) async {
      final pending = <Completer<CategorySuggester>>[];
      await open(
        tester,
        answer: () {
          final completer = Completer<CategorySuggester>();
          pending.add(completer);
          return completer.future;
        },
      );
      expect(asked, 1);

      // The catalogue moves before the first answer: the next read asks again.
      CalendarCategories.updateCache(CalendarCategories.all);
      await typeTitle(tester, 'Birthday Ana');
      expect(asked, 2);
      expect(chip(tester).label, 'None');

      pending[0].complete(model());
      await tester.pump();
      expect(chip(tester).label, 'Birthday');

      pending[1].completeError(StateError('no model'));
      await tester.pump();
      expect(chip(tester).label, 'Birthday');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a pick of the person\'s own after an apply leaves a selected '
        'chip disabled, and flashes nothing', (tester) async {
      await open(tester);
      await typeTitle(tester, 'Birthday Ana');
      await tapChip(tester);
      expect(flashes(tester), 1);

      await tester.ensureVisible(find.text('Category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Birthday').last);
      await tester.pumpAndSettle();

      expect(category(tester), 'Birthday');
      expect(chip(tester).selected, isTrue);
      expect(chip(tester).onTap, isNull);
      expect(flashes(tester), 1);
    });

    testWidgets('a suggestion of the category the form already has is '
        'selected and disabled', (tester) async {
      await open(tester);
      await typeTitle(tester, 'Gym session');

      expect(chip(tester).label, 'Gym');
      expect(chip(tester).selected, isTrue);
      expect(chip(tester).onTap, isNull);
    });

    testWidgets('a category archived since reads as no suggestion', (
      tester,
    ) async {
      await open(tester);
      await typeTitle(tester, 'Birthday Ana');
      expect(chip(tester).label, 'Birthday');

      CalendarCategories.updateCache([
        for (final category in CalendarCategories.all)
          category.id == 'birthday'
              ? category.copyWith(isHidden: true)
              : category,
      ]);
      // Any rebuild of the form — here the All day switch — reads the list
      // as it is now; the model still names the category.
      await tester.tap(find.text('All day'));
      await tester.pumpAndSettle();

      expect(chip(tester).label, 'None');
      expect(chip(tester).onTap, isNull);
    });

    testWidgets('a catalogue that changes under the form is asked about '
        'again, once', (tester) async {
      // The opener answers for the catalogue as it is when asked, as the
      // service does.
      CategorySuggester ofCatalogue() => CategorySuggesterBuilder([
        for (final category in CalendarCategories.visible)
          (id: category.id, names: [category.name]),
      ]).build();
      await open(tester, build: ofCatalogue);
      expect(asked, 1);

      await typeTitle(tester, 'Dentist control');
      expect(chip(tester).label, 'None');
      expect(asked, 1);

      // A category arrives: made in the form's own picker, or by a pull.
      CalendarCategories.updateCache([
        ...CalendarCategories.all,
        const CalendarCategory(
          id: 'dentist',
          name: 'Dentist',
          colorValue: 0xFF00897B,
          iconKey: 'event',
          sortOrder: 4,
          isBuiltIn: false,
        ),
      ]);
      await typeTitle(tester, 'Dentist control luni');
      expect(asked, 2);
      expect(chip(tester).label, 'Dentist');

      await typeTitle(tester, 'Dentist control marti');
      expect(asked, 2);
    });

    testWidgets('a selection move in the title arms no timer', (tester) async {
      final counting = model();
      await open(tester, suggester: counting);
      await typeTitle(tester, 'Birthday Ana');
      final reads = counting.calls;

      titleOf(tester).selection = const TextSelection.collapsed(offset: 3);
      await tester.pump(CategorySuggestionMetrics.typingPause * 2);

      expect(counting.calls, reads);
      expect(chip(tester).label, 'Birthday');
    });

    testWidgets('no timer is pending once the sheet is gone mid-pause', (
      tester,
    ) async {
      await open(tester);

      await tester.enterText(find.byType(TextField).first, 'Birthday Ana');
      // Torn down inside the pause and never pumped past it: a timer the
      // sheet left armed is still pending when the test ends, which the
      // binding reports as a failure.
      await tester.pumpWidget(const SizedBox());
      expect(rowFinder, findsNothing);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('the row keeps one height in every state at $scale', (
        tester,
      ) async {
        await open(tester, scale: scale);
        double height() => tester.getSize(rowFinder).height;

        final none = height();
        await typeTitle(tester, 'Gym session');
        expect(chip(tester).onTap, isNull);
        final sameAsForm = height();
        await typeTitle(tester, 'Birthday Ana');
        final offered = height();
        await tapChip(tester);
        expect(chip(tester).selected, isTrue);
        final applied = height();
        await typeTitle(tester, longName);
        expect(chip(tester).label, longName);
        final longest = height();

        expect([sameAsForm, offered, applied, longest], everyElement(none));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('German at 2.0 on a 360-wide phone lays out without overflow', (
      tester,
    ) async {
      final errors = await layoutErrorsDuring(() async {
        await open(tester, locale: const Locale('de'), scale: 2.0);
        await typeTitle(tester, 'Birthday Ana');
        expect(chip(tester).label, 'Geburtstag');
        await tapChip(tester);
        await typeTitle(tester, longName);
        expect(chip(tester).label, longName);
        expect(find.text('Vorschlag'), findsWidgets);
      });

      expect(errors, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });

  // Whether the chip stands beside the label or under it is read off the
  // label's drawn width, which only a real font gives: the test font draws
  // every letter a full em wide, and at that width the label leaves a chip
  // no room on a 360-wide phone. Last in the file, so no case above measures
  // in anything but the test font.
  group('with real fonts', () {
    /// Few letters, and wider than the chip has room for at any scale.
    const wide = 'WWWWWWWWWWW';

    setUpAll(loadGoldenFonts);

    setUp(() async {
      await storeSetting(true);
      CalendarCategories.updateCache([
        builtIn('gym', 0),
        builtIn('birthday', 1),
        builtIn('other', 2),
        const CalendarCategory(
          id: 'wide',
          name: wide,
          colorValue: 0xFF43A047,
          iconKey: 'event',
          sortOrder: 3,
          isBuiltIn: false,
        ),
      ]);
    });

    CategorySuggester ofCatalogue() => CategorySuggesterBuilder([
      for (final category in CalendarCategories.visible)
        (id: category.id, names: [category.name]),
    ]).build();

    bool shortened(WidgetTester tester, String label) => tester
        .renderObject<RenderParagraph>(
          find.descendant(of: chipFinder, matching: find.text(label)),
        )
        .didExceedMaxLines;

    for (final scale in [1.0, 1.3]) {
      testWidgets('at $scale on a 360-wide phone the row is one line in every '
          'state: the chip stands beside the label, and a name it has no room '
          'for is shortened inside it', (tester) async {
        await open(tester, scale: scale, build: ofCatalogue);
        final label = find.text('Suggestion');
        Rect chipBody() => tester.getRect(
          find.descendant(of: chipFinder, matching: find.byType(InkWell)),
        );
        void expectOneLine() {
          expect(tester.getSize(rowFinder).height, FormMetrics.rowMinHeight);
          expect(chipBody().left, greaterThan(tester.getRect(label).right));
          expect(
            chipBody().center.dy,
            moreOrLessEquals(tester.getRect(label).center.dy, epsilon: 0.5),
          );
        }

        expectOneLine();
        await typeTitle(tester, 'Birthday Ana');
        expect(chip(tester).label, 'Birthday');
        expect(shortened(tester, 'Birthday'), isFalse);
        expectOneLine();
        await tapChip(tester);
        expect(chip(tester).selected, isTrue);
        expectOneLine();

        await typeTitle(tester, wide);
        expect(chip(tester).label, wide);
        expect(shortened(tester, wide), isTrue);
        expectOneLine();
        expect(
          chipBody().right,
          lessThanOrEqualTo(tester.getRect(rowFinder).right),
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('at 2.0 the label leaves the chip no room: it takes the line '
        'under the label, and the row keeps its height whatever is '
        'suggested', (tester) async {
      await open(tester, scale: 2.0, build: ofCatalogue);
      final label = find.text('Suggestion');
      final none = tester.getSize(rowFinder).height;
      expect(
        tester.getRect(chipFinder).top,
        greaterThanOrEqualTo(tester.getRect(label).bottom),
      );

      await typeTitle(tester, 'Birthday Ana');
      expect(shortened(tester, 'Birthday'), isFalse);
      expect(tester.getSize(rowFinder).height, none);

      await typeTitle(tester, wide);
      expect(chip(tester).label, wide);
      expect(shortened(tester, wide), isTrue);
      expect(tester.getSize(rowFinder).height, none);
      expect(
        tester.getRect(chipFinder).left,
        moreOrLessEquals(tester.getRect(label).left, epsilon: 0.5),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
