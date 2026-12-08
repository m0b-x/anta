import 'dart:io';
import 'dart:ui' show Locale;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/event_digest.dart';
import 'package:anta/services/alert_scheduler.dart';
import 'package:anta/services/calendar_check_service.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/category_profile_service.dart';
import 'package:anta/services/category_service.dart';
import 'package:anta/services/event_alert_service.dart';
import 'package:anta/services/event_digest_service.dart';
import 'package:anta/services/event_occurrence_service.dart';
import 'package:anta/services/event_presence_service.dart';
import 'package:anta/services/event_skip_service.dart';
import 'package:anta/services/sync/app_sync_apply_hooks.dart';
import 'package:anta/services/sync/sync_apply_hooks.dart';
import 'package:anta/services/sync/sync_table_binding.dart';

import '../../database/support/db_test_support.dart';
import '../../database/support/merge_contract.dart' show newerHlc;

void _resetCalendar() {
  CalendarEventService.reset();
  CategoryService.reset();
  CategoryProfileService.reset();
  EventOccurrenceService.reset();
  EventPresenceService.reset();
  EventSkipService.reset();
  EventAlertService.reset();
  EventDigestService.reset();
  CalendarCheckService.reset();
}

/// What a pull costs the calendar once the hooks know the run's tables
/// (scalability record §5.6, S14): the services whose tables merged reload,
/// categories always, a pulled event is one keyed read, and a remote mark
/// re-plans the alerts only under an enabled report digest. Every service is
/// live over one counted database, as it is while the calendar is open.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late StatementCounter counter;
  late AppDatabase db;
  late CalendarEventService events;
  late List<String> calls;
  late AppSyncApplyHooks hooks;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_hooks_scope');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
  });

  tearDownAll(() async {
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    _resetCalendar();
    counter = StatementCounter();
    db = await openTestDatabase(interceptor: counter);
    await CategoryService.forTesting(db);
    await CategoryProfileService.forTesting(db);
    await EventOccurrenceService.forTesting(db);
    await EventPresenceService.forTesting(db);
    await EventSkipService.forTesting(db);
    await EventAlertService.forTesting(db);
    await EventDigestService.forTesting(db);
    await CalendarCheckService.forTesting(db);
    events = await CalendarEventService.forTesting(db);
    await events.upsert(
      CalendarEvent(
        id: 'gym',
        title: 'Gym',
        categoryId: 'gym',
        startDate: DateTime.utc(2026, 11, 2),
      ),
    );
    calls = [];
    hooks = AppSyncApplyHooks(
      reconcileAlerts: () async => calls.add('reconcile'),
      strings: () async => lookupAppLocalizations(const Locale('en')),
      now: () => DateTime(2026, 11, 8, 9),
    );
  });

  tearDown(() async {
    _resetCalendar();
    await db.close();
  });

  SyncAppliedRow applied(String key) => SyncAppliedRow(
    rowKey: key,
    result: MergeResult.applied,
    tombstone: false,
  );

  /// A run the way the puller announces it: the page, then the run.
  Future<void> pull(String table, List<SyncAppliedRow> rows) async {
    await hooks.beforePage(table);
    await hooks.afterPage(table, rows);
    await hooks.afterRun({SyncInvalidation.calendar, SyncInvalidation.alerts});
  }

  List<String> selectsOn(String table) => [
    for (final s in counter.selects)
      if (RegExp('"$table"').hasMatch(s.sql)) s.sql,
  ];

  group('a remote presence mark', () {
    Future<void> markRemotely() async {
      final day = DateTime.utc(2026, 11, 2);
      await db.eventAbsenceDao.setStatus('gym', day, PresenceStatus.missed);
      counter.reset();
      await pull('calendar_event_absences', [
        applied(dayEnvelopeKey('gym', day)),
      ]);
    }

    test('reloads the presence facade and categories, reads no event and '
        're-plans nothing while no report digest is on', () async {
      await markRemotely();

      expect(EventPresence.marksFor('gym'), {
        DateTime.utc(2026, 11, 2): PresenceStatus.missed,
      });
      expect(selectsOn('calendar_events'), isEmpty);
      expect(selectsOn('calendar_event_absences'), hasLength(1));
      for (final untouched in [
        'calendar_event_occurrences',
        'calendar_event_skips',
        'calendar_event_alerts',
        'calendar_category_alerts',
        'event_digests',
        'calendar_category_profiles',
      ]) {
        expect(selectsOn(untouched), isEmpty, reason: untouched);
      }
      // The categories' reload is three reads (the bind check, the built-in
      // seed check, the list); the presence table is the fourth.
      expect(
        counter.selects,
        hasLength(4),
        reason:
            'the presence table and the categories, nothing else:\n'
            '${counter.statements.join('\n')}',
      );
      expect(calls, isEmpty);
    });

    test('re-plans the alerts when a report digest is on', () async {
      await (await EventDigestService.forTesting(db)).create(
        const EventDigest(id: 'monthly', cadence: DigestCadence.monthlyReport),
      );

      await markRemotely();

      expect(calls, ['reconcile']);
    });

    test('re-plans the alerts when a check notifies, with no report digest '
        '(S5a)', () async {
      await (await CalendarCheckService.forTesting(db)).create(
        CalendarCheck(
          id: 'draft',
          rules: const [
            CheckRule(categoryIds: {'gym'}, target: 3),
          ],
          result: const CheckNotice(on: true),
          createdAt: DateTime.utc(2026),
        ),
      );

      await markRemotely();

      expect(calls, ['reconcile']);
    });

    test('and a pulled profile alike', () async {
      await (await CalendarCheckService.forTesting(db)).create(
        CalendarCheck(
          id: 'draft',
          rules: const [
            CheckRule(categoryIds: {'gym'}, target: 3),
          ],
          reminder: const CheckNotice(on: true, offset: 2),
          createdAt: DateTime.utc(2026),
        ),
      );
      await hooks.beforePage('calendar_category_profiles');
      await hooks.afterPage('calendar_category_profiles', [applied('p1')]);
      await hooks.afterRun({
        SyncInvalidation.calendar,
        SyncInvalidation.alerts,
      });

      expect(calls, ['reconcile']);
    });
  });

  group('a pulled check', () {
    CalendarCheck check(String id, {bool notifies = false}) => CalendarCheck(
      id: id,
      rules: const [
        CheckRule(categoryIds: {'gym'}, target: 3),
      ],
      result: CheckNotice(on: notifies),
      createdAt: DateTime.utc(2026),
    );

    /// A check another device wrote: stored past the service, as a merge
    /// stores it, then announced the way the puller announces its page —
    /// an alerts-only run, as `CalendarChecksBinding` invalidates.
    Future<void> pullCheck(String id, {bool notifies = false}) async {
      await db.calendarCheckDao.upsertCheck(
        CalendarChecksCompanion(
          id: Value(id),
          payload: Value(check(id, notifies: notifies).encodePayload()),
          notifies: Value(notifies),
        ),
      );
      counter.reset();
      await hooks.beforePage('calendar_checks');
      await hooks.afterPage('calendar_checks', [applied(id)]);
      await hooks.afterRun({SyncInvalidation.alerts});
    }

    test('reloads the check service, so the facade answers the pulled '
        'row, and reads no event', () async {
      await pullCheck('pulled');

      expect([for (final c in CalendarChecks.all) c.id], ['pulled']);
      expect(selectsOn('calendar_checks'), isNotEmpty);
      expect(selectsOn('calendar_events'), isEmpty);
      expect(selectsOn('calendar_event_absences'), isEmpty);
      expect(selectsOn('calendar_category_profiles'), isEmpty);
    });

    test('asks a pass while a check notifies', () async {
      await pullCheck('pulled', notifies: true);

      expect(calls, ['reconcile']);
    });

    test('asks none while no check notifies', () async {
      await pullCheck('pulled');

      expect(calls, isEmpty);
    });

    test('asks one when the pulled row was the last check notifying, so the '
        'pass takes its notice down', () async {
      await db.calendarCheckDao.upsertCheck(
        CalendarChecksCompanion(
          id: const Value('loud'),
          payload: Value(check('loud', notifies: true).encodePayload()),
          notifies: const Value(true),
        ),
      );
      await (await CalendarCheckService.forTesting(db)).reload();
      expect(CalendarChecks.anyNotifying, isTrue);

      await db.calendarCheckDao.softDeleteById('loud');
      counter.reset();
      await hooks.beforePage('calendar_checks');
      await hooks.afterPage('calendar_checks', [applied('loud')]);
      await hooks.afterRun({SyncInvalidation.alerts});

      expect(CalendarChecks.all, isEmpty);
      expect(calls, ['reconcile']);
    });

    test('asks one when it deleted the last check notifying before any '
        'checks\' service was live — a cold start\'s first pull, or the '
        'first after a database switch — and builds none to ask', () async {
      await db.calendarCheckDao.upsertCheck(
        CalendarChecksCompanion(
          id: const Value('loud'),
          payload: Value(check('loud', notifies: true).encodePayload()),
          notifies: const Value(true),
        ),
      );
      final stored = await db.select(db.calendarChecks).getSingle();
      CalendarCheckService.reset();
      expect(CalendarCheckService.isLive, isFalse);
      final ruleReads = <bool>[];
      // The app's own reads, over this suite's database: a service built
      // here would load the merged tombstone and call it "before".
      hooks = AppSyncApplyHooks(
        reconcileAlerts: () async => calls.add('reconcile'),
        reloadAlerts: () async =>
            (await CalendarCheckService.forTesting(db)).reload(),
        reportDigestOrCheckNotifies: () async {
          await CalendarCheckService.forTesting(db);
          final holds = AlertScheduler.reportDigestOrCheckNotifies;
          ruleReads.add(holds);
          return holds;
        },
        strings: () async => lookupAppLocalizations(const Locale('en')),
        now: () => DateTime(2026, 11, 8, 9),
      );

      await db.calendarCheckDao.mergeRemoteCheck(
        stored.copyWith(
          hlcTimestamp: newerHlc,
          isDeleted: true,
          deletedAt: Value(DateTime.utc(2026, 11, 8).toLocal()),
        ),
      );
      await hooks.beforePage('calendar_checks');
      await hooks.afterPage('calendar_checks', [applied('loud')]);
      await hooks.afterRun({SyncInvalidation.alerts});

      expect(CalendarChecks.all, isEmpty);
      expect(calls, ['reconcile']);
      expect(ruleReads, isEmpty, reason: 'the before-read builds nothing');
    });

    test('asks one when no checks\' service was live as the page opened, '
        'though one was built before the run ended — the Checks page opened '
        'mid-sync, or a backup — and loaded the merged rows', () async {
      await db.calendarCheckDao.upsertCheck(
        CalendarChecksCompanion(
          id: const Value('loud'),
          payload: Value(check('loud', notifies: true).encodePayload()),
          notifies: const Value(true),
        ),
      );
      final stored = await db.select(db.calendarChecks).getSingle();
      CalendarCheckService.reset();
      expect(CalendarCheckService.isLive, isFalse);

      await db.calendarCheckDao.mergeRemoteCheck(
        stored.copyWith(
          hlcTimestamp: newerHlc,
          isDeleted: true,
          deletedAt: Value(DateTime.utc(2026, 11, 8).toLocal()),
        ),
      );
      await hooks.beforePage('calendar_checks');
      await hooks.afterPage('calendar_checks', [applied('loud')]);
      await CalendarCheckService.forTesting(db);
      expect(CalendarChecks.anyNotifying, isFalse);
      await hooks.afterRun({SyncInvalidation.alerts});

      expect(calls, ['reconcile']);
    });

    group('the reading taken as the page opens', () {
      // What the hooks' "is a checks' service live" answers, faked over the
      // live service of `setUp`, whose rule never holds here.
      late bool live;

      setUp(() {
        live = true;
        hooks = AppSyncApplyHooks(
          reconcileAlerts: () async => calls.add('reconcile'),
          strings: () async => lookupAppLocalizations(const Locale('en')),
          now: () => DateTime(2026, 11, 8, 9),
          checksLive: () => live,
        );
      });

      /// One run's checks page; [liveAtEnd] is what the reading answers once
      /// the page committed.
      Future<void> run({
        required bool liveAsOpened,
        bool liveAtEnd = true,
        MergeResult result = MergeResult.applied,
        bool told = true,
      }) async {
        live = liveAsOpened;
        await hooks.beforePage('calendar_checks');
        await hooks.afterPage('calendar_checks', [
          SyncAppliedRow(rowKey: 'quiet', result: result, tombstone: false),
        ]);
        live = liveAtEnd;
        if (told) await hooks.afterRun({SyncInvalidation.alerts});
      }

      test('a service live as the page opened, with the rule unchanged, '
          'asks none', () async {
        await run(liveAsOpened: true);

        expect(calls, isEmpty);
      });

      test('none live as the page opened asks one, whatever is live by the '
          'run\'s end', () async {
        await run(liveAsOpened: false);

        expect(calls, ['reconcile']);
      });

      test('two runs in a row never share a reading', () async {
        await run(liveAsOpened: false);
        await run(liveAsOpened: true);

        expect(calls, ['reconcile'], reason: 'the second run asks none');
      });

      test('a page that changed nothing, so the run was never told, or that '
          'threw before its end, leaves nothing to the next run', () async {
        await run(
          liveAsOpened: false,
          result: MergeResult.unchanged,
          told: false,
        );
        // The page's transaction threw: no `afterPage`.
        live = false;
        await hooks.beforePage('calendar_checks');
        await run(liveAsOpened: true);

        expect(calls, isEmpty);
      });
    });

    test('beside a calendar page, reloads the checks and patches the event '
        'cache, never reading it whole', () async {
      await db.calendarCheckDao.upsertCheck(
        CalendarChecksCompanion(
          id: const Value('pulled'),
          payload: Value(check('pulled').encodePayload()),
        ),
      );
      counter.reset();

      await hooks.beforePage('calendar_events');
      await hooks.afterPage('calendar_events', [applied('gym')]);
      await hooks.beforePage('calendar_checks');
      await hooks.afterPage('calendar_checks', [applied('pulled')]);
      await hooks.afterRun({
        SyncInvalidation.calendar,
        SyncInvalidation.alerts,
      });

      expect([for (final c in CalendarChecks.all) c.id], ['pulled']);
      expect(selectsOn('calendar_events'), hasLength(1));
      expect(selectsOn('calendar_events').single, contains(' IN '));
      expect(selectsOn('calendar_event_absences'), isEmpty);
    });
  });

  test('a pulled event is one keyed read of the event table, patched into '
      'the cache and announced as current', () async {
    final now = DateTime.now();
    await db.calendarEventDao.upsert(
      CalendarEventsCompanion.insert(
        id: 'pulled',
        title: 'Pulled',
        category: 'gym',
        startDate: DateTime.utc(2026, 11, 1),
        ruleKind: 'oneTime',
        createdAt: now,
        updatedAt: now,
      ),
    );
    final heard = <CalendarExternalChange>[];
    final subscription = CalendarEventService.externalChanges.listen(heard.add);
    addTearDown(subscription.cancel);
    counter.reset();

    await pull('calendar_events', [applied('pulled')]);
    await pumpEventQueue();

    final reads = selectsOn('calendar_events');
    expect(reads, hasLength(1));
    expect(reads.single, contains(' IN '));
    expect([for (final e in events.events) e.id], ['pulled', 'gym']);
    expect(heard.single.cacheCurrent, isTrue);
    expect(calls, ['reconcile']);
  });

  test('a run whose shared read took a category out of the hidden set reads '
      'the events whole, not only the ids its pages named', () async {
    final now = DateTime.now();
    await db.calendarEventDao.upsert(
      CalendarEventsCompanion.insert(
        id: 'pulled',
        title: 'Pulled',
        category: 'gym',
        startDate: DateTime.utc(2026, 11, 1),
        ruleKind: 'oneTime',
        createdAt: now,
        updatedAt: now,
      ),
    );
    counter.reset();

    await hooks.beforePage('calendar_events');
    await hooks.afterPage('calendar_events', [applied('pulled')]);
    await hooks.afterRun({
      SyncInvalidation.calendar,
      SyncInvalidation.alerts,
      SyncInvalidation.unhidden,
    });

    final reads = selectsOn('calendar_events');
    expect(reads, hasLength(1));
    expect(reads.single, isNot(contains(' IN ')));
    expect([for (final e in events.events) e.id], ['pulled', 'gym']);
  });

  test('a pull whose tables were never heard reloads every service, as '
      'before', () async {
    counter.reset();

    await hooks.afterRun({SyncInvalidation.calendar, SyncInvalidation.alerts});

    expect(selectsOn('calendar_events'), hasLength(1));
    expect(selectsOn('calendar_event_absences'), hasLength(1));
    // Every live service's whole table, once — twelve reads, the checks'
    // among them: no row names an owner, so the events never ask whose rows
    // are a partner's; the templates, presets and views are not live here,
    // so none is built to be read.
    expect(
      counter.selects,
      hasLength(12),
      reason: counter.statements.join('\n'),
    );
    expect(calls, ['reconcile']);
  });

  test('the tables heard are spent by the run: the next run starts '
      'empty', () async {
    await pull('calendar_event_absences', [
      applied(dayEnvelopeKey('gym', DateTime.utc(2026, 11, 2))),
    ]);
    counter.reset();

    await hooks.afterRun({SyncInvalidation.calendar, SyncInvalidation.alerts});

    expect(selectsOn('calendar_events'), hasLength(1));
  });

  test('a page announced after the run was told belongs to no run: the '
      'next mark still skips the re-plan', () async {
    // The puller's re-filed notes come after `afterRun`, with no
    // `beforePage` of their own.
    await pull('calendar_event_absences', [
      applied(dayEnvelopeKey('gym', DateTime.utc(2026, 11, 2))),
    ]);
    await hooks.afterPage('notes', [applied('stranded')]);
    calls.clear();

    await pull('calendar_event_absences', [
      applied(dayEnvelopeKey('gym', DateTime.utc(2026, 11, 3))),
    ]);

    expect(calls, isEmpty);
  });

  test('a run that changed nothing is never told, and the re-filed notes '
      'after it still widen no run', () async {
    // The puller skips `afterRun` when no page changed a row.
    await hooks.beforePage('calendar_event_absences');
    await hooks.afterPage('calendar_event_absences', const [
      SyncAppliedRow(
        rowKey: 'gym|0',
        result: MergeResult.keptLocal,
        tombstone: false,
      ),
    ]);
    await hooks.afterPage('notes', [applied('stranded')]);

    await pull('calendar_event_absences', [
      applied(dayEnvelopeKey('gym', DateTime.utc(2026, 11, 3))),
    ]);

    expect(calls, isEmpty);
  });

  test('a profile-only pull re-plans nothing while no report digest is '
      'on', () async {
    await pull('calendar_category_profiles', [applied('gym')]);

    expect(calls, isEmpty);
  });

  test('a page whose rows all came out unchanged adds no table', () async {
    counter.reset();

    await pull('calendar_events', const [
      SyncAppliedRow(
        rowKey: 'gym',
        result: MergeResult.unchanged,
        tombstone: false,
      ),
    ]);

    // No table heard: the run reloads whole, as an unknown run does.
    expect(selectsOn('calendar_events'), hasLength(1));
    expect(selectsOn('calendar_events').single, isNot(contains(' IN ')));
  });

  test('a table outside both known sets reloads the calendar whole', () async {
    counter.reset();

    await hooks.beforePage('some_new_table');
    await hooks.afterPage('some_new_table', [applied('x')]);
    await hooks.beforePage('calendar_event_absences');
    await hooks.afterPage('calendar_event_absences', [
      applied(dayEnvelopeKey('gym', DateTime.utc(2026, 11, 2))),
    ]);
    await hooks.afterRun({SyncInvalidation.calendar, SyncInvalidation.alerts});

    expect(selectsOn('calendar_events'), hasLength(1));
    expect(selectsOn('calendar_event_skips'), hasLength(1));
    expect(calls, ['reconcile']);
  });
}
