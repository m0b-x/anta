import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_bounds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';

/// `pickOneOrSeveral`, the one-time event's Date row: the single picker as
/// it was under a One date | Several dates switch, where Several dates is
/// multi mode from the highlighted day and back to One date keeps the
/// earliest. The switch stands in one place in both states.
void main() {
  DateTime d(int year, int month, int day) => DateTime.utc(year, month, day);
  Finder byId(String id) => find.bySemanticsIdentifier(id);
  Finder one() => byId(SemanticsIds.datePickerCount('one'));
  Finder several() => byId(SemanticsIds.datePickerCount('several'));

  Finder gridDay(DateTime day) => find.byWidgetPredicate(
    (w) => w is CalendarDayCell && w.day == day && !w.isOutside,
  );

  bool isPicked(WidgetTester tester, DateTime day) =>
      tester.widget<CalendarDayCell>(gridDay(day)).isSelected;

  VoidCallback? saveOnPressed(WidgetTester tester) => tester
      .widget<TextButton>(
        find.descendant(
          of: byId(SemanticsIds.datePickerSave),
          matching: find.byType(TextButton),
        ),
      )
      .onPressed;

  Future<List<Set<DateTime>?>> open(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    Size size = const Size(412, 915),
    double textScale = 1.0,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    final results = <Set<DateTime>?>[];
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
                results.add(
                  await CalendarDatePickerSheet.pickOneOrSeveral(
                    context,
                    initialDate: d(2026, 9, 25),
                    firstDate: CalendarBounds.earliest,
                    lastDate: CalendarBounds.latest,
                    appearance: const CalendarAppearance(),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return results;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('opens as One date and a tap answers that one day', (
    tester,
  ) async {
    final results = await open(tester);

    expect(one(), findsOneWidget);
    expect(several(), findsOneWidget);
    expect(find.text('Pick a date'), findsOneWidget);
    expect(byId(SemanticsIds.datePickerSave), findsNothing);
    expect(find.text('Clear'), findsNothing);
    expect(isPicked(tester, d(2026, 9, 25)), isTrue);

    await tap(tester, gridDay(d(2026, 9, 28)));
    expect(results, [
      {d(2026, 9, 28)},
    ]);
    expect(find.byType(CalendarDatePickerSheet), findsNothing);
  });

  testWidgets('Several dates keeps the highlighted day, taps toggle and Save '
      'answers the set', (tester) async {
    final results = await open(tester);
    await tap(tester, several());

    expect(find.text('Pick dates'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);
    expect(find.text('Repeat the picked dates…'), findsOneWidget);
    expect(isPicked(tester, d(2026, 9, 25)), isTrue);

    await tap(tester, gridDay(d(2026, 9, 10)));
    await tap(tester, gridDay(d(2026, 9, 28)));
    await tap(tester, gridDay(d(2026, 9, 10)));
    expect(results, isEmpty, reason: 'a tap no longer answers');
    expect(isPicked(tester, d(2026, 9, 10)), isFalse);

    await tap(tester, byId(SemanticsIds.datePickerSave));
    expect(results, [
      {d(2026, 9, 25), d(2026, 9, 28)},
    ]);
  });

  testWidgets('back to One date keeps the earliest day and a tap answers', (
    tester,
  ) async {
    final results = await open(tester);
    await tap(tester, several());
    await tap(tester, gridDay(d(2026, 9, 10)));
    await tap(tester, gridDay(d(2026, 9, 28)));

    await tap(tester, one());
    expect(results, isEmpty, reason: 'the switch answers nothing');
    expect(find.text('Pick a date'), findsOneWidget);
    expect(byId(SemanticsIds.datePickerSave), findsNothing);
    expect(isPicked(tester, d(2026, 9, 10)), isTrue);
    expect(isPicked(tester, d(2026, 9, 25)), isFalse);
    expect(isPicked(tester, d(2026, 9, 28)), isFalse);

    await tap(tester, gridDay(d(2026, 9, 28)));
    expect(results, [
      {d(2026, 9, 28)},
    ]);
  });

  testWidgets('the switch stands in the same place in both states', (
    tester,
  ) async {
    // The first segmented button under the header is the count switch; the
    // view switch follows it in Several dates.
    Rect switchRect() => tester.getRect(
      find.byWidgetPredicate((w) => w is SegmentedButton).first,
    );
    await open(tester);
    final rect = switchRect();

    await tap(tester, several());
    expect(switchRect(), rect);
    expect(find.byType(SegmentedButton<CalendarDatePickerView>), findsOne);

    await tap(tester, one());
    expect(switchRect(), rect);
  });

  testWidgets('Save is disabled, never hidden, on an empty set', (
    tester,
  ) async {
    final results = await open(tester);
    await tap(tester, several());
    await tap(tester, gridDay(d(2026, 9, 25)));

    expect(
      find.ancestor(
        of: byId(SemanticsIds.datePickerSave),
        matching: find.byType(FormHeaderTextButton),
      ),
      findsOneWidget,
    );
    expect(saveOnPressed(tester), isNull);
    await tap(tester, byId(SemanticsIds.datePickerSave));
    expect(results, isEmpty);
  });

  testWidgets('✕ answers null in either state', (tester) async {
    final results = await open(tester);
    await tap(tester, several());
    await tap(tester, gridDay(d(2026, 9, 28)));

    await tap(tester, byId(SemanticsIds.datePickerCancel));
    expect(results, [null]);
  });

  testWidgets('the plain pickers carry no switch', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(412, 915);
    for (final mode in CalendarDatePickerMode.values) {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: CalendarDatePickerSheet(
              key: ValueKey(mode),
              mode: mode,
              initialSelection: {d(2026, 9, 25)},
              firstDate: CalendarBounds.earliest,
              lastDate: CalendarBounds.latest,
              appearance: const CalendarAppearance(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(one(), findsNothing, reason: mode.name);
      expect(several(), findsNothing, reason: mode.name);
    }
  });

  for (final size in const [Size(360, 780), Size(412, 915)]) {
    testWidgets('German at text scale 2.0 on ${size.width.toInt()} dp: no '
        'overflow in either state', (tester) async {
      await open(
        tester,
        locale: const Locale('de'),
        size: size,
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Ein Datum'), findsOneWidget);
      expect(find.text('Mehrere Daten'), findsOneWidget);

      await tap(tester, several());
      expect(tester.takeException(), isNull);
      expect(find.text('Daten wählen'), findsOneWidget);
      expect(find.text('Speichern'), findsOneWidget);

      await tap(tester, one());
      expect(tester.takeException(), isNull);
      expect(find.text('Datum wählen'), findsOneWidget);
    });
  }

  testWidgets('back to One date brings the grid to the kept day from another '
      'month', (tester) async {
    await open(tester);
    await tap(tester, several());
    final back = find.byIcon(Icons.chevron_left_rounded);
    final ahead = find.byIcon(Icons.chevron_right_rounded);
    await tap(tester, back);
    await tap(tester, gridDay(d(2026, 8, 10)));
    await tap(tester, ahead);
    await tap(tester, ahead);
    expect(find.text('October 2026'), findsOneWidget);

    await tap(tester, one());
    expect(find.text('August 2026'), findsOneWidget);
    expect(isPicked(tester, d(2026, 8, 10)), isTrue);
  });

  for (final view in const ['Year', 'List']) {
    testWidgets('back to One date from the $view view with the repeat panel '
        'open shows the grid, and Several dates reopens on Month with the '
        'panel shut', (tester) async {
      await open(tester);
      await tap(tester, several());
      await tap(tester, find.text('Repeat the picked dates…'));
      expect(find.text('Repeat the picked dates…'), findsNothing);
      await tap(
        tester,
        find.descendant(
          of: find.byType(SegmentedButton<CalendarDatePickerView>),
          matching: find.text(view),
        ),
      );

      await tap(tester, one());
      expect(gridDay(d(2026, 9, 25)), findsOneWidget);
      expect(isPicked(tester, d(2026, 9, 25)), isTrue);

      await tap(tester, several());
      expect(gridDay(d(2026, 9, 25)), findsOneWidget);
      expect(
        tester
            .widget<SegmentedButton<CalendarDatePickerView>>(
              find.byType(SegmentedButton<CalendarDatePickerView>),
            )
            .selected,
        {CalendarDatePickerView.month},
      );
      expect(find.text('Repeat the picked dates…'), findsOneWidget);
    });
  }

  testWidgets('system back and the barrier answer null', (tester) async {
    final results = await open(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(results, [null]);

    await tap(tester, find.text('open'));
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(results, [null, null]);
    expect(find.byType(CalendarDatePickerSheet), findsNothing);
  });

  testWidgets('a double tap on a day right after back to One date answers '
      'once', (tester) async {
    final results = await open(tester);
    await tap(tester, several());
    await tap(tester, one());

    await tester.tap(gridDay(d(2026, 9, 28)));
    await tester.tap(gridDay(d(2026, 9, 28)), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(results, [
      {d(2026, 9, 28)},
    ]);
    expect(find.text('open'), findsOneWidget, reason: 'the page stays');
  });

  /// Real glyphs: the test font's square glyphs are near twice Roboto's
  /// width, so whether a label is cut is a question only Roboto answers.
  group('the switch labels at 2.0 on 360 × 780', () {
    setUpAll(loadGoldenFonts);

    for (final (locale, labels) in const [
      ('en', ['One date', 'Several dates']),
      ('de', ['Ein Datum', 'Mehrere Daten']),
      ('ro', ['O zi', 'Mai multe zile']),
    ]) {
      testWidgets('$locale: whole, and the switch one rect in both states', (
        tester,
      ) async {
        await open(
          tester,
          locale: Locale(locale),
          size: const Size(360, 780),
          textScale: 2.0,
        );
        void expectWhole() {
          for (final label in labels) {
            final paragraph = tester.renderObject<RenderParagraph>(
              find.text(label),
            );
            expect(paragraph.didExceedMaxLines, isFalse, reason: label);
          }
        }

        Rect switchRect() => tester.getRect(
          find.byWidgetPredicate((w) => w is SegmentedButton).first,
        );
        expectWhole();
        final rect = switchRect();

        await tap(tester, several());
        expect(tester.takeException(), isNull);
        expectWhole();
        expect(switchRect(), rect);

        await tap(tester, one());
        expect(switchRect(), rect);
      });

      testWidgets('$locale: one line each, the switch no taller than its '
          '1.0 height by the clamp, and the last week clear of the footer', (
        tester,
      ) async {
        Rect switchRect() => tester.getRect(
          find.byWidgetPredicate((w) => w is SegmentedButton).first,
        );
        await open(tester, locale: Locale(locale), size: const Size(360, 780));
        final atOne = switchRect().height;
        await tester.pumpWidget(const SizedBox.shrink());

        await open(
          tester,
          locale: Locale(locale),
          size: const Size(360, 780),
          textScale: 2.0,
        );
        for (final label in labels) {
          final paragraph = tester.renderObject<RenderParagraph>(
            find.text(label),
          );
          expect(paragraph.didExceedMaxLines, isFalse, reason: label);
          expect(
            paragraph.size.height,
            lessThan(paragraph.preferredLineHeight * 1.5),
            reason: '$label takes one line',
          );
        }
        expect(
          switchRect().height,
          lessThanOrEqualTo(atOne * FormMetrics.datePickerCountMaxTextScale),
        );

        await tap(tester, several());
        final body = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );
        final position = tester
            .state<ScrollableState>(
              find.ancestor(of: gridDay(d(2026, 9, 30)), matching: body).first,
            )
            .position;
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();
        final footer = tester.getRect(
          find
              .ancestor(
                of: find.byType(FormActionRow),
                matching: find.byType(FormRowGroup),
              )
              .first,
        );
        expect(
          tester.getRect(gridDay(d(2026, 9, 30))).bottom,
          lessThanOrEqualTo(footer.top),
        );
      });
    }
  });
}
