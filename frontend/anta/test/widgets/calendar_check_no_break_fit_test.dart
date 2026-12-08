import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar_checks/calendar_check_detail_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_ro.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/widgets/calendar_check_detail_body.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/calendar_check_period_robot.dart';

/// Decision EA of the checks record: a run the labels bind with no-break
/// spaces that is wider than its line gets its breaks back where it is
/// drawn, so no line of a check's words ends inside one. Real fonts, at the
/// cells the look review's sweep found broken on 360 × 780.
void main() {
  final de = AppLocalizationsDe();
  final ro = AppLocalizationsRo();

  final today = DateTime.utc(2026, 12, 9); // a Wednesday
  final weekStart = DateTime.utc(2026, 12, 7);
  final weekEnd = DateTime.utc(2026, 12, 13);
  const surface = Size(360, 780);
  const gym = CalendarCategory(
    id: 'gym',
    name: 'Gym',
    colorValue: 0xFF3366CC,
    iconKey: 'fitness_center',
    sortOrder: 0,
    isBuiltIn: false,
  );

  // The sweep's German sentences: "mindestens 150 Min.", "mindestens
  // 2,5 Std.", "höchstens 1 verpasst", "mindestens 3 Mal".
  const rules = [
    CheckRule(categoryIds: {'gym'}, measure: CheckMeasure.minutes, target: 150),
    CheckRule(categoryIds: {'gym'}, measure: CheckMeasure.hours, target: 2.5),
    CheckRule(
      categoryIds: {'gym'},
      measure: CheckMeasure.missed,
      comparison: CheckComparison.atMost,
      target: 1,
    ),
    CheckRule(categoryIds: {'gym'}, target: 3),
  ];

  setUpAll(() async {
    await initializeDateFormatting();
    await loadGoldenFonts();
  });

  setUp(() => CalendarCategories.updateCache(const [gym]));

  CheckLabels labelsOf(AppLocalizations l10n) =>
      CheckLabels(l10n, categories: const [gym]);

  final check = CalendarCheck(
    id: 'c',
    rules: rules,
    createdAt: DateTime.utc(2026),
  );

  CheckRuleResult result(CheckRule rule) => CheckRuleResult(
    rule: rule,
    value: 1,
    target: rule.target,
    state: CheckRuleState.open,
  );

  final now = CheckPeriodResult(
    start: weekStart,
    end: weekEnd,
    state: CheckPeriodState.open,
    running: true,
    rules: [for (final rule in rules) result(rule)],
    fraction: 0.2,
  );

  CheckDetailShown shown({CheckHistoryYear? year}) => CheckDetailShown(
    check: check,
    kind: TargetPeriod.week,
    today: today,
    appearance: const CalendarAppearance(),
    hapticFeedback: false,
    categoriesRevision: 0,
    now: now,
    since: DateTime.utc(2026, 3, 2),
    streak: 4,
    bestStreak: 11,
    kept: 4,
    decided: 5,
    shareKept: 0.8,
    complete: year != null,
    allYears: year == null ? const [] : [year.year],
    yearShown: year?.year,
    year: year,
  );

  /// The body alone on a page, as the page lays it out.
  Future<void> pumpBody(
    WidgetTester tester,
    CheckDetailState state, {
    required Locale locale,
    required double scale,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = surface;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: CalendarCheckDetailBody(
              state: state,
              labels: labelsOf(AppLocalizations.of(context)!),
              bottomClearance: 0,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  String plain(String text) => text.replaceAll(' ', ' ');

  /// The paragraph inside [row] that draws [words], whatever binds it keeps.
  RenderParagraph paragraphOf(WidgetTester tester, Finder row, String words) =>
      tester.renderObject<RenderParagraph>(
        find.descendant(
          of: row,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Text && w.data != null && plain(w.data!) == plain(words),
          ),
        ),
      );

  final wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);

  /// Fails on a line of [paragraph] that ends between two letters or
  /// digits — a word or a figure split where the paragraph had no break to
  /// take — and, with [wraps], on a paragraph of one line, which could not
  /// have shown the fault.
  void expectWholeWords(
    RenderParagraph paragraph,
    String reason, {
    bool wraps = true,
  }) {
    final text = paragraph.text.toPlainText();
    double? lastTop;
    var lines = 1;
    for (var i = 0; i < text.length; i++) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: i, extentOffset: i + 1),
      );
      if (boxes.isEmpty) continue;
      final top = boxes.first.top;
      if (lastTop != null && top > lastTop + 1) {
        lines++;
        expect(
          wordChar.hasMatch(text[i - 1]) && wordChar.hasMatch(text[i]),
          isFalse,
          reason:
              '$reason: "${plain(text.substring(0, i))}|'
              '${plain(text.substring(i))}"',
        );
      }
      lastTop = top;
    }
    if (wraps) expect(lines, greaterThan(1), reason: '$reason wraps');
  }

  group('a check\'s page', () {
    for (final scale in const [2.0, 1.6]) {
      testWidgets('German at $scale: every rule label breaks between words', (
        tester,
      ) async {
        await pumpBody(
          tester,
          shown(),
          locale: const Locale('de'),
          scale: scale,
        );
        expect(tester.takeException(), isNull);
        for (var i = 0; i < rules.length; i++) {
          final sentence = labelsOf(de).sentence(rules[i]);
          expectWholeWords(
            paragraphOf(
              tester,
              find.bySemanticsIdentifier(SemanticsIds.checkDetailRule(i)),
              sentence,
            ),
            plain(sentence),
          );
        }
      });

      testWidgets('Romanian at $scale: the Kept value breaks between words', (
        tester,
      ) async {
        await pumpBody(
          tester,
          shown(),
          locale: const Locale('ro'),
          scale: scale,
        );
        final kept = find.bySemanticsIdentifier(SemanticsIds.checkDetailKept);
        await tester.scrollUntilVisible(
          kept,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
        final value = labelsOf(ro).keptValue(
          kept: 4,
          decided: 5,
          share: 0.8,
          period: TargetPeriod.week,
          open: true,
        );
        // Whole before the fix as well (the sweep's So far hit is the
        // strip's label): two lines at 2.0, one at 1.6.
        expectWholeWords(
          paragraphOf(tester, kept, value),
          plain(value),
          wraps: scale == 2.0,
        );
      });

      testWidgets('Romanian at $scale: the year strip label breaks between '
          'words', (tester) async {
        final year = CheckHistoryYear(
          year: 2026,
          periods: [now],
          kept: 4,
          missed: 1,
          excused: 0,
        );
        await pumpBody(
          tester,
          shown(year: year),
          locale: const Locale('ro'),
          scale: scale,
        );
        final strip = find.bySemanticsIdentifier(SemanticsIds.checkDetailStrip);
        await tester.scrollUntilVisible(
          strip,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
        final label = labelsOf(ro).yearStripLabel(year, TargetPeriod.week);
        expectWholeWords(paragraphOf(tester, strip, label), plain(label));
      });
    }
  });

  group('the period sheet', () {
    late CheckPeriodStates states;

    setUp(() => states = CheckPeriodStates());

    tearDown(() => states.close());

    for (final scale in const [2.0, 1.6]) {
      testWidgets('German at $scale: every rule label breaks between words', (
        tester,
      ) async {
        final evidence = CheckEvidence(
          period: now,
          rules: [
            for (final r in now.rules)
              CheckRuleEvidence(result: r, rows: const []),
          ],
        );
        states.set(
          CheckDetailShown(
            check: check,
            kind: TargetPeriod.week,
            today: today,
            appearance: const CalendarAppearance(),
            hapticFeedback: false,
            categoriesRevision: 0,
            evidence: evidence,
            evidenceFor: now.start,
          ),
        );
        final robot = CheckPeriodRobot(tester);
        await robot.show(
          states: states,
          period: now,
          locale: const Locale('de'),
          textScale: scale,
          surface: surface,
        );
        expect(tester.takeException(), isNull);
        for (var i = 0; i < rules.length; i++) {
          final row = robot.byId(SemanticsIds.checkPeriodRule(i));
          await tester.ensureVisible(row);
          await tester.pumpAndSettle();
          final sentence = labelsOf(de).sentence(rules[i]);
          expectWholeWords(paragraphOf(tester, row, sentence), plain(sentence));
        }
      });
    }
  });
}
