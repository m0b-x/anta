import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_bounds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/month_year_picker_sheet.dart';

/// The date wheel behind the month title. In single mode its Apply brings
/// the grid to the picked day, rings it and moves the highlight there, and a
/// tap confirms; with the setting on it answers at once, as it used to. Multi
/// mode's wheel only ever navigated, and still does.
void main() {
  DateTime d(int year, int month, int day) => DateTime.utc(year, month, day);
  Finder byId(String id) => find.bySemanticsIdentifier(id);

  Finder gridDay(DateTime day) => find.byWidgetPredicate(
    (w) => w is CalendarDayCell && w.day == day && !w.isOutside,
  );

  bool isPicked(WidgetTester tester, DateTime day) =>
      tester.widget<CalendarDayCell>(gridDay(day)).isSelected;

  /// The ring on a day the wheel landed on: a circle drawn over the cell.
  Finder ring() => find.byWidgetPredicate(
    (w) =>
        w is DecoratedBox &&
        w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).shape == BoxShape.circle &&
        (w.decoration as BoxDecoration).border != null,
  );

  Future<void> host(
    WidgetTester tester,
    Future<void> Function(BuildContext context) onOpen, {
    bool disableAnimations = false,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(412, 915);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: disableAnimations),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => onOpen(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<List<DateTime?>> openSingle(
    WidgetTester tester, {
    bool disableAnimations = false,
  }) async {
    final results = <DateTime?>[];
    await host(tester, (context) async {
      results.add(
        await CalendarDatePickerSheet.pickSingle(
          context,
          initialDate: d(2026, 9, 25),
          firstDate: CalendarBounds.earliest,
          lastDate: CalendarBounds.latest,
          appearance: const CalendarAppearance(),
        ),
      );
    }, disableAnimations: disableAnimations);
    return results;
  }

  /// Opens the wheel from the month title, types [typed] and applies it.
  Future<void> wheelTo(
    WidgetTester tester,
    String title,
    String typed, {
    bool settle = true,
  }) async {
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
    expect(find.byType(MonthYearPickerSheet), findsOneWidget);
    await tester.tap(byId(SemanticsIds.monthYearTyped));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), typed);
    await tester.tap(byId(SemanticsIds.monthYearApply));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  testWidgets('Apply returns to the grid on the picked day, rings it once '
      'and answers nothing', (tester) async {
    final results = await openSingle(tester);

    await wheelTo(tester, 'September 2026', '3/2/2027', settle: false);
    expect(find.byType(MonthYearPickerSheet), findsNothing);
    expect(find.byType(CalendarDatePickerSheet), findsOneWidget);
    expect(find.text('February 2027'), findsOneWidget);
    expect(isPicked(tester, d(2027, 2, 3)), isTrue);
    expect(ring(), findsOneWidget, reason: 'the ring is fading mid-way');

    await tester.pumpAndSettle();
    expect(ring(), findsNothing);
    expect(results, isEmpty);
    expect(isPicked(tester, d(2027, 2, 3)), isTrue);
  });

  testWidgets('a tap on the picked day answers it', (tester) async {
    final results = await openSingle(tester);
    await wheelTo(tester, 'September 2026', '3/2/2027');

    await tester.tap(gridDay(d(2027, 2, 3)));
    await tester.pumpAndSettle();
    expect(results, [d(2027, 2, 3)]);
    expect(find.byType(CalendarDatePickerSheet), findsNothing);
  });

  testWidgets('a tap on another day answers that day', (tester) async {
    final results = await openSingle(tester);
    await wheelTo(tester, 'September 2026', '3/2/2027');

    await tester.tap(gridDay(d(2027, 2, 11)));
    await tester.pumpAndSettle();
    expect(results, [d(2027, 2, 11)]);
  });

  testWidgets('leaving after the wheel answers null', (tester) async {
    final results = await openSingle(tester);
    await wheelTo(tester, 'September 2026', '3/2/2027');

    await tester.tap(byId(SemanticsIds.datePickerCancel));
    await tester.pumpAndSettle();
    expect(results, [null]);
  });

  testWidgets('with reduced motion the day is picked without the ring', (
    tester,
  ) async {
    await openSingle(tester, disableAnimations: true);

    await wheelTo(tester, 'September 2026', '3/2/2027', settle: false);
    expect(isPicked(tester, d(2027, 2, 3)), isTrue);
    expect(ring(), findsNothing);
  });

  testWidgets('with the setting on, Apply answers at once', (tester) async {
    final results = <Set<DateTime>?>[];
    await host(tester, (context) async {
      results.add(
        await showModalBottomSheet<Set<DateTime>>(
          context: context,
          isScrollControlled: true,
          builder: (_) => FractionallySizedBox(
            heightFactor: 0.92,
            child: CalendarDatePickerSheet(
              mode: CalendarDatePickerMode.single,
              initialSelection: {d(2026, 9, 25)},
              firstDate: CalendarBounds.earliest,
              lastDate: CalendarBounds.latest,
              appearance: const CalendarAppearance(),
              wheelSetsDate: true,
            ),
          ),
        ),
      );
    });

    await wheelTo(tester, 'September 2026', '3/2/2027');
    expect(results, [
      {d(2027, 2, 3)},
    ]);
    expect(find.byType(CalendarDatePickerSheet), findsNothing);
  });

  testWidgets('a ring paged away from mid-fade does not replay on the way '
      'back, and a second wheel pick rings again', (tester) async {
    await openSingle(tester);
    await wheelTo(tester, 'September 2026', '3/2/2027', settle: false);
    expect(ring(), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('March 2027'), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('February 2027'), findsOneWidget);
    expect(ring(), findsNothing);
    await tester.pumpAndSettle();

    await wheelTo(tester, 'February 2027', '10/2/2027', settle: false);
    expect(isPicked(tester, d(2027, 2, 10)), isTrue);
    expect(ring(), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('the wheel stays inside a narrow last date', (tester) async {
    final results = <DateTime?>[];
    await host(tester, (context) async {
      results.add(
        await CalendarDatePickerSheet.pickSingle(
          context,
          initialDate: d(2026, 9, 25),
          firstDate: CalendarBounds.earliest,
          lastDate: d(2026, 10, 10),
          appearance: const CalendarAppearance(),
        ),
      );
    });

    await wheelTo(tester, 'September 2026', '25/10/2026');
    expect(results, isEmpty);
    expect(find.text('October 2026'), findsOneWidget);
    expect(isPicked(tester, d(2026, 10, 10)), isTrue);

    await tester.tap(gridDay(d(2026, 10, 10)));
    await tester.pumpAndSettle();
    expect(results, [d(2026, 10, 10)]);
  });

  testWidgets('in Several dates the wheel only travels and the set is '
      'untouched', (tester) async {
    final results = <Set<DateTime>?>[];
    await host(tester, (context) async {
      results.add(
        await CalendarDatePickerSheet.pickOneOrSeveral(
          context,
          initialDate: d(2026, 9, 25),
          firstDate: CalendarBounds.earliest,
          lastDate: CalendarBounds.latest,
          appearance: const CalendarAppearance(),
        ),
      );
    });
    await tester.tap(byId(SemanticsIds.datePickerCount('several')));
    await tester.pumpAndSettle();

    await wheelTo(tester, 'September 2026', '3/2/2027');
    expect(find.text('February 2027'), findsOneWidget);
    expect(isPicked(tester, d(2027, 2, 3)), isFalse);
    expect(ring(), findsNothing);

    await tester.tap(byId(SemanticsIds.datePickerSave));
    await tester.pumpAndSettle();
    expect(results, [
      {d(2026, 9, 25)},
    ]);
  });

  testWidgets('multi mode: the wheel only travels and the set is untouched', (
    tester,
  ) async {
    final results = <Set<DateTime>?>[];
    await host(tester, (context) async {
      results.add(
        await CalendarDatePickerSheet.pickMulti(
          context,
          initialSelection: {d(2026, 9, 25)},
          firstDate: CalendarBounds.earliest,
          lastDate: CalendarBounds.latest,
          appearance: const CalendarAppearance(),
        ),
      );
    });

    await wheelTo(tester, 'September 2026', '3/2/2027');
    expect(find.text('February 2027'), findsOneWidget);
    expect(isPicked(tester, d(2027, 2, 3)), isFalse);
    expect(ring(), findsNothing);

    await tester.tap(byId(SemanticsIds.datePickerSave));
    await tester.pumpAndSettle();
    expect(results, [
      {d(2026, 9, 25)},
    ]);
  });
}
