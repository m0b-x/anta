import 'calendar_grid_filters.dart';

/// Which page a `CalendarFilterSheet` and its saved filters serve, and so
/// which of a [CalendarGridFilters]' fields they may touch.
///
/// The Overview has its own switches for the day layers, so in [overview] the
/// sheet draws no Also show, and what it hands back — [applied] and
/// [cleared] — keeps the layers and the panel switch as the draft brought
/// them (D6 and §10.7 of `docs/calendar-linked-views-roadmap.md`): a scope
/// never changes an axis it does not draw on the page. What a saved filter
/// holds is another matter: [stored] writes Also show at its defaults,
/// [updated] keeps the base's, and [compared] leaves the layers out. [calendar]
/// is the sheet as it always was, rule for rule.
enum CalendarFilterScope {
  calendar,
  overview;

  /// What a saved filter and a draft are compared by: the whole lens on the
  /// Calendar, the narrowing axes alone on the Overview, where a preset that
  /// differs only in Also show narrows the list the same way.
  CalendarGridFilters compared(CalendarGridFilters filters) => switch (this) {
    calendar => filters.lens,
    overview => filters.narrowingAxes,
  };

  /// Whether [filters] filter anything this scope can show: on the Overview a
  /// layer that is off hides nothing, so it neither enables Reset, Update and
  /// Save as new nor makes a draft read as matching a preset.
  bool narrows(CalendarGridFilters filters) => switch (this) {
    calendar => !filters.isEmpty,
    overview => filters.narrowingCount > 0,
  };

  /// What picking [preset] makes of [current]: the Calendar takes the
  /// preset's lens over its own panel preference, the Overview only the
  /// preset's narrowing axes — so a saved filter that narrows nothing
  /// narrows nothing there (T).
  CalendarGridFilters applied(
    CalendarGridFilters preset,
    CalendarGridFilters current,
  ) => switch (this) {
    calendar => preset.lens.copyWith(panelShowsAll: current.panelShowsAll),
    overview => current.withNarrowingAxesOf(preset),
  };

  /// What a new saved filter stores of [draft]: on the Overview the narrowing
  /// axes with Also show at its defaults, since the draft's layers are not
  /// the user's choice there.
  CalendarGridFilters stored(CalendarGridFilters draft) => switch (this) {
    calendar => draft.lens,
    overview => draft.narrowingAxes,
  };

  /// What Update writes into [base]: on the Overview the draft's narrowing
  /// axes over the base's own Also show, which this scope never showed.
  CalendarGridFilters updated(
    CalendarGridFilters base,
    CalendarGridFilters draft,
  ) => switch (this) {
    calendar => draft.lens,
    overview => base.withNarrowingAxesOf(draft).lens,
  };

  /// What Reset and "No filter" leave of [draft]: every narrowing axis off,
  /// and on the Overview the layers as they came in as well.
  CalendarGridFilters cleared(CalendarGridFilters draft) => switch (this) {
    calendar => draft.cleared(),
    overview => draft.withNarrowingAxesOf(CalendarGridFilters.none),
  };
}
