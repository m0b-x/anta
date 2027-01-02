import 'dart:async';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/event_digests.dart';
import 'package:anta/models/alert_hub_entry.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/category_alert.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/event_digest.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/partner_look.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/pages/alerts_page.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/event_digest_service.dart';
import 'package:anta/services/permission_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shell_harness.dart';

/// The Alerts page as the Mac seats it, over rows a suite hands it, on a
/// Monday of June 2025 that is the same whenever the suite runs.
///
/// Its clock starts at [start] and goes with the test's own, so a pump of an
/// hour makes an alert of that hour pass. What a switch writes lands in the
/// facades, and the next read of the page has it from there.
class SeatedAlerts {
  SeatedAlerts._();

  /// Registers the set-up and the tear-down; for the top of a `main`.
  static SeatedAlerts register() {
    final alerts = SeatedAlerts._();
    setUp(alerts._setUp);
    tearDown(alerts._tearDown);
    return alerts;
  }

  static const CalendarCategory gym = CalendarCategory(
    id: 'gym',
    name: 'Gym',
    colorValue: 0xFF43A047,
    iconKey: 'fitness_center',
    sortOrder: 0,
    isBuiltIn: false,
  );

  /// Monday, eight in the morning.
  static final DateTime start = DateTime(2025, 6, 2, 8);

  static DateTime at(int day, int hour, [int minute = 0]) =>
      DateTime(2025, 6, day, hour, minute);

  /// On the second of June, three events; on the third, two.
  static final CalendarEvent legDay = event('leg', 'Leg day', 2, 18);
  static final CalendarEvent tea = event(
    'tea',
    'Tea timer',
    2,
    9,
  ).copyWith(categoryId: 'other', removeAfterAlert: true);
  static final CalendarEvent swim = event('swim', 'Swim', 3, 7);
  static final CalendarEvent shift = CalendarEvent(
    id: 'shift',
    title: 'Night shift',
    categoryId: 'gym',
    startDate: DateTime.utc(2025, 6, 3),
    rule: const OneTimeRecurrence(),
    time: const EventTime(startMinute: 20 * 60),
    fromPartner: true,
  );

  static CalendarEvent event(String id, String title, int day, int hour) =>
      CalendarEvent(
        id: id,
        title: title,
        categoryId: 'gym',
        startDate: DateTime.utc(2025, 6, day),
        rule: const OneTimeRecurrence(),
        time: EventTime(startMinute: hour * 60),
      );

  static EventAlert alert(
    CalendarEvent event, {
    AlertMode mode = AlertMode.ring,
    int offsetMinutes = 10,
    bool enabled = true,
  }) => EventAlert(
    id: 'alert-${event.id}',
    eventId: event.id,
    mode: mode,
    offsetMinutes: offsetMinutes,
    enabled: enabled,
  );

  /// The alert [event] has from its category.
  static EventAlert inherited(CalendarEvent event) => const CategoryAlert(
    id: 'category',
    categoryId: 'gym',
    offsetMinutes: 30,
  ).toEventAlert(event.id);

  /// [event]'s [alert] as the scheduler lists it: at the event's start less
  /// the alert's offset.
  static AlertHubEntry entry(CalendarEvent event, {EventAlert? alert}) {
    final own = alert ?? SeatedAlerts.alert(event);
    final day = event.startDate;
    return AlertHubEntry(
      event: event,
      alert: own,
      day: day,
      fireAt: DateTime(
        day.year,
        day.month,
        day.day,
        0,
        event.time!.startMinute - own.offsetMinutes,
      ),
      partnerName: event.fromPartner ? 'Maria' : null,
    );
  }

  static const EventDigest nextDays = EventDigest(
    id: 'next-days',
    name: 'Next days',
    cadence: DigestCadence.daily,
    minute: 21 * 60,
  );
  static const EventDigest birthdays = EventDigest(
    id: 'birthdays',
    name: 'Birthdays',
    enabled: false,
  );

  static DigestHubEntry sending(EventDigest digest, DateTime at) =>
      DigestHubEntry(
        digest: digest,
        fireAt: at,
        spanStart: DateTime.utc(at.year, at.month, at.day),
        spanEnd: DateTime.utc(at.year, at.month, at.day),
        count: 3,
      );

  /// What the page reads at each load, for a test to change under it.
  List<AlertHubEntry> entries = [];
  List<DigestHubEntry> sendings = [];
  PartnerLook partnerLook = const PartnerLook();

  /// What a phone would ask its banners of.
  PermissionService? permissions;

  /// How often the page read its rows, and how often it asked for a history.
  int reads = 0;
  int historyReads = 0;

  /// Completed by a test that holds a read back, which answers what was stored
  /// as it began.
  Completer<void>? heldBack;
  bool failsToRead = false;

  /// Completed by a test that holds a switch's write back.
  Completer<void>? heldWrite;
  bool failsToWrite = false;

  /// What the clock has gone on by while no timer of this process ran.
  Duration slept = Duration.zero;

  late CalendarBloc bloc;
  late ShellHarness shell;

  void _setUp() {
    entries = [];
    sendings = [];
    partnerLook = const PartnerLook();
    permissions = null;
    reads = 0;
    historyReads = 0;
    heldBack = null;
    failsToRead = false;
    heldWrite = null;
    failsToWrite = false;
    slept = Duration.zero;
    shell = ShellHarness();
    bloc = CalendarBloc(
      service: Completer<CalendarEventService>().future,
      alertReconciler: (_, _) async {},
      alertWriter: (eventId, alerts, {knownIds}) async {
        await _write();
        _own = {..._own, eventId: List.unmodifiable(alerts)};
        EventAlerts.updateCache(byEvent: _own);
      },
      allAlertsReconciler: (_) async {},
      digestWriter: () async => _DigestSwitch(_write),
    );
    hold(const []);
    CalendarCategories.updateCache(const [gym]);
  }

  Future<void> _tearDown() async {
    await bloc.close();
    EventAlerts.resetCache();
    EventDigests.resetCache();
    CalendarCategories.updateCache(const []);
  }

  Map<String, List<EventAlert>> _own = {};

  Future<void> _write() async {
    await heldWrite?.future;
    if (failsToWrite) throw StateError('the disk is full');
  }

  /// An all-day [event]'s alert with no time of its own, which rings at this
  /// device's default: [_stored] says when, by that default as it is then.
  static AlertHubEntry allDayEntry(CalendarEvent event) => AlertHubEntry(
    event: event.copyWith(clearTime: true),
    alert: alert(event, offsetMinutes: 0),
    day: event.startDate,
    fireAt: _atDefault(event.startDate),
  );

  static DateTime _atDefault(DateTime day) => DateTime(
    day.year,
    day.month,
    day.day,
    0,
    EventAlerts.defaultDayMinute,
  );

  /// [entries], each of an event's own alerts as it is stored by now.
  List<AlertHubEntry> _stored() => [
    for (final entry in entries)
      AlertHubEntry(
        event: entry.event,
        alert: EventAlerts.alertsFor(entry.event.id).firstWhere(
          (alert) => alert.id == entry.alert.id,
          orElse: () => entry.alert,
        ),
        day: entry.day,
        fireAt: entry.event.time == null
            ? _atDefault(entry.day)
            : entry.fireAt,
        partnerName: entry.partnerName,
      ),
  ];

  /// Has the calendar hold [events], which an inherited alert's switch reads.
  void hold(List<CalendarEvent> events) {
    // ignore: invalid_use_of_visible_for_testing_member
    bloc.emit(
      CalendarPageLoaded(
        allEvents: events,
        focusedDay: DateTime.utc(2025, 6, 2),
        selectedDay: DateTime.utc(2025, 6, 2),
      ),
    );
  }

  /// The app around the page; the shell mounts it below this.
  Widget underBloc(Widget app) =>
      BlocProvider<CalendarBloc>.value(value: bloc, child: app);

  /// Seats the page as the sidebar's Alerts does, in an app that is mounted.
  Future<void> open(WidgetTester tester) async {
    final mounted = tester.binding.clock.now();
    _own = {
      for (final entry in entries)
        if (entry.alert.categoryId == null)
          entry.event.id: List.unmodifiable([entry.alert]),
    };
    EventAlerts.updateCache(byEvent: _own);
    unawaited(
      shell.open(
        const NavDestination(NavDestinationKind.alerts),
        page: AlertsPage.forTesting(
          loadEntries: () async {
            reads++;
            if (failsToRead) throw StateError('not read');
            final stored = _stored();
            await heldBack?.future;
            return stored;
          },
          loadRecent: () async {
            historyReads++;
            return const [];
          },
          loadDigests: () async =>
              failsToRead ? throw StateError('not read') : sendings,
          loadPartnerLook: () async => partnerLook,
          permissions: permissions,
          afterDigestSaved: (_) async => false,
          clock: () => start
              .add(tester.binding.clock.now().difference(mounted))
              .add(slept),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }
}

/// The one write a digest's switch makes.
class _DigestSwitch extends Fake implements DigestWriter {
  _DigestSwitch(this._write);

  final Future<void> Function() _write;

  @override
  Future<void> setEnabled(String id, bool enabled) async {
    await _write();
    EventDigests.updateCache([
      for (final digest in EventDigests.all)
        digest.id == id ? digest.copyWith(enabled: enabled) : digest,
    ]);
  }
}
