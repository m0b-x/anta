import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';

import '../constants/alert_constants.dart';
import '../constants/app_theme.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/calendar_checks.dart';
import '../constants/event_alerts.dart';
import '../constants/event_digests.dart';
import '../constants/occurrence_descriptions.dart';
import '../constants/settings_keys.dart';
import '../database/daos/alert_registration_dao.dart';
import '../database/database.dart';
import '../database/database_lifecycle.dart';
import '../models/alert_hub_entry.dart';
import '../models/alert_payload.dart';
import '../models/alert_sound.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_category.dart';
import '../models/calendar_check.dart';
import '../models/calendar_check_report.dart';
import '../models/calendar_event.dart';
import '../models/calendar_report.dart';
import '../models/event_alert.dart';
import '../models/recurrence_rule.dart';
import '../models/share_settings.dart';
import '../utils/alert_excerpt.dart';
import '../utils/alert_os_id.dart';
import '../utils/alert_planner.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_notice_planner.dart';
import '../utils/calendar_check_notification_content.dart';
import '../utils/category_allowlist.dart';
import '../utils/digest_notification_content.dart';
import '../utils/digest_planner.dart';
import '../utils/quick_alarm.dart';
import 'alert_gateway.dart';
import 'calendar_check_report_service.dart';
import 'calendar_check_service.dart';
import 'calendar_event_service.dart';
import 'calendar_report_service.dart';
import 'category_profile_service.dart';
import 'category_service.dart';
import 'database_manager.dart';
import 'event_alert_service.dart';
import 'event_digest_service.dart';
import 'event_occurrence_service.dart';
import 'event_presence_service.dart';
import 'event_skip_service.dart';
import 'public_holiday_service.dart';
import 'settings_service.dart';
import 'shared_refresh/shared_refresh.dart';
import 'shared_refresh/shared_refresh_plan.dart';
import 'shared_refresh/shared_refresh_scheduler.dart';

/// Why a reconcile is running. The pass is the same whatever provoked it — a
/// reason that changed the work would be a second definition of "what the OS
/// should hold" — and the one branch on it decides only whether the pass runs:
/// a launch or a resume may skip it when nothing can arm
/// ([AlertScheduler.reconcileAll]).
enum AlertReconcileReason {
  launch,
  resumed,
  eventChanged,
  occurrenceChanged,
  backupRestored,
  ringHandled,

  /// A pull merged rows from the space; the sync engine passes it to
  /// `reconcileAll` once per applied batch.
  sync,
}

/// Reconciles one event's alerts. The seam `CalendarBloc` holds, so a bloc
/// test can watch the call without standing up a database.
typedef AlertReconciler =
    Future<void> Function(String eventId, AlertReconcileReason reason);

/// Reconciles the whole horizon — what a digest's write needs (D22), since a
/// digest belongs to no event. The seam `CalendarBloc` holds beside
/// [AlertReconciler].
typedef AllAlertsReconciler =
    Future<void> Function(AlertReconcileReason reason);

/// Everything one registration was armed **under**, as one comparable token.
///
/// The registry stores an instant, not a payload, so the diff's fast path can
/// only see a fire that *moved*. Everything else about an armed entry — which
/// backend holds it, how loud it will be, which sound it will play — used to be
/// invisible to it, which is why a changed sound or a volume slider dragged
/// past the floor left every standing alarm arming the old way until something
/// unrelated happened to re-schedule it.
///
/// [context] is the platform's half, read once per pass through
/// [AlertGateway.refreshArmContext]; the sound is the fire's own half, and it
/// is appended for **every** alarm-tier fire, the phone's default included.
/// Naming the default is deliberate (2026-09-22): the builds that still shipped
/// a sound of their own recorded the bare backend name for it, so this token
/// differing from theirs is what made the first pass after the upgrade re-arm
/// every standing alarm — none may stay pointed at an asset that no longer
/// exists. A reminder never carries a sound at all: the tier plays through a
/// notification channel whose sound Android froze at creation.
///
/// [kAlertArmClockToken] follows (OS-1): the fork arms an alarm-tier entry
/// differently from every build before it, and the token is what makes the
/// first pass after the upgrade re-arm the rows those builds left standing.
/// The snooze length follows (OS-2): the plugin's own notification offers a
/// Snooze of exactly [snoozeMinutes], armed into the entry, so a changed
/// setting has to reach every standing alarm the same way a changed sound
/// does. The notice lead closes it (OS-3, `~n`): the upcoming notice is armed
/// beside the alarm at `fireAt − lead`, and a changed lead — off included —
/// has to re-arm the alarm so its notice moves or goes. Silence after closes
/// it (`~s`): the gateway freezes it into the platform entry as
/// `timeoutAfterMillis` at arm time, so without it a slider dragged from ten
/// minutes to two left every standing alarm ringing for the old ten and no
/// later pass repaired it — the fast path skipped an entry whose signature had
/// not moved. All three are the scheduler's once-per-pass settings values,
/// never a read of the gateway's own.
///
/// A partner's event appends `~p` and a hash of [partnerName], in both
/// tiers (D21): its entry names the partner and drops Skip and "remove after
/// it rings", so a name published later, or the row becoming one of mine
/// under the same id, has to re-arm it. My own events append nothing — their
/// tokens stay exactly what earlier builds recorded, so nothing re-arms for it.
String alertArmSignature({
  required String context,
  required PlannedFire fire,
  required int snoozeMinutes,
  required int noticeLeadMinutes,
  required int silenceAfterMinutes,
  String? partnerName,
}) {
  final String armed;
  if (fire.alert.mode != AlertMode.ring) {
    armed = context;
  } else {
    final sound = fire.sound.stored ?? AlertSound.systemDefaultValue;
    armed =
        '$context#$sound$kAlertArmClockToken~$snoozeMinutes'
        '~n$noticeLeadMinutes~s$silenceAfterMinutes';
  }
  if (!fire.event.fromPartner) return armed;
  if (partnerName == null) return '$armed~p';
  return '$armed~p#${fnv1a32(partnerName).toRadixString(16)}';
}

/// What a digest entry is armed **under**: the pass's [context] and a hash of
/// every word and the avatar its notification shows, and of what its tap
/// opens — the digest, its allowlist, its span, its page and, for a calendar
/// check's notice, the check.
///
/// A digest's payload is frozen into its platform entry when it is armed and
/// its instant rarely moves, so the instant alone would never see an event
/// added to its span, nor a category added to its allowlist that lists
/// nothing yet; the hash does, and the next pass re-arms it. The context
/// carries `kAlertArmGrammarToken` as it does for every entry.
String digestArmSignature({
  required String context,
  required AlertPayload payload,
}) {
  final shown = [
    payload.digestId ?? '',
    payload.categoryIdsCsv ?? '',
    '${payload.spanStartMs}',
    '${payload.spanEndMs}',
    payload.title,
    payload.digestText ?? '',
    payload.digestLines.join('\n'),
    payload.digestSummary ?? '',
    '${payload.tintValue}',
    payload.glyphKey ?? '',
    // Only when set, so an upcoming digest keeps the hash it was armed under.
    ?payload.page,
    // Last, and only on a check's notice: every digest keeps its hash.
    ?payload.checkId,
  ].join('|');
  return '$context~d#${fnv1a32(shown).toRadixString(16)}';
}

/// When the upcoming notice for [fire] is posted (OS-3, **B6**), or null for
/// none: a lead of zero (the setting off), a snooze or a test ring (`kind`
/// is `snooze`), a reminder (the notice announces an *alarm*), or an instant
/// already behind [now]. Pure, and the one place the rule lives — the
/// gateway is handed the instant, never the setting.
DateTime? noticeInstantFor({
  required PlannedFire fire,
  required int leadMinutes,
  required DateTime now,
}) {
  if (leadMinutes <= 0) return null;
  if (fire.kind != AlertKind.scheduled) return null;
  if (fire.alert.mode != AlertMode.ring) return null;
  final at = fire.fireAt.subtract(Duration(minutes: leadMinutes));
  return at.isAfter(now) ? at : null;
}

/// Keeps what the operating system holds in step with what the plan says it
/// should hold.
///
/// **A diff, never a rebuild.** Cancelling everything and re-registering would
/// be far simpler and is exactly what must not happen: an alarm is a promise
/// the phone already made, and a reconcile provoked by an unrelated edit
/// would briefly disarm every alert on the device — a window a process death
/// turns into a permanent loss.
///
/// **The OS is the truth, in both directions.** A `.db` file imported from
/// another device brings that device's registrations along, so a registry row
/// the platform does not know is dropped before diffing; and an event's delete
/// or "Delete all events" hard-deletes registrations while the platform keeps
/// their entries, as does a database recreated under an old name, so a
/// platform entry naming the **active** database that the plan does not
/// contain is cancelled — by every pass that runs, which at a launch or resume
/// with nothing to arm is exactly when the platform still lists one
/// ([reconcileAll]). Entries naming another database are never touched (A9) —
/// switching databases must not silently disarm the one left behind.
///
/// A plain singleton on the `DatabaseLifecycle` contract rather than a GetIt
/// registration: it holds a DAO, and GetIt holds the *object*, so after a
/// database switch a lookup would hand back one bound to a closed database.
/// The gateway it talks to is the opposite — stateless and global — so that
/// one does come from GetIt.
class AlertScheduler {
  static AlertScheduler? _instance;

  late final AlertRegistrationDao _dao;
  late final AlertGateway _gateway;

  /// Active database name at construction. Every os id is namespaced by it and
  /// every payload carries it, which is what keeps two databases from
  /// cancelling each other's alarms.
  late final String _databaseName;

  late final DateTime Function() _clock;

  late final AlertHorizon _horizon;

  /// Makes the one [CalendarReportService] a pass folds its report digests
  /// through — a seam so a test can prove a fold that throws costs one
  /// digest its numbers, never the pass.
  late final CalendarReportService Function() _reportService;

  /// What a check's judgment in the app measures its slices by (AZ), against
  /// `CheckMetrics.readSlice` — a seam so a test can end every slice at once,
  /// as `CalendarChecksBloc`'s `sliceClock` does.
  late final Duration Function() _sliceClock;

  /// The turn of the event loop a pass in the app gives between two
  /// judgments and between two slices of one — a seam so a test can count
  /// the turns.
  late final Future<void> Function() _nextTurn;

  /// Told, as each pass ends, what of the partner's it left able to ring:
  /// the check that keeps those rows fresh while the app is closed is
  /// planned from the pass that already walked the events
  /// (`docs/cloud-shared-freshness.md` §4). Null where nothing takes it, and
  /// the pass then works none of it out.
  late final SharedRefreshSink? _sharedRefresh;

  /// The partner's name as the pairing last stored it, read by the turn of
  /// the chain that is about to write a partner's event's entry (D21) — from
  /// settings, never fetched: a pass runs with no network and no UI. Null
  /// while no partner's event is held, or when they never published a name.
  String? _partnerName;

  /// Tail of the serialized write chain, or null when nothing is in flight.
  ///
  /// Seeded `null`, never a completed `Future.value()`: a future built in a
  /// field initializer schedules its continuations on the zone it was born in,
  /// so a chain seeded during a widget test's `setUp` never advances under the
  /// `FakeAsync` the body runs in and the first reconcile hangs forever. The
  /// `CategoryService._serialize` rule, for the same reason.
  Future<void>? _writes;

  /// Bumped after every turn of the serialized chain — a reconcile, a stop, a
  /// snooze, a cancelled snooze — which is every way the registry can change.
  ///
  /// Process-global rather than per instance because the one surface that
  /// listens, the Alerts hub, outlives a database switch's singleton reset and
  /// must not be left holding a notifier nobody bumps any more. A turn that
  /// changed nothing still bumps: the hub's re-read is one indexed query, and
  /// telling a no-op from a write would mean threading a flag through every
  /// branch of the pass for a page that is rarely open.
  static final ValueNotifier<int> registryRevision = ValueNotifier<int>(0);

  AlertScheduler._();

  /// Whether this isolate runs with no app behind it — the shared check's
  /// run (`docs/cloud-shared-freshness.md` §6), which sets it before its
  /// first pass and ends with its isolate. Such a pass arms exactly what the
  /// app would for the same data and does nothing that needs the app:
  ///
  /// - it arms under the facts the app's last pass stored
  ///   ([AlertGateway.adoptArmFacts]) and asks the phone for none — and
  ///   with none stored it is no pass at all ([awayPassRefused]);
  /// - it settles no fire that is past its grace: whether that one rang is
  ///   told by evidence only the app's process has, and saying "Missed"
  ///   from the background over an alarm someone stopped is the false
  ///   report that evidence exists to remove. The app's next pass settles
  ///   it.
  ///
  /// A static of the isolate, as `SyncSuspension` is: the passes of a run
  /// are asked for by the reader and the services, which hold no flag to
  /// hand on.
  static bool awayFromApp = false;

  /// Whether the last pass was refused because it ran [awayFromApp] with no
  /// arm facts stored, or none this build's binding can read.
  bool get awayPassRefused => _awayPassRefused;
  bool _awayPassRefused = false;

  /// The arm facts as this instance last read or wrote them, so a pass
  /// whose facts are what stands costs no write — and, after the first, no
  /// read.
  String? _storedArmFacts;
  bool _armFactsRead = false;

  /// Whether a pass with no app can exist on this install
  /// ([SharedRefreshAvailability.runsCanExist]): a check was ever planned,
  /// or a push address is held. Only there are the arm facts worked out,
  /// read and stored — an account that never paired paid a read per launch,
  /// a write per change and a call to the activity per process for a run
  /// it can never have (review R6).
  ///
  /// The gate opens between two passes — the first check is planned by the
  /// pass that just ended, a push address arrives — and a run must never
  /// find the facts missing for that: whoever opens it calls
  /// [keepArmFactsQuietly] before a trigger can fire.
  @visibleForTesting
  static Future<bool> Function() runsCanExist =
      SharedRefreshAvailability.runsCanExist;

  /// Stores the arm facts now, outside a pass, where a pass with no app
  /// can exist and this isolate has not stored them yet. Swallows every
  /// failure, as [reconcileAllQuietly] does.
  ///
  /// Never in an isolate that runs [awayFromApp]: a run only adopts. Asked
  /// there — a run that plans the install's first check is — it would work
  /// the facts out in an engine with no activity and store that reading
  /// over the app's: every later run then armed under facts nobody chose,
  /// and the app's next open armed everything back.
  static Future<void> keepArmFactsQuietly() async {
    if (awayFromApp) return;
    if (_instance == null && !_hasGateway) return;
    try {
      final scheduler = await getInstance();
      if (scheduler._storedArmFacts != null) return;
      await scheduler._serialize(scheduler._refreshArmContext);
    } catch (e) {
      debugPrint('[AlertScheduler] arm facts not kept: $e');
    }
  }

  /// The app's pass: what the binding reads now, kept with the database
  /// when it differs from what stands. A failed write costs the pass
  /// nothing; the next one compares again.
  Future<String> _refreshArmContext() async {
    var keeps = true;
    try {
      keeps = await runsCanExist();
    } catch (e) {
      debugPrint('[AlertScheduler] runs not known: $e');
    }
    _gateway.keepsArmFacts = keeps;
    final context = await _gateway.refreshArmContext();
    final facts = keeps ? _gateway.armFacts : null;
    if (facts == null) return context;
    try {
      if (!_armFactsRead) {
        _storedArmFacts = await _dao.armFacts();
        _armFactsRead = true;
      }
      if (facts != _storedArmFacts) {
        await _dao.putArmFacts(facts);
        _storedArmFacts = facts;
      }
    } catch (e) {
      debugPrint('[AlertScheduler] arm facts not stored: $e');
    }
    return context;
  }

  /// Whether there is a platform binding to schedule against at all.
  ///
  /// Checked **before** anything opens a database or reads preferences, and
  /// that ordering is the whole point. [reconcileEventById] runs unawaited from
  /// `CalendarBloc`, and many widget suites build that bloc under a
  /// `path_provider` stub without registering a gateway; reaching
  /// `AppDatabase.getInstance()` there would claim the app-wide database
  /// singleton — and create a real file in the test's temp directory — out from
  /// under the in-memory database the test is actually using, before the GetIt
  /// lookup ever got the chance to fail.
  ///
  /// `configureDependencies()` registers the binding before the first frame,
  /// so on device this is always true.
  static bool get _hasGateway => GetIt.I.isRegistered<AlertGateway>();

  /// Whether this device can ring at all ([AlertGateway.canDeliver]), for a
  /// surface that would otherwise confirm an alert here or offer one that
  /// exists only to ring here. Opens no database.
  ///
  /// The live scheduler's own gateway where there is one, so a surface and
  /// the pass can never answer differently. True with no binding registered:
  /// that is a suite that never said otherwise, never a device.
  static bool get deviceCanDeliver {
    final gateway =
        _instance?._gateway ?? (_hasGateway ? GetIt.I<AlertGateway>() : null);
    return gateway?.canDeliver ?? true;
  }

  /// Resolves the singleton, binding it to the active database and the
  /// registered gateway.
  ///
  /// Throws a [StateError] — touching nothing — when no gateway is registered.
  /// Every caller already logs and carries on: alerts are best-effort, and a
  /// build with no binding is a build where they are simply inert.
  static Future<AlertScheduler> getInstance() async {
    if (_instance != null) return _instance!;
    if (!_hasGateway) {
      debugPrint('[AlertScheduler] no AlertGateway registered; alerts inert');
      throw StateError('AlertGateway is not registered');
    }
    final db = await AppDatabase.getInstance();
    final manager = await DatabaseManager.getInstance();
    return _create(
      dao: db.alertRegistrationDao,
      gateway: GetIt.I<AlertGateway>(),
      databaseName: manager.getActiveDatabaseName(),
      clock: DateTime.now,
      horizon: kAlertHorizon,
      sharedRefresh: _registeredSharedRefresh(),
    );
  }

  /// The registered [SharedRefresh] as a pass reports to it, or null in a
  /// build or a suite that binds none. Never awaited: the platform's answer
  /// is no part of the pass, and the chain must not wait on it.
  static SharedRefreshSink? _registeredSharedRefresh() {
    if (!GetIt.I.isRegistered<SharedRefresh>()) return null;
    final refresh = GetIt.I<SharedRefresh>();
    return (need) => unawaited(refresh.afterAlertPass(need));
  }

  /// Binds the singleton to an explicit database, gateway, clock and horizon.
  ///
  /// Never use it in app code — the singleton is what the `DatabaseLifecycle`
  /// reset contract is built on. The clock is a parameter for the same reason
  /// the planner's `now` is: a scheduler that reads the wall clock cannot be
  /// tested against a horizon at all.
  @visibleForTesting
  static AlertScheduler forTesting({
    required AppDatabase db,
    required AlertGateway gateway,
    required String databaseName,
    DateTime Function()? clock,
    AlertHorizon horizon = kAlertHorizon,
    CalendarReportService Function()? reportService,
    SharedRefreshSink? sharedRefresh,
    Duration Function()? sliceClock,
    Future<void> Function()? nextTurn,
  }) {
    return _create(
      dao: db.alertRegistrationDao,
      gateway: gateway,
      databaseName: databaseName,
      clock: clock ?? DateTime.now,
      horizon: horizon,
      reportService: reportService ?? CalendarReportService.new,
      sharedRefresh: sharedRefresh,
      sliceClock: sliceClock,
      nextTurn: nextTurn,
    );
  }

  static AlertScheduler _create({
    required AlertRegistrationDao dao,
    required AlertGateway gateway,
    required String databaseName,
    required DateTime Function() clock,
    required AlertHorizon horizon,
    CalendarReportService Function() reportService = CalendarReportService.new,
    SharedRefreshSink? sharedRefresh,
    Duration Function()? sliceClock,
    Future<void> Function()? nextTurn,
  }) {
    final scheduler = AlertScheduler._();
    scheduler._dao = dao;
    scheduler._gateway = gateway;
    scheduler._databaseName = databaseName;
    scheduler._clock = clock;
    scheduler._horizon = horizon;
    scheduler._reportService = reportService;
    scheduler._sharedRefresh = sharedRefresh;
    scheduler._sliceClock = sliceClock ?? _stopwatch();
    scheduler._nextTurn = nextTurn ?? _eventLoopTurn;
    _instance = scheduler;
    DatabaseLifecycle.registerResetHandler(reset);
    return scheduler;
  }

  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  static Future<void> _eventLoopTurn() => Future<void>.delayed(Duration.zero);

  /// Drops the cached singleton. The registrations themselves belong to the
  /// closed database and go with it; the platform entries stay armed, and the
  /// next database's first reconcile leaves them alone because their payloads
  /// name another database.
  static void reset() {
    _instance = null;
  }

  /// The default [AlertReconciler]: resolves the singleton and reconciles one
  /// event, swallowing every failure.
  ///
  /// Swallowing is deliberate — this runs from `CalendarBloc` handlers that
  /// have already persisted the user's edit, and a platform that refused to
  /// schedule must not turn a saved event into an error. The next launch or
  /// resume reconciles again.
  static Future<void> reconcileEventById(
    String eventId,
    AlertReconcileReason reason,
  ) async {
    // The gateway check comes first and on its own, before `getInstance()` can
    // reach a database — see [_hasGateway]. An existing singleton is honoured
    // even without one, because `forTesting` binds a gateway directly.
    if (_instance == null && !_hasGateway) {
      debugPrint('[AlertScheduler] no AlertGateway; skipped $eventId');
      return;
    }
    try {
      await (await getInstance()).reconcileEvent(eventId, reason);
    } catch (e) {
      debugPrint('[AlertScheduler] reconcileEvent($eventId) failed: $e');
    }
  }

  /// Marks a ringing registration `fired`, swallowing every failure.
  ///
  /// The static twin of [markFired], for the ring wiring in `main.dart`: it
  /// runs before a navigator exists and before anything is on screen, so a
  /// missing gateway or an unopened database must be silent rather than
  /// crash the ring it was called for.
  static Future<void> markFiredById(int osId) async {
    if (_instance == null && !_hasGateway) return;
    try {
      await (await getInstance()).markFired(osId);
    } catch (e) {
      debugPrint('[AlertScheduler] markFired($osId) failed: $e');
    }
  }

  /// Re-derives the whole horizon and makes the platform match it — or, at a
  /// launch or resume when [_nothingCanArm], skips the event store and every
  /// facade: four one-row reads, the platform's pending list, and the moves
  /// the plugin made, acknowledged as the pass would (with no registry row,
  /// each is another database's or stale). Taking them is also what retries
  /// a binding whose start failed, as every pass used to.
  ///
  /// Only those two reasons, the passes nothing provoked. Every other one
  /// follows a write, and some writes hard-delete registry rows while the
  /// platform still holds their entries — an event's delete, "Delete all
  /// events" — so the registry is empty, nothing can arm, and that very pass
  /// is the one whose stray sweep cancels what was left ringing.
  Future<void> reconcileAll(AlertReconcileReason reason) =>
      _serialize(() async {
        final unprovoked =
            reason == AlertReconcileReason.launch ||
            reason == AlertReconcileReason.resumed;
        _awayPassRefused = false;
        if (unprovoked && await _nothingCanArm()) {
          final now = _clock();
          final List<AlertMove> moves;
          try {
            moves = await _gateway.takeMoves();
          } catch (e) {
            // The app's own binding fails as it always did. A run's that
            // did not come up — it could not resign — is no binding to
            // pass with, here as where something can arm: refused, and
            // the run ends as one that cannot arm rather than failed, to
            // be retried with nothing changed.
            if (!awayFromApp) rethrow;
            _awayPassRefused = true;
            debugPrint(
              '[AlertScheduler] reconcile(${reason.name}) refused: away '
              'from the app with a binding that did not start: $e',
            );
            return;
          }
          for (final move in moves) {
            try {
              await _applyMove(move, now);
            } catch (e) {
              debugPrint('[AlertScheduler] move for ${move.osId} failed: $e');
            }
          }
          debugPrint(
            '[AlertScheduler] reconcile(${reason.name}) skipped: '
            'nothing can arm',
          );
          // Nothing armed, so nothing of the partner's can ring: a check
          // this process scheduled earlier is taken off, and nothing else
          // is asked.
          _sharedRefresh?.call(SharedRefreshNeed.none);
          return;
        }
        await _reconcile(reason);
      });

  /// Whether a whole pass would plan nothing and cancel nothing: no live
  /// enabled alert of an event's own or of a category, no enabled digest, no
  /// notifying calendar check, an empty registry with no strays marker, and
  /// no platform entry naming this database.
  ///
  /// Asked before the pass resolves `CalendarEventService`, which loads the
  /// whole event store — at launch and resume the biggest read there is, and
  /// for a calendar with no alerts one that buys nothing (scalability
  /// record §5.6, S15). The registry counts because an armed entry outlives
  /// its alert: the last one disabled still leaves an entry to cancel, so any
  /// row, whatever its state, runs the pass, whose sweep empties the registry
  /// once its history is a week old. The marker a hard delete of registry
  /// rows leaves counts the same way until a pass completes: a process death
  /// between "Delete all events" and its pass must not let the next launch
  /// skip the stray sweep that cancels what was armed for those events. Read
  /// from the tables, never the facades, which nothing may have loaded yet
  /// at launch; the registry first, since a calendar with alerts almost
  /// always holds rows.
  ///
  /// The platform last, only when every table says nothing can arm: no row
  /// and no marker describe an entry a database recreated under an old name
  /// inherits ("Delete all data", a delete and a create, an import onto a
  /// deleted name), a ring's entry a delete skipped while it rang and a
  /// native Snooze kept, or a `fired` row the sweep dropped — and the stray
  /// sweep is the only thing that cancels them. A binding that cannot list
  /// its entries has the marker alone. A read that throws runs the pass; a
  /// listing the gateway swallowed reads as empty, as it would for the full
  /// pass, which would then cancel nothing either. Only
  /// [reconcileAll] asks: one event's change always plans in full, for the
  /// horizon's global `total` cap.
  Future<bool> _nothingCanArm() async {
    final db = _dao.attachedDatabase;
    try {
      if (await _dao.mayHoldEntries()) return false;
      if (await db.eventAlertDao.hasEnabled()) return false;
      if (await db.categoryAlertDao.hasEnabled()) return false;
      if (await db.eventDigestDao.hasEnabled()) return false;
      if (await db.calendarCheckDao.hasNotifying()) return false;
      if (!_gateway.tracksPending) return true;
      final entries = await _gateway.pendingEntries();
      return !entries.any((entry) => entry.payload.database == _databaseName);
    } catch (e) {
      debugPrint('[AlertScheduler] nothing-can-arm check failed: $e');
      return false;
    }
  }

  /// Whether an enabled report digest folds attendance into its words. Read
  /// from the [EventDigests] facade, so its owner must have loaded it; one
  /// half of [reportDigestOrCheckNotifies].
  static bool get reportDigestEnabled =>
      EventDigests.all.any((d) => d.enabled && d.cadence.isReport);

  /// The one rule for when a write that arms nothing — a presence mark, a
  /// category's profile — still needs a pass: an enabled report digest folds
  /// it into its words ([reportDigestEnabled]), or a calendar check notifies
  /// and its verdict is judged from it (record §4.11). The pass resolves the
  /// presence facade only then, a local mark or profile asks for a pass only
  /// then, and so does a pulled mark or profile.
  ///
  /// Read from the [EventDigests] and [CalendarChecks] facades. The calendar
  /// loads the digests'; the checks' is loaded by every pass, and while a
  /// check notifies the launch pass is never skipped ([_nothingCanArm]), so
  /// it is published from the app's first pass on.
  static bool get reportDigestOrCheckNotifies =>
      reportDigestEnabled || CalendarChecks.anyNotifying;

  /// [reconcileAll] for a settings row that holds no scheduler, swallowing
  /// every failure — the [reconcileEventById] rule, gateway check and all.
  ///
  /// What an alert *option* needs after it is written: nothing about any event
  /// changed, so nothing dispatches, but the arm signature of every standing
  /// alarm may have. The pass re-arms exactly the entries whose signature moved
  /// and leaves the rest on their fast path.
  static Future<void> reconcileAllQuietly(AlertReconcileReason reason) async {
    if (_instance == null && !_hasGateway) return;
    try {
      await (await getInstance()).reconcileAll(reason);
    } catch (e) {
      debugPrint('[AlertScheduler] reconcileAll(${reason.name}) failed: $e');
    }
  }

  /// The same pass, provoked by one event.
  ///
  /// **Also a full re-plan**, and it has to be: the horizon's `total` cap is
  /// global, so adding an alert to one event can push another event's fire out
  /// of the window and dropping one can pull a later fire in. A plan restricted
  /// to a single event could not be diffed against a registry that holds the
  /// truncated global list. [eventId] is carried for the log and as the
  /// guarantee a caller actually wants: an event that no longer exists has no
  /// plan entries, so this is what cancels its leftovers.
  Future<void> reconcileEvent(String eventId, AlertReconcileReason reason) =>
      _serialize(() => _reconcile(reason, eventId: eventId));

  /// Stops a ringing alert, then re-arms the event so the next occurrence is
  /// registered.
  ///
  /// The re-plan runs as its own turn on the chain rather than inside this
  /// one: nesting [_serialize] would wait on a tail this very call owns.
  Future<void> stop(int osId) async {
    final eventId = await _serialize(() => _stop(osId));
    if (eventId == null) return;
    await reconcileEvent(eventId, AlertReconcileReason.ringHandled);
  }

  /// Re-arms one alert `snoozeMinutes` from now as a registration of its own
  /// (`kind = snooze`, **A8**).
  ///
  /// Its own row is the entire point: every `scheduled` entry is re-derived
  /// from the plan on each pass, so a snooze folded into one would be wiped by
  /// the next unrelated edit. The diff skips `snooze` rows outright.
  ///
  /// [payload] is what the alarm page rang under, and it is what makes Snooze
  /// work for a ring this database has **no registration for** — above all an
  /// alarm belonging to another database (A9), whose row lives in a file that
  /// is not open. Without it such a ring could be neither snoozed nor, since
  /// the page closes either way, silenced.
  Future<void> snooze(int osId, {AlertPayload? payload}) =>
      _serialize(() => _snooze(osId, payload));

  /// Drops a snooze the user changed their mind about.
  Future<void> cancelSnooze(int osId) => _serialize(() async {
    await _gateway.cancel(osId);
    await _dao.markState(osId, AlertRegistrationState.cancelled.name);
  });

  /// Records that a registration is ringing **right now**.
  ///
  /// Called the moment `Alarm.ringing` emits, before the alarm page is pushed
  /// and before anything else touches the row, and it goes through the same
  /// serialized chain as every other write so it cannot interleave with a
  /// reconcile. That ordering is the whole point: [_settlePastFires] leaves a
  /// row under [kLateFireGrace] late exactly as it found it — *in flight* —
  /// and the ring handler is the only thing allowed to settle one. Without
  /// this the row stays `pending` until it ages past the grace window and is
  /// then reported as Missed, for a ring the user actually heard.
  Future<void> markFired(int osId) => _serialize(() async {
    await _dao.markState(osId, AlertRegistrationState.fired.name);
  });

  /// Settles a ring that ended **outside the app** — Stop on the platform's
  /// own notification ([answered]), or the Silence-after timeout (not).
  ///
  /// The platform has already stopped it, so there is nothing to silence; what
  /// is owed is everything the alarm page's Stop would have done after that.
  /// The row is marked `stopped` rather than left `fired`, an unanswered ring
  /// earns the quiet Missed notice — it rang for the whole Silence-after
  /// window with nobody there — and the event is re-planned so a recurring
  /// alarm gets its next occurrence. A ring of another database has no row
  /// here and nothing to re-plan; only the notice applies to it.
  Future<void> settleEndedRing(
    AlertPayload payload, {
    required bool answered,
  }) async {
    final ours = payload.database == _databaseName;
    await _serialize(() async {
      // The platform ended the ring, but a backend may still list the entry —
      // and the re-plan below would read a listed entry nobody planned as a
      // stray, cancel it, and overwrite the state this is about to record.
      await _gateway.cancel(payload.osId);
      if (ours) {
        await _dao.markState(
          payload.osId,
          answered
              ? AlertRegistrationState.stopped.name
              : AlertRegistrationState.missed.name,
        );
      }
      if (!answered && !payload.isTest) await _gateway.showMissed(payload);
    });
    if (!ours || payload.isTest) return;
    if (answered) {
      await cancelSnoozeForAlert(
        payload.alertId,
        payload.eventId,
        payload.dayUtc,
      );
    }
    await reconcileEvent(payload.eventId, AlertReconcileReason.ringHandled);
  }

  /// [settleEndedRing] for the ring wiring in `main.dart`, swallowing every
  /// failure — the [markFiredById] rule.
  static Future<void> settleEndedRingByPayload(
    AlertPayload payload, {
    required bool answered,
  }) async {
    if (_instance == null && !_hasGateway) return;
    try {
      await (await getInstance()).settleEndedRing(payload, answered: answered);
    } catch (e) {
      debugPrint(
        '[AlertScheduler] settleEndedRing(${payload.osId}) failed: $e',
      );
    }
  }

  /// Cancels a standing snooze of the same alert on the same occurrence day.
  ///
  /// **Deliberately not part of [stop].** `stop` is about one platform entry;
  /// this is about the user's intent, and the two differ in exactly one case:
  /// an alert snoozed at 07:00 and then stopped at its 07:10 ring would leave
  /// the 07:20 snooze armed to ring a third time for a session already
  /// acknowledged. The alarm page's Stop calls both; a reconcile calls
  /// neither, because a snooze is never the plan's to cancel.
  ///
  /// Matched on [eventId] too (**v42**): a category alert's one id is shared
  /// by every event in the category, and Stop on one event's ring must leave
  /// another event's snooze of the same alert standing.
  Future<void> cancelSnoozeForAlert(
    String alertId,
    String eventId,
    DateTime dayUtc,
  ) {
    return _serialize(() async {
      final dayMs = DateTime.utc(
        dayUtc.year,
        dayUtc.month,
        dayUtc.day,
      ).millisecondsSinceEpoch;
      for (final row in await _dao.pending()) {
        if (row.alertId != alertId) continue;
        if (row.eventId != eventId) continue;
        if (row.day != dayMs) continue;
        if (AlertKind.fromName(row.kind) != AlertKind.snooze) continue;
        await _gateway.cancel(row.osId);
        await _dao.markState(row.osId, AlertRegistrationState.cancelled.name);
      }
    });
  }

  /// When each of [eventId]'s alerts is next due, as the registry holds it.
  ///
  /// A read, so it deliberately does **not** join the serialized write chain:
  /// the detail sheet asks once while it is opening, and queueing behind a
  /// reconcile would make a sheet wait on a platform round trip to draw a line
  /// of text. A row the OS has since forgotten is answered by the next
  /// reconcile, not here — this reports what the app believes is armed.
  ///
  /// Keyed by alert id and filtered to the future: a row still `pending` with
  /// a fire instant in the past is one the ring handler has not settled yet,
  /// and calling that "next" would be a lie on the one surface that names a
  /// time.
  ///
  /// A device that cannot deliver answers from the plan ([_undeliveredPlan]).
  Future<Map<String, DateTime>> nextFiresForEvent(String eventId) async {
    final now = _clock();
    final next = <String, DateTime>{};
    if (!_gateway.canDeliver) {
      for (final fire in await _undeliveredFires()) {
        // Soonest first, so an alert's first fire is its next one.
        if (fire.event.id == eventId) {
          next.putIfAbsent(fire.alert.id, () => fire.fireAt);
        }
      }
      return next;
    }
    for (final row in await _dao.forEvent(eventId)) {
      if (AlertRegistrationState.fromName(row.state) !=
          AlertRegistrationState.pending) {
        continue;
      }
      final fireAt = DateTime.fromMillisecondsSinceEpoch(row.fireAt);
      if (!fireAt.isAfter(now)) continue;
      final current = next[row.alertId];
      if (current == null || fireAt.isBefore(current)) {
        next[row.alertId] = fireAt;
      }
    }
    return next;
  }

  /// [nextFiresForEvent] for a surface that holds no scheduler, swallowing
  /// every failure into an empty map.
  ///
  /// Swallowing is the point: in a widget test and in any build without a
  /// gateway there is no scheduler to ask, and a detail sheet that threw
  /// rather than simply omitting "Next …" would be a crash in service of a
  /// subtitle.
  static Future<Map<String, DateTime>> nextFiresForEventById(
    String eventId,
  ) async {
    try {
      return await (await getInstance()).nextFiresForEvent(eventId);
    } catch (e) {
      debugPrint('[AlertScheduler] next fires for $eventId failed: $e');
      return const {};
    }
  }

  /// Which of [eventIds] an alert is still ahead for: what a confirmation and
  /// a leave notice both say by.
  ///
  /// On a device that delivers, the registry of [db]
  /// ([AlertRegistrationDao.armedEventIds]). One that cannot registers
  /// nothing, yet the alert it is about to take away rings on the user's
  /// phone, so there it is the plan ([_undeliveredPlan]) — over the event
  /// cache, which still holds an event whose row has just gone.
  static Future<Set<String>> eventsWithAlertAhead(
    AppDatabase db,
    Set<String> eventIds,
  ) async {
    if (deviceCanDeliver) {
      return db.alertRegistrationDao.armedEventIds(eventIds, DateTime.now());
    }
    if (eventIds.isEmpty) return const {};
    return {
      for (final fire in await (await getInstance())._undeliveredFires())
        if (eventIds.contains(fire.event.id)) fire.event.id,
    };
  }

  /// What a plan made outside a pass reads, its facades resolved first; null
  /// when the calendar or the settings cannot be read.
  static Future<_PlanSources?> _readPlanSources() async {
    await _resolveQuietly(EventSkipService.getInstance(), 'skips');
    await _resolveQuietly(PublicHolidayService.getInstance(), 'holidays');
    await _resolveQuietly(EventAlertService.getInstance(), 'alerts');
    // An inherited alert is found through the event's resolved category.
    await _resolveQuietly(CategoryService.getInstance(), 'categories');
    try {
      final eventService = await CalendarEventService.getInstance();
      final settingsService = await SettingsService.getInstance();
      return (
        settings: await settingsService.getAlertSettings(),
        shareAlerts: await settingsService.getShareAlerts(),
        events: eventService.events,
      );
    } catch (e) {
      debugPrint('[AlertScheduler] plan setup failed: $e');
      return null;
    }
  }

  /// The fires a pass would have armed, were this device able to deliver
  /// them — the same alerts under the same horizon, soonest first. The one
  /// answer there to everything a delivering device reads off its registry.
  List<PlannedFire> _undeliveredPlan(_PlanSources sources, DateTime now) {
    final alertsByEvent = <String, List<EventAlert>>{};
    for (final event in sources.events) {
      final inherit = sources.shareAlerts.inheritsOn(event);
      if (inherit == null) continue;
      final alerts = EventAlerts.effectiveFor(event, inherit: inherit);
      if (alerts.isNotEmpty) alertsByEvent[event.id] = alerts;
    }
    return AlertPlanner.plan(
      events: sources.events,
      alertsByEvent: alertsByEvent,
      defaults: sources.settings,
      horizon: _horizon,
      now: now,
    );
  }

  Future<List<PlannedFire>> _undeliveredFires() async {
    final sources = await _readPlanSources();
    return sources == null ? const [] : _undeliveredPlan(sources, _clock());
  }

  /// Everything the Alerts hub lists (§5.6), soonest first.
  ///
  /// Two sources, because the hub answers two questions. What **will** the
  /// phone do: every `pending` registration with a fire instant still ahead —
  /// the registry, not a fresh plan, so a fire the `total` cap pushed out of
  /// the horizon is not promised here. And what **could** it do: each disabled
  /// alert's next occurrence, planned on the spot with the switch imagined on,
  /// because a registry-only list would make the hub's own switch a one-way
  /// door — the row would vanish with the registration and take the way back
  /// with it. An event opted out of its category's alerts (**v42**) is that
  /// case too: their enabled rows are imagined the same way, under the
  /// event's switch.
  ///
  /// A device that cannot deliver registers nothing, so there the first
  /// answer is the plan a pass would have armed: what rings on the phone is
  /// still listed and switched here (P11).
  ///
  /// A read outside the serialized chain, for [nextFiresForEvent]'s reason. A
  /// test ring is left out: it has no event to show and nothing to toggle.
  Future<List<AlertHubEntry>> hubEntries() async {
    final sources = await _readPlanSources();
    if (sources == null) return const [];

    final now = _clock();
    final (:events, :settings, :shareAlerts) = sources;
    final eventsById = {for (final event in events) event.id: event};
    final entries = <AlertHubEntry>[];
    final partnerName = await _hubPartnerName(events);

    final canDeliver = _gateway.canDeliver;
    final registered = canDeliver
        ? await _dao.pending()
        : const <AlertRegistrationRow>[];
    for (final row in registered) {
      // Listed through [digestEntries] instead: a digest has no event.
      if (AlertKind.fromName(row.kind) == AlertKind.digest) continue;
      final fireAt = DateTime.fromMillisecondsSinceEpoch(row.fireAt);
      if (!fireAt.isAfter(now)) continue;
      final event = eventsById[row.eventId];
      if (event == null) continue;
      final alert = _alertOf(row.eventId, row.alertId, event: event);
      if (alert == null) continue;
      // The pass's predicate on a partner's event: a row armed before the
      // setting moved is cancelled by the next reconcile and is no row here
      // meanwhile, so the hub never lists what will not ring.
      if (event.fromPartner) {
        final inherit = shareAlerts.inheritsOn(event);
        if (inherit == null || (alert.categoryId != null && !inherit)) {
          continue;
        }
      }
      final day = DateTime.fromMillisecondsSinceEpoch(row.day, isUtc: true);
      final snoozed = AlertKind.fromName(row.kind) == AlertKind.snooze;
      // Switched off a moment ago, and the reconcile that cancels this row has
      // not landed yet: the imagined entry below already speaks for it.
      if (!alert.enabled && !snoozed) continue;
      entries.add(
        AlertHubEntry(
          event: event,
          alert: alert,
          day: day,
          fireAt: fireAt,
          originalFireAt: snoozed
              ? AlertPlanner.fireInstant(
                  event: event,
                  alert: alert,
                  day: day,
                  defaults: settings,
                )
              : null,
          snoozeOsId: snoozed ? row.osId : null,
          partnerName: event.fromPartner ? partnerName : null,
        ),
      );
    }

    // Keyed by event and alert: an inherited alert's one id is shared by
    // every event in its category.
    final disabled = <String, EventAlert>{};
    final imagined = <String, List<EventAlert>>{};
    for (final event in events) {
      // The pass's predicate: what cannot arm is no row to switch on here.
      final inherit = shareAlerts.inheritsOn(event);
      if (inherit == null) continue;
      for (final alert in EventAlerts.effectiveFor(event, inherit: inherit)) {
        if (alert.enabled) continue;
        // A category alert paused in the category editor (D5) has no switch
        // here: the row's switch is the event's opt-out, and it would read
        // "on" for an alert that cannot fire.
        if (alert.categoryId != null) continue;
        disabled['${event.id}|${alert.id}'] = alert;
        (imagined[event.id] ??= <EventAlert>[]).add(
          alert.copyWith(enabled: true),
        );
      }
      // An event opted out of its category's alerts keeps their rows with
      // the switch off — the event's flag — or switching one off in the hub
      // would be a one-way door. A partner's event has no such switch here:
      // the one it carries is the partner's.
      if (event.fromPartner || event.categoryAlerts) continue;
      for (final alert in EventAlerts.inheritedFor(event, ignoreOptOut: true)) {
        if (!alert.enabled) continue;
        disabled['${event.id}|${alert.id}'] = alert;
        (imagined[event.id] ??= <EventAlert>[]).add(alert);
      }
    }
    if (!canDeliver) {
      for (final fire in _undeliveredPlan(sources, now)) {
        entries.add(
          AlertHubEntry(
            event: fire.event,
            alert: fire.alert,
            day: fire.day,
            fireAt: fire.fireAt,
            partnerName: fire.event.fromPartner ? partnerName : null,
          ),
        );
      }
    }
    if (imagined.isNotEmpty) {
      final plan = AlertPlanner.plan(
        events: events,
        alertsByEvent: imagined,
        defaults: settings,
        horizon: AlertHorizon(
          perAlert: 1,
          days: _horizon.days,
          total: _horizon.total,
        ),
        now: now,
      );
      for (final fire in plan) {
        entries.add(
          AlertHubEntry(
            event: fire.event,
            alert: disabled['${fire.event.id}|${fire.alert.id}']!,
            day: fire.day,
            fireAt: fire.fireAt,
            partnerName: fire.event.fromPartner ? partnerName : null,
          ),
        );
      }
    }

    entries.sort((a, b) {
      final byInstant = a.fireAt.compareTo(b.fireAt);
      if (byInstant != 0) return byInstant;
      final byEvent = a.event.id.compareTo(b.event.id);
      if (byEvent != 0) return byEvent;
      return a.alert.id.compareTo(b.alert.id);
    });
    return entries;
  }

  /// The name a partner's rows in the hub say "From {name}" by, read only
  /// when one of [events] is a partner's; a failed read leaves the stand-in.
  /// Never the pass's [_partnerName]: the hub reads outside the chain that
  /// writes it.
  static Future<String?> _hubPartnerName(Iterable<CalendarEvent> events) async {
    if (!events.any((event) => event.fromPartner)) return null;
    try {
      final settings = await SettingsService.getInstance();
      return (await settings.getPairingSettings()).partnerName;
    } catch (e, st) {
      debugPrint('[AlertScheduler] hub partner name failed: $e\n$st');
      return null;
    }
  }

  /// [hubEntries] for a page that holds no scheduler, swallowing every failure
  /// into an empty list — the [nextFiresForEventById] rule.
  static Future<List<AlertHubEntry>> hubEntriesOrEmpty() async {
    if (_instance == null && !_hasGateway) return const [];
    try {
      return await (await getInstance()).hubEntries();
    } catch (e) {
      debugPrint('[AlertScheduler] hub entries failed: $e');
      return const [];
    }
  }

  /// Every digest's next fires as the hub lists them, soonest first.
  ///
  /// The enabled digests are planned exactly as the pass plans them — the
  /// same subset under the same cap, so a row never promises a fire that is
  /// not armed. A disabled digest is then imagined on, the way [hubEntries]
  /// plans a disabled alert, so its row still says what it would do; those
  /// are not counted against [DigestHorizon.maxDigests]. A span with nothing
  /// to list is left out, as it is from the plan.
  ///
  /// A read outside the serialized chain, for [nextFiresForEvent]'s reason.
  Future<List<DigestHubEntry>> digestEntries() async {
    await _resolveQuietly(EventSkipService.getInstance(), 'skips');
    await _resolveQuietly(PublicHolidayService.getInstance(), 'holidays');
    await _resolveQuietly(EventDigestService.getInstance(), 'digests');
    // An allowlist decides by the catalogue: with none published, every
    // partner's event would sit on their side of `*mine` and `*partner`.
    await _resolveQuietly(CategoryService.getInstance(), 'categories');
    final CalendarEventService eventService;
    try {
      eventService = await CalendarEventService.getInstance();
    } catch (e) {
      debugPrint('[AlertScheduler] digest entries setup failed: $e');
      return const [];
    }
    // The pass's week start, so a report row names the span that is armed.
    var weekStart = CalendarWeekStart.monday;
    try {
      weekStart = await (await SettingsService.getInstance())
          .getCalendarWeekStart();
    } catch (e) {
      debugPrint('[AlertScheduler] digest entries week start failed: $e');
    }
    // The pass's reach over a partner's events (D20), so a row counts what
    // is armed; unreadable, the shipped value, which lists none of them.
    var includePartner = false;
    try {
      includePartner =
          await (await SettingsService.getInstance()).getShareAlerts() ==
          ShareAlerts.category;
    } catch (e) {
      debugPrint('[AlertScheduler] digest entries share alerts failed: $e');
    }
    final digests = EventDigests.all;
    final events = eventService.events;
    final now = _clock();
    final armed = DigestPlanner.plan(
      digests: digests,
      events: events,
      horizon: kDigestHorizon,
      now: now,
      weekStart: weekStart,
      includePartner: includePartner,
    );
    final disabled = [
      for (final digest in digests)
        if (!digest.enabled) digest,
    ];
    final imagined = disabled.isEmpty
        ? const <PlannedDigest>[]
        : DigestPlanner.plan(
            digests: [
              for (final digest in disabled) digest.copyWith(enabled: true),
            ],
            events: events,
            horizon: DigestHorizon(
              perDigest: kDigestHorizon.perDigest,
              maxDigests: disabled.length,
            ),
            now: now,
            weekStart: weekStart,
            includePartner: includePartner,
          );
    final disabledById = {for (final digest in disabled) digest.id: digest};
    final entries = [
      for (final fire in [...armed, ...imagined])
        DigestHubEntry(
          digest: disabledById[fire.digest.id] ?? fire.digest,
          fireAt: fire.fireAt,
          spanStart: fire.spanStart,
          spanEnd: fire.spanEnd,
          count: fire.entries.length,
        ),
    ];
    entries.sort((a, b) {
      final byInstant = a.fireAt.compareTo(b.fireAt);
      if (byInstant != 0) return byInstant;
      return a.digest.id.compareTo(b.digest.id);
    });
    return entries;
  }

  /// [digestEntries] for a page that holds no scheduler, swallowing every
  /// failure into an empty list — the [hubEntriesOrEmpty] rule.
  static Future<List<DigestHubEntry>> digestEntriesOrEmpty() async {
    if (_instance == null && !_hasGateway) return const [];
    try {
      return await (await getInstance()).digestEntries();
    } catch (e) {
      debugPrint('[AlertScheduler] digest entries failed: $e');
      return const [];
    }
  }

  /// The hub's *Recent* section (OS-4, **B7**): every registration that
  /// settled inside [kAlertRegistrationRetention], newest first, with what
  /// became of it — `rang`, `stopped`, `snoozed` or `missed`. Cancelled rows
  /// are left out (the plan changing is not history), and so is the settings
  /// page's test ring. A digest's delivery is listed with its digest.
  ///
  /// One query and no per-row lookups: events and alerts are resolved from
  /// the in-memory facades, and a row whose event is gone is kept with
  /// nothing attached — the registration is the phone's own record of a ring,
  /// whether or not the event outlived it. A read outside the chain, for
  /// [nextFiresForEvent]'s reason.
  Future<List<AlertHistoryEntry>> recentEntries() async {
    await _resolveQuietly(EventAlertService.getInstance(), 'alerts');
    await _resolveQuietly(CategoryService.getInstance(), 'categories');
    await _resolveQuietly(EventDigestService.getInstance(), 'digests');
    final now = _clock();
    final CalendarEventService eventService;
    try {
      eventService = await CalendarEventService.getInstance();
    } catch (e) {
      debugPrint('[AlertScheduler] recent setup failed: $e');
      return const [];
    }
    final eventsById = {
      for (final event in eventService.events) event.id: event,
    };
    final partnerName = await _hubPartnerName(eventService.events);
    final rows = await _dao.recent(
      since: now.subtract(kAlertRegistrationRetention),
    );
    final entries = <AlertHistoryEntry>[];
    for (final row in rows) {
      if (row.eventId == AlertPayload.testEventId) continue;
      // A digest's delivery (D16): `fired` the moment its instant passed,
      // since the platform posts it whether or not the app runs — so no
      // grace to wait out, and never missed. Its registration names the
      // digest, not an event; a deleted digest's row is left out, having
      // nothing left to name — and so is a calendar check's notice, whose
      // id no digest carries (U: no rows in the hub).
      if (AlertKind.fromName(row.kind) == AlertKind.digest) {
        final digest = EventDigests.byId(row.alertId);
        if (digest == null) continue;
        entries.add(
          AlertHistoryEntry(
            event: null,
            alert: null,
            digest: digest,
            day: DateTime.fromMillisecondsSinceEpoch(row.day, isUtc: true),
            fireAt: DateTime.fromMillisecondsSinceEpoch(row.fireAt),
            settledAt: row.updatedAt,
            outcome: AlertOutcome.delivered,
          ),
        );
        continue;
      }
      // A `fired` row inside the grace window is a ring in progress — the
      // ring handler marked it a moment ago — not history yet.
      if (AlertRegistrationState.fromName(row.state) ==
              AlertRegistrationState.fired &&
          now.difference(DateTime.fromMillisecondsSinceEpoch(row.fireAt)) <
              kLateFireGrace) {
        continue;
      }
      final event = eventsById[row.eventId];
      final alert = event == null
          ? null
          : _alertOf(row.eventId, row.alertId, event: event);
      entries.add(
        AlertHistoryEntry(
          event: event,
          alert: alert,
          day: DateTime.fromMillisecondsSinceEpoch(row.day, isUtc: true),
          fireAt: DateTime.fromMillisecondsSinceEpoch(row.fireAt),
          settledAt: row.updatedAt,
          outcome: _outcomeOf(row, alert),
          partnerName: event != null && event.fromPartner ? partnerName : null,
        ),
      );
    }
    return entries;
  }

  /// What a settled row says happened. A `missed` verdict wins over the
  /// row's kind — a snooze nobody answered was missed, and saying so is the
  /// point of the section; otherwise a snooze row reads as snoozed, a
  /// `stopped` row as stopped, and a `fired` one as rang — or, for a
  /// reminder, as delivered: a notification does not ring, and the
  /// delivery-evidence band marks its row `fired` all the same.
  static AlertOutcome _outcomeOf(AlertRegistrationRow row, EventAlert? alert) {
    final state = AlertRegistrationState.fromName(row.state);
    if (state == AlertRegistrationState.missed) return AlertOutcome.missed;
    if (AlertKind.fromName(row.kind) == AlertKind.snooze) {
      return AlertOutcome.snoozed;
    }
    if (state == AlertRegistrationState.stopped) return AlertOutcome.stopped;
    return alert?.mode == AlertMode.notify
        ? AlertOutcome.delivered
        : AlertOutcome.rang;
  }

  /// [recentEntries] for a page that holds no scheduler, swallowing every
  /// failure into an empty list.
  static Future<List<AlertHistoryEntry>> recentEntriesOrEmpty() async {
    if (_instance == null && !_hasGateway) return const [];
    try {
      return await (await getInstance()).recentEntries();
    } catch (e) {
      debugPrint('[AlertScheduler] recent entries failed: $e');
      return const [];
    }
  }

  /// [cancelSnooze] for the same page, swallowing every failure.
  static Future<void> cancelSnoozeById(int osId) async {
    if (_instance == null && !_hasGateway) return;
    try {
      await (await getInstance()).cancelSnooze(osId);
    } catch (e) {
      debugPrint('[AlertScheduler] cancelSnooze($osId) failed: $e');
    }
  }

  /// Arms the settings page's `Test alarm in 10 s` (§5.7).
  ///
  /// Registered like anything else so it can be stopped, swept and — after a
  /// process kill — found again, but recorded as `kind = snooze`, because the
  /// diff owns only what the planner produced and a `scheduled` row it cannot
  /// re-derive would be cancelled by the very next reconcile. The payload
  /// carries [AlertPayload.testEventId], which is what the alarm page titles
  /// itself from and what keeps the Missed path from resolving an event that
  /// was never there.
  ///
  /// Returns the os id it was armed under, or null when the platform refused
  /// or this device cannot deliver at all.
  Future<int?> scheduleTestAlarm({
    required String title,
    required Duration delay,
  }) {
    return _serialize(() async {
      if (!_gateway.canDeliver) return null;
      final AlertSettings settings;
      try {
        settings = await (await SettingsService.getInstance())
            .getAlertSettings();
      } catch (e) {
        debugPrint('[AlertScheduler] test alarm setup failed: $e');
        return null;
      }
      final now = _clock();
      final fireAt = now.add(delay);
      final day = DateTime.utc(fireAt.year, fireAt.month, fireAt.day);
      final event = _testEvent(day, title: title);
      // A fresh alert id per arming, so two test alarms on the same day do not
      // land on the same os id. They would otherwise: the seed is a hash of
      // (database, alert, day, kind), which is exactly the determinism a real
      // alert wants and exactly what an ad-hoc ring must not have — the second
      // one is then swallowed by every dedupe between the platform and the
      // navigation queue, and rings with no page.
      final alert = _testAlert(
        '${AlertPayload.testEventId}:${fireAt.millisecondsSinceEpoch}',
      );
      final fire = PlannedFire(
        event: event,
        alert: alert,
        day: day,
        fireAt: fireAt,
        kind: AlertKind.snooze,
        // A test ring proves what a real one will do, so it proves the sound
        // too: the alert carries none, so this is the settings value.
        sound: AlertSound.resolve(alert: alert.sound, setting: settings.sound),
      );
      final armContext = await _gateway.refreshArmContext();
      final osId = resolveAlertOsId(
        seed: alertOsIdSeed(
          database: _databaseName,
          alertId: alert.id,
          dayUtc: day,
          kind: AlertKind.snooze,
        ),
        isTaken: (_) => false,
      );
      final payload = _payloadFor(fire, osId, settings.snoozeMinutes);
      if (!await _gateway.schedule(fire, payload)) return null;
      await _dao.put(
        AlertRegistrationsCompanion(
          osId: Value(osId),
          alertId: Value(alert.id),
          eventId: Value(event.id),
          day: Value(day.millisecondsSinceEpoch),
          fireAt: Value(fireAt.millisecondsSinceEpoch),
          kind: Value(AlertKind.snooze.name),
          state: Value(AlertRegistrationState.pending.name),
          backend: Value(
            alertArmSignature(
              context: armContext,
              fire: fire,
              snoozeMinutes: settings.snoozeMinutes,
              noticeLeadMinutes: settings.noticeLeadMinutes,
              silenceAfterMinutes: settings.silenceAfterMinutes,
              partnerName: payload.partnerName,
            ),
          ),
          createdAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      return osId;
    });
  }

  /// The event a test ring stands in for.
  ///
  /// [title] is empty everywhere but the arming call, because every surface
  /// that draws a test alarm titles it from `AlertPayload.isTest` and its own
  /// localizations rather than from the payload's text.
  static CalendarEvent _testEvent(DateTime dayUtc, {String title = ''}) {
    return CalendarEvent(
      id: AlertPayload.testEventId,
      title: title,
      categoryId: CalendarCategories.fallback.id,
      startDate: dayUtc,
      rule: const OneTimeRecurrence(),
    );
  }

  static EventAlert _testAlert(String alertId) => EventAlert(
    id: alertId,
    eventId: AlertPayload.testEventId,
    mode: AlertMode.ring,
  );

  // ── The pass ─────────────────────────────────────────────────────────

  /// Awaits one service's construction, logging rather than rethrowing — the
  /// `CalendarBloc._resolveQuietly` rule, so a single unavailable facade
  /// degrades the plan instead of cancelling the reconcile outright.
  static Future<void> _resolveQuietly(
    Future<Object?> init,
    String label,
  ) async {
    try {
      await init;
    } catch (e) {
      debugPrint('[AlertScheduler] $label unavailable: $e');
    }
  }

  Future<void> _reconcile(
    AlertReconcileReason reason, {
    String? eventId,
  }) async {
    final now = _clock();
    if (!_gateway.canDeliver) {
      await _retireRegistrations(now);
      // An event a partner takes back is gone from its table by the time its
      // leave notice asks what was ahead on it ([eventsWithAlertAhead]): the
      // caches loaded here still know, as a delivering device's registry does.
      if (await _dao.attachedDatabase.sharedRowDao.owner() != null) {
        await _readPlanSources();
      }
      debugPrint(
        '[AlertScheduler] reconcile(${reason.name}'
        '${eventId == null ? '' : ', $eventId'}) '
        'backend=${_gateway.backendName}: this device delivers nothing',
      );
      return;
    }

    // Before anything is read or written: a pass with no app and nothing to
    // arm under is no pass.
    String? adopted;
    _awayPassRefused = false;
    if (awayFromApp) {
      final stored = await _dao.armFacts();
      adopted = stored == null ? null : await _gateway.adoptArmFacts(stored);
      if (adopted == null) {
        _awayPassRefused = true;
        debugPrint(
          '[AlertScheduler] reconcile(${reason.name}) refused: away from '
          'the app with no arm facts ${stored == null ? 'stored' : 'readable'}',
        );
        return;
      }
    }

    // Every facade the plan reads has to be configured before it is read — an
    // unconfigured read is silent, and here "silent" means a cancelled
    // occurrence ringing or a workdays event planning straight through a
    // public holiday. All of them resolve through `getInstance()`, never GetIt,
    // so a database switch cannot hand back one bound to a closed database.
    //
    // Resolved one at a time, each quietly, for the reason `CalendarBloc`
    // gives: one unavailable service must not silence the whole pass. The two
    // the plan cannot be built without are awaited separately below.
    await _resolveQuietly(EventSkipService.getInstance(), 'skips');
    await _resolveQuietly(PublicHolidayService.getInstance(), 'holidays');
    await _resolveQuietly(EventAlertService.getInstance(), 'alerts');
    // The two the payload draws from (OS-4): a day's description comes
    // through `OccurrenceDescriptions`, and the colour and icon a
    // notification carries resolve through `CalendarCategories` — both
    // silent when unconfigured, which on the launch path they would be.
    await _resolveQuietly(EventOccurrenceService.getInstance(), 'occurrences');
    await _resolveQuietly(CategoryService.getInstance(), 'categories');
    // The digests' own facade: a pass after a cold start runs before any
    // calendar page has loaded it.
    await _resolveQuietly(EventDigestService.getInstance(), 'digests');
    // The checks' own facade, for the same reason: a notifying check's
    // notices are planned from it (record §4.11).
    await _resolveQuietly(CalendarCheckService.getInstance(), 'checks');
    // A report digest's words and a check's verdict count attendance through
    // the presence facade and an event's minutes through its category's
    // profile, which nothing else here reads — resolved only when one would
    // fold or judge. Only the calendar page, the backup and the category
    // editor load the profiles otherwise: a pass before any of them, and
    // every pass away from the app, would read every category unprofiled and
    // say a verdict the check's page does not show.
    if (reportDigestOrCheckNotifies) {
      await _resolveQuietly(EventPresenceService.getInstance(), 'presence');
      await _resolveQuietly(CategoryProfileService.getInstance(), 'profiles');
    }

    final CalendarEventService eventService;
    final AlertSettings settings;
    final ShareAlerts shareAlerts;
    final CalendarWeekStart weekStart;
    final SettingsService settingsService;
    try {
      eventService = await CalendarEventService.getInstance();
      settingsService = await SettingsService.getInstance();
      settings = await settingsService.getAlertSettings();
      shareAlerts = await settingsService.getShareAlerts();
      weekStart = await settingsService.getCalendarWeekStart();
    } catch (e) {
      debugPrint('[AlertScheduler] reconcile(${reason.name}) setup failed: $e');
      return;
    }
    // The ledger's global currency, the one the Report page writes amounts
    // in, so a report digest reads alike; a note's own currency is never a
    // report's. Unreadable, it falls back to the defaults as the Report page
    // does: an amount's symbol is no reason to leave the pass unarmed.
    var currency = (
      symbol: SettingsKeys.defaultMoneyCurrencySymbol,
      suffix: SettingsKeys.defaultMoneyCurrencySuffix,
    );
    try {
      final money = await settingsService.getMoneyConfig();
      currency = (symbol: money.symbol, suffix: money.suffix);
    } catch (e) {
      debugPrint(
        '[AlertScheduler] reconcile(${reason.name}) currency failed: $e',
      );
    }

    // Read before anything reads the registry: a delete that lands after it
    // writes a new marker, and this pass, which never saw those rows go,
    // leaves that one standing.
    final straysMarker = await _dao.straysMarker();

    await _dao.sweep(now: now, retention: kAlertRegistrationRetention);

    // Deferrals the plugin made on its own, written down before anything
    // below reads the registry — inside this turn of the chain, never
    // through `_serialize`, which would wait on the turn that is waiting on
    // it. A move for a row this registry does not hold (another database's
    // alarm) is acknowledged and dropped.
    for (final move in await _gateway.takeMoves()) {
      try {
        await _applyMove(move, now);
      } catch (e) {
        // Unacknowledged, so the plugin redelivers it at the next launch —
        // the recovery for a write that failed mid-switch or on a full disk.
        // The rest of the pass, and the moves after this one, still run.
        debugPrint('[AlertScheduler] move for ${move.osId} failed: $e');
      }
    }

    // Once per pass, before anything is armed: the binding reads the phone's
    // volume here and every `schedule` below arms with exactly what it found,
    // so the token recorded in the registry cannot describe a different ring
    // from the one the platform is holding. Away from the app it is what
    // the app's own pass stored, adopted above.
    final armContext = adopted ?? await _refreshArmContext();
    // And which alarms sound now, not when the run's binding came up: one
    // that started since — the partner's event it was for has just moved —
    // would be armed over under the same id, which stops the ring.
    if (awayFromApp) await _gateway.noteRinging();

    final events = eventService.events;
    final eventsById = {for (final event in events) event.id: event};
    await _readPartnerName(settingsService, events);
    // Inherited alerts included (D2): the planner plans a category's alert on
    // each of its events as it plans the event's own. A partner's event arms
    // what [ShareAlerts.inheritsOn] lets through and nothing else (D13); an
    // entry armed before it left that reach is cancelled by the diff below.
    final alertsByEvent = <String, List<EventAlert>>{};
    // Whether an enabled alert of mine is defined on a partner's event,
    // armed or not, and whether on one that can still occur — noted in this
    // walk for the shared check: a message from the partner is worth a read
    // for the first, and the phone's own check goes on only for the second,
    // while it waits past the horizon for its event to come near.
    var partnerAlertDefined = false;
    var partnerAlertAhead = false;
    final today = DateTime.utc(now.year, now.month, now.day);
    for (final event in events) {
      final inherit = shareAlerts.inheritsOn(event);
      if (inherit == null) continue;
      final alerts = EventAlerts.effectiveFor(event, inherit: inherit);
      if (alerts.isEmpty) continue;
      alertsByEvent[event.id] = alerts;
      if (event.fromPartner &&
          !partnerAlertAhead &&
          alerts.any((alert) => alert.enabled)) {
        partnerAlertDefined = true;
        partnerAlertAhead = _canStillOccur(event, today);
      }
    }

    final settled = await _settlePastFires(
      await _dao.pending(),
      now,
      eventsById,
      settings.snoozeMinutes,
    );
    final live = settled.live;

    // OS truth, but only from a binding that can actually answer. Applying it
    // against one that delivers and cannot say what it holds would cancel and
    // re-register the entire horizon on every pass.
    //
    // In-flight rows are deliberately outside this too: a ring the app has not
    // been told about yet may already have left the platform's pending list,
    // and dropping its row would hand the ring handler nothing to settle.
    var osEntries = const <PendingAlertEntry>[];
    if (_gateway.tracksPending) {
      osEntries = await _gateway.pendingEntries();
      final osIds = {for (final entry in osEntries) entry.osId};
      for (final row in live) {
        if (osIds.contains(row.osId)) continue;
        await _dao.markState(row.osId, AlertRegistrationState.cancelled.name);
      }
      live.removeWhere((row) => !osIds.contains(row.osId));
    }

    final plan = AlertPlanner.plan(
      events: events,
      alertsByEvent: alertsByEvent,
      defaults: settings,
      horizon: _horizon,
      now: now,
    );
    // Outside the alerts' horizon (D15), and diffed with them: one id probe,
    // one cancel pass, so a digest and an alert can never claim one slot.
    final digestPlan = DigestPlanner.plan(
      digests: EventDigests.all,
      events: events,
      horizon: kDigestHorizon,
      now: now,
      weekStart: weekStart,
      includePartner: shareAlerts == ShareAlerts.category,
    );
    final partnerName = await _partnerNameFor(digestPlan, settingsService);
    // One per pass (D30): the report digests' folds share its memo, and it
    // dies with the pass, so no fold outlives the data it was read from.
    CalendarReportService? reports;
    // A check's notices, planned beside the digests and diffed with them,
    // then judged here: a notice with nothing to say is left out of the
    // desired set, so an entry it had is cancelled like any no longer wanted.
    // A plan that throws plans no check notice and never the alarms after it.
    // Its empty plan also cancels every check notice already armed, as DN
    // has it: no plan, no notice — an armed one would fire words nothing
    // stands behind any more.
    var checkPlan = const <PlannedCheckNotice>[];
    try {
      checkPlan = CalendarCheckNoticePlanner.plan(
        checks: CalendarChecks.all,
        now: now,
        weekStart: weekStart,
      );
    } catch (e, st) {
      debugPrint('[AlertScheduler] check notices not planned: $e\n$st');
    }
    final checkJudgments = await _judgeCheckNotices(
      checkPlan,
      events: events,
      weekStart: weekStart,
    );
    // Built once a pass, and only when a notice is armed.
    CheckLabels? checkLabels;

    // The ids of the `fired` rows, read once a pass at most and only when
    // something needs them: a planned fire with no registration of its own
    // ([_assignOsIds]), or an entry the stray sweep below gets as far as.
    Set<int>? fired;
    Future<Set<int>> firedIds() async => fired ??= await _dao.firedOsIds();

    // In-flight rows occupy ids the probe must route around, even though they
    // are not part of the diff.
    final desired = await _assignOsIds(
      [...plan, ...digestPlan, ...checkJudgments.keys],
      [...live, ...settled.inFlight],
      firedIds: firedIds,
    );
    var scheduled = 0;
    var cancelled = 0;
    // When each entry this pass leaves armed on a partner's event fires —
    // noted as the entries are walked, so the shared check is planned with
    // no second walk. Null until there is one.
    List<DateTime>? partnerFires;
    void noteArmed(PlannedEntry planned) {
      if (planned is PlannedFire && planned.event.fromPartner) {
        (partnerFires ??= []).add(planned.fireAt);
      }
    }

    for (final entry in desired.entries) {
      final osId = entry.key;
      final planned = entry.value.planned;
      final existing = entry.value.existing;
      // The registry stores the instant and the arm signature, not the payload
      // — so a rename, a recolour, a new icon or a flipped "remove after it
      // rings" changes what the OS should be holding without changing anything
      // the fast path can see. A pass provoked by one event therefore
      // re-schedules that event's entries unconditionally, under the ids they
      // already have; every other event keeps the fast path, which is what
      // makes an unrelated edit — and every `reconcileAll` — cost nothing.
      //
      // The signature is the other half of the same idea, and the half that
      // reaches changes no event provoked: a sound moved in Calendar settings,
      // or the phone's alarm volume crossing the floor while the app was away,
      // both land here on the very next pass. A digest's signature carries its
      // words, so an event added to its span lands here too.
      final refresh = eventId != null && planned.eventId == eventId;
      final String signature;
      final Future<bool> Function() arm;
      switch (planned) {
        case PlannedFire():
          signature = alertArmSignature(
            context: armContext,
            fire: planned,
            snoozeMinutes: settings.snoozeMinutes,
            noticeLeadMinutes: settings.noticeLeadMinutes,
            silenceAfterMinutes: settings.silenceAfterMinutes,
            partnerName: _partnerName,
          );
          arm = () => _gateway.schedule(
            planned,
            _payloadFor(planned, osId, settings.snoozeMinutes),
            noticeAt: noticeInstantFor(
              fire: planned,
              leadMinutes: settings.noticeLeadMinutes,
              now: now,
            ),
          );
        case PlannedDigest():
          final payload = _payloadForDigest(
            planned,
            osId,
            weekStart,
            currency: currency,
            shareAlerts: shareAlerts,
            partnerName: partnerName,
            report: planned.digest.cadence.isReport
                ? _closedReport(
                    planned,
                    events: events,
                    now: now,
                    weekStart: weekStart,
                    service: reports ??= _reportService(),
                  )
                : null,
          );
          signature = digestArmSignature(context: armContext, payload: payload);
          arm = () => _gateway.scheduleDigest(planned, payload);
        case PlannedCheckNotice():
          final payload = _payloadForCheckNotice(
            planned,
            osId,
            checkJudgments[planned]!,
            labels: () => checkLabels ??= CheckLabels.fromCatalogue(
              _gateway.labels.strings,
            ),
          );
          // A digest's signature, so a verdict that changed re-arms: its
          // words did.
          signature = digestArmSignature(context: armContext, payload: payload);
          arm = () => _gateway.scheduleCheckNotice(planned, payload);
        default:
          // Degrades to one entry left unarmed, never a pass aborted midway.
          debugPrint(
            '[AlertScheduler] no arming for ${planned.runtimeType}; skipped',
          );
          continue;
      }
      if (!refresh &&
          existing != null &&
          existing.osId == osId &&
          existing.fireAt == planned.fireAt.millisecondsSinceEpoch &&
          existing.backend == signature) {
        noteArmed(planned);
        continue;
      }
      // In flight, and so not this pass's to arm again. The clock above was
      // read once, at the top of a pass that has since waited on every
      // facade, on the plugin's own start and on the arm context — long
      // enough for an entry that was a second ahead to come due. Either the
      // binding is already ringing it, or what stands on the platform is this
      // very instant and the clock, read afresh, has reached it.
      //
      // Arming over such an entry has the plugin stop the ring it replaces,
      // and the binding reads a ring that leaves the plugin's set as a Stop
      // on its notification: the alarm page closes, the session chip is
      // posted and an event set to go after its alarm is removed, for an
      // alarm nobody answered — which then starts again with no page. Left
      // alone it rings as it was armed and is the ring handler's to settle,
      // like the rows [_settlePastFires] keeps out of the diff; its row stays
      // pending under the old token, which nothing reads once the instant is
      // behind.
      //
      // A ringing id is asked of the binding whatever the registry holds: a
      // ring's row is `fired` from its first second, so no registration
      // names it. [_assignOsIds] keeps a planned fire off every id that was
      // ringing when it ran; this is for one that has started since. The
      // clock decides for the standing instant only. An alert an edit has
      // just moved onto an instant that passes mid-pass rings nowhere yet,
      // and has to be armed.
      if (_gateway.ringingIds.contains(osId)) continue;
      if (existing != null &&
          existing.fireAt == planned.fireAt.millisecondsSinceEpoch &&
          !planned.fireAt.isAfter(_clock())) {
        continue;
      }
      if (!await arm()) continue;
      await _dao.put(
        AlertRegistrationsCompanion(
          osId: Value(osId),
          alertId: Value(planned.alertId),
          eventId: Value(planned.eventId),
          day: Value(planned.day.millisecondsSinceEpoch),
          fireAt: Value(planned.fireAt.millisecondsSinceEpoch),
          kind: Value(planned.kind.name),
          state: Value(AlertRegistrationState.pending.name),
          backend: Value(signature),
          createdAt: Value(existing?.createdAt ?? now),
          updatedAt: Value(now),
          source: Value(planned.source.name),
        ),
      );
      noteArmed(planned);
      scheduled++;
    }

    // Seeded with the in-flight ids and with whatever the gateway says is
    // ringing right now: a ring in progress is not the plan's to cancel from
    // either direction. The two sets differ once the ring handler has marked
    // a row `fired` — it is then neither pending nor in flight, but the
    // `alarm` package still holds it until Stop.
    final handled = {
      for (final row in settled.inFlight) row.osId,
      ..._gateway.ringingIds,
    };
    for (final row in live) {
      // A snooze belongs to the user, not to the plan: an unrelated reconcile
      // of the same event must leave it exactly where it is. **Unless what it
      // snoozes is gone** — see [_isOrphanedSnooze].
      if (AlertKind.fromName(row.kind) == AlertKind.snooze &&
          !_isOrphanedSnooze(row.eventId, row.alertId, eventsById)) {
        handled.add(row.osId);
        continue;
      }
      if (desired.containsKey(row.osId)) continue;
      await _gateway.cancel(row.osId);
      await _dao.markState(row.osId, AlertRegistrationState.cancelled.name);
      handled.add(row.osId);
      cancelled++;
    }

    for (final entry in osEntries) {
      // A9: an entry belonging to another database is not ours to cancel.
      if (entry.payload.database != _databaseName) continue;
      // A snooze belongs to the user, not to the plan — the rule the registry
      // loop above already applies to `kind = snooze` rows, restated here
      // because a snooze can exist on the platform with no row at all: the
      // reminder tier's Snooze action runs in a background isolate that has no
      // database to write one. Cancelling it would silently disarm the ten
      // minutes the user just asked for.
      //
      // The exception is the one that matters most: `deleteById` hard-deletes
      // an event's registrations, snooze row included, so a snooze whose event
      // has been deleted is *only* visible here — and §2.6 says a deleted
      // event never rings.
      if (entry.payload.snooze &&
          !_isOrphanedSnooze(
            entry.payload.eventId,
            entry.payload.alertId,
            eventsById,
          )) {
        continue;
      }
      if (desired.containsKey(entry.osId)) continue;
      if (!handled.add(entry.osId)) continue;
      // A `fired` row's entry is a ring the binding announced and nothing
      // has settled since. It leaves the platform with that ring's own
      // ending — the alarm page's Stop or Snooze, the heads-up's Stop, the
      // Silence-after timeout — or with the plugin's clean-up of a past
      // alarm at its next start, never as a stray. One no longer ringing can
      // be a Snooze on the heads-up that landed after this pass took its
      // moves: the plugin keeps the alarm under its id, moved, with the
      // payload it was armed under, and the move reaches the registry at the
      // next pass. Cancelled here, that snooze was gone for good — the move
      // then met a cancelled row and was acknowledged away. A row this pass
      // settled itself is not one of these: its leftover listing is cleared
      // below.
      if (!settled.verdicts.contains(entry.osId) &&
          (await firedIds()).contains(entry.osId)) {
        continue;
      }
      await _gateway.cancel(entry.osId);
      // A row this pass already settled — delivered, or missed — keeps that
      // verdict; the backend's leftover listing of it is cleared all the same.
      if (!settled.verdicts.contains(entry.osId)) {
        await _dao.markState(entry.osId, AlertRegistrationState.cancelled.name);
      }
      cancelled++;
    }

    // The stray sweep above has run, so whatever the marked delete left on
    // the platform is cancelled.
    if (straysMarker != null) await _dao.clearStraysMarker(straysMarker);

    final sharedRefresh = _sharedRefresh;
    if (sharedRefresh != null) {
      sharedRefresh(
        await _sharedNeed(
          partnerFires: partnerFires,
          alertDefined: partnerAlertDefined,
          alertAhead: partnerAlertAhead,
          shareAlerts: shareAlerts,
          mayHoldPartner: eventService.mayHoldPartnerEvents,
        ),
      );
    }

    debugPrint(
      '[AlertScheduler] reconcile(${reason.name}'
      '${eventId == null ? '' : ', $eventId'}) '
      'backend=${_gateway.backendName} planned=${plan.length} '
      'digests=${digestPlan.length} '
      'scheduled=$scheduled cancelled=$cancelled',
    );
  }

  /// The whole pass of a device that cannot deliver
  /// ([AlertGateway.canDeliver]).
  ///
  /// It can still hold registrations: an earlier build wrote them, and a
  /// `.db` file from a phone brings the phone's. A pending one is dropped the
  /// way OS truth drops a row the platform does not know — this platform
  /// knows none — so it never comes due and is never settled as missed or
  /// delivered. A settled one leaves with the sweep.
  Future<void> _retireRegistrations(DateTime now) async {
    final straysMarker = await _dao.straysMarker();
    await _dao.sweep(now: now, retention: kAlertRegistrationRetention);
    for (final row in await _dao.pending()) {
      await _dao.markState(row.osId, AlertRegistrationState.cancelled.name);
    }
    if (straysMarker != null) await _dao.clearStraysMarker(straysMarker);
    _sharedRefresh?.call(SharedRefreshNeed.none);
  }

  /// What of the partner's the pass that just ended left able to ring
  /// (`docs/cloud-shared-freshness.md` §4, decision b): [partnerFires],
  /// whether an alert of mine is defined on one of their events at all
  /// ([alertDefined]) and on one that can still occur ([alertAhead]), and
  /// whether an event the partner adds would arm under "Category alerts
  /// too".
  ///
  /// [SharedRefreshNeed.none], and nothing read, for a database that shows
  /// no sign of sharing — no partner's event held and the setting never
  /// moved to "Category alerts too", which only the Sharing page of a
  /// paired account offers: an account that never paired pays for none of
  /// this.
  Future<SharedRefreshNeed> _sharedNeed({
    required List<DateTime>? partnerFires,
    required bool alertDefined,
    required bool alertAhead,
    required ShareAlerts shareAlerts,
    required bool mayHoldPartner,
  }) async {
    final category = shareAlerts == ShareAlerts.category;
    if (partnerFires == null && !category && !mayHoldPartner) {
      return SharedRefreshNeed.none;
    }
    return SharedRefreshNeed(
      fireTimes: partnerFires ?? const [],
      categoryAlerts: category && await _partnerCategoryRings(),
      alertDefined: alertDefined,
      alertAhead: alertAhead,
    );
  }

  /// Whether [event] may yet have an occurrence on or after [today]: a
  /// one-off not past its day, a repeating one with no end or one still
  /// ahead. A cheap test on the event's own dates, never a walk of its
  /// rule: an occurrence a skip or a holiday takes out keeps a check alive
  /// that a walk would have dropped, which costs a wake-up and no alert.
  static bool _canStillOccur(CalendarEvent event, DateTime today) {
    final last =
        event.endDateUtc ??
        (event.rule is OneTimeRecurrence ? event.startDateUtc : null);
    return last == null || !last.isBefore(today);
  }

  /// Whether a category the partner shares, and this phone shows, holds an
  /// enabled alert of mine — asked only under "Category alerts too".
  ///
  /// The partner's own categories answer from the catalogue. A built-in
  /// they share is my own row there, and nothing in memory tells it from
  /// one they do not share, nor says it is hidden while it is the only
  /// thing of theirs held: the shared rows' records are read, and the
  /// hidden set after them — only when a built-in of mine holds an enabled
  /// alert, and the second only when the partner shares one of those. Not
  /// gated on a partner's event being held: the category that matters most
  /// here is the one they have put nothing in yet.
  Future<bool> _partnerCategoryRings() async {
    bool rings(String id) =>
        EventAlerts.categoryAlertsFor(id).any((alert) => alert.enabled);
    if (CalendarCategories.partnerShown.any((c) => rings(c.id))) return true;
    final builtIns = [
      for (final category in CalendarCategories.all)
        if (category.isBuiltIn && !category.fromPartner && rings(category.id))
          category.id,
    ];
    if (builtIns.isEmpty) return false;
    try {
      final db = _dao.attachedDatabase;
      final shared = await db.sharedRowDao.sharedBuiltIns();
      builtIns.retainWhere(shared.contains);
      if (builtIns.isEmpty) return false;
      final hidden = await SettingsService.shareHiddenCategoriesOf(db);
      return builtIns.any((id) => !hidden.contains(id));
    } catch (e, st) {
      debugPrint('[AlertScheduler] shared built-ins read failed: $e\n$st');
      return false;
    }
  }

  /// Rewrites the row a native Snooze moved: same os id, the new instant,
  /// `kind = snooze`, `pending` — and then acknowledges, whatever happened.
  ///
  /// A row is rewritten only while it is `pending` (a heads-up ring nobody
  /// in Dart saw) or `fired` (the ring handler marked it, then the user chose
  /// the notification's Snooze), only for the alarm tier, and only towards an
  /// instant still ahead; a move already applied — same instant, already a
  /// pending snooze — writes nothing, which is what makes the at-least-once
  /// stream harmless. Everything else is a stale replay or another
  /// database's alarm, and is acknowledged so the plugin stops redelivering
  /// it.
  Future<void> _applyMove(AlertMove move, DateTime now) async {
    final row = await _dao.byOsId(move.osId);
    if (row != null && _isMovable(row) && move.nextRingAt.isAfter(now)) {
      final instant = move.nextRingAt.millisecondsSinceEpoch;
      final applied =
          AlertKind.fromName(row.kind) == AlertKind.snooze &&
          row.fireAt == instant &&
          AlertRegistrationState.fromName(row.state) ==
              AlertRegistrationState.pending;
      if (!applied) {
        await _dao.put(
          AlertRegistrationsCompanion(
            osId: Value(row.osId),
            alertId: Value(row.alertId),
            eventId: Value(row.eventId),
            day: Value(row.day),
            fireAt: Value(instant),
            kind: Value(AlertKind.snooze.name),
            state: Value(AlertRegistrationState.pending.name),
            backend: Value(row.backend),
            createdAt: Value(row.createdAt),
            updatedAt: Value(now),
            source: Value(row.source),
          ),
        );
      }
    }
    await _gateway.acknowledgeMove(move);
  }

  static bool _isMovable(AlertRegistrationRow row) {
    final state = AlertRegistrationState.fromName(row.state);
    if (state != AlertRegistrationState.pending &&
        state != AlertRegistrationState.fired) {
      return false;
    }
    final alert = _alertOf(row.eventId, row.alertId);
    return alert == null || alert.mode == AlertMode.ring;
  }

  /// Sorts the pending registry into the three things a past instant can mean
  /// (**A10**), and settles the one that is genuinely over.
  ///
  /// **The app cannot see a delivery**, and everything here follows from that.
  /// The `alarm` plugin relaunches the process and emits on `Alarm.ringing`
  /// only a second or two later — well after the launch reconcile the relaunch
  /// itself provoked — and the notification tier never calls back at all, so a
  /// past-due reminder row that rang and a past-due reminder row that was
  /// dropped are the same row. Three bands:
  ///
  /// - **ahead of [now]** — armed, and the diff's only input.
  /// - **past by less than [kLateFireGrace]**, or by any amount while a ring
  ///   is in progress (an alarm can be held back behind it) — *in flight*.
  ///   Left `pending`, kept out of the diff entirely: never cancelled, never
  ///   re-scheduled, never reported. Session 3's ring handler is what marks it
  ///   `fired` or `stopped`; a reconcile that touched it would cancel a ring in
  ///   progress and post "Missed" over the noise it was still making.
  /// - **past by more**, with nothing ringing — over. Reported once, quietly,
  ///   while it is still inside [kMissedAlertWindow] **and** the alert is in
  ///   the ring tier, and the row is then marked `missed` (OS-4) so the hub's
  ///   Recent section can say so; every other row of the band is marked
  ///   `cancelled`. A reminder that was simply not tapped is not a missed
  ///   appointment, and reporting every one of them would turn each launch
  ///   into a pile of notifications; an alert that no longer exists has nothing
  ///   to say either. Past [kMissedAlertWindow] the platform entry is cancelled
  ///   as well: the notification plugin re-arms every reminder it held when
  ///   the phone boots and the OS fires a past one on the spot, so a reminder
  ///   for a session more than a day gone can be sitting in the shade — and a
  ///   delivered notification is no longer *pending*, so the OS-truth pass
  ///   below would never reach it.
  ///
  /// **One piece of delivery evidence overrides the third band.** A row past
  /// the grace window in a process that was *already running at the fire
  /// instant*, or that *started within [kRingStartGrace] after it*, is marked
  /// `fired` and never reported. The first was neither force-stopped nor
  /// switched off, so the alarm was delivered; the second is the process the
  /// delivery itself started, the alarm's broadcast being what brings one up
  /// when none is running. Either way the ring was stopped natively, from its
  /// own notification, with no Dart up to mark the row — the everyday case
  /// (phone in use, app not running) — and without this every such alarm
  /// came back as a "Missed" the next time the app was opened. A process
  /// that started later than that proves nothing either way, so those rows
  /// keep the rule above; the evidence only ever removes a false report.
  ///
  /// This is the **only** Missed source, for both tiers. The `alarm` package
  /// does drop a boot-recovered alarm older than `androidStaleAfter` (passed
  /// as the same [kLateFireGrace]), but its `AlarmDropped` event carries an id
  /// and nothing else, and the alarm is already gone from the plugin's storage
  /// when the event is delivered — so there is no payload to post from. The
  /// row here is, by construction, past the grace window at the very launch
  /// that delivers the drop, and this pass reports it.
  Future<
    ({
      List<AlertRegistrationRow> live,
      List<AlertRegistrationRow> inFlight,
      Set<int> delivered,
      Set<int> verdicts,
    })
  >
  _settlePastFires(
    List<AlertRegistrationRow> rows,
    DateTime now,
    Map<String, CalendarEvent> eventsById,
    int snoozeMinutes,
  ) async {
    final live = <AlertRegistrationRow>[];
    final inFlight = <AlertRegistrationRow>[];
    final delivered = <int>{};
    final verdicts = <int>{};
    DateTime? processStartedAt;
    for (final row in rows) {
      final fireAt = DateTime.fromMillisecondsSinceEpoch(row.fireAt);
      if (fireAt.isAfter(now)) {
        live.add(row);
        continue;
      }
      // A digest past its instant was delivered (D16), in every band: the
      // notification plugin posts it at the instant whether or not the app
      // runs, and one held back posts as soon as the phone can. Never missed,
      // never cancelled — a cancel would pull it off the shade — and, `fired`,
      // its entry is no stray to the OS-truth pass below.
      if (AlertKind.fromName(row.kind) == AlertKind.digest) {
        await _dao.markState(row.osId, AlertRegistrationState.fired.name);
        continue;
      }
      final lateness = now.difference(fireAt);
      // While anything rings, a row past the grace is in flight as well. The
      // `alarm` host rings one alarm at a time, and one that comes due behind
      // a sounding ring waits in its queue, silent, until that ring ends —
      // which for a ring sounding natively, with no Dart up to time it out,
      // can be any time. The host runs in this process, so the process was
      // alive at the held alarm's instant: the late band alone read the held
      // alarm as rung, marked it `fired`, and the pass then cancelled it out
      // of the queue, so it never rang. The `alarm` fork's Patch 9 keeps the
      // plugin's own start from stopping it, for the same reason. A pass with
      // nothing ringing settles every such row as before.
      //
      // Away from the app every late row is left the same way: the verdict
      // below is the app's to give ([awayFromApp]).
      if (lateness < kLateFireGrace ||
          _gateway.ringingIds.isNotEmpty ||
          awayFromApp) {
        inFlight.add(row);
        continue;
      }
      // Alive at the fire instant means neither force-stopped nor switched
      // off, so the platform delivered; started within [kRingStartGrace]
      // after it is the process that delivery started. Either way the ring
      // was stopped from its own notification with no Dart running to mark
      // the row, which is what an alarm does whenever the phone is in use
      // and the app is not. Asked once, and only when a row actually needs
      // it.
      processStartedAt ??= (await _gateway.processStartedAt()) ?? _neverStarted;
      if (!processStartedAt.isAfter(fireAt.add(kRingStartGrace))) {
        await _dao.markState(row.osId, AlertRegistrationState.fired.name);
        delivered.add(row.osId);
        verdicts.add(row.osId);
        continue;
      }
      if (lateness >= kMissedAlertWindow) {
        await _dao.markState(row.osId, AlertRegistrationState.cancelled.name);
        await _gateway.cancel(row.osId);
        continue;
      }
      final event = eventsById[row.eventId];
      final alert = event == null
          ? null
          : _alertOf(row.eventId, row.alertId, event: event);
      if (event == null || alert == null || alert.mode != AlertMode.ring) {
        await _dao.markState(row.osId, AlertRegistrationState.cancelled.name);
        continue;
      }
      await _dao.markState(row.osId, AlertRegistrationState.missed.name);
      verdicts.add(row.osId);
      await _gateway.showMissed(
        _payloadForRow(
          row,
          event,
          fireAt: fireAt,
          snoozeMinutes: snoozeMinutes,
        ),
      );
    }
    return (
      live: live,
      inFlight: inFlight,
      delivered: delivered,
      verdicts: verdicts,
    );
  }

  /// Stands in for "the platform cannot say when this process started": later
  /// than any fire instant, so it is never read as evidence of delivery.
  static final DateTime _neverStarted = DateTime.fromMillisecondsSinceEpoch(
    8640000000000000,
  );

  /// Gives every planned fire the id the platform will hold it under.
  ///
  /// An alert that already has a registration for the same (alert, day, kind)
  /// keeps that row's id, whatever the hash says — the row *is* the memory of
  /// where a collision probe landed, and re-deriving it would move an entry the
  /// OS is already holding. Everything else takes the deterministic seed and
  /// probes past ids another key has taken, and past every id that is
  /// ringing or whose row is `fired`. A ring's row is `fired` from its first
  /// second, in neither list, and the occurrence it rang for, planned again —
  /// its time moved later the same day — would take that id back. Arming
  /// over a ring stops it; arming over a fired row's entry that no longer
  /// rings replaces what the plugin still holds there, above all a Snooze
  /// taken on the heads-up whose move the next pass writes down. The moved
  /// occurrence is armed under an id of its own instead, so it still rings at
  /// its new time whatever becomes of the ring.
  ///
  /// [firedIds] is asked the first time a fire has no registration of its
  /// own: one that keeps its row's id probes nothing.
  ///
  /// Alerts and digests go through here together, keyed by the registration
  /// tuple (alert, event, day, kind) — the event is what tells two events'
  /// entries of one category alert apart.
  Future<Map<int, ({PlannedEntry planned, AlertRegistrationRow? existing})>>
  _assignOsIds(
    List<PlannedEntry> plan,
    List<AlertRegistrationRow> live, {
    required Future<Set<int>> Function() firedIds,
  }) async {
    final byKey = <String, AlertRegistrationRow>{};
    // Under a key no registration has, so every planned fire probes past it;
    // a live row's own id is taken under its own key just below.
    final taken = <int, String>{
      for (final osId in _gateway.ringingIds) osId: '',
    };
    for (final row in live) {
      final key = _registrationKey(
        row.alertId,
        row.eventId,
        DateTime.fromMillisecondsSinceEpoch(row.day, isUtc: true),
        AlertKind.fromName(row.kind),
      );
      byKey[key] = row;
      taken[row.osId] = key;
    }

    var firedTaken = false;
    final desired =
        <int, ({PlannedEntry planned, AlertRegistrationRow? existing})>{};
    for (final planned in plan) {
      final key = _registrationKey(
        planned.alertId,
        planned.eventId,
        planned.day,
        planned.kind,
      );
      final existing = byKey[key];
      if (existing == null && !firedTaken) {
        firedTaken = true;
        // A fired row is never live, so no row's own key is overwritten.
        for (final osId in await firedIds()) {
          taken.putIfAbsent(osId, () => '');
        }
      }
      final osId =
          existing?.osId ??
          resolveAlertOsId(
            // Only a category alert's seed names the event: an event's own
            // alert and a digest keep the seed every earlier build armed.
            seed: alertOsIdSeed(
              database: _databaseName,
              alertId: planned.alertId,
              eventId: planned.source == AlertRegistrationSource.category
                  ? planned.eventId
                  : null,
              dayUtc: planned.day,
              kind: planned.kind,
            ),
            isTaken: (candidate) {
              final holder = taken[candidate];
              return holder != null && holder != key;
            },
          );
      taken[osId] = key;
      desired[osId] = (planned: planned, existing: existing);
    }
    return desired;
  }

  /// A registration's identity (§3.7). An event's alert always had its event
  /// filled in, so every row an earlier build wrote still matches its own
  /// entry; a digest's event is `''`.
  static String _registrationKey(
    String alertId,
    String eventId,
    DateTime dayUtc,
    AlertKind kind,
  ) => '$alertId|$eventId|${alertDayIso(dayUtc)}|${kind.name}';

  /// Whether a snooze outlived the thing it postpones: its event was deleted,
  /// or its alert was removed from the event.
  ///
  /// The one case in which the plan *does* get to cancel a snooze. A disabled
  /// alert does not count — the hub offers Cancel snooze for that, and a
  /// switch flipped for next week must not swallow the ten minutes asked for
  /// now. Neither does the settings page's test ring, which never had an event.
  static bool _isOrphanedSnooze(
    String eventId,
    String alertId,
    Map<String, CalendarEvent> eventsById,
  ) {
    if (eventId == AlertPayload.testEventId) return false;
    final event = eventsById[eventId];
    if (event == null) return true;
    return _alertOf(eventId, alertId, event: event) == null;
  }

  // ── Ring handling ────────────────────────────────────────────────────

  /// Returns the event whose horizon now has room again, or null when the
  /// registration is unknown.
  Future<String?> _stop(int osId) async {
    final row = await _dao.byOsId(osId);
    await _gateway.stopRinging(osId);
    await _gateway.cancel(osId);
    await _dao.markState(osId, AlertRegistrationState.stopped.name);
    return row?.eventId;
  }

  Future<void> _snooze(int osId, AlertPayload? payload) async {
    // A payload naming another database is an alarm this registry knows
    // nothing about (A9): whatever row shares its id here is someone else's.
    final foreign = payload != null && payload.database != _databaseName;
    final row = foreign ? null : await _dao.byOsId(osId);

    // **First, and unconditionally.** The alarm page closes after Snooze
    // whatever happens below, so every early return past this line leaves a
    // silent phone rather than a ring with no page to stop it from.
    await _gateway.stopRinging(osId);
    if (row != null) {
      await _dao.markState(osId, AlertRegistrationState.fired.name);
    }
    if (row == null && payload == null) return;

    var snoozeMinutes =
        payload?.snoozeMinutes ?? SettingsKeys.defaultAlertSnoozeMinutes;
    var noticeLeadMinutes = SettingsKeys.defaultAlertNoticeLeadMinutes;
    var silenceAfterMinutes = SettingsKeys.defaultAlertSilenceAfterMinutes;
    // A snooze is the same alert again ten minutes later, so it rings the same
    // sound. Another database's alarm keeps the shipped default: its
    // `alert_sound` lives in a file that is not open.
    var soundSetting = SettingsKeys.defaultAlertSound;
    CalendarEvent? event;
    EventAlert? alert;
    final eventId = row?.eventId ?? payload!.eventId;
    final alertId = row?.alertId ?? payload!.alertId;
    final day = row != null
        ? DateTime.fromMillisecondsSinceEpoch(row.day, isUtc: true)
        : payload!.dayUtc;

    if (!foreign) {
      try {
        await EventAlertService.getInstance();
        await _resolveQuietly(
          EventOccurrenceService.getInstance(),
          'occurrences',
        );
        await _resolveQuietly(CategoryService.getInstance(), 'categories');
        final eventService = await CalendarEventService.getInstance();
        final settingsService = await SettingsService.getInstance();
        final alertSettings = await settingsService.getAlertSettings();
        snoozeMinutes = alertSettings.snoozeMinutes;
        noticeLeadMinutes = alertSettings.noticeLeadMinutes;
        silenceAfterMinutes = alertSettings.silenceAfterMinutes;
        soundSetting = alertSettings.sound;
        for (final candidate in eventService.events) {
          if (candidate.id != eventId) continue;
          event = candidate;
          break;
        }
        alert = _alertOf(eventId, alertId, event: event);
        await _readPartnerName(settingsService, [?event]);
      } catch (e) {
        debugPrint('[AlertScheduler] snooze($osId) setup failed: $e');
        if (payload == null) return;
      }
    }

    // A test ring has no event row and no alert row — that is what the
    // sentinel means — so it is rebuilt from the registration instead. Without
    // this, Snooze is the one button on the alarm page that silently does
    // nothing for the only alarm the settings page can arm.
    if (event == null && eventId == AlertPayload.testEventId) {
      event = _testEvent(day);
      alert = _testAlert(alertId);
    }
    // Another database's alarm, or one whose registration is gone: the payload
    // is self-describing for exactly this, so the snooze is rebuilt from it.
    AlertPayload? ringing;
    if ((event == null || alert == null) && payload != null) {
      event = CalendarEvent(
        id: payload.eventId,
        title: payload.title,
        categoryId: payload.categoryId,
        startDate: day,
        rule: const OneTimeRecurrence(),
        colorValue: payload.colorValue,
        iconKey: payload.iconKey,
        removeAfterAlert: payload.removeAfterAlert,
      );
      alert = EventAlert(
        id: payload.alertId,
        eventId: payload.eventId,
        mode: payload.mode,
        // Inherited as the payload says, so the seed below and the row's
        // `source` are a category alert's.
        categoryId: payload.inherited ? payload.categoryId : null,
      );
      ringing = payload;
    }
    if (event == null || alert == null) return;

    final database = foreign ? payload.database : _databaseName;
    final now = _clock();
    final fire = PlannedFire(
      event: event,
      alert: alert,
      day: day,
      fireAt: now.add(Duration(minutes: snoozeMinutes)),
      kind: AlertKind.snooze,
      sound: AlertSound.resolve(alert: alert.sound, setting: soundSetting),
    );
    final armContext = await _gateway.refreshArmContext();
    // Probed against the live registry for the same reason the plan is: the
    // seed is deterministic, so re-snoozing the same alert on the same day
    // lands on its own row, and a collision with someone else's id does not
    // silently replace it. Another database's ids are not in this registry, so
    // its snooze takes the bare seed — the rule the background isolate follows.
    final occupied = foreign
        ? const <int>{}
        : {
            for (final other in await _dao.pending())
              // The event too: one category alert snoozed on two events
              // of one day is two snoozes, never one replacing the other.
              if (other.alertId != alert.id ||
                  other.eventId != event.id ||
                  other.day != day.millisecondsSinceEpoch ||
                  AlertKind.fromName(other.kind) != AlertKind.snooze)
                other.osId,
          };
    // An inherited alert's seed names the event, as the plan's and the
    // background isolate's do, so the two paths land on one slot.
    final snoozeOsId = resolveAlertOsId(
      seed: alertOsIdSeed(
        database: database,
        alertId: alert.id,
        eventId: alert.categoryId == null ? null : event.id,
        dayUtc: day,
        kind: AlertKind.snooze,
      ),
      isTaken: occupied.contains,
    );
    // A snooze rebuilt from its payload goes on as that payload. The stand-in
    // event above is there for the platform call alone: it has no time, no
    // description and no say in whether its colour tints the icon, so an
    // entry written from it would lose all three for an alarm whose own
    // database is not open to ask again. Only what a new instant changes is
    // restamped, and the ring's own "snoozed on its notification" mark goes —
    // this entry is a snooze by its own account. The snooze length is the one
    // this snooze was just taken with: the same number for another database's
    // alarm, the current setting for one of this database, which is what the
    // entry's own Snooze has to offer next.
    final snoozed = ringing == null
        ? _payloadFor(fire, snoozeOsId, snoozeMinutes, database: database)
        : _gateway.labels
              .moved(ringing, fire.fireAt)
              .copyWith(
                osId: snoozeOsId,
                snooze: true,
                snoozeMinutes: snoozeMinutes,
                reRing: false,
              );
    if (!await _gateway.schedule(fire, snoozed)) return;
    // No row for another database's snooze: reconcile never touches an entry
    // that names one, and a row here would describe an event this database
    // does not have.
    if (foreign) return;
    await _dao.put(
      AlertRegistrationsCompanion(
        osId: Value(snoozeOsId),
        alertId: Value(alert.id),
        eventId: Value(event.id),
        day: Value(day.millisecondsSinceEpoch),
        fireAt: Value(fire.fireAt.millisecondsSinceEpoch),
        kind: Value(AlertKind.snooze.name),
        state: Value(AlertRegistrationState.pending.name),
        backend: Value(
          alertArmSignature(
            context: armContext,
            fire: fire,
            snoozeMinutes: snoozeMinutes,
            noticeLeadMinutes: noticeLeadMinutes,
            silenceAfterMinutes: silenceAfterMinutes,
            partnerName: snoozed.partnerName,
          ),
        ),
        createdAt: Value(now),
        updatedAt: Value(now),
        source: Value(fire.source.name),
      ),
    );
  }

  // ── Payloads ─────────────────────────────────────────────────────────

  /// Refreshes [_partnerName] for a turn that may write the entries of
  /// [events]. Asked only when one of them is a partner's, so a database
  /// that never read a shared row pays no read for it; a failed read names
  /// the partner with the stand-in rather than costing the turn its entries.
  Future<void> _readPartnerName(
    SettingsService settings,
    Iterable<CalendarEvent> events,
  ) async {
    if (!events.any((event) => event.fromPartner)) return;
    try {
      _partnerName = (await settings.getPairingSettings()).partnerName;
    } catch (e, st) {
      debugPrint('[AlertScheduler] partner name read failed: $e\n$st');
      _partnerName = null;
    }
  }

  AlertPayload _payloadFor(
    PlannedFire fire,
    int osId,
    int snoozeMinutes, {
    String? database,
  }) {
    return _payload(
      database: database ?? _databaseName,
      event: fire.event,
      alertId: fire.alert.id,
      mode: fire.alert.mode,
      day: fire.day,
      osId: osId,
      fireAt: fire.fireAt,
      snooze: fire.kind == AlertKind.snooze,
      snoozeMinutes: snoozeMinutes,
      inherited: fire.alert.categoryId != null,
    );
  }

  AlertPayload _payloadForRow(
    AlertRegistrationRow row,
    CalendarEvent event, {
    required DateTime fireAt,
    required int snoozeMinutes,
  }) {
    return _payload(
      database: _databaseName,
      event: event,
      alertId: row.alertId,
      mode:
          _alertOf(row.eventId, row.alertId, event: event)?.mode ??
          AlertMode.notify,
      day: DateTime.fromMillisecondsSinceEpoch(row.day, isUtc: true),
      osId: row.osId,
      fireAt: fireAt,
      snooze: AlertKind.fromName(row.kind) == AlertKind.snooze,
      snoozeMinutes: snoozeMinutes,
      inherited:
          AlertRegistrationSource.fromName(row.source) ==
          AlertRegistrationSource.category,
    );
  }

  /// One entry's payload, for [event]'s occurrence on [day] due at [fireAt].
  ///
  /// The one place an entry is written from an event, so a planned fire and a
  /// row reported as missed cannot disagree. Everything a surface would
  /// otherwise have to open a database or a facade for is resolved here, on
  /// the UI isolate, through the binding's [AlertGateway.labels]: the due
  /// instant, the event's own time, the colour and the icon its avatar
  /// wears, and the language all of it is written in. §11: the app never
  /// sets `Intl.defaultLocale`, so a label composed in a background isolate
  /// would render in the system locale rather than the app's.
  AlertPayload _payload({
    required String database,
    required CalendarEvent event,
    required String alertId,
    required AlertMode mode,
    required DateTime day,
    required int osId,
    required DateTime fireAt,
    required bool snooze,
    required int snoozeMinutes,
    required bool inherited,
  }) {
    final labels = _gateway.labels;
    // A test ring stands in for no event. Stamped here rather than where it
    // is armed, so the snooze of one — rebuilt from the same stand-in — reads
    // the same as its first ring.
    final isTest = event.id == AlertPayload.testEventId;
    final payload = AlertPayload(
      database: database,
      eventId: event.id,
      alertId: alertId,
      dayUtcMs: day.millisecondsSinceEpoch,
      osId: osId,
      mode: mode,
      title: event.title,
      timeLabel: labels.timeLabel(fireAt),
      colorValue: event.colorValue,
      tintIcon: event.tintIcon,
      iconKey: event.iconKey,
      categoryId: event.categoryId,
      // The switch is the partner's, and their event is not this phone's to
      // remove: a Stop that tried would offer an Undo for nothing.
      removeAfterAlert: event.removeAfterAlert && !event.fromPartner,
      snooze: snooze,
      snoozeMinutes: snoozeMinutes,
      inherited: inherited,
      fromPartner: event.fromPartner,
      partnerName: event.fromPartner ? _partnerName : null,
      excerpt: alertExcerptFor(
        OccurrenceDescriptions.descriptionFor(event, day),
      ),
      fireAtMs: fireAt.millisecondsSinceEpoch,
      // The stand-in has no time, and would read "All day".
      whenLabel: isTest
          ? ''
          : labels.whenLabel(time: event.time, day: day, fireAt: fireAt),
      glyphKey: isTest
          ? kQuickAlarmIconKey
          : CalendarCategories.iconKeyFor(event),
      languageCode: labels.languageCode,
    );
    return payload.copyWith(
      // The payload's own icon rule over the category as it stands now, which
      // is what every reader computed for itself while a database was open.
      // A test ring has no category worth the name: left to the rule its
      // notification wears the fallback grey — so it takes the app's own
      // colour, the light scheme's because an entry is armed with no theme
      // to ask. The alarm page has one, and draws its test avatar in that
      // theme's primary instead.
      tintValue: isTest
          ? AppTheme.lightScheme.primary.toARGB32()
          : payload.iconColorValue(
              CalendarCategories.resolve(event.categoryId).colorValue,
            ),
    );
  }

  /// The stored partner name a planned digest line names, read only when one
  /// of [plan]'s lines is a partner's (D20) — a pass for someone who never
  /// paired reads no pairing key. Null on a failed read: the line then says
  /// the localized stand-in, never an unarmed digest.
  static Future<String?> _partnerNameFor(
    List<PlannedDigest> plan,
    SettingsService settings,
  ) async {
    final anyPartner = plan.any(
      (fire) => fire.entries.any((o) => o.event.fromPartner),
    );
    if (!anyPartner) return null;
    try {
      return (await settings.getPairingSettings()).partnerName;
    } catch (e) {
      debugPrint('[AlertScheduler] partner name failed: $e');
      return null;
    }
  }

  /// One digest entry's payload: every word its notification shows, written
  /// here on the UI isolate in the binding's language and on its clock —
  /// the background never formats a day — and the avatar of the one category
  /// it lists. A digest over several categories, or over all, wears none:
  /// no one category's colour speaks for it.
  ///
  /// [report] is a report digest's fold of its span, null until the span
  /// has reached its last day. Wording it shares the fold's fallback: words
  /// that throw degrade to the ready line, never to a pass aborted with the
  /// entries after this one unarmed. [currency] is the pass's read of the
  /// ledger's, in which the report's amounts are written; [partnerName] the
  /// stored pairing's, which a partner's line names.
  AlertPayload _payloadForDigest(
    PlannedDigest fire,
    int osId,
    CalendarWeekStart weekStart, {
    required ({String symbol, bool suffix}) currency,
    required ShareAlerts shareAlerts,
    String? partnerName,
    CalendarReport? report,
  }) {
    final labels = _gateway.labels;
    final strings = labels.strings;
    DigestNotificationContent wordsOf(CalendarReport? report) =>
        digestNotificationContent(
          fire,
          strings,
          labels,
          categoryLabel: (id) => CalendarCategories.labelOf(
            CalendarCategories.resolve(id),
            strings,
          ),
          weekStart: weekStart,
          report: report,
          currencySymbol: currency.symbol,
          currencySuffix: currency.suffix,
          partnerName: partnerName,
          shareAlerts: shareAlerts,
        );
    DigestNotificationContent content;
    try {
      content = wordsOf(report);
    } catch (e, st) {
      if (report == null) rethrow;
      debugPrint('[AlertScheduler] report words failed: $e\n$st');
      content = wordsOf(null);
    }
    // The list the planner scanned by: a report's tap and tint carry its
    // own part alone, whatever its stored list still names (D15).
    final counted = CategoryAllowlist.forDigest(
      fire.digest.cadence,
      fire.digest.categoryIds,
    );
    final categoryIds = counted.toList()..sort();
    // The one listed category it ticks, as its title names it.
    final single = CategoryAllowlist.soleTicked(
      counted,
      partnerListed: digestListsPartner(fire.digest.cadence, shareAlerts),
    );
    return AlertPayload(
      database: _databaseName,
      eventId: '',
      alertId: fire.digest.id,
      dayUtcMs: fire.spanStart.millisecondsSinceEpoch,
      osId: osId,
      mode: AlertMode.notify,
      title: content.title,
      timeLabel: labels.timeLabel(fire.fireAt),
      categoryId: single?.id ?? '',
      fireAtMs: fire.fireAt.millisecondsSinceEpoch,
      tintValue: single?.colorValue,
      glyphKey: single?.iconKey,
      languageCode: labels.languageCode,
      isDigest: true,
      digestId: fire.digest.id,
      spanStartMs: fire.spanStart.millisecondsSinceEpoch,
      spanEndMs: fire.spanEnd.millisecondsSinceEpoch,
      categoryIdsCsv: categoryIds.join(','),
      digestText: content.text,
      digestLines: content.lines,
      digestSummary: content.summary,
      page: fire.digest.cadence.isReport ? AlertPayload.reportPage : null,
    );
  }

  /// The report of [fire]'s span from its last day on (date-only [now] on
  /// or after `spanEnd`, D43), else null — the two-fires-ahead arm runs
  /// before next week has happened, and its words wait for a later pass.
  ///
  /// Folded **as of the day after the span** (D45), whenever the pass runs:
  /// on the last day itself an unmarked assume-present session would still
  /// be pending (D31), and most users never mark the sessions they went to,
  /// so a Sunday pass would arm Monday's words one session short with
  /// nothing to refold them. From the fire's side the event's own default
  /// decides the last day exactly as a pass after midnight would, and a
  /// later mark still rewrites the words through the signature. A fold that
  /// throws degrades to the generic line rather than the whole pass.
  static CalendarReport? _closedReport(
    PlannedDigest fire, {
    required List<CalendarEvent> events,
    required DateTime now,
    required CalendarWeekStart weekStart,
    required CalendarReportService service,
  }) {
    final today = DateTime.utc(now.year, now.month, now.day);
    if (today.isBefore(fire.spanEnd)) return null;
    final end = fire.spanEnd;
    try {
      return service.report(
        ReportRequest(
          span: (start: fire.spanStart, end: end),
          // The report's part alone: a list stored on another device, or
          // before the editor normalised it, may hold the partner's (D15).
          categoryIds: CategoryAllowlist.forReport(fire.digest.categoryIds),
          events: events,
          today: DateTime.utc(end.year, end.month, end.day + 1),
          weekStart: weekStart,
        ),
      );
    } catch (e, st) {
      debugPrint('[AlertScheduler] report fold failed: $e\n$st');
      return null;
    }
  }

  /// The notices of [plan] that have something to say, each with the
  /// judgment its words are made of (record §4.11). Judged through one
  /// [CalendarCheckReportService], the plan's checks listed together so they
  /// share their samples; the engine judges, nothing is counted here.
  ///
  /// Left out: a notice whose period is not judged (the check stopped, or
  /// the period is before its first); a result whose period is left out
  /// (N) or still to come — a result on its period's last day says what
  /// the row says that day, the running words included
  /// ([PlannedCheckNotice.judgedAsOf]); a reminder unless its period is
  /// then open with an "at least" rule not yet met — nothing is left to do
  /// once it is secured or lost, or when it holds only "at most" rules. A
  /// judgment that throws leaves its notice out, never the pass.
  ///
  /// In the app a turn of the event loop is given between two judgments, so
  /// a frame can run: ten yearly checks are forty judgments and their
  /// streaks. And each judgment reads its texts in slices (AZ): a pattern
  /// that stays just under its budget on long notes would otherwise hold
  /// the isolate for seconds, so a slice ends once `CheckMetrics.readSlice`
  /// is up and a turn is given before the next. A pass with no app has no
  /// frame to wait for and reads each judgment in one piece.
  Future<Map<PlannedCheckNotice, _CheckJudgment>> _judgeCheckNotices(
    List<PlannedCheckNotice> plan, {
    required List<CalendarEvent> events,
    required CalendarWeekStart weekStart,
  }) async {
    final judged = <PlannedCheckNotice, _CheckJudgment>{};
    if (plan.isEmpty) return judged;
    final service = CalendarCheckReportService();
    final listed = [
      ...{for (final fire in plan) fire.check.id: fire.check}.values,
    ];
    for (final (i, fire) in plan.indexed) {
      if (i > 0 && !awayFromApp) await _nextTurn();
      try {
        _CheckJudgment? judge() => _judgeCheckNotice(
          fire,
          service,
          events: events,
          weekStart: weekStart,
          listed: listed,
        );
        final _CheckJudgment? judgment;
        if (awayFromApp) {
          judgment = judge();
        } else {
          final read = CheckSlicedRead(judge);
          while (!_readSlice(read)) {
            await _nextTurn();
          }
          judgment = read.answer;
        }
        if (judgment != null) judged[fire] = judgment;
      } catch (e, st) {
        debugPrint('[AlertScheduler] check judgment failed: $e\n$st');
      }
    }
    return judged;
  }

  /// One slice of [read], over once `CheckMetrics.readSlice` has gone by on
  /// [_sliceClock]; true once its answer is whole.
  bool _readSlice<T>(CheckSlicedRead<T> read) {
    final started = _sliceClock();
    return read.advance(
      () => _sliceClock() - started >= CheckMetrics.readSlice,
    );
  }

  /// [fire]'s judgment as of [PlannedCheckNotice.judgedAsOf], or null when
  /// it has nothing to say ([_judgeCheckNotices]).
  static _CheckJudgment? _judgeCheckNotice(
    PlannedCheckNotice fire,
    CalendarCheckReportService service, {
    required List<CalendarEvent> events,
    required CalendarWeekStart weekStart,
    required List<CalendarCheck> listed,
  }) {
    final input = CheckReportInput(
      events: events,
      today: fire.judgedAsOf,
      weekStart: weekStart,
    );
    final period = service.period(fire.check, fire.periodStart, input);
    if (period == null) return null;
    switch (fire.notice) {
      case CheckNoticeKind.result:
        // As of the fire day: decided, or on the last day still open.
        if (period.state == CheckPeriodState.excused ||
            period.state == CheckPeriodState.future) {
          return null;
        }
        // A running period adds to the run once it is secured (O).
        final kept = period.state == CheckPeriodState.kept;
        return (
          period: period,
          streak: kept ? service.streak(fire.check, input, listed: listed) : 0,
        );
      case CheckNoticeKind.reminder:
        final toDo =
            period.state == CheckPeriodState.open &&
            period.rules.any(
              (rule) =>
                  rule.rule.comparison == CheckComparison.atLeast &&
                  rule.state == CheckRuleState.open,
            );
        return toDo ? (period: period, streak: 0) : null;
    }
  }

  /// One check notice's payload, a digest's in every field the digests'
  /// path reads: its words from [judgment] in the binding's language, its
  /// page and its check for the tap, and the tint and glyph of the category
  /// the check's first rule wears on its rows — none for "Every category" or
  /// a category gone.
  ///
  /// Words that throw degrade to the period's state word under the name the
  /// row shows, when the labels can still give it — else the check's own
  /// name, else "Check" — never to a pass aborted with the entries after
  /// this one unarmed. The title degrades apart from the text: one bad
  /// string in a verdict must not cost an unnamed check its name.
  AlertPayload _payloadForCheckNotice(
    PlannedCheckNotice fire,
    int osId,
    _CheckJudgment judgment, {
    required CheckLabels Function() labels,
  }) {
    final alertLabels = _gateway.labels;
    final strings = alertLabels.strings;
    final check = fire.check;
    DigestNotificationContent content;
    CalendarCategory? category;
    try {
      final words = labels();
      content = calendarCheckNotificationContent(
        fire,
        words,
        period: judgment.period,
        streak: judgment.streak,
      );
      final rule = check.rules.isEmpty ? null : check.rules.first;
      final id = rule == null ? null : words.firstCategoryId(rule);
      category = id == null ? null : CalendarCategories.byId(id);
    } catch (e, st) {
      debugPrint('[AlertScheduler] check words failed: $e\n$st');
      String title;
      try {
        title = checkNoticeTitleOf(check, labels());
      } catch (_) {
        final own = checkNoticeTitle(check.name);
        title = own.isEmpty ? strings.calendarCheckUnnamed : own;
      }
      content = DigestNotificationContent(
        title: title,
        text: switch (judgment.period.state) {
          CheckPeriodState.kept => strings.calendarCheckStateKept,
          CheckPeriodState.missed => strings.reportGoalMissed,
          _ => strings.calendarCheckStateOpen,
        },
      );
    }
    return AlertPayload(
      database: _databaseName,
      eventId: '',
      alertId: fire.alertId,
      dayUtcMs: fire.periodStart.millisecondsSinceEpoch,
      osId: osId,
      mode: AlertMode.notify,
      title: content.title,
      timeLabel: alertLabels.timeLabel(fire.fireAt),
      categoryId: category?.id ?? '',
      fireAtMs: fire.fireAt.millisecondsSinceEpoch,
      tintValue: category?.colorValue,
      glyphKey: category?.iconKey,
      languageCode: alertLabels.languageCode,
      isDigest: true,
      spanStartMs: fire.periodStart.millisecondsSinceEpoch,
      spanEndMs: fire.periodEnd.millisecondsSinceEpoch,
      digestText: content.text,
      digestLines: content.lines,
      digestSummary: content.summary,
      page: AlertPayload.checksPage,
      checkId: check.id,
    );
  }

  /// One alert of one event by id, or null once it has been removed. A plain
  /// loop over an unmodifiable list of at most five.
  ///
  /// With [event], an alert it inherits from its category is found too
  /// (**v42**) — by `EventAlerts.effectiveFor`, so an inherited alert the
  /// event's own one shadows, or one the event opted out of, is gone here as
  /// it is from the plan.
  static EventAlert? _alertOf(
    String eventId,
    String alertId, {
    CalendarEvent? event,
  }) {
    for (final candidate in EventAlerts.alertsFor(eventId)) {
      if (candidate.id == alertId) return candidate;
    }
    if (event == null) return null;
    for (final candidate in EventAlerts.effectiveFor(event)) {
      if (candidate.id == alertId) return candidate;
    }
    return null;
  }

  // ── Serialization ────────────────────────────────────────────────────

  Future<T> _serialize<T>(Future<T> Function() write) async {
    final previous = _writes;
    final done = Completer<void>();
    _writes = done.future;
    if (previous != null) {
      try {
        await previous;
      } catch (_) {
        // Already surfaced to whoever issued it; one failure must not stop
        // the queue.
      }
    }
    try {
      return await write();
    } finally {
      done.complete();
      registryRevision.value++;
    }
  }
}

/// What a check notice's words are made of: its period judged as of the
/// notice's day, and the run kept back from then (0 but after a kept
/// period).
typedef _CheckJudgment = ({CheckPeriodResult period, int streak});

/// What [AlertScheduler._readPlanSources] read for one plan outside a pass.
typedef _PlanSources = ({
  List<CalendarEvent> events,
  AlertSettings settings,
  ShareAlerts shareAlerts,
});
