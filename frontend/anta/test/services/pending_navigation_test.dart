import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/alert_payload.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/services/pending_navigation.dart';

/// The queue exists because a cold-start tap arrives before there is a
/// `Navigator`, and because the notification plugin delivers that tap twice —
/// once through the response callback and once through the launch details.
void main() {
  AlertPayload payloadOf(int osId, {String eventId = 'e1'}) => AlertPayload(
    database: 'gym_notes',
    eventId: eventId,
    alertId: 'a$osId',
    dayUtcMs: DateTime.utc(2026, 9, 20).millisecondsSinceEpoch,
    osId: osId,
    mode: AlertMode.notify,
    title: 'Leg day',
    timeLabel: '07:00',
    categoryId: 'gym',
  );

  late PendingNavigationQueue queue;

  setUp(() => queue = PendingNavigationQueue());

  test('an intent takes its id from the payload', () {
    expect(OpenEventIntent(payload: payloadOf(17)).osId, 17);
    expect(OpenAlarmIntent(payload: payloadOf(18)).osId, 18);
    expect(OpenEventIntent(payload: payloadOf(17)).dedupeKey, 17);
  });

  test('the hub intent dedupes against a second hub intent', () {
    // The lock-screen line and Quick Settings both launch the same show
    // intent, and a cold start can hand it over twice — the activity's own
    // record and the warm push — within the same drain.
    queue.enqueue(const OpenAlertsHubIntent());
    queue.enqueue(const OpenAlertsHubIntent());

    expect(queue.length, 1);
    expect(queue.drain().single, isA<OpenAlertsHubIntent>());

    // And across a drain, like a payload intent's double delivery.
    queue.enqueue(const OpenAlertsHubIntent());
    expect(queue.isEmpty, isTrue);
  });

  test('a Skip dedupes with itself and never with the same notice\'s Open', () {
    // Both come off one notice with one os id: Skip keys apart so a cold
    // start's double delivery still collapses, while an Open of the same
    // alarm is a different request.
    queue.enqueue(SkipNextFireIntent(payload: payloadOf(1)));
    queue.enqueue(SkipNextFireIntent(payload: payloadOf(1)));
    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));

    final drained = queue.drain();
    expect(drained, hasLength(2));
    expect(drained.first, isA<SkipNextFireIntent>());
    expect(drained.first.dedupeKey, 'skip:1');
    expect(drained.last, isA<OpenEventIntent>());
  });

  test('the hub intent never dedupes against an alarm intent', () {
    // A hub tap keys on a string of its own, so no os id — however it
    // hashes — can swallow it, and it can swallow no ring.
    queue.enqueue(OpenAlarmIntent(payload: payloadOf(1)));
    queue.enqueue(const OpenAlertsHubIntent());
    queue.enqueue(OpenEventIntent(payload: payloadOf(2)));

    expect(queue.drain().map((intent) => intent.dedupeKey), [
      1,
      OpenAlertsHubIntent.key,
      2,
    ]);

    // Drained together, and still the ring of an id is not the hub's echo.
    queue.enqueue(OpenAlarmIntent(payload: payloadOf(3)));
    expect(queue.length, 1);
  });

  test('queues in arrival order', () {
    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));
    queue.enqueue(OpenAlarmIntent(payload: payloadOf(2)));
    queue.enqueue(OpenEventIntent(payload: payloadOf(3)));

    expect(queue.drain().map((intent) => intent.dedupeKey), [1, 2, 3]);
    expect(queue.isEmpty, isTrue);
  });

  test('dedupes on osId while queued', () {
    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));
    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));

    expect(queue.length, 1);
    expect(queue.drain(), hasLength(1));
  });

  test('one ring reported under two payloads is still one ring, drawn from '
      'the later report', () {
    // A ring's payload is not one fixed value: the binding corrects it for
    // the instant the platform says it rang at, so two reports of one ring
    // need not be equal. The id is the ring, and nothing here may compare
    // the rest — or the second report would push a second alarm page. What
    // the one page draws is the later report: the binding tells a ring once
    // while it tracks it, so a second report under a queued id is either
    // the same report again or a ring that came after it.
    final armed = payloadOf(1);
    final restamped = armed.copyWith(
      fireAtMs: DateTime(2026, 9, 20, 7, 10).millisecondsSinceEpoch,
      timeLabel: '07:10',
      whenLabel: '07:00',
      reRing: true,
    );
    expect(restamped, isNot(armed));

    queue.enqueue(OpenAlarmIntent(payload: armed));
    queue.enqueue(OpenAlarmIntent(payload: restamped));
    expect(queue.length, 1);

    // And across a drain, where the second half is an echo of the first.
    final drained = queue.drain().single as OpenAlarmIntent;
    expect(drained.payload, restamped);
    queue.enqueue(OpenAlarmIntent(payload: restamped));
    expect(queue.isEmpty, isTrue);
  });

  test('a re-ring that finds its first ring still queued is drawn from its '
      'own report, in the first one\'s place', () {
    // The app paused, so nothing drains: the first ring's page waits for a
    // frame, the ring is snoozed on its heads-up, and five minutes later it
    // rings again under the same id. The page the next resume pushes is for
    // that ring — its time, "Snoozed" — and it is pushed where the first
    // was queued, not after what arrived in between.
    final first = payloadOf(1);
    final reRing = first.copyWith(
      fireAtMs: DateTime(2026, 9, 20, 7, 5).millisecondsSinceEpoch,
      timeLabel: '07:05',
      reRing: true,
    );
    var notifications = 0;
    queue.addListener(() => notifications++);

    queue.enqueue(OpenEventIntent(payload: payloadOf(2)));
    queue.enqueue(OpenAlarmIntent(payload: first));
    queue.enqueue(const OpenAlertsHubIntent());
    expect(notifications, 3);

    queue.enqueue(OpenAlarmIntent(payload: reRing));

    // Nothing was added, so nothing new is owed a drain: the one the first
    // ring scheduled is still the one that comes.
    expect(notifications, 3);
    expect(queue.length, 3);
    final drained = queue.drain();
    expect(drained.map((intent) => intent.dedupeKey), [
      2,
      1,
      OpenAlertsHubIntent.key,
    ]);
    expect((drained[1] as OpenAlarmIntent).payload, reRing);
  });

  test("a tap under a waiting ring's id never takes its page's place", () {
    // An event intent and a ring's page share the bare os id. A Missed
    // notification is taken down by nothing, so one for a ring that timed
    // out stands on the shade while the same id is armed again that day and
    // rings: tapped then, with the app paused and the page waiting, it would
    // have put a calendar trip in the page's place — and while anything
    // rings only alarm intents are handed over, so no page at all until the
    // ring ended. The tap is dropped, as every repeat was before.
    bool alarmsOnly(AlertIntent intent) => intent is OpenAlarmIntent;
    final ringing = payloadOf(1);

    queue.enqueue(OpenAlarmIntent(payload: ringing));
    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));

    expect(queue.length, 1);
    final page = queue.drain(where: alarmsOnly).single as OpenAlarmIntent;
    expect(page.payload, ringing);

    // The other way round the ring wins: a waiting tap for the id is
    // replaced by its page.
    queue.enqueue(OpenEventIntent(payload: payloadOf(2)));
    queue.enqueue(OpenAlarmIntent(payload: payloadOf(2)));
    expect(queue.drain(where: alarmsOnly).single, isA<OpenAlarmIntent>());
    expect(queue.isEmpty, isTrue);
  });

  test('a report inside the double-delivery window after a drain is still '
      'an echo, whatever it carries', () {
    // Replacing a queued intent changes nothing once it has been handed
    // over: the drained page is the one already pushed, and a repeat of its
    // id this soon is the second half of that delivery.
    var now = DateTime(2026, 9, 20, 7);
    queue.clock = () => now;
    final first = payloadOf(1);
    final restamped = first.copyWith(timeLabel: '07:05', reRing: true);

    queue.enqueue(OpenAlarmIntent(payload: first));
    final drained = queue.drain().single as OpenAlarmIntent;
    expect(drained.payload, first);

    now = now.add(const Duration(milliseconds: 8));
    queue.enqueue(OpenAlarmIntent(payload: restamped));
    expect(queue.isEmpty, isTrue);
    expect(drained.payload, first);

    // Past the window it is a new ring, with its own report.
    now = now.add(PendingNavigationQueue.doubleDeliveryWindow);
    queue.enqueue(OpenAlarmIntent(payload: restamped));
    expect((queue.drain().single as OpenAlarmIntent).payload, restamped);
  });

  test('dedupes the second half of a delivery that straddles a drain', () {
    // The real shape of the double delivery: the response callback lands, the
    // app drains it, and `getNotificationAppLaunchDetails()` reports the same
    // tap 8 ms later.
    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));
    expect(queue.drain(), hasLength(1));

    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));
    expect(queue.isEmpty, isTrue);
  });

  test('only the last drain is remembered', () {
    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));
    queue.drain();
    queue.enqueue(OpenEventIntent(payload: payloadOf(2)));
    queue.drain();

    // Two drains later the first id is a new tap again, not an echo.
    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));
    expect(queue.drain().single.dedupeKey, 1);
  });

  test('the dedupe memory expires, so a later ring of the same id lands', () {
    // The os id of a snooze is a hash of (database, alert, day, kind), so
    // snoozing the same alert twice on the same day re-arms it under exactly
    // the id the first ring already used. Without an expiry the second ring
    // is dropped as an echo — hours later, with the phone making noise and no
    // page to stop it.
    var now = DateTime(2026, 9, 20, 7);
    queue.clock = () => now;

    queue.enqueue(OpenAlarmIntent(payload: payloadOf(1)));
    expect(queue.drain().single.dedupeKey, 1);

    // Still inside the window: this is the notification plugin's cold-start
    // double delivery, which arrives milliseconds apart.
    now = now.add(const Duration(milliseconds: 8));
    queue.enqueue(OpenAlarmIntent(payload: payloadOf(1)));
    expect(queue.isEmpty, isTrue);

    // Past it: a new ring, whatever id it carries.
    now = now.add(PendingNavigationQueue.doubleDeliveryWindow);
    queue.enqueue(OpenAlarmIntent(payload: payloadOf(1)));
    expect(queue.drain().single.dedupeKey, 1);
  });

  test('notifies only when something was actually added', () {
    var notifications = 0;
    queue.addListener(() => notifications++);

    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));
    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));

    expect(notifications, 1);
  });

  test('draining an empty queue hands back nothing and forgets nothing', () {
    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));
    queue.drain();

    expect(queue.drain(), isEmpty);
    // The empty drain must not have cleared the dedupe memory.
    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));
    expect(queue.isEmpty, isTrue);
  });

  group('a filtered drain', () {
    // While an alarm rings, `_MyAppState` drains alarms only: any other
    // destination would push a page over the alarm page, or collapse the
    // stack under it, with the phone still ringing.
    bool alarmsOnly(AlertIntent intent) => intent is OpenAlarmIntent;

    test('hands over what the filter accepts and keeps the rest in order', () {
      queue.enqueue(const QuickAlarmIntent());
      queue.enqueue(OpenAlarmIntent(payload: payloadOf(1)));
      queue.enqueue(OpenEventIntent(payload: payloadOf(2)));
      queue.enqueue(const OpenAlertsHubIntent());

      expect(queue.drain(where: alarmsOnly).single.dedupeKey, 1);
      expect(queue.length, 3);

      // The ring is over: everything that waited comes out as it arrived.
      expect(queue.drain().map((intent) => intent.dedupeKey), [
        QuickAlarmIntent.key,
        2,
        OpenAlertsHubIntent.key,
      ]);
      expect(queue.isEmpty, isTrue);
    });

    test('a held intent still dedupes against a repeat of itself', () {
      queue.enqueue(OpenEventIntent(payload: payloadOf(2)));
      queue.enqueue(OpenAlarmIntent(payload: payloadOf(1)));
      queue.drain(where: alarmsOnly);

      // The same notification tapped again while the alarm is still ringing.
      queue.enqueue(OpenEventIntent(payload: payloadOf(2)));
      expect(queue.length, 1);
    });

    test('a held intent is not an echo once it is finally handed over', () {
      queue.enqueue(OpenEventIntent(payload: payloadOf(2)));
      queue.enqueue(OpenAlarmIntent(payload: payloadOf(1)));
      queue.drain(where: alarmsOnly);

      // Only the alarm was handed out, so only the alarm is remembered: the
      // event tap that waited must come out of the next drain, not be
      // swallowed as the second half of a delivery it never had a first of.
      expect(queue.drain().single.dedupeKey, 2);
    });

    test(
      'a drain that accepts nothing hands back nothing and forgets nothing',
      () {
        queue.enqueue(OpenAlarmIntent(payload: payloadOf(1)));
        queue.drain();

        queue.enqueue(const QuickAlarmIntent());
        expect(queue.drain(where: alarmsOnly), isEmpty);
        expect(queue.length, 1);

        // The echo memory of the earlier drain is intact.
        queue.enqueue(OpenAlarmIntent(payload: payloadOf(1)));
        expect(queue.length, 1);
      },
    );

    test('a second ring during the hold is handed over at once', () {
      queue.enqueue(const OpenAlertsHubIntent());
      queue.enqueue(OpenAlarmIntent(payload: payloadOf(1)));
      queue.drain(where: alarmsOnly);

      queue.enqueue(OpenAlarmIntent(payload: payloadOf(3)));
      expect(queue.drain(where: alarmsOnly).single.dedupeKey, 3);
      expect(queue.drain().single, isA<OpenAlertsHubIntent>());
    });
  });

  test('nothing is handed out until the holder asks', () {
    // The queue never pushes: it holds until `_MyAppState` drains it, which is
    // what keeps a cold-start tap from reaching a null navigator.
    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));
    expect(queue.isEmpty, isFalse);
    expect(queue.length, 1);
  });

  test('clearForTesting drops the dedupe memory too', () {
    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));
    queue.drain();
    queue.clearForTesting();

    queue.enqueue(OpenEventIntent(payload: payloadOf(1)));
    expect(queue.length, 1);
  });

  test(
    "a session intent dedupes against itself, not the alarm's other intents",
    () {
      queue.enqueue(OpenSessionIntent(payload: payloadOf(17)));
      queue.enqueue(OpenSessionIntent(payload: payloadOf(17)));
      queue.enqueue(OpenEventIntent(payload: payloadOf(17)));

      expect(queue.length, 2);
      expect(OpenSessionIntent(payload: payloadOf(17)).dedupeKey, 'session:17');
    },
  );

  test(
    "a session intent decodes the chip's payload and refuses anything else",
    () {
      expect(OpenSessionIntent.fromPlatform(payloadOf(21).encode())?.osId, 21);
      expect(OpenSessionIntent.fromPlatform(null), isNull);
      expect(OpenSessionIntent.fromPlatform(42), isNull);
      expect(OpenSessionIntent.fromPlatform('not json'), isNull);
    },
  );

  test('a quick-alarm intent dedupes against itself and nothing else', () {
    // The tile's cold start is recorded by the activity and, if the engine
    // was already up, pushed as well — one tap, two deliveries. The hub's
    // show intent shares nothing with it.
    queue.enqueue(const QuickAlarmIntent());
    queue.enqueue(const QuickAlarmIntent());
    queue.enqueue(const OpenAlertsHubIntent());

    final drained = queue.drain();
    expect(drained, hasLength(2));
    expect(drained.first, isA<QuickAlarmIntent>());
    expect(drained.first.dedupeKey, QuickAlarmIntent.key);
    expect(drained.last, isA<OpenAlertsHubIntent>());

    // A second tap right after the sheet was dismissed is a new request,
    // not the echo of the first: a foreground gesture has no double delivery.
    queue.enqueue(const QuickAlarmIntent());
    expect(queue.length, 1);
    expect(const QuickAlarmIntent().collapsesAfterDrain, isFalse);
    expect(const OpenAlertsHubIntent().collapsesAfterDrain, isTrue);
  });

  group("a digest's tap (v42)", () {
    AlertPayload digestOf(int osId, {bool spanned = true}) => AlertPayload(
      database: 'gym_notes',
      eventId: '',
      alertId: 'd1',
      dayUtcMs: DateTime.utc(2026, 10, 1).millisecondsSinceEpoch,
      osId: osId,
      mode: AlertMode.notify,
      title: 'Birthdays',
      timeLabel: '09:00',
      categoryId: 'birthday',
      isDigest: true,
      spanStartMs: spanned
          ? DateTime.utc(2026, 10, 1).millisecondsSinceEpoch
          : null,
      spanEndMs: spanned
          ? DateTime.utc(2026, 10, 31).millisecondsSinceEpoch
          : null,
      categoryIdsCsv: 'birthday',
    );

    test('dedupes against itself and never against an alert under the same '
        'id', () {
      // A cold start delivers the tap twice; a stale alert tap queued under
      // a number the digest now holds is another request.
      queue.enqueue(OpenOverviewIntent(payload: digestOf(5)));
      queue.enqueue(OpenOverviewIntent(payload: digestOf(5)));
      queue.enqueue(OpenEventIntent(payload: payloadOf(5)));

      final drained = queue.drain();
      expect(drained, hasLength(2));
      expect(drained.first, isA<OpenOverviewIntent>());
      expect(drained.first.dedupeKey, 'overview:5');
      expect(drained.last, isA<OpenEventIntent>());

      // And across a drain, like any double delivery.
      queue.enqueue(OpenOverviewIntent(payload: digestOf(5)));
      expect(queue.isEmpty, isTrue);
    });

    test('waits while a ring holds the screen', () {
      queue.enqueue(OpenOverviewIntent(payload: digestOf(6)));
      queue.enqueue(OpenAlarmIntent(payload: payloadOf(7)));

      final drained = queue.drain(where: (intent) => intent is OpenAlarmIntent);
      expect(drained.single, isA<OpenAlarmIntent>());
      expect(queue.drain().single, isA<OpenOverviewIntent>());
    });

    test('names the span the digest listed, or its first day alone', () {
      expect(OpenOverviewIntent(payload: digestOf(8)).span, (
        start: DateTime.utc(2026, 10, 1),
        end: DateTime.utc(2026, 10, 31),
      ));
      expect(OpenOverviewIntent(payload: digestOf(8, spanned: false)).span, (
        start: DateTime.utc(2026, 10, 1),
        end: DateTime.utc(2026, 10, 1),
      ));
    });
  });

  group("a check's notice tap (checks §4.11)", () {
    AlertPayload noticeOf(int osId, {String? page, String? checkId}) =>
        AlertPayload(
          database: 'gym_notes',
          eventId: '',
          alertId: 'c1',
          dayUtcMs: DateTime.utc(2026, 12, 1).millisecondsSinceEpoch,
          osId: osId,
          mode: AlertMode.notify,
          title: 'Gym twice a week',
          timeLabel: '20:00',
          categoryId: 'gym',
          isDigest: true,
          page: page,
          checkId: checkId,
        );

    test('is keyed apart from a digest tap under the same id', () {
      final check = noticeOf(9, page: AlertPayload.checksPage, checkId: 'k');
      queue.enqueue(OpenOverviewIntent(payload: check));
      queue.enqueue(OpenCheckIntent(payload: check));

      final drained = queue.drain();
      expect(drained, hasLength(2));
      expect(drained.last.dedupeKey, 'check:9');
    });

    test('collapses a double delivery to one', () {
      final check = noticeOf(9, page: AlertPayload.checksPage, checkId: 'k');
      queue.enqueue(OpenCheckIntent(payload: check));
      queue.enqueue(OpenCheckIntent(payload: check));
      expect(queue.drain().single, isA<OpenCheckIntent>());

      // And across a drain, like any double delivery.
      queue.enqueue(OpenCheckIntent(payload: check));
      expect(queue.isEmpty, isTrue);
    });

    test('a checks page maps to the check, with or without one named; any '
        'other digest to the overview', () {
      expect(
        digestTapIntent(
          noticeOf(1, page: AlertPayload.checksPage, checkId: 'k'),
        ),
        isA<OpenCheckIntent>(),
      );
      expect(
        digestTapIntent(noticeOf(1, page: AlertPayload.checksPage)),
        isA<OpenCheckIntent>(),
      );
      expect(
        digestTapIntent(noticeOf(1, page: AlertPayload.reportPage)),
        isA<OpenOverviewIntent>(),
      );
      expect(digestTapIntent(noticeOf(1)), isA<OpenOverviewIntent>());
    });
  });

  test('the app-wide instance is a singleton', () {
    expect(
      identical(
        PendingNavigationQueue.instance,
        PendingNavigationQueue.instance,
      ),
      isTrue,
    );
  });
}
