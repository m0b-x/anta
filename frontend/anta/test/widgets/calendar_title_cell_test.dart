import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_cell_metrics.dart';
import 'package:anta/constants/calendar_colors.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/day_bar.dart';
import 'package:anta/models/day_cell_tint.dart';
import 'package:anta/models/day_rail_mark.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/day_titles_resolver.dart';
import 'package:anta/utils/calendar_days_of_week.dart';
import 'package:anta/utils/marker_contrast.dart';
import 'package:anta/widgets/calendar_day_bars.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/calendar_day_rail.dart';
import 'package:anta/widgets/calendar_title_cell.dart';
import 'package:anta/widgets/form_sheet_presenter.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';

/// A cell of the Mac's grid that names its events, on its own: what it holds,
/// where that stands, and how it is drawn (`docs/macos-calendar-spec.md` §3 to
/// §5). In the real font, for what is cut goes by its width.
void main() {
  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  final day = DateTime.utc(2025, 6, 18);
  const blue = Color(0xFF1E88E5);
  const yellow = Color(0xFFFDD835);

  CalendarEvent event(String title, {bool allDay = true}) => CalendarEvent(
    id: title,
    title: title,
    categoryId: 'gym',
    startDate: day,
    rule: const OneTimeRecurrence(),
    time: allDay ? null : const EventTime(startMinute: 9 * 60),
  );

  DayTitle title(
    String name, {
    Color color = blue,
    bool allDay = true,
    bool missed = false,
    bool hollow = false,
  }) => DayTitle(
    event: event(name, allDay: allDay),
    color: color,
    missed: missed,
    hollow: hollow,
    partnerLabel: hollow ? 'From Ana' : null,
  );

  List<DayTitle> titles(int count) => [
    for (var i = 1; i <= count; i++) title('E$i'),
  ];

  const money = DayBar(
    key: 'money',
    color: CalendarColors.moneyNegative,
    priority: 0,
    semanticLabel: 'Spent',
  );
  const fast = DayBar(
    key: 'fasting:orthodox',
    color: CalendarColors.fasting,
    priority: 1,
    semanticLabel: 'Fast',
  );

  /// Every colour the app offers an event.
  final palette = {
    for (final category in CalendarCategories.all) category.color,
    for (final value in CalendarColors.swatchPalette) Color(value),
  };

  /// The alpha of the strongest wash an event gives its day.
  final strongest = CalendarColors.eventTintAlphaByPriority.first;

  /// Whether the day is selected, and whether it has the line of the keys: a
  /// line alone puts nothing under a word.
  const selections = [(false, false), (true, false), (true, true)];

  /// What was clicked in the cell.
  final pressed = <String>[];
  setUp(pressed.clear);

  Future<void> pump(
    WidgetTester tester,
    DayTitles content, {
    Size size = const Size(103, 136),
    CalendarAppearance appearance = const CalendarAppearance(),
    CalendarCellStyle cellStyle = CalendarCellStyle.solid,
    int? cap = CalendarCellMetrics.monthTitleCap,
    bool isDark = false,
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool isToday = false,
    bool isSelected = false,
    bool hasLine = false,
    bool isOutside = false,
    bool isWeekend = false,
    bool isFirstColumn = false,
    DayCellTint tint = DayCellTint.empty,
    Color? accent,
    Color? fastingNumberColor,
    List<DayRailMark> railMarks = const [],
    String? railLabel,
    Color? weekendNumber,
    Color? ground,
    bool opens = false,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: isDark ? AppTheme.dark() : AppTheme.light(),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery.withClampedTextScaling(
        minScaleFactor: zoom,
        maxScaleFactor: zoom,
        child: Scaffold(
          backgroundColor: ground,
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox.fromSize(
              size: size,
              child: Builder(
                builder: (context) => CalendarTitleCell(
                  day: day,
                  look: CalendarTitleLook.of(
                    context,
                    appearance: appearance,
                    cellStyle: cellStyle,
                    accent: accent ?? Theme.of(context).colorScheme.primary,
                    weekendNumber: weekendNumber,
                    cellWidth: size.width,
                    cap: cap,
                    ground: ground,
                  ),
                  content: content,
                  rowHeight: size.height,
                  isToday: isToday,
                  isSelected: isSelected,
                  hasLine: hasLine,
                  isOutside: isOutside,
                  isWeekend: isWeekend,
                  isFirstColumn: isFirstColumn,
                  tint: tint,
                  fastingNumberColor: fastingNumberColor,
                  railMarks: railMarks,
                  railLabel: railLabel,
                  onEventPressed: (event, anchor) {
                    pressed.add(event.title);
                    if (!opens) return;
                    showFormSheet<void>(
                      anchor,
                      kind: FormSheetKind.subSheet,
                      anchor: anchor,
                      builder: (_) => const SizedBox(height: 60),
                    );
                  },
                  onMorePressed: () => pressed.add('more'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  final cell = find.byType(CalendarTitleCell);

  /// The box a chip draws, which is the nearest one round its title.
  Finder chip(String name) => find
      .ancestor(of: find.text(name), matching: find.byType(DecoratedBox))
      .first;

  BoxDecoration decorationOf(WidgetTester tester, Finder box) =>
      tester.widget<DecoratedBox>(box).decoration as BoxDecoration;

  /// What a chip's stripe draws: the one box inside the chip's.
  BoxDecoration stripe(WidgetTester tester, String name) => decorationOf(
    tester,
    find.descendant(of: chip(name), matching: find.byType(DecoratedBox)),
  );

  TextStyle styleOf(WidgetTester tester, String text) =>
      tester.renderObject<RenderParagraph>(find.text(text)).text.style!;

  ColorScheme schemeOf(WidgetTester tester) =>
      Theme.of(tester.element(cell)).colorScheme;

  /// What lies behind [text]: every box painted before it and under it, a
  /// gradient at its strongest.
  Color groundOf(WidgetTester tester, Finder text) {
    final at = tester.getCenter(text);
    final target = tester.element(text);
    var ground = schemeOf(tester).surface;
    var isBefore = true;
    void look(Element element) {
      if (element == target) isBefore = false;
      if (!isBefore) return;
      if (element.widget case DecoratedBox(
        decoration: final BoxDecoration decoration,
      )) {
        final box = element.renderObject! as RenderBox;
        final color = decoration.gradient?.colors.last ?? decoration.color;
        if (color != null &&
            (box.localToGlobal(Offset.zero) & box.size).contains(at)) {
          ground = Color.alphaBlend(color, ground);
        }
      }
      element.visitChildren(look);
    }

    look(tester.element(cell));
    return ground;
  }

  /// [color] on [ground] as a screen shows it, in eight bits a channel.
  Color shown(Color color, Color ground) =>
      Color(Color.alphaBlend(color, ground).toARGB32());

  double contrastOf(WidgetTester tester, String text) {
    final ground = groundOf(tester, find.text(text));
    return MarkerContrast.contrastRatio(
      shown(styleOf(tester, text).color!, ground).computeLuminance(),
      shown(ground, ground).computeLuminance(),
    );
  }

  group('what a row has room for', () {
    // The table of §3: the row, then the titles of a day whose events all fit
    // and of one with more, without a holiday and with one.
    for (final (name, rowHeight, cap, all, some, allHoliday, someHoliday) in [
      ('Month of five weeks at 800', 136.0, 4, 5, 4, 4, 3),
      ('Month of six weeks at 800', 680 / 6, 4, 4, 3, 3, 2),
      ('2 Weeks at 800', 340.0, null, 15, 14, 14, 13),
      ('2 Weeks at 480', 180.0, null, 7, 6, 6, 5),
      ('Week at 480', 360.0, null, 16, 15, 15, 14),
    ]) {
      test('$name: $all titles, $some and more, with a holiday $allHoliday, '
          '$someHoliday and more', () {
        int fit(int events, {bool hasHoliday = false}) => fitCalendarTitles(
          rowHeight: rowHeight,
          line: 15,
          events: events,
          hasHoliday: hasHoliday,
          bars: 0,
          cap: cap,
        ).titles;
        expect(fit(all), all);
        expect(fit(all + 1), some);
        expect(fit(40), some);
        expect(fit(allHoliday, hasHoliday: true), allHoliday);
        expect(fit(allHoliday + 1, hasHoliday: true), someHoliday);
      });
    }

    test('a bar takes 4.5 of it', () {
      int fit(double rowHeight, int bars) => fitCalendarTitles(
        rowHeight: rowHeight,
        line: 15,
        events: 4,
        hasHoliday: false,
        bars: bars,
        cap: 4,
      ).titles;
      // Four chips of 18 with 2 between, under 29 and over 3.
      expect(fit(110, 0), 4);
      expect(fit(114.4, 1), 3);
      expect(fit(114.5, 1), 4);
      expect(fit(119, 2), 4);
    });

    test('the cap gives way by the one title "+1 more" would stand for', () {
      int fit(double rowHeight, int events) => fitCalendarTitles(
        rowHeight: rowHeight,
        line: 15,
        events: events,
        hasHoliday: false,
        bars: 0,
        cap: 4,
      ).titles;
      // Five chips of 18 with 2 between, under 29 and over 3.
      expect(fit(130, 5), 5);
      expect(fit(129.9, 5), 4);
      expect(fit(400, 6), 4);
    });

    test('the one event of a day is named in every row there is, and the bars '
        'it has no room over go', () {
      CalendarTitleFit fit(double rowHeight, int bars) => fitCalendarTitles(
        rowHeight: rowHeight,
        line: 15,
        events: 1,
        hasHoliday: true,
        bars: bars,
        cap: 4,
      );
      for (var rowHeight = 67.0; rowHeight < 90; rowHeight += 0.5) {
        for (final bars in [0, 1, 2]) {
          expect(
            fit(rowHeight, bars).titles,
            1,
            reason: '$bars bars in $rowHeight',
          );
        }
      }
      // A chip of 18 under 29 and a holiday's 17 and over 3, and 4.5 a bar.
      for (final (rowHeight, bars) in [
        (67.0, 0),
        (71.4, 0),
        (71.5, 1),
        (75.9, 1),
        (76.0, 2),
      ]) {
        expect(fit(rowHeight, 2).bars, bars, reason: '$rowHeight');
      }
    });

    test('a day with no event keeps its bars in the lowest row', () {
      expect(
        fitCalendarTitles(
          rowHeight: 67,
          line: 15,
          events: 0,
          hasHoliday: true,
          bars: 2,
          cap: 4,
        ),
        (titles: 0, bars: 2),
      );
    });

    for (final (zoom, line, least) in [
      (1.0, 15.0, 67.0),
      (1.3, 19.0, 75.0),
      (2.0, 20.0, 77.0),
    ]) {
      test('at a text zoom of $zoom a line is $line, and the lowest row, '
          '$least, holds a title and "+N more"', () {
        final scaler = TextScaler.linear(zoom).clamp(maxScaleFactor: 1.34);
        expect(CalendarCellMetrics.lineHeight(scaler), line);
        expect(CalendarCellMetrics.titleMinRowHeight(scaler), least);
        expect(
          fitCalendarTitles(
            rowHeight: least,
            line: line,
            events: 9,
            hasHoliday: false,
            bars: 0,
            cap: 4,
          ).titles,
          1,
        );
      });
    }

    test('"+N more" stands without a title over it, and only where the lowest '
        'row cannot hold it beside a holiday and two bars do those go', () {
      CalendarTitleFit fit(double rowHeight) => fitCalendarTitles(
        rowHeight: rowHeight,
        line: 15,
        events: 5,
        hasHoliday: true,
        bars: 2,
        cap: 4,
      );
      expect(fit(73), (titles: 0, bars: 2));
      expect(fit(67), (titles: 0, bars: 0));
    });
  });

  group('where it stands', () {
    testWidgets('the number in 24 at the top end, the first line at 29, a chip '
        '18 high and 2 to the next, "+N more" in a line of 15, 6 further in', (
      tester,
    ) async {
      await pump(tester, DayTitles(titles: titles(6)));
      final number = find
          .ancestor(of: find.text('18'), matching: find.byType(Container))
          .first;
      expect(tester.getRect(number), const Rect.fromLTWH(103 - 28, 4, 24, 24));
      expect(tester.widget<Text>(find.text('18')).style!.fontSize, 13);
      for (var i = 0; i < 4; i++) {
        expect(
          tester.getRect(chip('E${i + 1}')),
          Rect.fromLTRB(4, 29 + i * 20, 99, 47 + i * 20),
        );
      }
      // 4, the stripe of 3, 4, and the title.
      expect(tester.getRect(find.text('E1')).left, 4 + 11);
      final more = find.text('+2 more');
      expect(tester.getRect(more).left, 10);
      expect(tester.getRect(more).center.dy, 29 + 80 + 7.5);
      expect(tester.getRect(more).bottom, lessThanOrEqualTo(136 - 3));
      expect(find.text('E5'), findsNothing);
    });

    testWidgets('a name that is cut ends 4 before its chip, clear of the line '
        'round an open one', (tester) async {
      const long = 'Physiotherapy, the one behind the station';
      await pump(tester, DayTitles(titles: [title(long)]));
      expect(
        tester.renderObject<RenderParagraph>(find.text(long)).didExceedMaxLines,
        isTrue,
      );
      expect(
        tester.getRect(chip(long)).right -
            tester.getRect(find.text(long)).right,
        4,
      );
    });

    testWidgets('the number grows with the text by 15 % and no more, so that '
        "today's ring stays round it", (tester) async {
      for (final (zoom, size) in [(1.0, 13.0), (1.1, 14.3), (1.34, 14.95)]) {
        await pump(tester, DayTitles.empty, zoom: zoom, isToday: true);
        final number = tester.renderObject<RenderParagraph>(find.text('18'));
        expect(number.textScaler.scale(13), moreOrLessEquals(size));
        // The ring's inside, less what its curve takes at a digit's height.
        expect(number.size.width, lessThan(18));
      }
    });

    testWidgets("the holiday's name first, in a line of its own", (
      tester,
    ) async {
      await pump(tester, DayTitles(holiday: 'Whit Monday', titles: titles(4)));
      final name = tester.getRect(find.text('Whit Monday'));
      expect(name.left, 10);
      expect(name.center.dy, 29 + 7.5);
      expect(tester.getRect(chip('E1')).top, 29 + 17);
      expect(find.text('E4'), findsOneWidget);
    });

    testWidgets('fasting and the money at the bottom, 4 up, at most two, and '
        'no "+N" of theirs', (tester) async {
      await pump(
        tester,
        DayTitles(titles: titles(1), bars: const [fast, money, fast]),
      );
      final bars = tester.widget<CalendarDayBars>(find.byType(CalendarDayBars));
      expect(bars.maxBars, 2);
      expect(tester.getRect(find.byType(CalendarDayBars)).bottom, 136 - 4);
      expect(find.textContaining('+'), findsNothing);
      expect(
        tester.getSemantics(find.byType(CalendarDayBars)).label,
        'Fast, Spent, Fast',
      );
    });

    for (final (style, start) in [
      (DayRailStyle.none, 4.0),
      (DayRailStyle.line, 7.0),
      (DayRailStyle.dot, 12.0),
    ]) {
      testWidgets('what it says $start from the start with the rail '
          '${style.name}, on a day the rail draws nothing on too', (
        tester,
      ) async {
        await pump(
          tester,
          DayTitles(holiday: 'Whit Monday', titles: titles(1)),
          appearance: CalendarAppearance(dayRailStyle: style),
        );
        expect(tester.getRect(chip('E1')).left, start);
        expect(tester.getRect(find.text('Whit Monday')).left, start + 6);
      });
    }

    testWidgets('the rail in its lane, as tall as the row less 12 and never '
        'over 120', (tester) async {
      const mark = DayRailMark(
        key: 'event:a',
        color: blue,
        priority: 0,
        missed: false,
        semanticLabel: 'Leg day',
      );
      for (final (row, height) in [(113.0, 101.0), (340.0, 120.0)]) {
        await pump(
          tester,
          DayTitles.empty,
          size: Size(103, row),
          appearance: const CalendarAppearance(dayRailStyle: DayRailStyle.line),
          railMarks: const [mark],
          railLabel: 'Leg day',
        );
        expect(
          tester.getRect(find.byType(CalendarDayRail)),
          Rect.fromLTWH(1.5, 5.5, 3, height),
        );
        expect(
          tester.getSemantics(find.byType(CalendarDayBars)).label,
          'Leg day',
        );
      }
    });

    testWidgets('a line on top and at the start, which the first column has '
        'none of', (tester) async {
      BoxBorder border() {
        final box = tester.widget<DecoratedBox>(
          find.descendant(of: cell, matching: find.byType(DecoratedBox)).first,
        );
        return (box.decoration as BoxDecoration).border!;
      }

      await pump(tester, DayTitles.empty);
      final line = BorderSide(color: schemeOf(tester).rowDivider);
      expect(border(), BorderDirectional(top: line, start: line));
      await pump(tester, DayTitles.empty, isFirstColumn: true);
      expect(border(), BorderDirectional(top: line));
    });
  });

  group('how it is drawn', () {
    for (final isDark in [false, true]) {
      final theme = isDark ? 'dark' : 'light';

      testWidgets('$theme: an all-day event on a ground of its colour at 18 %, '
          'a timed one on none', (tester) async {
        await pump(
          tester,
          DayTitles(titles: [title('Day'), title('Timed', allDay: false)]),
          isDark: isDark,
        );
        expect(
          decorationOf(tester, chip('Day')).color,
          blue.withValues(alpha: 0.18),
        );
        expect(decorationOf(tester, chip('Timed')).color, isNull);
        for (final name in ['Day', 'Timed']) {
          expect(stripe(tester, name).color, blue);
          final style = styleOf(tester, name);
          expect(style.color, schemeOf(tester).onSurface);
          expect(style.fontSize, 11);
          expect(style.fontWeight, FontWeight.w500);
          expect(style.decoration, isNot(TextDecoration.lineThrough));
        }
      });

      testWidgets('$theme: the line round one whose details are open reaches '
          '3 : 1 on the cell and on its own ground, in every colour', (
        tester,
      ) async {
        useMacLayout(tester);
        for (final color in palette) {
          await pump(
            tester,
            DayTitles(titles: [title('Day', color: color)]),
            isDark: isDark,
            opens: true,
          );
          expect(decorationOf(tester, chip('Day')).border, isNull);
          await tester.tap(chip('Day'));
          await tester.pumpAndSettle();
          final line =
              (decorationOf(tester, chip('Day')).border! as Border).top;
          expect(line.width, 1.5);
          final cellGround = schemeOf(tester).surface;
          final ownGround = groundOf(tester, find.text('Day'));
          expect(ownGround, isNot(cellGround));
          for (final ground in [cellGround, ownGround]) {
            expect(
              MarkerContrast.contrastRatio(
                shown(line.color, ground).computeLuminance(),
                shown(ground, ground).computeLuminance(),
              ),
              greaterThanOrEqualTo(MarkerContrast.hollowMinContrastRatio),
              reason: '$color drew ${line.color} on $ground',
            );
          }
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
        }
      });

      testWidgets('$theme: a missed one struck, its stripe at 35 % and half a '
          'ground', (tester) async {
        await pump(
          tester,
          DayTitles(titles: [title('Gone', missed: true)]),
          isDark: isDark,
        );
        final style = styleOf(tester, 'Gone');
        expect(style.decoration, TextDecoration.lineThrough);
        expect(style.color, schemeOf(tester).onSurfaceVariant);
        expect(stripe(tester, 'Gone').color!.a, closeTo(0.35, 0.005));
        expect(
          decorationOf(tester, chip('Gone')).color!.a,
          closeTo(0.09, 0.005),
        );
      });

      testWidgets("$theme: a partner's by outlines that reach 3 : 1, an "
          'all-day one round the whole of it', (tester) async {
        await pump(
          tester,
          DayTitles(
            titles: [
              title('Day', color: yellow, hollow: true),
              title('Timed', color: yellow, hollow: true, allDay: false),
            ],
          ),
          isDark: isDark,
        );
        for (final name in ['Day', 'Timed']) {
          final drawn = stripe(tester, name);
          expect(drawn.color, isNull);
          expect(
            MarkerContrast.contrastRatio(
              (drawn.border! as Border).top.color.computeLuminance(),
              schemeOf(tester).surface.computeLuminance(),
            ),
            greaterThanOrEqualTo(3),
          );
          expect(styleOf(tester, name).color, schemeOf(tester).onSurface);
        }
        final day = decorationOf(tester, chip('Day'));
        expect(day.color, isNull);
        expect(day.border, stripe(tester, 'Day').border);
        expect(decorationOf(tester, chip('Timed')).border, isNull);
      });

      testWidgets("$theme: on a page's own ground an outline reaches 3 : 1 on "
          'that one, and without one the ground is the surface', (
        tester,
      ) async {
        // Halfway to the outline, where the colour that the surface asks for
        // is not enough.
        const ground = Color(0xFF808080);
        Future<Color> outlineOn(Color? ground) async {
          await pump(
            tester,
            DayTitles(titles: [title('Day', color: yellow, hollow: true)]),
            isDark: isDark,
            ground: ground,
          );
          await tester.pumpAndSettle();
          return (decorationOf(tester, chip('Day')).border! as Border)
              .top
              .color;
        }

        final plain = await outlineOn(null);
        expect(
          tester.widget<CalendarTitleCell>(cell).look.surface,
          schemeOf(tester).surface,
        );
        expect(await outlineOn(schemeOf(tester).surface), plain);
        final own = await outlineOn(ground);
        expect(own, MarkerContrast.atLeast(yellow, ground));
        expect(own, isNot(plain));
        expect(
          MarkerContrast.contrastRatio(
            own.computeLuminance(),
            ground.computeLuminance(),
          ),
          greaterThanOrEqualTo(MarkerContrast.hollowMinContrastRatio),
        );
      });

      testWidgets('$theme: a stripe near the ground has its hairline', (
        tester,
      ) async {
        await pump(
          tester,
          DayTitles(titles: [title('Pale', color: yellow)]),
          isDark: isDark,
        );
        expect(stripe(tester, 'Pale').border, isDark ? isNull : isNotNull);
      });

      testWidgets('$theme: the selected day is a tinted cell with a line, '
          'without a disc, over the wash of its tint', (tester) async {
        final wash = blue.withValues(alpha: 0.28);
        await pump(
          tester,
          DayTitles.empty,
          isDark: isDark,
          isSelected: true,
          tint: DayCellTint(wash: wash),
        );
        final boxes = tester
            .widgetList<DecoratedBox>(
              find.descendant(of: cell, matching: find.byType(DecoratedBox)),
            )
            .map((box) => box.decoration as BoxDecoration)
            .toList();
        final accent = schemeOf(tester).primary;
        expect(boxes, hasLength(3), reason: 'the lines, the tint, the day');
        expect(boxes[1].color, wash);
        expect(boxes[2].color, accent.withValues(alpha: 0.09));
        expect((boxes[2].border! as Border).top.width, 1);
        expect(boxes[2].borderRadius, BorderRadius.circular(6));
        expect(
          tester.getRect(
            find.descendant(of: cell, matching: find.byType(DecoratedBox)).last,
          ),
          const Rect.fromLTRB(1.5, 1.5, 101.5, 134.5),
        );
        final number = styleOf(tester, '18');
        expect(number.color, schemeOf(tester).onSurface);
        expect(number.fontWeight, FontWeight.w700);
      });

      testWidgets('$theme: the day with the keys has their line, on a deeper '
          'wash where it is the selected one and has no tint', (tester) async {
        for (final (isSelected, tint, wash) in [
          (false, null, null),
          (true, null, 0.16),
          (true, blue.withValues(alpha: 0.28), 0.09),
        ]) {
          await pump(
            tester,
            DayTitles.empty,
            isDark: isDark,
            isSelected: isSelected,
            hasLine: true,
            tint: DayCellTint(wash: tint),
          );
          final marks = decorationOf(
            tester,
            find.descendant(of: cell, matching: find.byType(DecoratedBox)).last,
          );
          final accent = schemeOf(tester).primary;
          expect(
            marks.color,
            wash == null ? isNull : accent.withValues(alpha: wash),
          );
          final line = (marks.border! as Border).top;
          expect((line.width, line.color), (2, accent));
        }
      });

      for (final style in CalendarTodayStyle.values) {
        testWidgets('$theme: today is ${style.name} in a disc of 24, on the '
            "selected day and on a neighbour's page too", (tester) async {
          for (final (isSelected, isOutside) in [
            (false, false),
            (true, false),
            (true, true),
            (false, true),
          ]) {
            await pump(
              tester,
              DayTitles(titles: titles(1)),
              isDark: isDark,
              appearance: CalendarAppearance(todayStyle: style),
              isToday: true,
              isSelected: isSelected,
              isOutside: isOutside,
            );
            final accent = schemeOf(tester).primary;
            final disc = find
                .ancestor(
                  of: find.text('18'),
                  matching: find.byType(DecoratedBox),
                )
                .first;
            expect(tester.getSize(disc), const Size(24, 24));
            final drawn = decorationOf(tester, disc);
            final number = styleOf(tester, '18');
            expect(number.fontWeight, FontWeight.w700);
            switch (style) {
              case CalendarTodayStyle.tonal:
                expect(drawn.color, accent.withValues(alpha: 0.16));
                // On the disc of the selected day the accent is too pale.
                expect(
                  number.color,
                  isSelected && !isDark ? isNot(accent) : accent,
                );
              case CalendarTodayStyle.ring:
                expect((drawn.border! as Border).top.width, 1.6);
                expect(number.color, accent);
              case CalendarTodayStyle.filled:
                expect(drawn.color, accent);
                expect(number.color!.a, greaterThan(0.8));
            }
            // What stands in the cell goes by the page's month alone.
            expect(
              styleOf(tester, 'E1').color!.a,
              closeTo(isOutside ? 0.65 : 1, 0.005),
            );
          }
        });
      }

      testWidgets("$theme: on a neighbour's page every text is at 65 % and "
          'every ground, stripe and bar at 35 %, the selection at its full '
          'strength', (tester) async {
        await pump(
          tester,
          DayTitles(
            holiday: 'Whit',
            titles: [
              title('Day'),
              title('Gone', missed: true, allDay: false),
              title('Theirs', hollow: true),
              ...titles(4),
            ],
            bars: const [money],
          ),
          size: const Size(103, 160),
          isDark: isDark,
          isOutside: true,
          isSelected: true,
          tint: DayCellTint(
            wash: blue.withValues(alpha: 0.2),
            edge: blue.withValues(alpha: 0.5),
          ),
        );
        for (final text in ['18', 'Whit', 'Day', 'Gone', '+3 more']) {
          expect(styleOf(tester, text).color!.a, closeTo(0.65, 0.005));
        }
        expect(stripe(tester, 'Day').color!.a, closeTo(0.35, 0.005));
        expect(
          decorationOf(tester, chip('Day')).color!.a,
          closeTo(0.1 * 0.35, 0.005),
        );
        expect(
          tester.widget<CalendarDayBars>(find.byType(CalendarDayBars)).opacity,
          CalendarDayCell.outsideAlpha,
        );
        final boxes = tester
            .widgetList<DecoratedBox>(
              find.descendant(of: cell, matching: find.byType(DecoratedBox)),
            )
            .map((box) => box.decoration as BoxDecoration)
            .toList();
        expect(boxes[1].color!.a, closeTo(0.2 * 0.35, 0.005));
        expect(boxes[2].color!.a, closeTo(0.09, 0.005));
        expect(boxes[3].color!.a, closeTo(0.5 * 0.35, 0.005));
      });

      testWidgets('$theme: a weekend and strong fasting colour the number, the '
          'fast before the weekend', (tester) async {
        // Readable on the ground as they are.
        final (weekend, fast) = isDark
            ? (const Color(0xFFFFB4AB), const Color(0xFFCE93D8))
            : (const Color(0xFFB3261E), CalendarColors.fasting);
        await pump(
          tester,
          DayTitles.empty,
          isDark: isDark,
          isWeekend: true,
          weekendNumber: weekend,
        );
        expect(styleOf(tester, '18').color, weekend);
        expect(styleOf(tester, '18').fontWeight, FontWeight.w500);
        await pump(
          tester,
          DayTitles.empty,
          isDark: isDark,
          isWeekend: true,
          weekendNumber: weekend,
          fastingNumberColor: fast,
        );
        expect(styleOf(tester, '18').color, fast);
        expect(styleOf(tester, '18').fontWeight, FontWeight.w700);
        await pump(tester, DayTitles.empty, isDark: isDark, isWeekend: true);
        expect(styleOf(tester, '18').color, schemeOf(tester).onSurface);
      });

      testWidgets('$theme: a number in a colour of its own reaches 4.5 : 1 on '
          'every ground there is, and keeps its hue', (tester) async {
        final weekendOf = CalendarDaysOfWeek.style(
          isDark ? AppTheme.dark() : AppTheme.light(),
          highlightWeekends: true,
        ).weekendStyle.color!;
        final failures = <String>[];
        for (final wash in [null, ...palette]) {
          for (final (isSelected, hasLine) in selections) {
            for (final isOutside in [false, true]) {
              for (final (name, weekend, fasting, today) in [
                ('weekend', weekendOf, null, null),
                ('fast', null, CalendarColors.fasting, null),
                ('tonal', null, null, CalendarTodayStyle.tonal),
                ('ring', null, null, CalendarTodayStyle.ring),
              ]) {
                await pump(
                  tester,
                  DayTitles.empty,
                  isDark: isDark,
                  appearance: CalendarAppearance(
                    todayStyle: today ?? CalendarTodayStyle.tonal,
                  ),
                  isToday: today != null,
                  isWeekend: weekend != null,
                  weekendNumber: weekend,
                  fastingNumberColor: fasting,
                  isSelected: isSelected,
                  hasLine: hasLine,
                  isOutside: isOutside,
                  tint: DayCellTint(wash: wash?.withValues(alpha: strongest)),
                );
                final ratio = contrastOf(tester, '18');
                final color = styleOf(tester, '18').color!;
                final where =
                    '$name ${ratio.toStringAsFixed(2)} on '
                    '${wash?.toARGB32().toRadixString(16)} '
                    'selected $isSelected line $hasLine outside $isOutside';
                if (ratio < 4.5) failures.add(where);
                final scheme = schemeOf(tester);
                // The selected day's is the text's own colour but for today.
                if (isSelected && today == null) {
                  expect(
                    color.withValues(alpha: 1),
                    scheme.onSurface,
                    reason: where,
                  );
                  continue;
                }
                final own = weekend ?? fasting ?? scheme.primary;
                final unwalked = shown(
                  own.withValues(
                    alpha: own.a * (isOutside && today == null ? 0.65 : 1),
                  ),
                  groundOf(tester, find.text('18')),
                );
                final turned =
                    (HSLColor.fromColor(color).hue -
                            HSLColor.fromColor(unwalked).hue)
                        .abs();
                // What eight bits a channel leave of the hue of a dull colour.
                if (turned > 4 && turned < 356) {
                  failures.add('$where, its hue turned by $turned');
                }
              }
            }
          }
        }
        expect(failures, isEmpty, reason: failures.join('\n'));
      });

      testWidgets("$theme: today's number reaches 4.5 : 1 on a disc of every "
          'accent there is', (tester) async {
        final failures = <String>[];
        for (final accent in palette) {
          await pump(
            tester,
            DayTitles.empty,
            isDark: isDark,
            appearance: const CalendarAppearance(
              todayStyle: CalendarTodayStyle.filled,
            ),
            accent: accent,
            isToday: true,
          );
          final ratio = contrastOf(tester, '18');
          if (ratio < 4.5) {
            failures.add(
              '${ratio.toStringAsFixed(2)} on '
              '${accent.toARGB32().toRadixString(16)}',
            );
          }
        }
        expect(failures, isEmpty, reason: failures.join('\n'));
      });

      testWidgets('$theme: on a washed cell an all-day event has a ground of '
          '10 %', (tester) async {
        await pump(
          tester,
          DayTitles(titles: [title('Day'), title('Gone', missed: true)]),
          isDark: isDark,
          tint: DayCellTint(wash: blue.withValues(alpha: 0.2)),
        );
        expect(decorationOf(tester, chip('Day')).color!.a, closeTo(0.1, 0.005));
        expect(
          decorationOf(tester, chip('Gone')).color!.a,
          closeTo(0.05, 0.005),
        );
      });

      testWidgets('$theme: every word reaches 4.5 : 1 on every ground there '
          'is', (tester) async {
        final colors = palette;
        expect(colors, isNotEmpty);
        final failures = <String>[];
        for (final color in colors) {
          final washes = [null, color.withValues(alpha: strongest)];
          for (final wash in washes) {
            for (final cellStyle in CalendarCellStyle.values) {
              if (wash == null && cellStyle != CalendarCellStyle.solid) {
                continue;
              }
              for (final (isSelected, hasLine) in selections) {
                for (final isOutside in [false, true]) {
                  await pump(
                    tester,
                    DayTitles(
                      holiday: 'Whit',
                      titles: [
                        title('Day', color: color),
                        title('Gone', color: color, missed: true),
                        ...titles(6),
                      ],
                    ),
                    size: const Size(103, 136),
                    isDark: isDark,
                    cellStyle: cellStyle,
                    isSelected: isSelected,
                    hasLine: hasLine,
                    isOutside: isOutside,
                    tint: DayCellTint(wash: wash),
                  );
                  for (final text in ['18', 'Whit', 'Day', 'Gone', '+5 more']) {
                    final ratio = contrastOf(tester, text);
                    if (ratio < 4.5) {
                      failures.add(
                        '$text ${ratio.toStringAsFixed(2)} on '
                        '${color.toARGB32().toRadixString(16)} '
                        'wash ${wash != null} ${cellStyle.name} selected '
                        '$isSelected line $hasLine outside $isOutside',
                      );
                    }
                  }
                }
              }
            }
          }
        }
        expect(failures, isEmpty, reason: failures.join('\n'));
      });
    }
  });

  group('"+N more"', () {
    for (final (locale, words) in [
      ('en', '+5 more'),
      ('de', '+5 weitere'),
      ('ro', '+încă 5'),
    ]) {
      for (final zoom in [1.0, 1.3, 2.0]) {
        testWidgets('$locale at a text zoom of $zoom is whole in a cell of '
            '103, and the number alone, whole, where the words are not', (
          tester,
        ) async {
          final l10n = lookupAppLocalizations(Locale(locale));
          expect(l10n.calendarMoreEvents(5), words);
          final clamped = zoom.clamp(1.0, 1.34);
          for (final width in [103.0, 63.0]) {
            await pump(
              tester,
              DayTitles(titles: titles(9)),
              // Four titles and the count, at the largest line there is.
              size: Size(width, 152),
              locale: Locale(locale),
              zoom: clamped,
            );
            final more = find.textContaining('+');
            final shown = tester.widget<Text>(more).data!;
            final drawn = tester.renderObject<RenderParagraph>(more);
            expect(
              drawn.getMaxIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(drawn.size.width),
              reason: '$shown in $width',
            );
            if (width == 103) expect(shown, words);
            if (shown != words) expect(shown, '+5');
          }
        });
      }
    }

    testWidgets('counts the events that have no title, nine in all, and never '
        'the bars', (tester) async {
      await pump(
        tester,
        DayTitles(
          holiday: 'Whit',
          titles: titles(9),
          bars: const [fast, money],
        ),
      );
      final shown = [
        for (var i = 1; i <= 9; i++)
          if (find.text('E$i').evaluate().isNotEmpty) i,
      ];
      expect(shown, [1, 2, 3]);
      expect(find.text('+6 more'), findsOneWidget);
    });
  });

  group('the pointer', () {
    Future<TestGesture> mouse(WidgetTester tester) async {
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: const Offset(700, 500));
      addTearDown(gesture.removePointer);
      return gesture;
    }

    /// The cell's own boxes, before those of its chips.
    List<Color?> marks(WidgetTester tester) => [
      for (final box
          in tester
              .widgetList<DecoratedBox>(
                find.descendant(of: cell, matching: find.byType(DecoratedBox)),
              )
              .skip(1))
        (box.decoration as BoxDecoration).color,
    ];

    MouseCursor? cursor() =>
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);

    testWidgets('over a cell lays 4 % on it, under the selection, with the '
        'arrow, and keeps it there while it is on a title', (tester) async {
      await pump(
        tester,
        DayTitles(titles: [title('Timed', allDay: false)]),
        isSelected: true,
      );
      final scheme = schemeOf(tester);
      final hover = scheme.onSurface.withValues(alpha: 0.04);
      final selection = scheme.primary.withValues(alpha: 0.09);
      expect(marks(tester).first, selection);

      final gesture = await mouse(tester);
      await gesture.moveTo(const Offset(50, 100));
      await tester.pump();
      expect(marks(tester).take(2), [hover, selection]);
      expect(cursor(), SystemMouseCursors.basic);

      await gesture.moveTo(tester.getCenter(chip('Timed')));
      await tester.pump();
      expect(marks(tester).take(2), [hover, selection]);

      await gesture.moveTo(const Offset(700, 500));
      await tester.pump();
      expect(marks(tester).first, selection);
    });

    testWidgets('over a title and "+N more" is a hand, and lays 8 % on them, '
        'and 10 % as it presses', (tester) async {
      await pump(
        tester,
        DayTitles(
          titles: [title('Day'), title('Timed', allDay: false), ...titles(4)],
        ),
      );
      final onSurface = schemeOf(tester).onSurface;
      final day = decorationOf(tester, chip('Day')).color!;
      final gesture = await mouse(tester);
      for (final (text, ground) in [
        ('Day', day),
        ('Timed', null),
        ('+2 more', null),
      ]) {
        Color? over(double alpha) => ground == null
            ? onSurface.withValues(alpha: alpha)
            : Color.alphaBlend(onSurface.withValues(alpha: alpha), ground);
        expect(decorationOf(tester, chip(text)).color, ground);
        await gesture.moveTo(tester.getCenter(find.text(text)));
        await tester.pump();
        expect(cursor(), SystemMouseCursors.click);
        expect(decorationOf(tester, chip(text)).color, over(0.08));
        expect(
          decorationOf(tester, chip(text)).borderRadius,
          BorderRadius.circular(4),
        );
        await gesture.down(tester.getCenter(find.text(text)));
        await tester.pump(kPressTimeout);
        expect(decorationOf(tester, chip(text)).color, over(0.1));
        await gesture.up();
        await tester.pump();
        expect(decorationOf(tester, chip(text)).color, over(0.08));
      }
      expect(pressed, ['Day', 'Timed', 'more']);
    });

    testWidgets('held on a title and then taken away, as by a page that opens '
        'meanwhile, leaves it as it was', (tester) async {
      await pump(tester, DayTitles(titles: [title('Day')]));
      final day = decorationOf(tester, chip('Day')).color!;
      Color over(double alpha) => Color.alphaBlend(
        schemeOf(tester).onSurface.withValues(alpha: alpha),
        day,
      );
      final gesture = await mouse(tester);
      final at = tester.getCenter(find.text('Day'));
      await gesture.moveTo(at);
      await gesture.down(at);
      await tester.pump(kLongPressTimeout + kPressTimeout);
      expect(decorationOf(tester, chip('Day')).color, over(0.1));

      await gesture.cancel();
      await tester.pump();
      expect(decorationOf(tester, chip('Day')).color, over(0.08));
      expect(pressed, isEmpty);
    });

    for (final isDark in [false, true]) {
      testWidgets('leaves a title readable on every ground, '
          '${isDark ? 'dark' : 'light'}: 4.5 : 1, and on the strongest wash of '
          'the selected day ${isDark ? 3.5 : 4.5}', (tester) async {
        final failures = <String>[];
        final gesture = await mouse(tester);
        for (final color in palette) {
          for (final wash in [null, color.withValues(alpha: strongest)]) {
            for (final (isSelected, hasLine) in selections) {
              await pump(
                tester,
                DayTitles(titles: [title('Day', color: color)]),
                isDark: isDark,
                isSelected: isSelected,
                hasLine: hasLine,
                tint: DayCellTint(wash: wash),
              );
              final at = tester.getCenter(find.text('Day'));
              await gesture.moveTo(at);
              await tester.pump();
              final over = contrastOf(tester, 'Day');
              await gesture.down(at);
              await tester.pump(kPressTimeout);
              final pressed = contrastOf(tester, 'Day');
              await gesture.up();
              await gesture.moveTo(const Offset(700, 500));
              await tester.pump();
              final floor = isDark && wash != null ? 3.5 : 4.5;
              for (final (how, ratio) in [('over', over), ('down', pressed)]) {
                if (ratio >= floor) continue;
                failures.add(
                  '$how ${ratio.toStringAsFixed(2)} on '
                  '${color.toARGB32().toRadixString(16)} '
                  'wash ${wash != null} selected $isSelected line $hasLine',
                );
              }
            }
          }
        }
        expect(failures, isEmpty, reason: failures.join('\n'));
      });
    }

    testWidgets('resting on a title names it whole, when it is and whose, '
        "after the wait, and on a holiday its name", (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        await pump(
          tester,
          DayTitles(
            holiday: 'Assumption of the Virgin Mary',
            titles: [
              title('Day'),
              title('Timed', allDay: false),
              title('Theirs', hollow: true),
            ],
          ),
        );
        expect(find.byType(Tooltip), findsNothing);
        final gesture = await mouse(tester);
        for (final (text, words) in [
          ('Day', 'Day\nAll day'),
          ('Timed', 'Timed\n9:00 AM'),
          ('Theirs', 'Theirs\nAll day\nFrom Ana'),
          ('Assumption of the Virgin Mary', 'Assumption of the Virgin Mary'),
        ]) {
          await gesture.moveTo(tester.getCenter(find.text(text)));
          await tester.pump();
          await tester.pump();
          expect(find.byType(Tooltip), findsOneWidget);
          await tester.pump(const Duration(milliseconds: 700));
          expect(find.text(words), findsWidgets, reason: words);
          await gesture.moveTo(const Offset(700, 500));
          await tester.pump();
          expect(find.byType(Tooltip), findsNothing);
          await tester.pumpAndSettle();
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('has the whole width of a title and the gap under it, and '
        "goes past a holiday's name", (tester) async {
      await pump(tester, DayTitles(holiday: 'Whit', titles: titles(1)));
      final at = tester.getRect(chip('E1'));
      await tester.tapAt(at.bottomRight + const Offset(-1, 1));
      await tester.tapAt(at.topLeft + const Offset(1, 1));
      expect(pressed, ['E1', 'E1']);
      await tester.tap(find.text('Whit'));
      await tester.tapAt(const Offset(50, 120));
      expect(pressed, hasLength(2));
    });

    testWidgets('has all of it to itself: no title is a stop for Tab, and no '
        'cell measures itself', (tester) async {
      await pump(tester, DayTitles(titles: titles(9)));
      for (final type in [Focus, LayoutBuilder]) {
        expect(
          find.descendant(
            of: cell,
            matching: find.byWidgetPredicate(
              (widget) => widget.runtimeType == type,
            ),
          ),
          findsNothing,
        );
      }
    });
  });

  group('what is spoken', () {
    SemanticsData spoken(WidgetTester tester, String id) =>
        tester.getSemantics(find.bySemanticsIdentifier(id)).getSemanticsData();

    for (final (locale, timed, missed, theirs) in [
      ('en', 'Timed, 9:00 AM', 'Gone, All day, missed', 'From Ana'),
      ('de', 'Timed, 09:00', 'Gone, Ganztägig, verpasst', 'From Ana'),
      ('ro', 'Timed, 09:00', 'Gone, Toată ziua, ratat', 'From Ana'),
    ]) {
      testWidgets('in $locale a title is a button that says when it is, that '
          'it was missed and whose it is', (tester) async {
        await pump(
          tester,
          DayTitles(
            titles: [
              title('Timed', allDay: false),
              title('Gone', missed: true),
              title('Theirs', hollow: true, allDay: false),
            ],
          ),
          locale: Locale(locale),
        );
        for (final (name, label) in [
          ('Timed', timed),
          ('Gone', missed),
          ('Theirs', '${timed.replaceFirst('Timed', 'Theirs')}, $theirs'),
        ]) {
          final data = spoken(tester, 'calendar-title-$name-2025-06-18');
          expect(data.label, label);
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.hasAction(SemanticsAction.tap), isTrue);
        }
      });
    }

    testWidgets('"+N more" is a button, in words where the cell has room for '
        'the number alone, and a holiday its name', (tester) async {
      await pump(
        tester,
        DayTitles(holiday: 'Whit Monday', titles: titles(9)),
        size: const Size(60, 136),
        appearance: const CalendarAppearance(dayRailStyle: DayRailStyle.dot),
      );
      expect(find.text('+6'), findsOneWidget);
      final data = spoken(tester, 'calendar-more-events-2025-06-18');
      expect(data.label, '+6 more');
      expect(data.flagsCollection.isButton, isTrue);
      final holiday = tester.getSemantics(find.bySemanticsLabel('Whit Monday'));
      expect(
        holiday.getSemanticsData().hasAction(SemanticsAction.tap),
        isFalse,
      );
      tester.semantics.tap(find.semantics.byLabel('+6 more'));
      tester.semantics.tap(find.semantics.byLabel('E1, All day'));
      expect(pressed, ['more', 'E1']);
    });
  });

  testWidgets('a look is the next one\'s equal until something of it changes, '
      'for a cell is kept by it', (tester) async {
    Future<CalendarTitleLook> lookOf(Future<void> pumped) async {
      await pumped;
      // The theme fades from one to the other.
      await tester.pumpAndSettle();
      return tester.widget<CalendarTitleCell>(cell).look;
    }

    Future<CalendarTitleLook> plain() => lookOf(pump(tester, DayTitles.empty));

    final look = await plain();
    final again = await plain();
    expect(again, isNot(same(look)));
    expect(again, look);

    const appearance = CalendarAppearance();
    for (final (name, change) in <(String, Future<void> Function())>[
      ('dark', () => pump(tester, DayTitles.empty, isDark: true)),
      ('zoom', () => pump(tester, DayTitles.empty, zoom: 1.2)),
      (
        'language',
        () => pump(tester, DayTitles.empty, locale: const Locale('de')),
      ),
      ('cap', () => pump(tester, DayTitles.empty, cap: null)),
      ('width', () => pump(tester, DayTitles.empty, size: const Size(60, 136))),
      ('accent', () => pump(tester, DayTitles.empty, accent: Colors.red)),
      ('ground', () => pump(tester, DayTitles.empty, ground: Colors.grey)),
      (
        'weekend',
        () => pump(tester, DayTitles.empty, weekendNumber: Colors.red),
      ),
      (
        'cell style',
        () => pump(tester, DayTitles.empty, cellStyle: CalendarCellStyle.fade),
      ),
      for (final (name, changed) in [
        ('today', appearance.copyWith(todayStyle: CalendarTodayStyle.filled)),
        ('rail', appearance.copyWith(dayRailStyle: DayRailStyle.dot)),
        (
          'rail base',
          appearance.copyWith(dayRailBasePosition: DayRailBasePosition.top),
        ),
        ('rail marks', appearance.copyWith(maxDayRailMarks: 1)),
      ])
        (name, () => pump(tester, DayTitles.empty, appearance: changed)),
    ]) {
      final before = await plain();
      expect(await lookOf(change()), isNot(before), reason: name);
    }
  });

  // Read, not run: most of the changes above move several fields at once, and
  // a new one that is left out of the comparison would go unseen.
  test('a look is compared by every field it has', () {
    final source = File(
      'lib/widgets/calendar_title_cell.dart',
    ).readAsStringSync().replaceAll('\r\n', '\n');
    final start = source.indexOf('class CalendarTitleLook ');
    final look = source.substring(start, source.indexOf('\n}\n', start));
    final fields = RegExp(
      r'^  final .*?(\w+);$',
      multiLine: true,
    ).allMatches(look).map((field) => field[1]!);
    final compared = RegExp(
      r'get props => \[(.*?)\];',
      dotAll: true,
    ).firstMatch(look)![1]!.split(',').map((name) => name.trim());
    expect(fields, hasLength(greaterThan(20)));
    expect(compared.where((name) => name.isNotEmpty), fields);
  });
}
