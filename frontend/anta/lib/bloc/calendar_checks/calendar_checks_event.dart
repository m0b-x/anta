import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../bloc/calendar/calendar_state.dart';
import '../../constants/calendar_check_metrics.dart';
import '../../constants/category_kinds.dart';
import '../../models/calendar_check.dart';
import '../../utils/calendar_check_periods.dart';

sealed class ChecksEvent extends Equatable {
  const ChecksEvent();

  @override
  List<Object?> get props => [];
}

/// The page has opened: read the scale and the appearance, wait for the
/// checks, then list once the calendar has loaded — on the timeframe holding
/// today, never a stored one (AX).
final class ChecksOpened extends ChecksEvent {
  const ChecksOpened();
}

/// The calendar bloc emitted a loaded state: a relist when its events or a
/// revision moved, nothing otherwise. The bloc lists over the calendar's
/// newest state, not [calendar], so a burst queued behind a fold lists once.
final class ChecksCalendarChanged extends ChecksEvent {
  final CalendarPageLoaded calendar;

  const ChecksCalendarChanged(this.calendar);

  // Identity, never a value compare: the calendar's states carry every
  // event.
  @override
  List<Object?> get props => [identityHashCode(calendar)];
}

/// `CalendarChecks.changes` fired (AM): a check was written somewhere, or the
/// database switched under the page.
final class ChecksStoreChanged extends ChecksEvent {
  const ChecksStoreChanged();
}

/// The band's scale menu answered: the new scale's timeframe holding the
/// earlier of the shown timeframe's end and today (the pages spec's default
/// B), and the scale stored once it has listed.
final class ChecksScalePicked extends ChecksEvent {
  final CheckScale scale;

  const ChecksScalePicked(this.scale);

  @override
  List<Object?> get props => [scale];
}

/// ◄ (`direction < 0`) or ►: the neighbouring timeframe, refused before the
/// history's floor and after the running one.
final class ChecksStepped extends ChecksEvent {
  final int direction;

  const ChecksStepped(this.direction);

  @override
  List<Object?> get props => [direction];
}

/// The band's Today slot: back to the timeframe holding today.
final class ChecksHomePressed extends ChecksEvent {
  const ChecksHomePressed();
}

/// The wall clock moved to another day while the page was open: the
/// timeframe that held the old today moves to the one holding the new one,
/// and every verdict is asked again, since each is "as of today".
final class ChecksDayChanged extends ChecksEvent {
  final DateTime today;

  const ChecksDayChanged(this.today);

  @override
  List<Object?> get props => [today];
}

/// The app came back to the front or a page above closed: the week start
/// may have moved in the settings and the database may have switched, and
/// the categories and holidays change with no calendar event.
final class ChecksResumed extends ChecksEvent {
  const ChecksResumed();
}

/// The Checks page itself is in front again — its own resume or a route
/// above it popped — after its settings were asked again: the moment it
/// adopts a date moved on a linked page (`docs/calendar-linked-views-roadmap.md`
/// §4.3). A check's page or the editor asking for the list under them never
/// sends this.
final class ChecksRevealed extends ChecksEvent {
  const ChecksRevealed();
}

/// The editor handed [check] back (AM): one with no id is created, any
/// other is written in place. [done] answers once, with whether the store
/// took it — `false` for a refusal or a failure, never an error — so the
/// page says the outcome it got; it is no part of the event's identity.
///
/// [base] is the draft an edit's form opened with: given, the save lands on
/// the check as the table holds it when the store writes it, carrying only
/// the units [check] changed from [base] (EH, EK). A save with none is
/// written whole.
final class ChecksSaveRequested extends ChecksEvent {
  final CalendarCheck check;
  final CalendarCheck? base;
  final Completer<bool>? done;

  const ChecksSaveRequested(this.check, {this.base, this.done});

  @override
  List<Object?> get props => [check, base];
}

/// The editor's Delete or a check page's, already confirmed there; [done] as
/// [ChecksSaveRequested]'s.
final class ChecksDeleteRequested extends ChecksEvent {
  final String id;
  final Completer<bool>? done;

  const ChecksDeleteRequested(this.id, {this.done});

  @override
  List<Object?> get props => [id];
}

/// A check's page paused ([enabled] false) or resumed the check with [id]
/// (AA); [done] as [ChecksSaveRequested]'s. It carries the value wanted,
/// never a toggle, so a second press before the first has landed asks for
/// the same thing rather than undoing it.
final class ChecksEnabledRequested extends ChecksEvent {
  final String id;
  final bool enabled;
  final Completer<bool>? done;

  const ChecksEnabledRequested(this.id, this.enabled, {this.done});

  @override
  List<Object?> get props => [id, enabled];
}

/// What a period sheet's press came to ([ChecksLeaveOutRequested]).
enum CheckLeaveOutOutcome {
  /// The store took the new set of left-out days.
  written,

  /// The store wrote nothing: the check, as the table holds it, is judged
  /// per another period than the sheet's now (DZ), or its set would not
  /// change.
  nothingToSend,

  /// The store refused it — the check is gone, deleted or unreadable in the
  /// table (EK), or the set would pass [CheckMetrics.maxExcused] (CV) — or
  /// there was no store, or the write failed.
  refused,
}

/// A period sheet's press (N): the period from [start] to [end] of the
/// check with [id] left out ([leaveOut]) or counted again, as the sheet
/// showed it — judged per [kind]. It carries what is wanted, never a copy
/// of the check: the store reads the check as the table holds it, behind
/// any write queued before the press, and writes only the left-out days
/// onto it (EI, EK). [done] answers once, never with an error.
final class ChecksLeaveOutRequested extends ChecksEvent {
  final String id;
  final DateTime start;
  final DateTime end;
  final bool leaveOut;
  final PeriodShape kind;
  final Completer<CheckLeaveOutOutcome>? done;

  const ChecksLeaveOutRequested(
    this.id, {
    required this.start,
    required this.end,
    required this.leaveOut,
    required this.kind,
    this.done,
  });

  @override
  List<Object?> get props => [id, start, end, leaveOut, kind];
}

/// The bloc's own: the next slice of the reads begun by the fold of
/// [generation] — its list, then its streaks (AX, AZ). Queued behind a
/// frame, so a step or a pick pressed meanwhile is handled first; a fold
/// since makes it stale, and it reads nothing. A page never adds it.
final class ChecksReadDue extends ChecksEvent {
  final int generation;

  const ChecksReadDue(this.generation);

  @override
  List<Object?> get props => [generation];
}
