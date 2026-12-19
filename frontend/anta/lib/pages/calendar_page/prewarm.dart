part of '../calendar_page.dart';

/// Warming the bloc's day cache for the months either side of the one in
/// view, so the first drag onto a neighbour is a cache hit.
mixin _CalendarPrewarm on _CalendarResolvers {
  /// Warms [CalendarBloc.eventsForDay] for the month before and after
  /// [focusedDay], so the first drag onto either neighbour is a cache hit
  /// instead of a cold scan across all its visible days. Read-only —
  /// dispatches nothing, calls `setState` on nothing — so, unlike the
  /// memoized lookup itself, it is safe to run outside build.
  ///
  /// **One task per month, at [Priority.idle], and both halves of that
  /// matter.** A post-frame callback would run on the UI thread before the
  /// next vsync, so paying 84 cold lookups there during a continuous swipe
  /// relocates jank rather than removing it. But idle priority alone only
  /// governs when a task *starts*: `SchedulerBinding` runs one queued task to
  /// completion per event-loop turn, so a single task covering both months
  /// would still block for both once it began. Queuing them separately halves
  /// that worst case and — because the scheduling strategy is re-consulted
  /// per task — lets the second month defer if a fling starts after the
  /// first. The default strategy skips idle tasks while transient callbacks
  /// are pending, so they wait out the drag and stay queued, never dropped.
  ///
  /// Each task re-checks [mounted] and the state independently: they land at
  /// least a frame apart, and either could change in between (a pop, a
  /// database switch, a fast page-to-page swipe).
  void _schedulePrewarm(DateTime focusedDay) {
    for (final monthOffset in _prewarmMonthOffsets) {
      SchedulerBinding.instance.scheduleTask(() {
        if (!mounted) return;
        final state = context.read<CalendarBloc>().state;
        if (state is! CalendarPageLoaded) return;
        // Idle tasks are deferred, never dropped, so a fling through ten
        // months leaves twenty of them queued and the ones that run after it
        // settles would warm months the grid has long left behind — 42
        // lookups each, every one outside the day cache's window, written
        // cold. The window is defined around the focus of the moment the
        // warming happens, not the moment it was asked for.
        if (!prewarmMonthIsNear(focusedDay, state.focusedDay)) return;
        _prewarmMonth(focusedDay, monthOffset);
      }, Priority.idle);
    }
  }

  /// The window this fills — radius 1 month around [focusedDay] — is
  /// strictly inside [CalendarBloc]'s day-cache eviction window (radius 3):
  /// same "months relative to focus" definition, different radii, so nothing
  /// warmed here is ever evicted before the grid gets to read it.
  void _prewarmMonth(DateTime focusedDay, int monthOffset) {
    final bloc = context.read<CalendarBloc>();
    final monthAnchor = DateTime.utc(
      focusedDay.year,
      focusedDay.month + monthOffset,
    );
    final startingDayOfWeek = startingDayOfWeekFor(_appearance.weekStart);
    for (final day in gridDaysForMonth(monthAnchor, startingDayOfWeek)) {
      bloc.eventsForDay(day);
    }
  }
}

/// Days in the grid window [gridDaysForMonth] returns — a fixed six-week
/// span, always a superset of what [TableCalendar] actually shows for one
/// month (4-6 rows depending on the month and week-start), so a prewarm can
/// never miss a day the real page paints.
@visibleForTesting
const int prewarmGridDayCount = 42;

/// Months either side of the focused one that [_CalendarViewState] warms —
/// radius 1, deliberately inside `CalendarBloc`'s radius-3 eviction window.
const List<int> _prewarmMonthOffsets = [-1, 1];

/// Whether a prewarm asked for around [capturedFocus] is still worth running
/// with the grid focused on [currentFocus] — i.e. whether the captured month
/// is itself still one of the months [_prewarmMonthOffsets] covers.
///
/// Whole months, the unit the window is defined in: a task queued at idle
/// priority waits out a fling and runs with a focus the grid has moved on
/// from, and warming a month nobody is looking at is 42 lookups the day cache
/// evicts before anything reads them.
@visibleForTesting
bool prewarmMonthIsNear(DateTime capturedFocus, DateTime currentFocus) {
  final months =
      (capturedFocus.year - currentFocus.year) * 12 +
      capturedFocus.month -
      currentFocus.month;
  return months == 0 || _prewarmMonthOffsets.contains(months);
}

/// The [prewarmGridDayCount]-day window `table_calendar`'s `PageView` pages
/// to for [monthAnchor] — same first-visible-day arithmetic as
/// `CalendarCore._getDaysBefore` (a pub.dev package, not forked; this is a
/// standalone reimplementation of a few lines of ISO-weekday math, not a call
/// into it). A fixed 42-day span from the correct start is always a superset
/// of the real page, whatever its row count.
@visibleForTesting
List<DateTime> gridDaysForMonth(
  DateTime monthAnchor,
  StartingDayOfWeek startingDayOfWeek,
) {
  final firstOfMonth = DateTime.utc(monthAnchor.year, monthAnchor.month);
  final startWeekdayNumber =
      StartingDayOfWeek.values.indexOf(startingDayOfWeek) + 1;
  final daysBefore = (firstOfMonth.weekday + 7 - startWeekdayNumber) % 7;
  final firstVisible = firstOfMonth.subtract(Duration(days: daysBefore));
  return [
    for (var i = 0; i < prewarmGridDayCount; i++)
      firstVisible.add(Duration(days: i)),
  ];
}
