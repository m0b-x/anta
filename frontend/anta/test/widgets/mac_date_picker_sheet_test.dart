import 'dart:ui' show PointerDeviceKind, SemanticsAction, Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart' show TableCalendar;

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_bounds.dart';
import 'package:anta/constants/picker_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/date_range.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/marker_contrast.dart';
import 'package:anta/widgets/app_dialogs.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/month_year_picker_sheet.dart';
import 'package:anta/widgets/picker_cell.dart';
import 'package:anta/widgets/second_click_area.dart';
import 'package:anta/widgets/year_month_tile.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/window_guidelines.dart';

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

  /// Whether [view]'s side of the switch has the keys.
  bool isOnSwitch(String view) {
    final label = byId(SemanticsIds.datePickerView(view)).evaluate().single;
    return Focus.of(label).hasPrimaryFocus;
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
    bool hasClickArea = true,
    bool dark = false,
  }) async {
    final answer = _Answer<T>();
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
          // The app's own, which tells a click that opens a window from a key.
          child: hasClickArea ? SecondClickArea(child: child!) : child!,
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
    bool hasClickArea = true,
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
    hasClickArea: hasClickArea,
  );

  Future<_Answer<Set<DateTime>>> openCounted(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    double zoom = 1,
    Alignment at = Alignment.topLeft,
    DateTime? day,
    CalendarAppearance appearance = const CalendarAppearance(),
    bool dark = false,
  }) => open(
    tester,
    (anchor) => CalendarDatePickerSheet.pickOneOrSeveral(
      anchor,
      anchor: anchor,
      initialDate: day ?? d(2026, 9, 25),
      firstDate: CalendarBounds.earliest,
      lastDate: CalendarBounds.latest,
      appearance: appearance,
    ),
    locale: locale,
    zoom: zoom,
    at: at,
    dark: dark,
  );

  Future<_Answer<Set<DateTime>>> openMulti(
    WidgetTester tester, {
    Set<DateTime>? days,
    bool allowEmpty = false,
    bool hasAnchor = true,
    bool byKey = false,
  }) => open(
    tester,
    (anchor) => CalendarDatePickerSheet.pickMulti(
      anchor,
      anchor: hasAnchor ? anchor : null,
      initialSelection: days ?? {d(2026, 9, 25)},
      firstDate: CalendarBounds.earliest,
      lastDate: CalendarBounds.latest,
      appearance: const CalendarAppearance(),
      allowEmpty: allowEmpty,
    ),
    byKey: byKey,
  );

  Future<_Answer<DateRange>> openRange(
    WidgetTester tester, {
    DateRange? range,
    bool byKey = false,
    CalendarAppearance appearance = const CalendarAppearance(),
  }) => open(
    tester,
    (anchor) => CalendarDatePickerSheet.pickRange(
      anchor,
      anchor: anchor,
      initialRange: range,
      firstDate: CalendarBounds.earliest,
      lastDate: CalendarBounds.latest,
      appearance: appearance,
    ),
    byKey: byKey,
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
      await clickOutside(tester);
      await openMulti(tester);
      // With no switch over it, Clear has the 6 it stands over its line.
      expect(tester.getSize(popover), const Size(320, 474));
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

  for (final (zoom, isFromMonth) in [(1.0, false), (1.3, false), (2.0, true)]) {
    testWidgets('the month and year of a window for one date, and the way back, '
        'leave its top where it was, at $zoom', (tester) async {
      useMacLayout(tester, surface: const Size(700, 480));
      await open(
        tester,
        (anchor) => CalendarDatePickerSheet.pickSingle(
          anchor,
          anchor: anchor,
          initialDate: d(2026, 9, 25),
          firstDate: CalendarBounds.earliest,
          lastDate: CalendarBounds.latest,
          appearance: const CalendarAppearance(),
        ),
        zoom: zoom,
        at: Alignment.center,
      );
      final first = tester.getRect(popover);
      await click(tester, find.text(titleOf(tester)));
      expect(find.byType(MonthYearPickerSheet), findsOneWidget);
      final step = tester.getRect(popover);
      expect(step.topLeft, first.topLeft);
      // Or nothing here would be placed for the step.
      expect(step.height > first.height, isFromMonth);
      await click(tester, byId(SemanticsIds.monthYearClose));
      expect(find.byType(MonthYearPickerSheet), findsNothing);
      expect(tester.getRect(popover), first);
    });
  }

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

    testWidgets('and a screen reader\'s press in the same frame answer once', (
      tester,
    ) async {
      useMacLayout(tester);
      // Nothing else keeps the second from the window: a click would find the
      // navigator deaf until the next frame, and a key has gone to the row.
      final answer = await openSingle(tester, hasClickArea: false);
      final other = tester.getSemantics(gridDay(17));
      await tester.tap(gridDay(10), kind: PointerDeviceKind.mouse);
      other.owner!.performAction(other.id, SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect((answer.times, answer.value), (1, d(2026, 9, 10)));
      expect(find.text('open'), findsOneWidget, reason: 'the page is there');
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

    testWidgets('⇞ and ⇟ reach February 29 and leave it', (tester) async {
      useMacLayout(tester);
      await openSingle(tester, day: d(2028, 1, 31));
      for (final (key, day, title) in const [
        (LogicalKeyboardKey.pageDown, '29', 'February 2028'),
        (LogicalKeyboardKey.pageDown, '29', 'March 2028'),
        (LogicalKeyboardKey.pageUp, '29', 'February 2028'),
        (LogicalKeyboardKey.pageUp, '29', 'January 2028'),
      ]) {
        await press(tester, key);
        expect((lineOn(tester), titleOf(tester)), (day, title));
      }
    });

    testWidgets('and the chevrons go to the first and the last day there is', (
      tester,
    ) async {
      useMacLayout(tester);
      for (final (day, title, chevron, out, back) in [
        (
          d(1900, 1, 1),
          'January 1900',
          previous,
          const [
            LogicalKeyboardKey.arrowLeft,
            LogicalKeyboardKey.arrowUp,
            LogicalKeyboardKey.pageUp,
          ],
          next,
        ),
        (
          d(2100, 12, 31),
          'December 2100',
          next,
          const [
            LogicalKeyboardKey.arrowRight,
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.pageDown,
          ],
          previous,
        ),
      ]) {
        final answer = await openSingle(tester, day: day, byKey: true);
        expect(find.byType(PickerCell), findsNWidgets(6 * 7));
        expect(pagerOf(tester, chevron), isNull);
        for (final key in out) {
          await press(tester, key);
          expect((lineOn(tester), titleOf(tester)), ('${day.day}', title));
        }
        await click(tester, find.byIcon(back));
        expect(pagerOf(tester, chevron), isNotNull);
        await click(tester, find.byIcon(chevron));
        expect((titleOf(tester), pagerOf(tester, chevron)), (title, null));
        // November has cut the 31st.
        await press(tester, out.first);
        await press(tester, LogicalKeyboardKey.enter);
        expect((answer.times, answer.value), (1, day));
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
        final answer = await openSingle(tester, byKey: true);
        await press(tester, key);
        expect(answer.value, d(2026, 9, 25));
        expect(answer.times, 1);
      });

      testWidgets('${key.keyLabel.trim().isEmpty ? 'Space' : key.keyLabel} '
          'after a click answers no day that shows no line', (tester) async {
        useMacLayout(tester);
        final answer = await openSingle(tester);
        for (var month = 0; month < 3; month++) {
          await click(tester, find.byIcon(next));
        }
        expect((titleOf(tester), lineOn(tester)), ('December 2026', null));
        await press(tester, key);
        expect(answer.times, 0);
        expect((titleOf(tester), lineOn(tester)), ('December 2026', '25'));
        await press(tester, key);
        expect((answer.times, answer.value), (1, d(2026, 12, 25)));
      });
    }

    testWidgets('with ⌘, ⌥ or ⌃ act on nothing, nor does an arrow with ⇧', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await openSingle(tester, byKey: true);
      const arrows = [
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowDown,
      ];
      const others = [
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.numpadEnter,
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.pageUp,
        LogicalKeyboardKey.pageDown,
      ];
      for (final (modifier, keys) in const [
        (LogicalKeyboardKey.metaLeft, [...arrows, ...others]),
        (LogicalKeyboardKey.altLeft, [...arrows, ...others]),
        (LogicalKeyboardKey.controlLeft, [...arrows, ...others]),
        (LogicalKeyboardKey.shiftLeft, arrows),
      ]) {
        for (final key in keys) {
          await press(tester, key, with_: modifier);
          expect(
            (popover.evaluate().length, titleOf(tester), lineOn(tester)),
            (1, 'September 2026', '25'),
            reason: '${modifier.keyLabel} ${key.keyLabel}',
          );
        }
      }
      expect(answer.times, 0);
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

    testWidgets('of several dates are Done at ↩ and a click on the day at '
        'Space', (tester) async {
      useMacLayout(tester);
      for (final key in [
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.numpadEnter,
      ]) {
        final answer = await openMulti(tester, byKey: true);
        expect(lineOn(tester), '25');
        await press(tester, key);
        expect(answer.times, 1);
        expect(answer.value, {d(2026, 9, 25)});
      }

      final answer = await openMulti(tester, byKey: true);
      await press(tester, LogicalKeyboardKey.space);
      expect(cellOf(tester, 25).isSelected, isFalse);
      await press(tester, LogicalKeyboardKey.enter);
      expect(popover, findsOneWidget, reason: 'Done is off');
      expect(cellOf(tester, 25).isSelected, isFalse);
      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.space);
      await press(tester, LogicalKeyboardKey.enter);
      expect(answer.times, 1);
      expect(answer.value, {d(2026, 9, 26)});
    });

    for (final key in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
    ]) {
      testWidgets('after clicked dates the first ${key.keyLabel} is Done', (
        tester,
      ) async {
        useMacLayout(tester);
        final answer = await openMulti(tester);
        for (final day in [10, 11, 12]) {
          await click(tester, gridDay(day));
        }
        expect(lineOn(tester), isNull);
        await press(tester, key);
        expect(answer.times, 1);
        expect(answer.value, {
          for (final day in [10, 11, 12, 25]) d(2026, 9, day),
        });

        final span = await openRange(
          tester,
          range: (start: d(2026, 9, 1), end: d(2026, 9, 2)),
        );
        await click(tester, gridDay(10));
        await click(tester, gridDay(18));
        await press(tester, key);
        expect(span.times, 1);
        expect(span.value, (start: d(2026, 9, 10), end: d(2026, 9, 18)));
      });

      testWidgets('after a click ${key.keyLabel} does nothing while Done is '
          'off', (tester) async {
        useMacLayout(tester);
        final answer = await openMulti(tester);
        await click(tester, gridDay(25));
        await press(tester, key);
        expect((answer.times, lineOn(tester)), (0, null));
        expect(cellOf(tester, 25).isSelected, isFalse);
      });
    }

    testWidgets('leave ↩ and Space to the switch that has them', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await openMulti(tester, byKey: true);
      await press(
        tester,
        LogicalKeyboardKey.tab,
        with_: LogicalKeyboardKey.shiftLeft,
      );
      for (var tab = 0; tab < 12 && !isOnSwitch('year'); tab++) {
        await press(
          tester,
          LogicalKeyboardKey.tab,
          with_: LogicalKeyboardKey.shiftLeft,
        );
      }
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.byType(YearMonthTile), findsWidgets);
      expect(answer.times, 0);
    });

    testWidgets(
      'are not the grid\'s as it comes back with them on the switch',
      (tester) async {
        useMacLayout(tester);
        await openMulti(tester, byKey: true);
        expect(lineOn(tester), '25');
        await click(tester, byId(SemanticsIds.datePickerView('year')));
        for (var tab = 0; tab < 20 && !isOnSwitch('month'); tab++) {
          await press(tester, LogicalKeyboardKey.tab);
        }
        await press(tester, LogicalKeyboardKey.space);
        expect(titleOf(tester), 'September 2026');
        expect(isOnSwitch('month'), isTrue);
        expect(lineOn(tester), isNull);
      },
    );

    testWidgets('pick a span from end to end', (tester) async {
      useMacLayout(tester);
      final answer = await openRange(tester, byKey: true);
      final now = DateTime.now();
      await press(tester, LogicalKeyboardKey.enter);
      expect(popover, findsOneWidget, reason: 'there is no span to apply');
      await press(tester, LogicalKeyboardKey.space);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.space);
      await press(tester, LogicalKeyboardKey.enter);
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

  testWidgets('a span\'s band on a neighbouring month\'s days fades as their '
      'text does, and its end there does not', (tester) async {
    useMacLayout(tester);
    await openRange(
      tester,
      range: (start: d(2026, 9, 24), end: d(2026, 10, 4)),
      appearance: const CalendarAppearance(highlightWeekends: true),
    );
    double bandOn(Finder day) => tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.ancestor(of: day, matching: find.byType(Stack)).first,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).borderRadius ==
                      BorderRadius.zero,
            ),
          ),
        )
        .map((box) => (box.decoration as BoxDecoration).color!.a)
        .toSet()
        .single;
    expect(bandOn(gridDay(29)), moreOrLessEquals(PickerMetrics.rangeWash));
    expect(
      bandOn(gridDay(1, isOutside: true)),
      moreOrLessEquals(
        PickerMetrics.rangeWash * PickerMetrics.outsideTextAlpha,
        epsilon: 0.001,
      ),
    );

    Color inkOf(Finder day) => tester
        .widget<Text>(find.descendant(of: day, matching: find.byType(Text)))
        .style!
        .color!;
    final ground = AppTheme.lightScheme.pageGround;
    final accent = cellOf(tester, 29).accent;
    for (final (day, band) in [
      // Saturdays: in the band, in it beyond the month, and beyond both.
      (gridDay(26), PickerMetrics.rangeWash),
      (gridDay(3, isOutside: true), bandOn(gridDay(3, isOutside: true))),
      (gridDay(10, isOutside: true), 0.0),
    ]) {
      final ink = inkOf(day);
      expect(ink.a, 1, reason: 'the ink is what is painted');
      expect(
        MarkerContrast.contrastRatio(
          ink.computeLuminance(),
          Color.alphaBlend(
            accent.withValues(alpha: band),
            ground,
          ).computeLuminance(),
        ),
        greaterThanOrEqualTo(4.49),
        reason: '$day',
      );
    }

    final end = gridDay(4, isOutside: true);
    expect(inkOf(end), CalendarDayCell.onAccent(accent));
    expect(
      find.descendant(of: end, matching: find.byType(Opacity)),
      findsNothing,
    );
  });

  group('the year and the list', () {
    /// [target] is whole inside the view that scrolls under the switch.
    void expectWhole(WidgetTester tester, Finder target) {
      final view = tester.getRect(
        find.ancestor(of: target, matching: find.byType(Scrollable)).first,
      );
      final at = tester.getRect(target);
      expect(at.top, greaterThanOrEqualTo(view.top));
      expect(at.bottom, lessThanOrEqualTo(view.bottom));
    }

    Finder tile(String label) =>
        find.byWidgetPredicate((w) => w is YearMonthTile && w.label == label);
    Future<void> openView(WidgetTester tester, String view) =>
        click(tester, byId(SemanticsIds.datePickerView(view)));

    for (final (day, label) in [
      (d(2026, 2, 3), 'Feb'),
      (d(2026, 9, 25), 'Sep'),
      (d(2026, 12, 31), 'Dec'),
    ]) {
      testWidgets('the year opens with the picked date\'s month in sight: '
          '$label', (tester) async {
        useMacLayout(tester);
        await openMulti(tester, days: {day});
        final window = tester.getRect(popover);
        await openView(tester, 'year');
        expectWhole(tester, tile(label));
        expect(tester.getRect(popover), window);
        // In sight as it opens, and then it is left where it is scrolled to.
        final at = tester.getRect(tile(label));
        await click(tester, find.byIcon(previous));
        expect(tester.getRect(tile(label)), at);
      });
    }

    testWidgets('the year opens with today\'s month where no date is picked', (
      tester,
    ) async {
      useMacLayout(tester);
      await openRange(tester);
      await openView(tester, 'year');
      expectWhole(tester, tile(DateFormat.MMM('en').format(DateTime.now())));
    });

    testWidgets('the list opens with the picked date\'s row in sight', (
      tester,
    ) async {
      useMacLayout(tester);
      await openMulti(
        tester,
        days: {for (var day = 1; day <= 30; day++) d(2026, 9, day)},
      );
      await click(tester, gridDay(25));
      await click(tester, gridDay(25));
      final window = tester.getRect(popover);
      await openView(tester, 'list');
      final row = find.ancestor(
        of: find.text('Fri, Sep 25'),
        matching: find.byType(FormPickerRow),
      );
      expectWhole(tester, row);
      expect(tester.getRect(popover), window);
      await click(
        tester,
        find.descendant(of: row, matching: find.byIcon(Icons.close_rounded)),
      );
      expect(row, findsNothing);
      expect(find.text('Thu, Sep 24').hitTestable(), findsOneWidget);
    });

    testWidgets('a span is picked by the months of the year', (tester) async {
      useMacLayout(tester);
      final answer = await openRange(
        tester,
        range: (start: d(2026, 1, 5), end: d(2026, 1, 9)),
      );
      await openView(tester, 'year');
      await click(tester, tile('Feb'));
      await tester.ensureVisible(tile('Apr'));
      await tester.pumpAndSettle();
      await click(tester, tile('Apr'));
      expect(find.byType(YearMonthTile), findsWidgets);
      await click(tester, byId(SemanticsIds.datePickerSave));
      expect(answer.value, (start: d(2026, 1, 5), end: d(2026, 4, 30)));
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

    for (final locale in AppLocalizations.supportedLocales) {
      for (final zoom in const [1.0, 1.3, 2.0]) {
        testWidgets('the window stays where it opened, in '
            '${locale.languageCode} at $zoom', (tester) async {
          useMacLayout(tester);
          // At the window's end, where it has to be placed for its tallest.
          await openCounted(
            tester,
            locale: locale,
            zoom: zoom,
            at: Alignment.bottomLeft,
          );
          final top = tester.getRect(popover).top;
          final at = tester.getRect(several);
          await click(tester, several);
          expect(tester.getRect(popover).top, moreOrLessEquals(top));
          expect(tester.getRect(popover).bottom, moreOrLessEquals(792));
          expect(tester.getRect(several), rectMoreOrLessEquals(at));
        });
      }
    }

    for (final zoom in const [0.85, 1.0, 2.0]) {
      testWidgets('Clear stands on the summary\'s first line at $zoom', (
        tester,
      ) async {
        useMacLayout(tester);
        await openCounted(tester, zoom: zoom);
        await click(tester, several);
        final l10n = lookupAppLocalizations(const Locale('en'));
        void expectOnFirstLine() {
          final summary = tester.getRect(
            find.descendant(
              of: find.byType(FormCaptionSlot),
              matching: find.byWidgetPredicate(
                (w) => w is RichText && w.text.toPlainText().trim().isNotEmpty,
              ),
            ),
          );
          expect(
            tester.getRect(find.text(l10n.datePickerClear)).center.dy,
            moreOrLessEquals(
              summary.top + FormMetrics.captionLineHeight * zoom / 2,
              epsilon: 1,
            ),
          );
        }

        expectOnFirstLine();
        for (final day in [10, 11, 12, 13, 14, 15]) {
          await click(tester, gridDay(day));
        }
        expectOnFirstLine();
      });
    }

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

  for (final dark in [false, true]) {
    for (final zoom in const [1.0, 2.0]) {
      testWidgets('meets the guidelines at $zoom, ${dark ? 'dark' : 'light'}, '
          'with one date and with several', (tester) async {
        useMacLayout(tester);
        // The month of today, in which another day is picked.
        final now = DateTime.now();
        await openCounted(
          tester,
          day: d(now.year, now.month, now.day == 10 ? 11 : 10),
          appearance: const CalendarAppearance(
            highlightWeekends: true,
            showWeekNumbers: true,
          ),
          zoom: zoom,
          dark: dark,
        );
        await expectMeetsGuidelines(tester);
        await click(tester, several);
        await expectMeetsGuidelines(tester);
      });
    }
  }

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

    testWidgets('the day it lands on is ringed once, clear of its disc', (
      tester,
    ) async {
      useMacLayout(tester);
      await openSingle(tester);
      await openStep(tester);
      await tester.tap(
        byId(SemanticsIds.monthYearMonth(2)),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await tester.pump();
      final ring = find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).shape == BoxShape.circle,
      );
      expect(ring, findsOneWidget);
      final disc = tester.getRect(
        find
            .descendant(of: gridDay(25), matching: find.byType(DecoratedBox))
            .first,
      );
      expect(tester.getRect(ring).center, disc.center);
      expect(tester.getRect(ring).width, greaterThan(disc.width));
      await tester.pumpAndSettle();
      expect(ring, findsNothing);
    });

    /// A date typed in the second step.
    Future<void> typeDate(WidgetTester tester, String date) async {
      await openStep(tester);
      await tester.enterText(find.byType(TextField), date);
    }

    /// ↩ in its field, as the platform tells of it.
    Future<void> submit(WidgetTester tester) async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    testWidgets('left with a date it gives the keys to the grid, at that day', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await openSingle(tester, byKey: true);
      await typeDate(tester, '01/09/2030');
      // The key that is pressed there, which no click came after.
      await press(tester, LogicalKeyboardKey.capsLock);
      await submit(tester);
      expect((titleOf(tester), lineOn(tester)), ('September 2030', '1'));
      await press(tester, LogicalKeyboardKey.enter);
      expect((answer.times, answer.value), (1, d(2030, 9, 1)));
    });

    testWidgets('by a click it gives them there without a line', (
      tester,
    ) async {
      useMacLayout(tester);
      for (final byMonth in [true, false]) {
        final answer = await openSingle(tester, byKey: true);
        await openStep(tester);
        if (!byMonth) {
          await tester.enterText(find.byType(TextField), '25/02/2026');
        }
        await click(
          tester,
          byId(
            byMonth
                ? SemanticsIds.monthYearMonth(2)
                : SemanticsIds.monthYearApply,
          ),
        );
        expect((titleOf(tester), lineOn(tester)), ('February 2026', null));
        await press(tester, LogicalKeyboardKey.enter);
        expect((answer.times, lineOn(tester)), (0, '25'));
        await press(tester, LogicalKeyboardKey.enter);
        expect((answer.times, answer.value), (1, d(2026, 2, 25)));
      }
    });

    testWidgets('of several dates too: ↩ is Done and the day is not picked', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await openMulti(tester, byKey: true);
      await typeDate(tester, '01/09/2030');
      await press(tester, LogicalKeyboardKey.capsLock);
      await submit(tester);
      expect((titleOf(tester), lineOn(tester)), ('September 2030', '1'));
      await press(tester, LogicalKeyboardKey.space);
      await press(tester, LogicalKeyboardKey.enter);
      expect(answer.value, {d(2026, 9, 25), d(2030, 9, 1)});
    });

    testWidgets('left by Esc it gives the keys back to the title', (
      tester,
    ) async {
      useMacLayout(tester);
      await openSingle(tester, byKey: true);
      await openStep(tester);
      await press(tester, LogicalKeyboardKey.escape);
      expect(lineOn(tester), isNull);
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.byType(MonthYearPickerSheet), findsOneWidget);
    });

    testWidgets('a date typed there and applied is kept by a click outside, '
        'and dropped by Esc and ✕', (tester) async {
      useMacLayout(tester);
      for (final (typed, day) in [
        ('01/09/2030', d(2030, 9, 1)),
        // The day it opened on, which nobody had chosen before.
        ('25/09/2026', d(2026, 9, 25)),
      ]) {
        final ways = <(Future<void> Function(), DateTime?)>[
          (() => clickOutside(tester), day),
          (() => press(tester, LogicalKeyboardKey.escape), null),
          (() => click(tester, byId(SemanticsIds.datePickerCancel)), null),
        ];
        for (final (leave, kept) in ways) {
          final answer = await openSingle(tester);
          await typeDate(tester, typed);
          await submit(tester);
          expect(answer.times, 0);
          // The title's, under the pointer still, which takes the first Esc.
          Tooltip.dismissAllToolTips();
          await tester.pumpAndSettle();
          await leave();
          expect(popover, findsNothing);
          expect((answer.times, answer.value), (1, kept));
        }
      }
    });

    testWidgets('a date typed there is kept by a click outside both', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await openSingle(tester);
      await typeDate(tester, '01/09/2030');
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect((answer.times, answer.value), (1, d(2030, 9, 1)));
    });

    testWidgets('a month clicked there is a look at it: a click outside keeps '
        'nothing, nor a date typed before', (tester) async {
      useMacLayout(tester);
      for (final isTypedBefore in [false, true]) {
        final answer = await openSingle(tester);
        if (isTypedBefore) {
          await typeDate(tester, '01/09/2030');
          await submit(tester);
        }
        await openStep(tester);
        await click(tester, byId(SemanticsIds.monthYearMonth(2)));
        await clickOutside(tester);
        expect(popover, findsNothing);
        expect((answer.times, answer.value), (1, null));
      }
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

      final typed = await openSingle(tester);
      await typeDate(tester, '01/09/2030');
      await submit(tester);
      expect(popover, findsNothing);
      expect((typed.times, typed.value), (1, d(2030, 9, 1)));

      final left = await openSingle(tester);
      await typeDate(tester, '01/09/2030');
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect((left.times, left.value), (1, d(2030, 9, 1)));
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

  testWidgets('without an anchor ⌘↩ is its Done as well', (tester) async {
    useMacLayout(tester);
    final answer = await openMulti(tester, hasAnchor: false);
    expect(byId(SemanticsIds.panel), findsOneWidget);
    await click(tester, gridDay(25));
    await press(
      tester,
      LogicalKeyboardKey.enter,
      with_: LogicalKeyboardKey.metaLeft,
    );
    expect(byId(SemanticsIds.panel), findsOneWidget, reason: 'Done is off');
    await click(tester, gridDay(10));
    await click(tester, byId(SemanticsIds.datePickerView('list')));
    await press(
      tester,
      LogicalKeyboardKey.enter,
      with_: LogicalKeyboardKey.metaLeft,
    );
    expect(byId(SemanticsIds.panel), findsNothing);
    expect(answer.times, 1);
    expect(answer.value, {d(2026, 9, 10)});
  });

  group('Esc held', () {
    late final question = byId(SemanticsIds.unsavedDialog);

    /// A form with a draft, and a row of it that opens the window.
    Future<void> openForm(WidgetTester tester) async {
      await open<void>(
        tester,
        (anchor) => showFormSheet<void>(
          anchor,
          kind: FormSheetKind.form,
          builder: (form) => FormSheetFrame(
            chrome: const FormSheetHandle(),
            isClean: () => false,
            onDismiss: () => Navigator.of(form).pop(),
            onLeave: () async {
              final isDropped = await AppDialogs.confirmDiscard(form);
              if (isDropped && form.mounted) Navigator.of(form).pop();
            },
            body: [
              FormPickerRow(
                label: 'date',
                onOpen: (anchor) => CalendarDatePickerSheet.pickSingle(
                  anchor,
                  anchor: anchor,
                  initialDate: d(2026, 9, 25),
                  firstDate: CalendarBounds.earliest,
                  lastDate: CalendarBounds.latest,
                  appearance: const CalendarAppearance(),
                ),
              ),
            ],
          ),
        ),
      );
    }

    Future<void> hold(WidgetTester tester) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      for (var repeat = 0; repeat < 6; repeat++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
        await tester.pump(const Duration(milliseconds: 80));
      }
    }

    Future<void> letGo(WidgetTester tester) async {
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }

    testWidgets('closes one window for each press, and asks once', (
      tester,
    ) async {
      useMacLayout(tester);
      await openForm(tester);
      await click(tester, find.text('date'));
      await click(tester, find.text(titleOf(tester)));
      expect(find.byType(MonthYearPickerSheet), findsOneWidget);

      await hold(tester);
      expect(find.byType(MonthYearPickerSheet), findsNothing);
      expect(popover, findsOneWidget);
      expect(question, findsNothing);
      await letGo(tester);

      await hold(tester);
      expect(popover, findsNothing);
      expect(question, findsNothing);
      await letGo(tester);

      await hold(tester);
      expect(question, findsOneWidget, reason: 'and it stays');
      await letGo(tester);

      await hold(tester);
      expect(question, findsNothing, reason: 'and it does not come again');
      expect(byId(SemanticsIds.panel), findsOneWidget);
      await letGo(tester);
    });
  });
}

/// What came back from a window, and how often.
class _Answer<T> {
  T? value;
  int times = 0;
}
