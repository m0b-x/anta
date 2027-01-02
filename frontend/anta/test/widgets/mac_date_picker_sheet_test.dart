import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart' show TableCalendar;

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_bounds.dart';
import 'package:anta/constants/picker_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/date_range.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/month_year_picker_sheet.dart';
import 'package:anta/widgets/picker_cell.dart';
import 'package:anta/widgets/second_click_area.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';

/// The date window as the Mac has it: a small window beside its row, six weeks
/// of it for the pointer and the keys. What each way of picking answers is the
/// `calendar_date_picker_*` suites'; the cell itself is `picker_cell_test`'s.
void main() {
  late AppDatabase db;

  setUpAll(loadGoldenFonts);

  setUp(() async {
    SettingsService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
  });

  tearDown(() async {
    SettingsService.reset();
    await db.close();
  });

  DateTime d(int year, int month, int day) => DateTime.utc(year, month, day);
  Finder byId(String id) => find.bySemanticsIdentifier(id);
  late final popover = byId(SemanticsIds.popover);
  late final one = byId(SemanticsIds.datePickerCount('one'));
  late final several = byId(SemanticsIds.datePickerCount('several'));
  const previous = Icons.chevron_left_rounded;
  const next = Icons.chevron_right_rounded;

  Finder gridDay(int day, {bool isOutside = false}) => find.byWidgetPredicate(
    (w) => w is PickerCell && w.label == '$day' && w.isOutside == isOutside,
  );
  PickerCell cellOf(WidgetTester tester, int day, {bool isOutside = false}) =>
      tester.widget(gridDay(day, isOutside: isOutside));

  /// The day that shows the focus line, or null.
  String? lineOn(WidgetTester tester) {
    final cells = tester
        .widgetList<PickerCell>(find.byType(PickerCell))
        .where((cell) => cell.hasLine);
    return cells.isEmpty
        ? null
        : cells
              .map((cell) => '${cell.isOutside ? '*' : ''}${cell.label}')
              .single;
  }

  String titleOf(WidgetTester tester) =>
      tester.widget<PickerPagingRow>(find.byType(PickerPagingRow)).title;
  VoidCallback? pagerOf(WidgetTester tester, IconData glyph) => tester
      .widget<IconButton>(find.widgetWithIcon(IconButton, glyph))
      .onPressed;

  /// The row that opens [pick]'s window, and a press of it.
  Future<_Answer<T>> open<T>(
    WidgetTester tester,
    Future<T?> Function(BuildContext anchor) pick, {
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool byKey = false,
    Alignment at = Alignment.topLeft,
  }) async {
    final answer = _Answer<T>();
    final theme = AppTheme.light();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        navigatorObservers: [SecondClickArea.routes],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(zoom)),
          // The app's own, which tells a click that opens a window from a key.
          child: SecondClickArea(child: child!),
        ),
        home: Scaffold(
          body: Align(
            alignment: at,
            child: SizedBox(
              width: 300,
              child: FormPickerRow(
                label: 'open',
                onOpen: (anchor) async {
                  answer.value = await pick(anchor);
                  answer.times++;
                },
              ),
            ),
          ),
        ),
      ),
    );
    if (byKey) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    } else {
      await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
    }
    // One timer of the database's, for the wheel setting.
    await tester.pumpAndSettle();
    return answer;
  }

  Future<_Answer<DateTime>> openSingle(
    WidgetTester tester, {
    DateTime? day,
    DateTime? first,
    DateTime? last,
    CalendarAppearance appearance = const CalendarAppearance(),
    PickerDayLoad? dayLoad,
    bool hasAnchor = true,
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool byKey = false,
  }) => open(
    tester,
    (anchor) => CalendarDatePickerSheet.pickSingle(
      anchor,
      anchor: hasAnchor ? anchor : null,
      initialDate: day ?? d(2026, 9, 25),
      firstDate: first ?? CalendarBounds.earliest,
      lastDate: last ?? CalendarBounds.latest,
      appearance: appearance,
      dayLoad: dayLoad,
    ),
    locale: locale,
    zoom: zoom,
    byKey: byKey,
  );

  Future<_Answer<Set<DateTime>>> openCounted(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    double zoom = 1,
    Alignment at = Alignment.topLeft,
  }) => open(
    tester,
    (anchor) => CalendarDatePickerSheet.pickOneOrSeveral(
      anchor,
      anchor: anchor,
      initialDate: d(2026, 9, 25),
      firstDate: CalendarBounds.earliest,
      lastDate: CalendarBounds.latest,
      appearance: const CalendarAppearance(),
    ),
    locale: locale,
    zoom: zoom,
    at: at,
  );

  Future<_Answer<Set<DateTime>>> openMulti(
    WidgetTester tester, {
    Set<DateTime>? days,
    bool allowEmpty = false,
  }) => open(
    tester,
    (anchor) => CalendarDatePickerSheet.pickMulti(
      anchor,
      anchor: anchor,
      initialSelection: days ?? {d(2026, 9, 25)},
      firstDate: CalendarBounds.earliest,
      lastDate: CalendarBounds.latest,
      appearance: const CalendarAppearance(),
      allowEmpty: allowEmpty,
    ),
  );

  Future<_Answer<DateRange>> openRange(
    WidgetTester tester, {
    DateRange? range,
    Locale locale = const Locale('en'),
    double zoom = 1,
  }) => open(
    tester,
    (anchor) => CalendarDatePickerSheet.pickRange(
      anchor,
      anchor: anchor,
      initialRange: range,
      firstDate: CalendarBounds.earliest,
      lastDate: CalendarBounds.latest,
      appearance: const CalendarAppearance(),
    ),
    locale: locale,
    zoom: zoom,
  );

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

  Future<void> click(WidgetTester tester, Finder target) async {
    await tester.tap(target, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  Future<void> clickOutside(WidgetTester tester) async {
    await tester.tapAt(const Offset(1100, 750), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  group('its sizes', () {
    testWidgets('are the Mac\'s: 320 wide, the cells 41 × 36', (tester) async {
      useMacLayout(tester);
      await openSingle(tester);
      expect(tester.getSize(popover), const Size(320, 344));
      final cell = tester.getSize(gridDay(25));
      expect(cell.width, moreOrLessEquals(41.14, epsilon: 0.1));
      expect(cell.height, 36);
      expect(find.byType(FormSheetHandle), findsNothing);
      expect(find.byType(CalendarDayCell), findsNothing);
    });

    testWidgets('grow by what a window has over its days', (tester) async {
      useMacLayout(tester);
      await openCounted(tester);
      expect(tester.getSize(popover), const Size(320, 380));
      await click(tester, several);
      expect(tester.getSize(popover), const Size(320, 504));
      await clickOutside(tester);
      await openRange(tester);
      expect(tester.getSize(popover), const Size(320, 414));
    });

    testWidgets('are 37 wide beside the week numbers', (tester) async {
      useMacLayout(tester);
      await openSingle(
        tester,
        appearance: const CalendarAppearance(showWeekNumbers: true),
      );
      expect(tester.getSize(popover), const Size(320, 344));
      expect(
        tester.getSize(gridDay(25)).width,
        moreOrLessEquals(37.14, epsilon: 0.1),
      );
      expect(find.text('36'), findsOneWidget, reason: 'August 31, 2026');
      expect(find.text('41'), findsOneWidget, reason: 'October 5, 2026');
    });

    for (final locale in AppLocalizations.supportedLocales) {
      for (final surface in const [Size(1280, 800), Size(700, 480)]) {
        testWidgets('hold at 2.0 in ${locale.languageCode}, in a window of '
            '${surface.width.toInt()} × ${surface.height.toInt()}', (
          tester,
        ) async {
          useMacLayout(tester, surface: surface);
          await openCounted(tester, locale: locale, zoom: 2);
          await click(tester, several);
          for (final view in ['year', 'list', 'month']) {
            final target = byId(SemanticsIds.datePickerView(view));
            await tester.ensureVisible(target);
            await click(tester, target);
            expect(tester.takeException(), isNull, reason: view);
          }
          final window = tester.getRect(popover);
          expect((Offset.zero & surface).contains(window.topLeft), isTrue);
          expect(window.bottom, lessThanOrEqualTo(surface.height));
          await tester.ensureVisible(gridDay(30));
          await click(tester, gridDay(30));
          expect(cellOf(tester, 30).isSelected, isTrue);
        });
      }
    }

    testWidgets('are a panel\'s where nothing was clicked for it', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await openSingle(tester, hasAnchor: false);
      expect(tester.takeException(), isNull);
      expect(byId(SemanticsIds.panel), findsOneWidget);
      await click(tester, gridDay(10));
      expect(answer.value, d(2026, 9, 10));
    });

    testWidgets('are the phone\'s on the phone', (tester) async {
      addTearDown(tester.view.reset);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(412, 915);
      await openSingle(tester);
      expect(find.byType(PickerCell), findsNothing);
      expect(find.byType(CalendarDayCell), findsWidgets);
      expect(find.byType(FormSheetHandle), findsOneWidget);
    });
  });

  group('six weeks', () {
    testWidgets('stand in every month, and nothing moves as one is turned', (
      tester,
    ) async {
      useMacLayout(tester);
      // February 2027 is four weeks to the day, from a Monday.
      await openSingle(tester, day: d(2027, 2, 10));
      expect(find.byType(PickerCell), findsNWidgets(6 * 7));
      expect(
        tester.getSize(find.byType(TableCalendar<void>)).height,
        PickerMetrics.weekdayRowHeight + PickerMetrics.gridHeight,
      );
      final window = tester.getRect(popover);
      final chevron = tester.getRect(find.byIcon(next));
      final today = tester.getRect(byId(SemanticsIds.datePickerToday));
      for (var month = 3; month <= 9; month++) {
        await click(tester, find.byIcon(next));
        expect(titleOf(tester), isNot(contains('February')));
        expect(find.byType(PickerCell), findsNWidgets(6 * 7));
        expect(tester.getRect(popover), window);
        expect(tester.getRect(find.byIcon(next)), chevron);
        expect(tester.getRect(byId(SemanticsIds.datePickerToday)), today);
      }
      expect(titleOf(tester), 'September 2027');
      for (var month = 3; month <= 9; month++) {
        await click(tester, find.byIcon(previous));
      }
      expect(titleOf(tester), 'February 2027');
    });

    testWidgets('are one height with the year and the list', (tester) async {
      useMacLayout(tester);
      await openMulti(tester);
      final window = tester.getRect(popover);
      for (final view in ['year', 'list', 'month']) {
        final target = byId(SemanticsIds.datePickerView(view));
        final at = tester.getRect(target);
        await click(tester, target);
        expect(tester.getRect(popover), window);
        expect(tester.getRect(target), at);
      }
    });
  });

  group('the chevrons', () {
    testWidgets('are off where no month is left', (tester) async {
      useMacLayout(tester);
      await openSingle(tester, first: d(2026, 9, 10), last: d(2026, 10, 4));
      expect(pagerOf(tester, previous), isNull);
      await click(tester, find.byIcon(next));
      expect(titleOf(tester), 'October 2026');
      expect(pagerOf(tester, next), isNull);
      expect(pagerOf(tester, previous), isNotNull);
    });

    testWidgets('and Today turn the grid and answer nothing', (tester) async {
      useMacLayout(tester);
      final answer = await openSingle(tester, day: d(2020, 1, 31));
      await click(tester, find.byIcon(next));
      expect(titleOf(tester), 'February 2020');
      await click(tester, byId(SemanticsIds.datePickerToday));
      final now = DateTime.now();
      expect(titleOf(tester), contains('${now.year}'));
      expect(cellOf(tester, now.day).isToday, isTrue);
      expect(cellOf(tester, now.day).isSelected, isFalse);
      expect(answer.times, 0);
    });
  });

  group('a click on a day', () {
    testWidgets('answers at once, and a second one nothing more', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await openSingle(tester);
      await tester.tap(gridDay(10), kind: PointerDeviceKind.mouse);
      await tester.tap(
        gridDay(10),
        kind: PointerDeviceKind.mouse,
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(answer.value, d(2026, 9, 10));
      expect(answer.times, 1);
      expect(popover, findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('of the next month answers that day', (tester) async {
      useMacLayout(tester);
      final answer = await openSingle(tester);
      await click(tester, gridDay(3, isOutside: true));
      expect(answer.value, d(2026, 10, 3));
    });

    testWidgets('of the next month turns no page where it is one of several', (
      tester,
    ) async {
      useMacLayout(tester);
      await openMulti(tester);
      await click(tester, gridDay(3, isOutside: true));
      expect(titleOf(tester), 'September 2026');
      expect(cellOf(tester, 3, isOutside: true).isSelected, isTrue);
    });

    testWidgets('out of the bounds answers nothing', (tester) async {
      useMacLayout(tester);
      final answer = await openSingle(
        tester,
        first: d(2026, 9, 10),
        last: d(2026, 9, 27),
      );
      for (final day in [9, 28]) {
        expect(cellOf(tester, day).onTap, isNull);
        await click(tester, gridDay(day));
      }
      expect(answer.times, 0);
      expect(popover, findsOneWidget);
      await click(tester, gridDay(27));
      expect(answer.value, d(2026, 9, 27));
    });
  });

  group('the keys', () {
    testWidgets(
      'are the grid\'s from the start, with a line where a key opened '
      'it and none where a click did',
      (tester) async {
        useMacLayout(tester);
        await openSingle(tester, byKey: true);
        expect(lineOn(tester), '25');
        await press(tester, LogicalKeyboardKey.escape);

        await openSingle(tester);
        expect(lineOn(tester), isNull);
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(lineOn(tester), '26');
      },
    );

    testWidgets('walk the days and the weeks, over the ends of a month', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await openSingle(tester);
      for (final (key, day, title) in const [
        (LogicalKeyboardKey.arrowLeft, '24', 'September 2026'),
        (LogicalKeyboardKey.arrowUp, '17', 'September 2026'),
        (LogicalKeyboardKey.arrowDown, '24', 'September 2026'),
        (LogicalKeyboardKey.arrowDown, '1', 'October 2026'),
        (LogicalKeyboardKey.arrowLeft, '30', 'September 2026'),
        (LogicalKeyboardKey.arrowRight, '1', 'October 2026'),
      ]) {
        await press(tester, key);
        expect(lineOn(tester), day);
        expect(titleOf(tester), title);
      }
      expect(answer.times, 0, reason: 'walking chooses nothing');
      await press(tester, LogicalKeyboardKey.enter);
      expect(answer.value, d(2026, 10, 1));
    });

    testWidgets('⇞ and ⇟ turn the months and keep the day, or cut it', (
      tester,
    ) async {
      useMacLayout(tester);
      await openSingle(tester, day: d(2026, 8, 31));
      await press(tester, LogicalKeyboardKey.pageDown);
      expect((titleOf(tester), lineOn(tester)), ('September 2026', '30'));
      await press(tester, LogicalKeyboardKey.pageUp);
      expect((titleOf(tester), lineOn(tester)), ('August 2026', '30'));
    });

    testWidgets('⇞ and ⇟ turn no page that has no day to pick', (tester) async {
      useMacLayout(tester);
      await openSingle(
        tester,
        day: d(2026, 9, 20),
        first: d(2026, 9, 10),
        last: d(2026, 9, 27),
      );
      for (final key in [
        LogicalKeyboardKey.pageUp,
        LogicalKeyboardKey.pageDown,
      ]) {
        await press(tester, key);
        expect((titleOf(tester), lineOn(tester)), ('September 2026', '20'));
      }
    });

    testWidgets('held run on, and stop at the bounds', (tester) async {
      useMacLayout(tester);
      await openSingle(tester, first: d(2026, 9, 10), last: d(2026, 11, 4));
      Future<void> hold(LogicalKeyboardKey key) async {
        await tester.sendKeyDownEvent(key);
        for (var repeat = 0; repeat < 60; repeat++) {
          await tester.sendKeyRepeatEvent(key);
          await tester.pump(const Duration(milliseconds: 20));
          expect(lineOn(tester), isNotNull, reason: 'the page is there');
        }
        await tester.sendKeyUpEvent(key);
        await tester.pumpAndSettle();
      }

      await hold(LogicalKeyboardKey.arrowRight);
      expect((titleOf(tester), lineOn(tester)), ('November 2026', '4'));
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(lineOn(tester), '4');
      await hold(LogicalKeyboardKey.arrowLeft);
      expect((titleOf(tester), lineOn(tester)), ('September 2026', '10'));
      await press(tester, LogicalKeyboardKey.pageUp);
      expect((titleOf(tester), lineOn(tester)), ('September 2026', '10'));
    });

    for (final key in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.space,
    ]) {
      testWidgets('${key.keyLabel.trim().isEmpty ? 'Space' : key.keyLabel} '
          'answers the day that has them', (tester) async {
        useMacLayout(tester);
        final answer = await openSingle(tester);
        await press(tester, key);
        expect(answer.value, d(2026, 9, 25));
        expect(answer.times, 1);
      });
    }

    testWidgets('with ⌘, ⌥, ⌃ or ⇧ are not the grid\'s', (tester) async {
      useMacLayout(tester);
      await openSingle(tester, byKey: true);
      for (final modifier in [
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.altLeft,
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.shiftLeft,
      ]) {
        await press(tester, LogicalKeyboardKey.arrowRight, with_: modifier);
        expect(titleOf(tester), 'September 2026');
        expect(lineOn(tester), anyOf('25', isNull), reason: '$modifier');
      }
    });

    testWidgets('leave the grid by one Tab and come back to the same day', (
      tester,
    ) async {
      useMacLayout(tester);
      await openSingle(tester);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await press(tester, LogicalKeyboardKey.tab);
      expect(lineOn(tester), isNull);
      await press(
        tester,
        LogicalKeyboardKey.tab,
        with_: LogicalKeyboardKey.shiftLeft,
      );
      expect(lineOn(tester), '24');
    });

    testWidgets('after a click on one of several first show their day, and '
        'then change it', (tester) async {
      useMacLayout(tester);
      await openMulti(tester);
      await click(tester, gridDay(10));
      expect(cellOf(tester, 10).isSelected, isTrue);
      expect(lineOn(tester), isNull);
      await press(tester, LogicalKeyboardKey.space);
      expect(lineOn(tester), '10');
      expect(cellOf(tester, 10).isSelected, isTrue);
      await press(tester, LogicalKeyboardKey.space);
      expect(cellOf(tester, 10).isSelected, isFalse);
    });

    testWidgets('pick a span from end to end', (tester) async {
      useMacLayout(tester);
      final answer = await openRange(tester);
      final now = DateTime.now();
      await press(tester, LogicalKeyboardKey.enter);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.enter);
      await press(
        tester,
        LogicalKeyboardKey.enter,
        with_: LogicalKeyboardKey.metaLeft,
      );
      expect(answer.value, (
        start: d(now.year, now.month, now.day),
        end: d(now.year, now.month, now.day + 7),
      ));
    });

    testWidgets('Esc answers nothing', (tester) async {
      useMacLayout(tester);
      final answer = await openMulti(tester);
      await click(tester, gridDay(10));
      await press(tester, LogicalKeyboardKey.escape);
      expect(popover, findsNothing);
      expect((answer.times, answer.value), (1, null));
    });
  });

  group('the days', () {
    testWidgets('are the person\'s own: today\'s style, the weekends and the '
        'first of the week', (tester) async {
      useMacLayout(tester);
      await openSingle(
        tester,
        day: DateTime.now(),
        appearance: const CalendarAppearance(
          todayStyle: CalendarTodayStyle.ring,
          highlightWeekends: true,
          weekStart: CalendarWeekStart.sunday,
        ),
      );
      final now = DateTime.now();
      expect(cellOf(tester, now.day).isToday, isTrue);
      expect(cellOf(tester, now.day).todayStyle, CalendarTodayStyle.ring);
      final cells = tester
          .widgetList<PickerCell>(find.byType(PickerCell))
          .toList();
      final error = AppTheme.light().colorScheme.error;
      for (final (index, cell) in cells.indexed) {
        final isWeekend = index % 7 == 0 || index % 7 == 6;
        expect(
          cell.textColor,
          isWeekend ? isNot(anyOf(isNull, error)) : isNull,
          reason: '$index',
        );
      }
      expect(
        tester.getCenter(find.text('Sun')).dx,
        lessThan(tester.getCenter(find.text('Mon')).dx),
      );
    });

    testWidgets('that are busy have a bar clear of their disc, and say so', (
      tester,
    ) async {
      useMacLayout(tester);
      await openSingle(tester, dayLoad: (day) => day.day == 10 ? 2 : 0);
      final bar = find.byWidgetPredicate(
        (w) =>
            w is SizedBox &&
            w.width == PickerMetrics.busyBarSize.width &&
            w.height == PickerMetrics.busyBarSize.height,
      );
      expect(bar, findsNWidgets(2), reason: 'September 10, October 10');
      final top = tester.getRect(gridDay(10)).top;
      expect(tester.getRect(bar.first).top, top + PickerMetrics.busyBarTop);
      expect(PickerMetrics.busyBarTop, greaterThan(PickerMetrics.cellHeight));
      final l10n = lookupAppLocalizations(const Locale('en'));
      final semantics = tester.ensureSemantics();
      expect(
        find.semantics.byPredicate(
          (node) =>
              node.label.contains('September 10, 2026') &&
              node.label.contains(l10n.datePickerBusyDay),
          describeMatch: (_) => 'the busy day',
        ),
        findsOne,
      );
      semantics.dispose();
    });

    testWidgets('tell a screen reader that they are buttons, and which is '
        'picked', (tester) async {
      useMacLayout(tester);
      await openSingle(tester, last: d(2026, 9, 27));
      for (final (day, isPicked, isOn) in [
        (25, true, true),
        (10, false, true),
        (28, false, false),
      ]) {
        final node = tester.getSemantics(gridDay(day));
        final data = node.getSemanticsData();
        expect(data.label, contains('September $day, 2026'));
        expect(data.flagsCollection.isButton, isTrue);
        expect(
          node,
          isPicked
              ? isSemantics(isSelected: true)
              : isSemantics(isSelected: false),
        );
        expect(
          data.flagsCollection.isEnabled,
          isOn ? Tristate.none : Tristate.isFalse,
        );
      }
    });

    testWidgets('between the ends of a span have a band as high as the discs', (
      tester,
    ) async {
      useMacLayout(tester);
      await openRange(
        tester,
        range: (start: d(2026, 9, 9), end: d(2026, 9, 11)),
      );
      expect(cellOf(tester, 9).isSelected, isTrue);
      expect(cellOf(tester, 10).isSelected, isFalse);
      expect(cellOf(tester, 11).isSelected, isTrue);
      final band = find.descendant(
        of: find.ancestor(of: gridDay(10), matching: find.byType(Stack)).first,
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).color?.a ==
                  PickerMetrics.rangeWash,
        ),
      );
      expect(band, findsNWidgets(2));
      final cell = tester.getRect(gridDay(10));
      expect(tester.getRect(band.first).topLeft, cell.topLeft);
      expect(tester.getRect(band.last).right, moreOrLessEquals(cell.right));
      expect(tester.getSize(band.first).height, PickerMetrics.cellHeight);
    });
  });

  group('one date or several', () {
    testWidgets('the switch stays where it was clicked, near the end of the '
        'window too', (tester) async {
      useMacLayout(tester, surface: const Size(1280, 640));
      await openCounted(tester, at: Alignment.bottomLeft);
      final at = tester.getRect(several);
      await click(tester, several);
      expect(tester.getRect(several), at);
      expect(find.byType(FormActionRow), findsOneWidget);
      expect(tester.getRect(popover).bottom, lessThanOrEqualTo(640));
      await click(tester, one);
      expect(tester.getRect(several), at);
    });

    testWidgets('several answer by Save alone', (tester) async {
      useMacLayout(tester);
      final answer = await openCounted(tester);
      await click(tester, several);
      await click(tester, gridDay(10));
      expect(answer.times, 0);
      await click(tester, byId(SemanticsIds.datePickerSave));
      expect(answer.value, {d(2026, 9, 10), d(2026, 9, 25)});
    });

    testWidgets('the repeat is under the days, and its dates in the list', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await openMulti(tester);
      await click(tester, find.byType(FormActionRow));
      expect(tester.takeException(), isNull);
      final l10n = lookupAppLocalizations(const Locale('en'));
      await click(tester, find.text(l10n.datePickerRepeatApply(3)));
      await clickOutside(tester);
      expect(answer.value, {
        d(2026, 9, 25),
        d(2026, 10, 25),
        d(2026, 11, 25),
        d(2026, 12, 25),
      });
    });
  });

  group('left by a click outside', () {
    testWidgets('it keeps the dates as Save would', (tester) async {
      useMacLayout(tester);
      final answer = await openMulti(tester);
      await click(tester, gridDay(10));
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect(answer.value, {d(2026, 9, 10), d(2026, 9, 25)});
      expect(answer.times, 1);
    });

    testWidgets('it keeps the span as Apply would', (tester) async {
      useMacLayout(tester);
      final answer = await openRange(tester);
      final now = DateTime.now();
      await click(tester, gridDay(15));
      await clickOutside(tester);
      final day = d(now.year, now.month, 15);
      expect(answer.value, (start: day, end: day));
    });

    testWidgets('untouched, or only looked through, it answers nothing', (
      tester,
    ) async {
      useMacLayout(tester);
      var multi = await openMulti(tester);
      await click(tester, find.byIcon(next));
      await click(tester, byId(SemanticsIds.datePickerView('list')));
      await clickOutside(tester);
      expect((multi.times, multi.value), (1, null));

      multi = await openMulti(tester);
      await click(tester, gridDay(10));
      await click(tester, gridDay(10));
      await clickOutside(tester);
      expect((multi.times, multi.value), (1, null));

      final range = await openRange(
        tester,
        range: (start: d(2026, 9, 9), end: d(2026, 9, 11)),
      );
      await click(tester, find.byIcon(next));
      await clickOutside(tester);
      expect((range.times, range.value), (1, null));
    });

    testWidgets('with Save off it answers nothing, and no date where none is '
        'allowed', (tester) async {
      useMacLayout(tester);
      for (final allowEmpty in [false, true]) {
        final answer = await openMulti(tester, allowEmpty: allowEmpty);
        await click(tester, gridDay(25));
        await clickOutside(tester);
        expect(answer.value, allowEmpty ? isEmpty : isNull);
        expect(answer.times, 1);
      }
    });

    testWidgets('one date that the keys only went to is not answered', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await openSingle(tester);
      await press(tester, LogicalKeyboardKey.arrowRight);
      await clickOutside(tester);
      expect((answer.times, answer.value), (1, null));
    });

    testWidgets('its ✕ drops what it holds', (tester) async {
      useMacLayout(tester);
      final answer = await openMulti(tester);
      await click(tester, gridDay(10));
      await click(tester, byId(SemanticsIds.datePickerCancel));
      expect((answer.times, answer.value), (1, null));
    });
  });

  group('its title', () {
    Future<void> openStep(WidgetTester tester) =>
        click(tester, find.text(titleOf(tester)));

    testWidgets('opens month and year in its place, and ← and Esc go back', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await openSingle(tester);
      final window = tester.getRect(popover);
      for (var way = 0; way < 2; way++) {
        await openStep(tester);
        expect(find.byType(MonthYearPickerSheet), findsOneWidget);
        expect(popover, findsOneWidget);
        expect(tester.getRect(popover).topLeft, window.topLeft);
        expect(find.byIcon(Icons.close_rounded), findsNothing);
        if (way == 0) {
          await click(tester, find.byIcon(Icons.arrow_back_rounded));
        } else {
          await press(tester, LogicalKeyboardKey.escape);
        }
        expect(find.byType(MonthYearPickerSheet), findsNothing);
        expect(titleOf(tester), 'September 2026');
        expect(tester.getRect(popover), window);
      }
      expect(answer.times, 0);
    });

    testWidgets('a month of it brings the grid there with the day picked, and '
        'answers nothing', (tester) async {
      useMacLayout(tester);
      final answer = await openSingle(tester);
      await openStep(tester);
      await click(tester, byId(SemanticsIds.monthYearMonth(2)));
      expect(titleOf(tester), 'February 2026');
      expect(cellOf(tester, 25).isSelected, isTrue);
      expect(answer.times, 0);
      await click(tester, gridDay(25));
      expect(answer.value, d(2026, 2, 25));
    });

    testWidgets('of several dates it only turns the grid', (tester) async {
      useMacLayout(tester);
      await openMulti(tester);
      await openStep(tester);
      await click(tester, byId(SemanticsIds.monthYearMonth(2)));
      expect(titleOf(tester), 'February 2026');
      expect(cellOf(tester, 25).isSelected, isFalse);
    });

    testWidgets('a month sets the date where the setting says so', (
      tester,
    ) async {
      useMacLayout(tester);
      await tester.runAsync(() async {
        final settings = await SettingsService.getInstance();
        await settings.setDatePickerWheelSetsDate(true);
      });
      final answer = await openSingle(tester);
      await openStep(tester);
      await click(tester, byId(SemanticsIds.monthYearMonth(2)));
      expect(popover, findsNothing);
      expect(answer.value, d(2026, 2, 25));
      expect(answer.times, 1);
    });

    testWidgets('a click outside from there closes both, and keeps the dates '
        'picked before', (tester) async {
      useMacLayout(tester);
      final answer = await openMulti(tester);
      await click(tester, gridDay(10));
      await openStep(tester);
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect(answer.value, {d(2026, 9, 10), d(2026, 9, 25)});
      expect(answer.times, 1);
    });
  });
}

/// What came back from a window, and how often.
class _Answer<T> {
  T? value;
  int times = 0;
}
