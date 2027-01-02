import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar_checks/calendar_check_detail_bloc.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/widgets/calendar_check_detail_body.dart';
import 'package:anta/widgets/unified_app_bars.dart';

/// A check as its page shows it on 9 December 2026, for a suite that draws the
/// page or measures it: counted since March, with every state a period can
/// have, and every date in it fixed.
///
/// The one category is [gym], which [publishCheckCategories] publishes first.
abstract final class CheckDetailFixture {
  static final DateTime today = DateTime.utc(2026, 12, 9); // a Wednesday
  static final DateTime since = DateTime.utc(2026, 3, 2);

  static const CalendarCategory gym = CalendarCategory(
    id: 'gym',
    name: 'Gym',
    colorValue: 0xFF3366CC,
    iconKey: 'fitness_center',
    sortOrder: 0,
    isBuiltIn: false,
  );

  static const CheckRule rule = CheckRule(categoryIds: {'gym'}, target: 3);

  static CalendarCheck check({TargetPeriod period = TargetPeriod.week}) =>
      CalendarCheck(
        id: 'c',
        name: 'Gym',
        period: period,
        rules: const [rule],
        createdAt: since,
      );

  /// One period, its count by its state.
  static CheckPeriodResult period(
    DateTime start,
    DateTime end,
    CheckPeriodState state, {
    bool running = false,
  }) {
    final result = CheckRuleResult(
      rule: rule,
      value: state == CheckPeriodState.kept ? 3 : 1,
      target: rule.target,
      state: switch (state) {
        CheckPeriodState.kept => CheckRuleState.satisfied,
        CheckPeriodState.missed => CheckRuleState.unsatisfied,
        _ => CheckRuleState.open,
      },
    );
    return CheckPeriodResult(
      start: start,
      end: end,
      state: state,
      running: running,
      rules: [result],
      fraction: result.fraction,
    );
  }

  static CheckHistoryYear _yearOf(List<CheckPeriodResult> periods) {
    int count(CheckPeriodState state) =>
        periods.where((p) => p.state == state).length;
    return CheckHistoryYear(
      year: today.year,
      periods: periods,
      kept: count(CheckPeriodState.kept),
      missed: count(CheckPeriodState.missed),
      excused: count(CheckPeriodState.excused),
    );
  }

  /// The weeks from [since] to the running one: every sixth missed, the week
  /// of 10 August left out.
  static final CheckHistoryYear weeks = _yearOf([
    for (
      var i = 0, start = since;
      !start.isAfter(today);
      i++, start = DateTime.utc(start.year, start.month, start.day + 7)
    )
      () {
        final end = DateTime.utc(start.year, start.month, start.day + 6);
        final runs = end.isAfter(today);
        return period(
          start,
          end,
          runs
              ? CheckPeriodState.open
              : start == DateTime.utc(2026, 8, 10)
              ? CheckPeriodState.excused
              : i % 6 == 5
              ? CheckPeriodState.missed
              : CheckPeriodState.kept,
          running: runs,
        );
      }(),
  ]);

  /// The days from [since] to today, every third of a month missed.
  static final CheckHistoryYear days = _yearOf([
    for (
      var day = since;
      !day.isAfter(today);
      day = DateTime.utc(day.year, day.month, day.day + 1)
    )
      period(
        day,
        day,
        day == today
            ? CheckPeriodState.open
            : day.day % 3 == 0
            ? CheckPeriodState.missed
            : CheckPeriodState.kept,
        running: day == today,
      ),
  ]);

  /// [of]'s page with [year] read, [reading] another one where it says so.
  static CheckDetailShown shown({
    CalendarCheck? of,
    CheckHistoryYear? year,
    bool reading = false,
  }) {
    final drawn = year ?? weeks;
    final check = of ?? CheckDetailFixture.check();
    return CheckDetailShown(
      check: check,
      kind: check.period,
      today: today,
      appearance: const CalendarAppearance(),
      hapticFeedback: false,
      categoriesRevision: 0,
      now: drawn.periods.last,
      since: since,
      streak: 4,
      bestStreak: 11,
      kept: drawn.kept,
      decided: drawn.kept + drawn.missed,
      shareKept: drawn.kept / (drawn.kept + drawn.missed),
      complete: true,
      allYears: const [2026, 2025],
      yearShown: today.year,
      year: drawn,
      reading: reading,
    );
  }
}

/// Publishes the fixture's category, as the app does before the page opens.
void publishCheckCategories() =>
    CalendarCategories.updateCache(const [CheckDetailFixture.gym]);

/// A check's page with its [state] handed in: the bar with its name over the
/// body, every control of the body answering.
class CheckDetailScreen extends StatelessWidget {
  const CheckDetailScreen({
    super.key,
    required this.state,
    this.onOpenPeriod,
    this.onOpenMark,
    this.openPeriod,
    this.onYearStepped,
  });

  final CheckDetailState state;
  final void Function(CheckPeriodResult period)? onOpenPeriod;
  final void Function(CheckPeriodResult period, BuildContext mark)? onOpenMark;
  final DateTime? openPeriod;
  final ValueChanged<int>? onYearStepped;

  @override
  Widget build(BuildContext context) {
    final labels = CheckLabels(
      AppLocalizations.of(context)!,
      categories: const [CheckDetailFixture.gym],
    );
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.pageGround,
      appBar: SettingsAppBar(
        title: switch (state) {
          CheckDetailShown(:final check) => labels.displayName(check),
          _ => '',
        },
      ),
      body: CalendarCheckDetailBody(
        state: state,
        labels: labels,
        bottomClearance: 0,
        onOpenPeriod: onOpenPeriod ?? (_) {},
        onOpenMark: onOpenMark,
        openPeriod: openPeriod,
        onYearStepped: onYearStepped ?? (_) {},
        onYearHome: () {},
      ),
    );
  }
}
