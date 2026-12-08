import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/calendar_check.dart';
import '../utils/calendar_check_notice_planner.dart';

/// Synchronous, in-memory facade over the live rows of `calendar_checks`
/// (**v59**), published by `CalendarCheckService` — `EventDigests`' shape:
/// O(1) reads while rows build, silent while unconfigured, so a reader lives
/// under the calendar's load or awaits the service itself.
abstract final class CalendarChecks {
  static List<CalendarCheck> _all = const [];
  static Map<String, CalendarCheck> _byId = const {};
  static int _revision = 0;
  static bool _anyNotifying = false;

  /// Every live check in display order, unreadable ones included.
  /// Unmodifiable.
  static List<CalendarCheck> get all => _all;

  /// Bumped whenever what the facade holds changes, so a page that lists
  /// checks, or a memo of their verdicts, can key on it; a republish of the
  /// same checks — an unchanged save — leaves it where it was.
  static int get revision => _revision;

  /// Never closed: it outlives every [resetCache], so a bloc subscribed
  /// before a database switch still hears the new database's checks.
  static final StreamController<void> _changes =
      StreamController<void>.broadcast();

  /// Fires whenever [revision] moves (AM): a check written from any surface
  /// reaches every checks bloc already open, and a republish of the same
  /// checks fires nothing.
  static Stream<void> get changes => _changes.stream;

  /// Whether a readable, enabled check has a notice on — what makes a write
  /// that arms nothing else still ask for an alert pass (record §4.11).
  static bool get anyNotifying => _anyNotifying;

  /// The check with [id], or `null`.
  static CalendarCheck? byId(String id) => _byId[id];

  /// Replaces the cache wholesale. [checks] must already be unmodifiable —
  /// [all] hands it straight out.
  static void updateCache(List<CalendarCheck> checks) {
    if (listEquals(_all, checks)) return;
    _all = checks;
    _byId = {for (final check in checks) check.id: check};
    _anyNotifying = CheckNotifyingRule.taken(checks).isNotEmpty;
    _revision++;
    _changes.add(null);
  }

  /// Drops everything. Part of the `DatabaseLifecycle` reset contract: a
  /// check leaked from a closed database would be judged and armed against
  /// the newly opened one's events.
  static void resetCache() {
    _all = const [];
    _byId = const {};
    _anyNotifying = false;
    _revision++;
    _changes.add(null);
  }
}
