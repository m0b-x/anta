import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/controllers/vocabulary_draft_controller.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/widgets/vocabulary_term_sheet.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/layout_errors.dart';

class _Outcome {
  VocabularyTermEdit? result;
  bool returned = false;
}

/// The list editor's term sheet (record §10.2 A, "Term sheet"): Done hands
/// back the edit, every other way out `null`; a blank or duplicate term
/// holds Done in place; Delete hands back the deletion; the Section row
/// moves the term.
void main() {
  final l10n = AppLocalizationsEn();

  late VocabularyDraftController draft;

  setUp(() {
    draft = VocabularyDraftController(
      name: 'Exercises',
      lines: const [
        'Warm-up',
        ';; Legs',
        'Squat ;; sq',
        'Lunge',
        ';; Push',
        'Dip',
      ],
    );
  });

  tearDown(() => draft.dispose());

  int keyOf(String raw) =>
      draft.entries.firstWhere((entry) => entry.raw == raw).key;

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  Future<_Outcome> openSheet(
    WidgetTester tester,
    String raw, {
    Size size = const Size(412, 915),
    Locale locale = const Locale('en'),
    double textScale = 1.0,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    final outcome = _Outcome();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                outcome.result = await VocabularyTermSheet.show(
                  context,
                  draft: draft,
                  termKey: keyOf(raw),
                );
                outcome.returned = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return outcome;
  }

  Finder field(String id) => find.descendant(
    of: byId(id),
    matching: find.byType(TextField),
    matchRoot: true,
  );

  bool doneEnabled(WidgetTester tester) =>
      tester
          .widget<TextButton>(
            find.descendant(
              of: byId(SemanticsIds.vocabularyTermDone),
              matching: find.byType(TextButton),
              matchRoot: true,
            ),
          )
          .onPressed !=
      null;

  Finder sectionShows(String value) => find.descendant(
    of: byId(SemanticsIds.vocabularyTermSection),
    matching: find.text(value),
  );

  Future<void> tapDone(WidgetTester tester) async {
    await tester.tap(byId(SemanticsIds.vocabularyTermDone));
    await tester.pumpAndSettle();
  }

  testWidgets('it opens on the term, its keywords and its section', (
    tester,
  ) async {
    await openSheet(tester, 'Squat ;; sq');

    expect(find.text(l10n.vocabularyEditTerm), findsOneWidget);
    expect(
      tester
          .widget<TextField>(field(SemanticsIds.vocabularyTermText))
          .controller!
          .text,
      'Squat',
    );
    expect(
      tester
          .widget<TextField>(field(SemanticsIds.vocabularyTermKeywords))
          .controller!
          .text,
      'sq',
    );
    expect(sectionShows('Legs'), findsOneWidget);
    expect(doneEnabled(tester), isTrue);
  });

  testWidgets('Done returns the edit', (tester) async {
    final outcome = await openSheet(tester, 'Squat ;; sq');

    await tester.enterText(
      field(SemanticsIds.vocabularyTermText),
      'Back Squat',
    );
    await tester.enterText(
      field(SemanticsIds.vocabularyTermKeywords),
      'sq, low bar',
    );
    await tester.pump();
    await tapDone(tester);

    expect(outcome.returned, isTrue);
    expect(
      outcome.result,
      VocabularyTermEdit(
        text: 'Back Squat',
        keywords: const ['sq, low bar'],
        sectionKey: keyOf(';; Legs'),
      ),
    );
  });

  for (final (way, leave) in <(String, Future<void> Function(WidgetTester))>[
    (
      'cancel',
      (tester) async {
        await tester.tap(byId(SemanticsIds.vocabularyTermCancel));
      },
    ),
    ('the barrier', (tester) async => tester.tapAt(const Offset(10, 10))),
    (
      'system back',
      (tester) async {
        await tester.binding.handlePopRoute();
      },
    ),
  ]) {
    testWidgets('$way returns null', (tester) async {
      final outcome = await openSheet(tester, 'Lunge');
      await tester.enterText(field(SemanticsIds.vocabularyTermText), 'Lunges');

      await leave(tester);
      await tester.pumpAndSettle();

      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
    });
  }

  testWidgets('a blank term or a duplicate holds Done in place, the '
      'duplicate with its caption', (tester) async {
    await openSheet(tester, 'Lunge');
    final text = field(SemanticsIds.vocabularyTermText);

    await tester.enterText(text, '   ');
    await tester.pump();
    expect(doneEnabled(tester), isFalse);
    expect(byId(SemanticsIds.vocabularyTermDone), findsOneWidget);

    await tester.enterText(text, ';; Arms');
    await tester.pump();
    expect(doneEnabled(tester), isFalse);

    await tester.enterText(text, 'dip');
    await tester.pump();
    expect(doneEnabled(tester), isFalse);
    expect(find.text(l10n.vocabularyTermExists), findsOneWidget);

    await tester.enterText(text, 'Dips');
    await tester.pump();
    expect(doneEnabled(tester), isTrue);
    expect(find.text(l10n.vocabularyTermExists), findsNothing);
  });

  testWidgets('a row whose term another stored line shares closes and moves, '
      'and says nothing while its line is its own', (tester) async {
    draft.dispose();
    draft = VocabularyDraftController(
      lines: const ['Squat', 'Squat ;; sq', ';; Legs'],
    );
    final outcome = await openSheet(tester, 'Squat ;; sq');

    expect(doneEnabled(tester), isTrue);
    expect(find.text(l10n.vocabularyTermExists), findsNothing);

    await tester.enterText(
      field(SemanticsIds.vocabularyTermKeywords),
      'sq, deep',
    );
    await tester.pump();
    expect(doneEnabled(tester), isFalse);
    expect(find.text(l10n.vocabularyTermExists), findsOneWidget);

    await tester.enterText(field(SemanticsIds.vocabularyTermKeywords), 'sq');
    await tester.tap(byId(SemanticsIds.vocabularyTermSection));
    await tester.pumpAndSettle();
    await tester.tap(byId(SemanticsIds.vocabularyTermSectionChoice(0)));
    await tester.pumpAndSettle();
    await tapDone(tester);

    expect(outcome.result!.sectionKey, keyOf(';; Legs'));
    final edit = outcome.result!;
    expect(
      draft.editTerm(
        keyOf('Squat ;; sq'),
        text: edit.text,
        keywords: edit.keywords,
        sectionKey: edit.sectionKey,
      ),
      isTrue,
    );
    expect(draft.linesForSave(), ['Squat', ';; Legs', 'Squat ;; sq']);
  });

  testWidgets('Delete returns the deletion', (tester) async {
    final outcome = await openSheet(tester, 'Lunge');

    await tester.tap(byId(SemanticsIds.vocabularyTermDelete));
    await tester.pumpAndSettle();

    expect(outcome.result, const VocabularyTermEdit.deleted());
    expect(outcome.result!.isDeleted, isTrue);
  });

  testWidgets('the Section row moves the term, to a heading or to none', (
    tester,
  ) async {
    final outcome = await openSheet(tester, 'Lunge');

    await tester.tap(byId(SemanticsIds.vocabularyTermSection));
    await tester.pumpAndSettle();
    expect(byId(SemanticsIds.vocabularyTermSectionNone), findsOneWidget);
    expect(byId(SemanticsIds.vocabularyTermSectionChoice(0)), findsOneWidget);
    await tester.tap(byId(SemanticsIds.vocabularyTermSectionChoice(1)));
    await tester.pumpAndSettle();
    expect(sectionShows('Push'), findsOneWidget);

    await tester.tap(byId(SemanticsIds.vocabularyTermSection));
    await tester.pumpAndSettle();
    await tester.tap(byId(SemanticsIds.vocabularyTermSectionNone));
    await tester.pumpAndSettle();
    await tapDone(tester);

    expect(outcome.result!.sectionKey, isNull);
    draft.editTerm(
      keyOf('Lunge'),
      text: outcome.result!.text,
      keywords: outcome.result!.keywords,
      sectionKey: outcome.result!.sectionKey,
    );
    expect(draft.linesForSave().take(2), ['Warm-up', 'Lunge']);
  });

  testWidgets('the Section row drops focus before its menu opens, and the '
      'menu\'s answer raises no keyboard', (tester) async {
    await openSheet(tester, 'Lunge');
    final keywords = field(SemanticsIds.vocabularyTermKeywords);
    FocusNode focusOf() => tester
        .widget<EditableText>(
          find.descendant(of: keywords, matching: find.byType(EditableText)),
        )
        .focusNode;
    await tester.tap(keywords);
    await tester.pumpAndSettle();
    expect(focusOf().hasFocus, isTrue);

    await tester.tap(byId(SemanticsIds.vocabularyTermSection));
    await tester.pumpAndSettle();
    expect(byId(SemanticsIds.vocabularyTermSectionNone), findsOneWidget);
    expect(focusOf().hasFocus, isFalse);

    await tester.tap(byId(SemanticsIds.vocabularyTermSectionChoice(1)));
    await tester.pumpAndSettle();
    expect(focusOf().hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('a stored term past the cap is shown whole and survives an '
      'edit', (tester) async {
    final long = 'L' * 150;
    draft.dispose();
    draft = VocabularyDraftController(lines: [long]);
    final outcome = await openSheet(tester, long);
    final text = field(SemanticsIds.vocabularyTermText);

    expect(tester.widget<TextField>(text).controller!.text, long);
    await tester.enterText(text, '${long}x');
    await tester.pump();
    expect(tester.widget<TextField>(text).controller!.text, long);
    await tester.enterText(text, 'M${long.substring(1)}');
    await tapDone(tester);

    expect(outcome.result!.text, 'M${long.substring(1)}');
  });

  group('large text', () {
    setUpAll(loadGoldenFonts);

    testWidgets('de 2.0 on 360 × 780 fits with no exception', (tester) async {
      final errors = await layoutErrorsDuring(
        () => openSheet(
          tester,
          'Squat ;; sq',
          size: const Size(360, 780),
          locale: const Locale('de'),
          textScale: 2.0,
        ),
      );

      expect(errors.map((e) => e.exceptionAsString()), isEmpty);
      expect(tester.takeException(), isNull);
      expect(byId(SemanticsIds.vocabularyTermDone), findsOneWidget);
    });

    // On a phone the German title read "Begriff bearbeit…" beside ✕ and
    // Done (device pass, 2026-12-06): an ellipsis is no layout error, so the
    // test above never saw it.
    for (final locale in const [Locale('de'), Locale('ro')]) {
      testWidgets('${locale.languageCode} 2.0 on 360 × 780 shows the title '
          'whole', (tester) async {
        await openSheet(
          tester,
          'Squat ;; sq',
          size: const Size(360, 780),
          locale: locale,
          textScale: 2.0,
        );

        final title = tester.renderObject<RenderParagraph>(
          find.text(lookupAppLocalizations(locale).vocabularyEditTerm),
        );
        expect(title.didExceedMaxLines, isFalse);
        expect(byId(SemanticsIds.vocabularyTermDone), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
