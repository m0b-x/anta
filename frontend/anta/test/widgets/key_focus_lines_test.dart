import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_bounds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/key_focus_lines.dart';
import 'package:anta/widgets/month_year_picker_sheet.dart';
import 'package:anta/widgets/picker_cell.dart';
import 'package:anta/widgets/second_click_area.dart';

import '../support/mac_layout_variant.dart';
import 'support/painted_color.dart';

/// That the focus line is the keyboard's: gone at a click, back at a key that
/// moves or presses. What each control draws for it is `focus_ring_test`'s.
void main() {
  setUp(KeyFocusLines.install);
  // Which also puts the mode back, the process's own.
  tearDown(KeyFocusLines.uninstall);

  final l10n = lookupAppLocalizations(const Locale('en'));
  final date = find.widgetWithText(FormPickerRow, 'Date');
  final repeat = find.widgetWithText(FormPickerRow, 'Repeat');
  final button = find.widgetWithIcon(IconButton, Icons.add_rounded);
  final field = find.byType(TextField);

  /// Which controls of the page show a focus line, by their label or glyph.
  Set<String> lines(WidgetTester tester) {
    final color = AppTheme.light().colorScheme.primary;
    bool isLine(BorderSide side) =>
        side.width == ShellMetrics.focusRingWidth && side.color == color;
    bool holdsLine(Finder control) => find
        .descendant(
          of: control,
          matching: find.byWidgetPredicate(
            (widget) => switch (widget) {
              DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(border: Border(:final top)),
              ) =>
                isLine(top),
              Material(shape: OutlinedBorder(:final side)) => isLine(side),
              _ => false,
            },
          ),
        )
        .evaluate()
        .isNotEmpty;
    return {
      if (holdsLine(date)) 'date',
      if (holdsLine(repeat)) 'repeat',
      if (holdsLine(button)) 'button',
    };
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  Future<void> click(WidgetTester tester, Finder target) async {
    await tester.tap(target, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  /// A click on nothing, which moves no focus.
  Future<void> clickAway(WidgetTester tester) async {
    await tester.tapAt(const Offset(900, 700), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  /// Two rows, a button and a field. The first row opens [open], and a month
  /// and year where a test names nothing.
  Future<void> pump(
    WidgetTester tester, {
    Future<Object?> Function(BuildContext anchor)? open,
  }) async {
    useMacLayout(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: [SecondClickArea.routes],
        builder: (_, child) => SecondClickArea(child: child!),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FormRowGroup(
                    children: [
                      FormPickerRow(
                        label: 'Date',
                        onOpen:
                            open ??
                            (anchor) => MonthYearPickerSheet.show(
                              anchor,
                              anchor: anchor,
                              initialDate: DateTime.utc(2026, 9, 25),
                              firstDate: CalendarBounds.earliest,
                              lastDate: CalendarBounds.latest,
                              accent: Theme.of(anchor).colorScheme.primary,
                            ),
                      ),
                      FormPickerRow(label: 'Repeat', onTap: () {}),
                    ],
                  ),
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.add_rounded),
                  ),
                  const TextField(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  bool hasKeys(WidgetTester tester, Finder control) => find
      .descendant(
        of: control,
        matching: find.byElementPredicate(
          (e) => e == FocusManager.instance.primaryFocus?.context,
        ),
      )
      .evaluate()
      .isNotEmpty;

  testWidgets('a row that has the keys after a pick by mouse shows no line and '
      'no fill, and Tab then shows the next control\'s', (tester) async {
    await pump(tester);
    final at = tester.getRect(date).centerLeft + const Offset(8, 0);
    final atRest = await paintedColor(tester, at);
    await click(tester, date);
    await click(
      tester,
      find.bySemanticsIdentifier(SemanticsIds.monthYearMonth(3)),
    );
    expect(find.byType(MonthYearPickerSheet), findsNothing);
    expect(hasKeys(tester, date), isTrue);
    expect(lines(tester), isEmpty);
    expect(await paintedColor(tester, at), atRest);

    await press(tester, LogicalKeyboardKey.tab);
    expect(hasKeys(tester, repeat), isTrue);
    expect(lines(tester), {'repeat'});
  });

  testWidgets('a control reached by Tab shows it until a click anywhere', (
    tester,
  ) async {
    await pump(tester);
    for (final name in ['date', 'repeat', 'button']) {
      await press(tester, LogicalKeyboardKey.tab);
      expect(lines(tester), {name});
      await clickAway(tester);
      expect(lines(tester), isEmpty, reason: name);
      expect(FocusManager.instance.primaryFocus!.hasPrimaryFocus, isTrue);
      // Back where it was, for the next Tab to go on from.
      await press(tester, LogicalKeyboardKey.home);
      expect(lines(tester), {name});
    }
  });

  testWidgets('each key that moves or presses brings it back', (tester) async {
    await pump(tester);
    await press(tester, LogicalKeyboardKey.tab);
    await press(tester, LogicalKeyboardKey.tab);
    for (final key in [
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.escape,
      LogicalKeyboardKey.home,
      LogicalKeyboardKey.end,
      LogicalKeyboardKey.pageUp,
      LogicalKeyboardKey.pageDown,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
    ]) {
      await clickAway(tester);
      expect(lines(tester), isEmpty);
      await press(tester, key);
      expect(
        FocusManager.instance.highlightMode,
        FocusHighlightMode.traditional,
        reason: key.debugName,
      );
      expect(lines(tester), hasLength(1), reason: key.debugName);
    }
  });

  testWidgets('a modifier alone, a shortcut of ⌘ and a letter do not', (
    tester,
  ) async {
    await pump(tester);
    await press(tester, LogicalKeyboardKey.tab);
    await clickAway(tester);
    for (final key in [
      LogicalKeyboardKey.metaLeft,
      LogicalKeyboardKey.shiftLeft,
      LogicalKeyboardKey.altLeft,
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.keyA,
    ]) {
      await press(tester, key);
      expect(lines(tester), isEmpty, reason: key.debugName);
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(lines(tester), isEmpty);
  });

  testWidgets('a space typed into a field is a letter', (tester) async {
    await pump(tester);
    await click(tester, field);
    await press(tester, LogicalKeyboardKey.space);
    expect(FocusManager.instance.highlightMode, FocusHighlightMode.touch);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(FocusManager.instance.highlightMode, FocusHighlightMode.traditional);
  });

  testWidgets('a click takes it from a month as well, whose grid hears of no '
      'change', (tester) async {
    await pump(tester);
    await click(tester, date);
    bool hasLine() => tester
        .widgetList<PickerCell>(find.byType(PickerCell))
        .any((cell) => cell.hasLine);
    for (var tab = 0; tab < 10 && !hasLine(); tab++) {
      await press(tester, LogicalKeyboardKey.tab);
    }
    expect(hasLine(), isTrue);
    await click(tester, find.text(l10n.monthYearPickerTitle));
    expect(hasLine(), isFalse);
  });

  testWidgets('a date a click left without its line is not answered by ↩, '
      'which shows the line (F41)', (tester) async {
    DateTime? picked;
    await pump(
      tester,
      open: (anchor) async => picked = await CalendarDatePickerSheet.pickSingle(
        anchor,
        anchor: anchor,
        initialDate: DateTime.utc(2026, 9, 25),
        firstDate: CalendarBounds.earliest,
        lastDate: CalendarBounds.latest,
        appearance: const CalendarAppearance(),
      ),
    );
    bool hasLine() => tester
        .widgetList<PickerCell>(find.byType(PickerCell))
        .any((cell) => cell.hasLine);
    // By the keys, so the grid itself knows of no click.
    await press(tester, LogicalKeyboardKey.tab);
    await press(tester, LogicalKeyboardKey.enter);
    expect(hasLine(), isTrue);
    await click(
      tester,
      find.widgetWithIcon(IconButton, Icons.chevron_right_rounded),
    );
    expect(hasLine(), isFalse);

    await press(tester, LogicalKeyboardKey.enter);
    expect(picked, isNull);
    expect(hasLine(), isTrue);
    await press(tester, LogicalKeyboardKey.enter);
    expect(picked, DateTime.utc(2026, 10, 25));
  });

  testWidgets('taken out, it leaves the mode to Flutter', (tester) async {
    await pump(tester);
    await clickAway(tester);
    KeyFocusLines.uninstall();
    addTearDown(KeyFocusLines.install);
    expect(
      FocusManager.instance.highlightStrategy,
      FocusHighlightStrategy.automatic,
    );
    await press(tester, LogicalKeyboardKey.tab);
    expect(lines(tester), {'date'});
    await clickAway(tester);
    expect(lines(tester), {'date'});
  });
}
