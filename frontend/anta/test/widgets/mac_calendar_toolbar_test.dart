import 'dart:async';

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
import 'package:anta/constants/calendar_bounds.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/calendar_templates.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/event_template.dart';
import 'package:anta/models/upcoming_agenda_filters.dart';
import 'package:anta/pages/calendar_page.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/sidebar_hidden.dart';
import 'package:anta/widgets/calendar_header_menus.dart';
import 'package:anta/widgets/calendar_month_header.dart';
import 'package:anta/widgets/calendar_title_cell.dart';
import 'package:anta/widgets/calendar_toolbar.dart';
import 'package:anta/widgets/event_editor_sheet.dart';
import 'package:anta/widgets/filter_preset_sheet.dart';
import 'package:anta/widgets/month_year_picker_sheet.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';
import 'support/painted_color.dart';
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

    ({bool words, bool title, bool saved}) kept(double width) {
      final (
        :hasTitle,
        :hasSavedFilters,
        :hasAddWords,
        switchStart: _,
        switchWidth: _,
      ) = fit(
        width,
      );
      return (words: hasAddWords, title: hasTitle, saved: hasSavedFilters);
    }

    test('goes in the order of the spec, each at the last width that holds '
        'it', () {
      const all = 22 + 60 + 12 + 200 + 12 + group + 12;
      expect(kept(all + 0.0), (words: true, title: true, saved: true));
      expect(kept(all - 1.0), (words: false, title: true, saved: true));
      const wordless = all - 72;
      expect(kept(wordless + 0.0), (words: false, title: true, saved: true));
      expect(kept(wordless - 1.0), (words: false, title: false, saved: true));
      const untitled = wordless - 72;
      expect(kept(untitled + 0.0), (words: false, title: false, saved: true));
      expect(kept(untitled - 1.0), (words: false, title: false, saved: false));
    });

    test('the switch stands in the centre of the bar while 12 are kept on both '
        'sides of it, and leaves it for the group before anything goes', () {
      expect(fit(1000).switchStart, 400);
      // Half of the switch, 12, the group and 12 more are half of 720.
      const pushed = 720.0;
      expect(fit(pushed).switchStart, pushed / 2 - 100);
      expect(fit(pushed - 10).switchStart, pushed - 10 - 12 - group - 12 - 200);
      expect(fit(pushed - 10).hasAddWords, isTrue);
      expect(fit(22 + 60 + 12 + 200 + 12 + group + 12).switchStart, 94);
    });

    test('a bar too narrow for what never goes takes it from the switch', () {
      const least = 22 + 200 + 12 + (group - 32 - 72) + 12;
      expect(fit(least + 0.0).switchWidth, 200);
      expect(fit(least - 30.0).switchWidth, 170);
      expect(fit(100).switchWidth, 0);
    });

    /// What is in the bar as it is drawn.
    ({bool words, bool title, bool saved}) drawn(Locale locale) => (
      words: inAdd(Text).evaluate().isNotEmpty,
      title: title(locale).evaluate().isNotEmpty,
      saved: calendar
          .byId(SemanticsIds.calendarSavedFiltersOpen)
          .evaluate()
          .isNotEmpty,
    );

    const everything = (words: true, title: true, saved: true);
    const wordless = (words: false, title: true, saved: true);
    const untitled = (words: false, title: false, saved: true);
    const unsaved = (words: false, title: false, saved: false);
    for (final (code, zoom, expected) in [
      ('en', 1.0, everything),
      ('de', 1.0, wordless),
      ('ro', 1.0, wordless),
      ('en', 1.3, wordless),
      ('de', 1.3, wordless),
      ('ro', 1.3, untitled),
      ('en', 2.0, wordless),
      ('de', 2.0, wordless),
      ('ro', 2.0, untitled),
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
          final expected = surface != wide && code == 'ro' && zoom > 1
              ? wordless
              : everything;
          testWidgets('at ${surface.width.round()} in $code at a text zoom of '
              '$zoom the bar keeps $expected', (tester) async {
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
            expect(drawn(locale), expected);
          });
        }
      }
    }

    testWidgets('Saved filters is then the first entry of More, with its glyph '
        'and its words, and opens them', (tester) async {
      const locale = Locale('ro');
      final ro = lookupAppLocalizations(locale);
      // In less than any window has: longer words than these come to it.
      await calendar.pump(
        tester,
        surface: const Size(620, 480),
        locale: locale,
        zoom: 2,
      );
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

    testWidgets('its title gone for want of room, the page keeps its heading: '
        'spoken before the switch and after the button that shows the '
        'sidebar, and not drawn', (tester) async {
      const locale = Locale('ro');
      await calendar.pump(tester, surface: small, locale: locale, zoom: 1.3);
      expect(title(locale), findsNothing);
      final order = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.getSemanticsData(),
      ];
      // By its level: the grid and the sidebar's row are called the same.
      final at = order.indexWhere((node) => node.headingLevel == 1);
      expect(order[at].flagsCollection.isHeader, isTrue);
      expect(order[at].label, lookupAppLocalizations(locale).calendar);
      expect(
        order.indexWhere(
          (node) => node.identifier == SemanticsIds.shellSidebarShow,
        ),
        allOf(greaterThanOrEqualTo(0), lessThan(at)),
      );
      expect(
        order.indexWhere(
          (node) => node.identifier == SemanticsIds.calendarFormatMonth,
        ),
        greaterThan(at),
      );
      expect(order.where((node) => node.headingLevel == 1), hasLength(1));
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
        for (final day in [
          SeatedCalendar.one,
          SeatedCalendar.may,
          today,
          DateTime.utc(today.year, today.month, today.day + 1),
        ]) {
          await calendar.dispatch(tester, SeatedCalendar.select(day));
          expect(
            find.descendant(of: calendar.add, matching: find.text(en.addEvent)),
            findsOneWidget,
          );
          expect(
            tester.widget<Tooltip>(inAdd(Tooltip)).message,
            '${en.addEvent}, ${DateFormat.yMMMMEEEEd('en').format(day)}',
          );
          expect(parts(), before);
        }
        DayColumnHidden.instance.value = true;
        await calendar.settle(tester);
        expect(parts(), before);
      });
    }

    testWidgets('the add button says its day in full, once to a screen reader, '
        'and opens a new event on it', (tester) async {
      await calendar.pump(tester);
      final data = semantics(tester, calendar.add);
      const words = 'Add event, Wednesday, June 18, 2025';
      expect((data.label, data.tooltip), (words, ''));
      expect(tester.widget<Tooltip>(inAdd(Tooltip)).message, words);
      expect(data.flagsCollection.isButton, isTrue);
      await calendar.click(tester, calendar.add);
      expect(
        tester.widget<EventEditorSheet>(editor).defaultDate,
        SeatedCalendar.june,
      );
    });

    testWidgets('the add button says its day in the place of its words while '
        'the grid does not show it, and nothing moves for that', (
      tester,
    ) async {
      await calendar.pump(tester);
      String said() => tester.widget<Text>(inAdd(Text)).data!;
      List<Object> places() => [
        tester.getRect(calendar.add),
        tester.getCenter(formatSwitch),
      ];
      final before = places();
      expect(said(), en.addEvent);

      await calendar.click(tester, calendar.next);
      expect(said(), 'Jun 18');
      expect(places(), before);
      expect(
        semantics(tester, calendar.add).label,
        'Add event, Wednesday, June 18, 2025',
      );
      await calendar.click(tester, calendar.previous);
      expect(said(), en.addEvent);

      // By the week too, where the month stays.
      await calendar.dispatch(tester, ChangeCalendarFormat(format: week));
      await calendar.click(tester, calendar.next);
      expect(said(), 'Jun 18');
      await calendar.dispatch(
        tester,
        SeatedCalendar.select(DateTime.utc(2025, 6, 26)),
      );
      expect(said(), en.addEvent);
      expect(places(), before);

      // July has a faded cell for it.
      await calendar.dispatch(tester, ChangeCalendarFormat(format: month));
      await calendar.dispatch(
        tester,
        SeatedCalendar.select(DateTime.utc(2025, 6, 30)),
      );
      await calendar.click(tester, calendar.next);
      expect(calendar.state.focusedDay.month, 7);
      expect(said(), en.addEvent);
      await calendar.click(tester, calendar.next);
      expect(said(), 'Jun 30');
      expect(places(), before);
    });

    testWidgets('the add button keeps its words while the arrow keys turn the '
        'page to the next day of theirs', (tester) async {
      await calendar.pump(tester);
      await calendar.dispatch(
        tester,
        SeatedCalendar.select(DateTime.utc(2025, 6, 30)),
      );
      await calendar.tabToGrid(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await calendar.answer(tester);
      final seen = <String>{};
      for (var i = 0; i < 40; i++) {
        await calendar.frame(tester, const Duration(milliseconds: 16));
        seen.add(tester.widget<Text>(inAdd(Text)).data!);
      }
      await calendar.settle(tester);
      expect(calendar.selected, DateTime.utc(2025, 7, 7));
      expect(calendar.state.focusedDay.month, 7);
      expect(seen, {en.addEvent});
    });

    for (final (filters, count) in [
      (const CalendarGridFilters(timing: CalendarEventTiming.timed), 1),
      (
        // Every one there is.
        const CalendarGridFilters(
          hiddenCategoryIds: {'other'},
          priorities: {1},
          eventType: AgendaEventType.recurring,
          timing: CalendarEventTiming.timed,
          trackedOnly: true,
          linkedNotesOnly: true,
          moneyOnly: true,
          withDescriptionOnly: true,
          countedOnly: true,
          missedOnly: true,
          hideEnded: true,
          showHolidays: false,
          showFasting: false,
          showMoney: false,
        ),
        14,
      ),
    ]) {
      for (final zoom in [1.0, 2.0]) {
        testWidgets('a count of $count filters at a text zoom of $zoom leaves '
            "half of their glyph free, and More's three dots, and is whole", (
          tester,
        ) async {
          await calendar.pump(tester, zoom: zoom);
          await calendar.dispatch(
            tester,
            ChangeCalendarFilters(filters: filters),
          );
          final badge = find.descendant(of: bar, matching: find.byType(Badge));
          final pill = tester.getRect(
            find.descendant(of: badge, matching: find.byType(Container)),
          );
          final glyph = tester.getRect(
            find.descendant(of: badge, matching: find.byType(Icon)),
          );
          final more = tester.getRect(
            find.descendant(
              of: calendar.byId(SemanticsIds.calendarMore),
              matching: find.byType(Icon),
            ),
          );
          final figures = tester.getRect(
            find.descendant(of: badge, matching: find.text('$count')),
          );
          expect(pill.left, greaterThanOrEqualTo(glyph.center.dx));
          expect(pill.right, lessThan(more.center.dx - 2));
          expect(pill.expandToInclude(figures), pill);
          expect(pill.top, greaterThanOrEqualTo(0));
        });
      }
    }

    /// Pumps [appBar] alone, on a window of the Mac's of [width].
    Future<void> pumpAlone(
      WidgetTester tester,
      AppBar appBar, {
      double width = 1000,
      Locale? locale,
    }) {
      useMacLayout(tester, surface: Size(width, 480));
      return tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(appBar: appBar),
        ),
      );
    }

    /// The bar as it stands before the calendar has loaded, or with [day].
    Future<void> pumpBar(
      WidgetTester tester, {
      DateTime? day,
      bool isDayShown = true,
      double width = 1000,
      Widget? more,
      Locale? locale,
    }) => pumpAlone(
      tester,
      width: width,
      locale: locale,
      AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 0,
        title: CalendarToolbar(
          format: month,
          onFormatSelected: day == null ? null : (_) {},
          selectedDay: day,
          isDayShown: isDayShown,
          appearance: const CalendarAppearance(),
          onAdd: (_) {},
          savedFilters: const SizedBox.square(dimension: 28),
          filter: const SizedBox.square(dimension: 28),
          more: ({required withSavedFilters}) =>
              more ??
              SizedBox.square(key: ValueKey(withSavedFilters), dimension: 28),
          dayColumnToggle: const SizedBox.square(
            key: ValueKey('toggle'),
            dimension: 28,
          ),
        ),
      ),
    );

    testWidgets('More is as wide as a button beside it in any bar', (
      tester,
    ) async {
      await pumpAlone(
        tester,
        AppBar(
          actions: [
            IconButton(onPressed: () {}, icon: const Icon(Icons.search)),
            CalendarOverflowMenu(
              onAlerts: () {},
              onCategories: () {},
              onExport: () {},
              onGuide: () {},
              onSettings: () {},
            ),
          ],
        ),
      );
      final buttons = find.byType(IconButton);
      expect(buttons, findsNWidgets(2));
      expect(tester.getSize(buttons.first), const Size(28, 28));
      expect(tester.getSize(buttons.last), const Size(28, 28));
    });

    testWidgets('as it narrows, the words of its add button go, then its '
        'title, then Saved filters into More, and nothing ever overflows', (
      tester,
    ) async {
      final seen = <(bool, bool, bool)>[];
      for (var width = 800.0; width >= 300; width -= 4) {
        await pumpBar(tester, day: SeatedCalendar.june, width: width);
        final parts = (
          find.text(en.addEvent).evaluate().isNotEmpty,
          title(const Locale('en')).evaluate().isNotEmpty,
          find.byKey(const ValueKey(false)).evaluate().isNotEmpty,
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

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('no day in the place of its words is wider than they are, '
          'in ${locale.languageCode}', (tester) async {
        await pumpBar(tester, day: SeatedCalendar.june, locale: locale);
        final glyph = tester.getRect(inAdd(Icon));
        for (var month = 1; month <= 12; month++) {
          await pumpBar(
            tester,
            day: DateTime.utc(2025, month, 28),
            isDayShown: false,
            locale: locale,
          );
          final words = tester.getRect(inAdd(Text));
          final button = tester.getRect(find.byType(FilledButton));
          expect(
            words.right,
            lessThanOrEqualTo(button.right - 12),
            reason: '$month',
          );
          expect(
            tester.getRect(inAdd(Icon)).left,
            greaterThanOrEqualTo(glyph.left),
            reason: '$month',
          );
        }
      });
    }

    testWidgets('a part that goes leaves the others what they were, with the '
        'keys or an open menu', (tester) async {
      final more = PopupMenuButton<void>(
        padding: EdgeInsets.zero,
        itemBuilder: (_) => const [],
      );
      List<State> states() => [
        for (final part in [
          formatSwitch,
          find.byType(PopupMenuButton<void>),
          find.byType(FilledButton),
        ])
          tester.state(part),
      ];
      await pumpBar(tester, day: SeatedCalendar.june, width: 800, more: more);
      final before = states();
      for (var width = 796.0; width >= 300; width -= 4) {
        await pumpBar(
          tester,
          day: SeatedCalendar.june,
          width: width,
          more: more,
        );
        expect(states(), before, reason: 'at $width');
      }
    });

    testWidgets("on a page over the whole window it follows the window's "
        'buttons and the way back, and its switch stands in the middle of the '
        'window', (tester) async {
      const channel = MethodChannel(MacWindow.channelName);
      final messenger = tester.binding.defaultBinaryMessenger;
      Future<void> buttonsEndAt(double inset) =>
          messenger.handlePlatformMessage(
            MacWindow.channelName,
            channel.codec.encodeMethodCall(
              MethodCall(MacWindow.leadingInsetChangedMethod, inset),
            ),
            (_) {},
          );
      messenger.setMockMethodCallHandler(channel, (_) async => null);
      await calendar.real(
        tester,
        () => MacWindow.instance.attach(onClose: () async {}),
      );
      await buttonsEndAt(79);
      addTearDown(() async {
        await buttonsEndAt(0);
        messenger.setMockMethodCallHandler(channel, null);
        channel.setMethodCallHandler(null);
      });

      await calendar.pumpShell(tester);
      unawaited(
        calendar.shell.navigator.push(
          MaterialPageRoute<void>(builder: (_) => const CalendarPage()),
        ),
      );
      await calendar.waitFor(tester, () => bar.evaluate().isNotEmpty);
      await calendar.settle(tester);
      // The buttons and a gap of 12, then the way back's slot of 56.
      expect(tester.getCenter(find.byType(BackButton)).dx, 91 + 28);
      expect(tester.getRect(title(const Locale('en'))).left, 91 + 56 + 4);
      expect(
        tester.getCenter(formatSwitch).dx,
        moreOrLessEquals(640, epsilon: 0.5),
      );
      expect(
        tester
            .getRect(calendar.byId(SemanticsIds.calendarDayColumnToggle))
            .right,
        moreOrLessEquals(1280 - 12, epsilon: 0.01),
      );
    });

    testWidgets('with no day yet the add button is disabled as it stands, and '
        'so is the switch', (tester) async {
      await pumpBar(tester);
      final add = find.byType(FilledButton);
      expect(tester.widget<FilledButton>(add).onPressed, isNull);
      expect(
        find.descendant(of: add, matching: find.text(en.addEvent)),
        findsOneWidget,
      );
      final at = tester.getRect(add);
      expect(
        tester
            .widget<SegmentedButton<CalendarFormat>>(formatSwitch)
            .onSelectionChanged,
        isNull,
      );
      final centre = tester.getCenter(formatSwitch);

      await tester.pumpWidget(const SizedBox());
      await pumpBar(tester, day: SeatedCalendar.june);
      expect(tester.getRect(add), at);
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
                  onPickDate: (_) {},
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

    /// Clicks [target] and lets the turn it starts run for [forAsLong], short
    /// of the half-way at which the next page's month is the shown one.
    Future<void> clickInATurn(
      WidgetTester tester,
      Finder target, [
      Duration forAsLong = const Duration(milliseconds: 40),
    ]) async {
      await tester.tapAt(
        tester.getCenter(target),
        kind: PointerDeviceKind.mouse,
      );
      await calendar.answer(tester);
      await calendar.frame(tester);
      await calendar.frame(tester, forAsLong);
      await calendar.answer(tester);
    }

    testWidgets('three clicks on Next in one turn of the page go three months '
        'on, through each of them once', (tester) async {
      await calendar.pump(tester);
      final shown = <int>[];
      final heard = calendar.bloc.stream.listen((state) {
        final month = (state as CalendarPageLoaded).focusedDay.month;
        if (shown.isEmpty || shown.last != month) shown.add(month);
      });
      addTearDown(heard.cancel);
      for (var i = 0; i < 3; i++) {
        await clickInATurn(tester, calendar.next);
      }
      await calendar.settle(tester);
      expect(shown, [7, 8, 9]);
      expect(calendar.state.focusedDay, DateTime.utc(2025, 9));
      expect(calendar.cell(DateTime.utc(2025, 9, 15)), findsOneWidget);
      expect(name(tester).data, 'September 2025');

      // Counted from where the grid stands once the turn is over.
      await calendar.click(tester, calendar.previous);
      expect(name(tester).data, 'August 2025');
    });

    testWidgets('clicks past the last page there is move nothing and are not '
        'saved up: one on Previous at once goes back', (tester) async {
      final day = DateTime.utc(2100, 12, 20);
      await calendar.pump(tester, day: day);
      final at = tester.getRect(calendar.cell(day));
      for (var i = 0; i < 2; i++) {
        await clickInATurn(tester, calendar.next);
        expect(tester.getRect(calendar.cell(day)), at);
      }
      await clickInATurn(tester, calendar.previous);
      await calendar.settle(tester);
      expect(name(tester).data, 'November 2100');
    });

    testWidgets('a format chosen in a turn keeps the page it turns to', (
      tester,
    ) async {
      await calendar.pump(tester);
      await clickInATurn(tester, calendar.next);
      expect(
        calendar.state.focusedDay,
        SeatedCalendar.june,
        reason: 'the turn is not half-way yet',
      );
      await calendar.click(
        tester,
        calendar.byId(SemanticsIds.calendarFormatWeek),
      );
      final first = DateTime.utc(2025, 7);
      expect(calendar.state.format, CalendarFormat.week);
      expect(calendar.state.focusedDay, first);
      expect(calendar.cell(first), findsOneWidget);
      expect(calendar.selected, SeatedCalendar.june);
      // Its arrows count from there.
      await calendar.click(tester, calendar.next);
      expect(calendar.cell(DateTime.utc(2025, 7, 8)), findsOneWidget);
    });

    testWidgets('Today pressed while the page turns away from it brings it '
        'back', (tester) async {
      await calendar.pump(tester);
      final today = calendar.byId(SemanticsIds.calendarToday);
      await calendar.click(tester, today);
      final home = calendar.state;
      await clickInATurn(tester, calendar.next);
      expect(calendar.state, home, reason: 'the turn is not half-way yet');
      await clickInATurn(tester, today);
      await calendar.settle(tester);
      expect(calendar.state, home);
      expect(
        tester
            .widget<CalendarTitleCell>(calendar.cell(home.selectedDay))
            .isOutside,
        isFalse,
      );
    });

    testWidgets('Today pressed before a swipe away from it is half-way over '
        'brings it back too', (tester) async {
      await calendar.pump(tester);
      final today = calendar.byId(SemanticsIds.calendarToday);
      await calendar.click(tester, today);
      final home = calendar.state;
      final from = tester.getCenter(calendar.grid);
      final swipe = await tester.startGesture(from);
      for (var i = 1; i <= 8; i++) {
        await swipe.moveBy(
          const Offset(-25, 0),
          timeStamp: Duration(milliseconds: 8 * i),
        );
      }
      await calendar.frame(tester);
      await swipe.up(timeStamp: const Duration(milliseconds: 65));
      await calendar.frame(tester);
      expect(calendar.state, home, reason: 'the swipe is not half-way yet');
      await clickInATurn(tester, today);
      await calendar.settle(tester);
      expect(calendar.state, home);
      expect(
        tester
            .widget<CalendarTitleCell>(calendar.cell(home.selectedDay))
            .isOutside,
        isFalse,
      );
    });

    /// Selects [day] as a date picked does, whose page the package slides to
    /// by itself, and lets it run as [clickInATurn] does.
    Future<void> pickInATurn(WidgetTester tester, DateTime day) async {
      calendar.bloc.add(SeatedCalendar.select(day));
      await calendar.answer(tester);
      await calendar.frame(tester);
      await calendar.frame(tester, const Duration(milliseconds: 40));
      await calendar.answer(tester);
    }

    // The package comes to a date from the page beside it.
    for (final (isLater, from, shown, focused) in [
      (true, DateTime.utc(2025, 9, 10), 'July 2025', DateTime.utc(2025, 7)),
      (false, DateTime.utc(2025, 3, 10), 'May 2025', DateTime.utc(2025, 5)),
    ]) {
      testWidgets('an arrow clicked while the grid still comes to a date from '
          '${isLater ? 'a later' : 'an earlier'} month counts from the month '
          'of the date', (tester) async {
        await calendar.pump(tester, day: from);
        await pickInATurn(tester, SeatedCalendar.june);
        await clickInATurn(tester, isLater ? calendar.next : calendar.previous);
        await calendar.settle(tester);
        expect(name(tester).data, shown);
        expect(calendar.state.focusedDay, focused);
        expect(calendar.selected, SeatedCalendar.june);
        expect(
          calendar.cell(focused.add(const Duration(days: 14))),
          findsOneWidget,
          reason: 'the grid shows the month its header names',
        );
      });
    }

    testWidgets('one on Previous after two on Next, the second past the last '
        'page, goes back to the month they came from', (tester) async {
      await calendar.pump(tester, day: DateTime.utc(2100, 11, 10));
      await clickInATurn(tester, calendar.next);
      await clickInATurn(tester, calendar.next);
      await clickInATurn(tester, calendar.previous);
      await calendar.settle(tester);
      expect(name(tester).data, 'November 2100');
    });

    group('a page on its way comes to its month', () {
      final columnHidden = DayColumnHidden.instance;
      for (final (how, start, day) in [
        (
          'by an arrow',
          (WidgetTester tester) => clickInATurn(tester, calendar.next),
          DateTime.utc(2025, 7, 16),
        ),
        for (final (how, day) in [
          ('to a date of the next month', DateTime.utc(2025, 7, 16)),
          ('to a date years ahead', DateTime.utc(2031, 4, 16)),
        ])
          (how, (WidgetTester tester) => pickInATurn(tester, day), day),
      ]) {
        for (final isHidden in [false, true]) {
          testWidgets(
            '$how where the day column ${isHidden ? 'comes' : 'goes'} '
            'meanwhile',
            (tester) async {
              columnHidden.value = isHidden;
              await calendar.pump(tester);
              final width = tester.getSize(calendar.grid).width;
              await start(tester);
              columnHidden.value = !isHidden;
              await calendar.settle(tester);
              expect(tester.getSize(calendar.grid).width, isNot(width));
              expect(name(tester).data, DateFormat.yMMMM('en').format(day));
              expect(calendar.state.focusedDay.month, day.month);
              expect(calendar.cell(day), findsOneWidget);
            },
          );
        }
      }

      testWidgets('by a swipe, which settles where it was going', (
        tester,
      ) async {
        await calendar.pump(tester);
        final swipe = await tester.startGesture(
          tester.getCenter(calendar.grid),
        );
        for (var i = 0; i < 12; i++) {
          await swipe.moveBy(const Offset(-40, 0));
          await calendar.frame(tester);
        }
        await swipe.up();
        await calendar.frame(tester);
        columnHidden.value = true;
        await calendar.settle(tester);
        expect(name(tester).data, 'July 2025');
        expect(calendar.cell(DateTime.utc(2025, 7, 16)), findsOneWidget);
      });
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

    for (final format in [twoWeeks, week]) {
      for (final start in CalendarWeekStart.values) {
        testWidgets('Next turns ${format.name} from ${start.name} by one page '
            'whatever day is in focus', (tester) async {
          await calendar.real(
            tester,
            () => calendar.settings.setCalendarWeekStart(start),
          );
          await calendar.pump(tester, format: format);
          final days = format == week ? 7 : 14;
          for (var i = 0; i < days; i++) {
            final day = DateTime.utc(2025, 6, 9 + i);
            await calendar.dispatch(tester, SeatedCalendar.select(day));
            await run(tester, AppCommandId.goToNext);
            expect(
              calendar.state.focusedDay,
              DateTime.utc(2025, 6, 9 + i + days),
              reason: 'from $day',
            );
          }
        });
      }
    }

    for (final (format, start) in [
      (month, CalendarWeekStart.monday),
      (twoWeeks, CalendarWeekStart.monday),
      (week, CalendarWeekStart.monday),
      (week, CalendarWeekStart.sunday),
    ]) {
      for (final (id, day) in [
        (AppCommandId.goToPrevious, DateTime.utc(1900, 1, 10)),
        (AppCommandId.goToNext, DateTime.utc(2100, 12, 20)),
      ]) {
        testWidgets('${id.name} stops at the end of the calendar in '
            '${format.name} from ${start.name}', (tester) async {
          await calendar.real(
            tester,
            () => calendar.settings.setCalendarWeekStart(start),
          );
          await calendar.pump(tester, day: day, format: format);
          final end = id == AppCommandId.goToNext
              ? CalendarBounds.latest
              : CalendarBounds.earliest;
          final atEnd = calendar.cell(end);
          for (var i = 0; atEnd.evaluate().isEmpty && i < 3; i++) {
            await run(tester, id);
          }
          expect(atEnd, findsOneWidget);
          final last = calendar.state;
          await run(tester, id);
          expect(calendar.state, last);
          expect(atEnd, findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('are disabled until the calendar has loaded', (tester) async {
      await calendar.relaunch(tester, loads: false);
      await calendar.pumpShell(tester);
      unawaited(AppNavigator.toCalendar(calendar.shell.navigator.context));
      await calendar.frame(tester);
      await calendar.frame(tester);
      expect(calendar.bloc.state, isNot(isA<CalendarPageLoaded>()));
      Map<AppCommandId, bool?> enabled() => {
        for (final id in ids) id: command(id)?.read().isEnabled,
      };
      // Putting the day column away needs no events.
      expect(enabled(), {
        for (final id in ids) id: id == AppCommandId.hideDayColumn,
      });

      calendar.bloc.add(const LoadCalendarEvents());
      await calendar.waitFor(
        tester,
        () => calendar.bloc.state is CalendarPageLoaded,
      );
      await calendar.settle(tester);
      expect(enabled(), {for (final id in ids) id: true});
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

  group('a button that opened a small window', () {
    for (final (name, id) in [
      ('Filter', SemanticsIds.calendarFilterOpen),
      ('Saved filters', SemanticsIds.calendarSavedFiltersOpen),
      ("the month's title", SemanticsIds.calendarMonthTitle),
    ]) {
      testWidgets('$name is tinted until that closes', (tester) async {
        await calendar.pump(tester);
        final button = calendar.byId(id);
        final other = id == SemanticsIds.calendarFilterOpen
            ? SemanticsIds.calendarSavedFiltersOpen
            : SemanticsIds.calendarFilterOpen;
        // Inside the corner and its line, clear of the glyph.
        Offset groundOf(Finder button) =>
            tester.getRect(button).centerLeft + const Offset(3, 0);
        final at = groundOf(button);
        final atRest = await paintedColor(tester, at);
        final scheme = Theme.of(tester.element(bar)).colorScheme;
        final tinted = Color.alphaBlend(
          scheme.onSurface.withValues(alpha: 0.08),
          atRest,
        );
        for (final close in <Future<void> Function()>[
          () async {
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await calendar.settle(tester);
          },
          () => calendar.clickAt(tester, const Offset(300, 700)),
        ]) {
          await calendar.click(tester, button);
          expect(calendar.popover, findsOneWidget);
          expect(
            await paintedColor(tester, at),
            isSameColorAs(tinted, threshold: 0.01),
          );
          expect(
            await paintedColor(tester, groundOf(calendar.byId(other))),
            isSameColorAs(atRest, threshold: 0.01),
          );
          await close();
          expect(calendar.popover, findsNothing);
          // It has the keys again, and a button a tint of its own for that.
          FocusManager.instance.primaryFocus?.unfocus();
          await calendar.settle(tester);
          expect(
            await paintedColor(tester, at),
            isSameColorAs(atRest, threshold: 0.01),
          );
        }
      });
    }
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
