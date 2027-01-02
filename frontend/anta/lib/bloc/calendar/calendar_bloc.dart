import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../constants/calendar_cache_limits.dart';
import '../../constants/calendar_categories.dart';
import '../../constants/event_alerts.dart';
import '../../constants/event_digests.dart';
import '../../constants/public_holidays.dart';
import '../../models/calendar_event.dart';
import '../../models/calendar_grid_filters.dart';
import '../../models/event_alert.dart';
import '../../models/share_overview.dart';
import '../../services/alert_removal_notice.dart';
import '../../services/alert_scheduler.dart';
import '../../services/calendar_event_service.dart';
import '../../services/category_profile_service.dart';
import '../../services/category_service.dart';
import '../../services/event_occurrence_service.dart';
import '../../services/event_presence_service.dart';
import '../../services/event_alert_service.dart';
import '../../services/event_digest_service.dart';
import '../../services/event_skip_service.dart';
import '../../services/event_template_service.dart';
import '../../services/event_window_index.dart';
import '../../services/note_money_ledger_service.dart';
import '../../services/public_holiday_service.dart';
import '../../services/share_service.dart';
import '../../utils/event_agenda.dart';
import 'calendar_event.dart';
import 'calendar_state.dart';

export 'calendar_event.dart';
export 'calendar_state.dart';

part 'calendar_bloc/state.dart';
part 'calendar_bloc/service.dart';
part 'calendar_bloc/shares_scan.dart';
part 'calendar_bloc/day_cache.dart';
part 'calendar_bloc/loading.dart';
part 'calendar_bloc/alerts_and_shares.dart';
part 'calendar_bloc/event_writes.dart';
part 'calendar_bloc/occurrences.dart';

class CalendarBloc extends _CalendarBlocBase
    with
        _CalendarBlocService,
        _CalendarBlocSharesScan,
        _CalendarBlocDayCache,
        _CalendarBlocLoading,
        _CalendarBlocAlertsAndShares,
        _CalendarBlocEventWrites,
        _CalendarBlocOccurrences {
  /// Half-width, in months, of the window [_evictColdDayCacheEntries] keeps
  /// warm around the focused month — [dayCacheWindowFor]'s single
  /// definition, shared with `_CalendarViewState`'s neighbour-month prewarm
  /// *and* [_partitionFor]. The prewarm only ever fills the month immediately
  /// before/after (radius 1), strictly inside this radius, so nothing it just
  /// warmed is evicted — or falls outside the partition — before it can be
  /// read.
  static const int _dayCacheWindowMonths = 3;

  CalendarBloc({
    required FutureOr<CalendarEventService> service,
    AlertReconciler? alertReconciler,
    AlertWriter? alertWriter,
    AllAlertsReconciler? allAlertsReconciler,
    Future<DigestWriter> Function()? digestWriter,
    Future<ShareService> Function()? shareService,
  }) : super(
         seed: service,
         reconcileAlerts: alertReconciler ?? AlertScheduler.reconcileEventById,
         writeAlerts: alertWriter ?? EventAlertService.replaceForEventById,
         reconcileAllAlerts:
             allAlertsReconciler ?? AlertScheduler.reconcileAllQuietly,
         digestWriter: digestWriter ?? EventDigestService.getInstance,
         shareService: shareService ?? ShareService.getInstance,
       ) {
    on<LoadCalendarEvents>(_onLoad);
    on<SelectCalendarDay>(_onSelectDay);
    on<ChangeFocusedDay>(_onChangeFocusedDay);
    on<ChangeCalendarFormat>(_onChangeFormat);
    on<ChangeCalendarFilters>(_onChangeCalendarFilters);
    on<CreateCalendarEvent>(_onCreateEvent);
    on<UpdateCalendarEvent>(_onUpdateEvent);
    on<RestoreRemovedEvent>(_onRestoreRemovedEvent);
    on<DeleteCalendarEvent>(_onDeleteEvent);
    on<SetOccurrenceDescription>(_onSetOccurrenceDescription);
    on<ClearOccurrenceDescription>(_onClearOccurrenceDescription);
    on<SetOccurrencePresence>(_onSetOccurrencePresence);
    on<SetOccurrenceSkipped>(_onSetOccurrenceSkipped);
    on<ClearOccurrenceSkipped>(_onClearOccurrenceSkipped);
    on<SetOccurrenceSkips>(_onSetOccurrenceSkips);
    on<ToggleEventAlert>(_onToggleEventAlert);
    // Each write carries the event's whole set, so two quick ones that
    // overtook each other would leave the older set stored.
    on<SetEventAlerts>(_onSetEventAlerts, transformer: _oneAtATime);
    on<CopySharedEvent>(_onCopySharedEvent);
    on<SetEventShared>(_onSetEventShared);
    on<CategoryAlertsChanged>(_onCategoryAlertsChanged);
    on<SaveEventDigest>(_onSaveEventDigest);
    on<DeleteEventDigest>(_onDeleteEventDigest);
    on<ToggleEventDigest>(_onToggleEventDigest);
    on<ExternalCalendarChange>(_onExternalChange);
    on<RefreshCalendarView>(_onRefreshView);
    _externalChanges = CalendarEventService.externalChanges.listen((change) {
      if (isClosed) return;
      add(
        ExternalCalendarChange(
          revision: change.revision,
          cacheCurrent: change.cacheCurrent,
          eventsMerged: change.eventsMerged,
        ),
      );
    });
  }

  late final StreamSubscription<void> _externalChanges;

  /// Start (inclusive) and end (exclusive) of the months [_dayCache] keeps
  /// warm around [focusedDay]'s month: [_dayCacheWindowMonths] before and
  /// after. Deliberately not extended to [_monthNetCache]: that cache is
  /// keyed by month and already capped at 36 entries — six times this
  /// window's width — and `headerTitleBuilder` reads it exactly once per
  /// build, so the double-lookup-in-one-frame race this method exists to
  /// close cannot happen there. Pruning it to this window on every page turn
  /// would trade a cache that already survives a multi-year paging session
  /// for one that forgets everything past three months, with no matching bug
  /// to justify it.
  static (DateTime start, DateTime endExclusive) dayCacheWindowFor(
    DateTime focusedDay,
  ) {
    final start = DateTime.utc(
      focusedDay.year,
      focusedDay.month - _dayCacheWindowMonths,
    );
    final endExclusive = DateTime.utc(
      focusedDay.year,
      focusedDay.month + _dayCacheWindowMonths + 1,
    );
    return (start, endExclusive);
  }

  @override
  Future<void> close() async {
    await _externalChanges.cancel();
    return super.close();
  }
}
