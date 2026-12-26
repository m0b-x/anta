import 'dart:async';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/vocabulary_limits.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/l10n/app_localizations_ro.dart';
import 'package:anta/models/vocabulary.dart';
import 'package:anta/models/vocabulary_editor_mode.dart';
import 'package:anta/pages/vocabulary_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/vocabulary_service.dart';
import 'package:anta/widgets/form_rows.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import '../widgets/support/layout_errors.dart';
import '../widgets/support/shell_harness.dart';

/// The WCAG ratio of two opaque colours, as the contrast suite computes it.
double contrastOf(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// The list editor (record `docs/vocabulary-autocomplete-rework-roadmap.md`
/// §10.2 A): one draft, a List view and a Text view, the composer, the
/// heading menu, the term sheet, the leave guard and the save — a diff by
/// the stored line, so an untouched list writes nothing.
void main() {
  late AppDatabase db;
  late VocabularyService service;
  late Vocabulary exercises;

  final l10n = AppLocalizationsEn();

  setUp(() async {
    db = await openTestDatabase();
    VocabularyService.reset();
    SettingsService.reset();
    SettingsService.forTesting(db);
    service = await VocabularyService.forTesting(db);
    exercises = await service.createVocabulary(
      name: 'Exercises',
      terms: const [';; Legs', 'Squat', 'Lunge', 'Bench Press'],
    );
  });

  tearDown(() async {
    VocabularyService.reset();
    SettingsService.reset();
    await db.close();
  });

  /// The lists and then their terms, row by row, as the tables hold them —
  /// a write moves a row's version and clock, so equal means none happened.
  Future<List<Object>> stored(WidgetTester tester) async =>
      (await tester.runAsync<List<Object>>(
        () async => [
          ...await db.vocabularyDao.getAllVocabularies(),
          ...await db.vocabularyDao.getAllItems(),
        ],
      ))!;

  Future<Vocabulary> listOf(WidgetTester tester, List<String> terms) async =>
      (await tester.runAsync(
        () => service.createVocabulary(name: 'Gym', terms: terms),
      ))!;

  Vocabulary held(String id) =>
      service.vocabularies.singleWhere((list) => list.id == id);

  /// Pushes the editor over a host page, the way the lists page opens it,
  /// in [mode], and returns a holder for what the route pops with.
  Future<List<Vocabulary?>> pumpEditor(
    WidgetTester tester, {
    Vocabulary? initial,
    VocabularyEditorMode mode = VocabularyEditorMode.list,
    Size size = const Size(412, 915),
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    ThemeData? theme,
  }) async {
    await tester.runAsync(
      () async =>
          (await SettingsService.getInstance()).setVocabularyEditorMode(mode),
    );
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final results = <Vocabulary?>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: [AppNavigator.routeObserver],
        locale: locale,
        theme: theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => results.add(
                  await Navigator.of(context).push<Vocabulary>(
                    MaterialPageRoute(
                      builder: (_) => VocabularyEditorPage(initial: initial),
                    ),
                  ),
                ),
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

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  Finder fieldOf(String id) => find.descendant(
    of: byId(id),
    matching: find.byType(EditableText),
    matchRoot: true,
  );

  /// What a node says: its label and its value.
  String said(WidgetTester tester, String id) {
    final data = tester.getSemantics(byId(id)).getSemanticsData();
    return '${data.label} ${data.value}';
  }

  Future<void> tapId(WidgetTester tester, String id) async {
    await tester.ensureVisible(byId(id));
    await tester.pumpAndSettle();
    await tester.tap(byId(id));
    await tester.pumpAndSettle();
  }

  FilledButton saveButton(WidgetTester tester) => tester.widget<FilledButton>(
    find.descendant(
      of: byId(SemanticsIds.vocabularyEditorSave),
      matching: find.byType(FilledButton),
    ),
  );

  String countShown(WidgetTester tester) =>
      tester.widget<FormSectionLabel>(find.byType(FormSectionLabel)).trailing!;

  /// Saves for real: the write runs outside the fake clock, and the test
  /// waits for the page to leave or to say it failed.
  Future<void> save(WidgetTester tester, {bool Function()? until}) async {
    await tester.runAsync(() async {
      await tester.tap(byId(SemanticsIds.vocabularyEditorSave));
      for (var i = 0; i < 100; i++) {
        if (until?.call() ?? false) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> typeInComposer(WidgetTester tester, String text) async {
    await tester.enterText(fieldOf(SemanticsIds.vocabularyComposerField), text);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
  }

  Future<void> switchTo(WidgetTester tester, String chipId) async {
    await tester.tap(byId(chipId));
    await tester.pumpAndSettle();
  }

  TextEditingController textField(WidgetTester tester) => tester
      .widget<EditableText>(fieldOf(SemanticsIds.vocabularyEditorText))
      .controller;

  /// The composer's dock: the bordered box its field and caption stand in.
  Rect dockRect(WidgetTester tester) => tester.getRect(
    find
        .ancestor(
          of: fieldOf(SemanticsIds.vocabularyComposerField),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).border != null,
          ),
        )
        .first,
  );

  group('opening', () {
    testWidgets('new, it opens empty on the name with Save disabled', (
      tester,
    ) async {
      await pumpEditor(tester);

      expect(find.text(l10n.createVocabulary), findsOneWidget);
      expect(countShown(tester), '0');
      expect(saveButton(tester).onPressed, isNull);
      expect(
        tester
            .widget<EditableText>(fieldOf(SemanticsIds.vocabularyEditorName))
            .focusNode
            .hasFocus,
        isTrue,
      );
      // The unheaded group is its add row alone, then Add section.
      expect(byId(SemanticsIds.vocabularyAddTerm), findsOneWidget);
      expect(byId(SemanticsIds.vocabularyAddSection), findsOneWidget);
      expect(byId(SemanticsIds.vocabularySection(0)), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('stored, it opens on the name, the sections and the count '
        'without the heading', (tester) async {
      await pumpEditor(tester, initial: exercises);

      expect(find.text(l10n.editVocabulary), findsOneWidget);
      expect(
        tester
            .widget<EditableText>(fieldOf(SemanticsIds.vocabularyEditorName))
            .controller
            .text,
        'Exercises',
      );
      expect(said(tester, SemanticsIds.vocabularySection(0)), contains('Legs'));
      expect(said(tester, SemanticsIds.vocabularySection(0)), contains('3'));
      expect(said(tester, SemanticsIds.vocabularyTerm(1)), contains('Squat'));
      expect(byId(SemanticsIds.vocabularyAddTerm), findsNothing);
      expect(countShown(tester), '3');
      expect(saveButton(tester).onPressed, isNotNull);
    });

    testWidgets('the view last used opens, and a switch is remembered', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        initial: exercises,
        mode: VocabularyEditorMode.text,
      );
      expect(textField(tester).text, ';; Legs\nSquat\nLunge\nBench Press');

      await switchTo(tester, SemanticsIds.vocabularyEditorViewList);
      final remembered = await tester.runAsync(
        () async =>
            (await SettingsService.getInstance()).getVocabularyEditorMode(),
      );
      expect(remembered, VocabularyEditorMode.list);
    });
  });

  group('saving', () {
    testWidgets('a new list made through the composer is created', (
      tester,
    ) async {
      final results = await pumpEditor(tester);

      await tester.enterText(
        fieldOf(SemanticsIds.vocabularyEditorName),
        'Stretches',
      );
      await tapId(tester, SemanticsIds.vocabularyAddTerm);
      await typeInComposer(tester, 'Hamstring ;; hams');
      await typeInComposer(tester, 'Calf');
      await save(tester, until: () => results.isNotEmpty);

      expect(results.single!.name, 'Stretches');
      final created = service.vocabularies.singleWhere(
        (v) => v.name == 'Stretches',
      );
      expect(created.terms, ['Hamstring ;; hams', 'Calf']);
    });

    testWidgets('the Text view saves the lines the old page saved for the '
        'same text', (tester) async {
      final results = await pumpEditor(
        tester,
        initial: exercises,
        mode: VocabularyEditorMode.text,
      );
      const typed =
          ';; Legs\nSquat\n\nlunge ;; l\nLunge\n  Deadlift;;dl  \nsquat';

      await tester.enterText(fieldOf(SemanticsIds.vocabularyEditorText), typed);
      await tester.pumpAndSettle();
      expect(countShown(tester), '3');
      await save(tester, until: () => results.isNotEmpty);

      expect(
        service.vocabularies.single.terms,
        VocabularyService.parseTerms(typed, stored: exercises.terms),
      );
    });

    for (final mode in VocabularyEditorMode.values) {
      for (final terms in [
        const ['Squat', 'Lunge', ';; Push', 'Dip'],
        const ['Squat', 'Squat ;; sq', 'Lunge'],
        const [';; Legs', 'Squat', ';;Legs', 'Lunge'],
      ]) {
        testWidgets('an untouched save in the ${mode.name} view writes '
            'nothing: $terms', (tester) async {
          final list = await listOf(tester, terms);
          final before = await stored(tester);
          final results = await pumpEditor(tester, initial: list, mode: mode);

          // A round trip through the other view changes nothing either.
          final other = mode == VocabularyEditorMode.list
              ? SemanticsIds.vocabularyEditorViewText
              : SemanticsIds.vocabularyEditorViewList;
          final back = mode == VocabularyEditorMode.list
              ? SemanticsIds.vocabularyEditorViewList
              : SemanticsIds.vocabularyEditorViewText;
          await switchTo(tester, other);
          await switchTo(tester, back);
          await save(tester, until: () => results.isNotEmpty);

          expect(results, [list]);
          expect(await stored(tester), before);
        });
      }
    }

    testWidgets('twins a merge left open as one term, write nothing '
        'untouched, and collapse at the first real save', (tester) async {
      await tester.runAsync(() async {
        await db.vocabularyDao.importVocabulary(
          VocabulariesCompanion(
            id: const Value('v1'),
            name: const Value('Merged'),
            createdAt: Value(DateTime.utc(2026, 1, 1)),
            updatedAt: Value(DateTime.utc(2026, 1, 1)),
          ),
        );
        for (final id in ['i1', 'i2']) {
          await db.vocabularyDao.importItem(
            VocabularyItemsCompanion(
              id: Value(id),
              vocabularyId: const Value('v1'),
              term: const Value('Bench Press'),
              createdAt: Value(DateTime.utc(2026, 1, 1)),
              updatedAt: Value(DateTime.utc(2026, 1, 1)),
            ),
          );
        }
        await service.reload();
      });
      final merged = service.vocabularies.singleWhere((v) => v.id == 'v1');
      expect(merged.terms, ['Bench Press', 'Bench Press']);
      final before = await stored(tester);

      var results = await pumpEditor(tester, initial: merged);
      expect(byId(SemanticsIds.vocabularyTerm(0)), findsOneWidget);
      expect(byId(SemanticsIds.vocabularyTerm(1)), findsNothing);
      expect(countShown(tester), '1');
      await save(tester, until: () => results.isNotEmpty);
      expect(await stored(tester), before);

      results = await pumpEditor(tester, initial: merged);
      await tapId(tester, SemanticsIds.vocabularyAddTerm);
      await typeInComposer(tester, 'Dip');
      await save(tester, until: () => results.isNotEmpty);

      final live = [
        for (final item in (await tester.runAsync(
          () => db.vocabularyDao.getAllItems(),
        ))!)
          if (item.vocabularyId == 'v1' && !item.isDeleted) item.term,
      ];
      expect(live, ['Bench Press', 'Dip']);
    });

    testWidgets('a failed save says so, enables Save again and stays', (
      tester,
    ) async {
      final results = await pumpEditor(tester, initial: exercises);
      await tester.enterText(fieldOf(SemanticsIds.vocabularyEditorName), 'Gym');
      await tester.pumpAndSettle();
      await tester.runAsync(() => db.close());

      await save(
        tester,
        until: () => find.text(l10n.vocabularySaveFailed).evaluate().isNotEmpty,
      );
      await tester.pump();

      expect(find.text(l10n.vocabularySaveFailed), findsOneWidget);
      expect(saveButton(tester).onPressed, isNotNull);
      expect(find.byType(VocabularyEditorPage), findsOneWidget);
      expect(results, isEmpty);
      db = await tester.runAsync(openTestDatabase) as AppDatabase;
    });
  });

  group('the List view', () {
    testWidgets('an empty section, a switched-off one, keywords and a long '
        'term', (tester) async {
      final list = await listOf(tester, [
        'Bench Press ;; bp, flat bench',
        'Dip',
        'A very long exercise name that keeps going past one line on a phone',
        ';; Empty',
        ';; Cardio ;; off',
        'Row',
      ]);
      await pumpEditor(tester, initial: list);
      final colorScheme = Theme.of(
        tester.element(find.byType(VocabularyEditorPage)),
      ).colorScheme;

      expect(said(tester, SemanticsIds.vocabularySection(0)), contains('0'));
      expect(byId(SemanticsIds.vocabularySectionAdd(0)), findsOneWidget);
      expect(
        said(tester, SemanticsIds.vocabularySection(1)),
        contains(l10n.vocabularyOff),
      );
      for (final label in ['Cardio', 'Row']) {
        expect(
          tester.widget<Text>(find.text(label)).style?.color,
          colorScheme.onSurface.withValues(
            alpha: FormMetrics.switchedOffTextAlpha,
          ),
        );
      }
      expect(
        said(tester, SemanticsIds.vocabularyTerm(0)),
        contains('bp, flat bench'),
      );
      final withKeywords = tester.getSize(byId(SemanticsIds.vocabularyTerm(0)));
      final plain = tester.getSize(byId(SemanticsIds.vocabularyTerm(1)));
      expect(withKeywords.height, greaterThan(plain.height));
      expect(plain.height, FormMetrics.rowMinHeight);
      final long = tester.getSize(byId(SemanticsIds.vocabularyTerm(2)));
      expect(long.height, greaterThan(plain.height));
    });

    testWidgets('a nameless heading says so in the hint ink, and Rename '
        'names it', (tester) async {
      final list = await listOf(tester, [';;', 'Squat']);
      await pumpEditor(tester, initial: list);
      final colorScheme = Theme.of(
        tester.element(find.byType(VocabularyEditorPage)),
      ).colorScheme;

      expect(
        tester.widget<Text>(find.text(l10n.vocabularySectionName)).style?.color,
        colorScheme.onSurfaceVariant,
      );
      expect(
        said(tester, SemanticsIds.vocabularySection(0)),
        contains(l10n.vocabularySectionName),
      );

      await tapId(tester, SemanticsIds.vocabularySectionMenu(0));
      await tapId(tester, SemanticsIds.vocabularySectionRename);
      await tester.enterText(find.byType(TextField).last, 'Core');
      await tapId(tester, SemanticsIds.sheetConfirm);

      expect(said(tester, SemanticsIds.vocabularySection(0)), contains('Core'));
    });

    testWidgets('three terms through the composer with the keyboard up: the '
        'dock stays, each new row sits above it', (tester) async {
      await pumpEditor(tester, initial: exercises);
      await tapId(tester, SemanticsIds.vocabularySectionAdd(0));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      final dock = tester.getRect(
        fieldOf(SemanticsIds.vocabularyComposerField),
      );

      for (final (i, term) in [
        'Hip Thrust',
        'Good Morning',
        'Step-up',
      ].indexed) {
        await typeInComposer(tester, term);
        expect(
          tester.getRect(fieldOf(SemanticsIds.vocabularyComposerField)),
          dock,
        );
        final row = tester.getRect(byId(SemanticsIds.vocabularyTerm(4 + i)));
        expect(
          said(tester, SemanticsIds.vocabularyTerm(4 + i)),
          contains(term),
        );
        expect(row.bottom, lessThanOrEqualTo(dock.top));
      }
      expect(
        tester
            .widget<EditableText>(fieldOf(SemanticsIds.vocabularyComposerField))
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(countShown(tester), '6');

      await tapId(tester, SemanticsIds.vocabularyComposerDone);
      expect(byId(SemanticsIds.vocabularyComposerField), findsNothing);
    });

    testWidgets('a duplicate shows the caption and adds nothing; a nameless '
        'heading adds nothing', (tester) async {
      await pumpEditor(tester, initial: exercises);
      await tapId(tester, SemanticsIds.vocabularySectionAdd(0));
      // The caption slot holds each line once, unseen, for its height.
      expect(find.text(l10n.vocabularyTermExists), findsOneWidget);

      await typeInComposer(tester, 'squat');
      expect(find.text(l10n.vocabularyTermExists), findsNWidgets(2));
      expect(countShown(tester), '3');
      expect(
        tester
            .widget<EditableText>(fieldOf(SemanticsIds.vocabularyComposerField))
            .controller
            .text,
        'squat',
      );

      await typeInComposer(tester, ';;');
      expect(byId(SemanticsIds.vocabularySection(1)), findsNothing);

      await typeInComposer(tester, ';; Push');
      expect(said(tester, SemanticsIds.vocabularySection(1)), contains('Push'));
      expect(
        tester
            .widget<EditableText>(fieldOf(SemanticsIds.vocabularyComposerField))
            .controller
            .text,
        isEmpty,
      );
    });

    testWidgets('a heading that exists is refused with the same line as a '
        'term, and the dock holds still for both', (tester) async {
      await pumpEditor(tester, initial: exercises);
      await tapId(tester, SemanticsIds.vocabularySectionAdd(0));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      final open = dockRect(tester);

      await typeInComposer(tester, ';; Legs');
      expect(find.text(l10n.vocabularyTermExists), findsNWidgets(2));
      expect(find.text(l10n.vocabularySectionExists), findsNothing);
      expect(byId(SemanticsIds.vocabularySection(1)), findsNothing);
      expect(dockRect(tester), open);

      await typeInComposer(tester, 'squat');
      expect(find.text(l10n.vocabularyTermExists), findsNWidgets(2));
      expect(dockRect(tester), open);
      expect(countShown(tester), '3');
    });

    testWidgets("a section's row is a level-2 heading with its label, tap and "
        'id; its menu is a node of its own', (tester) async {
      await pumpEditor(tester, initial: exercises);

      final row = tester
          .getSemantics(byId(SemanticsIds.vocabularySection(0)))
          .getSemanticsData();
      expect(row.flagsCollection.isHeader, isTrue);
      expect(row.headingLevel, 2);
      expect(row.label, contains('Legs'));
      expect(row.hasAction(SemanticsAction.tap), isTrue);
      final menu = tester
          .getSemantics(byId(SemanticsIds.vocabularySectionMenu(0)))
          .getSemanticsData();
      expect(menu.flagsCollection.isHeader, isFalse);
      expect(menu.hasAction(SemanticsAction.tap), isTrue);
    });

    testWidgets('the heading menu: rename, switch off, move, delete the '
        'heading, delete the section', (tester) async {
      final list = await listOf(tester, [
        ';; Legs',
        'Squat',
        ';; Push',
        'Dip',
        ';; Arms',
        'Curl',
      ]);
      await pumpEditor(tester, initial: list);

      Future<void> act(int section, String item) async {
        await tapId(tester, SemanticsIds.vocabularySectionMenu(section));
        await tapId(tester, item);
      }

      await act(0, SemanticsIds.vocabularySectionRename);
      await tester.enterText(find.byType(TextField).last, 'Lower');
      await tapId(tester, SemanticsIds.sheetConfirm);
      expect(
        said(tester, SemanticsIds.vocabularySection(0)),
        contains('Lower'),
      );

      await act(0, SemanticsIds.vocabularySectionToggle);
      expect(
        said(tester, SemanticsIds.vocabularySection(0)),
        contains(l10n.vocabularyOff),
      );

      await act(2, SemanticsIds.vocabularySectionUp);
      expect(said(tester, SemanticsIds.vocabularySection(1)), contains('Arms'));
      expect(said(tester, SemanticsIds.vocabularyTerm(3)), contains('Curl'));

      await act(0, SemanticsIds.vocabularySectionDown);
      expect(said(tester, SemanticsIds.vocabularySection(0)), contains('Arms'));

      await act(1, SemanticsIds.vocabularySectionDeleteHeading);
      // Lower's Squat joins Arms, above it.
      expect(said(tester, SemanticsIds.vocabularySection(0)), contains('2'));

      await act(1, SemanticsIds.vocabularySectionDeleteAll);
      expect(
        find.text(l10n.vocabularyDeleteSectionConfirm('Push', 1)),
        findsOneWidget,
      );
      await tester.tap(find.text(l10n.delete));
      await tester.pumpAndSettle();
      expect(byId(SemanticsIds.vocabularySection(1)), findsNothing);
      expect(find.text('Dip'), findsNothing);
      expect(countShown(tester), '2');
    });

    testWidgets('a term dragged across a heading moves into that section', (
      tester,
    ) async {
      final list = await listOf(tester, [
        ';; Legs',
        'Squat',
        'Lunge',
        ';; Push',
        'Dip',
      ]);
      await pumpEditor(tester, initial: list);
      final handle = find.descendant(
        of: byId(SemanticsIds.vocabularyTerm(4)),
        matching: find.byType(FormDragHandle),
      );

      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(kLongPressTimeout);
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -12));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(said(tester, SemanticsIds.vocabularySection(0)), contains('3'));
      expect(said(tester, SemanticsIds.vocabularySection(1)), contains('0'));
    });

    testWidgets('the term sheet edits the row it was opened from', (
      tester,
    ) async {
      await pumpEditor(tester, initial: exercises);

      await tapId(tester, SemanticsIds.vocabularyTerm(1));
      await tester.enterText(
        fieldOf(SemanticsIds.vocabularyTermKeywords),
        'back squat, sq',
      );
      await tapId(tester, SemanticsIds.vocabularyTermDone);

      expect(
        said(tester, SemanticsIds.vocabularyTerm(1)),
        contains('back squat, sq'),
      );

      await tapId(tester, SemanticsIds.vocabularyTerm(2));
      await tapId(tester, SemanticsIds.vocabularyTermDelete);
      expect(find.text('Lunge'), findsNothing);
      expect(countShown(tester), '2');
    });

    testWidgets('300 terms build lazily', (tester) async {
      final list = await listOf(tester, [
        for (var s = 0; s < 3; s++) ...[
          ';; Section $s',
          for (var t = 0; t < 100; t++) 'Term $s.$t',
        ],
      ]);
      await pumpEditor(tester, initial: list, size: const Size(360, 780));

      expect(countShown(tester), '300');
      expect(
        find.byType(ReorderableDelayedDragStartListener).evaluate().length,
        lessThan(30),
      );
    });
  });

  group('switching views', () {
    testWidgets('both ways lose nothing but blanks and duplicates, and the '
        'chip row keeps its place', (tester) async {
      await pumpEditor(tester, initial: exercises, size: const Size(412, 420));
      final unscrolled = tester.getRect(
        byId(SemanticsIds.vocabularyEditorViewText),
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -120));
      await tester.pumpAndSettle();
      final chip = tester.getRect(byId(SemanticsIds.vocabularyEditorViewText));
      final listChip = tester.getRect(
        byId(SemanticsIds.vocabularyEditorViewList),
      );
      expect(chip.top, lessThan(unscrolled.top));

      await switchTo(tester, SemanticsIds.vocabularyEditorViewText);
      expect(tester.getRect(byId(SemanticsIds.vocabularyEditorViewText)), chip);
      expect(textField(tester).text, ';; Legs\nSquat\nLunge\nBench Press');

      await tester.enterText(
        fieldOf(SemanticsIds.vocabularyEditorText),
        ';; Legs\nSquat\n\nLunge\nBench Press\nlunge\nDeadlift',
      );
      await tester.pumpAndSettle();
      await switchTo(tester, SemanticsIds.vocabularyEditorViewList);
      expect(
        tester.getRect(byId(SemanticsIds.vocabularyEditorViewList)),
        listChip,
      );
      expect(countShown(tester), '4');
      expect(
        said(tester, SemanticsIds.vocabularyTerm(4)),
        contains('Deadlift'),
      );

      await switchTo(tester, SemanticsIds.vocabularyEditorViewText);
      expect(
        textField(tester).text,
        ';; Legs\nSquat\nLunge\nBench Press\nDeadlift',
      );
    });

    testWidgets('the Text view draws a heading by weight and tails and '
        'markers in their tiers', (tester) async {
      final list = await listOf(tester, [
        'Bench ;; bp',
        ';; Chest',
        ';; Cardio ;; off',
        'Row',
      ]);
      await pumpEditor(tester, initial: list, mode: VocabularyEditorMode.text);
      const ink = Color(0xFF000000);
      final span = textField(tester).buildTextSpan(
        context: tester.element(fieldOf(SemanticsIds.vocabularyEditorText)),
        style: const TextStyle(color: ink),
        withComposing: false,
      );
      final pieces = [
        for (final child in span.children!.cast<TextSpan>())
          (child.text!, child.style!),
      ];
      TextStyle styleOf(String text) =>
          pieces.firstWhere((piece) => piece.$1 == text).$2;

      expect(pieces.map((piece) => piece.$1).join(), textField(tester).text);
      expect(styleOf(' Chest').fontWeight, FontWeight.w500);
      expect(styleOf(' bp').color!.a, closeTo(0.72, 0.01));
      expect(styleOf(';;').color!.a, closeTo(0.64, 0.01));
      // A switched-off line takes the smaller of its tier and the off ink,
      // never their product.
      expect(styleOf('Row').color!.a, closeTo(0.72, 0.01));
      expect(styleOf(' Cardio ').color!.a, closeTo(0.72, 0.01));
      expect(styleOf(' Cardio ').fontWeight, FontWeight.w500);
      expect(
        pieces.lastWhere((piece) => piece.$1 == ';;').$2.color!.a,
        closeTo(0.64, 0.01),
      );
      expect(styleOf(' off').color!.a, closeTo(0.72, 0.01));
    });

    for (final dark in [false, true]) {
      testWidgets('every ink of a switched-off line holds 4.5:1 on the '
          '${dark ? 'dark' : 'light'} cell', (tester) async {
        final list = await listOf(tester, [
          'Bench',
          ';; Cardio ;; off',
          'Row ;; rw',
        ]);
        await pumpEditor(
          tester,
          initial: list,
          mode: VocabularyEditorMode.text,
          theme: dark ? AppTheme.dark() : AppTheme.light(),
        );
        final field = tester.widget<EditableText>(
          fieldOf(SemanticsIds.vocabularyEditorText),
        );
        final context = tester.element(
          fieldOf(SemanticsIds.vocabularyEditorText),
        );
        final ground = Theme.of(context).colorScheme.rowGroup;
        final span = field.controller.buildTextSpan(
          context: context,
          style: field.style,
          withComposing: false,
        );
        final off = field.controller.text.indexOf(';; Cardio');
        var at = 0;
        final checked = <String>[];
        for (final child in span.children!.cast<TextSpan>()) {
          final text = child.text!;
          if (at >= off && text.trim().isNotEmpty) {
            final ink = Color.alphaBlend(child.style!.color!, ground);
            expect(
              contrastOf(ink, ground),
              greaterThanOrEqualTo(4.5),
              reason: '"$text"',
            );
            checked.add(text);
          }
          at += text.length;
        }
        // The label, both markers, the flag, the term and its keyword.
        expect(checked, [';;', ' Cardio ', ';;', ' off', 'Row ', ';;', ' rw']);
      });
    }

    testWidgets('the Text view holding text is one field, named Terms, with '
        'its id', (tester) async {
      await pumpEditor(
        tester,
        initial: exercises,
        mode: VocabularyEditorMode.text,
      );

      final field = tester
          .getSemantics(byId(SemanticsIds.vocabularyEditorText))
          .getSemanticsData();
      expect(field.flagsCollection.isTextField, isTrue);
      expect(field.label, contains(l10n.vocabularyTerms));
      expect(field.value, contains('Squat'));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    });
  });

  group('leaving', () {
    final doors = <(String, Future<void> Function(WidgetTester))>[
      (
        'system back',
        (tester) async {
          await tester.binding.handlePopRoute();
        },
      ),
      (
        "the bar's arrow",
        (tester) async {
          await tester.tap(find.byType(BackButton));
        },
      ),
      (
        'a route pop',
        (tester) async {
          await Navigator.of(
            tester.element(find.byType(VocabularyEditorPage)),
          ).maybePop();
        },
      ),
    ];

    for (final (door, leave) in doors) {
      testWidgets('$door asks while dirty: keep stays, discard leaves and '
          'writes nothing', (tester) async {
        final before = await stored(tester);
        final results = await pumpEditor(tester, initial: exercises);
        await tester.enterText(
          fieldOf(SemanticsIds.vocabularyEditorName),
          'Gym',
        );
        await tester.pumpAndSettle();

        await leave(tester);
        await tester.pumpAndSettle();
        await tapId(tester, SemanticsIds.unsavedKeepEditing);
        expect(find.byType(VocabularyEditorPage), findsOneWidget);

        await leave(tester);
        await tester.pumpAndSettle();
        await tapId(tester, SemanticsIds.unsavedDiscard);
        expect(find.byType(VocabularyEditorPage), findsNothing);
        expect(results, [null]);
        expect(await stored(tester), before);
      });
    }

    group('a quit of the Mac app', () {
      /// The window's end, which has to answer before a question is put.
      void answerForWindow(WidgetTester tester) {
        const channel = MethodChannel(MacWindow.channelName);
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (_) async => null);
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      }

      Future<void> pumpOnMac(WidgetTester tester) async {
        useMacLayout(tester);
        answerForWindow(tester);
        await pumpEditor(tester, initial: exercises);
      }

      Future<void> rename(WidgetTester tester) async {
        await tester.enterText(
          fieldOf(SemanticsIds.vocabularyEditorName),
          'Gym',
        );
        await tester.pumpAndSettle();
      }

      Future<List<bool>> quit(WidgetTester tester) async {
        final answers = <bool>[];
        unawaited(QuitGuard.instance.mayQuit().then(answers.add));
        await tester.pumpAndSettle();
        return answers;
      }

      testWidgets('passes a clean page and asks a dirty one: keep holds it, '
          'discard lets it go and writes nothing', (tester) async {
        final before = await stored(tester);
        await pumpOnMac(tester);
        expect(await quit(tester), [true]);

        await rename(tester);
        final kept = await quit(tester);
        expect(kept, isEmpty);
        await tapId(tester, SemanticsIds.unsavedKeepEditing);
        expect(kept, [false]);
        expect(find.byType(VocabularyEditorPage), findsOneWidget);

        final discarded = await quit(tester);
        await tapId(tester, SemanticsIds.unsavedDiscard);
        expect(discarded, [true]);
        expect(find.byType(VocabularyEditorPage), findsNothing);
        expect(QuitGuard.instance.isEmpty, isTrue);
        expect(await stored(tester), before);
      });

      testWidgets('is refused under the question already open, which stays '
          'one', (tester) async {
        await pumpOnMac(tester);
        await rename(tester);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        expect(await quit(tester), [false]);
        expect(byId(SemanticsIds.unsavedDialog), findsOneWidget);
        await tapId(tester, SemanticsIds.unsavedKeepEditing);
        expect(find.byType(VocabularyEditorPage), findsOneWidget);
      });

      testWidgets('is not let go by a navigation that closes the page under '
          'the question', (tester) async {
        await pumpOnMac(tester);
        await rename(tester);
        final answers = await quit(tester);
        expect(byId(SemanticsIds.unsavedDialog), findsOneWidget);

        Navigator.of(
          tester.element(find.byType(VocabularyEditorPage)),
        ).popUntil((route) => route.isFirst);
        await tester.pumpAndSettle();
        expect(find.byType(VocabularyEditorPage), findsNothing);
        expect(answers, [false]);
      });

      testWidgets('asks again where the page could not leave on its yes', (
        tester,
      ) async {
        // The only page of a section stays, as the shell's home does.
        final shell = ShellHarness();
        await shell.pump(tester);
        answerForWindow(tester);
        unawaited(
          shell.open(
            calendarPlace,
            page: VocabularyEditorPage(initial: exercises),
          ),
        );
        await tester.pumpAndSettle();
        await rename(tester);

        for (var i = 0; i < 2; i++) {
          final answers = await quit(tester);
          expect(byId(SemanticsIds.unsavedDialog), findsOneWidget);
          await tapId(tester, SemanticsIds.unsavedDiscard);
          expect(answers, [true]);
          expect(find.byType(VocabularyEditorPage), findsOneWidget);
        }
      });

      testWidgets('off the Mac layout knows nothing of the page', (
        tester,
      ) async {
        await pumpEditor(tester, initial: exercises);
        await rename(tester);
        expect(QuitGuard.instance.isEmpty, isTrue);
      });
    });

    testWidgets('a clean page leaves at once', (tester) async {
      final results = await pumpEditor(tester, initial: exercises);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(VocabularyEditorPage), findsNothing);
      expect(results, [null]);
    });
  });

  group('the composer at the doors', () {
    /// The composer of the first section holding [text], typed and not
    /// submitted.
    Future<void> pend(WidgetTester tester, String text) async {
      await tapId(tester, SemanticsIds.vocabularySectionAdd(0));
      await tester.enterText(
        fieldOf(SemanticsIds.vocabularyComposerField),
        text,
      );
      await tester.pumpAndSettle();
    }

    String composerText(WidgetTester tester) => tester
        .widget<EditableText>(fieldOf(SemanticsIds.vocabularyComposerField))
        .controller
        .text;

    /// Lifts the term [i] by its handle and drops it where it stood.
    Future<void> liftAndDrop(WidgetTester tester, int i) async {
      final handle = find.descendant(
        of: byId(SemanticsIds.vocabularyTerm(i)),
        matching: find.byType(FormDragHandle),
      );
      await tester.ensureVisible(handle);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(kLongPressTimeout);
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.up();
      await tester.pumpAndSettle();
    }

    testWidgets('the switch to Text commits the pending line', (tester) async {
      await pumpEditor(tester, initial: exercises);
      await pend(tester, 'Dip');

      await switchTo(tester, SemanticsIds.vocabularyEditorViewText);

      expect(textField(tester).text, ';; Legs\nSquat\nLunge\nBench Press\nDip');
      expect(byId(SemanticsIds.vocabularyComposerField), findsNothing);
    });

    testWidgets('a term\'s sheet commits the pending line first', (
      tester,
    ) async {
      await pumpEditor(tester, initial: exercises);
      await pend(tester, 'Dip');

      await tapId(tester, SemanticsIds.vocabularyTerm(1));

      expect(byId(SemanticsIds.vocabularyTermDone), findsOneWidget);
      expect(byId(SemanticsIds.vocabularyComposerField), findsNothing);
      expect(countShown(tester), '4');
    });

    testWidgets('Save commits the pending line', (tester) async {
      final results = await pumpEditor(tester, initial: exercises);
      await pend(tester, 'Dip');

      await save(tester, until: () => results.isNotEmpty);

      expect(service.vocabularies.single.terms, [
        ';; Legs',
        'Squat',
        'Lunge',
        'Bench Press',
        'Dip',
      ]);
    });

    testWidgets('a drag commits the pending line as it starts', (tester) async {
      await pumpEditor(tester, initial: exercises);
      await pend(tester, 'Dip');

      await liftAndDrop(tester, 1);

      expect(byId(SemanticsIds.vocabularyComposerField), findsNothing);
      expect(said(tester, SemanticsIds.vocabularyTerm(1)), contains('Squat'));
      expect(said(tester, SemanticsIds.vocabularyTerm(4)), contains('Dip'));
    });

    final doors =
        <
          (
            String,
            Future<void> Function(WidgetTester),
            void Function(WidgetTester),
          )
        >[
          (
            'the switch to Text',
            (tester) => switchTo(tester, SemanticsIds.vocabularyEditorViewText),
            (tester) =>
                expect(byId(SemanticsIds.vocabularyEditorText), findsNothing),
          ),
          (
            "a term's sheet",
            (tester) => tapId(tester, SemanticsIds.vocabularyTerm(1)),
            (tester) =>
                expect(byId(SemanticsIds.vocabularyTermDone), findsNothing),
          ),
          (
            'New section',
            (tester) => tapId(tester, SemanticsIds.vocabularyAddSection),
            (tester) => expect(byId(SemanticsIds.sheetConfirm), findsNothing),
          ),
          (
            "a heading's menu",
            (tester) => tapId(tester, SemanticsIds.vocabularySectionMenu(0)),
            (tester) => expect(
              byId(SemanticsIds.vocabularySectionRename),
              findsNothing,
            ),
          ),
          (
            'Save',
            (tester) => save(tester),
            (tester) =>
                expect(find.byType(VocabularyEditorPage), findsOneWidget),
          ),
          ('a drag', (tester) => liftAndDrop(tester, 1), (tester) {}),
        ];

    for (final (door, open, stayedShut) in doors) {
      testWidgets('$door keeps a refused line in the field and does nothing '
          'more', (tester) async {
        final before = await stored(tester);
        final results = await pumpEditor(tester, initial: exercises);
        await pend(tester, 'squat ;; low bar');

        await open(tester);

        stayedShut(tester);
        expect(composerText(tester), 'squat ;; low bar');
        // The caption's line, besides the slot's unseen template.
        expect(find.text(l10n.vocabularyTermExists), findsNWidgets(2));
        expect(countShown(tester), '3');
        expect(results, isEmpty);
        expect(await stored(tester), before);
      });
    }

    testWidgets('a heading with no label stays on Enter, and Save drops it '
        'and pops the untouched list', (tester) async {
      final before = await stored(tester);
      final results = await pumpEditor(tester, initial: exercises);
      await tapId(tester, SemanticsIds.vocabularySectionAdd(0));

      await typeInComposer(tester, ';; ;; off');
      expect(composerText(tester), ';; ;; off');
      expect(byId(SemanticsIds.vocabularySection(1)), findsNothing);

      await save(tester, until: () => results.isNotEmpty);
      expect(results, [exercises]);
      expect(await stored(tester), before);
    });

    testWidgets('a line committed on the way to the Text view leaves the '
        'scroll where it was', (tester) async {
      final list = await listOf(tester, [
        'A',
        ';; H',
        for (var i = 0; i < 80; i++) 'Term $i',
      ]);
      await pumpEditor(tester, initial: list);
      await tapId(tester, SemanticsIds.vocabularyAddTerm);
      await tester.enterText(
        fieldOf(SemanticsIds.vocabularyComposerField),
        'Fresh',
      );
      await tester.pumpAndSettle();
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      final chip = tester.getRect(byId(SemanticsIds.vocabularyEditorViewText));

      await switchTo(tester, SemanticsIds.vocabularyEditorViewText);

      expect(tester.getRect(byId(SemanticsIds.vocabularyEditorViewText)), chip);
      expect(textField(tester).text, startsWith('A\nFresh\n'));
    });

    testWidgets("a heading's menu counts the line it committed", (
      tester,
    ) async {
      final list = await listOf(tester, [';; Legs', 'Squat', 'Lunge']);
      await pumpEditor(tester, initial: list);
      await pend(tester, 'Dip');

      await tapId(tester, SemanticsIds.vocabularySectionMenu(0));
      await tapId(tester, SemanticsIds.vocabularySectionDeleteAll);

      expect(
        find.text(l10n.vocabularyDeleteSectionConfirm('Legs', 3)),
        findsOneWidget,
      );
    });

    testWidgets('the cap counts the text, not the keywords, and refuses '
        'what would pass it whole', (tester) async {
      await pumpEditor(tester, initial: exercises);
      await tapId(tester, SemanticsIds.vocabularySectionAdd(0));
      final field = fieldOf(SemanticsIds.vocabularyComposerField);
      final long = 'x' * kVocabularyTermMaxLength;

      await tester.enterText(field, '${long}x');
      expect(composerText(tester), isEmpty);
      await tester.enterText(field, ';; ${long}x');
      expect(composerText(tester), isEmpty);

      await tester.enterText(field, long);
      expect(composerText(tester), long);
      final withKeywords = 'Row ;; ${'k' * kVocabularyTermMaxLength}';
      await tester.enterText(field, withKeywords);
      expect(composerText(tester), withKeywords);
    });

    testWidgets('the hint follows a rename of its section', (tester) async {
      await pumpEditor(tester, initial: exercises);
      await tapId(tester, SemanticsIds.vocabularySectionAdd(0));
      expect(find.text(l10n.vocabularyAddTermTo('Legs')), findsOneWidget);

      await tapId(tester, SemanticsIds.vocabularySection(0));
      await tester.enterText(find.byType(TextField).last, 'Lower');
      await tapId(tester, SemanticsIds.sheetConfirm);

      expect(find.text(l10n.vocabularyAddTermTo('Lower')), findsOneWidget);
    });
  });

  group('section names', () {
    String dialogText(WidgetTester tester) => tester
        .widget<EditableText>(find.byType(EditableText).last)
        .controller
        .text;

    testWidgets('New section writes a run of semicolons as one, so the '
        'warning judges what is added', (tester) async {
      await pumpEditor(tester, initial: exercises);
      await tapId(tester, SemanticsIds.vocabularyAddSection);
      final field = find.byType(EditableText).last;

      await tester.enterText(field, 'Legs;;');
      await tester.pump();
      expect(dialogText(tester), 'Legs;');
      expect(
        tester.widget<EditableText>(field).controller.selection,
        const TextSelection.collapsed(offset: 5),
      );
      await tester.enterText(field, 'legs');
      await tester.pump();
      expect(find.text(l10n.vocabularySectionExists), findsOneWidget);

      await tester.enterText(field, 'Pull ;; off');
      await tester.pump();
      expect(dialogText(tester), 'Pull ; off');
      expect(find.text(l10n.vocabularySectionExists), findsNothing);
      await tapId(tester, SemanticsIds.sheetConfirm);

      expect(
        said(tester, SemanticsIds.vocabularySection(1)),
        contains('Pull ; off'),
      );
      expect(
        said(tester, SemanticsIds.vocabularySection(1)),
        isNot(contains(l10n.vocabularyOff)),
      );
    });

    testWidgets('Rename writes a run of semicolons as one', (tester) async {
      await pumpEditor(tester, initial: exercises);
      await tapId(tester, SemanticsIds.vocabularySection(0));

      await tester.enterText(find.byType(EditableText).last, 'Arms ;;; off');
      await tester.pump();
      expect(dialogText(tester), 'Arms ; off');
      await tapId(tester, SemanticsIds.sheetConfirm);

      expect(
        said(tester, SemanticsIds.vocabularySection(0)),
        contains('Arms ; off'),
      );
      expect(
        said(tester, SemanticsIds.vocabularySection(0)),
        isNot(contains(l10n.vocabularyOff)),
      );
    });
  });

  group('saving what changed', () {
    testWidgets('a term a pull merged under the open editor survives the '
        'save', (tester) async {
      final list = await listOf(tester, ['A', 'B']);
      final results = await pumpEditor(tester, initial: list);
      await tester.runAsync(
        () => service.updateVocabulary(
          id: list.id,
          name: 'Gym',
          terms: const ['A', 'B', 'Pulled'],
          isEnabled: true,
        ),
      );
      await tapId(tester, SemanticsIds.vocabularyAddTerm);
      await typeInComposer(tester, 'Mine');

      await save(tester, until: () => results.isNotEmpty);

      expect(held(list.id).terms, containsAll(['A', 'B', 'Pulled', 'Mine']));
    });

    for (final terms in [
      const ['Squat', 'Squat ;; sq', 'Lunge'],
      const [';; Legs', 'Squat', ';;Legs', 'Lunge'],
    ]) {
      testWidgets('a name change keeps every row of $terms as it was', (
        tester,
      ) async {
        final list = await listOf(tester, terms);
        final before = await tester.runAsync(db.vocabularyDao.getAllItems);
        final results = await pumpEditor(tester, initial: list);

        await tester.enterText(
          fieldOf(SemanticsIds.vocabularyEditorName),
          'Renamed',
        );
        await tester.pumpAndSettle();
        await save(tester, until: () => results.isNotEmpty);

        expect(held(list.id).name, 'Renamed');
        expect(await tester.runAsync(db.vocabularyDao.getAllItems), before);
      });
    }

    testWidgets('a name change keeps the version of the twin that stays', (
      tester,
    ) async {
      final list = await listOf(tester, ['Bench Press', 'Dip']);
      await tester.runAsync(() async {
        await db.vocabularyDao.importItem(
          VocabularyItemsCompanion(
            id: const Value('twin'),
            vocabularyId: Value(list.id),
            term: const Value('Bench Press'),
            createdAt: Value(DateTime.utc(2026, 1, 1)),
            updatedAt: Value(DateTime.utc(2026, 1, 1)),
          ),
        );
        await service.reload();
      });
      final merged = held(list.id);
      expect(merged.terms.where((term) => term == 'Bench Press'), hasLength(2));
      final before = {
        for (final item in (await tester.runAsync(
          db.vocabularyDao.getAllItems,
        ))!)
          item.id: item,
      };
      final results = await pumpEditor(tester, initial: merged);

      await tester.enterText(
        fieldOf(SemanticsIds.vocabularyEditorName),
        'Renamed',
      );
      await tester.pumpAndSettle();
      await save(tester, until: () => results.isNotEmpty);

      final live = [
        for (final item in (await tester.runAsync(
          db.vocabularyDao.getAllItems,
        ))!)
          if (item.vocabularyId == list.id && !item.isDeleted) item,
      ];
      expect(
        live.map((item) => item.term),
        unorderedEquals(['Bench Press', 'Dip']),
      );
      for (final item in live) {
        expect(item.version, before[item.id]!.version, reason: item.term);
      }
    });

    testWidgets('the switches: by name is inert while the list is off, a '
        'flip is dirty, and Save writes it', (tester) async {
      final list = await listOf(tester, ['A']);
      final results = await pumpEditor(tester, initial: list);

      await tapId(tester, SemanticsIds.vocabularyEditorEnabled);
      expect(
        tester
            .widget<Switch>(
              find.descendant(
                of: byId(SemanticsIds.vocabularyEditorByName),
                matching: find.byType(Switch),
              ),
            )
            .onChanged,
        isNull,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapId(tester, SemanticsIds.unsavedKeepEditing);

      await save(tester, until: () => results.isNotEmpty);
      expect(held(list.id).isEnabled, isFalse);
    });

    testWidgets('a save in flight is not left: back does nothing, and the '
        'page leaves when the save settles', (tester) async {
      final results = await pumpEditor(tester, initial: exercises);
      await tester.enterText(fieldOf(SemanticsIds.vocabularyEditorName), 'Gym');
      await tester.pumpAndSettle();

      await tester.runAsync(() async {
        await tester.tap(byId(SemanticsIds.vocabularyEditorSave));
        await tester.binding.handlePopRoute();
        for (var i = 0; i < 100 && results.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(VocabularyEditorPage), findsNothing);
      expect(results.single!.name, 'Gym');
    });
  });

  group('leaving with lines changed', () {
    final edits =
        <(String, VocabularyEditorMode, Future<void> Function(WidgetTester))>[
          (
            'a term deleted in the List view',
            VocabularyEditorMode.list,
            (tester) async {
              await tapId(tester, SemanticsIds.vocabularyTerm(2));
              await tapId(tester, SemanticsIds.vocabularyTermDelete);
            },
          ),
          (
            'typing in the Text view',
            VocabularyEditorMode.text,
            (tester) async {
              await tester.enterText(
                fieldOf(SemanticsIds.vocabularyEditorText),
                ';; Legs\nSquat\nLunge\nBench Press\nDip',
              );
              await tester.pumpAndSettle();
            },
          ),
          (
            'text pending in the composer',
            VocabularyEditorMode.list,
            (tester) async {
              await tapId(tester, SemanticsIds.vocabularySectionAdd(0));
              await tester.enterText(
                fieldOf(SemanticsIds.vocabularyComposerField),
                'Dip',
              );
              await tester.pumpAndSettle();
            },
          ),
        ];

    for (final (what, mode, edit) in edits) {
      testWidgets('back asks after $what, and Discard writes nothing', (
        tester,
      ) async {
        final before = await stored(tester);
        final results = await pumpEditor(
          tester,
          initial: exercises,
          mode: mode,
        );
        await edit(tester);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tapId(tester, SemanticsIds.unsavedDiscard);

        expect(results, [null]);
        expect(await stored(tester), before);
      });
    }

    testWidgets('the Text view sets a blank line before a heading that is '
        'not the first line, and writes nothing for it', (tester) async {
      final list = await listOf(tester, ['Squat', ';; Legs', 'Lunge']);
      final before = await stored(tester);
      final results = await pumpEditor(
        tester,
        initial: list,
        mode: VocabularyEditorMode.text,
      );

      expect(textField(tester).text, 'Squat\n\n;; Legs\nLunge');
      await save(tester, until: () => results.isNotEmpty);
      expect(results, [list]);
      expect(await stored(tester), before);
    });
  });

  group('large text', () {
    // Measured with Roboto: the test font's square glyphs are about twice as
    // wide, and would report overflows no device shows.
    setUpAll(loadGoldenFonts);

    for (final mode in VocabularyEditorMode.values) {
      for (final isStored in [false, true]) {
        final which = isStored ? 'stored' : 'new';
        testWidgets('$which, ${mode.name} view, de 2.0 on 360 × 780 fits', (
          tester,
        ) async {
          final errors = await layoutErrorsDuring(
            () => pumpEditor(
              tester,
              initial: isStored ? exercises : null,
              mode: mode,
              size: const Size(360, 780),
              locale: const Locale('de'),
              textScale: 2.0,
            ),
          );

          expect(errors.map((e) => e.exceptionAsString()), isEmpty);
          expect(tester.takeException(), isNull);
          expect(find.byType(VocabularyEditorPage), findsOneWidget);
          await tester.pumpWidget(const SizedBox.shrink());
        });
      }
    }

    for (final (locale, scale, refusal) in [
      (const Locale('en'), 1.0, l10n.vocabularyTermExists),
      (const Locale('de'), 2.0, AppLocalizationsDe().vocabularyTermExists),
      (const Locale('ro'), 2.0, AppLocalizationsRo().vocabularyTermExists),
    ]) {
      testWidgets('${locale.languageCode} $scale on 360 × 780: the composer '
          'refuses on one line, and the dock holds still', (tester) async {
        await pumpEditor(
          tester,
          initial: exercises,
          size: const Size(360, 780),
          locale: locale,
          textScale: scale,
        );
        await tapId(tester, SemanticsIds.vocabularySectionAdd(0));
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        final open = dockRect(tester);
        expect(open.bottom, 780 - 300);

        for (final line in ['squat', ';; Legs']) {
          await typeInComposer(tester, line);
          final caption = tester.renderObject<RenderParagraph>(
            find.text(refusal).last,
          );
          final lines = caption
              .getBoxesForSelection(
                TextSelection(baseOffset: 0, extentOffset: refusal.length),
              )
              .map((box) => box.top)
              .toSet();
          expect(lines, hasLength(1), reason: line);
          expect(dockRect(tester), open, reason: line);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });
}
