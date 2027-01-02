@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/calendar_colors.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/day_cell_tint.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/day_bars_resolver.dart';
import 'package:anta/services/day_titles_resolver.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/calendar_title_cell.dart';
import 'package:anta/widgets/overview_month_grid.dart';

import '../widgets/support/layout_errors.dart';
import 'support/golden_matrix.dart';

/// The month's grid of the Mac's Overview on the page's ground
/// (`docs/macos-overview-spec.md` §2): as wide as beside the day column in the
/// window as it opens, where its cells name their events, and in the smallest
/// one, where they have bars. In a month of six weeks and one of five, each
/// with a day that holds more than fits, a fast day and a picked one.
void main() {
  const wide = Size(720, 680);
  const narrow = Size(380, 360);
  const cells = [
    GoldenCell(
      dark: false,
      locale: Locale('en'),
      textScale: 1.0,
      size: wide,
      platform: TargetPlatform.macOS,
    ),
    GoldenCell(
      dark: true,
      locale: Locale('de'),
      textScale: 1.0,
      size: wide,
      platform: TargetPlatform.macOS,
    ),
    GoldenCell(
      dark: false,
      locale: Locale('en'),
      textScale: 1.0,
      size: narrow,
      platform: TargetPlatform.macOS,
    ),
    GoldenCell(
      dark: true,
      locale: Locale('de'),
      textScale: 1.0,
      size: narrow,
      platform: TargetPlatform.macOS,
    ),
  ];

  for (final cell in cells) {
    for (final (name, month) in [
      ('six', DateTime.utc(2025, 6)),
      ('five', DateTime.utc(2025, 7)),
    ]) {
      testWidgets(
        'the month grid of the Overview, $name weeks, ${cell.label}',
        (tester) async {
          setGoldenSurface(tester, cell);
          final errors = await layoutErrorsDuring(
            () => tester.pumpWidget(goldenApp(cell, home: _Month(month))),
          );
          expect(errors, isEmpty);
          expect(
            find.byType(CalendarTitleCell),
            cell.size == wide ? findsWidgets : findsNothing,
          );
          expect(
            find.byType(CalendarDayCell),
            cell.size == wide ? findsNothing : findsWidgets,
          );
          await expectGolden('overview_month_grid_mac_$name', cell);
        },
      );
    }
  }
}

/// [month] with its days filled: the 9th is today, the 18th is picked.
class _Month extends StatelessWidget {
  const _Month(this.month);

  final DateTime month;

  DateTime _day(int day) => DateTime.utc(month.year, month.month, day);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final ground = Theme.of(context).colorScheme.pageGround;
    CalendarEvent event(String title, int color, {int? hour}) => CalendarEvent(
      id: title,
      title: title,
      categoryId: 'other',
      startDate: month,
      rule: const OneTimeRecurrence(),
      time: hour == null ? null : EventTime(startMinute: hour * 60),
      colorValue: color,
    );
    final swim = event('Swim', 0xFF1E88E5, hour: 7);
    final pale = event('Quarterly planning with everyone', 0xFFFDD835);
    final events = {
      for (final day in [2, 4, 9, 11, 16, 18, 23, 25, 30]) _day(day): [swim],
      _day(5): [pale],
      _day(14): [event('Brunch with the neighbours', 0xFF43A047)],
      _day(18): [pale, swim],
      _day(20): [
        pale,
        swim,
        for (final (index, title) in const [
          'Leg day',
          'Dentist',
          'Call home',
          'Cinema',
          'Groceries',
        ].indexed)
          event(title, 0xFFE53935, hour: 9 + index),
      ],
    };
    final titles = DayTitlesResolver.defaults(
      l10n,
      showFasting: false,
      showMoney: false,
    );
    const bars = DayBarsResolver(providers: [EventDayBarProvider()]);
    final fast = DayCellTint(
      wash: CalendarColors.fasting.withValues(
        alpha: CalendarColors.fastingTintAlpha,
      ),
    );
    return Scaffold(
      backgroundColor: ground,
      body: OverviewMonthGrid(
        month: month,
        today: _day(9),
        pickedDay: _day(18),
        appearance: const CalendarAppearance(),
        ground: ground,
        canPick: (day) => day == _day(13) || events.containsKey(day),
        titlesFor: (day) => titles.resolve(day, events[day] ?? const []),
        barsFor: (day) => bars.resolve(day, events[day] ?? const []),
        tintFor: (day) => day == _day(13) ? fast : DayCellTint.empty,
        fastingNumberColorFor: (_) => null,
        onDayPicked: (_) {},
        onWholeMonth: () {},
        onMonthLeft: (_) {},
        onMonthSwiped: (_) {},
        onMorePressed: (_) {},
        onEventPressed: (_, _) {},
        onEventMenu: (_, _, _) {},
      ),
    );
  }
}
