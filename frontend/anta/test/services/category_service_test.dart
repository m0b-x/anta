import 'dart:async';

import 'package:drift/drift.dart'
    show QueryExecutor, QueryInterceptor, TransactionExecutor, Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_templates.dart';
import 'package:anta/constants/event_alerts.dart';
import 'package:anta/database/daos/sync_dao.dart';
import 'package:anta/database/database.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart' show kFallbackCategoryId;
import 'package:anta/models/category_alert.dart';
import 'package:anta/models/category_delete_impact.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/event_template.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/category_service.dart';
import 'package:anta/services/event_alert_service.dart';
import 'package:anta/services/event_template_service.dart';

import '../database/support/db_test_support.dart';

/// Runs the real DAO and the real facade against `NativeDatabase.memory()`,
/// the way the `test/database` suite does.
///
/// The assertions that earn their place are the ones where hiding differs from
/// deleting — a hidden category is still resolvable, unhiding puts it back
/// where it was, a backup written before the flag existed restores everything
/// visible — and the one where reorder differs from a plain write: two drags
/// racing each other must not resurrect the first arrangement.
void main() {
  late AppDatabase db;
  late CategoryService service;
  late _HeldCategoryRead gate;

  setUp(() async {
    CategoryService.reset();
    gate = _HeldCategoryRead();
    db = await openTestDatabase(interceptor: gate);
    service = await CategoryService.forTesting(db);
  });

  tearDown(() async {
    gate.release();
    CategoryService.reset();
    await db.close();
  });

  test('a freshly seeded catalog is entirely visible', () {
    expect(CalendarCategories.all, isNotEmpty);
    expect(
      CalendarCategories.visible.length,
      CalendarCategories.all.length,
      reason: 'built-ins seed unhidden; the column defaults to 0',
    );
    expect(CalendarCategories.all.every((c) => !c.isHidden), isTrue);
  });

  group('setHidden', () {
    test('drops the category from visible but keeps it resolvable', () async {
      await service.setHidden('gym', true);

      expect(
        CalendarCategories.visible.map((c) => c.id),
        isNot(contains('gym')),
      );
      expect(CalendarCategories.all.map((c) => c.id), contains('gym'));
      expect(CalendarCategories.resolve('gym').id, 'gym');
      expect(CalendarCategories.byId('gym')!.isHidden, isTrue);
    });

    test('a built-in can be hidden', () async {
      await service.setHidden('other', true);
      expect(CalendarCategories.byId('other')!.isHidden, isTrue);
      expect(CalendarCategories.byId('other')!.isBuiltIn, isTrue);
    });

    test('unhiding restores the category to its old position', () async {
      final before = CalendarCategories.all.map((c) => c.id).toList();
      final order = CalendarCategories.byId('cardio')!.sortOrder;

      await service.setHidden('cardio', true);
      await service.setHidden('cardio', false);

      expect(CalendarCategories.byId('cardio')!.sortOrder, order);
      expect(
        CalendarCategories.all.map((c) => c.id),
        before,
        reason:
            'hiding must leave sort_order untouched — that is the whole edge '
            'over deleting and re-creating',
      );
    });

    test('survives a reload from the database', () async {
      await service.setHidden('rest', true);
      CategoryService.reset();
      final reopened = await CategoryService.forTesting(db);

      expect(
        reopened.categories.firstWhere((c) => c.id == 'rest').isHidden,
        isTrue,
      );
      expect(
        CalendarCategories.visible.map((c) => c.id),
        isNot(contains('rest')),
      );
    });

    test('setting the state it already has writes nothing', () async {
      final revision = CalendarCategories.revision;
      await service.setHidden('gym', false);
      expect(
        CalendarCategories.revision,
        revision,
        reason: 'a repeated tap must not churn updated_at or the revision',
      );
    });

    test('an unknown id is a no-op', () async {
      final revision = CalendarCategories.revision;
      await service.setHidden('no-such-category', true);
      expect(CalendarCategories.revision, revision);
    });

    test('the last visible category cannot be archived', () async {
      for (final category in CalendarCategories.all) {
        if (category.id != 'other') {
          await service.setHidden(category.id, true);
        }
      }
      expect(CalendarCategories.visible.map((c) => c.id), ['other']);
      CalendarCategoryRow rowOf(List<CalendarCategoryRow> rows) =>
          rows.firstWhere((r) => r.id == 'other');
      final before = rowOf(await db.calendarCategoryDao.getAll());
      final revision = CalendarCategories.revision;

      await service.setHidden('other', true);

      final after = rowOf(await db.calendarCategoryDao.getAll());
      expect(CalendarCategories.byId('other')!.isHidden, isFalse);
      expect(after.isHidden, isFalse);
      expect(after.updatedAt, before.updatedAt);
      expect(after.hlcTimestamp, before.hlcTimestamp);
      expect(after.version, before.version);
      expect(CalendarCategories.revision, revision);
    });

    test('archiving with two visible archives the one asked for', () async {
      for (final category in CalendarCategories.all) {
        if (category.id != 'other' && category.id != 'gym') {
          await service.setHidden(category.id, true);
        }
      }
      expect(CalendarCategories.visible, hasLength(2));

      await service.setHidden('gym', true);

      expect(CalendarCategories.byId('gym')!.isHidden, isTrue);
      expect(CalendarCategories.visible.map((c) => c.id), ['other']);
    });

    test('hiding bumps the revision the grid memo keys on', () async {
      final revision = CalendarCategories.revision;
      await service.setHidden('gym', true);
      expect(CalendarCategories.revision, greaterThan(revision));
    });
  });

  group('reorder', () {
    List<String> currentIds() => [for (final c in CalendarCategories.all) c.id];

    test('the new order persists and the facade reflects it', () async {
      final reversed = currentIds().reversed.toList();

      await service.reorder(reversed);

      expect(currentIds(), reversed);
      expect(service.categories.map((c) => c.id), reversed);
    });

    test('it survives a reload from the database', () async {
      final reversed = currentIds().reversed.toList();
      await service.reorder(reversed);

      CategoryService.reset();
      await CategoryService.forTesting(db);

      expect(currentIds(), reversed);
    });

    test('sort orders come back dense', () async {
      await service.reorder(currentIds().reversed.toList());
      expect(CalendarCategories.all.map((c) => c.sortOrder), [
        for (var i = 0; i < CalendarCategories.all.length; i++) i,
      ]);
    });

    test('it bumps the revision the grid memo keys on', () async {
      final revision = CalendarCategories.revision;
      await service.reorder(currentIds().reversed.toList());
      expect(CalendarCategories.revision, greaterThan(revision));
    });

    test('a custom category can be dragged ahead of the built-ins', () async {
      final custom = await service.create(
        name: 'Work',
        colorValue: 0xFF00AAFF,
        iconKey: 'event',
      );
      final promoted = [
        custom.id,
        ...currentIds().where((id) => id != custom.id),
      ];

      await service.reorder(promoted);

      expect(currentIds().first, custom.id);
    });

    test('racing writes land in the order they were issued', () async {
      final ids = currentIds();
      final first = ids.reversed.toList();
      final second = [ids.last, ...ids.take(ids.length - 1)];

      // Issued back to back without awaiting the first — the shape two quick
      // drags produce. Chaining is what makes the *last* one the truth; without
      // it the loser can land second and resurrect the earlier arrangement.
      final a = service.reorder(first);
      final b = service.reorder(second);
      await Future.wait([a, b]);

      expect(currentIds(), second);
    });

    test('a failed write does not poison later ones', () async {
      // An id nothing matches updates no rows — harmless — but the point is
      // that the chain keeps accepting work afterwards.
      await service.reorder(const ['no-such-category']);
      final reversed = currentIds().reversed.toList();

      await service.reorder(reversed);

      expect(currentIds(), reversed);
    });

    test('the order the catalogue already holds — a drag dropped back in '
        'place — writes nothing, republishes nothing and answers '
        'false', () async {
      await service.reorder(currentIds().reversed.toList());
      final rows = await db.select(db.calendarCategories).get();
      final revision = CalendarCategories.revision;

      expect(await service.reorder(currentIds()), isFalse);

      expect(await db.select(db.calendarCategories).get(), rows);
      expect(CalendarCategories.revision, revision);
    });

    test('reordering nothing leaves the order alone', () async {
      final before = currentIds();
      await service.reorder(const []);
      expect(currentIds(), before);
    });
  });

  /// Every mutation writes a whole row from a model the caller captured at
  /// some earlier moment, so the question is what a *stale* field in that
  /// model may overwrite. Order is the dangerous one: it is the only field
  /// another surface (the drag) owns, and clobbering it also breaks the dense
  /// `0..N-1` invariant, after which `_byOrder`'s id tie-break shuffles rows
  /// nobody touched.
  group('a write cannot clobber the order', () {
    List<String> currentIds() => [for (final c in CalendarCategories.all) c.id];

    test('updateCategory ignores a stale sortOrder on the model', () async {
      final reversed = currentIds().reversed.toList();
      await service.reorder(reversed);
      final moved = CalendarCategories.byId('gym')!;

      // The shape an editor sheet produces: opened before the drag, saved
      // after it, so `sortOrder` still holds the pre-drag value.
      await service.updateCategory(
        moved.copyWith(sortOrder: 0, colorValue: 0xFF123456),
      );

      expect(CalendarCategories.byId('gym')!.colorValue, 0xFF123456);
      expect(currentIds(), reversed);
      expect(
        CalendarCategories.all.map((c) => c.sortOrder),
        [for (var i = 0; i < CalendarCategories.all.length; i++) i],
        reason: 'the dense 0..N-1 order reorder writes must survive a save',
      );
    });

    test('hiding after a drag leaves the dragged position alone', () async {
      final reversed = currentIds().reversed.toList();
      await service.reorder(reversed);

      await service.setHidden('gym', true);

      expect(CalendarCategories.byId('gym')!.isHidden, isTrue);
      expect(currentIds(), reversed);
    });

    test('a hide issued during a drag persist still lands after it', () async {
      final reversed = currentIds().reversed.toList();

      // Not awaited: the drag's write is still in flight when the menu fires,
      // which is exactly when a re-read of the cache would be stale.
      final drag = service.reorder(reversed);
      final hide = service.setHidden('rest', true);
      await Future.wait([drag, hide]);

      expect(currentIds(), reversed);
      expect(CalendarCategories.byId('rest')!.isHidden, isTrue);
    });

    test('updateCategory ignores a stale isHidden on the model', () async {
      await service.setHidden('gym', true);
      // The shape the editor sheet produces: `widget.initial` was captured
      // before the hide landed, and the sheet has no control for the flag, so
      // all it can do is echo the value it read.
      final stale = CalendarCategory(
        id: 'gym',
        name: 'Gym',
        colorValue: 0xFF123456,
        iconKey: 'fitness_center',
        sortOrder: 0,
        isBuiltIn: true,
      );

      await service.updateCategory(stale);

      expect(CalendarCategories.byId('gym')!.colorValue, 0xFF123456);
      expect(
        CalendarCategories.byId('gym')!.isHidden,
        isTrue,
        reason:
            'the archive flag belongs to setHidden; a colour edit saved over '
            'a stale model must not silently un-archive the category',
      );
      expect(
        CalendarCategories.visible.map((c) => c.id),
        isNot(contains('gym')),
      );
    });

    test('updateCategory cannot flip isBuiltIn', () async {
      final builtIn = CalendarCategories.byId('gym')!;
      await service.updateCategory(
        CalendarCategory(
          id: builtIn.id,
          name: builtIn.name,
          colorValue: builtIn.colorValue,
          iconKey: builtIn.iconKey,
          sortOrder: builtIn.sortOrder,
          isBuiltIn: false,
        ),
      );

      expect(
        CalendarCategories.byId('gym')!.isBuiltIn,
        isTrue,
        reason: 'a built-in that could be un-flagged becomes deletable',
      );
    });
  });

  group('backup', () {
    test('round-trips the flag', () async {
      final custom = await service.create(
        name: 'Dentist',
        colorValue: 0xFF00AAFF,
        iconKey: 'event',
      );
      await service.setHidden(custom.id, true);
      await service.setHidden('gym', true);

      final exported = await service.exportData();
      expect(
        exported.firstWhere((r) => r['id'] == custom.id)['isHidden'],
        isTrue,
      );

      await service.importData(exported);

      expect(CalendarCategories.byId(custom.id)!.isHidden, isTrue);
      expect(CalendarCategories.byId('gym')!.isHidden, isTrue);
      expect(CalendarCategories.byId('other')!.isHidden, isFalse);
    });

    test('a pre-v33 backup imports everything visible', () async {
      await service.setHidden('gym', true);
      final exported = await service.exportData();
      // Exactly what an archive written before the column existed looks like:
      // the key is simply absent.
      final legacy = [
        for (final row in exported)
          {
            for (final entry in row.entries)
              if (entry.key != 'isHidden') entry.key: entry.value,
          },
      ];

      await service.importData(legacy);

      expect(
        CalendarCategories.all.every((c) => !c.isHidden),
        isTrue,
        reason:
            'an older archive cannot describe a hidden category because none '
            'existed — restoring everything visible is what it recorded',
      );
      expect(CalendarCategories.visible.length, CalendarCategories.all.length);
    });

    test('a built-in id imports built-in whatever the archive says', () async {
      final exported = await service.exportData();
      // An archive that lost the flag, or never had it: every built-in row
      // claims to be custom, `other` — the fallback — included.
      final stripped = [
        for (final row in exported) {...row, 'isBuiltIn': false},
      ];

      await service.importData(stripped);

      for (final seed in CalendarCategories.builtInSeeds) {
        expect(CalendarCategories.byId(seed.id)!.isBuiltIn, isTrue);
      }
      await service.deleteCategory('other');
      expect(
        CalendarCategories.byId('other'),
        isNotNull,
        reason: 'restored as custom, the fallback could be deleted',
      );
    });

    test('a malformed isHidden costs the flag, not the category', () async {
      final custom = await service.create(
        name: 'Dentist',
        colorValue: 0xFF00AAFF,
        iconKey: 'event',
      );
      final exported = await service.exportData();
      final corrupted = [
        for (final row in exported) {...row, 'isHidden': 'yes'},
      ];

      await service.importData(corrupted);

      expect(CalendarCategories.all.every((c) => !c.isHidden), isTrue);
      expect(
        CalendarCategories.byId(custom.id),
        isNotNull,
        reason:
            'the flag is read by type test rather than a cast — a junk value '
            'must not throw the whole row out of the restore, which for a '
            'custom category is unrecoverable data loss',
      );
    });
  });

  group('deleteCategory cascades to its alerts (v42)', () {
    Future<CalendarCategory> customWithAlerts() async {
      final custom = await service.create(
        name: 'Dentist',
        colorValue: 0xFF00AAFF,
        iconKey: 'event',
      );
      final alerts = await EventAlertService.forTesting(db);
      await alerts.replaceForCategory(custom.id, [
        CategoryAlert(id: 'c1', categoryId: custom.id, daysBefore: 1),
        CategoryAlert(id: 'c2', categoryId: custom.id, mode: AlertMode.ring),
      ]);
      await alerts.replaceForCategory('birthday', const [
        CategoryAlert(id: 'b1', categoryId: 'birthday'),
      ]);
      return custom;
    }

    tearDown(EventAlertService.reset);

    test('tombstones the category\'s alerts and republishes', () async {
      final custom = await customWithAlerts();
      expect(EventAlerts.categoryAlertsFor(custom.id), hasLength(2));

      await service.deleteCategory(custom.id);

      expect(CalendarCategories.byId(custom.id), isNull);
      expect(EventAlerts.categoryAlertsFor(custom.id), isEmpty);
      expect(
        EventAlerts.categoryAlertsFor('birthday'),
        hasLength(1),
        reason: 'another category\'s alerts are not the delete\'s business',
      );
      final rows = await db.select(db.calendarCategoryAlerts).get();
      final byId = {for (final row in rows) row.id: row};
      expect(byId['c1']!.isDeleted, isTrue);
      expect(byId['c2']!.isDeleted, isTrue);
      expect(byId['b1']!.isDeleted, isFalse);
    });

    test('lands in the table with no alert service loaded', () async {
      final custom = await customWithAlerts();
      EventAlertService.reset();

      await service.deleteCategory(custom.id);

      final live = await db.categoryAlertDao.getAllActive();
      expect(live.map((r) => r.id), ['b1']);
    });

    test('a built-in is refused and keeps its alerts', () async {
      await customWithAlerts();

      await service.deleteCategory('birthday');

      expect(EventAlerts.categoryAlertsFor('birthday'), hasLength(1));
    });

    test('a template in the deleted category is reassigned to the '
        'fallback', () async {
      final custom = await customWithAlerts();
      final templates = await EventTemplateService.forTesting(db);
      addTearDown(EventTemplateService.reset);
      final mine = await templates.create(
        EventTemplate(id: '', name: 'Yoga flow', categoryId: custom.id),
      );
      final other = await templates.create(
        const EventTemplate(id: '', name: 'Push day', categoryId: 'gym'),
      );

      await service.deleteCategory(custom.id);

      final stored = {
        for (final row in await db.eventTemplateDao.getAll())
          row.id: row.category,
      };
      expect(
        stored[mine.id],
        kFallbackCategoryId,
        reason:
            'a template left on the dead id stamps it onto every event '
            '`buildEvent` creates, with no editor pass to repair it',
      );
      expect(
        stored[other.id],
        'gym',
        reason: 'another category\'s templates are not the delete\'s business',
      );
      expect(
        CalendarTemplates.all.firstWhere((t) => t.id == mine.id).categoryId,
        kFallbackCategoryId,
        reason: 'the facade the picker reads is republished, not left stale',
      );
    });

    test('the deleted category\'s events are gone from the event '
        'cache', () async {
      final custom = await customWithAlerts();
      final events = await CalendarEventService.forTesting(db);
      addTearDown(CalendarEventService.reset);
      await db.calendarEventDao.upsert(
        CalendarEventsCompanion.insert(
          id: 'e1',
          title: 'Cleaning',
          category: custom.id,
          startDate: DateTime.utc(2026, 8, 1),
          ruleKind: 'oneTime',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      await events.reload();
      expect(events.events.single.categoryId, custom.id);

      await service.deleteCategory(custom.id);

      expect(
        events.events.map((e) => e.categoryId),
        [kFallbackCategoryId],
        reason:
            'the cascade rewrote the column in SQL; an event left holding '
            'the dead id in memory is written back over the reassignment by '
            'the next save of it',
      );
    });

    test('a delete tells a loaded calendar the store moved', () async {
      final custom = await customWithAlerts();
      final before = CalendarEventService.externalRevision;
      final fired = <void>[];
      final signal = CalendarEventService.externalChanges.listen(fired.add);
      addTearDown(signal.cancel);

      await service.deleteCategory(custom.id);
      await Future<void>.delayed(Duration.zero);

      expect(
        CalendarEventService.externalRevision,
        greaterThan(before),
        reason:
            'the page\'s `CategoryAlertsChanged` bumps `occurrenceRevision` '
            'alone and re-reads no events, so without this signal the moved '
            'events only reach the grid after a restart',
      );
      expect(fired, hasLength(1));
    });
  });

  group('deleteCategory answers and takes a target (C1)', () {
    Future<void> addEvent(String id, String categoryId) =>
        db.calendarEventDao.upsert(
          CalendarEventsCompanion.insert(
            id: id,
            title: id,
            category: categoryId,
            startDate: DateTime.utc(2026, 8, 1),
            ruleKind: 'oneTime',
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );

    Future<void> addTemplate(String id, String categoryId) =>
        db.eventTemplateDao.upsertTemplate(
          EventTemplatesCompanion(
            id: Value(id),
            name: Value(id),
            category: Value(categoryId),
            createdAt: Value(DateTime.now()),
            updatedAt: Value(DateTime.now()),
          ),
        );

    Future<Map<String, String>> categoriesOf() async => {
      for (final row in await db.calendarEventDao.getAll())
        row.id: row.category,
      for (final row in await db.eventTemplateDao.getAll())
        row.id: row.category,
    };

    Future<CalendarCategory> dentist() => service.create(
      name: 'Dentist',
      colorValue: 0xFF00AAFF,
      iconKey: 'event',
    );

    tearDown(EventAlertService.reset);

    test('true for a custom, false for a built-in and a missing id', () async {
      final custom = await dentist();

      expect(await service.deleteCategory('gym'), isFalse);
      expect(await service.deleteCategory('no-such-category'), isFalse);
      expect(await service.deleteCategory(custom.id), isTrue);
      expect(
        await service.deleteCategory(custom.id),
        isFalse,
        reason: 'a second delete finds nothing live to tombstone',
      );
    });

    test('false, moving nothing and signalling nothing, when the DAO finds '
        'the row already tombstoned', () async {
      final custom = await dentist();
      await addEvent('e1', custom.id);
      // A pull tombstoned it under the cached catalogue.
      await db.calendarCategoryDao.softDeleteById(custom.id);
      expect(CalendarCategories.byId(custom.id), isNotNull);
      final before = CalendarEventService.externalRevision;

      expect(
        await service.deleteCategory(custom.id, reassignTo: 'gym'),
        isFalse,
      );

      expect(await categoriesOf(), {'e1': custom.id});
      expect(CalendarEventService.externalRevision, before);
      expect(
        CalendarCategories.byId(custom.id),
        isNotNull,
        reason: 'the false path reloads nothing',
      );
    });

    test('moves the events and templates to the target', () async {
      final custom = await dentist();
      await addEvent('e1', custom.id);
      await addTemplate('t1', custom.id);
      await addEvent('e2', 'cardio');

      await service.deleteCategory(custom.id, reassignTo: 'gym');

      expect(await categoriesOf(), {'e1': 'gym', 't1': 'gym', 'e2': 'cardio'});
    });

    test('an unknown target falls back to Other', () async {
      final custom = await dentist();
      await addEvent('e1', custom.id);
      await addTemplate('t1', custom.id);

      await service.deleteCategory(custom.id, reassignTo: 'no-such-category');

      expect(await categoriesOf(), {
        'e1': kFallbackCategoryId,
        't1': kFallbackCategoryId,
      });
    });

    test('the category itself as its target falls back to Other', () async {
      final custom = await dentist();
      await addEvent('e1', custom.id);

      expect(
        await service.deleteCategory(custom.id, reassignTo: custom.id),
        isTrue,
      );

      expect(await categoriesOf(), {'e1': kFallbackCategoryId});
    });

    test('a target deleted in an earlier turn falls back to Other', () async {
      final custom = await dentist();
      final gone = await service.create(
        name: 'Gone',
        colorValue: 0xFF00AAFF,
        iconKey: 'event',
      );
      await addEvent('e1', custom.id);

      // Both queued on the chain: the target is checked in the delete's own
      // turn, after the first delete has landed.
      final first = service.deleteCategory(gone.id);
      final second = service.deleteCategory(custom.id, reassignTo: gone.id);
      expect(await first, isTrue);
      expect(await second, isTrue);

      expect(await categoriesOf(), {'e1': kFallbackCategoryId});
    });

    test('an archived target is honoured', () async {
      final archived = await service.create(
        name: 'Archived',
        colorValue: 0xFF00AAFF,
        iconKey: 'event',
      );
      await service.setHidden(archived.id, true);
      final custom = await dentist();
      await addEvent('e1', custom.id);

      expect(
        await service.deleteCategory(custom.id, reassignTo: archived.id),
        isTrue,
      );

      expect(await categoriesOf(), {'e1': archived.id});
    });

    /// The cascade is one act on the table: one stamp over every row it
    /// touches, all of it or none of it, and a failure after it committed
    /// still reported as the delete it was.
    group('as one act', () {
      late _CategoryStatementFaults faults;

      setUp(() async {
        CategoryService.reset();
        await db.close();
        faults = _CategoryStatementFaults();
        db = await openTestDatabase(interceptor: faults);
        service = await CategoryService.forTesting(db);
      });

      /// The bloc rebuilds from the event cache only when the delete says
      /// the cache took the reassignment (S14): a refresh that failed keeps
      /// the old ids, and only the bloc's own read replaces them.
      for (final failing in [false, true]) {
        test('a delete announces the event cache as current only when its '
            'refresh read it (refresh fails: $failing)', () async {
          CalendarEventService.reset();
          await CalendarEventService.forTesting(db);
          addTearDown(CalendarEventService.reset);
          final custom = await service.create(
            name: 'Dentist',
            colorValue: 0xFF00AAFF,
            iconKey: 'event',
          );
          final heard = <CalendarExternalChange>[];
          final signal = CalendarEventService.externalChanges.listen(heard.add);
          addTearDown(signal.cancel);
          faults.failEventStoreRead = failing;

          expect(await service.deleteCategory(custom.id), isTrue);
          await Future<void>.delayed(Duration.zero);

          expect(heard.single.cacheCurrent, !failing);
        });
      }

      /// Every row the cascade can touch, keyed `table|id`.
      Future<Map<String, Map<String, Object?>>> rows() async {
        final result = <String, Map<String, Object?>>{};
        for (final table in [
          'calendar_events',
          'calendar_event_templates',
          'calendar_category_alerts',
          'calendar_categories',
        ]) {
          final selected = await db
              .customSelect(
                'SELECT id, hlc_timestamp, device_id, version, is_deleted '
                'FROM $table',
              )
              .get();
          for (final row in selected) {
            result['$table|${row.data['id']}'] = row.data;
          }
        }
        return result;
      }

      /// The outbox's queued HLC per `table|row_key`.
      Future<Map<String, String>> queued() async {
        final selected = await db
            .customSelect('SELECT table_name, row_key, hlc FROM sync_outbox')
            .get();
        return {
          for (final row in selected)
            '${row.data['table_name']}|${row.data['row_key']}':
                row.data['hlc'] as String,
        };
      }

      test('a target tombstoned behind the cache sends everything to Other, '
          'and every touched row carries one stamp', () async {
        final alerts = await EventAlertService.forTesting(db);
        final custom = await dentist();
        final target = await service.create(
          name: 'Ortho',
          colorValue: 0xFF00AAFF,
          iconKey: 'event',
        );
        await addEvent('e1', custom.id);
        await addEvent('e2', target.id);
        await addTemplate('t1', custom.id);
        await alerts.replaceForCategory(custom.id, [
          CategoryAlert(id: 'c1', categoryId: custom.id),
        ]);
        final before = await rows();
        // A pull tombstoned the target; the cached catalogue still lists it.
        await db.calendarCategoryDao.softDeleteById(target.id);
        expect(CalendarCategories.byId(target.id), isNotNull);

        expect(
          await service.deleteCategory(custom.id, reassignTo: target.id),
          isTrue,
        );

        expect(await categoriesOf(), {
          'e1': kFallbackCategoryId,
          'e2': target.id,
          't1': kFallbackCategoryId,
        });
        final after = await rows();
        expect(after['calendar_category_alerts|c1']!['is_deleted'], 1);
        expect(after['calendar_categories|${custom.id}']!['is_deleted'], 1);
        final touched = [
          'calendar_events|e1',
          'calendar_event_templates|t1',
          'calendar_category_alerts|c1',
          'calendar_categories|${custom.id}',
        ];
        final stamp = after[touched.first]!['hlc_timestamp'];
        final device = after[touched.first]!['device_id'];
        final outbox = await queued();
        for (final key in touched) {
          expect(after[key]!['hlc_timestamp'], stamp, reason: key);
          expect(after[key]!['device_id'], device, reason: key);
          expect(
            after[key]!['version'],
            (before[key]!['version'] as int) + 1,
            reason: key,
          );
          expect(outbox[key], stamp, reason: 'queued under the stamp: $key');
        }
        expect(
          after['calendar_events|e2']!['version'],
          before['calendar_events|e2']!['version'],
          reason: "the target's own event is not part of the act",
        );
      });

      test('a refused tombstone rolls the moves back and queues nothing, '
          'and the chain serves the next delete', () async {
        final alerts = await EventAlertService.forTesting(db);
        final custom = await dentist();
        await addEvent('e1', custom.id);
        await addTemplate('t1', custom.id);
        await alerts.replaceForCategory(custom.id, [
          CategoryAlert(id: 'c1', categoryId: custom.id),
        ]);
        final queuedBefore = await queued();

        faults.refuseCategoryTombstone = true;
        await expectLater(
          service.deleteCategory(custom.id, reassignTo: 'gym'),
          throwsStateError,
        );
        faults.refuseCategoryTombstone = false;
        expect(faults.refused, 1);

        expect(await categoriesOf(), {'e1': custom.id, 't1': custom.id});
        final after = await rows();
        expect(after['calendar_category_alerts|c1']!['is_deleted'], 0);
        expect(after['calendar_categories|${custom.id}']!['is_deleted'], 0);
        expect(await queued(), queuedBefore);
        expect(CalendarCategories.byId(custom.id), isNotNull);

        expect(
          await service.deleteCategory(custom.id, reassignTo: 'gym'),
          isTrue,
        );
        expect(await categoriesOf(), {'e1': 'gym', 't1': 'gym'});
      });

      test('a reload that fails after the cascade committed still reports '
          'the delete', () async {
        final custom = await dentist();
        await addEvent('e1', custom.id);

        faults.failCategoryReadAfterCommit();
        expect(
          await service.deleteCategory(custom.id, reassignTo: 'gym'),
          isTrue,
        );
        expect(faults.failedReads, 1);

        expect(
          (await rows())['calendar_categories|${custom.id}']!['is_deleted'],
          1,
        );
        expect(await categoriesOf(), {'e1': 'gym'});
      });
    });

    test('deleteImpact counts the live events, alerts and templates', () async {
      final custom = await dentist();
      await addEvent('e1', custom.id);
      await addEvent('e2', custom.id);
      await addEvent('e3', 'gym');
      await db.calendarEventDao.softDeleteById('e2');
      await addTemplate('t1', custom.id);
      await addTemplate('t2', 'gym');
      final alerts = await EventAlertService.forTesting(db);
      await alerts.replaceForCategory(custom.id, [
        CategoryAlert(id: 'c1', categoryId: custom.id),
        CategoryAlert(id: 'c2', categoryId: custom.id, daysBefore: 1),
      ]);
      await alerts.replaceForCategory(custom.id, [
        CategoryAlert(id: 'c1', categoryId: custom.id),
      ]);
      await alerts.replaceForCategory('gym', const [
        CategoryAlert(id: 'g1', categoryId: 'gym'),
      ]);

      expect(
        await service.deleteImpact(custom.id),
        const CategoryDeleteImpact(events: 1, alerts: 1, templates: 1),
      );
    });

    test('deleteImpact is all zeros for an empty category', () async {
      final custom = await dentist();

      expect(
        await service.deleteImpact(custom.id),
        const CategoryDeleteImpact(events: 0, alerts: 0, templates: 0),
      );
    });
  });

  group('the seed against a space', () {
    /// A stamp below anything this device's clock mints.
    const spaceHlc = '000000000001:0000:space';

    /// A stamp above it, for a delete that arrives from the space.
    const laterHlc = 'ffffffffffff:0001:space';

    CalendarCategoryRow fromSpace(
      String id,
      String name,
      String hlc, {
      bool deleted = false,
    }) {
      return CalendarCategoryRow(
        id: id,
        name: name,
        colorValue: 0xFF112233,
        iconKey: 'star',
        sortOrder: 0,
        isBuiltIn: true,
        isHidden: false,
        createdAt: DateTime.utc(2026, 3, 1).toLocal(),
        updatedAt: DateTime.utc(2026, 3, 2).toLocal(),
        hlcTimestamp: hlc,
        deviceId: 'space',
        version: 7,
        isDeleted: deleted,
        deletedAt: deleted ? DateTime.utc(2026, 3, 3).toLocal() : null,
        ownerId: 'uid-1',
      );
    }

    Future<CalendarCategoryRow> storedGym() => (db.select(
      db.calendarCategories,
    )..where((c) => c.id.equals('gym'))).getSingle();

    /// The state a second device is in moments after it tapped bind: the
    /// binding wrote the floor and the pending flag, and not a row of the
    /// space has landed yet.
    Future<void> bindPending() async {
      CategoryService.reset();
      await db.delete(db.calendarCategories).go();
      await db.syncOutboxDao.clear();
      await db.syncDao.setValue(SyncDao.keyBindMergePending, '1');
      await db.syncDao.setValue(SyncDao.keyBindFloor, spaceHlc);
    }

    test(
      'the first touch during a bind leaves the space its built-ins',
      () async {
        await bindPending();

        // Today's defect: the seed runs above the floor, so the space's older
        // custom built-in loses the merge and is overwritten there too (R76).
        await CategoryService.forTesting(db);
        await db.calendarCategoryDao.mergeRemoteCategory(
          fromSpace('gym', 'Beast mode', spaceHlc),
          floor: spaceHlc,
        );

        expect((await storedGym()).name, 'Beast mode');
        expect(
          await db.syncOutboxDao.pendingForTable('calendar_categories'),
          isEmpty,
        );
      },
    );

    test('the seed runs on the reload that follows the merge', () async {
      await bindPending();
      final pending = await CategoryService.forTesting(db);
      expect(CalendarCategories.all, isEmpty);

      await db.syncDao.deleteValue(SyncDao.keyBindMergePending);
      await pending.reload();

      expect(CalendarCategories.byId('gym'), isNotNull);
    });

    test('a database that never syncs seeds on the first touch', () async {
      CategoryService.reset();
      await db.delete(db.calendarCategories).go();

      await CategoryService.forTesting(db);

      expect(CalendarCategories.byId('gym'), isNotNull);
    });

    test('a reload resurrects a built-in a merge tombstoned', () async {
      await db.calendarCategoryDao.mergeRemoteCategory(
        fromSpace('gym', 'Beast mode', laterHlc, deleted: true),
      );

      // Without the seed on this path the built-in is gone from every
      // picker and filter until the next launch, `other` included (R80).
      await service.reload();

      expect((await storedGym()).isDeleted, isFalse);
      expect(CalendarCategories.byId('gym'), isNotNull);
    });
  });

  group('a construction in flight', () {
    test('racing first callers share one construction', () async {
      CategoryService.reset();

      final first = CategoryService.forTesting(db);
      final second = CategoryService.forTesting(db);

      expect(identical(await first, await second), isTrue);
    });

    /// The calendar's first touch seeding the catalog while the user switches
    /// database or restores a backup. Without the guard the seed and load the
    /// switch overtook install themselves over the new database's, so every
    /// later category read and write — `other`, the fallback every orphaned
    /// event resolves to, included — goes through a closed handle.
    test('a switch while it is in flight discards it', () async {
      final custom = await service.create(
        name: 'Sauna',
        colorValue: 0xFF112233,
        iconKey: 'gym',
      );
      final other = await openTestDatabase();
      addTearDown(other.close);
      CategoryService.reset();

      final leaving = CategoryService.forTesting(db);
      CategoryService.reset();
      final arrived = await CategoryService.forTesting(other);
      final discarded = await leaving;

      expect(
        identical(discarded, arrived),
        isTrue,
        reason: 'the construction the switch overtook must not be handed out',
      );
      expect(
        CalendarCategories.byId(custom.id),
        isNull,
        reason: "the closing database's catalog must never be published",
      );
    });
  });

  /// `AppSyncApplyHooks._appReloadCalendar` reloads the catalog once per
  /// pulled page. Off the write chain its `getAll` can land before a user's
  /// create and its `updateCache` after it, so the new category drops out of
  /// the facade until the next mutation while the grid repaints the stale
  /// list on the bumped revision (invariant 12).
  test('a reload cannot publish a catalog a create landed in', () async {
    gate.holdNextCategoryRead();
    final reload = service.reload();
    await pumpEventQueue();
    expect(gate.held, isTrue);

    final creating = service.create(
      name: 'Sauna',
      colorValue: 0xFF112233,
      iconKey: 'gym',
    );
    await pumpEventQueue();

    gate.release();
    await reload;
    final created = await creating;

    expect(CalendarCategories.byId(created.id), isNotNull);
  });

  /// A share act no longer waits for the catalogue to be built, so it can
  /// commit while the first load's rows are on their way: the refresh it
  /// asks for after waits for that construction and reads again.
  test('a share act\'s refresh waits for a construction in flight, whose load '
      'read the table before the act wrote', () async {
    CategoryService.reset();
    gate.holdNextCategoryRead(also: 'ORDER BY');
    final building = CategoryService.forTesting(db);
    for (var i = 0; i < 20 && !gate.held; i++) {
      await pumpEventQueue();
    }
    expect(gate.held, isTrue);

    await db.calendarCategoryDao.setSharedPair('gym', 'pair-1');
    final refreshed = CategoryService.refreshShareMarks();
    gate.release();
    await building;
    await refreshed;

    expect(CalendarCategories.byId('gym')!.sharedByMe, isTrue);
  });
}

/// Delivers the catalog's reload late: the `SELECT` runs at once, so its rows
/// are what the table held when the reload asked, and they are handed back
/// only on [release] — the window a sync pull's reload is open for, in which
/// a user's own create lands.
class _HeldCategoryRead extends QueryInterceptor {
  Completer<void>? _hold;
  bool _armed = false;
  bool held = false;

  /// What the held read must also contain: `ORDER BY` passes over the
  /// seed's read, which a construction runs first, inside a transaction.
  String _also = '';

  /// Holds the next read of `calendar_categories`, which is the reload's:
  /// one shot, so the write that follows inside the window runs freely.
  void holdNextCategoryRead({String also = ''}) {
    _armed = true;
    _also = also;
    _hold = Completer<void>();
  }

  void release() {
    final hold = _hold;
    _hold = null;
    _armed = false;
    if (hold != null && !hold.isCompleted) hold.complete();
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final rows = await super.runSelect(executor, statement, args);
    final hold = _hold;
    if (_armed &&
        hold != null &&
        statement.contains('calendar_categories') &&
        statement.contains(_also)) {
      _armed = false;
      held = true;
      await hold.future;
    }
    return rows;
  }
}

/// Fails one statement of the category cascade on demand: the category's own
/// tombstone `UPDATE` — the cascade's last step, so the earlier ones must
/// roll back with it — or the first read of `calendar_categories` after a
/// transaction has committed, which is the reload a committed delete runs.
class _CategoryStatementFaults extends QueryInterceptor {
  bool refuseCategoryTombstone = false;
  int refused = 0;

  bool _failReadAfterCommit = false;
  bool _failNextRead = false;
  int failedReads = 0;

  /// Fails the next whole read of the event store.
  bool failEventStoreRead = false;

  void failCategoryReadAfterCommit() => _failReadAfterCommit = true;

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    await super.commitTransaction(inner);
    if (_failReadAfterCommit) {
      _failReadAfterCommit = false;
      _failNextRead = true;
    }
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (refuseCategoryTombstone &&
        statement.contains('calendar_categories') &&
        statement.contains('is_deleted')) {
      refused++;
      throw StateError('category tombstone refused');
    }
    return super.runUpdate(executor, statement, args);
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (failEventStoreRead && statement.contains('ORDER BY "start_date"')) {
      failEventStoreRead = false;
      throw StateError('event store read refused');
    }
    if (_failNextRead && statement.contains('calendar_categories')) {
      _failNextRead = false;
      failedReads++;
      throw StateError('category read refused');
    }
    return super.runSelect(executor, statement, args);
  }
}
