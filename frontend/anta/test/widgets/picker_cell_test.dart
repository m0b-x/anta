import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/picker_metrics.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/utils/calendar_days_of_week.dart';
import 'package:anta/utils/marker_contrast.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/picker_cell.dart';

import '../support/mac_layout_variant.dart';

/// The one cell of the Mac's two small grids, state by state:
/// `docs/macos-calendar-forms-spec.md` §6, "The picker cell".
void main() {
  const accent = Color(0xFF00695C);
  final scheme = AppTheme.light().colorScheme;
  final cell = find.byType(PickerCell);

  /// The cell in the place its grid gives it.
  Future<void> pump(
    WidgetTester tester,
    PickerCell child, {
    double zoom = 1,
    bool dark = false,
  }) async {
    useMacLayout(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(zoom)),
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 96,
              height: PickerMetrics.rowHeight,
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  PickerCell day({
    Color ownColor = accent,
    bool isSelected = false,
    bool isToday = false,
    CalendarTodayStyle todayStyle = CalendarTodayStyle.tonal,
    bool isOutside = false,
    Color? textColor,
    Color? band,
    bool hasLine = false,
    VoidCallback? onTap = _nothing,
  }) => PickerCell.day(
    label: '8',
    accent: ownColor,
    isSelected: isSelected,
    isToday: isToday,
    todayStyle: todayStyle,
    isOutside: isOutside,
    textColor: textColor,
    band: band,
    hasLine: hasLine,
    onTap: onTap,
  );

  PickerCell month({
    String label = 'May',
    bool isSelected = false,
    bool isToday = false,
    bool hasLine = false,
    VoidCallback? onTap = _nothing,
  }) => PickerCell.month(
    label: label,
    accent: accent,
    isSelected: isSelected,
    isToday: isToday,
    hasLine: hasLine,
    semanticsLabel: 'May 2026',
    onTap: onTap,
  );

  /// From the outside in: the pointer's tint with the focus line, then what the
  /// state draws under the text.
  List<BoxDecoration> layers(WidgetTester tester) => [
    for (final box in tester.widgetList<DecoratedBox>(
      find.descendant(of: cell, matching: find.byType(DecoratedBox)),
    ))
      box.decoration as BoxDecoration,
  ];
  BoxDecoration mark(WidgetTester tester) => layers(tester).first;
  List<BoxDecoration> ground(WidgetTester tester) =>
      layers(tester).skip(1).toList();
  BorderSide? sideOf(BoxDecoration box) => (box.border as Border?)?.top;
  TextStyle text(WidgetTester tester) => tester
      .widget<Text>(find.descendant(of: cell, matching: find.byType(Text)))
      .style!;
  Rect shape(WidgetTester tester) => tester.getRect(
    find.descendant(of: cell, matching: find.byType(DecoratedBox)).first,
  );

  Future<TestGesture> pointAt(WidgetTester tester) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(cell));
    await tester.pump();
    return mouse;
  }

  testWidgets('at rest it is its text alone, in a disc at the top of its row', (
    tester,
  ) async {
    await pump(tester, day());
    expect(ground(tester).single, const BoxDecoration());
    expect(sideOf(mark(tester)), isNull);
    expect(mark(tester).color!.a, 0);
    expect(text(tester).color, scheme.onSurface);
    expect(text(tester).fontWeight, FontWeight.w500);
    expect(text(tester).fontSize, 13);
    expect(shape(tester).size, const Size(28, 28));
    expect(shape(tester).topCenter, tester.getRect(cell).topCenter);
  });

  testWidgets('a month is a stadium in the middle of its row', (tester) async {
    await pump(tester, month());
    expect(shape(tester).size, const Size(92, 28));
    expect(shape(tester).center, tester.getCenter(cell));
  });

  testWidgets('the whole of its place answers a click', (tester) async {
    var clicks = 0;
    await pump(tester, day(onTap: () => clicks++));
    final place = tester.getRect(cell);
    for (final at in [place.topLeft, place.bottomRight - const Offset(1, 1)]) {
      await tester.tapAt(at, kind: PointerDeviceKind.mouse);
    }
    expect(clicks, 2);
  });

  for (final isFilled in [false, true]) {
    testWidgets(
      'the pointer tints it ${isFilled ? 'over its fill' : 'at rest'}, '
      'and a press tints it more',
      (tester) async {
        await pump(tester, day(isSelected: isFilled));
        final ink = isFilled
            ? CalendarDayCell.onAccent(accent)
            : scheme.onSurface;
        final mouse = await pointAt(tester);
        expect(
          mark(tester).color,
          ink.withValues(alpha: PickerMetrics.hoverWash),
        );
        await mouse.down(tester.getCenter(cell));
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          mark(tester).color,
          ink.withValues(alpha: PickerMetrics.pressedWash),
        );
        await mouse.up();
        await mouse.moveTo(Offset.zero);
        await tester.pumpAndSettle();
        expect(mark(tester).color!.a, 0);
      },
    );
  }

  testWidgets('selected it is filled with the person\'s own colour', (
    tester,
  ) async {
    await pump(tester, day(isSelected: true));
    expect(ground(tester).single.color, accent);
    expect(text(tester).color, CalendarDayCell.onAccent(accent));
    expect(text(tester).fontWeight, FontWeight.w700);
  });

  group('today is drawn as the person has it', () {
    testWidgets('tonal', (tester) async {
      await pump(tester, day(isToday: true));
      expect(
        ground(tester).single.color,
        accent.withValues(alpha: PickerMetrics.todayWash),
      );
      expect(text(tester).color, accent);
      expect(text(tester).fontWeight, FontWeight.w700);
    });

    testWidgets('a ring', (tester) async {
      await pump(
        tester,
        day(isToday: true, todayStyle: CalendarTodayStyle.ring),
      );
      final ring = ground(tester).single;
      expect(ring.color, isNull);
      expect(sideOf(ring)!.color, accent);
      expect(sideOf(ring)!.width, PickerMetrics.todayRingWidth);
      expect(text(tester).color, accent);
    });

    testWidgets('filled', (tester) async {
      await pump(
        tester,
        day(isToday: true, todayStyle: CalendarTodayStyle.filled),
      );
      expect(ground(tester).single.color, accent);
      expect(text(tester).color, CalendarDayCell.onAccent(accent));
    });
  });

  testWidgets('today and selected is a fill within a ring', (tester) async {
    await pump(tester, day(isSelected: true, isToday: true));
    final [ring, fill] = ground(tester);
    expect(sideOf(ring)!.color, accent);
    expect(ring.color, isNull);
    expect(fill.color, accent);
    expect(
      tester.getSize(
        find.descendant(of: cell, matching: find.byType(DecoratedBox)).last,
      ),
      const Size.square(28 - 2 * PickerMetrics.todayRingInset),
    );
  });

  testWidgets('a neighbouring month\'s is fainter, but for what has the '
      'person\'s colour', (tester) async {
    await pump(tester, day(isOutside: true));
    expect(
      text(tester).color,
      scheme.onSurface.withValues(alpha: PickerMetrics.outsideTextAlpha),
    );

    await pump(tester, day(isOutside: true, isSelected: true));
    expect(text(tester).color, CalendarDayCell.onAccent(accent));
    expect(ground(tester).single.color, accent);
    for (final todayStyle in CalendarTodayStyle.values) {
      await pump(
        tester,
        day(isToday: true, isOutside: true, todayStyle: todayStyle),
      );
      final outside = (ground(tester).single, text(tester).color);
      await pump(tester, day(isToday: true, todayStyle: todayStyle));
      expect(outside, (ground(tester).single, text(tester).color));
    }
    expect(
      find.descendant(of: cell, matching: find.byType(Opacity)),
      findsNothing,
    );
  });

  for (final dark in [false, true]) {
    testWidgets('a weekend\'s text and today\'s are read at 4.5 : 1 wherever '
        'they stand, ${dark ? 'dark' : 'light'}', (tester) async {
      final scheme = dark ? AppTheme.darkScheme : AppTheme.lightScheme;
      double contrastOn(Color ground) {
        final ink = text(tester).color!;
        expect(ink.a, 1, reason: 'the ink is what is painted');
        return MarkerContrast.contrastRatio(
          ink.computeLuminance(),
          Color(ground.toARGB32()).computeLuminance(),
        );
      }

      final weekend = CalendarDaysOfWeek.weekendColor(scheme);
      for (final accent in [scheme.primary, scheme.error]) {
        for (final isOutside in [false, true]) {
          for (final band in [
            null,
            accent.withValues(alpha: PickerMetrics.rangeWash),
          ]) {
            final on = band == null
                ? scheme.pageGround
                : Color.alphaBlend(band, scheme.pageGround);
            final reason = '$accent, outside: $isOutside, band: $band';
            await pump(
              tester,
              day(textColor: weekend, isOutside: isOutside, band: band),
              dark: dark,
            );
            expect(contrastOn(on), greaterThanOrEqualTo(4.5), reason: reason);

            await pump(
              tester,
              day(
                ownColor: accent,
                isToday: true,
                isOutside: isOutside,
                band: band,
              ),
              dark: dark,
            );
            expect(
              contrastOn(
                Color.alphaBlend(
                  accent.withValues(alpha: PickerMetrics.todayWash),
                  on,
                ),
              ),
              greaterThanOrEqualTo(4.5),
              reason: 'today, $reason',
            );
          }
        }
      }
    });
  }

  testWidgets('a weekend\'s text has its colour, but neither today\'s nor a '
      'selected one\'s', (tester) async {
    const weekend = Color(0xFFB3261E);
    await pump(tester, day(textColor: weekend));
    expect(text(tester).color, weekend);
    await pump(tester, day(textColor: weekend, isToday: true));
    expect(text(tester).color, accent);
    await pump(tester, day(textColor: weekend, isSelected: true));
    expect(text(tester).color, CalendarDayCell.onAccent(accent));
  });

  testWidgets('the focus line is inside its edge, and clear of a fill or a '
      'ring', (tester) async {
    await pump(tester, day(hasLine: true));
    var line = sideOf(mark(tester))!;
    expect(line.color, scheme.primary);
    expect(line.width, 2);
    expect(line.strokeAlign, BorderSide.strokeAlignInside);

    for (final marked in [
      day(hasLine: true, isSelected: true),
      // A ring of its own: inside it the two would be one.
      day(hasLine: true, isToday: true, todayStyle: CalendarTodayStyle.ring),
    ]) {
      await pump(tester, marked);
      line = sideOf(mark(tester))!;
      expect(line.color, scheme.onSurface);
      expect(line.width, 2);
      expect(line.strokeAlign, greaterThan(BorderSide.strokeAlignOutside));
    }
    await pump(tester, day(hasLine: true, isToday: true));
    expect(sideOf(mark(tester))!.color, scheme.primary);
  });

  testWidgets('it leaves the keys to its grid, which says where its line is', (
    tester,
  ) async {
    var answers = 0;
    void answer() => answers++;
    for (final child in [day(onTap: answer), month(onTap: answer)]) {
      await pump(tester, child);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(sideOf(mark(tester)), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(answers, 0);
    }
    await pump(tester, month(hasLine: true));
    expect(sideOf(mark(tester))!.color, scheme.primary);
  });

  testWidgets('a month\'s name keeps clear of both ends of its stadium, and is '
      'drawn smaller to', (tester) async {
    for (final isToday in [false, true]) {
      await pump(
        tester,
        month(label: 'Septembrie', isSelected: true, isToday: isToday),
        zoom: PickerMetrics.maxTextScale,
      );
      final name = tester.getRect(find.text('Septembrie'));
      final stadium = shape(tester);
      expect(name.left - stadium.left, greaterThanOrEqualTo(8));
      expect(stadium.right - name.right, greaterThanOrEqualTo(8));
      expect(stadium.size, const Size(92, 28));
    }
    await pump(tester, month());
    final drawn = tester.getSize(find.text('May'));
    await pump(tester, day());
    expect(
      drawn.height,
      tester.getSize(find.text('8')).height,
      reason: 'a short one is as large as a day',
    );
  });

  for (final child in [
    day(onTap: null),
    day(onTap: null, isSelected: true, hasLine: true),
    day(onTap: null, isToday: true, textColor: accent),
    month(onTap: null, isSelected: true, isToday: true),
  ]) {
    testWidgets('off it is faint and nothing else: ${child.label}, '
        '${child.isSelected ? 'selected' : ''}'
        '${child.isToday ? 'today' : ''}', (tester) async {
      await pump(tester, child);
      expect(
        text(tester).color,
        scheme.onSurface.withValues(alpha: FormMetrics.disabledOpacity),
      );
      expect(text(tester).fontWeight, FontWeight.w500);
      await pointAt(tester);
      expect(layers(tester), everyElement(const BoxDecoration()));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('going off under the pointer, or pressed, it keeps no tint', (
    tester,
  ) async {
    for (final isPressed in [false, true]) {
      await pump(tester, day());
      final mouse = await pointAt(tester);
      if (isPressed) {
        await mouse.down(tester.getCenter(cell));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await pump(tester, day(onTap: null));
      expect(tester.takeException(), isNull);
      expect(layers(tester), everyElement(const BoxDecoration()));
      if (isPressed) await mouse.up();
      await mouse.removePointer();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('it is a button that tells its state', (tester) async {
    await pump(tester, month(isSelected: true));
    expect(
      tester.getSemantics(find.text('May')),
      isSemantics(
        label: 'May 2026',
        isButton: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    await pump(tester, month(onTap: null));
    expect(
      tester.getSemantics(find.text('May')),
      isSemantics(
        label: 'May 2026',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
      ),
    );
  });

  testWidgets('its text follows the zoom to the cap of the pickers', (
    tester,
  ) async {
    await pump(tester, day(), zoom: 3);
    final drawn = tester.widget<Text>(
      find.descendant(of: cell, matching: find.byType(Text)),
    );
    expect(drawn.textScaler!.scale(10), 10 * PickerMetrics.maxTextScale);
    expect(shape(tester).size, const Size(28, 28));
  });
}

void _nothing() {}
