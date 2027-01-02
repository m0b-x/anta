@Tags(['golden'])
library;

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/calendar_bounds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/utils/second_click.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/month_year_picker_sheet.dart';

import '../widgets/support/layout_errors.dart';
import 'support/golden_matrix.dart';

/// The Mac's date window and its month and year, each beside the row that asked
/// for it. The months are long past: today would move in them.
void main() {
  DateTime d(int month, int day) => DateTime.utc(2026, month, day);

  /// The row, pressed.
  Future<void> open(
    WidgetTester tester,
    GoldenCell cell,
    Future<void> Function(BuildContext anchor) onOpen,
  ) async {
    await tester.pumpWidget(
      goldenApp(
        cell,
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: Theme.of(context).colorScheme.pageGround,
            body: Center(
              child: SizedBox(
                width: 400,
                child: FormRowGroup(
                  children: [FormPickerRow(label: 'ANTA', onOpen: onOpen)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ANTA'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  testWidgets('date window on the Mac with several dates, zoomed in German', (
    tester,
  ) async {
    const cell = GoldenCell(
      dark: false,
      locale: Locale('de'),
      textScale: 1.3,
      size: Size(1280, 800),
      platform: TargetPlatform.macOS,
    );
    setGoldenSurface(tester, cell);
    // As the app hears its clicks: after one the grid shows no focus line.
    SecondClick.instance.listen();
    addTearDown(SecondClick.instance.stopListening);
    final errors = await layoutErrorsDuring(() async {
      await open(
        tester,
        cell,
        (anchor) => CalendarDatePickerSheet.pickOneOrSeveral(
          anchor,
          anchor: anchor,
          initialDate: d(9, 25),
          firstDate: CalendarBounds.earliest,
          lastDate: CalendarBounds.latest,
          appearance: const CalendarAppearance(),
        ),
      );
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.datePickerCount('several')),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
    });
    expect(errors, isEmpty);
    await expectGolden('date_several_mac', cell);
  });

  for (final cell in macGoldenCells) {
    if (cell.size.width < ShellMetrics.foldWidth) continue;

    testWidgets('date window on the Mac, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        if (cell.dark) {
          // A span over two weeks, in a grid that numbers them.
          await open(
            tester,
            cell,
            (anchor) => CalendarDatePickerSheet.pickRange(
              anchor,
              anchor: anchor,
              initialRange: (start: d(9, 9), end: d(9, 22)),
              firstDate: CalendarBounds.earliest,
              lastDate: d(10, 4),
              appearance: const CalendarAppearance(
                showWeekNumbers: true,
                highlightWeekends: true,
              ),
            ),
          );
          return;
        }
        // Several dates, one of them with the keys, over days that are busy.
        await open(
          tester,
          cell,
          (anchor) => CalendarDatePickerSheet.pickOneOrSeveral(
            anchor,
            anchor: anchor,
            initialDate: d(9, 25),
            firstDate: CalendarBounds.earliest,
            lastDate: CalendarBounds.latest,
            appearance: const CalendarAppearance(),
            dayLoad: (day) => day.day % 7 == 0 ? 1 : 0,
          ),
        );
        await tester.tap(
          find.bySemanticsIdentifier(SemanticsIds.datePickerCount('several')),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        for (final day in ['10', '17']) {
          // The grid ends with October's own 10th.
          await tester.tap(find.text(day).first, kind: PointerDeviceKind.mouse);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
      });
      expect(errors, isEmpty);
      await expectGolden('date_window_mac', cell);
    });

    testWidgets('month and year on the Mac, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await open(
          tester,
          cell,
          (anchor) => MonthYearPickerSheet.show(
            anchor,
            anchor: anchor,
            initialDate: d(9, 25),
            firstDate: CalendarBounds.earliest,
            lastDate: CalendarBounds.latest,
            accent: Theme.of(anchor).colorScheme.primary,
          ),
        );
        if (cell.dark) return;
        // A text that is no date, and the keys on a month.
        await tester.enterText(find.byType(TextField), '13/13');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        for (var tab = 0; tab < 4; tab++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        }
        // Off the one that is marked, to February.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
      });
      expect(errors, isEmpty);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.monthYearMonth(12)),
        findsOneWidget,
      );
      await expectGolden('month_year_mac', cell);
    });
  }
}
