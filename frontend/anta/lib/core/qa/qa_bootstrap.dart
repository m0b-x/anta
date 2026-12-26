import 'dart:io';

import 'package:alarm/alarm.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../constants/alert_constants.dart';
import '../../services/alert_gateway.dart';
import '../../services/auth_service.dart';
import '../../services/backup_service.dart';
import '../../services/settings_service.dart';
import '../di/injection.dart';
import 'qa_alert_quiet.dart';
import 'qa_mode.dart';

/// Imports a full-backup JSON document and reports whether it succeeded and
/// a one-line description of what happened, for the `[qa]` log.
typedef QaSeedImporter =
    Future<(bool ok, String message)> Function(String json);

/// One `[qa]` line, typed: what it was about, whether it went well, and the
/// wording that was printed. The driver branches on [ok], never on the text.
class QaLogEntry {
  const QaLogEntry(this.kind, this.ok, this.message);

  final String kind;
  final bool ok;
  final String message;

  Map<String, Object?> toJson() => {'kind': kind, 'ok': ok, 'message': message};
}

/// Marker-file driven startup hooks for the automation build.
///
/// The driver on the other side of this owns no app code: it drops a file into
/// the documents directory and relaunches. [applyResetMarker] gives it a clean
/// database, [applySeedMarker] gives it a known one, and [applyOnboardingSkip]
/// keeps a reset run from landing on the first-run pages.
///
/// Every collaborator is injected so the whole class runs against a temp
/// directory and fakes in tests; [beforeDependencies] and [afterDependencies]
/// are the two calls `main()` makes, and both are compiled out of a build that
/// does not define `ANTA_QA`.
class QaBootstrap {
  QaBootstrap({
    required this.documentsPath,
    required this.clearPreferences,
    required this.importSeed,
    required this.isOnboardingCompleted,
    required this.markOnboardingCompleted,
    required this.signOut,
    this.quietAlerts,
    this.databaseName = QaMode.databaseName,
    this.skipOnboarding = QaMode.skipOnboarding,
    this.signOutOnReset = QaMode.useFirebaseEmulator,
    this.enabled = true,
  });

  /// Directory the markers live in — `getApplicationDocumentsDirectory()` in
  /// the app, which on Android is
  /// `/data/user/0/com.alexzamfir.anta/app_flutter`.
  final String documentsPath;

  /// Wipes the QA preference namespace. Separate from this class because the
  /// plugin's prefix has to be set before anything reads preferences.
  final Future<void> Function() clearPreferences;

  final QaSeedImporter importSeed;

  final Future<bool> Function() isOnboardingCompleted;

  final Future<void> Function() markOnboardingCompleted;

  /// Database the reset deletes. Never the owner's `gym_notes`.
  final String databaseName;

  final bool skipOnboarding;

  /// Ends the install's Firebase session — `AuthService.signOut` in the app.
  final Future<void> Function() signOut;

  /// Whether a reset also signs out. A Firebase session lives outside the
  /// database and the preferences a reset clears, so on the emulator build a
  /// reseeded run would otherwise open on the last pass's account — against
  /// a restarted Auth emulator a bare uid that behaves offline. Only that
  /// build: a QA build without the emulator never reaches Firebase.
  final bool signOutOnReset;

  /// Ends what the alert tier still holds from the last run —
  /// `quietQaAlerts` in the app — and answers the `[qa]` line's wording.
  /// A ring in progress outlives the database a reset deletes, so without it
  /// a reset launch could open on the last run's alarm page. Null quiets
  /// nothing.
  final Future<String> Function()? quietAlerts;

  /// Whether [applyResetMarker] fired in this process, which is what makes a
  /// launch fresh for [applyResetSignOut].
  bool _resetApplied = false;

  /// False turns every hook into a no-op, which is what a non-QA build is.
  final bool enabled;

  /// Every `[qa]` line this process has printed, in order, so the driver can
  /// read them back over the VM service instead of scraping a device log.
  static final List<String> log = <String>[];

  /// The same lines, typed, so the driver can tell a failed seed from a
  /// successful one without matching on wording.
  static final List<QaLogEntry> entries = <QaLogEntry>[];

  static void _say(String kind, bool ok, String message) {
    log.add(message);
    entries.add(QaLogEntry(kind, ok, message));
    debugPrint('[qa] $message');
  }

  /// `SharedPreferences.setPrefix` plus the reset marker.
  ///
  /// Runs before `configureDependencies()`, because the first thing the
  /// dependency graph does is open the active database — and which database
  /// that is comes out of preferences.
  static Future<void> beforeDependencies() async {
    if (!QaMode.enabled) return;
    namespacePreferences();
    await (await _forApp()).applyResetMarker();
  }

  /// [beforeDependencies]'s first half alone, for an isolate that starts
  /// with no app — the check that runs with the app closed: it must read
  /// the QA build's own preferences, and with them its own database, and
  /// must leave the markers to the launch they were dropped for.
  ///
  /// Once per isolate, and before anything in it opens the preferences:
  /// the plugin's `setPrefix` throws after the isolate's first
  /// `getInstance()`. Each place that may be the isolate's first touch
  /// calls this, so every call after the one that took is nothing
  /// ([prefixOnce]) — called again as it was, the run's later steps and
  /// the app's own isolate threw on every one (device pass, 2026-11-14). A
  /// first call that comes too late still throws: a QA build reading the
  /// un-prefixed store is a defect to see.
  static void namespacePreferences() {
    if (!QaMode.enabled) return;
    prefixOnce(() => SharedPreferences.setPrefix(QaMode.preferencesPrefix));
  }

  static bool _prefixed = false;

  /// [namespacePreferences]'s rule over [setPrefix], apart from the
  /// compile-time switch a suite cannot turn on: asked until it has
  /// succeeded once in this isolate, never after.
  @visibleForTesting
  static void prefixOnce(void Function() setPrefix) {
    if (_prefixed) return;
    setPrefix();
    _prefixed = true;
  }

  @visibleForTesting
  static void debugForgetPrefixed() => _prefixed = false;

  /// The reset's sign-out, the seed marker and the onboarding skip. Runs
  /// after `configureDependencies()`, since importing a backup needs the
  /// services that `BackupService` resolves and signing out needs the bound
  /// `AuthService`.
  static Future<void> afterDependencies() async {
    if (!QaMode.enabled) return;
    final bootstrap = await _forApp();
    await bootstrap.applyResetSignOut();
    // Before the seed, whose reconcile arms the new run's alarms.
    await bootstrap.applyResetQuiet();
    await bootstrap.applySeedMarker();
    await bootstrap.applyOnboardingSkip();
  }

  static QaBootstrap? _appInstance;

  /// Clears the QA preference namespace, sparing the `alarm` package's own
  /// entries.
  ///
  /// That package keeps its Dart-side list of armed alarms in the same
  /// `SharedPreferences` — and therefore under the same QA prefix — while its
  /// native store re-arms them on every start. Wiping the list leaves alarms
  /// in AlarmManager that `Alarm.getAlarms()` no longer reports, so the
  /// reconcile's OS-truth pass can never cancel them and a previous run's
  /// alarm rings days later (emulator pass, 2026-09-17). Kept, they are
  /// platform entries naming the QA database that the fresh plan does not
  /// contain, which is exactly what the first reconcile cancels.
  ///
  /// So the reset's order is: this wipe, which leaves what names the
  /// platform's entries; the dependencies, which build the gateway; then
  /// the quiet ([applyResetQuiet]), which cancels by those names and — for
  /// an alarm the list has lost all the same — by the notice that still
  /// names it (`quietQaAlerts`).
  @visibleForTesting
  static Future<void> clearQaPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().toList()) {
      if (key.startsWith(kAlarmPluginStoragePrefix)) continue;
      await prefs.remove(key);
    }
  }

  /// The production wiring, built once and reused by both hooks.
  static Future<QaBootstrap> _forApp() async {
    final existing = _appInstance;
    if (existing != null) return existing;
    final documents = (await getApplicationDocumentsDirectory()).path;
    return _appInstance = QaBootstrap(
      documentsPath: documents,
      clearPreferences: clearQaPreferences,
      importSeed: (json) async {
        final backup = await BackupService.getInstance();
        final result = await backup.importFromJson(json);
        return result.success
            ? (
                true,
                'imported ${result.foldersImported} folders, '
                    '${result.notesImported} notes',
              )
            : (false, 'import failed: ${result.error}');
      },
      isOnboardingCompleted: () async =>
          (await SettingsService.getInstance()).isOnboardingCompleted(),
      markOnboardingCompleted: () async =>
          (await SettingsService.getInstance()).setOnboardingCompleted(true),
      signOut: () => getIt<AuthService>().signOut(),
      quietAlerts: () {
        final notifications = FlutterLocalNotificationsPlugin();
        return quietQaAlerts(
          gateway: getIt<AlertGateway>(),
          databaseName: QaMode.databaseName,
          shown: () async {
            // Only Android posts alert notifications a launch can inherit.
            if (!Platform.isAndroid) return const [];
            return [
              for (final shown in await notifications.getActiveNotifications())
                if (shown.id != null)
                  (id: shown.id!, tag: shown.tag, payload: shown.payload),
            ];
          },
          pending: () async {
            if (!Platform.isAndroid) return const [];
            return [
              for (final request
                  in await notifications.pendingNotificationRequests())
                (id: request.id, tag: null, payload: request.payload),
            ];
          },
          listed: () async => [
            for (final alarm in await Alarm.getAlarms()) alarm.id,
          ],
          dismiss: (shown) =>
              notifications.cancel(id: shown.id, tag: shown.tag),
        );
      },
    );
  }

  /// Deletes the QA database and clears the QA preference namespace when the
  /// reset marker is present, then removes the marker. Returns whether it
  /// fired.
  Future<bool> applyResetMarker() async {
    if (!enabled) return false;

    final marker = File(p.join(documentsPath, QaMode.resetMarker));
    if (!await marker.exists()) return false;

    if (isOwnerDatabase(databaseName)) {
      _say(
        'reset',
        false,
        'reset refused: ANTA_QA_DB is "$databaseName", '
            'which is the owner database',
      );
      await _deleteQuietly(marker);
      return false;
    }

    await clearPreferences();

    final base = p.join(documentsPath, _databaseDirectory, '$databaseName.db');
    for (final suffix in const ['', '-wal', '-shm', '-journal']) {
      await _deleteQuietly(File('$base$suffix'));
    }

    await _deleteQuietly(marker);
    _resetApplied = true;
    _say('reset', true, 'reset: cleared preferences and $databaseName.db');
    return true;
  }

  /// Signs out when this launch applied the reset marker on a build that
  /// signs out on reset, so every reseeded run opens signed out. A failed
  /// sign-out is logged, never thrown: the page then shows the stale account,
  /// which the flow's first expectation reports. Returns whether it signed
  /// out.
  Future<bool> applyResetSignOut() async {
    if (!enabled || !signOutOnReset || !_resetApplied) return false;
    try {
      await signOut();
      _say('signout', true, 'signed out of the emulator account');
      return true;
    } catch (e) {
      _say('signout', false, 'sign-out threw $e');
      return false;
    }
  }

  /// Runs [quietAlerts] when this launch applied the reset marker, so a reset
  /// run opens with no ring, no stored alarm and no alert notification left
  /// from the run before. A quiet that throws is logged, never thrown: the
  /// harness's own count then reports the guest as not quiet. Returns whether
  /// it ran to the end.
  Future<bool> applyResetQuiet() async {
    final quiet = quietAlerts;
    if (!enabled || !_resetApplied || quiet == null) return false;
    try {
      _say('quiet', true, 'quiet: ${await quiet()}');
      return true;
    } catch (e) {
      _say('quiet', false, 'quiet threw $e');
      return false;
    }
  }

  /// Imports the seed marker's contents, then removes the marker — including
  /// when the import throws, so a bad fixture costs one launch rather than
  /// every launch after it.
  ///
  /// Refused on the owner's database like the reset, and apart from it: a
  /// seed left without a reset would otherwise be imported into it.
  Future<void> applySeedMarker() async {
    if (!enabled) return;

    final marker = File(p.join(documentsPath, QaMode.seedMarker));
    if (!await marker.exists()) return;

    if (isOwnerDatabase(databaseName)) {
      _say(
        'seed',
        false,
        'seed refused: ANTA_QA_DB is "$databaseName", '
            'which is the owner database',
      );
      await _deleteQuietly(marker);
      return;
    }

    try {
      final json = await marker.readAsString();
      final (ok, message) = await importSeed(json);
      _say('seed', ok, 'seed: $message');
    } catch (e) {
      _say('seed', false, 'seed: threw $e');
    } finally {
      await _deleteQuietly(marker);
    }
  }

  /// Marks onboarding completed so a reset run opens straight on the folder
  /// root. Mirrors what the onboarding page's "start fresh" does, minus the
  /// UI: `main()` reads the flag afterwards and takes the returning-user path,
  /// which is also what unseals navigation recording.
  Future<bool> applyOnboardingSkip() async {
    if (!enabled || !skipOnboarding) return false;
    if (await isOnboardingCompleted()) return false;
    await markOnboardingCompleted();
    _say('onboarding', true, 'onboarding marked completed');
    return true;
  }

  static Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (e) {
      _say('cleanup', false, 'could not delete ${file.path}: $e');
    }
  }

  /// The on-disk directory every database lives in. Load-bearing runtime path.
  static const String _databaseDirectory = 'gym_notes';

  /// Whether [name] is the database a non-QA build opens by default, which no
  /// QA launch may reset or seed. In any case: the file systems of macOS and
  /// Windows open the same file for `GYM_NOTES`.
  static bool isOwnerDatabase(String name) =>
      name.toLowerCase() == _ownerDatabaseName;

  static const String _ownerDatabaseName = 'gym_notes';
}
