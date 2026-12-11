import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/database/database.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/services/calendar_check_service.dart';

import '../database/support/db_test_support.dart';

/// The left-out write by shape (`docs/calendar-checks-roadmap.md` DZ,
/// §11.3.5): the store leaves a period out only while the check, as the
/// table holds it, is judged per the kind the sheet showed — for a custom
/// length, only while the sheet's days are still one of its periods — and
/// never a one-time check's (FE).
void main() {
  late AppDatabase db;
  late CalendarCheckService service;
  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);

  Future<String> create({
    TargetPeriod period = TargetPeriod.week,
    int every = 1,
    bool once = false,
    DateTime? endDay,
  }) async {
    final check = await service.create(
      CalendarCheck(
        id: 'draft',
        period: period,
        every: every,
        once: once,
        rules: const [
          CheckRule(categoryIds: {'cardio'}, target: 2),
        ],
        start: CheckStart.date,
        startDay: day(2026, 11, 9),
        endDay: endDay,
        createdAt: DateTime(2026),
      ),
    );
    return check!.id;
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

  test('a block of two weeks as the sheet showed it is left out', () async {
    final id = await create(every: 2);
    expect(
      await service.leaveOut(
        id,
        start: day(2026, 11, 9),
        end: day(2026, 11, 22),
        leaveOut: true,
        kind: const CheckShape(unit: TargetPeriod.week, every: 2),
      ),
      CheckWriteOutcome.written,
    );
    expect(CalendarChecks.byId(id)!.excused, {day(2026, 11, 9)});
  });

  test('another kind writes nothing: a week on a check of two', () async {
    final id = await create(every: 2);
    for (final kind in [
      TargetPeriod.week,
      const CheckShape(unit: TargetPeriod.week, every: 3),
    ]) {
      expect(
        await service.leaveOut(
          id,
          start: day(2026, 11, 9),
          end: day(2026, 11, 15),
          leaveOut: true,
          kind: kind,
        ),
        CheckWriteOutcome.unchanged,
        reason: '$kind',
      );
    }
    expect(CalendarChecks.byId(id)!.excused, isEmpty);
  });

  test('blocks moved under the sheet write nothing', () async {
    final id = await create(every: 2);
    expect(
      await service.leaveOut(
        id,
        start: day(2026, 11, 16),
        end: day(2026, 11, 29),
        leaveOut: true,
        kind: const CheckShape(unit: TargetPeriod.week, every: 2),
      ),
      CheckWriteOutcome.unchanged,
    );
    expect(CalendarChecks.byId(id)!.excused, isEmpty);
  });

  test('a one-time check is never left out', () async {
    final id = await create(
      period: TargetPeriod.month,
      once: true,
      endDay: day(2026, 12, 20),
    );
    final stored = CalendarChecks.byId(id)!;
    expect(
      await service.leaveOut(
        id,
        start: day(2026, 11, 9),
        end: day(2026, 12, 20),
        leaveOut: true,
        kind: stored.shape,
      ),
      CheckWriteOutcome.unchanged,
    );
    expect(CalendarChecks.byId(id)!.excused, isEmpty);
  });

  test('a calendar week still leaves out per its unit', () async {
    final id = await create();
    expect(
      await service.leaveOut(
        id,
        start: day(2026, 11, 9),
        end: day(2026, 11, 15),
        leaveOut: true,
        kind: TargetPeriod.month,
      ),
      CheckWriteOutcome.unchanged,
    );
    expect(
      await service.leaveOut(
        id,
        start: day(2026, 11, 9),
        end: day(2026, 11, 15),
        leaveOut: true,
        kind: TargetPeriod.week,
      ),
      CheckWriteOutcome.written,
    );
    expect(CalendarChecks.byId(id)!.excused, {day(2026, 11, 9)});
  });
}
