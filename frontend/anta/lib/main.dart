import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' show AppExitResponse;
import 'bloc/app_settings/app_settings_bloc.dart';
import 'bloc/calendar/calendar_bloc.dart';
import 'bloc/optimized_folder/optimized_folder_bloc.dart';
import 'bloc/optimized_note/optimized_note_bloc.dart';
import 'bloc/counter/counter_bloc.dart';
import 'bloc/import_export/import_export_bloc.dart';
import 'bloc/markdown_bar/markdown_bar_bloc.dart';
import 'constants/app_colors.dart';
import 'constants/app_constants.dart';
import 'constants/app_icon_sizes.dart';
import 'constants/app_spacing.dart';
import 'constants/app_theme.dart';
import 'core/di/injection.dart';
import 'core/mac_layout.dart';
import 'core/qa/qa_bootstrap.dart';
import 'core/qa/qa_mode.dart';
import 'core/qa/qa_overrides.dart';
import 'database/database.dart';
import 'models/alert_payload.dart';
import 'models/calendar_event.dart';
import 'pages/alarm_page.dart';
import 'pages/optimized_folder_content_page.dart';
import 'pages/onboarding_page.dart';
import 'repositories/note_repository.dart';
import 'services/alert_gateway.dart';
import 'services/alert_removal_notice.dart';
import 'services/alert_scheduler.dart';
import 'services/alert_skip_notice.dart';
import 'services/app_exit_flush.dart';
import 'services/app_navigator.dart';
import 'services/body_search_indexer.dart';
import 'services/calendar_event_service.dart';
import 'services/check_open_notice.dart';
import 'services/counter_service.dart';
import 'services/database_manager.dart';
import 'services/database_replacing.dart';
import 'services/device_state.dart';
import 'services/firebase_bootstrap.dart';
import 'services/import_export_service.dart';
import 'services/label_appearance_service.dart';
import 'services/lock_screen_state.dart';
import 'services/mac_window.dart';
import 'services/navigation_history_service.dart';
import 'services/pending_navigation.dart';
import 'services/permission_service.dart';
import 'services/quit_guard.dart';
import 'services/session_chip.dart';
import 'services/settings_service.dart';
import 'services/shared_refresh/shared_refresh_app.dart';
import 'services/shell_controller.dart';
import 'services/sidebar_hidden.dart';
import 'services/text_zoom.dart';
import 'services/unsaved_work_registry.dart';
import 'services/window_insets_resync.dart';
import 'widgets/app_bootstrap.dart';
import 'widgets/app_dialogs.dart';
import 'widgets/app_menu_bar.dart';
import 'widgets/app_shell.dart';
import 'widgets/app_system_bars.dart';
import 'widgets/app_text_zoom.dart';
import 'widgets/key_focus_lines.dart';
import 'widgets/keyboard_inset_guard.dart';
import 'widgets/lock_screen_curtain.dart';
import 'widgets/mac_title_bar_area.dart';
import 'widgets/permission_prompt_dialog.dart';
import 'widgets/second_click_area.dart';
import 'widgets/share_notice_listener.dart';

export 'widgets/app_system_bars.dart' show AppSystemBars;

const Duration _launchIntentPatience = Duration(seconds: 5);

/// How long launch waits to hear whether the lock screen is up. One channel
/// round trip to an activity that is already running; the bound only exists
/// so a platform that never answers cannot hold the first frame.
const Duration _lockScreenPatience = Duration(seconds: 2);

/// The pauses between the lock-screen reads that follow a resume — see
/// `_MyAppState._settleLockScreen`. An unlock animation is a few hundred
/// milliseconds; the last read is well past it.
const List<Duration> _lockScreenRechecks = <Duration>[
  Duration.zero,
  Duration(milliseconds: 400),
  Duration(seconds: 1),
  Duration(seconds: 2),
];

/// Learns whether the app is starting on top of a lock screen, **before the
/// first frame**.
///
/// An alarm that rings in a dead process starts the app above the keyguard,
/// and the alarm page only arrives once the gateway has found the ring. Every
/// frame until then would otherwise be the home page — or the restored note —
/// on a locked phone. `LockScreenCurtain` covers those frames, and it can only
/// do that from frame one if the answer is in hand before `runApp`.
Future<void> _primeLockScreenState() async {
  final AlertGateway gateway;
  try {
    gateway = getIt<AlertGateway>();
  } catch (e) {
    debugPrint('[main] no AlertGateway to ask about the lock screen: $e');
    return;
  }
  LockScreenState.instance.query = gateway.isLockScreenUp;
  await LockScreenState.instance.refresh().timeout(
    _lockScreenPatience,
    onTimeout: () {},
  );
}

/// Localizations for a surface that has no [BuildContext] to resolve them
/// from. Falls back to English when the device locale is not one of ours, and
/// to `null` when even that fails, so the caller can use plain literals.
AppLocalizations? _errorLocalizations() {
  try {
    final device = WidgetsBinding.instance.platformDispatcher.locale;
    final supported = AppLocalizations.supportedLocales.any(
      (locale) => locale.languageCode == device.languageCode,
    );
    return lookupAppLocalizations(
      supported ? Locale(device.languageCode) : const Locale('en'),
    );
  } catch (_) {
    return null;
  }
}

/// Replacement for Flutter's default [ErrorWidget].
///
/// In release the default is a textless [RenderErrorBox] that expands to fill
/// its parent, so a build exception inside a bottom sheet renders as a blank,
/// unresponsive sheet. This one says what happened, stays as small as its own
/// content, and hit-tests nothing outside that box.
///
/// It runs with no inherited theme or directionality guaranteed, so both are
/// supplied here and every colour is explicit.
Widget buildAppErrorWidget(FlutterErrorDetails details) {
  final l10n = _errorLocalizations();
  final raw = details.exceptionAsString();
  final error = raw.length > AppConstants.errorDetailLimit
      ? '${raw.substring(0, AppConstants.errorDetailLimit)}…'
      : raw;
  final title =
      l10n?.renderErrorTitle ?? 'This part of the screen could not be drawn';
  final detail = l10n?.renderErrorDetail(error) ?? 'Details: $error';

  return Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Material(
          color: AppColors.deleteAction.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppSpacing.sm),
          child: DefaultTextStyle(
            style: const TextStyle(
              fontSize: 12,
              height: 1.3,
              color: AppColors.deleteAction,
              decoration: TextDecoration.none,
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: AppIconSizes.tiny,
                        color: AppColors.deleteAction,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                            color: AppColors.deleteAction,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  SelectableText(
                    detail,
                    maxLines: 4,
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.3,
                      color: AppColors.deleteAction,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Keeps Flutter's own reporting and adds a single logcat line, which is the
/// only place a release build surfaces anything at all.
void installErrorHooks() {
  ErrorWidget.builder = buildAppErrorWidget;
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    final where = details.context == null ? '' : ' while ${details.context}';
    debugPrint(
      '[anta][${details.library ?? 'flutter'}]$where: '
      '${details.exceptionAsString()}',
    );
  };
}

/// Opens the database through [open] for launch, and completes once it is
/// open. [AppBootstrap]'s updating state is shown through [show] (`runApp`
/// in the app) only if the open runs a migration; a failed open shows its
/// failed state, so launch waits on a message rather than a blank frame, and
/// its Retry shows the opening state and runs [open] again. A failed open
/// leaves no instance behind (`AppDatabase.getInstance` drops its memo), so
/// the retry starts clean. The upgrade hook stays set after a success:
/// the caller clears it once the services that could open a database are up.
Future<void> openDatabaseForLaunch({
  required Future<Object> Function() open,
  void Function(Widget app) show = runApp,
}) async {
  var attempt = 0;
  while (true) {
    AppDatabase.onUpgradeStarting = () => show(const AppBootstrap.updating());
    try {
      await open();
      return;
    } catch (e, st) {
      AppDatabase.onUpgradeStarting = null;
      debugPrint('[main] database open failed: $e\n$st');
      final retry = Completer<void>();
      show(
        AppBootstrap.failed(
          e,
          attempt: ++attempt,
          onRetry: () {
            if (!retry.isCompleted) retry.complete();
          },
        ),
      );
      await retry.future;
      show(const AppBootstrap.opening());
    }
  }
}

/// What a close of the Mac's window waits for, and any other way it is hidden
/// starts. Only what is unsaved, unlike a quit: the app runs on behind a
/// hidden window, and with it every other debounced write. Before the services
/// are up nothing can be unsaved.
Future<void> _writeUnsaved() async {
  if (!getIt.isRegistered<UnsavedWorkRegistry>()) return;
  await getIt<UnsavedWorkRegistry>().flushAll();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // First, because the launch can show a frame of its own long before the
  // app's: a migration's, or a failed open's.
  MacLayout.resolve(
    phoneLayout: MacLayout.phoneLayoutRequested(Platform.environment),
  );
  // Here, so that those frames too are drawn clear of the window's buttons,
  // and a close during them is answered.
  if (MacLayout.active) {
    await MacWindow.instance.attach(onClose: _writeUnsaved);
    KeyFocusLines.install();
  }
  // Before anything can open or reset a database: the app's isolate takes
  // its name, and a check still running from before this launch is asked to
  // close the database first. Nothing is awaited when none runs.
  final refreshInFlight = SharedRefreshApp.beginLaunch();
  if (refreshInFlight != null) await refreshInFlight;
  // Namespaces preferences and honours a reset marker before anything opens
  // preferences or a database. Compiled out unless `ANTA_QA` is defined.
  await QaBootstrap.beforeDependencies();
  // A replacement a dead process left marked is over: this launch holds
  // the databases alone, and the check would otherwise never run again.
  await DatabaseReplacing.clearLeftBehind();
  installErrorHooks();
  await initializeDateFormatting();

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );

  // Before Firebase and the services, so a migration is the first thing
  // launch waits on and the only time it shows anything before the app.
  await openDatabaseForLaunch(open: AppDatabase.getInstance);
  // With the device id the open read or made, before anything below reads
  // what describes this device: on a phone the system restored the
  // preferences onto, that state is another phone's.
  await DeviceState.keepTo((await AppDatabase.getInstance()).deviceId);

  // Degrades to local-only rather than blocking launch.
  await initializeFirebaseForSync();

  await configureDependencies();
  AppDatabase.onUpgradeStarting = null;

  await _primeLockScreenState();

  // Imports a seed marker and skips onboarding, so the first frame of a QA run
  // is the folder root over known data. Compiled out unless `ANTA_QA` is
  // defined.
  await QaBootstrap.afterDependencies();

  // Seeds `LabelAppearance.style` before the first frame, so a browser opened
  // straight into the stripe style renders it rather than flashing the dot it
  // defaults to and swapping a frame later.
  await LabelAppearanceService.getInstance();

  // Best-effort sweep of stale exports left in the system temp dir
  // (crashes, denied share dialogs, files from prior installs). Fire
  // and forget so app launch isn't gated on filesystem hygiene.
  unawaited(getIt<ImportExportService>().sweepStaleExports());

  // An import the app died in leaves its temporary copy beside the
  // databases. Awaited, unlike the sweep above: it lists one small directory,
  // and only before the first frame is it certain that no import is running.
  try {
    await (await DatabaseManager.getInstance()).sweepStaleImports();
  } catch (e) {
    debugPrint('[main] import sweep skipped: $e');
  }

  // A check's read forwarded to this isolate waited for the app to be up.
  SharedRefreshApp.launched();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  bool? _showOnboarding;
  bool _didRestoreLocation = false;

  static const _rootBrowser = OptimizedFolderContentPage(
    folderId: null,
    title: 'ANTA',
  );

  /// What the Mac's shell shows; null where the phone's layout is on. Held
  /// here and not by the shell, because the history below records it and a
  /// `navigatorObservers` list cannot grow later.
  final ShellController? _shell = MacLayout.active
      ? ShellController(
          root: _rootBrowser,
          isSidebarHidden: SidebarHidden.instance,
        )
      : null;

  late final NavigationHistoryObserver _navigationHistoryObserver =
      NavigationHistoryObserver(
        getIt<NavigationHistoryService>(),
        shell: _shell,
      );

  /// Coalesces the resume reconcile. A resume often arrives in bursts — an
  /// inset animation, a permission dialog closing — and the pass walks the
  /// whole horizon, so it waits for the app to settle first.
  Timer? _resumeReconcile;

  /// Whether the launch restore has had its turn. An alert tap must land
  /// **above** the remembered location, never underneath it, so nothing is
  /// drained until the replay has been queued.
  bool _navigationReady = false;

  bool _permissionPromptChecked = false;
  bool _alertNavigationSeen = false;
  Future<void>? _launchIntentDrain;

  /// Live subscription to the gateway's ring stream, for as long as the app is.
  StreamSubscription<AlertPayload>? _ringing;

  /// The rings that ended by a route the alarm page did not take: Stop or
  /// Snooze on the notification, the Silence-after timeout, and an entry
  /// cancelled while it rang.
  StreamSubscription<AlertRingEnd>? _ringEnded;

  /// The phone's "next alarm" line opening a warm app (the alarm-clock show
  /// intent); a cold launch by the same intent arrives as the launch intent.
  StreamSubscription<void>? _showAlarms;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PendingNavigationQueue.instance.addListener(_scheduleNavigationDrain);
    _listenForRings();
    _checkOnboarding();
    // Post-frame and unawaited: the launch reconcile reads the calendar's
    // services and the event store and talks to the platform (with nothing
    // that can arm, a few rows and the platform's pending list), and none of
    // that may sit between the user and the first frame. `all`, because a
    // launch is the one moment nothing has
    // told us what changed — a reboot, a force stop, a clock change and a
    // week of skipped occurrences all look the same from here.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_reconcileAlerts(AlertReconcileReason.launch));
      // The body search index catches up in the background, page by page,
      // and again after each database switch.
      BodySearchIndexer.startAfterLaunch();
    });
  }

  @override
  void dispose() {
    _shell?.dispose();
    _resumeReconcile?.cancel();
    unawaited(_ringing?.cancel());
    unawaited(_ringEnded?.cancel());
    unawaited(_showAlarms?.cancel());
    PendingNavigationQueue.instance.removeListener(_scheduleNavigationDrain);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Subscribes to the gateway's rings, and drains the alert the app may have
  /// been launched by.
  ///
  /// Both go through [PendingNavigationQueue] rather than pushing directly: a
  /// ring can arrive while the process is still starting, `AppNavigator`'s
  /// navigator accessor force-unwraps, and the queue is what holds an intent
  /// until there is somewhere to put it — and what dedupes the cold-start tap
  /// the notification plugin delivers twice.
  void _listenForRings() {
    final AlertGateway gateway;
    try {
      gateway = getIt<AlertGateway>();
    } catch (e) {
      debugPrint('[main] no AlertGateway to listen to: $e');
      return;
    }
    _ringing = gateway.ringing.listen(_onRing);
    // The stream has no memory, and on a cold start the gateway can find the
    // ring that launched the app before this subscription exists. Whatever is
    // already ringing was announced to nobody, so it is picked up here; a ring
    // announced from now on arrives through the stream alone.
    gateway.ringingPayloads.forEach(_onRing);
    _ringEnded = gateway.ringEnded.listen((end) {
      unawaited(_settleEndedRing(end));
      // What a ring held back is routed once nothing is ringing.
      _scheduleNavigationDrain();
    });
    _showAlarms = gateway.showAlarms.listen((_) {
      PendingNavigationQueue.instance.enqueue(const OpenAlertsHubIntent());
    });
    _launchIntentDrain = _drainLaunchIntent(gateway);
  }

  void _onRing(AlertPayload payload) {
    // **Before anything else.** The launch reconcile that the ring's own
    // relaunch of the app provokes runs post-frame, and it leaves a row under
    // `kLateFireGrace` late exactly as it found it — in flight, waiting for
    // something to settle it. This is that something; without it the row ages
    // out of the grace window and the next launch reports a "Missed" for a
    // ring the user heard and stopped.
    unawaited(AlertScheduler.markFiredById(payload.osId));
    // A new ring ends the session the last one opened (OS-5).
    unawaited(SessionChip.instance.clear());
    // The page needs a frame to be pushed in, and a paused app produces
    // none until something resumes it: when a ring shows no page, this
    // line says whether that was the reason (OS-3's page-less second
    // ring, seen twice and never explained).
    debugPrint(
      '[main] ring ${payload.osId} queued while '
      '${WidgetsBinding.instance.lifecycleState?.name ?? 'unknown'}, '
      'navigator ready: $_navigationReady',
    );
    PendingNavigationQueue.instance.enqueue(OpenAlarmIntent(payload: payload));
  }

  /// Does for a ring stopped from the platform's notification what the alarm
  /// page's Stop does for one stopped there: settle the registration, re-arm
  /// the event, and carry out A3. With the phone in use Android shows a ring
  /// as a heads-up, so for many alarms this is the only Stop there is.
  ///
  /// An unanswered ring that timed out is settled too, but it acknowledged
  /// nothing, so it removes nothing.
  ///
  /// A switch with no default, on purpose: a cause added to the enum has to
  /// say here what it settles before the app compiles. The one that was not
  /// asked — a cancelled entry read as a dismissal — removed an event with
  /// nobody answering.
  Future<void> _settleEndedRing(AlertRingEnd end) async {
    switch (end.cause) {
      case AlertRingEndCause.dismissed:
        await AlertScheduler.settleEndedRingByPayload(
          end.payload,
          answered: true,
        );
        await AlertAcknowledgement.apply(end.payload);
      case AlertRingEndCause.timedOut:
        await AlertScheduler.settleEndedRingByPayload(
          end.payload,
          answered: false,
        );
      case AlertRingEndCause.snoozed:
        // A native Snooze settles nothing: the plugin re-armed the alarm and
        // recorded the move, and the reconcile is what writes it into the
        // registry — provoked here so the hub shows the snooze now rather
        // than at the next launch.
        await AlertScheduler.reconcileEventById(
          end.payload.eventId,
          AlertReconcileReason.ringHandled,
        );
      case AlertRingEndCause.cancelled:
        // Nothing at all. Whoever cancelled the entry writes down its own
        // reason, and nobody answered the ring: no acknowledgement, no
        // session chip, no removal, no Missed, no registry write. What the
        // ring held back is still routed — the listener drains for every
        // ending.
        break;
    }
  }

  Future<void> _drainLaunchIntent(AlertGateway gateway) async {
    try {
      final intent = await gateway.launchIntent();
      if (intent == null) return;
      if (intent is OpenAlarmIntent) {
        unawaited(AlertScheduler.markFiredById(intent.osId));
      }
      PendingNavigationQueue.instance.enqueue(intent);
    } catch (e) {
      debugPrint('[main] launch intent failed: $e');
    }
  }

  /// Re-derives the alert horizon and makes the platform match it.
  ///
  /// Every failure is swallowed: the scheduler is best-effort by nature — the
  /// permission may be gone, the plugin may throw — and nothing the user is
  /// doing depends on it succeeding right now.
  Future<void> _reconcileAlerts(AlertReconcileReason reason) async {
    try {
      final scheduler = await AlertScheduler.getInstance();
      await scheduler.reconcileAll(reason);
    } catch (e) {
      debugPrint('[main] Alert reconcile (${reason.name}) failed: $e');
    }
  }

  /// `addPostFrameCallback` only *registers* — it never asks for a frame. An
  /// app sitting idle in the foreground is not producing any, so without the
  /// explicit request a ring that arrives then queues its alarm page and the
  /// page appears at the user's next touch, however long the phone has been
  /// ringing by then.
  void _scheduleNavigationDrain() {
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _drainPendingNavigation(),
    );
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Routes the alert taps that arrived while there was nowhere to push them.
  ///
  /// `AppNavigator`'s navigator accessor force-unwraps, so a cold-start tap
  /// has to wait for a navigator to exist; the queue is what holds it, and
  /// [_navigationReady] is what keeps it from landing under the restored
  /// location.
  ///
  /// **While an alarm is ringing, only alarms are routed.** Every other
  /// destination here navigates — pushes a page, or collapses the stack onto
  /// one already open — and either would take the alarm page off the screen
  /// with the phone still ringing and nothing left to stop it with. They stay
  /// queued and are drained when the ring ends.
  void _drainPendingNavigation() {
    if (!_navigationReady) return;
    if (AppNavigator.navigatorKey.currentState == null) return;
    final intents = PendingNavigationQueue.instance.drain(
      where: _isAlertInProgress()
          ? (intent) => intent is OpenAlarmIntent
          : null,
    );
    if (intents.isNotEmpty) _alertNavigationSeen = true;
    for (final intent in intents) {
      switch (intent) {
        case OpenEventIntent():
          unawaited(
            AppNavigator.toCalendarOccurrence(
              day: intent.payload.dayUtc,
              eventId: intent.payload.eventId,
            ),
          );
        case OpenAlarmIntent():
          // A ring that ended before there was a frame to drain into — snoozed
          // or stopped from the plugin's notification while the app sat in
          // the background — has no page to show: one pushed now would offer
          // Stop for a ring that is over, and that Stop would cancel the
          // snooze the user just asked for (OS-2).
          if (!_isRinging(intent.osId)) {
            debugPrint('[main] no page for ${intent.osId}: ring already over');
            continue;
          }
          // Instant, and deliberately unstamped: a restored last location must
          // never reopen a ring that is long over. The push completes when the
          // page is popped — Stop and Snooze end a ring without a `ringEnded`
          // event — which is the other moment held intents can be routed.
          unawaited(
            AppNavigator.rootPushInstant<void>(
              AlarmPage(payload: intent.payload),
            ).whenComplete(_scheduleNavigationDrain),
          );
        case OpenAlertsHubIntent():
          unawaited(AppNavigator.toAlertsFromPlatform());
        case SkipNextFireIntent():
          unawaited(_applySkip(intent.payload));
        case OpenSessionIntent():
          unawaited(_openSession(intent.payload));
        case QuickAlarmIntent():
          unawaited(AppNavigator.toCalendarQuickAlarm());
        case OpenOverviewIntent():
          unawaited(
            AppNavigator.toDigestTarget(
              payload: intent.payload,
              span: intent.span,
            ),
          );
        case OpenCheckIntent():
          unawaited(_openCheck(intent.payload));
      }
    }
  }

  /// Publishes a check notification's tap for the Checks page and opens that
  /// page — the publish first, so the page that mounts, or is already up,
  /// finds it waiting and opens the check once its list has landed; on the Mac
  /// once the way to that page is free
  /// ([AppNavigator.toCalendarChecksFromPlatform]). The notice only holds a
  /// check of the active database; a foreign one still lands on the Checks
  /// page, with nothing opened.
  Future<void> _openCheck(AlertPayload payload) async {
    VoidCallback? publish;
    try {
      final database = (await DatabaseManager.getInstance())
          .getActiveDatabaseName();
      publish = () =>
          CheckOpenNotice.instance.publish(payload, activeDatabase: database);
    } catch (e, st) {
      debugPrint('[main] check not opened: $e\n$st');
    }
    await AppNavigator.toCalendarChecksFromPlatform(publish: publish);
  }

  /// The session chip's second button and its body tap (OS-5): the event's
  /// linked note when it has one and the note is not in the trash, else the
  /// event on its day. The button is labelled by the same lookup
  /// (`SessionChip`), "Open note" or "Open event", so the two cannot
  /// disagree. The event is looked up in the database that is open — a chip
  /// from another database lands on the day alone, like a Skip does.
  Future<void> _openSession(AlertPayload payload) async {
    LinkedSessionNote? note;
    var eventFound = false;
    try {
      final service = await CalendarEventService.getInstance();
      CalendarEvent? event;
      for (final candidate in service.events) {
        if (candidate.id != payload.eventId) continue;
        event = candidate;
        break;
      }
      eventFound = event != null;
      note = await linkedSessionNote(event, getIt<NoteRepository>());
    } catch (e) {
      debugPrint('[main] session note lookup failed: $e');
    }
    if (note != null) {
      await AppNavigator.toNoteFromPlatform(
        folderId: note.folderId,
        noteId: note.noteId,
        metadata: note.metadata,
      );
      return;
    }
    await AppNavigator.toCalendarOccurrence(
      day: payload.dayUtc,
      eventId: eventFound ? payload.eventId : null,
    );
  }

  /// Publishes a notice's Skip for the calendar page and opens the calendar
  /// on the occurrence's day — the publish first, so the page that mounts,
  /// or is already up, finds it waiting. The notice only holds a request for
  /// the active database; a foreign one still lands on its day, with
  /// nothing applied.
  Future<void> _applySkip(AlertPayload payload) async {
    try {
      final manager = await DatabaseManager.getInstance();
      AlertSkipNotice.instance.publish(
        payload,
        activeDatabase: manager.getActiveDatabaseName(),
      );
    } catch (e) {
      debugPrint('[main] skip not applied: $e');
    }
    await AppNavigator.toCalendarOccurrence(day: payload.dayUtc, eventId: null);
  }

  /// Whether the gateway still counts [osId] as ringing. A binding that
  /// cannot say answers yes: showing a page for a ring that is over is the
  /// smaller mistake next to swallowing one that is not.
  bool _isRinging(int osId) {
    try {
      return getIt<AlertGateway>().ringingIds.contains(osId);
    } catch (_) {
      return true;
    }
  }

  /// Re-reads the lock screen after a resume, and keeps asking for a moment
  /// while it still reads locked.
  ///
  /// The activity pushes the state on its own; this is the read that does not
  /// depend on a push having found a handler. The repeats are for an unlock:
  /// the app can be resumed while the keyguard is still animating away and
  /// still answers "locked", and an answer taken then would leave the curtain
  /// over an unlocked app. A phone that really is locked — an alarm page
  /// above the keyguard — costs four round trips and changes nothing.
  Future<void> _settleLockScreen() async {
    for (final wait in _lockScreenRechecks) {
      if (wait > Duration.zero) await Future<void>.delayed(wait);
      if (!mounted) return;
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle != AppLifecycleState.resumed) return;
      await LockScreenState.instance.refresh();
      if (!LockScreenState.instance.locked) return;
    }
  }

  /// Whether anything is ringing at all. A binding that cannot say answers
  /// no: holding every destination back on a guess would leave a tapped
  /// notification doing nothing.
  bool _isAlertInProgress() {
    try {
      return getIt<AlertGateway>().ringingIds.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// The note bodies cached for quick reopening are the app's largest
  /// droppable memory: the OS asking for memory back gets them first.
  @override
  void didHaveMemoryPressure() {
    if (getIt.isRegistered<NoteRepository>()) {
      getIt<NoteRepository>().invalidateAll();
    }
  }

  /// A quit on the desktop: no lifecycle state comes before it, so what the
  /// states below flush is written here, and awaited.
  @override
  Future<AppExitResponse> didRequestAppExit() => answerExitRequest(
    mayQuit: QuitGuard.instance.mayQuit,
    flush: () => flushBeforeAppExit(
      unsavedWork: getIt<UnsavedWorkRegistry>(),
      afterwards: [
        // The live instance, as below.
        () async => CounterService.instanceOrNull?.flush(),
        getIt<NavigationHistoryService>().flush,
      ],
      quitAnyway: () async {
        final context = AppNavigator.navigatorKey.currentContext;
        return context == null || await AppDialogs.confirmQuitAnyway(context);
      },
    ),
  );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      // The live instance, not GetIt's: after a database switch GetIt still
      // holds the one on the closed database, and the taps waiting on the
      // new one would die with the process.
      CounterService.instanceOrNull?.flush();
      // The remembered location is written on a debounce, and this is the
      // moment the whole feature exists for: Android kills paused processes,
      // so a pending stack has to reach SQLite before the window goes away.
      getIt<NavigationHistoryService>().flush();
    }
    // ⌘H, a minimised window and one closed or covered whole: `hidden` is the
    // last state macOS reports, for the engine never sends `paused` there. A
    // phone passes it too, and flushes at the states around it.
    if (MacLayout.active && state == AppLifecycleState.hidden) {
      unawaited(_writeUnsaved());
    }
    // Close the input connection before the OS suspends us. Android can
    // pause the activity mid keyboard inset-animation, and the bottom
    // view inset then stays stuck at the keyboard height on the next
    // resume — the app comes back with a phantom empty strip under the
    // note toolbar. Dismissing the IME while the window is still live
    // lets that animation finish and leaves nothing focused on resume —
    // which is also what lets `KeyboardInsetGuard` tell a stuck inset
    // from a keyboard and drop it for every page at once.
    if (state == AppLifecycleState.paused) {
      FocusManager.instance.primaryFocus?.unfocus();
      SharedRefreshApp.inFront(false);
    }
    // The engine is going with its activity: the app's name goes first, so
    // a check that starts next does not wait on an isolate that is gone.
    if (state == AppLifecycleState.detached) SharedRefreshApp.detached();
    // The resume branch is what makes the horizon roll forward without the
    // user doing anything: a phone left closed for a week comes back with
    // every registration in the past, and this is where they are marked and
    // replanned. It is also what carries a holiday-profile change to the OS,
    // since the rules that read `PublicHolidays` are re-walked here.
    if (state == AppLifecycleState.resumed) {
      SharedRefreshApp.inFront(true);
      // A marker whose removal the store once refused keeps the check away
      // for as long as it stands; with no replacement in flight this takes
      // it off, and with one it does nothing.
      unawaited(DatabaseReplacing.clearLeftBehind());
      unawaited(_settleLockScreen());
      _resumeReconcile?.cancel();
      _resumeReconcile = Timer(const Duration(seconds: 2), () {
        unawaited(_reconcileAlerts(AlertReconcileReason.resumed));
      });
      _scheduleNavigationDrain();
    }
  }

  Future<void> _checkOnboarding() async {
    final settings = await SettingsService.getInstance();
    final completed = await settings.isOnboardingCompleted();
    // Before the home shows, which would else be drawn once at another size,
    // or with a sidebar that then goes.
    if (MacLayout.active) await TextZoom.instance.restore();
    if (MacLayout.active) await DayColumnHidden.instance.restore();
    if (MacLayout.active) await YearColumnHidden.instance.restore();
    if (MacLayout.active) await SidebarHidden.instance.restore();
    if (mounted) {
      setState(() => _showOnboarding = !completed);
    }
    // Reopen the chain the user was in exactly once on cold launch, but only
    // for returning users (skip while onboarding is still showing).
    //
    // `restoreLastLocation` is also what unseals recording, so the onboarding
    // path has to unseal it itself — a first-run user must still have their
    // navigation remembered from here on.
    if (completed && !_didRestoreLocation) {
      _didRestoreLocation = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(
          AppNavigator.restoreLastLocation().whenComplete(
            _promptForPermissions,
          ),
        );
        // Straight after the replay is queued, never before: an alert tap
        // opens on top of the remembered chain, not underneath it.
        _navigationReady = true;
        _drainPendingNavigation();
      });
    } else if (!completed) {
      getIt<NavigationHistoryService>().beginRecording();
      // Onboarding restores nothing, so there is nothing to land above.
      _navigationReady = true;
      _drainPendingNavigation();
    }
  }

  void _onOnboardingComplete() {
    // A restore wrote the language and theme beneath the bloc, which read
    // them once at launch; the navigator's context sits under its provider.
    AppNavigator.navigatorKey.currentContext?.read<AppSettingsBloc>().add(
      const LoadAppSettings(),
    );
    setState(() => _showOnboarding = false);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_promptForPermissions()),
    );
  }

  Future<void> _promptForPermissions() async {
    if (_permissionPromptChecked) return;
    _permissionPromptChecked = true;
    if (QaMode.enabled && !QaMode.permissionPrompt) return;
    try {
      await _launchIntentDrain?.timeout(
        _launchIntentPatience,
        onTimeout: () {},
      );
      if (!mounted) return;
      await PermissionLaunchPrompt.maybeShow(
        service: getIt<PermissionService>(),
        context: () => AppNavigator.navigatorKey.currentContext,
        isInterrupted: _isAlertInFront,
      );
    } catch (e) {
      debugPrint('[main] permission prompt skipped: $e');
    }
  }

  bool _isAlertInFront() => _alertNavigationSeen || _isAlertPending();

  /// An alert ringing, or a tap on one still to be routed to its page —
  /// [_isAlertInFront] without the launch's sticky flag, so what waits on
  /// it (a share notice) is said once the alert has gone.
  bool _isAlertPending() {
    if (!PendingNavigationQueue.instance.isEmpty) return true;
    try {
      return getIt<AlertGateway>().ringingIds.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => AppSettingsBloc()..add(const LoadAppSettings()),
        ),
        BlocProvider(create: (_) => getIt<OptimizedFolderBloc>()),
        BlocProvider(create: (_) => getIt<OptimizedNoteBloc>()),
        BlocProvider(
          create: (_) => getIt<MarkdownBarBloc>()..add(const LoadMarkdownBar()),
        ),
        BlocProvider(
          create: (_) => getIt<CounterBloc>()..add(const LoadCounters()),
        ),
        BlocProvider(create: (_) => getIt<ImportExportBloc>()),
        BlocProvider(
          create: (_) => getIt<CalendarBloc>()..add(const LoadCalendarEvents()),
        ),
      ],
      child: BlocBuilder<AppSettingsBloc, AppSettingsState>(
        builder: (context, settingsState) {
          return MaterialApp(
            navigatorKey: AppNavigator.navigatorKey,
            navigatorObservers: [
              AppNavigator.routeObserver,
              _navigationHistoryObserver,
              ShareNoticeListener.routes,
              if (MacLayout.active) AppMenuBar.routes,
              if (MacLayout.active) SecondClickArea.routes,
            ],
            title: 'ANTA',
            debugShowCheckedModeBanner: false,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: const [Locale('en'), Locale('de'), Locale('ro')],
            locale: settingsState.locale,
            themeMode: settingsState.themeMode,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            // The guard goes outermost: it has to sit above the navigator to
            // reach every route, and above the QA override so that toggling
            // a text scale cannot remount it and lose what it has learned.
            // The curtain sits above the navigator for the same reason — a
            // page, a sheet or a dialog on a locked phone is covered alike.
            // The share notices' listener goes innermost: it draws nothing,
            // only has to outlive every route, and there it moves no wrapper
            // and is never remounted with what it holds for the next resume.
            // The title bar's area wraps all that is drawn, so that the Mac's
            // window can be moved whatever covers the page. The Mac's menu bar
            // draws nothing and stands above it all, for as long as the app.
            // Its second clicks are caught above the navigator, for what a route
            // uncovers as for the route.
            builder: (context, child) => KeyboardInsetGuard(
              onSettled: const WindowInsetsResync().request,
              child: AppMenuBar(
                child: MacTitleBarArea(
                  child: LockScreenCurtain(
                    child: AppSystemBars(
                      child: ShareNoticeListener(
                        alertInFront: _isAlertPending,
                        child: SecondClickArea(
                          child: AppTextZoom(
                            child: QaMode.enabled
                                ? QaTextScale(child: child!)
                                : child!,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // One of the two: with a `home`, the app builds the route itself,
            // and the Mac's has to refuse a pop. For the default name alone:
            // any other would mount a second shell on the same controller,
            // where the phone falls back to `/`.
            home: _shell == null ? _buildHome() : null,
            onGenerateRoute: _shell == null
                ? null
                : (settings) => settings.name == Navigator.defaultRouteName
                      ? ShellHomeRoute(
                          settings: settings,
                          builder: (_) => _buildHome(),
                        )
                      : null,
          );
        },
      ),
    );
  }

  Widget _buildHome() {
    if (_showOnboarding == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_showOnboarding!) {
      return OnboardingPage(onComplete: _onOnboardingComplete);
    }

    final shell = _shell;
    return shell == null ? _rootBrowser : AppShell(controller: shell);
  }
}
