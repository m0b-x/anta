import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/services/calendar_check_service.dart';

import '../database/support/db_test_support.dart';

/// Runs the real DAO, codec and facade against `NativeDatabase.memory()` —
/// the digest service's suite cloned: the cap, the facade and its revision,
/// the lifecycle reset, the backup round trip — plus what is the checks'
/// own: `notifies` derived on every write, and a row this build cannot read
/// written back by nothing but a delete.
void main() {
  late AppDatabase db;
  late CalendarCheckService service;

  final cardio = CalendarCheck(
    id: 'draft',
    name: '  Cardio ',
    rules: const [
      CheckRule(categoryIds: {'cardio'}, target: 5),
    ],
    sortOrder: 9,
    createdAt: DateTime(2000),
  );

  Future<String> save([CalendarCheck? draft]) async {
    final check = await service.create(draft ?? cardio);
    return check!.id;
  }

  Future<CalendarCheckRow> row(String id) =>
      (db.select(db.calendarChecks)..where((t) => t.id.equals(id))).getSingle();

  /// A row a newer build wrote, put in place the way a pull or a restore
  /// would, then read by this build.
  Future<void> storeUnreadable(String id) async {
    await db.calendarCheckDao.upsertCheck(
      CalendarChecksCompanion.insert(
        id: id,
        name: const Value('From the future'),
        payload: '{"v":2,"rules":[]}',
        notifies: const Value(true),
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        hlcTimestamp: 'h',
        deviceId: 'd',
      ),
    );
    await service.reload();
  }

  setUp(() async {
    CalendarCheckService.reset();
    db = await openTestDatabase();
    service = await CalendarCheckService.forTesting(db);
  });

  tearDown(() async {
    CalendarCheckService.reset();
    await db.close();
  });

  test('a fresh database has no checks, and the facade agrees', () {
    expect(service.checks, isEmpty);
    expect(CalendarChecks.all, isEmpty);
    expect(CalendarChecks.anyNotifying, isFalse);
  });

  test(
    'create assigns an id, trims the name, appends and stamps now',
    () async {
      final before = CalendarChecks.revision;
      final started = DateTime.now().subtract(const Duration(seconds: 1));

      final first = await save();
      final second = await save(cardio.copyWith(name: 'Second'));

      expect(first, isNot('draft'));
      final check = CalendarChecks.byId(first)!;
      expect(check.name, 'Cardio');
      expect(check.rules, cardio.rules);
      expect(check.sortOrder, 0);
      expect(CalendarChecks.byId(second)!.sortOrder, 1);
      expect(check.createdAt.isAfter(started), isTrue);
      expect(CalendarChecks.revision, greaterThan(before));
      expect(CalendarChecks.all, service.checks);
    },
  );

  test('create refuses a draft that would not read back', () async {
    expect(await service.create(cardio.copyWith(rules: const [])), isNull);
    expect(
      await service.create(
        cardio.copyWith(rules: const [CheckRule(measure: CheckMeasure.number)]),
      ),
      isNull,
    );
    expect(service.checks, isEmpty);
  });

  test('create refuses at the cap', () async {
    for (var i = 0; i < CheckMetrics.maxChecks; i++) {
      await save(cardio.copyWith(name: 'Check $i'));
    }

    expect(CheckMetrics.maxChecks, 50);
    expect(service.isFull, isTrue);
    expect(await service.create(cardio), isNull);
    expect(CalendarChecks.all, hasLength(CheckMetrics.maxChecks));
  });

  test('notifies follows the notices on every write', () async {
    final id = await save();
    expect((await row(id)).notifies, isFalse);
    expect(CalendarChecks.anyNotifying, isFalse);

    final noisy = CalendarChecks.byId(
      id,
    )!.copyWith(reminder: const CheckNotice(on: true, offset: 1));
    expect(await service.save(noisy), isTrue);
    expect((await row(id)).notifies, isTrue);
    expect(CalendarChecks.anyNotifying, isTrue);
    expect(await db.calendarCheckDao.hasNotifying(), isTrue);

    expect(await service.setEnabled(id, false), isTrue);
    expect(CalendarChecks.anyNotifying, isFalse, reason: 'paused');
    expect((await row(id)).notifies, isTrue, reason: 'the column is kept');
    expect(await db.calendarCheckDao.hasNotifying(), isFalse);

    await service.setEnabled(id, true);
    await service.save(
      CalendarChecks.byId(id)!.copyWith(reminder: const CheckNotice()),
    );
    expect((await row(id)).notifies, isFalse);
    expect(CalendarChecks.anyNotifying, isFalse);
  });

  test('revision moves on a change and not on an unchanged save', () async {
    final id = await save();
    final stored = CalendarChecks.byId(id)!;
    final before = CalendarChecks.revision;
    final version = (await row(id)).version;

    expect(await service.save(stored), isTrue);
    expect(CalendarChecks.revision, before);
    expect((await row(id)).version, version);

    await service.save(stored.copyWith(period: TargetPeriod.month));
    expect(CalendarChecks.revision, greaterThan(before));
    expect(CalendarChecks.byId(id)!.period, TargetPeriod.month);
    expect((await row(id)).version, version + 1);
  });

  test(
    'changes fires with the revision and never on a republish (AM)',
    () async {
      var fired = 0;
      final subscription = CalendarChecks.changes.listen((_) => fired++);
      addTearDown(subscription.cancel);
      final list = List<CalendarCheck>.unmodifiable([cardio.copyWith(id: 'a')]);

      CalendarChecks.updateCache(list);
      await pumpEventQueue();
      expect(fired, 1);

      CalendarChecks.updateCache(List.unmodifiable([cardio.copyWith(id: 'a')]));
      await pumpEventQueue();
      expect(fired, 1, reason: 'the same checks again');

      CalendarChecks.resetCache();
      await pumpEventQueue();
      expect(fired, 2);

      CalendarChecks.updateCache(list);
      await pumpEventQueue();
      expect(fired, 3, reason: 'still heard after a reset');
    },
  );

  test('save keeps created_at and refuses a check that is not live', () async {
    final id = await save();
    final stored = CalendarChecks.byId(id)!;

    await service.save(stored.copyWith(createdAt: DateTime(1999)));
    expect(CalendarChecks.byId(id)!.createdAt, stored.createdAt);

    await service.delete(id);
    expect(await service.save(stored.copyWith(name: 'Back')), isFalse);
    expect((await row(id)).isDeleted, isTrue);
    expect(await service.save(stored.copyWith(id: 'never')), isFalse);
    expect(await service.setEnabled(id, false), isFalse);
  });

  test('save leaves enabled and the position as stored', () async {
    final id = await save();
    final editorCopy = CalendarChecks.byId(id)!;
    await service.setEnabled(id, false);

    expect(
      await service.save(editorCopy.copyWith(name: 'Edited', sortOrder: 42)),
      isTrue,
    );

    final saved = CalendarChecks.byId(id)!;
    expect(saved.name, 'Edited');
    expect(saved.enabled, isFalse, reason: 'a pause the editor never saw');
    expect(saved.sortOrder, editorCopy.sortOrder);
    final stored = await row(id);
    expect(stored.enabled, isFalse);
    expect(stored.sortOrder, editorCopy.sortOrder);
  });

  test('save cannot resume a pause the service has not read', () async {
    final id = await save();
    // Straight through the DAO: the service's cache still says enabled, as
    // it does when the re-read after a pause failed.
    await db.calendarCheckDao.setEnabled(id, false);
    expect(service.checks.single.enabled, isTrue);

    expect(
      await service.save(CalendarChecks.byId(id)!.copyWith(name: 'Edited')),
      isTrue,
    );

    final stored = await row(id);
    expect(stored.enabled, isFalse);
    expect(stored.name, 'Edited');
    final published = CalendarChecks.byId(id)!;
    expect(published.enabled, isFalse);
    expect(published.name, 'Edited');
  });

  test('an unchanged save right after create writes nothing', () async {
    final id = await save();
    final before = await row(id);

    expect(await service.save(CalendarChecks.byId(id)!), isTrue);

    final after = await row(id);
    expect(after.version, before.version);
    expect(after.hlcTimestamp, before.hlcTimestamp);
  });

  test('save trims the name, and a name of spaces is no name', () async {
    final id = await save();

    await service.save(CalendarChecks.byId(id)!.copyWith(name: '  Legs '));
    expect(CalendarChecks.byId(id)!.name, 'Legs');
    expect((await row(id)).name, 'Legs');

    await service.save(CalendarChecks.byId(id)!.copyWith(name: '   '));
    expect(CalendarChecks.byId(id)!.name, '');
    expect((await row(id)).name, '');
  });

  group('what is stored is what is published', () {
    CheckRule numberRule({num threshold = 30}) => CheckRule(
      measure: CheckMeasure.number,
      number: CheckNumber(key: 'minutes', threshold: threshold),
    );
    final first = DateTime.utc(2020);
    final clamped = <String, CalendarCheck>{
      'a target over the most': cardio.copyWith(
        rules: const [CheckRule(target: 2000000)],
      ),
      'a target below 0': cardio.copyWith(
        rules: const [
          CheckRule(comparison: CheckComparison.atMost, target: -3),
        ],
      ),
      'a threshold over the most': cardio.copyWith(
        rules: [numberRule(threshold: 2000000)],
      ),
      "a reminder's offset past its period": cardio.copyWith(
        reminder: const CheckNotice(on: true, offset: 20),
      ),
      "a result's offset past the day after": cardio.copyWith(
        result: const CheckNotice(on: true, offset: 5),
      ),
      'more left-out days than the most': cardio.copyWith(
        excused: {
          for (var i = 0; i < CheckMetrics.maxExcused + 5; i++)
            DateTime.utc(first.year, first.month, first.day + i),
        },
      ),
    };

    for (final MapEntry(key: what, value: draft) in clamped.entries) {
      test('— $what', () async {
        final created = (await service.create(draft))!;
        expect(
          created.encodePayload(),
          isNot(draft.encodePayload()),
          reason: 'the draft was stored normalised, not as given',
        );

        final stored = await row(created.id);
        final readBack = CalendarCheck.fromRow(
          id: stored.id,
          name: stored.name,
          payload: stored.payload,
          enabled: stored.enabled,
          sortOrder: stored.sortOrder,
          createdAt: stored.createdAt,
        );
        expect(CalendarChecks.byId(created.id), readBack);
        expect(stored.payload, readBack.encodePayload());

        final before = CalendarChecks.revision;
        expect(await service.save(CalendarChecks.byId(created.id)!), isTrue);
        final again = await row(created.id);
        expect(again.version, stored.version);
        expect(again.hlcTimestamp, stored.hlcTimestamp);
        expect(CalendarChecks.revision, before);
      });
    }

    test('a NaN or infinite number is refused, never thrown', () async {
      final id = await save();
      final live = CalendarChecks.byId(id)!;
      final version = (await row(id)).version;

      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        for (final rule in [
          CheckRule(target: bad),
          numberRule(threshold: bad),
        ]) {
          final draft = cardio.copyWith(rules: [rule]);
          expect(await service.create(draft), isNull, reason: '$rule');
          expect(
            await service.save(live.copyWith(rules: [rule])),
            isFalse,
            reason: '$rule',
          );
        }
      }

      expect(service.checks.map((c) => c.id), [id]);
      expect((await row(id)).version, version);
      expect(await service.setEnabled(id, false), isTrue);
      expect(await service.exportData(), hasLength(1));
    });
  });

  test('a read a reset overtook publishes nothing', () async {
    final writing = service.create(cardio);
    CalendarCheckService.reset();
    final revision = CalendarChecks.revision;

    await writing;

    expect(CalendarChecks.all, isEmpty);
    expect(CalendarChecks.revision, revision);
  });

  group('an unreadable row', () {
    test('lists, disabled, and nothing but a delete writes it', () async {
      await storeUnreadable('future');
      final listed = CalendarChecks.byId('future')!;
      expect(listed.isReadable, isFalse);
      expect(listed.enabled, isFalse);
      expect(listed.name, 'From the future');
      expect(
        CalendarChecks.anyNotifying,
        isFalse,
        reason: 'an unreadable check is never armed',
      );
      final stored = await row('future');

      expect(await service.save(listed.copyWith(name: 'Renamed')), isFalse);
      expect(
        await service.save(listed.copyWith(rules: cardio.rules)),
        isFalse,
        reason: 'not even with readable rules in its place',
      );
      expect(await service.setEnabled('future', false), isFalse);

      final untouched = await row('future');
      expect(untouched.payload, stored.payload);
      expect(untouched.name, stored.name);
      expect(untouched.enabled, stored.enabled);
      expect(untouched.version, stored.version);
      expect(untouched.hlcTimestamp, stored.hlcTimestamp);

      await service.delete('future');
      expect((await row('future')).isDeleted, isTrue);
      expect(CalendarChecks.byId('future'), isNull);
    });
  });

  test('delete leaves a tombstone, not a hole', () async {
    final id = await save();

    await service.delete(id);

    expect(service.checks, isEmpty);
    expect(CalendarChecks.byId(id), isNull);
    final tombstone = await row(id);
    expect(tombstone.isDeleted, isTrue);
    expect(tombstone.version, 2);
    expect(await db.calendarCheckDao.nextSortOrder(), 1);
  });

  test('a database switch clears the facade, and a later getInstance '
      're-reads', () async {
    final id = await save();

    DatabaseLifecycle.notifyDatabaseSwitching();
    expect(CalendarChecks.all, isEmpty);
    expect(CalendarChecks.byId(id), isNull);

    final again = await CalendarCheckService.forTesting(db);
    expect(identical(again, service), isFalse);
    expect(CalendarChecks.byId(id)!.name, 'Cardio');

    DatabaseLifecycle.notifyDatabaseSwitching();
    final other = await openTestDatabase();
    addTearDown(other.close);
    final rebound = await CalendarCheckService.forTesting(other);
    expect(rebound.checks, isEmpty);
    expect(CalendarChecks.all, isEmpty);
  });

  test('racing first callers share one construction', () async {
    DatabaseLifecycle.notifyDatabaseSwitching();

    final first = CalendarCheckService.forTesting(db);
    final second = CalendarCheckService.forTesting(db);

    expect(identical(await first, await second), isTrue);
  });

  test(
    'a switch while the first construction is in flight discards it',
    () async {
      await save();
      final other = await openTestDatabase();
      addTearDown(other.close);
      DatabaseLifecycle.notifyDatabaseSwitching();

      final leaving = CalendarCheckService.forTesting(db);
      CalendarCheckService.reset();
      final arrived = await CalendarCheckService.forTesting(other);
      final discarded = await leaving;

      expect(identical(discarded, arrived), isTrue);
      expect(CalendarChecks.all, isEmpty);
    },
  );

  test('a load that fails keeps the checks it had', () async {
    final id = await save();

    await db.close();
    await service.reload();

    expect(CalendarChecks.byId(id), isNotNull);
    expect(service.checks, hasLength(1));
  });

  group('backup', () {
    test('round-trips ids, timestamps, order and every field', () async {
      final a = await save(cardio.copyWith(name: 'A'));
      final b = await save(
        cardio.copyWith(
          name: 'B',
          result: const CheckNotice(on: true, minute: 1200),
        ),
      );
      await service.setEnabled(a, false);
      final before = service.checks;
      final rowB = await row(b);

      final exported = await service.exportData();
      expect(exported.first.keys, isNot(contains('hlcTimestamp')));
      expect(exported.last['notifies'], isTrue);
      await service.importData(exported);

      expect(service.checks, before);
      expect(CalendarChecks.all.map((c) => c.id), [a, b]);
      expect(CalendarChecks.byId(a)!.enabled, isFalse);
      final restored = await row(b);
      expect(restored.notifies, isTrue);
      expect(restored.createdAt, rowB.createdAt);
      expect(restored.updatedAt, rowB.updatedAt);
      expect(restored.sortOrder, rowB.sortOrder);
      expect(restored.payload, rowB.payload);
    });

    test('import replaces, is uncapped and derives notifies', () async {
      await save();
      final payload = cardio
          .copyWith(reminder: const CheckNotice(on: true))
          .encodePayload();

      await service.importData([
        for (var i = 0; i < CheckMetrics.maxChecks + 2; i++)
          {
            'id': 'imported-$i',
            'name': 'Imported $i',
            'payload': payload,
            'notifies': false,
            'sortOrder': i,
          },
      ]);

      expect(service.checks, hasLength(CheckMetrics.maxChecks + 2));
      expect(service.checks.first.id, 'imported-0');
      expect((await row('imported-0')).notifies, isTrue);
      expect(service.isFull, isTrue);
    });

    test('an unreadable payload survives a restore verbatim', () async {
      const future = '{"v":2,"rules":[],"someFutureKey":"yes"}';
      await service.importData([
        {
          'id': 'future',
          'name': 'From a newer build',
          'payload': future,
          'enabled': true,
          'notifies': true,
        },
      ]);

      final stored = await row('future');
      expect(stored.payload, future);
      expect(stored.notifies, isTrue, reason: 'kept as it came');
      expect(CalendarChecks.byId('future')!.isReadable, isFalse);
      expect((await service.exportData()).single['payload'], future);
    });

    test('a malformed row is skipped and counted', () async {
      final skipped = await service.importData([
        'not a map',
        {'name': 'No id'},
        {'id': 'bare', 'name': 'Bare'},
      ]);

      expect(skipped, 1);
      final only = CalendarChecks.all.single;
      expect(only.id, 'bare');
      expect(only.isReadable, isFalse);
      expect(only.enabled, isFalse);
    });
  });
}
