import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/alert_payload.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/services/check_open_notice.dart';

/// A check notification's tap waits here until a Checks page with a list
/// takes it (`docs/calendar-checks-roadmap.md` §4.11).
void main() {
  AlertPayload noticeOf({String database = 'gym_notes', String? checkId}) =>
      AlertPayload(
        database: database,
        eventId: '',
        alertId: 'c1',
        dayUtcMs: DateTime.utc(2026, 12, 1).millisecondsSinceEpoch,
        osId: 4,
        mode: AlertMode.notify,
        title: 'Gym twice a week',
        timeLabel: '20:00',
        categoryId: 'gym',
        isDigest: true,
        page: AlertPayload.checksPage,
        checkId: checkId,
      );

  late CheckOpenNotice notice;
  late DateTime now;

  setUp(() {
    now = DateTime(2026, 12, 8, 9);
    notice = CheckOpenNotice()..clock = () => now;
  });

  test('hands the check over once', () {
    notice.publish(noticeOf(checkId: 'k1'), activeDatabase: 'gym_notes');
    expect(notice.hasPending, isTrue);
    expect(notice.take(), 'k1');
    expect(notice.hasPending, isFalse);
    expect(notice.take(), isNull);
  });

  test("holds nothing for another database's check", () {
    notice.publish(
      noticeOf(database: 'other', checkId: 'k1'),
      activeDatabase: 'gym_notes',
    );
    expect(notice.hasPending, isFalse);
    expect(notice.take(), isNull);
  });

  test('holds nothing for a payload that names no check', () {
    notice.publish(noticeOf(), activeDatabase: 'gym_notes');
    expect(notice.hasPending, isFalse);
  });

  test('is stale past its freshness', () {
    notice.publish(noticeOf(checkId: 'k1'), activeDatabase: 'gym_notes');
    now = now.add(CheckOpenNotice.freshness + const Duration(seconds: 1));
    expect(notice.take(), isNull);
    expect(notice.hasPending, isFalse);

    notice.publish(noticeOf(checkId: 'k2'), activeDatabase: 'gym_notes');
    now = now.add(CheckOpenNotice.freshness);
    expect(notice.take(), 'k2');
  });

  test('a second tap replaces the first', () {
    notice.publish(noticeOf(checkId: 'k1'), activeDatabase: 'gym_notes');
    notice.publish(noticeOf(checkId: 'k2'), activeDatabase: 'gym_notes');
    expect(notice.take(), 'k2');
    expect(notice.take(), isNull);
  });

  test('tells its listeners of what it holds, and of nothing else', () {
    var told = 0;
    notice.addListener(() => told++);
    notice.publish(noticeOf(checkId: 'k1'), activeDatabase: 'gym_notes');
    expect(told, 1);
    notice.publish(noticeOf(), activeDatabase: 'gym_notes');
    notice.publish(
      noticeOf(database: 'other', checkId: 'k1'),
      activeDatabase: 'gym_notes',
    );
    expect(told, 1);
  });
}
