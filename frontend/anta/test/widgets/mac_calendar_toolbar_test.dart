import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/import_export/import_export_state.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/calendar_templates.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/event_template.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/sidebar_hidden.dart';
import 'package:anta/widgets/calendar_month_header.dart';
import 'package:anta/widgets/calendar_toolbar.dart';
import 'package:anta/widgets/event_editor_sheet.dart';
import 'package:anta/widgets/filter_preset_sheet.dart';
import 'package:anta/widgets/month_year_picker_sheet.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';
import 'support/seated_calendar_harness.dart';
import 'support/shell_harness.dart';

/// The Mac Calendar's toolbar, its header and its commands
/// (`docs/macos-calendar-spec.md` §1 and §2).
///
/// In the phone's own font, which stands in for the system's: what gives way
/// goes by the words' widths, and the test font draws every letter a square.
/// The system's is up to a tenth wider, so the exact turning points are pinned
/// on widths handed in.
void main() {
  final calendar = SeatedCalendar.register();
  final en = lookupAppLocalizations(const Locale('en'));

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  const wide = SeatedCalendar.wide;
  const small = SeatedCalendar.small;
  const month = CalendarFormat.month;
  const twoWeeks = CalendarFormat.twoWeeks;
  const week = CalendarFormat.week;

  final bar = find.byType(CalendarToolbar);
  final formatSwitch = find.byType(SegmentedButton<CalendarFormat>);
  final editor = find.byType(EventEditorSheet);

  Finder title(Locale locale) => find.descendant(
    of: bar,
    matching: find.text(lookupAppLocalizations(locale).calendar),
  );

  Finder inAdd(Type type) =>
      find.descendant(of: calendar.add, matching: find.byType(type));

  SemanticsData semantics(WidgetTester tester, Finder target) =>
      tester.getSemantics(target).getSemanticsData();

  group('what gives way', () {
    /// Of a bar with 22 before and 12 after it and a trailing group of 236:
    /// the add button's 100, four buttons of 28 and what stands between them.
    CalendarToolbarFit fit(double width) => fitCalendarToolbar(
      width: width,
      centre: width / 2,
      start: 22,
      end: 12,
      titleWidth: 60,
      switchWidth: 200,
      addWidth: 100,
    );
    const group = 28 + 4 + 28 + 4 + 28 + 8 + 100 + 8 + 28;

    ({bool title, bool saved, bool day}) kept(double width) {
      final (
        :hasTitle,
        :hasSavedFilters,
        :namesDay,
        switchStart: _,
        switchWidth: _,
      ) = fit(
        width,
      );
      return (title: hasTitle, saved: hasSavedFilters, day: namesDay);
    }

    test('goes in the order of the spec, each at the last width that holds '
        'it', () {
      const all = 22 + 60 + 12 + 200 + 12 + group + 12;
      expect(kept(all + 0.0), (title: true, saved: true, day: true));
      expect(kept(all - 1.0), (title: false, saved: true, day: true));
      const untitled = all - 72;
      expect(kept(untitled + 0.0), (title: false, saved: true, day: true));
      expect(kept(untitled - 1.0), (title: false, saved: false, day: true));
      const unsaved = untitled - 32;
      expect(kept(unsaved + 0.0), (title: false, saved: false, day: true));
      expect(kept(unsaved - 1.0), (title: false, saved: false, day: false));
    });

    test('the switch stands in the centre of the bar while 12 are kept on both '
        'sides of it, and leaves it for the group before anything goes', () {
      expect(fit(1000).switchStart, 400);
      // Half of the switch, 12, the group and 12 more are half of 720.
      const pushed = 720.0;
      expect(fit(pushed).switchStart, pushed / 2 - 100);
      expect(fit(pushed - 10).switchStart, pushed - 10 - 12 - group - 12 - 200);
      expect(fit(pushed - 10).hasTitle, isTrue);
      expect(fit(22 + 60 + 12 + 200 + 12 + group + 12).switchStart, 94);
    });

    test('a bar too narrow for what never goes takes it from the switch', () {
      const least = 22 + 200 + 12 + (group - 32 - 72) + 12;
      expect(fit(least + 0.0).switchWidth, 200);
      expect(fit(least - 30.0).switchWidth, 170);
      expect(fit(100).switchWidth, 0);
    });

    /// What is in the bar as it is drawn.
    ({bool title, bool saved, bool day}) drawn(Locale locale) => (
      title: title(locale).evaluate().isNotEmpty,
      saved: calendar
          .byId(SemanticsIds.calendarSavedFiltersOpen)
          .evaluate()
          .isNotEmpty,
      day: inAdd(Text).evaluate().isNotEmpty,
    );

    const everything = (title: true, saved: true, day: true);
    const untitled = (title: false, saved: true, day: true);
    const unsaved = (title: false, saved: false, day: true);
    for (final (code, zoom, expected) in [
      ('en', 1.0, everything),
      ('de', 1.0, everything),
      ('ro', 1.0, untitled),
      ('en', 1.3, untitled),
      ('de', 1.3, untitled),
      ('ro', 1.3, unsaved),
      ('en', 2.0, untitled),
      ('de', 2.0, untitled),
      ('ro', 2.0, unsaved),
    ]) {
      testWidgets('at 700 x 480 in $code at a text zoom of $zoom the bar keeps '
          '$expected, and what never goes is whole', (tester) async {
        final locale = Locale(code);
        expect(
          await calendar.pump(
            tester,
            surface: small,
            locale: locale,
            zoom: zoom,
          ),
          isEmpty,
        );
        expect(drawn(locale), expected);
        for (final id in [
          SemanticsIds.calendarFilterOpen,
          SemanticsIds.calendarMore,
          SemanticsIds.calendarDayColumnToggle,
        ]) {
          expect(tester.getSize(calendar.byId(id)), const Size(28, 28));
        }
        // The switch keeps its words at their own size.
        expect(tester.getSize(formatSwitch).height, 28);
        for (final label in tester.renderObjectList<RenderFittedBox>(
          find.descendant(of: formatSwitch, matching: find.byType(FittedBox)),
        )) {
          expect(
            label.size.width,
            greaterThanOrEqualTo(label.child!.size.width),
          );
        }
      });
    }

    for (final surface in [const Size(1000, 800), wide]) {
      for (final code in ['en', 'de', 'ro']) {
        for (final zoom in [1.0, 2.0]) {
          testWidgets('at ${surface.width.round()} in $code at a text zoom of '
              '$zoom nothing goes', (tester) async {
            final locale = Locale(code);
            expect(
              await calendar.pump(
                tester,
                surface: surface,
                locale: locale,
                zoom: zoom,
              ),
              isEmpty,
            );
            expect(drawn(locale), everything);
          });
        }
      }
    }

    testWidgets('Saved filters is then the first entry of More, with its glyph '
        'and its words, and opens them', (tester) async {
      const locale = Locale('ro');
      final ro = lookupAppLocalizations(locale);
      await calendar.pump(tester, surface: small, locale: locale, zoom: 2);
      expect(drawn(locale), unsaved);
      await calendar.click(tester, calendar.byId(SemanticsIds.calendarMore));
      final entry = calendar.byId(SemanticsIds.calendarSavedFiltersOpen);
      expect(entry, findsOneWidget);
      expect(find.text(ro.filterPresetsTitle), findsOneWidget);
      expect(find.byIcon(Icons.bookmarks_outlined), findsOneWidget);
      expect(
        tester.getRect(entry).top,
        lessThan(
          tester.getRect(calendar.byId(SemanticsIds.calendarAlertsOpen)).top,
        ),
      );
      await calendar.click(tester, entry);
      expect(find.byType(FilterPresetSheet), findsOneWidget);
    });

    testWidgets('More has no such entry while the button is in the bar', (
      tester,
    ) async {
      await calendar.pump(tester);
      await calendar.click(tester, calendar.byId(SemanticsIds.calendarMore));
      expect(
        calendar.byId(SemanticsIds.calendarSavedFiltersOpen),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.bookmarks_outlined), findsOneWidget);
    });
  });

  group('the bar', () {
    testWidgets("its title starts at a seated bar's 22, its switch stands in "
        'its centre and its toggle ends 12 before its edge', (tester) async {
      await calendar.pump(tester);
      expect(tester.getRect(title(const Locale('en'))).left, 241 + 22);
      final at = tester.getRect(formatSwitch);
      expect(at.center.dx, moreOrLessEquals((241 + 1280) / 2, epsilon: 0.5));
      expect((at.top, at.height), (12, 28));
      expect(
        tester
            .getRect(calendar.byId(SemanticsIds.calendarDayColumnToggle))
            .right,
        moreOrLessEquals(1280 - 12, epsilon: 0.01),
      );
      final heading = semantics(tester, title(const Locale('en')));
      expect(heading.flagsCollection.isHeader, isTrue);
      expect(heading.headingLevel, 1);
      expect(heading.hasAction(SemanticsAction.tap), isFalse);
    });

    testWidgets("with the sidebar away its title keeps clear of the window's "
        'buttons, and its switch stands in the centre of the window', (
      tester,
    ) async {
      await calendar.pump(tester);
      AppCommands.instance.invoke(AppCommandId.hideSidebar);
      await calendar.settle(tester);
      expect(tester.getRect(title(const Locale('en'))).left, 127);
      expect(
        tester.getCenter(formatSwitch).dx,
        moreOrLessEquals(640, epsilon: 0.5),
      );
    });

    for (final surface in [wide, small]) {
      testWidgets('nothing in it moves at ${surface.width.round()} when a day '
          'is picked or the day column goes', (tester) async {
        await calendar.pump(tester, surface: surface);
        List<Rect> parts() => [
          tester.getRect(formatSwitch),
          for (final id in [
            SemanticsIds.calendarSavedFiltersOpen,
            SemanticsIds.calendarFilterOpen,
            SemanticsIds.calendarMore,
            SemanticsIds.calendarAddEvent,
            SemanticsIds.calendarDayColumnToggle,
          ])
            tester.getRect(calendar.byId(id)),
        ];
        final before = parts();
        final now = DateTime.now();
        final today = DateTime.utc(now.year, now.month, now.day);
        for (final (day, label) in [
          (SeatedCalendar.one, 'Jun 11'),
          (SeatedCalendar.may, 'May 14'),
          (today, en.upcomingToday),
          (
            DateTime.utc(today.year, today.month, today.day + 1),
            en.upcomingTomorrow,
          ),
        ]) {
          await calendar.dispatch(tester, SeatedCalendar.select(day));
          expect(
            find.descendant(of: calendar.add, matching: find.text(label)),
            findsOneWidget,
          );
          expect(parts(), before);
        }
        DayColumnHidden.instance.value = true;
        await calendar.settle(tester);
        expect(parts(), before);
      });
    }

    testWidgets('the add button says its day in full and opens a new event '
        'on it', (tester) async {
      await calendar.pump(tester);
      final data = semantics(tester, calendar.add);
      const words = 'Add event, Wednesday, June 18, 2025';
      expect((data.label, data.tooltip), (words, words));
      expect(data.flagsCollection.isButton, isTrue);
      await calendar.click(tester, calendar.add);
      expect(
        tester.widget<EventEditorSheet>(editor).defaultDate,
        SeatedCalendar.june,
      );
    });

    testWidgets('a filter puts its count over the glyph, clear of it, inside '
        'the bar', (tester) async {
      await calendar.pump(tester);
      await calendar.dispatch(
        tester,
        const ChangeCalendarFilters(
          filters: CalendarGridFilters(timing: CalendarEventTiming.timed),
        ),
      );
      final badge = tester.widget<Badge>(
        find.descendant(of: bar, matching: find.byType(Badge)),
      );
      expect(badge.offset, ShellMetrics.toolbarBadgeOffset);
      expect(
        tester.getRect(find.descendant(of: bar, matching: find.text('1'))).top,
        greaterThanOrEqualTo(0),
      );
    });

    /// The bar alone in the Mac's layout, as it stands before the calendar
    /// has loaded, or with [day].
    Future<void> pumpBar(
      WidgetTester tester, {
      DateTime? day,
      double width = 1000,
    }) async {
      useMacLayout(tester, surface: Size(width, 480));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            appBar: AppBar(
              automaticallyImplyLeading: false,
              titleSpacing: 0,
              title: CalendarToolbar(
                format: month,
                onFormatSelected: day == null ? null : (_) {},
                selectedDay: day,
                appearance: const CalendarAppearance(),
                onAdd: (_) {},
                savedFilters: const SizedBox.square(dimension: 28),
                filter: const SizedBox.square(dimension: 28),
                more: ({required withSavedFilters}) => SizedBox.square(
                  key: ValueKey(withSavedFilters),
                  dimension: 28,
                ),
                dayColumnToggle: const SizedBox.square(
                  key: ValueKey('toggle'),
                  dimension: 28,
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('as it narrows, its title goes, then Saved filters into More, '
        'then the day, and nothing ever overflows', (tester) async {
      final seen = <(bool, bool, bool)>[];
      for (var width = 800.0; width >= 300; width -= 4) {
        await pumpBar(tester, day: SeatedCalendar.june, width: width);
        final parts = (
          title(const Locale('en')).evaluate().isNotEmpty,
          find.byKey(const ValueKey(false)).evaluate().isNotEmpty,
          find.text('Jun 18').evaluate().isNotEmpty,
        );
        if (seen.isEmpty || seen.last != parts) seen.add(parts);
      }
      expect(seen, [
        (true, true, true),
        (false, true, true),
        (false, false, true),
        (false, false, false),
      ]);
    });

    testWidgets('with no day yet the add button is its glyph alone, disabled, '
        'in the place it keeps, and so is the switch', (tester) async {
      await pumpBar(tester);
      final add = find.byType(FilledButton);
      expect(tester.widget<FilledButton>(add).onPressed, isNull);
      expect(tester.getSize(add), const Size(28, 28));
      expect(
        find.descendant(of: add, matching: find.byType(Text)),
        findsNothing,
      );
      expect(
        tester.getRect(add).right + 8,
        tester.getRect(find.byKey(const ValueKey('toggle'))).left,
      );
      expect(
        tester
            .widget<SegmentedButton<CalendarFormat>>(formatSwitch)
            .onSelectionChanged,
        isNull,
      );
      final centre = tester.getCenter(formatSwitch);

      await tester.pumpWidget(const SizedBox());
      await pumpBar(tester, day: SeatedCalendar.june);
      expect(tester.getSize(add).width, greaterThan(28));
      expect(tester.getCenter(formatSwitch), centre);
    });

    testWidgets('the keys draw a line round the add button, outside its fill', (
      tester,
    ) async {
      await pumpBar(tester, day: SeatedCalendar.june);
      BorderSide side() =>
          tester
                  .widget<Material>(
                    find.descendant(
                      of: find.byType(FilledButton),
                      matching: find.byType(Material),
                    ),
                  )
                  .shape!
              is OutlinedBorder
          ? (tester
                        .widget<Material>(
                          find.descendant(
                            of: find.byType(FilledButton),
                            matching: find.byType(Material),
                          ),
                        )
                        .shape!
                    as OutlinedBorder)
                .side
          : BorderSide.none;
      expect(side(), BorderSide.none);
      for (var i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      }
      await tester.pumpAndSettle();
      expect(side().color, AppTheme.light().colorScheme.onSurface);
      expect(
        (side().width, side().strokeInset, side().strokeOutset),
        (2, -2, 4),
      );
    });
  });

  group('the header', () {
    Text name(WidgetTester tester) => tester.widget<Text>(
      find
          .descendant(
            of: calendar.byId(SemanticsIds.calendarMonthTitle),
            matching: find.byType(Text),
          )
          .first,
    );

    testWidgets("its month starts under the page's title, its group ends 12 "
        'before the grid does, with 4 between', (tester) async {
      await calendar.pump(tester);
      final text = tester.getRect(find.text('June 2025'));
      expect(text.left, 241 + 22);
      expect(name(tester).style!.fontSize, 22);
      final target = tester.getRect(
        find
            .descendant(
              of: find.byType(CalendarMonthHeader),
              matching: find.byType(InkWell),
            )
            .first,
      );
      expect((target.left, target.height), (241 + 14, 36));
      final previous = tester.getRect(calendar.previous);
      final today = tester.getRect(calendar.byId(SemanticsIds.calendarToday));
      final next = tester.getRect(calendar.next);
      expect(next.right, 960 - 12);
      expect(today.right + 4, next.left);
      expect(previous.right + 4, today.left);
      for (final part in [target, previous, today, next]) {
        expect(part.center.dy, 52 + 22);
      }

      final data = semantics(
        tester,
        calendar.byId(SemanticsIds.calendarMonthTitle),
      );
      expect(
        (data.label, data.tooltip),
        ('June 2025', en.monthYearPickerTitle),
      );
      expect(data.headingLevel, 2);
      expect(data.flagsCollection.isButton, isTrue);
    });

    for (final (zoom, code, form) in [
      (1.0, 'en', 'June 2025'),
      (1.0, 'de', 'Juni 2025'),
      (1.3, 'en', 'Jun 2025'),
      (1.3, 'de', 'Juni 2025'),
      (2.0, 'ro', 'iun. 2025'),
    ]) {
      testWidgets('at 700 at a text zoom of $zoom in $code it reads "$form", '
          "and all twelve months have one form", (tester) async {
        final locale = Locale(code);
        await calendar.pump(tester, surface: small, locale: locale, zoom: zoom);
        expect(name(tester).data, form);
        final full = zoom == 1.0;
        final format = full ? DateFormat.yMMMM(code) : DateFormat.yMMM(code);
        for (var i = 1; i <= 12; i++) {
          final day = DateTime.utc(2025, i, 10);
          expect(
            await layoutErrorsDuring(
              () => calendar.dispatch(tester, SeatedCalendar.select(day)),
            ),
            isEmpty,
          );
          expect(name(tester).data, format.format(day));
          // Said in full in either form, and never cut.
          expect(
            semantics(
              tester,
              calendar.byId(SemanticsIds.calendarMonthTitle),
            ).label,
            DateFormat.yMMMM(code).format(day),
          );
          expect(
            tester
                .renderObject<RenderParagraph>(
                  find
                      .descendant(
                        of: calendar.byId(SemanticsIds.calendarMonthTitle),
                        matching: find.byType(RichText),
                      )
                      .first,
                )
                .didExceedMaxLines,
            isFalse,
          );
        }
      });
    }

    testWidgets("the month's net is the first to go", (tester) async {
      useMacLayout(tester);
      Future<void> pumpAt(double width) => tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: CalendarMonthHeader(
                  month: SeatedCalendar.june,
                  net: (text: 'Δ +1,250.00', color: Colors.green),
                  onPickDate: () {},
                  onPrevious: () {},
                  onToday: () {},
                  onNext: () {},
                ),
              ),
            ),
          ),
        ),
      );
      ({bool net, bool full}) shown() => (
        net: find.text('Δ +1,250.00').evaluate().isNotEmpty,
        full: find.text('June 2025').evaluate().isNotEmpty,
      );
      final seen = <({bool net, bool full})>[];
      for (var width = 720.0; width >= 240; width -= 5) {
        await pumpAt(width);
        if (seen.isEmpty || seen.last != shown()) seen.add(shown());
      }
      expect(seen, [
        (net: true, full: true),
        (net: false, full: true),
        (net: false, full: false),
      ]);
    });

    testWidgets('two clicks on Next in one turn of the page go two months on', (
      tester,
    ) async {
      await calendar.pump(tester);
      final at = tester.getCenter(calendar.next);
      await tester.tapAt(at, kind: PointerDeviceKind.mouse);
      await calendar.waitFor(
        tester,
        () => calendar.state.focusedDay.month == 7,
      );
      await calendar.frame(tester, const Duration(milliseconds: 60));
      await tester.tapAt(at, kind: PointerDeviceKind.mouse);
      await calendar.settle(tester);
      expect(calendar.state.focusedDay, DateTime.utc(2025, 8));
      expect(calendar.cell(DateTime.utc(2025, 8, 15)), findsOneWidget);
      expect(name(tester).data, 'August 2025');
    });

    testWidgets('the weekdays stand in 24 at 11, and the week numbers, when '
        "on, in a column of 28 on the line of the days' numbers", (
      tester,
    ) async {
      await calendar.real(
        tester,
        () => calendar.settings.setCalendarShowWeekNumbers(true),
      );
      expect(await calendar.pump(tester), isEmpty);
      final monday = tester.widget<Text>(find.text('Mon'));
      expect(monday.style!.fontSize, 11);
      expect(tester.getRect(find.text('Mon')).center.dy, closeTo(96 + 12, 1));
      expect(
        tester.getRect(calendar.cell(DateTime.utc(2025, 6, 16))).left,
        241 + 28,
      );
      final number = find.descendant(
        of: calendar.table,
        matching: find.text('25'),
      );
      // The 25th day too: the week's number is the one before the days.
      final weekNumber = number
          .evaluate()
          .map((element) {
            final box = element.renderObject! as RenderBox;
            return box.localToGlobal(box.size.center(Offset.zero));
          })
          .reduce((a, b) => a.dx < b.dx ? a : b);
      expect(weekNumber.dx, closeTo(241 + 14, 1));
      expect(
        weekNumber.dy,
        closeTo(
          tester
              .getRect(
                find.descendant(
                  of: calendar.cell(DateTime.utc(2025, 6, 17)),
                  matching: find.text('17'),
                ),
              )
              .center
              .dy,
          1,
        ),
      );
    });
  });

  group('the commands', () {
    AppCommandBinding? command(AppCommandId id) =>
        AppCommands.instance.bindingOf(id);

    const ids = [
      AppCommandId.newEvent,
      AppCommandId.newEventFromTemplate,
      AppCommandId.exportEvents,
      AppCommandId.showMonth,
      AppCommandId.showTwoWeeks,
      AppCommandId.showWeek,
      AppCommandId.hideDayColumn,
      AppCommandId.goToToday,
      AppCommandId.goToPrevious,
      AppCommandId.goToNext,
      AppCommandId.goToDate,
    ];

    Future<void> run(WidgetTester tester, AppCommandId id) async {
      AppCommands.instance.invoke(id);
      await calendar.settle(tester);
    }

    setUp(() {
      CalendarTemplates.updateCache(const [
        EventTemplate(id: 'swim', name: 'Swim', categoryId: 'gym'),
        EventTemplate(id: 'run', name: 'Run', categoryId: 'gym', sortOrder: 1),
      ]);
    });
    tearDown(CalendarTemplates.resetCache);

    testWidgets('are answered while the page is shown, disabled under a panel, '
        'and by nobody while another page covers it', (tester) async {
      await calendar.pump(tester);
      Map<AppCommandId, bool?> enabled() => {
        for (final id in ids) id: command(id)?.read().isEnabled,
      };
      expect(enabled(), {for (final id in ids) id: true});

      await calendar.click(tester, calendar.add);
      expect(editor, findsOneWidget);
      expect(enabled(), {for (final id in ids) id: false});
      final before = calendar.state;
      for (final id in ids) {
        await run(tester, id);
      }
      expect(calendar.state, before);
      expect(DayColumnHidden.instance.value, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await calendar.settle(tester);
      expect(enabled(), {for (final id in ids) id: true});

      calendar.shell.cover(const StubPage('over'));
      await calendar.settle(tester);
      expect(enabled(), {for (final id in ids) id: null});
    });

    testWidgets('the formats change the grid and check the one it is in, and '
        'the menu is told', (tester) async {
      await calendar.pump(tester);
      var told = 0;
      void listen() => told++;
      AppCommands.instance.addListener(listen);
      addTearDown(() => AppCommands.instance.removeListener(listen));
      const formats = {
        AppCommandId.showMonth: month,
        AppCommandId.showTwoWeeks: twoWeeks,
        AppCommandId.showWeek: week,
      };
      for (final id in [
        AppCommandId.showTwoWeeks,
        AppCommandId.showWeek,
        AppCommandId.showMonth,
      ]) {
        final before = told;
        await run(tester, id);
        expect(calendar.state.format, formats[id]);
        expect(
          tester.widget<SegmentedButton<CalendarFormat>>(formatSwitch).selected,
          {formats[id]},
        );
        for (final other in formats.keys) {
          expect(command(other)!.isChecked(), other == id);
        }
        expect(told, greaterThan(before));
      }
    });

    for (final (format, next) in [
      (month, DateTime.utc(2025, 7)),
      (twoWeeks, DateTime.utc(2025, 7, 2)),
      (week, DateTime.utc(2025, 6, 25)),
    ]) {
      testWidgets('Next and Previous turn ${format.name} and leave the '
          'selected day', (tester) async {
        await calendar.pump(tester, format: format);
        await run(tester, AppCommandId.goToNext);
        expect(calendar.state.focusedDay, next);
        await run(tester, AppCommandId.goToPrevious);
        expect(calendar.cell(SeatedCalendar.june), findsOneWidget);
        await run(tester, AppCommandId.goToPrevious);
        expect(calendar.cell(SeatedCalendar.june), findsNothing);
        expect(calendar.selected, SeatedCalendar.june);
      });
    }

    testWidgets('Previous stops at the first month there is', (tester) async {
      await calendar.pump(tester, day: DateTime.utc(1900, 1, 10));
      await run(tester, AppCommandId.goToPrevious);
      expect(calendar.state.focusedDay, DateTime.utc(1900));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Today selects today, and Go to Date opens Pick a date', (
      tester,
    ) async {
      await calendar.pump(tester);
      await run(tester, AppCommandId.goToToday);
      final now = DateTime.now();
      expect(calendar.selected, DateTime.utc(now.year, now.month, now.day));
      await run(tester, AppCommandId.goToDate);
      expect(find.byType(MonthYearPickerSheet), findsOneWidget);
    });

    testWidgets('New Event opens the form for the selected day', (
      tester,
    ) async {
      await calendar.pump(tester, day: SeatedCalendar.one);
      await run(tester, AppCommandId.newEvent);
      expect(
        tester.widget<EventEditorSheet>(editor).defaultDate,
        SeatedCalendar.one,
      );
    });

    testWidgets('New Event from Template lists the templates and stamps one '
        'onto the selected day; with none it is disabled', (tester) async {
      await calendar.pump(tester, day: SeatedCalendar.one);
      final lines = command(AppCommandId.newEventFromTemplate)!.read().children;
      expect(lines.map((line) => line.label), ['Swim', 'Run']);
      lines.last.invoke();
      await calendar.waitFor(
        tester,
        () => calendar.state.allEvents.any((event) => event.title == 'Run'),
      );
      await calendar.settle(tester);
      final added = calendar.state.allEvents.singleWhere(
        (event) => event.title == 'Run',
      );
      expect(added.startDate, SeatedCalendar.one);
      expect(find.text(en.eventCreatedFromTemplate('Run')), findsOneWidget);
      await calendar.click(tester, find.text(en.undo));
      expect(
        calendar.state.allEvents.any((event) => event.title == 'Run'),
        isFalse,
      );

      CalendarTemplates.resetCache();
      expect(
        command(AppCommandId.newEventFromTemplate)!.read().isEnabled,
        isFalse,
      );
    });

    testWidgets('Export Events starts the export of More, and is disabled '
        'without an event', (tester) async {
      await calendar.pump(tester);
      final bloc = BlocProvider.of<ImportExportBloc>(
        tester.element(calendar.page),
      );
      final started = <ImportExportOperation>[];
      final heard = bloc.stream.listen((state) {
        if (state is ImportExportInProgress) started.add(state.operation);
      });
      addTearDown(heard.cancel);
      await run(tester, AppCommandId.exportEvents);
      expect(started, [ImportExportOperation.exportCalendar]);

      for (final event in calendar.state.allEvents) {
        await calendar.dispatch(tester, DeleteCalendarEvent(eventId: event.id));
      }
      expect(calendar.state.allEvents, isEmpty);
      expect(command(AppCommandId.exportEvents)!.read().isEnabled, isFalse);
    });

    testWidgets('a linked view hears of a date reached by a command, as by the '
        'header', (tester) async {
      await calendar.real(
        tester,
        () => calendar.settings.setCalendarViewLinks(
          CalendarViewLinks.of([
            CalendarViewLink(
              CalendarViewPage.calendar,
              CalendarViewPage.overview,
              period: true,
            ),
          ]),
        ),
      );
      await calendar.pump(tester);
      final overview = LinkedDateFollower(CalendarViewPage.overview);
      for (final (go, expected) in [
        (AppCommandId.goToNext, DateTime.utc(2025, 7)),
        (AppCommandId.goToNext, DateTime.utc(2025, 8)),
        (AppCommandId.goToPrevious, DateTime.utc(2025, 7)),
      ]) {
        await run(tester, go);
        final day = overview.date!;
        expect((day.year, day.month), (expected.year, expected.month));
      }
      await run(tester, AppCommandId.goToToday);
      // Home: no date is shared, which every linked view reads as today.
      expect(overview.date, isNull);
      await calendar.click(tester, calendar.next);
      final now = DateTime.now();
      final day = overview.date!;
      expect(
        (day.year, day.month),
        (now.month == 12 ? now.year + 1 : now.year, now.month % 12 + 1),
      );
    });
  });

  group('meets the guidelines', () {
    for (final isDark in [false, true]) {
      for (final surface in [wide, small]) {
        testWidgets('of labels and contrast at ${surface.width.round()}, '
            '${isDark ? 'dark' : 'light'}', (tester) async {
          final handle = tester.ensureSemantics();
          await calendar.pump(tester, surface: surface, isDark: isDark);
          expect(
            Theme.of(tester.element(bar)).brightness,
            isDark ? Brightness.dark : Brightness.light,
          );
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          for (final part in [bar, find.byType(CalendarMonthHeader)]) {
            await expectLater(
              tester,
              meetsGuideline(
                CustomMinimumContrastGuideline(
                  finder: find.descendant(
                    of: part,
                    matching: find.byType(Text),
                  ),
                ),
              ),
            );
          }
          handle.dispose();
        });
      }
    }
  });
}
