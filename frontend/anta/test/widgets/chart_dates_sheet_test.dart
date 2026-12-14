import 'dart:async';
import 'dart:ui' show CheckedState;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/utils/note_chart_date_format.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/chart_dates_robot.dart';
import 'support/layout_errors.dart';
import 'support/text_cuts.dart';

Map<String, int> _counts(int count, {int first = -1}) => {
  for (var i = 0; i < NoteChartDateFormat.premade.length; i++)
    NoteChartDateFormat.premade[i]: i == 0 && first >= 0 ? first : count,
};

/// A chart's Dates sheet (`docs/note-charts-specs/dates.md` §3, §7): the
/// choice Done hands back, the stored choice it opens on, what holds Done,
/// rows and a slot of one height in every state, and the field kept above
/// the keyboard with the letters' help under it.
void main() {
  final premade = NoteChartDateFormat.premade;
  String premadeId(int i) => SemanticsIds.chartDatesPremade(i);

  group('Done hands back the choice', () {
    testWidgets('Any date is (dates: null)', (tester) async {
      final robot = ChartDatesRobot(tester);
      final outcome = await robot.show(dates: 'dd.MM.yyyy');
      await robot.tap(SemanticsIds.chartDatesAny);
      await robot.done();
      expect(outcome.returned, isTrue);
      expect(outcome.result, (dates: null));
    });

    testWidgets('a premade format is its string', (tester) async {
      final robot = ChartDatesRobot(tester);
      for (var i = 0; i < premade.length; i++) {
        final outcome = await robot.show();
        await robot.tap(premadeId(i));
        await robot.done();
        expect(outcome.result, (dates: premade[i]), reason: premade[i]);
      }
    });

    testWidgets('Custom is the text, trimmed', (tester) async {
      final robot = ChartDatesRobot(tester);
      final outcome = await robot.show();
      await robot.tap(SemanticsIds.chartDatesCustom);
      await robot.type('  dd-MM-yyyy ');
      await robot.done();
      expect(outcome.result, (dates: 'dd-MM-yyyy'));
    });

    testWidgets('an unchanged choice is handed back as it was', (tester) async {
      final robot = ChartDatesRobot(tester);
      final outcome = await robot.show(dates: 'd-M-yyyy');
      expect(robot.doneEnabled, isTrue);
      await robot.done();
      expect(outcome.result, (dates: 'd-M-yyyy'));
    });
  });

  group('a cancel is null', () {
    for (final (how, leave)
        in <(String, Future<void> Function(WidgetTester, ChartDatesRobot))>[
          ('✕', (tester, robot) => robot.close()),
          (
            'the barrier',
            (tester, robot) async {
              await tester.tapAt(const Offset(10, 10));
              await tester.pumpAndSettle();
            },
          ),
          (
            'back',
            (tester, robot) async {
              await tester.binding.handlePopRoute();
              await tester.pumpAndSettle();
            },
          ),
        ]) {
      testWidgets(how, (tester) async {
        final robot = ChartDatesRobot(tester);
        final outcome = await robot.show();
        await robot.tap(premadeId(2));
        await leave(tester, robot);
        expect(robot.isOpen, isFalse);
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull);
      });
    }
  });

  group('it opens on the stored choice (L43)', () {
    testWidgets('null is Any date, a premade string its row, anything else '
        'Custom holding it', (tester) async {
      final robot = ChartDatesRobot(tester);
      await robot.show();
      expect(robot.checkedIds, [SemanticsIds.chartDatesAny]);
      expect(robot.customText, '');
      for (var i = 0; i < premade.length; i++) {
        await robot.show(dates: premade[i]);
        expect(robot.checkedIds, [premadeId(i)], reason: premade[i]);
        expect(robot.customText, '');
      }
      await robot.show(dates: 'yyyy/M/d');
      expect(robot.checkedIds, [SemanticsIds.chartDatesCustom]);
      expect(robot.customText, 'yyyy/M/d');
    });

    testWidgets('a stored format past the cap is not cut and shows its '
        'problem', (tester) async {
      final robot = ChartDatesRobot(tester);
      const long = 'dd.MM.yyyy · - · - · - · -';
      expect(long.length, greaterThan(24));
      await robot.show(dates: long);
      expect(robot.checkedIds, [SemanticsIds.chartDatesCustom]);
      expect(robot.customText, long);
      expect(robot.example.text, 'At most 24 characters');
      expect(robot.example.error, isTrue);
      expect(robot.doneEnabled, isFalse);
    });
  });

  testWidgets('Custom\'s text survives a switch away and back', (tester) async {
    final robot = ChartDatesRobot(tester);
    final outcome = await robot.show();
    await robot.tap(SemanticsIds.chartDatesCustom);
    await robot.type('dd-MM-yyyy');
    await robot.tap(premadeId(0));
    expect(robot.checkedIds, [premadeId(0)]);
    expect(robot.customText, 'dd-MM-yyyy');
    await robot.tap(SemanticsIds.chartDatesCustom);
    expect(robot.customText, 'dd-MM-yyyy');
    await robot.done();
    expect(outcome.result, (dates: 'dd-MM-yyyy'));
  });

  group('what holds Done', () {
    const problems = {
      '': 'No format yet',
      'ddd.MM.yyyy': 'Use only the letters d, M and y',
      'MM.yyyy': 'No day: add d or dd',
      'dd.yyyy': 'No month: add M, MM, MMM or MMMM',
      'dd.MM': 'No year: add yy or yyyy',
      'dd.MM.yyyy.dd': 'A part is written twice',
      'ddMMyyyy': 'Put a mark between two numbers, like dd.MM',
    };

    testWidgets('an empty custom and each problem hold Done and say why, '
        'red only while Custom is chosen', (tester) async {
      final robot = ChartDatesRobot(tester);
      await robot.show();
      await robot.tap(SemanticsIds.chartDatesCustom);
      for (final MapEntry(key: format, value: sentence) in problems.entries) {
        await robot.type(format);
        expect(robot.doneEnabled, isFalse, reason: format);
        expect(robot.example.text, sentence);
        expect(robot.example.error, format.isNotEmpty, reason: format);
      }
      await robot.tap(premadeId(0));
      expect(robot.doneEnabled, isTrue);
      expect(robot.example.text, problems['ddMMyyyy']);
      expect(robot.example.error, isFalse);
    });

    testWidgets('a problem is a live region, so it is said as it changes', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final robot = ChartDatesRobot(tester);
      await robot.show(dates: 'ddMMyyyy');
      // The last: the slot's sizing twin stands under the line shown.
      final problem = find
          .descendant(
            of: robot.byId(SemanticsIds.chartDatesCustomExample),
            matching: find.text(problems['ddMMyyyy']!),
          )
          .last;
      expect(
        tester
            .getSemantics(problem)
            .getSemanticsData()
            .flagsCollection
            .isLiveRegion,
        isTrue,
      );
      handle.dispose();
    });

    testWidgets('a format that reads shows what it writes', (tester) async {
      final robot = ChartDatesRobot(tester);
      await robot.show();
      await robot.type('dd-MM-yyyy');
      expect(robot.example.text, 'Like 14-12-2026');
      expect(robot.example.error, isFalse);
      expect(robot.doneEnabled, isTrue);
    });

    testWidgets('the example slot stands still across valid, empty and '
        'every problem', (tester) async {
      final robot = ChartDatesRobot(tester);
      await robot.show();
      await robot.tap(SemanticsIds.chartDatesCustom);
      await robot.type('dd-MM-yyyy');
      final slot = robot.exampleRect;
      final help = robot.helpRect;
      for (final format in problems.keys) {
        await robot.type(format);
        expect(robot.exampleRect, slot, reason: format);
        expect(robot.helpRect, help, reason: format);
      }
    });
  });

  testWidgets('focusing the field chooses Custom, and a tap on Custom '
      'focuses the field', (tester) async {
    final robot = ChartDatesRobot(tester);
    await robot.show();
    await robot.focusField();
    expect(robot.checkedIds, [SemanticsIds.chartDatesCustom]);

    await robot.tap(premadeId(1));
    expect(robot.fieldFocused, isFalse);
    expect(robot.checkedIds, [premadeId(1)]);

    await robot.tap(SemanticsIds.chartDatesCustom);
    expect(robot.fieldFocused, isTrue);
    expect(robot.checkedIds, [SemanticsIds.chartDatesCustom]);
  });

  group('the examples (BY, L42)', () {
    testWidgets('are written on 14 December, in the sheet\'s order', (
      tester,
    ) async {
      final robot = ChartDatesRobot(tester);
      await robot.show();
      expect(
        [for (var i = 0; i < premade.length; i++) robot.labelOf(premadeId(i))],
        [
          '14.12.2026',
          '14.12.26',
          '14/12/2026',
          '12/14/2026',
          '2026-12-14',
          '14 December 2026',
          'December 14, 2026',
        ],
      );
    });

    testWidgets('on 3 December the day is 30 November', (tester) async {
      final robot = ChartDatesRobot(tester);
      await robot.show(today: DateTime(2026, 12, 3));
      expect(robot.labelOf(premadeId(0)), '30.11.2026');
      expect(robot.labelOf(premadeId(6)), 'November 30, 2026');
    });

    testWidgets('German and Romanian name the month', (tester) async {
      final robot = ChartDatesRobot(tester);
      await robot.show(locale: const Locale('de'));
      expect(robot.labelOf(premadeId(5)), '14 Dezember 2026');
      await robot.show(locale: const Locale('ro'));
      expect(robot.labelOf(premadeId(5)), '14 decembrie 2026');
    });
  });

  group('the counts (L32, L36)', () {
    testWidgets('say what was found, and nothing sorts or marks a row', (
      tester,
    ) async {
      final robot = ChartDatesRobot(tester);
      await robot.show(counts: Future.value(_counts(0, first: 38)));
      expect(robot.captionOf(premadeId(0)), '38 dates found');
      expect(robot.captionOf(premadeId(1)), 'None found');
      expect(robot.checkedIds, [SemanticsIds.chartDatesAny]);
      expect(robot.labelOf(premadeId(0)), '14.12.2026');
    });

    for (final (name, locale, scale) in [
      ('at 1.0', const Locale('en'), 1.0),
      ('in German at 2.0', const Locale('de'), 2.0),
    ]) {
      testWidgets('every option stands still while counting, with no notes, '
          'after a failure, at zero and at 38, $name', (tester) async {
        final robot = ChartDatesRobot(tester);
        final failing = Completer<Map<String, int>>();
        final states = <String, Future<Map<String, int>>? Function()>{
          'counting': () => Completer<Map<String, int>>().future,
          'no notes': () => null,
          'failed': () => failing.future,
          'zero': () => Future.value(_counts(0)),
          '38': () => Future.value(_counts(38)),
        };
        Map<String, Rect>? first;
        for (final MapEntry(key: state, value: counts) in states.entries) {
          await robot.show(counts: counts(), locale: locale, textScale: scale);
          if (state == 'failed') {
            failing.completeError(StateError('no database'));
            await tester.pumpAndSettle();
            expect(robot.captionOf(premadeId(0)), isNot('Counting…'));
          }
          final rects = {
            for (final id in ChartDatesRobot.optionIds) id: robot.rectOf(id),
          };
          first ??= rects;
          expect(rects, first, reason: state);
        }
      });
    }

    testWidgets('a count that lands after the sheet closed throws nothing', (
      tester,
    ) async {
      final robot = ChartDatesRobot(tester);
      final late = Completer<Map<String, int>>();
      await robot.show(counts: late.future);
      expect(robot.captionOf(premadeId(0)), 'Counting…');
      await robot.close();
      late.complete(_counts(3));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final failing = Completer<Map<String, int>>();
      await robot.show(counts: failing.future);
      await robot.close();
      failing.completeError(StateError('gone'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failure reads Not counted; no notes, No notes yet', (
      tester,
    ) async {
      final robot = ChartDatesRobot(tester);
      final failing = Completer<Map<String, int>>();
      await robot.show(counts: failing.future);
      failing.completeError(StateError('no database'));
      await tester.pumpAndSettle();
      expect(robot.captionOf(premadeId(0)), 'Not counted');
      await robot.show();
      expect(robot.captionOf(premadeId(0)), 'No notes yet');
    });

    testWidgets('a count that fails before the sheet is built reaches no '
        'zone and reads Not counted', (tester) async {
      final robot = ChartDatesRobot(tester);
      await robot.show(
        countAtTap: () =>
            Future<Map<String, int>>(() => throw StateError('fast fail')),
      );
      expect(tester.takeException(), isNull);
      for (var i = 0; i < premade.length; i++) {
        expect(robot.captionOf(premadeId(i)), 'Not counted');
      }
    });
  });

  testWidgets('with a 300 dp keyboard the field and the help line stand '
      'above it, and the keyboard going down moves nothing back wrong', (
    tester,
  ) async {
    final robot = ChartDatesRobot(tester);
    await robot.show(dates: 'ddMMyyyy');
    await robot.focusField();
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    const keyboardTop = 780.0 - 300;
    final field = robot.rectOf(SemanticsIds.chartDatesCustomField);
    final header = robot.rectOf(SemanticsIds.chartDatesDone);
    expect(robot.helpRect.bottom, lessThanOrEqualTo(keyboardTop));
    expect(field.top, greaterThanOrEqualTo(header.bottom));
    expect(robot.example.error, isTrue);
    expect(robot.doneEnabled, isFalse);

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      robot.rectOf(SemanticsIds.chartDatesCustomField).height,
      field.height,
    );
  });

  testWidgets('the options are checked or not in one mutually exclusive '
      'group', (tester) async {
    final handle = tester.ensureSemantics();
    final robot = ChartDatesRobot(tester);
    await robot.show(
      dates: premade[0],
      counts: Future.value(_counts(0, first: 38)),
    );
    for (final id in ChartDatesRobot.optionIds) {
      final data = robot.semanticsOf(id);
      expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(
        data.flagsCollection.isChecked,
        id == premadeId(0) ? CheckedState.isTrue : CheckedState.isFalse,
        reason: id,
      );
    }
    expect(robot.semanticsOf(premadeId(0)).label, contains('14.12.2026'));
    expect(robot.semanticsOf(premadeId(0)).label, contains('38 dates found'));
    handle.dispose();
  });

  // Last in the file: the real fonts stay loaded for every test after them.
  group('real fonts', () {
    setUpAll(loadGoldenFonts);

    for (final (locale, surface) in const [
      (Locale('de'), Size(360, 780)),
      (Locale('ro'), Size(360, 780)),
      (Locale('de'), Size(412, 915)),
    ]) {
      testWidgets('${locale.languageCode} at 2.0 on ${surface.width.round()} '
          '× ${surface.height.round()}: nothing overflows, no text is cut, '
          'every target is 48 dp and named', (tester) async {
        final handle = tester.ensureSemantics();
        final robot = ChartDatesRobot(tester);
        final errors = await layoutErrorsDuring(() async {
          await robot.show(
            dates: 'ddMMyyyy',
            counts: Future.value(_counts(9999)),
            locale: locale,
            textScale: 2.0,
            surface: surface,
          );
        });
        expect(errors, isEmpty);
        // Where the phone is wide enough for the title beside ✕ and Done,
        // its 17 px line at 2.0 is a few dp taller than the 48 dp row, as
        // on every sheet with this header; the glyphs stand whole in it.
        final except = surface.width > 360 ? {'Datumsformat'} : <String>{};
        expect(textCuts(tester, robot.sheet, except: except), isEmpty);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        // The body scrolls at 2.0: the end is judged where it is drawn.
        await tester.ensureVisible(
          robot.byId(SemanticsIds.chartDatesCustomField),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          robot.byId(SemanticsIds.chartDatesCustomExample),
        );
        await tester.pumpAndSettle();
        expect(textCuts(tester, robot.sheet, except: except), isEmpty);
        handle.dispose();
      });
    }
  });
}
