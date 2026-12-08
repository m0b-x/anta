import 'package:equatable/equatable.dart';

sealed class CheckDetailEvent extends Equatable {
  const CheckDetailEvent();

  @override
  List<Object?> get props => [];
}

/// The page has opened: read the check as soon as the list's bloc knows
/// today and the calendar has loaded, on the year holding today.
final class CheckDetailOpened extends CheckDetailEvent {
  const CheckDetailOpened();
}

/// The year nav's ◄ (`direction < 0`) or ►: refused before the year of the
/// check's first period, after the running year, and for a yearly check,
/// which has no nav.
final class CheckDetailYearStepped extends CheckDetailEvent {
  final int direction;

  const CheckDetailYearStepped(this.direction);

  @override
  List<Object?> get props => [direction];
}

/// The year nav's Today slot: back to the running year.
final class CheckDetailYearHome extends CheckDetailEvent {
  const CheckDetailYearHome();
}

/// The period sheet opened on the period starting [day] (date-only UTC):
/// the state carries what that period counted from now until
/// [CheckDetailPeriodClosed], read again with every read that lands.
final class CheckDetailPeriodOpened extends CheckDetailEvent {
  final DateTime day;

  const CheckDetailPeriodOpened(this.day);

  @override
  List<Object?> get props => [day];
}

/// The period sheet closed: the state drops its evidence.
final class CheckDetailPeriodClosed extends CheckDetailEvent {
  const CheckDetailPeriodClosed();
}

/// The bloc's own: the list's bloc emitted — today, the week start, the
/// catalogue or the look may have moved. A page never adds it.
final class CheckDetailListChanged extends CheckDetailEvent {
  const CheckDetailListChanged();
}

/// The bloc's own: the calendar's bloc emitted a loaded state. The bloc
/// reads the calendar's newest state, so a burst reads once. A page never
/// adds it.
final class CheckDetailCalendarChanged extends CheckDetailEvent {
  const CheckDetailCalendarChanged();
}

/// The bloc's own: `CalendarChecks.changes` fired (AM). A page never adds
/// it.
final class CheckDetailStoreChanged extends CheckDetailEvent {
  const CheckDetailStoreChanged();
}

/// The bloc's own: the next slice of the read begun under [generation],
/// queued behind a frame (AZ); a newer generation makes it stale, and it
/// reads nothing. A page never adds it.
final class CheckDetailReadDue extends CheckDetailEvent {
  final int generation;

  const CheckDetailReadDue(this.generation);

  @override
  List<Object?> get props => [generation];
}
