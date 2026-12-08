/// How far ahead the planner is allowed to look, and how much of what it
/// finds may reach the operating system (**A7**).
///
/// Three independent ceilings, because they answer three different failure
/// modes: [perAlert] stops one daily event from filling the whole budget,
/// [days] bounds the walk itself, and [total] is the only one the platform
/// cares about — iOS refuses more than 64 pending notifications and Android
/// OEMs start dropping alarms somewhere above a few hundred.
///
/// The planner never caches, so every reconcile re-derives the window from
/// scratch; that is what makes a holiday-profile change or a skip reach the
/// OS without anything having to invalidate anything.
class AlertHorizon {
  /// Occurrence days collected per enabled alert.
  ///
  /// Nothing re-plans while the app stays closed — a pass runs at launch, on
  /// resume and after a ring — so this is how long a repeating alert keeps
  /// firing unattended: ten lets someone who opens the app every week or so
  /// still get a daily reminder each day. [total] is what keeps one chatty
  /// alert from starving the rest, since the plan is cut soonest first.
  final int perAlert;

  /// Days walked forward from today, inclusive of today.
  final int days;

  /// Registrations actually handed to the platform, soonest first.
  final int total;

  const AlertHorizon({
    required this.perAlert,
    required this.days,
    required this.total,
  });
}

/// The shipped horizon. A value rather than three loose constants so a test
/// can narrow one axis without redefining the other two.
const AlertHorizon kAlertHorizon = AlertHorizon(
  perAlert: 10,
  days: 30,
  total: 48,
);

/// How much of each digest's future may reach the operating system (D15).
///
/// Outside [kAlertHorizon] on purpose: a monthly digest's next fire is
/// usually beyond the alerts' 30-day walk, and spending the alerts' `total`
/// on summaries would push out the alarms they summarize.
class DigestHorizon {
  /// Fires armed per digest, whatever their distance. Two survives a month
  /// without opening the app.
  final int perDigest;

  /// Digests one database keeps — a product cap on the plan: the service
  /// refuses to create past it. It promises nothing about a platform's
  /// pending limit (48 + 20 is past iOS's 64); the Darwin binding owns a
  /// rolling window of its own.
  final int maxDigests;

  const DigestHorizon({required this.perDigest, required this.maxDigests});
}

/// The shipped digest horizon, a value for the [kAlertHorizon] reason.
const DigestHorizon kDigestHorizon = DigestHorizon(
  perDigest: 2,
  maxDigests: 10,
);

/// Lines a digest's expanded notification lists before "+N more" (D10):
/// the inbox style draws what it is given in a fixed height, and past five
/// the shade cuts the list where the summary would have said how much is
/// left.
const int kDigestMaxLines = 5;

/// Why a registration exists — the `kind` column of `alert_registrations`.
///
/// A snooze is deliberately its own registration rather than a moved one: an
/// unrelated reconcile of the same event re-derives every `scheduled` entry
/// from the plan and would otherwise wipe a snooze the user set thirty
/// seconds ago. A [digest] is one bundled notification for a span of days,
/// owned by no single event.
enum AlertKind {
  scheduled,
  snooze,
  digest;

  static AlertKind fromName(String? raw) {
    for (final kind in AlertKind.values) {
      if (kind.name == raw) return kind;
    }
    return AlertKind.scheduled;
  }
}

/// What a registration was armed for — the `source` column (**v42**): an
/// event's own alert, a category alert inherited by an event, a digest, or
/// a calendar check's notice (S5a, armed as a digest is).
///
/// An unknown value decodes to [event], the reading of every row written
/// before the column existed. Stored by name: values are only appended.
enum AlertRegistrationSource {
  event,
  category,
  digest,
  check;

  static AlertRegistrationSource fromName(String? raw) {
    for (final source in AlertRegistrationSource.values) {
      if (source.name == raw) return source;
    }
    return AlertRegistrationSource.event;
  }
}

/// Lifecycle of one registration — the `state` column.
///
/// Only [pending] is ever handed back to the diff; everything else is history
/// kept for [kAlertRegistrationRetention] so a late-fire pass and the hub can
/// say what happened. [missed] (OS-4) is written where the Missed notice is
/// posted — the late-fire pass, and a ring that timed out unanswered — so the
/// hub's *Recent* section can answer "did it ring?" from the phone's own
/// record. An unknown value decodes to [cancelled], the state that makes the
/// scheduler re-plan rather than trust a row it cannot read, which is also
/// what an older build reading a newer registry does with [missed].
enum AlertRegistrationState {
  pending,
  fired,
  stopped,
  missed,
  cancelled;

  static AlertRegistrationState fromName(String? raw) {
    for (final state in AlertRegistrationState.values) {
      if (state.name == raw) return state;
    }
    return AlertRegistrationState.cancelled;
  }
}

/// How long settled registrations survive before reconcile sweeps them.
/// History that can be neither exported nor merged has no reason to outlive a
/// week.
const Duration kAlertRegistrationRetention = Duration(days: 7);

/// How long a registration whose instant has passed is treated as **in
/// flight** rather than missed (**A10**: "ring if under 30 min late").
///
/// The app cannot see a delivery. The `alarm` plugin relaunches the process
/// and only emits on `Alarm.ringing` a second or two later — after the launch
/// reconcile has already run — and the notification tier never calls back at
/// all, so a gone reminder row is indistinguishable from a delivered one.
/// Within this window a past-due row is therefore left exactly as it is:
/// still `pending`, never cancelled, never re-scheduled, never reported. The
/// ring handler settles it; nothing else may.
///
/// Also the value Session 3 passes as `androidStaleAfter`, so the app's idea
/// of "still worth ringing" and the plugin's are one number.
const Duration kLateFireGrace = Duration(minutes: 30);

/// How long after a fire instant a process may have started and still be
/// read as started by that alarm's delivery — the late-fire pass's evidence
/// that a past row rang (**A10**).
///
/// With no process running, the alarm's own broadcast is what starts one,
/// so that process comes up *after* the instant, by the delivery's latency.
/// Its ring is a heads-up whenever the phone is in use, and a Stop there
/// leaves nothing durable: no engine is attached to hear it, and the plugin
/// records only moves and drops. Read as "alive at the instant" alone, the
/// evidence passed over every such process and the next pass reported the
/// ring as Missed.
///
/// Thirty seconds is the `alarm` plugin's own bound for an alarm due a
/// moment ago and still being delivered (its `_ringStartGrace`), so the
/// two agree on what "a moment" is. A process that came up that close to
/// the instant for any other reason had Dart up for the ring, which then
/// marked the row itself; the window can mistake only an alarm that never
/// arrived at all — a force stop undone inside that half minute.
const Duration kRingStartGrace = Duration(seconds: 30);

/// How late a missed registration may be and still earn a quiet "Missed"
/// notification (**A10**). Past this the session it belonged to is over and
/// saying anything is noise.
const Duration kMissedAlertWindow = Duration(hours: 24);

/// The platform id space. Android notification ids and the `alarm` package's
/// ids are both signed 32-bit, so the hash is masked to 31 bits and every id
/// handed out is non-negative.
const int kAlertOsIdMask = 0x7fffffff;

/// How many linear probes a collision may take before the scheduler gives up
/// and uses the last candidate anyway.
///
/// Two ids colliding at all is a 1-in-2^31 event per pair; needing more than
/// a handful of probes cannot happen with a 48-entry horizon, so this is a
/// termination guard rather than a capacity.
const int kAlertOsIdMaxProbes = 64;

/// The lowest alarm-stream level a ring may start from, 0..1.
///
/// **A floor, not a level (2026-09-21).** A ring used to be armed at a flat
/// 0.8, which overrode the phone's own alarm slider for the duration of every
/// ring — an alarm app deciding it knows better than the user's volume key.
/// Alarms now *follow* the stream (the `alarm` package leaves it alone when it
/// is handed no volume at all), and this is the single case that still takes
/// it over: a slider left at or near zero would otherwise be an alarm that
/// silently does not wake anyone.
const double kAlertRingFloorVolume = 0.3;

/// How loud one ring will be armed — the only two answers, and the only thing
/// about the phone's volume the registry remembers.
///
/// A **bucket**, never the raw fraction: the decision is made when the alarm is
/// armed, which may be days before it rings, so it has to be re-taken whenever
/// the app reconciles. Recording the fraction would re-arm the whole horizon on
/// every nudge of the volume key; recording which side of [kAlertRingFloorVolume]
/// it fell on re-arms only when that actually changes what the phone will do.
enum AlertRingVolume {
  /// Hand the plugin no volume: the ring plays at whatever the alarm stream is
  /// set to when it fires, and nothing is restored afterwards because nothing
  /// was changed.
  follow,

  /// Arm at [kAlertRingFloorVolume]. The `alarm` package raises the stream for
  /// the length of the ring and puts it back after.
  floor,
}

/// Which of the two [AlertRingVolume] answers a measured alarm-stream level
/// earns. **Pure**, and the one definition of "too quiet to wake anyone".
///
/// [fraction] is the stream's current level over its maximum, or `null` when
/// the platform could not be asked — which follows the phone, because refusing
/// to arm an alarm over a volume query is far worse than arming a quiet one.
AlertRingVolume alertRingVolumeFor(double? fraction) {
  if (fraction == null) return AlertRingVolume.follow;
  return fraction < kAlertRingFloorVolume
      ? AlertRingVolume.floor
      : AlertRingVolume.follow;
}

/// How long a ring takes to fade up to full. Applied by the `alarm` package to
/// its own media player, **not** to the stream, so it is independent of
/// [AlertRingVolume] and still works when the level is the phone's own. A fade
/// rather than a jump, because the first second of an alarm is heard at arm's
/// length.
const Duration kAlertRingFade = Duration(seconds: 3);

/// Keeps "Missed" notice ids out of the registration id space.
///
/// A Missed notice reports on a registration and is derived from its id so
/// reporting the same miss twice replaces the notice instead of stacking two;
/// the salt is what stops that derivation from landing on a live entry and
/// cancelling it.
const int kAlertMissedIdSalt = 0x4d495353;

/// The token an alarm-tier arm signature ends with since the `alarm` fork
/// (OS-1, 2026-09-22), naming the shape the fork gives an entry: armed with
/// `setAlarmClock`, a picked sound handed over as its raw URI.
///
/// It differs from every token a pre-fork build recorded, and that is its
/// whole job: the first pass after the upgrade re-arms every standing
/// alarm-tier row under its existing os id. Those rows were armed with
/// `setExactAndAllowWhileIdle` and, for a picked sound, with a file under
/// `files/alert_sounds` that this build deletes — and the plugin's own
/// `Alarm.init()` re-sets each stored entry exactly as it was, stale path
/// included, so without a re-arm the diff's fast path would keep both until
/// something unrelated happened to move the fire. A reminder token stays bare.
const String kAlertArmClockToken = '~clock';

/// The token the Android arm context carries since the alert surfaces were
/// redrawn (2026-10), naming the grammar an entry's notification is written
/// in — the `g4` of `alertArmContext`.
///
/// A notification's words are frozen into the platform entry when it is
/// armed, so a build that changes what they say reaches no standing entry by
/// itself. This is [kAlertArmClockToken]'s job for both tiers: it differs
/// from what every earlier build recorded, so the first pass after the
/// upgrade re-arms every planned entry once, under the id it already has.
/// **Move it whenever what an armed entry shows changes** — its title, text
/// or buttons, its decor, how it is grouped, the channel it is posted on. It
/// sits in the context rather than in the alarm-tier signature because a
/// reminder's token is the bare context, and a reminder is frozen just the
/// same.
///
/// `~g2` was the redraw's one grammar. `~g3` says the same words and moves
/// two things that are frozen with them: a reminder is armed in
/// [kAlertGroupKey], and an alarm's upcoming notice — armed beside it, so
/// re-armed with it — on the quiet channel. `~g4` puts an event's day before
/// its time when the occurrence is not on the day the entry is due
/// (`alertsDayThenWhen`): after the time, the one line a notification shows
/// cut the day off, and what was left read as today's. `~g5` names the
/// partner on a shared event's title and drops its notice's Skip (D21), and
/// takes "remove after it rings" off a shared event's entry: an alarm armed
/// before them would say neither, and its Stop would try the partner's row.
const String kAlertArmGrammarToken = '~g5';

/// The group a reminder's notification names on Android 16 and above
/// ([kAlertGroupMinSdk]) — and its snoozed re-post, which has to come back
/// in the shape it left in.
///
/// **A key with no summary, there to be left alone rather than to draw a
/// group.** Android 16 bundles an app's ungrouped notifications as soon as
/// two stand in one section of the shade, and flags each one silent *before*
/// it decides whether to alert: a reminder that fired beside another
/// standing one made no sound and did not peek. A notification that names a
/// group of its own is not bundled at post, so it sounds and peeks first;
/// the platform gathers it with the others about three seconds later, which
/// by then costs only the tail of its heads-up.
///
/// A summary of the app's own would keep the platform's hands off for good,
/// and was turned down: it stays behind as a row of its own when its last
/// child leaves by a timeout or by a button answered with no Dart running,
/// and taking it down takes every standing reminder with it
/// (`docs/alert-surfaces-redesign-roadmap.md` §3.7, D20).
const String kAlertGroupKey = 'anta.alerts';

/// The first Android API level whose reminders are armed in
/// [kAlertGroupKey]: 36, Android 16, where the forced bundling begins.
///
/// Below it nothing is bundled by force, and how the shade draws a child
/// with a group key and no summary there was never seen — so those phones
/// keep the loose reminder they have always had.
const int kAlertGroupMinSdk = 36;

/// Whether a phone on API level [sdkInt] arms its reminders in
/// [kAlertGroupKey]. **Pure.**
///
/// Null is a level that could not be read, and answers no: the loose
/// reminder is what every phone posted before the group existed, while a
/// group key on a release it was never tried on is a guess.
bool alertRemindersGroupedOn(int? sdkInt) =>
    sdkInt != null && sdkInt >= kAlertGroupMinSdk;

/// Keeps upcoming-alarm notice ids out of the registration and Missed id
/// spaces (OS-3, **B6**).
///
/// A notice is the alarm's shadow, never a registration: derived from the
/// alarm's own id so it is cancelled with it, and salted apart from both the
/// live entry and its Missed notice so it can never replace either.
const int kAlertNoticeIdSalt = 0x4e4f5443;

/// How far ahead the Calendar settings page's `Test alarm` is armed.
///
/// Long enough to lock the phone and watch what a real ring does to a locked
/// screen, short enough that nobody has to wait for it.
const Duration kAlertTestAlarmDelay = Duration(seconds: 10);

/// Key prefix the `alarm` package stores its Dart-side list of armed alarms
/// under, in `SharedPreferences` (`AlarmStorage.prefix`). Spelled here so the
/// QA reset can spare those entries without importing the plugin.
const String kAlarmPluginStoragePrefix = '__alarm_id__';
