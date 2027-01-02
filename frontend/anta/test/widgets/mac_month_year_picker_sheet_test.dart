import 'dart:ui' show PointerDeviceKind, SemanticsAction;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_bounds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/month_year_picker_sheet.dart';
import 'package:anta/widgets/picker_cell.dart';
import 'package:anta/widgets/second_click_area.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/window_guidelines.dart';

/// Month and year as the Mac has it: a typed date over the twelve months of a
/// year. The wheels, and how a typed date is read, are
/// `month_year_picker_sheet_test`'s; the window as the second step of the date
/// window is `mac_date_picker_sheet_test`'s.
void main() {
  setUpAll(loadGoldenFonts);

  final l10n = lookupAppLocalizations(const Locale('en'));
  DateTime d(int year, int month, int day) => DateTime.utc(year, month, day);
  Finder byId(String id) => find.bySemanticsIdentifier(id);
  Finder month(int month) => byId(SemanticsIds.monthYearMonth(month));
  late final popover = byId(SemanticsIds.popover);
  late final apply = byId(SemanticsIds.monthYearApply);
  final field = find.byType(TextField);

  PickerCell cellOf(WidgetTester tester, int of) => tester.widget(
    find.descendant(of: month(of), matching: find.byType(PickerCell)),
  );
  int? marked(WidgetTester tester) {
    final months = [
      for (var of = 1; of <= 12; of++)
        if (cellOf(tester, of).isSelected) of,
    ];
    return months.isEmpty ? null : months.single;
  }

  TextEditingValue typed(WidgetTester tester) =>
      tester.widget<TextField>(field).controller!.value;
  String yearOf(WidgetTester tester) =>
      tester.widget<PickerPagingRow>(find.byType(PickerPagingRow)).title;
  VoidCallback? pagerOf(WidgetTester tester, String id) => tester
      .widget<IconButton>(
        find.descendant(of: byId(id), matching: find.byType(IconButton)),
      )
      .onPressed;

  Future<_Answer> open(
    WidgetTester tester, {
    DateTime? initial,
    DateTime? first,
    DateTime? last,
    bool hasAnchor = true,
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool hasClickArea = true,
    bool dark = false,
  }) async {
    final answer = _Answer();
    final theme = dark ? AppTheme.dark() : AppTheme.light();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        navigatorObservers: [if (hasClickArea) SecondClickArea.routes],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(zoom)),
          child: hasClickArea ? SecondClickArea(child: child!) : child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: FormPickerRow(
                label: 'open',
                onOpen: (anchor) async {
                  answer.value = await MonthYearPickerSheet.show(
                    anchor,
                    anchor: hasAnchor ? anchor : null,
                    initialDate: initial ?? d(2026, 1, 31),
                    firstDate: first ?? CalendarBounds.earliest,
                    lastDate: last ?? CalendarBounds.latest,
                    accent: Theme.of(anchor).colorScheme.primary,
                  );
                  answer.times++;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    return answer;
  }

  Future<void> click(WidgetTester tester, Finder target) async {
    await tester.tap(target, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  Future<void> clickOutside(WidgetTester tester) async {
    await tester.tapAt(const Offset(1100, 750), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    LogicalKeyboardKey? with_,
  }) async {
    if (with_ != null) await tester.sendKeyDownEvent(with_);
    await tester.sendKeyEvent(key);
    if (with_ != null) await tester.sendKeyUpEvent(with_);
    await tester.pumpAndSettle();
  }

  /// ↩ in the field, as the platform tells of it.
  Future<void> submit(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  /// The month that shows the focus line.
  int? lineOn(WidgetTester tester) {
    final months = [
      for (var of = 1; of <= 12; of++)
        if (cellOf(tester, of).hasLine) of,
    ];
    return months.isEmpty ? null : months.single;
  }

  Finder told(String text) => find.byWidgetPredicate(
    (w) => w is FormCaption && w.error && w.text == text,
  );

  testWidgets('opens on the date, typed and selected whole, over the months of '
      'its year', (tester) async {
    useMacLayout(tester);
    await open(tester);
    expect(tester.getSize(popover).width, 320);
    expect(tester.getSize(popover).height, lessThan(345));
    expect(find.byType(ListWheelScrollView), findsNothing);
    expect(find.byType(FormSwitchRow), findsNothing);
    expect(typed(tester).text, '31/01/2026');
    expect(
      typed(tester).selection,
      const TextSelection(baseOffset: 0, extentOffset: 10),
    );
    expect(tester.widget<TextField>(field).focusNode!.hasPrimaryFocus, isTrue);
    expect(yearOf(tester), '2026');
    expect(marked(tester), 1);
  });

  testWidgets('a tile names its month alone, and tells its year', (
    tester,
  ) async {
    useMacLayout(tester);
    await open(tester, locale: const Locale('ro'));
    for (var of = 1; of <= 12; of++) {
      final cell = cellOf(tester, of);
      expect(cell.label, isNot(contains('2026')));
      expect(cell.label[0], cell.label[0].toUpperCase());
      expect(
        cell.semanticsLabel,
        DateFormat.yMMMM('ro').format(d(2026, of, 1)),
      );
    }
  });

  testWidgets('this month is marked as today is', (tester) async {
    useMacLayout(tester);
    final now = DateTime.now();
    await open(tester, initial: d(now.year, now.month, 1));
    for (var of = 1; of <= 12; of++) {
      expect(cellOf(tester, of).isToday, of == now.month);
    }
    await click(tester, byId(SemanticsIds.monthYearNext));
    for (var of = 1; of <= 12; of++) {
      expect(cellOf(tester, of).isToday, isFalse);
      expect(cellOf(tester, of).isSelected, isFalse);
    }
  });

  group('a click on a month', () {
    testWidgets('answers at once, with the day cut to it', (tester) async {
      useMacLayout(tester);
      var answer = await open(tester);
      await click(tester, month(2));
      expect(popover, findsNothing);
      expect(answer.value, d(2026, 2, 28));

      answer = await open(tester);
      await click(tester, month(3));
      expect(answer.value, d(2026, 3, 31));
    });

    testWidgets('and a screen reader\'s press in the same frame answer once', (
      tester,
    ) async {
      useMacLayout(tester);
      // Nothing else keeps the second from the window: a click would find the
      // navigator deaf until the next frame, and a key has gone to the row.
      final answer = await open(tester, hasClickArea: false);
      final other = tester.getSemantics(
        find.descendant(of: month(3), matching: find.byType(PickerCell)),
      );
      await tester.tap(month(2), kind: PointerDeviceKind.mouse);
      other.owner!.performAction(other.id, SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect((answer.times, answer.value), (1, d(2026, 2, 28)));
      expect(find.text('open'), findsOneWidget, reason: 'the page is there');
    });

    testWidgets('answers in the year shown, whatever is typed', (tester) async {
      useMacLayout(tester);
      final answer = await open(tester);
      await tester.enterText(field, 'soon');
      await click(tester, byId(SemanticsIds.monthYearPrevious));
      await click(tester, month(5));
      expect(answer.value, d(2025, 5, 31));
    });

    testWidgets(
      'stays within the bounds, where the months out of them are off',
      (tester) async {
        useMacLayout(tester);
        final answer = await open(
          tester,
          initial: d(2026, 6, 30),
          first: d(2026, 3, 10),
          last: d(2026, 9, 12),
        );
        for (final of in [2, 10]) {
          expect(cellOf(tester, of).onTap, isNull);
          await click(tester, month(of));
        }
        expect(answer.times, 0);
        await click(tester, month(9));
        expect(answer.value, d(2026, 9, 12));
      },
    );
  });

  group('the year', () {
    testWidgets(
      'is turned without a word to what is typed, and nothing moves',
      (tester) async {
        useMacLayout(tester);
        await open(tester);
        final window = tester.getRect(popover);
        final next = byId(SemanticsIds.monthYearNext);
        final at = tester.getRect(next);
        await click(tester, next);
        expect(yearOf(tester), '2027');
        expect(marked(tester), isNull);
        expect(typed(tester).text, '31/01/2026');
        expect(tester.getRect(popover), window);
        expect(tester.getRect(next), at);
        await click(tester, byId(SemanticsIds.monthYearPrevious));
        expect(marked(tester), 1);
      },
    );

    testWidgets('stops at the bounds', (tester) async {
      useMacLayout(tester);
      await open(tester, first: d(2026, 1, 1), last: d(2027, 12, 31));
      expect(pagerOf(tester, SemanticsIds.monthYearPrevious), isNull);
      await click(tester, byId(SemanticsIds.monthYearNext));
      expect(pagerOf(tester, SemanticsIds.monthYearNext), isNull);
      expect(pagerOf(tester, SemanticsIds.monthYearPrevious), isNotNull);
    });

    testWidgets('and the date go to Today, which answers nothing', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await open(tester);
      await tester.enterText(field, '13/13');
      await submit(tester);
      await click(tester, byId(SemanticsIds.monthYearToday));
      final now = DateTime.now();
      expect(
        find.text(l10n.monthYearPickerInvalid).hitTestable(),
        findsNothing,
      );
      expect(yearOf(tester), '${now.year}');
      expect(marked(tester), now.month);
      expect(answer.times, 0);
      await click(tester, apply);
      expect(answer.value, d(now.year, now.month, now.day));
    });
  });

  group('a typed date', () {
    testWidgets('is answered by ↩ and by Apply', (tester) async {
      useMacLayout(tester);
      var answer = await open(tester);
      await tester.enterText(field, '15/08/2027');
      await submit(tester);
      expect(answer.value, d(2027, 8, 15));

      answer = await open(tester);
      await tester.enterText(field, '15 aug');
      await click(tester, apply);
      expect(answer.value, d(2026, 8, 15));

      answer = await open(tester);
      await tester.enterText(field, '2028-02');
      await press(
        tester,
        LogicalKeyboardKey.enter,
        with_: LogicalKeyboardKey.metaLeft,
      );
      expect(answer.value, d(2028, 2, 29));
      expect(answer.times, 1);
    });

    testWidgets('without a year is of the year shown, and one with a year '
        'turns to none', (tester) async {
      useMacLayout(tester);
      var answer = await open(tester);
      await tester.enterText(field, '15 aug');
      await click(tester, byId(SemanticsIds.monthYearNext));
      expect(typed(tester).text, '15 aug');
      await click(tester, apply);
      expect(answer.value, d(2027, 8, 15));

      answer = await open(tester);
      await tester.enterText(field, '15/08/2030');
      await tester.pumpAndSettle();
      expect((yearOf(tester), marked(tester)), ('2026', 1));
      await click(tester, byId(SemanticsIds.monthYearNext));
      await click(tester, apply);
      expect(answer.value, d(2030, 8, 15));
    });

    testWidgets('that is none is told of by ⌘↩ too', (tester) async {
      useMacLayout(tester);
      for (final hasAnchor in [true, false]) {
        final answer = await open(tester, hasAnchor: hasAnchor);
        for (final (text, error) in [
          ('13/13', l10n.monthYearPickerInvalid),
          ('01/01/2200', l10n.monthYearPickerRange('1900', '2100')),
        ]) {
          await tester.enterText(field, text);
          await press(
            tester,
            LogicalKeyboardKey.enter,
            with_: LogicalKeyboardKey.metaLeft,
          );
          expect(told(error), findsOneWidget);
          expect(answer.times, 0);
        }
        await tester.enterText(field, '15/08/2027');
        await press(
          tester,
          LogicalKeyboardKey.enter,
          with_: LogicalKeyboardKey.metaLeft,
        );
        expect((answer.times, answer.value), (1, d(2027, 8, 15)));
      }
    });

    testWidgets('that is none is told of under the field, and nothing moves', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await open(tester);
      final window = tester.getRect(popover);
      final months = tester.getRect(month(1));
      await tester.enterText(field, '13/13');
      await submit(tester);
      expect(told(l10n.monthYearPickerInvalid), findsOneWidget);
      expect(tester.getRect(popover), window);
      expect(tester.getRect(month(1)), months);
      expect(
        tester.widget<TextField>(field).focusNode!.hasPrimaryFocus,
        isTrue,
        reason: 'to be typed again',
      );

      await tester.enterText(field, '13/12');
      await tester.pump();
      expect(told(l10n.monthYearPickerInvalid), findsNothing);

      await tester.enterText(field, '01/01/2200');
      await click(tester, apply);
      expect(told(l10n.monthYearPickerRange('1900', '2100')), findsOneWidget);
      expect(answer.times, 0);
    });
  });

  group('left', () {
    testWidgets('by a click outside it answers the date typed', (tester) async {
      useMacLayout(tester);
      final answer = await open(tester);
      await tester.enterText(field, '15/08/2027');
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect((answer.times, answer.value), (1, d(2027, 8, 15)));
    });

    testWidgets(
      'by a click outside it answers nothing where nothing was typed, '
      'or no date',
      (tester) async {
        useMacLayout(tester);
        var answer = await open(tester);
        await click(tester, byId(SemanticsIds.monthYearNext));
        await clickOutside(tester);
        expect((answer.times, answer.value), (1, null));

        answer = await open(tester);
        await tester.enterText(field, '13/13');
        await clickOutside(tester);
        expect(popover, findsNothing);
        expect((answer.times, answer.value), (1, null));
      },
    );

    testWidgets('by Esc or its ✕ it answers nothing', (tester) async {
      useMacLayout(tester);
      for (final byEsc in [true, false]) {
        final answer = await open(tester);
        await tester.enterText(field, '15/08/2027');
        if (byEsc) {
          await press(tester, LogicalKeyboardKey.escape);
        } else {
          await click(tester, byId(SemanticsIds.monthYearClose));
        }
        expect(popover, findsNothing);
        expect((answer.times, answer.value), (1, null));
      }
    });
  });

  group('the keys', () {
    bool isTyping(WidgetTester tester) =>
        tester.widget<TextField>(field).focusNode!.hasPrimaryFocus;

    Future<void> tabToMonths(WidgetTester tester) async {
      for (var tab = 0; tab < 10 && lineOn(tester) == null; tab++) {
        await press(tester, LogicalKeyboardKey.tab);
      }
      expect(lineOn(tester), isNotNull);
    }

    testWidgets('go round by Tab in seven stops, the months one of them', (
      tester,
    ) async {
      useMacLayout(tester);
      await open(tester, initial: d(2026, 6, 30));
      expect(isTyping(tester), isTrue);
      final lines = <int?>[];
      do {
        await press(tester, LogicalKeyboardKey.tab);
        lines.add(lineOn(tester));
      } while (!isTyping(tester) && lines.length < 30);
      // ‹, Today, ›, the months, ✕, Apply and the field again.
      expect(lines, [null, null, null, 6, null, null, null]);
    });

    testWidgets('walk the months by the arrows, and over the ends of a year', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await open(tester, initial: d(2026, 6, 30));
      await tabToMonths(tester);
      for (final (key, month, year) in const [
        (LogicalKeyboardKey.arrowDown, 9, '2026'),
        (LogicalKeyboardKey.arrowRight, 10, '2026'),
        (LogicalKeyboardKey.arrowUp, 7, '2026'),
        (LogicalKeyboardKey.arrowLeft, 6, '2026'),
        (LogicalKeyboardKey.arrowDown, 9, '2026'),
        (LogicalKeyboardKey.arrowDown, 12, '2026'),
        (LogicalKeyboardKey.arrowRight, 1, '2027'),
        (LogicalKeyboardKey.arrowUp, 10, '2026'),
      ]) {
        await press(tester, key);
        expect((lineOn(tester), yearOf(tester)), (month, year));
      }
      expect(answer.times, 0, reason: 'walking chooses nothing');
      await press(
        tester,
        LogicalKeyboardKey.space,
        with_: LogicalKeyboardKey.altLeft,
      );
      expect(answer.times, 0);
      await press(tester, LogicalKeyboardKey.space);
      expect((answer.times, answer.value), (1, d(2026, 10, 30)));
    });

    testWidgets('⇞ and ⇟ turn the year and keep the month, or the nearest '
        'there is', (tester) async {
      useMacLayout(tester);
      final answer = await open(
        tester,
        initial: d(2026, 6, 30),
        first: d(2025, 9, 10),
        last: d(2027, 2, 12),
      );
      await tabToMonths(tester);
      for (final (key, month, year) in const [
        (LogicalKeyboardKey.pageDown, 2, '2027'),
        (LogicalKeyboardKey.pageDown, 2, '2027'),
        (LogicalKeyboardKey.pageUp, 2, '2026'),
        (LogicalKeyboardKey.pageUp, 9, '2025'),
        (LogicalKeyboardKey.pageUp, 9, '2025'),
        (LogicalKeyboardKey.pageDown, 9, '2026'),
      ]) {
        await press(tester, key);
        expect((lineOn(tester), yearOf(tester)), (month, year));
      }
      await press(
        tester,
        LogicalKeyboardKey.pageUp,
        with_: LogicalKeyboardKey.altLeft,
      );
      expect((lineOn(tester), yearOf(tester)), (9, '2026'));
      expect(answer.times, 0);
      await press(tester, LogicalKeyboardKey.enter);
      expect((answer.times, answer.value), (1, d(2026, 9, 30)));
    });

    testWidgets('↩ answers the month that has them', (tester) async {
      useMacLayout(tester);
      final answer = await open(tester);
      await tabToMonths(tester);
      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.enter);
      expect((answer.times, answer.value), (1, d(2026, 2, 28)));
    });

    testWidgets('stay on a month that can be chosen', (tester) async {
      useMacLayout(tester);
      final answer = await open(
        tester,
        initial: d(2026, 11, 30),
        first: d(2026, 3, 10),
        last: d(2027, 2, 12),
      );
      await tabToMonths(tester);
      await click(tester, byId(SemanticsIds.monthYearNext));
      expect(lineOn(tester), 2);
      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect((lineOn(tester), yearOf(tester)), (2, '2027'));
      await press(tester, LogicalKeyboardKey.enter);
      expect((answer.times, answer.value), (1, d(2027, 2, 12)));
    });
  });

  for (final locale in AppLocalizations.supportedLocales) {
    for (final surface in const [Size(1280, 800), Size(700, 480)]) {
      testWidgets('holds at 2.0 in ${locale.languageCode}, in a window of '
          '${surface.width.toInt()} × ${surface.height.toInt()}', (
        tester,
      ) async {
        useMacLayout(tester, surface: surface);
        final answer = await open(tester, locale: locale, zoom: 2);
        expect(tester.takeException(), isNull);
        await tester.enterText(field, '-');
        await click(tester, apply);
        expect(tester.takeException(), isNull);
        expect(
          tester.getRect(popover).bottom,
          lessThanOrEqualTo(surface.height),
        );
        await tester.ensureVisible(month(12));
        await tester.pumpAndSettle();
        await click(tester, month(12));
        expect(answer.value, d(2026, 12, 31));
      });
    }
  }

  for (final dark in [false, true]) {
    for (final zoom in const [1.0, 2.0]) {
      testWidgets('meets the guidelines at $zoom, ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        useMacLayout(tester);
        // The year shown is this one, with its month marked as today's.
        final now = DateTime.now();
        await open(
          tester,
          initial: d(now.year, now.month == 1 ? 2 : 1, 31),
          dark: dark,
          zoom: zoom,
        );
        await expectMeetsGuidelines(tester);
      });
    }
  }

  testWidgets('is a panel where nothing was clicked for it', (tester) async {
    useMacLayout(tester);
    final answer = await open(tester, hasAnchor: false);
    expect(tester.takeException(), isNull);
    expect(byId(SemanticsIds.panel), findsOneWidget);
    await click(tester, month(4));
    expect(answer.value, d(2026, 4, 30));
  });

  testWidgets('has its wheels on the phone', (tester) async {
    addTearDown(tester.view.reset);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 915);
    await open(tester);
    expect(find.byType(ListWheelScrollView), findsNWidgets(3));
    expect(find.byType(PickerCell), findsNothing);
    expect(field, findsNothing);
  });
}

/// What came back from the window, and how often.
class _Answer {
  DateTime? value;
  int times = 0;
}
