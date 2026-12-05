import 'dart:ui' show CheckedState;

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_constants.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/vocabularies.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/vocabulary.dart';
import 'package:anta/pages/vocabularies_page.dart';
import 'package:anta/pages/vocabulary_editor_page.dart';
import 'package:anta/services/vocabulary_service.dart';
import 'package:anta/widgets/settings_reorder.dart';

import '../database/support/db_test_support.dart';

/// The vocabularies page: the browser's content rows with a handle, a
/// caption that carries the counts and the state, and the row's actions in
/// a ⋮ — each writing through the service what the old switch, delete
/// button and long-press drag wrote. It follows lists re-read beneath it: a
/// sync pull's reload (S3c review F12), and the service of another database
/// taking the singleton's place after a switch (S4a review L12).
void main() {
  late AppDatabase db;
  late VocabularyService service;
  final en = AppLocalizationsEn();
  // The switch case holds two databases at once, as a switch briefly does.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  setUp(() async {
    db = await openTestDatabase();
    VocabularyService.reset();
    service = await VocabularyService.forTesting(db);
  });

  tearDown(() async {
    VocabularyService.reset();
    await db.close();
  });

  /// A list written beneath the service, as a sync pull writes it.
  Future<void> writeList(AppDatabase into, String id, String name) =>
      into.vocabularyDao.importVocabulary(
        VocabulariesCompanion(
          id: Value(id),
          name: Value(name),
          createdAt: Value(DateTime.utc(2026, 1, 1)),
          updatedAt: Value(DateTime.utc(2026, 1, 1)),
        ),
      );

  /// A term written beneath the service, as a pull writes one.
  Future<void> writeItem(
    AppDatabase into,
    String id,
    String vocabularyId,
    String term,
  ) => into.vocabularyDao.importItem(
    VocabularyItemsCompanion(
      id: Value(id),
      vocabularyId: Value(vocabularyId),
      term: Value(term),
      createdAt: Value(DateTime.utc(2026, 1, 1)),
      updatedAt: Value(DateTime.utc(2026, 1, 1)),
    ),
  );

  /// A list made through the service, as the editor makes one; its id.
  Future<String> createList(
    WidgetTester tester,
    String name, {
    List<String> terms = const [],
    bool isEnabled = true,
    bool byNameOnly = false,
  }) async {
    final created = await tester.runAsync(
      () => service.createVocabulary(
        name: name,
        terms: terms,
        isEnabled: isEnabled,
        byNameOnly: byNameOnly,
      ),
    );
    return created!.id;
  }

  /// Three lists, "A" over "B" over "C".
  Future<List<String>> threeLists(WidgetTester tester) async => [
    await createList(tester, 'A', terms: ['a1']),
    await createList(tester, 'B', terms: ['b1']),
    await createList(tester, 'C', terms: ['c1']),
  ];

  List<String> storedOrder() => [for (final v in service.vocabularies) v.id];

  Vocabulary stored(String id) =>
      service.vocabularies.singleWhere((v) => v.id == id);

  Future<void> pumpPage(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    double textScale = 1.0,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const VocabulariesPage(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  SemanticsData dataOf(WidgetTester tester, String id) =>
      tester.getSemantics(byId(id)).getSemanticsData();

  Future<void> openMenu(WidgetTester tester, String id) async {
    await tester.tap(byId(SemanticsIds.vocabularyRowMenu(id)));
    await tester.pumpAndSettle();
  }

  /// Whether the open menu's item labelled [label] can be picked.
  bool itemEnabled(WidgetTester tester, String label) => tester
      .widget<PopupMenuItem<Object?>>(
        find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
        ),
      )
      .enabled;

  /// The editor page on top, opened for [id] — null for a new list.
  void expectEditorFor(WidgetTester tester, String? id) {
    final editor = tester.widget<VocabularyEditorPage>(
      find.byType(VocabularyEditorPage),
    );
    expect(editor.initial?.id, id);
  }

  /// Leaves the editor as its Save or its back would, with [result].
  Future<void> popEditor(WidgetTester tester, [Vocabulary? result]) async {
    Navigator.of(tester.element(find.byType(VocabularyEditorPage))).pop(result);
    await tester.pumpAndSettle();
  }

  testWidgets('a reload beneath the service shows the merged lists', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(find.text('Exercises'), findsNothing);

    await tester.runAsync(() async {
      await writeList(db, 'v1', 'Exercises');
      await service.reload();
    });
    await tester.pumpAndSettle();

    expect(find.text('Exercises'), findsOneWidget);
  });

  /// The merge-created duplicate the phase record §8 accepts: both devices
  /// added the same term and both rows arrived. It must read as one term in
  /// the suggestions and delete whole (A1b review R31); its collapse on the
  /// next save is the editor's.
  testWidgets('a term two live rows hold reads as one through the list and '
      'the suggestions, opens its list and deletes whole', (tester) async {
    await tester.runAsync(() async {
      await writeList(db, 'v1', 'Exercises');
      await writeItem(db, 'i1', 'v1', 'Bench Press');
      await writeItem(db, 'i2', 'v1', 'Bench Press');
      await service.reload();
    });
    await pumpPage(tester);

    // The list counts lines, which is what the editor opens on.
    expect(find.text('Exercises'), findsOneWidget);
    expect(find.text(en.vocabularyTermCount(2)), findsOneWidget);
    // The pills take one candidate per folded term (A1b review R35).
    expect([for (final c in Vocabularies.candidates) c.term], ['Bench Press']);

    await tester.tap(find.text('Exercises'));
    await tester.pumpAndSettle();
    expectEditorFor(tester, 'v1');
    await popEditor(tester);

    // A delete: the surviving row and the tombstone both go.
    await openMenu(tester, 'v1');
    await tester.tap(find.text(en.deleteVocabulary));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.delete));
    await tester.pumpAndSettle();

    expect(find.text('Exercises'), findsNothing);
    expect(
      await tester.runAsync(() => db.vocabularyDao.getAllItems()),
      isEmpty,
    );
    expect(Vocabularies.candidates, isEmpty);
  });

  testWidgets("after a database switch the page shows the new database's "
      'lists and follows its service', (tester) async {
    await tester.runAsync(() async {
      await writeList(db, 'v1', 'Old list');
      await service.reload();
    });
    await pumpPage(tester);
    expect(find.text('Old list'), findsOneWidget);

    final switched = (await tester.runAsync(() => openTestDatabase()))!;
    addTearDown(switched.close);
    await tester.runAsync(() async {
      await writeList(switched, 'v2', 'Switched list');
      VocabularyService.reset();
      await VocabularyService.forTesting(switched);
    });
    await tester.pumpAndSettle();

    expect(find.text('Switched list'), findsOneWidget);
    expect(find.text('Old list'), findsNothing);

    await tester.runAsync(() async {
      await writeList(switched, 'v3', 'Pulled list');
      await (await VocabularyService.getInstance()).reload();
    });
    await tester.pumpAndSettle();

    expect(find.text('Pulled list'), findsOneWidget);
  });

  group('opening and creating', () {
    testWidgets('a tap on the row opens the editor on its list, and the row '
        'shows what the editor saved', (tester) async {
      final id = await createList(tester, 'Exercises', terms: ['Squat']);
      await pumpPage(tester);

      await tester.tap(find.text('Exercises'));
      await tester.pumpAndSettle();
      expectEditorFor(tester, id);

      // The editor's save writes through the service, which fires no
      // change: the page reads the lists again when the editor returns one.
      await tester.runAsync(
        () => service.updateVocabulary(
          id: id,
          name: 'Lifts',
          terms: ['Squat', 'Deadlift'],
          isEnabled: true,
        ),
      );
      await popEditor(tester, stored(id));

      expect(find.text('Lifts'), findsOneWidget);
      expect(find.text(en.vocabularyTermCount(2)), findsOneWidget);
    });

    testWidgets('a short tap on the handle opens nothing', (tester) async {
      final id = await createList(tester, 'Exercises');
      await pumpPage(tester);

      await tester.tap(
        find.descendant(
          of: byId(SemanticsIds.vocabularyRow(id)),
          matching: find.byType(ReorderHandle),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(VocabularyEditorPage), findsNothing);
    });

    testWidgets('the FAB opens the editor on a new list, and the page shows '
        'the list it made', (tester) async {
      await pumpPage(tester);

      await tester.tap(byId(SemanticsIds.vocabulariesAdd));
      await tester.pumpAndSettle();
      expectEditorFor(tester, null);

      final id = await createList(tester, 'Meals', terms: ['Soup']);
      await popEditor(tester, stored(id));

      expect(find.text('Meals'), findsOneWidget);
    });
  });

  group('the caption', () {
    testWidgets('carries the terms, the sections when there are any, Off and '
        'Only by name, joined by the dot', (tester) async {
      await createList(
        tester,
        'Sections',
        terms: [';; Legs', 'Squat', ';; Arms ;; off', 'Curl', 'Dip'],
      );
      await createList(tester, 'Plain', terms: ['One']);
      await createList(tester, 'Off', terms: ['x', 'y'], isEnabled: false);
      await createList(tester, 'People', terms: ['Ana'], byNameOnly: true);
      await createList(
        tester,
        'Both',
        terms: ['z'],
        isEnabled: false,
        byNameOnly: true,
      );
      await createList(tester, 'Empty');
      await pumpPage(tester);

      String join(List<String> parts) =>
          parts.join(AppConstants.captionSeparator);
      for (final caption in [
        join([en.vocabularyTermCount(3), en.vocabularySectionCount(2)]),
        en.vocabularyTermCount(1),
        join([en.vocabularyTermCount(2), en.vocabularyOff]),
        join([en.vocabularyTermCount(1), en.vocabularyByNameOnly]),
        join([
          en.vocabularyTermCount(1),
          en.vocabularyOff,
          en.vocabularyByNameOnly,
        ]),
        en.vocabularyTermCount(0),
      ]) {
        expect(find.text(caption), findsOneWidget, reason: caption);
      }
    });

    testWidgets('an off row dims its glyph and nothing else', (tester) async {
      final on = await createList(tester, 'On');
      final off = await createList(tester, 'Off list', isEnabled: false);
      await pumpPage(tester);

      Finder opacityIn(String id) => find.descendant(
        of: byId(SemanticsIds.vocabularyRow(id)),
        matching: find.byType(Opacity),
      );
      expect(opacityIn(on), findsNothing);
      final dimmed = tester.widget<Opacity>(opacityIn(off));
      expect(dimmed.opacity, FormMetrics.disabledOpacity);
      expect(
        find.descendant(
          of: opacityIn(off),
          matching: find.byIcon(Icons.format_list_bulleted_rounded),
        ),
        findsOneWidget,
      );
    });
  });

  group('the ⋮', () {
    testWidgets('Switch off and Switch on write the switch', (tester) async {
      final id = await createList(tester, 'Exercises', terms: ['Squat']);
      await pumpPage(tester);

      await openMenu(tester, id);
      await tester.tap(find.text(en.vocabularySwitchOff));
      await tester.pumpAndSettle();
      expect(stored(id).isEnabled, isFalse);
      expect(
        find.text(
          [
            en.vocabularyTermCount(1),
            en.vocabularyOff,
          ].join(AppConstants.captionSeparator),
        ),
        findsOneWidget,
      );
      // A list that is off resolves to nothing (must not change 13).
      expect(Vocabularies.candidates, isEmpty);

      await openMenu(tester, id);
      await tester.tap(find.text(en.vocabularySwitchOn));
      await tester.pumpAndSettle();
      expect(stored(id).isEnabled, isTrue);
      expect(find.text(en.vocabularyTermCount(1)), findsOneWidget);
    });

    testWidgets('Only by name is a checked item that writes the flag, inert '
        'while the list is off', (tester) async {
      final id = await createList(tester, 'People', terms: ['Ana']);
      await pumpPage(tester);

      await openMenu(tester, id);
      await tester.tap(find.text(en.vocabularyByNameOnly));
      await tester.pumpAndSettle();
      expect(stored(id).byNameOnly, isTrue);

      final semantics = tester.ensureSemantics();
      await openMenu(tester, id);
      final item = dataOf(tester, SemanticsIds.vocabularyMenuByName);
      expect(item.flagsCollection.isChecked, CheckedState.isTrue);
      await tester.tap(find.text(en.vocabularyByNameOnly).last);
      await tester.pumpAndSettle();
      expect(stored(id).byNameOnly, isFalse);
      semantics.dispose();

      await tester.runAsync(() => service.setEnabled(id, false));
      await tester.runAsync(() => service.reload());
      await tester.pumpAndSettle();
      await openMenu(tester, id);
      expect(itemEnabled(tester, en.vocabularyByNameOnly), isFalse);
    });

    testWidgets('Move up and Move down write the order, disabled at the ends', (
      tester,
    ) async {
      final ids = await threeLists(tester);
      await pumpPage(tester);

      await openMenu(tester, ids[0]);
      expect(itemEnabled(tester, en.vocabularyMoveUp), isFalse);
      expect(itemEnabled(tester, en.vocabularyMoveDown), isTrue);
      await tester.tap(find.text(en.vocabularyMoveDown));
      await tester.pumpAndSettle();
      expect(storedOrder(), [ids[1], ids[0], ids[2]]);

      await openMenu(tester, ids[2]);
      expect(itemEnabled(tester, en.vocabularyMoveUp), isTrue);
      expect(itemEnabled(tester, en.vocabularyMoveDown), isFalse);
      await tester.tap(find.text(en.vocabularyMoveUp));
      await tester.pumpAndSettle();
      expect(storedOrder(), [ids[1], ids[2], ids[0]]);
      expect([
        for (final v in service.vocabularies) v.sortOrder,
      ], orderedEquals([0, 1, 2]));
    });

    testWidgets('Edit opens the editor on the row\'s list', (tester) async {
      final ids = await threeLists(tester);
      await pumpPage(tester);

      await openMenu(tester, ids[1]);
      await tester.tap(find.text(en.edit));
      await tester.pumpAndSettle();

      expectEditorFor(tester, ids[1]);
    });

    testWidgets('lists re-read under an open menu: it moves its own row, and '
        'does nothing for a list that has gone', (tester) async {
      final ids = await threeLists(tester);
      await pumpPage(tester);

      // "C" is the third row when its menu opens; a pull then takes "A"
      // away, and the place the menu opened on is past the end.
      await openMenu(tester, ids[2]);
      await tester.runAsync(() async {
        await service.deleteVocabulary(ids[0]);
        await service.reload();
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.vocabularyMoveUp));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(storedOrder(), [ids[2], ids[1]]);

      await openMenu(tester, ids[1]);
      await tester.runAsync(() async {
        await service.deleteVocabulary(ids[1]);
        await service.reload();
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.edit));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(VocabularyEditorPage), findsNothing);
      expect(storedOrder(), [ids[2]]);
    });

    /// Opens [id]'s menu, lets a pull delete the list under it, then picks
    /// [label]: nothing is written and nothing throws.
    Future<void> pickForGone(
      WidgetTester tester,
      String id,
      String label,
    ) async {
      await openMenu(tester, id);
      await tester.runAsync(() async {
        await service.deleteVocabulary(id);
        await service.reload();
      });
      await tester.pumpAndSettle();
      final before = await tester.runAsync(db.vocabularyDao.getAllVocabularies);

      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        await tester.runAsync(db.vocabularyDao.getAllVocabularies),
        before,
      );
    }

    testWidgets('Switch off and Switch on write nothing for a list a pull '
        'deleted under the open menu', (tester) async {
      final ids = await threeLists(tester);
      await tester.runAsync(() => service.setEnabled(ids[2], false));
      await tester.runAsync(() => service.reload());
      await pumpPage(tester);

      await pickForGone(tester, ids[1], en.vocabularySwitchOff);
      await pickForGone(tester, ids[2], en.vocabularySwitchOn);

      expect(storedOrder(), [ids[0]]);
    });

    testWidgets('Only by name writes nothing for a list a pull deleted under '
        'the open menu', (tester) async {
      final ids = await threeLists(tester);
      await pumpPage(tester);

      await pickForGone(tester, ids[1], en.vocabularyByNameOnly);

      expect(storedOrder(), [ids[0], ids[2]]);
    });

    testWidgets('Delete list asks first: Cancel keeps the list, Delete '
        'removes it', (tester) async {
      final id = await createList(tester, 'Exercises', terms: ['Squat']);
      await pumpPage(tester);

      await openMenu(tester, id);
      await tester.tap(find.text(en.deleteVocabulary));
      await tester.pumpAndSettle();
      expect(
        find.text(en.deleteVocabularyConfirm('Exercises')),
        findsOneWidget,
      );
      await tester.tap(find.text(en.cancel));
      await tester.pumpAndSettle();
      expect(storedOrder(), [id]);

      await openMenu(tester, id);
      await tester.tap(find.text(en.deleteVocabulary));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.delete));
      await tester.pumpAndSettle();

      expect(service.vocabularies, isEmpty);
      expect(find.text(en.vocabularyDeleted), findsOneWidget);
      expect(find.text(en.vocabulariesEmptyTitle), findsOneWidget);
    });
  });

  group('reordering', () {
    testWidgets('the handle drags a row at once and the drop writes the '
        'order', (tester) async {
      final ids = await threeLists(tester);
      await pumpPage(tester);

      final handle = find.descendant(
        of: byId(SemanticsIds.vocabularyRow(ids[0])),
        matching: find.byType(ReorderHandle),
      );
      final from = tester.getCenter(handle);
      final rowHeight = tester
          .getSize(byId(SemanticsIds.vocabularyRow(ids[0])))
          .height;
      final to = from + Offset(0, rowHeight * 1.6);
      final gesture = await tester.startGesture(from);
      await tester.pump(const Duration(milliseconds: 16));
      for (var step = 1; step <= 20; step++) {
        await gesture.moveTo(Offset.lerp(from, to, step / 20)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(storedOrder(), [ids[1], ids[0], ids[2]]);
      expect(
        tester.getTopLeft(find.text('B')).dy,
        lessThan(tester.getTopLeft(find.text('A')).dy),
      );
    });

    testWidgets('a drop into its own slot writes nothing', (tester) async {
      final ids = await threeLists(tester);
      await pumpPage(tester);
      final before = await tester.runAsync(db.vocabularyDao.getAllVocabularies);

      final handle = find.descendant(
        of: byId(SemanticsIds.vocabularyRow(ids[1])),
        matching: find.byType(ReorderHandle),
      );
      final from = tester.getCenter(handle);
      final gesture = await tester.startGesture(from);
      await tester.pump(const Duration(milliseconds: 16));
      for (final dy in [8.0, 16.0, 8.0, 0.0]) {
        await gesture.moveTo(from + Offset(0, dy));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(storedOrder(), ids);
      expect(
        await tester.runAsync(db.vocabularyDao.getAllVocabularies),
        before,
      );
    });

    testWidgets('the row carries Move up and Move down for a screen reader, '
        'absent at its ends', (tester) async {
      final semantics = tester.ensureSemantics();
      final ids = await threeLists(tester);
      await pumpPage(tester);
      final up = CustomSemanticsAction(label: en.vocabularyMoveUp);
      final down = CustomSemanticsAction(label: en.vocabularyMoveDown);
      Set<CustomSemanticsAction> actionsOf(String id) => {
        for (final action in [up, down])
          if (dataOf(tester, SemanticsIds.vocabularyRow(id))
                  .customSemanticsActionIds
                  ?.contains(CustomSemanticsAction.getIdentifier(action)) ??
              false)
            action,
      };

      expect(actionsOf(ids[0]), {down});
      expect(actionsOf(ids[1]), {up, down});
      expect(actionsOf(ids[2]), {up});

      tester.semantics.customAction(
        find.semantics.byPredicate(
          (node) =>
              node.getSemanticsData().identifier ==
              SemanticsIds.vocabularyRow(ids[1]),
        ),
        up,
      );
      await tester.pumpAndSettle();
      expect(storedOrder(), [ids[1], ids[0], ids[2]]);
      semantics.dispose();
    });
  });

  testWidgets('one node per row says the name, the caption and the handle; '
      'the ⋮ is a node of its own', (tester) async {
    final semantics = tester.ensureSemantics();
    final id = await createList(tester, 'Exercises', terms: ['Squat']);
    await pumpPage(tester);

    final row = dataOf(tester, SemanticsIds.vocabularyRow(id));
    expect(
      row.label,
      'Exercises\n${en.vocabularyTermCount(1)}\n'
      '${en.vocabularyReorderList('Exercises')}',
    );
    expect(row.flagsCollection.isButton, isTrue);
    expect(row.hasAction(SemanticsAction.tap), isTrue);

    final menu = dataOf(tester, SemanticsIds.vocabularyRowMenu(id));
    expect(menu.tooltip, en.vocabularyListActions);
    expect(menu.hasAction(SemanticsAction.tap), isTrue);
    expect(
      tester.getSemantics(byId(SemanticsIds.vocabularyRowMenu(id))).id,
      isNot(tester.getSemantics(byId(SemanticsIds.vocabularyRow(id))).id),
    );
    semantics.dispose();
  });

  testWidgets('no list: the glyph, the title and the line, and the FAB', (
    tester,
  ) async {
    await pumpPage(tester);

    expect(find.text(en.vocabulariesEmptyTitle), findsOneWidget);
    expect(find.text(en.vocabulariesEmpty), findsOneWidget);
    expect(find.byIcon(Icons.format_list_bulleted_rounded), findsOneWidget);
    expect(byId(SemanticsIds.vocabulariesAdd), findsOneWidget);
    expect(byId(SemanticsIds.vocabulariesList), findsNothing);
  });

  testWidgets('German at 2.0 on a 360 × 780 phone: no overflow, and the '
      'caption wraps whole', (tester) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(360 * 3, 780 * 3);
    addTearDown(tester.view.reset);
    final de = AppLocalizationsDe();
    await createList(
      tester,
      'Exercises',
      terms: [';; Beine', 'Kniebeuge', ';; Arme', 'Curl', ';; Rumpf', 'Plank'],
    );
    await createList(tester, 'Meals', terms: ['Suppe'], isEnabled: false);
    await createList(tester, 'People', terms: ['Ana'], byNameOnly: true);
    await pumpPage(tester, locale: const Locale('de'), textScale: 2.0);

    expect(tester.takeException(), isNull);
    final caption = [
      de.vocabularyTermCount(1),
      de.vocabularyByNameOnly,
    ].join(AppConstants.captionSeparator);
    final paragraph = tester.renderObject<RenderParagraph>(find.text(caption));
    expect(paragraph.didExceedMaxLines, isFalse);
    // Wider than its column at 2.0, so it takes a second line rather than
    // an ellipsis.
    final lineHeight = paragraph.getFullHeightForCaret(
      const TextPosition(offset: 0),
    );
    expect(paragraph.size.height, greaterThan(lineHeight * 1.5));
    expect(find.text(de.vocabulariesEmptyTitle), findsNothing);
  });

  testWidgets('German at 2.0 on a 360 × 780 phone: the empty state fits', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(360 * 3, 780 * 3);
    addTearDown(tester.view.reset);
    final de = AppLocalizationsDe();
    await pumpPage(tester, locale: const Locale('de'), textScale: 2.0);

    expect(tester.takeException(), isNull);
    expect(find.text(de.vocabulariesEmptyTitle), findsOneWidget);
  });
}
