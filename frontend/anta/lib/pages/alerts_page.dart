import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import 'package:intl/intl.dart';

import '../bloc/calendar/calendar_bloc.dart';
import '../bloc/permissions/permissions_bloc.dart';
import '../constants/alert_constants.dart';
import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_icons.dart';
import '../constants/event_alerts.dart';
import '../constants/event_digests.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../controllers/alert_permission_check.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/alert_hub_entry.dart';
import '../models/app_permission.dart';
import '../models/app_user.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_event.dart';
import '../models/event_alert.dart';
import '../models/event_digest.dart';
import '../models/partner_look.dart';
import '../models/share_settings.dart';
import '../services/alert_removal_notice.dart';
import '../services/alert_scheduler.dart';
import '../services/app_navigator.dart';
import '../services/day_summary_resolver.dart';
import '../services/event_time_formatter.dart';
import '../services/page_seat.dart';
import '../services/permission_service.dart';
import '../services/settings_service.dart';
import '../services/share_service.dart';
import '../utils/alert_labels.dart';
import '../utils/category_allowlist.dart';
import '../utils/custom_snackbar.dart';
import '../utils/digest_labels.dart';
import '../utils/digest_planner.dart';
import '../utils/marker_contrast.dart';
import '../utils/share_copy.dart';
import '../widgets/agenda_list_view.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/automation_id.dart';
import '../widgets/digest_editor_sheet.dart';
import '../widgets/event_removed_snackbar.dart';
import '../widgets/form_rows.dart';
import '../widgets/mac_alerts_list.dart';
import '../widgets/permission_tile.dart';
import '../widgets/unified_app_bars.dart';
import '../widgets/user_avatar.dart';

/// Reads what the hub lists. A seam so a widget test can hand rows over
/// without a database, a scheduler or a gateway.
typedef AlertHubLoader = Future<List<AlertHubEntry>> Function();

/// Reads the hub's *Recent* section (OS-4), the same seam.
typedef AlertHistoryLoader = Future<List<AlertHistoryEntry>> Function();

/// Reads the digests' next fires (**v42**), the same seam.
typedef DigestHubLoader = Future<List<DigestHubEntry>> Function();

/// Reads the look a partner's rows are drawn in and who the partner is, the
/// same seam.
typedef PartnerLookLoader = Future<PartnerLook> Function();

/// A digest's sending and the digest as the facade holds it now, which is not
/// always as the load that planned the sending read it.
typedef _DigestFire = ({DigestHubEntry fire, EventDigest digest});

/// One row under a day: an alert or a digest's sending, exactly one of the two.
typedef _Listed = ({
  DateTime fireAt,
  AlertHubEntry? entry,
  _DigestFire? sending,
});

/// A switch the user set, one object for each press: a write that answers
/// speaks for its own press and not for a later one of the same switch.
class _Press {
  _Press(this.isOn);

  final bool isOn;

  /// Set on the Mac alone, where the page is told of its writes.
  bool hasLanded = false;
}

/// The Alerts hub (§5.6): every alert the phone is about to act on, by day.
///
/// **A view over events' alerts, never a list of its own** — there is no
/// reminder item to create here, and every row leads back to the event that
/// owns it. Enabled alerts come from the registry, so the page says what is
/// armed rather than what a fresh plan would like to be; disabled ones are
/// planned on the spot so the switch that silenced them stays reachable.
///
/// The one thing created here is a digest (**v42**, D14): its Digests group
/// heads the page, its fires sit among the alerts' days and its deliveries
/// under Recent. A digest belongs to no event, so the hub is its only home —
/// still never an event alert's.
///
/// Writes go through the app-wide `CalendarBloc` (`ToggleEventAlert`,
/// `DeleteCalendarEvent`, the three digest events), which is also what
/// guarantees the facades the rows read are configured: the body is only
/// built under `CalendarPageLoaded`.
/// Re-reads ride two signals — a bloc emit (an alert or an event changed) and
/// `AlertScheduler.registryRevision` (the reconcile that change provoked has
/// landed). The banners ride a page-scoped `PermissionsBloc`, which mirrors
/// the `PermissionService` snapshot — re-read by the service on every resume,
/// because a banner's own action returns before the user has toggled anything.
///
/// A Mac rings nothing, so there the page lists what the phone will do and
/// says so: no history is read and no permission asked about, and the rows
/// are `MacAlertsList`'s (`docs/macos-alerts.md`). Its window stays open for
/// days, so a row leaves as its time passes and the days are named anew at
/// midnight (A24).
class AlertsPage extends StatefulWidget {
  final AlertHubLoader? _loadEntries;
  final AlertHistoryLoader? _loadRecent;
  final DigestHubLoader? _loadDigests;
  final PartnerLookLoader? _loadPartnerLook;
  final PermissionService? _permissions;

  /// The week start a test hands over in place of the settings read.
  final CalendarWeekStart _testWeekStart;

  /// What runs after an enabled digest is saved — the shared permission
  /// check, or a test's recorder.
  final Future<bool> Function(BuildContext context) _afterDigestSaved;

  /// What the time is, for what the Mac's page still lists.
  final DateTime Function() _clock;

  const AlertsPage({super.key})
    : _loadEntries = null,
      _loadRecent = null,
      _loadDigests = null,
      _loadPartnerLook = null,
      _permissions = null,
      _testWeekStart = CalendarWeekStart.monday,
      _afterDigestSaved = AlertPermissionCheck.afterSave,
      _clock = DateTime.now;

  @visibleForTesting
  const AlertsPage.forTesting({
    super.key,
    required AlertHubLoader loadEntries,
    AlertHistoryLoader? loadRecent,
    DigestHubLoader? loadDigests,
    PartnerLookLoader? loadPartnerLook,
    PermissionService? permissions,
    CalendarWeekStart weekStart = CalendarWeekStart.monday,
    Future<bool> Function(BuildContext context) afterDigestSaved =
        AlertPermissionCheck.afterSave,
    DateTime Function() clock = DateTime.now,
  }) : _loadEntries = loadEntries,
       _loadRecent = loadRecent,
       _loadDigests = loadDigests,
       _loadPartnerLook = loadPartnerLook,
       _permissions = permissions,
       _testWeekStart = weekStart,
       _afterDigestSaved = afterDigestSaved,
       _clock = clock;

  @override
  State<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends State<AlertsPage> with RouteAware {
  List<AlertHubEntry> _entries = const [];

  /// The *Recent* section (OS-4): what the phone did in the last week,
  /// newest first, read beside the live rows on every reload.
  List<AlertHistoryEntry> _recent = const [];

  /// Every digest's next fires, soonest first — a disabled digest's as if it
  /// were on, so its row can say when it would fire.
  List<DigestHubEntry> _digestFires = const [];

  /// The app's week start, which decides whether a weekly span is "this
  /// week" and orders the digest sheet's weekdays.
  CalendarWeekStart _weekStart = CalendarWeekStart.monday;

  /// How a partner's rows draw their glyph, read by the load that first
  /// lists one; the default until then, and after a failed read.
  PartnerLook _partnerLook = const PartnerLook();
  bool _isLoading = true;
  int _loadGeneration = 0;

  PermissionsBloc? _permissionsBloc;

  /// Switch positions the user has set and the store has not echoed yet,
  /// keyed by [_pendingKey]. The phone drops them wholesale with the next
  /// load. The Mac reads again all day, at times that have nothing to do with
  /// a press, so there one is held until its own write has answered (A25):
  /// dropped at once where that failed, and where it landed by the next load
  /// to begin, the first that is sure to carry it.
  final Map<String, _Press> _pendingEnabled = {};

  /// [_pendingEnabled]'s twin for the Digests group, keyed by digest id.
  final Map<String, _Press> _pendingDigestEnabled = {};

  /// Held while the digest sheet is up, so a second tap during its opening
  /// animation cannot stack a second sheet.
  bool _digestSheetOpen = false;

  /// Set on the Mac alone: runs out at the next time the page lists, or at
  /// midnight.
  Timer? _nextLook;

  /// Set on the Mac alone: a timer stands still while the machine sleeps, and
  /// this tells of the window that is back in view. Behind another app's it
  /// is shown and never resumed.
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    AlertScheduler.registryRevision.addListener(_reload);
    _reload();
    if (MacLayout.active) {
      _lifecycle = AppLifecycleListener(
        onShow: _lookIfShown,
        onResume: _lookIfShown,
      );
      return;
    }
    final permissions = _permissionService();
    if (permissions != null) {
      _permissionsBloc = PermissionsBloc(service: permissions)
        ..add(const PermissionsStarted())
        ..add(const PermissionsRefreshRequested());
    }
  }

  PermissionService? _permissionService() {
    final injected = widget._permissions;
    if (injected != null) return injected;
    if (!GetIt.I.isRegistered<PermissionService>()) return null;
    return GetIt.I<PermissionService>();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MacLayout.active) AppNavigator.listen(this, context);
  }

  @override
  void didPushNext() => _nextLook?.cancel();

  @override
  void didPopNext() => _lookAgain();

  @override
  void dispose() {
    if (_lifecycle case final lifecycle?) {
      lifecycle.dispose();
      AppNavigator.unlisten(this);
    }
    _nextLook?.cancel();
    AlertScheduler.registryRevision.removeListener(_reload);
    unawaited(_permissionsBloc?.close());
    super.dispose();
  }

  void _reload() => unawaited(_load());

  /// Draws the Mac's page again without the rows whose time has come, and
  /// reads what comes after them: a repeating alert lists no more than its
  /// next few.
  void _lookAgain() {
    setState(() {});
    _reload();
    _awaitNextLook();
  }

  /// Behind another page nothing is read: [didPopNext] looks again.
  bool get _isShown => PageSeat.of(context)?.isShown ?? true;

  void _lookIfShown() {
    if (_isShown) _lookAgain();
  }

  /// One timer, to the next time listed or to midnight, whichever is first.
  void _awaitNextLook() {
    _nextLook?.cancel();
    if (!_isShown) return;
    final now = widget._clock();
    var next = DateTime(now.year, now.month, now.day + 1);
    for (final fireAt in [
      for (final entry in _entries) entry.fireAt,
      for (final fire in _digestFires) fire.fireAt,
    ]) {
      if (fireAt.isAfter(now) && fireAt.isBefore(next)) next = fireAt;
    }
    _nextLook = Timer(next.difference(now), _lookAgain);
  }

  /// What [read] finds. A read that fails is an empty list on the phone; on
  /// the Mac, which reads again all day, it keeps what is [shown].
  Future<List<T>> _readOr<T>(
    Future<List<T>> Function() read, {
    required List<T> shown,
  }) async {
    try {
      return await read();
    } catch (e, st) {
      debugPrint('[AlertsPage] rows not read: $e\n$st');
      return MacLayout.active ? shown : const [];
    }
  }

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    final landed = {
      for (final press in _pendingEnabled.values)
        if (press.hasLanded) press,
      for (final press in _pendingDigestEnabled.values)
        if (press.hasLanded) press,
    };
    final loader = widget._loadEntries ?? AlertScheduler.readHubEntries;
    // Not read on the Mac, whose database may have come from a phone: what
    // that one rang is no history of this device's.
    final history = MacLayout.active
        ? () async => const <AlertHistoryEntry>[]
        : widget._loadRecent ?? _defaultRecent;
    final digests = widget._loadDigests ?? _defaultDigests;
    final results = await Future.wait<Object>([
      _readOr(loader, shown: _entries),
      history(),
      _readOr(digests, shown: _digestFires),
      _readWeekStart(),
    ]);
    if (!mounted || generation != _loadGeneration) return;
    final entries = results[0] as List<AlertHubEntry>;
    final recent = results[1] as List<AlertHistoryEntry>;
    // An account that never paired lists no partner's row, and opens
    // neither the share settings nor sharing for its hub.
    final partnerLook =
        entries.any((entry) => entry.event.fromPartner) ||
            recent.any((entry) => entry.event?.fromPartner ?? false)
        ? await _readPartnerLook()
        : _partnerLook;
    if (!mounted || generation != _loadGeneration) return;
    setState(() {
      _entries = entries;
      _recent = recent;
      _digestFires = results[2] as List<DigestHubEntry>;
      _weekStart = results[3] as CalendarWeekStart;
      _partnerLook = partnerLook;
      _isLoading = false;
      if (MacLayout.active) {
        _pendingEnabled.removeWhere((_, press) => landed.contains(press));
        _pendingDigestEnabled.removeWhere((_, press) => landed.contains(press));
      } else {
        _pendingEnabled.clear();
        _pendingDigestEnabled.clear();
      }
    });
    if (MacLayout.active) _awaitNextLook();
  }

  /// A test that hands over live rows without a history loader gets an empty
  /// section rather than a scheduler lookup.
  Future<List<AlertHistoryEntry>> _defaultRecent() =>
      widget._loadEntries == null
      ? AlertScheduler.recentEntriesOrEmpty()
      : Future.value(const []);

  /// [_defaultRecent]'s rule for the digests' fires.
  Future<List<DigestHubEntry>> _defaultDigests() => widget._loadEntries == null
      ? AlertScheduler.readDigestEntries()
      : Future.value(const []);

  /// Read on every load, as the calendar settings may have moved it; a test
  /// handing over rows gets the default rather than a settings lookup.
  Future<CalendarWeekStart> _readWeekStart() async {
    if (widget._loadEntries != null) return widget._testWeekStart;
    try {
      return await (await SettingsService.getInstance()).getCalendarWeekStart();
    } catch (e) {
      debugPrint('[AlertsPage] week start read failed: $e');
      return CalendarWeekStart.monday;
    }
  }

  /// The calendar page's reading of the look and the partner. A test
  /// handing over rows without a loader gets the default look; a failed
  /// read gets the default too, or the look alone when only the partner
  /// could not be read.
  Future<PartnerLook> _readPartnerLook() async {
    final injected = widget._loadPartnerLook;
    if (injected != null) {
      try {
        return await injected();
      } catch (e, st) {
        debugPrint('[AlertsPage] partner look not read: $e\n$st');
        return const PartnerLook();
      }
    }
    if (widget._loadEntries != null) return const PartnerLook();
    final ShareEventLook look;
    try {
      look = (await (await SettingsService.getInstance()).getShareLook())
          .eventLook;
    } catch (e, st) {
      debugPrint('[AlertsPage] share look not read: $e\n$st');
      return const PartnerLook();
    }
    try {
      final audience = (await ShareService.getInstance()).availability.audience;
      return PartnerLook(
        look: look,
        partner: audience?.members.firstOrNull,
        name: audience?.displayName,
      );
    } catch (e, st) {
      // The glyph keeps the look with the person glyph for the face.
      debugPrint('[AlertsPage] partner not read: $e\n$st');
      return PartnerLook(look: look);
    }
  }

  /// The key [_pendingEnabled] holds a row's switch under: the alert for an
  /// own alert, the event for an inherited one — whose switch is the
  /// event's flag, shared by every inherited row of that event, while the
  /// alert's id is shared by every event in the category.
  static String _pendingKey(AlertHubEntry entry) =>
      entry.alert.categoryId == null
      ? entry.alert.id
      : 'category-alerts:${entry.event.id}';

  /// An own alert's switch is the alert's `enabled`; an inherited alert's is
  /// the event's `categoryAlerts` (D5) — the alert belongs to the category,
  /// and switching it off there would silence every other event in it. The
  /// notice's Skip takes the same meaning for an inherited alert.
  void _toggle(AlertHubEntry entry, bool enabled) {
    final bloc = context.read<CalendarBloc>();
    if (entry.alert.categoryId != null) {
      // The switch is the partner's flag on their event, which nothing here
      // may write: a pending value would show a change that never lands.
      if (entry.event.fromPartner) return;
      // The whole event is written back, so it is read at the press from the
      // bloc rather than taken from the row, which holds it as the last load
      // did: an edit since then would be overwritten, a deleted event
      // resurrected.
      final state = bloc.state;
      final current = state is CalendarPageLoaded
          ? state.allEvents.where((e) => e.id == entry.event.id).firstOrNull
          : null;
      if (current == null) return;
      bloc.add(
        UpdateCalendarEvent(
          event: current.copyWith(categoryAlerts: enabled),
          written: _press(_pendingEnabled, _pendingKey(entry), enabled),
        ),
      );
      return;
    }
    bloc.add(
      ToggleEventAlert(
        eventId: entry.event.id,
        alertId: entry.alert.id,
        enabled: enabled,
        written: _press(_pendingEnabled, _pendingKey(entry), enabled),
      ),
    );
  }

  /// Draws the switch of [key] in [pending] as [isOn] from now on. Answers, on
  /// the Mac alone, what its write is to complete.
  Completer<bool>? _press(Map<String, _Press> pending, String key, bool isOn) {
    final press = _Press(isOn);
    setState(() => pending[key] = press);
    if (!MacLayout.active) return null;
    final written = Completer<bool>();
    unawaited(
      written.future.then((isWritten) {
        press.hasLanded = isWritten;
        // A later press of the same switch has a write of its own.
        if (isWritten || !mounted || pending[key] != press) return;
        setState(() => pending.remove(key));
      }),
    );
    return written;
  }

  Future<void> _cancelSnooze(AlertHubEntry entry) async {
    final osId = entry.snoozeOsId;
    if (osId == null) return;
    await AlertScheduler.cancelSnoozeById(osId);
  }

  /// A3: cancelling an alarm whose event exists only to ring deletes the
  /// event. Undo is the calendar's own for an alarm that was stopped: it
  /// brings back the event with its alerts, its marks, its skipped days and
  /// the words of single days, which the delete takes on every device (A18).
  /// Not a snooze that was standing, nor the event's rows under Recent and
  /// Missed: this device's registrations are deleted for good.
  ///
  /// Nothing is said before the delete has answered. An event that was gone
  /// already is no news either, and the bar that says so may still be up with
  /// its Undo.
  Future<void> _cancelRemovable(AlertHubEntry entry) async {
    // Not this phone's to delete, and its Undo would restore nothing.
    if (entry.event.fromPartner) return;
    final l10n = AppLocalizations.of(context)!;
    final bloc = context.read<CalendarBloc>();
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.alertsCancelAlarm,
      content: l10n.alertsCancelAlarmConfirm(entry.event.title),
      confirmText: l10n.alertsCancelAlarm,
      icon: Icons.alarm_off_rounded,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    final host = CustomSnackbar.hostOf(context);
    final removed = Completer<RemovedEventNotice?>();
    bloc.add(DeleteCalendarEvent(eventId: entry.event.id, removed: removed));
    final RemovedEventNotice? notice;
    try {
      notice = await removed.future;
    } catch (_) {
      host.showError(l10n.categoryChangeFailed);
      return;
    }
    if (notice != null && mounted) showEventRemoved(context, notice);
  }

  /// Null on a row with nothing to cancel: an alarm of an event that stays is
  /// switched off, and a partner's event is theirs to remove.
  VoidCallback? _cancelOf(AlertHubEntry entry) =>
      entry.event.removeAfterAlert && !entry.event.fromPartner
      ? () => unawaited(_cancelRemovable(entry))
      : null;

  /// A partner's event lists an inherited alert only under "Category alerts
  /// too", where it always rings: the switch on that event is the partner's,
  /// never read here, and one shared event cannot opt out alone
  /// (`docs/cloud-share-surfaces-roadmap.md` §6.8, §13).
  static bool _isInheritedByPartner(AlertHubEntry entry) =>
      entry.event.fromPartner && entry.alert.categoryId != null;

  bool _isOn(AlertHubEntry entry) =>
      _pendingEnabled[_pendingKey(entry)]?.isOn ?? _isStoredOn(entry);

  static bool _isStoredOn(AlertHubEntry entry) => entry.alert.categoryId == null
      ? entry.alert.enabled
      : _isInheritedByPartner(entry) || entry.event.categoryAlerts;

  ValueChanged<bool>? _toggleOf(AlertHubEntry entry) =>
      _isInheritedByPartner(entry) ? null : (value) => _toggle(entry, value);

  void _open(AlertHubEntry entry) {
    unawaited(
      AppNavigator.toCalendarOccurrence(
        day: entry.day,
        eventId: entry.event.id,
      ),
    );
  }

  bool _isDigestOn(EventDigest digest) =>
      _pendingDigestEnabled[digest.id]?.isOn ?? digest.enabled;

  void _toggleDigest(EventDigest digest, bool enabled) {
    context.read<CalendarBloc>().add(
      ToggleEventDigest(
        digest.id,
        enabled: enabled,
        written: _press(_pendingDigestEnabled, digest.id, enabled),
      ),
    );
  }

  /// Opens the digest sheet on [digest], or on a new one, and hands what it
  /// returns to the bloc — the sheet writes nothing and neither does the
  /// hub. The events it counts over are read at the press, as the alert
  /// rows read theirs.
  ///
  /// Never for a digest this build cannot read: its sheet would show the
  /// defaults it fell back to, and a save would overwrite the newer build's.
  Future<void> _openDigest(EventDigest? digest) async {
    if (_digestSheetOpen || (digest != null && !digest.isReadable)) return;
    final bloc = context.read<CalendarBloc>();
    final state = bloc.state;
    _digestSheetOpen = true;
    final DigestEditorResult? result;
    try {
      result = await DigestEditorSheet.show(
        context,
        initial: digest,
        events: state is CalendarPageLoaded
            ? state.allEvents
            : const <CalendarEvent>[],
        weekStart: _weekStart,
        partnerLook: _partnerLook,
      );
    } finally {
      _digestSheetOpen = false;
    }
    if (!mounted) return;
    switch (result) {
      case DigestEditorSaved(:final digest):
        bloc.add(SaveEventDigest(digest));
        // A digest is a notification: the first one ever may need the
        // permission to post, which only a save can ask for in context.
        if (digest.enabled) unawaited(widget._afterDigestSaved(context));
      case DigestEditorDeleted(:final id):
        bloc.add(DeleteEventDigest(id));
      case null:
        break;
    }
  }

  /// The digest a fire or a delivery names, as the facade holds it now — the
  /// row's copy is the last load's.
  void _openDigestById(EventDigest digest) =>
      unawaited(_openDigest(EventDigests.byId(digest.id) ?? digest));

  String _categoryLabel(String id, AppLocalizations l10n) =>
      CalendarCategories.labelOf(CalendarCategories.resolve(id), l10n);

  String _digestTitle(EventDigest digest, AppLocalizations l10n) =>
      digestTitleOf(
        digest,
        l10n,
        categoryLabel: (id) => _categoryLabel(id, l10n),
        shareAlerts: EventAlerts.shareAlerts,
      );

  String _digestDescribe(EventDigest digest, AppLocalizations l10n) =>
      digestDescribe(
        digest,
        l10n,
        formatMinute: (minute) =>
            EventTimeFormatter.formatMinute(minute, context),
        weekdayName: (weekday) => digestWeekdayName(weekday, l10n.localeName),
      );

  /// What is listed under the days: the alerts and the digests' fires merged
  /// in one order — both lists come soonest first — a digest first at a shared
  /// instant: it is the summary the alerts after it belong to.
  ///
  /// Only an enabled digest's fires are coming; a disabled one's are what its
  /// group row says it would do. Read through the facade, so a digest switched
  /// or deleted since the last load is not listed as it was.
  List<_Listed> _listed() {
    final sendings = [
      for (final fire in _digestFires)
        if (EventDigests.byId(fire.digest.id) case final digest?
            when _isDigestOn(digest))
          (fire: fire, digest: digest),
    ];
    final listed = <_Listed>[];
    var nextAlert = 0;
    var nextDigest = 0;
    while (nextAlert < _entries.length || nextDigest < sendings.length) {
      final takeDigest =
          nextDigest < sendings.length &&
          (nextAlert >= _entries.length ||
              !sendings[nextDigest].fire.fireAt.isAfter(
                _entries[nextAlert].fireAt,
              ));
      if (takeDigest) {
        final sending = sendings[nextDigest++];
        listed.add((
          fireAt: sending.fire.fireAt,
          entry: null,
          sending: sending,
        ));
      } else {
        final entry = _entries[nextAlert++];
        listed.add((fireAt: entry.fireAt, entry: entry, sending: null));
      }
    }
    return listed;
  }

  /// What a sending holds: how many events, over which days.
  String _sendingCaption(
    _DigestFire sending,
    AppLocalizations l10n,
    AlertLabels labels,
  ) => l10n.digestCountPeriod(
    sending.fire.count,
    digestPeriodOf(
      sending.digest,
      spanStart: sending.fire.spanStart,
      spanEnd: sending.fire.spanEnd,
      strings: l10n,
      labels: labels,
      weekStart: _weekStart,
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (MacLayout.active) return _buildMac(context);
    final l10n = AppLocalizations.of(context)!;
    return _scaffold(
      context,
      body: BlocConsumer<CalendarBloc, CalendarPageState>(
        listener: (context, state) => _reload(),
        builder: (context, state) {
          if (state is! CalendarPageLoaded || _isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          final permissionsBloc = _permissionsBloc;
          if (permissionsBloc == null) {
            return _buildBody(context, l10n, const []);
          }
          return BlocBuilder<PermissionsBloc, PermissionsState>(
            bloc: permissionsBloc,
            buildWhen: (previous, current) =>
                previous.snapshotOrNull != current.snapshotOrNull,
            builder: (context, permissions) => _buildBody(
              context,
              l10n,
              _buildBanners(l10n, permissions.snapshotOrNull),
            ),
          );
        },
      ),
    );
  }

  /// How many alerts and sendings after [now] are on as they are stored. A
  /// switch whose write has not landed counts for nothing yet: the count would
  /// vouch for one that fails (A25).
  int _countUpcoming(DateTime now) =>
      _entries
          .where((entry) => entry.fireAt.isAfter(now) && _isStoredOn(entry))
          .length +
      _digestFires
          .where(
            (fire) =>
                fire.fireAt.isAfter(now) &&
                (EventDigests.byId(fire.digest.id)?.enabled ?? false),
          )
          .length;

  /// The Mac's page, with [_countUpcoming] under its title (A8).
  Widget _buildMac(BuildContext context) =>
      BlocConsumer<CalendarBloc, CalendarPageState>(
        listener: (context, state) => _reload(),
        builder: (context, state) {
          // Its line is kept while it is not known, or the title would move.
          if (state is! CalendarPageLoaded || _isLoading) {
            return _scaffold(
              context,
              subtitle: '',
              body: const Center(child: CircularProgressIndicator()),
            );
          }
          final l10n = AppLocalizations.of(context)!;
          final now = widget._clock();
          final listed = [
            for (final row in _listed())
              if (row.fireAt.isAfter(now)) row,
          ];
          return _scaffold(
            context,
            subtitle: l10n.alertsUpcomingCount(_countUpcoming(now)),
            body: _macList(context, l10n, listed, now),
          );
        },
      );

  Widget _macList(
    BuildContext context,
    AppLocalizations l10n,
    List<_Listed> listed,
    DateTime now,
  ) {
    final labels = AlertLabels(
      strings: l10n,
      use24Hour: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return MacAlertsList(
      today: DateTime.utc(now.year, now.month, now.day),
      digests: [
        for (final (:digest, :isOn, :caption) in _digestRows(l10n, after: now))
          MacDigestItem(
            digest: digest,
            title: _digestTitle(digest, l10n),
            caption: caption,
            isOn: isOn,
            onOpen: digest.isReadable
                ? () => unawaited(_openDigest(digest))
                : null,
            onToggle: digest.isReadable
                ? (value) => _toggleDigest(digest, value)
                : null,
          ),
      ],
      onAddDigest: _hasRoomForDigest
          ? () => unawaited(_openDigest(null))
          : null,
      fires: [
        for (final (fireAt: _, :entry, :sending) in listed)
          if (entry != null)
            MacAlertItem(
              entry: entry,
              partnerLook: _partnerLook,
              isOn: _isOn(entry),
              onOpen: () => _open(entry),
              onToggle: _toggleOf(entry),
              onCancel: _cancelOf(entry),
            )
          else if (sending != null)
            MacDigestFireItem(
              digest: sending.digest,
              fireAt: sending.fire.fireAt,
              title: _digestTitle(sending.digest, l10n),
              caption: _sendingCaption(sending, l10n, labels),
              onOpen: () => _openDigestById(sending.digest),
            ),
      ],
    );
  }

  /// The page around [body], with [subtitle] under its title on the Mac.
  Widget _scaffold(
    BuildContext context, {
    String? subtitle,
    required Widget body,
  }) {
    final l10n = AppLocalizations.of(context)!;
    // The page ground the mock draws, one tone under the Digests group's
    // `rowGroup` in both themes; the bar sits on it so no seam shows.
    final ground = Theme.of(context).colorScheme.pageGround;
    return Scaffold(
      backgroundColor: ground,
      appBar: SettingsAppBar(
        title: l10n.alertsTitle,
        subtitle: subtitle,
        backgroundColor: ground,
        identifier: SemanticsIds.settingsBarAlerts,
        actions: [
          AutomationId(
            identifier: SemanticsIds.alertsSettingsOpen,
            child: IconButton(
              tooltip: l10n.alertSettingsTitle,
              icon: Icon(
                Icons.settings_rounded,
                size: AppBarMetrics.glyphSize,
              ),
              onPressed: () => AppNavigator.toAlertSettings(context),
            ),
          ),
        ],
      ),
      body: SafeArea(top: false, child: body),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n,
    List<Widget> banners,
  ) {
    final now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final theme = Theme.of(context);
    final labels = AlertLabels(
      strings: l10n,
      use24Hour: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final listed = _listed();
    final group = _buildDigestGroup(l10n);
    final empty = listed.isEmpty;
    // Nothing at all to show: the empty state takes the page's middle as it
    // always has, under the group's one Add row.
    if (empty &&
        _recent.isEmpty &&
        banners.isEmpty &&
        EventDigests.all.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          group,
          Expanded(
            child: _EmptyState(
              title: l10n.alertsEmpty,
              body: l10n.alertsEmptyDesc,
            ),
          ),
        ],
      );
    }
    final children = <Widget>[...banners, group];
    if (empty) {
      children.add(
        Padding(
          padding: EdgeInsets.only(top: RowMetrics.groupGap),
          child: _EmptyState(
            title: l10n.alertsEmpty,
            body: l10n.alertsEmptyDesc,
          ),
        ),
      );
    }
    DateTime? currentDay;
    for (final (:fireAt, :entry, :sending) in listed) {
      final fireDay = DateTime.utc(fireAt.year, fireAt.month, fireAt.day);
      if (fireDay != currentDay) {
        currentDay = fireDay;
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: Text(
              AgendaListView.dayHeaderLabel(l10n, fireDay, today),
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        );
      }
      if (sending != null) {
        final (:fire, :digest) = sending;
        children.add(
          _DigestFireRow(
            // Its own key shape: a digest has no event, and two fires of one
            // digest differ by their instant.
            key: ValueKey(
              'digest|${digest.id}|${fire.fireAt.toIso8601String()}',
            ),
            digest: digest,
            fireAt: fire.fireAt,
            title: _digestTitle(digest, l10n),
            subtitle: _sendingCaption(sending, l10n, labels),
            onTap: () => _openDigestById(digest),
          ),
        );
        continue;
      }
      if (entry == null) continue;
      children.add(
        _AlertHubRow(
          // The event as well as the alert: an inherited alert's one id is
          // shared by every event in its category, on the same day too.
          key: ValueKey(
            '${entry.event.id}|${entry.alert.id}|'
            '${entry.day.millisecondsSinceEpoch}|${entry.snoozeOsId ?? ''}',
          ),
          entry: entry,
          partnerLook: _partnerLook,
          enabled: _isOn(entry),
          onTap: () => _open(entry),
          // A partner's flag removes nothing here, so a long-press that
          // could only do nothing is not offered.
          onLongPress: _cancelOf(entry),
          onToggle: _toggleOf(entry),
          onCancelSnooze: () => _cancelSnooze(entry),
        ),
      );
    }
    if (_recent.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xs,
          ),
          child: Text(
            l10n.alertsRecent,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
      for (final entry in _recent) {
        // The registry holds no count for a delivery, so a digest's row says
        // how it fires instead of what it said.
        final digest = entry.digest;
        if (digest != null) {
          children.add(
            _AlertHistoryRow(
              key: ValueKey(
                'recent|digest|${digest.id}|'
                '${entry.fireAt.millisecondsSinceEpoch}|'
                '${entry.settledAt.millisecondsSinceEpoch}',
              ),
              entry: entry,
              today: today,
              digestTitle: _digestTitle(digest, l10n),
              digestDescribe: _digestDescribe(digest, l10n),
              onTap: () => _openDigestById(digest),
            ),
          );
          continue;
        }
        children.add(
          _AlertHistoryRow(
            key: ValueKey(
              'recent|${entry.fireAt.millisecondsSinceEpoch}|'
              '${entry.event?.id ?? ''}|${entry.alert?.id ?? ''}|'
              '${entry.settledAt.millisecondsSinceEpoch}',
            ),
            entry: entry,
            today: today,
            partnerLook: _partnerLook,
            onTap: entry.event == null
                ? null
                : () => unawaited(
                    AppNavigator.toCalendarOccurrence(
                      day: entry.day,
                      eventId: entry.event!.id,
                    ),
                  ),
          ),
        );
      }
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      children: children,
    );
  }

  bool get _hasRoomForDigest =>
      EventDigests.all.length < kDigestHorizon.maxDigests;

  /// Every digest in display order, with what its row says under its name: how
  /// it fires and, while it is on, when next — a switched-off digest promises
  /// no fire. [after] leaves out the fires that have passed since the load.
  ///
  /// An enabled digest the pass will not arm, because the database holds more
  /// than [DigestHorizon.maxDigests] of them (sync can carry it there), says
  /// so in place of the next fire it has none of: the switch is on and reads
  /// as on. One this build cannot read says that alone.
  List<({EventDigest digest, bool isOn, String caption})> _digestRows(
    AppLocalizations l10n, {
    DateTime? after,
  }) {
    final digests = EventDigests.all;
    // Sync can carry a database past the cap, and the planner then arms the
    // first ten silently: without this a card the user switched on would read
    // exactly like one that fires. Read through the switches the store has
    // not echoed yet, as the rows are: a cap set built from the stored flags
    // alone would still caption the eleventh digest unarmed after the user
    // has just switched the tenth off, and say nothing about an eleventh the
    // user has just switched on.
    final overCap = DigestPlanner.overCapIds(
      digests: [
        for (final digest in digests)
          if (_pendingDigestEnabled[digest.id] case final pending?)
            digest.copyWith(enabled: pending.isOn)
          else
            digest,
      ],
      horizon: kDigestHorizon,
    );
    final nextFire = <String, DateTime>{};
    for (final fire in _digestFires) {
      if (after != null && !fire.fireAt.isAfter(after)) continue;
      nextFire.putIfAbsent(fire.digest.id, () => fire.fireAt);
    }
    final dayFormat = DateFormat.MMMEd(l10n.localeName);
    String captionOf(EventDigest digest) {
      if (!digest.isReadable) return l10n.digestUnreadable;
      final describe = _digestDescribe(digest, l10n);
      if (!_isDigestOn(digest)) return describe;
      if (overCap.contains(digest.id)) {
        return '$describe · '
            '${l10n.digestOverLimit(kDigestHorizon.maxDigests)}';
      }
      final next = nextFire[digest.id];
      return next == null
          ? describe
          : '$describe · ${l10n.digestNextFire(dayFormat.format(next))}';
    }

    return [
      for (final digest in digests)
        (digest: digest, isOn: _isDigestOn(digest), caption: captionOf(digest)),
    ];
  }

  /// The Digests group (§6.4): one row per digest — what it is called over
  /// how it fires and when next, its switch at the end — then Add digest while
  /// there is room under the cap. On the UI language from its first day; the
  /// rows under it keep their look until Tier 4.
  Widget _buildDigestGroup(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        RowMetrics.groupInset,
        FormMetrics.bodyTop,
        RowMetrics.groupInset,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FormSectionLabel(text: l10n.alertsDigestChannel),
          FormRowGroup(
            trailingGap: false,
            children: [
              for (final (:digest, :isOn, :caption) in _digestRows(l10n))
                _digestRow(digest, l10n, isOn: isOn, caption: caption),
              if (_hasRoomForDigest)
                FormActionRow(
                  glyph: Icons.add_rounded,
                  label: l10n.digestsAdd,
                  identifier: SemanticsIds.alertsDigestAdd,
                  onTap: () => unawaited(_openDigest(null)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// One digest's row: a switched-off one dims as a switched-off alert's row
  /// does, and one this build cannot read has its switch disabled and no sheet
  /// behind it. The anatomy is Tier 4's.
  Widget _digestRow(
    EventDigest digest,
    AppLocalizations l10n, {
    required bool isOn,
    required String caption,
  }) {
    return FormPickerSwitchRow(
      key: ValueKey('digest-row|${digest.id}'),
      glyph: Icons.summarize_rounded,
      label: _digestTitle(digest, l10n),
      caption: caption,
      captionMaxLines: 2,
      value: isOn,
      dimOff: true,
      identifier: SemanticsIds.alertsDigestRow(digest.id),
      switchIdentifier: SemanticsIds.alertsDigestSwitch(digest.id),
      onTap: () => unawaited(_openDigest(digest)),
      onChanged: digest.isReadable
          ? (value) => _toggleDigest(digest, value)
          : null,
    );
  }

  ({IconData icon, String message})? _bannerFor(
    AppLocalizations l10n,
    AppPermission permission,
  ) => switch (permission) {
    AppPermission.notifications => (
      icon: Icons.notifications_off_rounded,
      message: l10n.alertsNotificationsOffBanner,
    ),
    AppPermission.exactAlarms => (
      icon: Icons.alarm_off_rounded,
      message: l10n.alertsExactAlarmsOffBanner,
    ),
    AppPermission.fullScreenIntent => (
      icon: Icons.fullscreen_exit_rounded,
      message: l10n.alertsFullScreenOffBanner,
    ),
    AppPermission.batteryOptimization => null,
  };

  List<Widget> _buildBanners(
    AppLocalizations l10n,
    PermissionSnapshot? snapshot,
  ) {
    if (snapshot == null) return const [];
    final banners = <Widget>[];
    for (final entry in snapshot.missing) {
      final banner = _bannerFor(l10n, entry.permission);
      if (banner == null) continue;
      banners.add(
        _PermissionBanner(
          icon: banner.icon,
          message: banner.message,
          actionLabel: PermissionPresentation.actionOf(l10n, entry),
          onAction: () =>
              _permissionsBloc?.add(PermissionRequested(entry.permission)),
        ),
      );
    }
    return banners;
  }
}

class _AlertHubRow extends StatelessWidget {
  final AlertHubEntry entry;

  /// Drawn in the glyph slot when [entry]'s event is a partner's.
  final PartnerLook partnerLook;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Null draws the switch read-only at [enabled].
  final ValueChanged<bool>? onToggle;
  final VoidCallback onCancelSnooze;

  static const double _timeWidth = 64;
  static const double _glyphSize = 14;
  static const double _disabledAlpha = 0.5;

  const _AlertHubRow({
    super.key,
    required this.entry,
    required this.partnerLook,
    required this.enabled,
    required this.onTap,
    required this.onLongPress,
    required this.onToggle,
    required this.onCancelSnooze,
  });

  String _clock(BuildContext context, DateTime instant) {
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(instant),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isAlarm = entry.alert.mode == AlertMode.ring;
    final original = entry.originalFireAt;
    final dim = enabled || entry.isSnoozed ? 1.0 : _disabledAlpha;
    final tint = EventSummaryProvider.colorFor(
      entry.event,
      CalendarCategories.resolve(entry.event.categoryId),
    );
    final describe = entry.alert.describe(
      l10n,
      entry.event,
      formatMinute: (minute) =>
          EventTimeFormatter.formatMinute(minute, context),
    );
    final categoryId = entry.alert.categoryId;
    final timing = original == null
        ? describe
        : l10n.alertsSnoozedRow(describe);
    // An inherited alert says where it comes from, which is also what its
    // switch stands for: the event's opt-out, not the alert.
    final subtitle = switch (categoryId) {
      null => timing,
      final id => [
        timing,
        l10n.eventAlertFromCategory(
          CalendarCategories.labelOf(CalendarCategories.resolve(id), l10n),
        ),
      ].join(' · '),
    };
    // The words say whose the event is first, as on every list's row; the
    // glyph draws the look.
    final fromPartner = entry.event.fromPartner
        ? l10n.shareMarkPartnerLabel(
            ShareCopy.partnerName(l10n, entry.partnerName),
          )
        : null;

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xxs,
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.xs,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              // Grows with the text scale, and past it with the time itself:
              // a fixed 64 dp broke "09:00" over two lines at 200 %.
              ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: MediaQuery.textScalerOf(context).scale(_timeWidth),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _clock(context, entry.fireAt),
                      softWrap: false,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: colorScheme.onSurface.withValues(alpha: dim),
                      ),
                    ),
                    if (original != null)
                      Text(
                        _clock(context, original),
                        softWrap: false,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colorScheme.onSurfaceVariant,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                  ],
                ),
              ),
              if (_PartnerGlyph.draws(entry.event, partnerLook))
                _PartnerGlyph(
                  icon: CalendarCategories.iconFor(entry.event),
                  tint: tint,
                  dim: dim,
                  look: partnerLook,
                )
              else
                Icon(
                  CalendarCategories.iconFor(entry.event),
                  size: 20,
                  color: tint.withValues(alpha: dim),
                ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.event.title,
                      semanticsLabel: fromPartner == null
                          ? null
                          : '$fromPartner, ${entry.event.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: dim),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Row(
                      children: [
                        Icon(
                          isAlarm
                              ? Icons.alarm_rounded
                              : Icons.notifications_active_rounded,
                          size: _glyphSize,
                          color:
                              (isAlarm
                                      ? colorScheme.primary
                                      : colorScheme.onSurfaceVariant)
                                  .withValues(alpha: dim),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant.withValues(
                                alpha: dim,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (entry.isSnoozed)
                IconButton(
                  tooltip: l10n.alertsCancelSnooze,
                  icon: const Icon(Icons.alarm_off_rounded),
                  onPressed: onCancelSnooze,
                )
              else
                Semantics(
                  label: l10n.alertsToggleLabel(entry.event.title),
                  hint: categoryId == null ? null : l10n.eventCategoryAlerts,
                  child: onToggle == null
                      // A read-only switch takes its own tap: one aimed at it
                      // must not fall through to the row and open the event.
                      ? GestureDetector(
                          onTap: () {},
                          excludeFromSemantics: true,
                          child: Switch(value: enabled, onChanged: null),
                        )
                      : Switch(value: enabled, onChanged: onToggle),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One fire of an enabled digest among the day groups: [_AlertHubRow]'s
/// shape — the time, what it lists, the count line under the digest's glyph
/// — with no switch of its own (M3 · A: the group's switch is the one
/// control), its slot held empty so the column of switches stays put.
class _DigestFireRow extends StatelessWidget {
  final EventDigest digest;
  final DateTime fireAt;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  static const double _timeWidth = 64;
  static const double _glyphSize = 14;

  const _DigestFireRow({
    super.key,
    required this.digest,
    required this.fireAt,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final look = _digestLook(digest, colorScheme);
    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xxs,
      ),
      child: AutomationId(
        identifier: SemanticsIds.alertsDigestFire(digest.id, fireAt),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.xs,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                // [_AlertHubRow]'s time slot: scaled, never wrapped.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: MediaQuery.textScalerOf(
                      context,
                    ).scale(_timeWidth),
                  ),
                  child: Text(
                    MaterialLocalizations.of(context).formatTimeOfDay(
                      TimeOfDay.fromDateTime(fireAt),
                      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(
                        context,
                      ),
                    ),
                    softWrap: false,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
                Icon(look.icon, size: 20, color: look.color),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Row(
                        children: [
                          Icon(
                            Icons.summarize_rounded,
                            size: _glyphSize,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Flexible(
                            child: Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // The alert rows' switch, unseen and inert: its exact box.
                const ExcludeSemantics(
                  child: Visibility(
                    visible: false,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: Switch(value: false, onChanged: null),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The glyph and tint a digest's day and history rows lead with: what it
/// lists — the one listed category it ticks, in its icon and colour, as its
/// title names it; else the digest glyph.
({IconData icon, Color color}) _digestLook(
  EventDigest digest,
  ColorScheme colorScheme,
) {
  final sole = CategoryAllowlist.soleTicked(
    digest.categoryIds,
    partnerListed: digestListsPartner(digest.cadence, EventAlerts.shareAlerts),
  );
  if (sole case final category?) {
    return (
      icon: CalendarIcons.forKey(category.iconKey) ?? Icons.summarize_rounded,
      color: category.color,
    );
  }
  return (icon: Icons.summarize_rounded, color: colorScheme.primary);
}

/// One row of the *Recent* section: the day and time it was armed for, the
/// outcome's glyph, the event's title (or the removed fallback) and what the
/// alert was — or, for a digest's delivery, the digest's title and how it
/// fires.
class _AlertHistoryRow extends StatelessWidget {
  final AlertHistoryEntry entry;
  final DateTime today;
  final VoidCallback? onTap;

  /// Set for a digest's delivery, whose entry carries neither an event nor
  /// an alert to name it by.
  final String? digestTitle;
  final String? digestDescribe;

  /// [_AlertHubRow.partnerLook]'s twin.
  final PartnerLook partnerLook;

  static const double _timeWidth = 64;
  static const double _glyphSize = 14;

  const _AlertHistoryRow({
    super.key,
    required this.entry,
    required this.today,
    required this.onTap,
    this.digestTitle,
    this.digestDescribe,
    this.partnerLook = const PartnerLook(),
  });

  static IconData iconFor(AlertOutcome outcome) => switch (outcome) {
    AlertOutcome.rang => Icons.alarm_on_rounded,
    AlertOutcome.stopped => Icons.check_circle_outline_rounded,
    AlertOutcome.snoozed => Icons.snooze_rounded,
    AlertOutcome.missed => Icons.alarm_off_rounded,
    AlertOutcome.delivered => Icons.notifications_active_rounded,
  };

  static String labelFor(AppLocalizations l10n, AlertOutcome outcome) =>
      switch (outcome) {
        AlertOutcome.rang => l10n.alertsOutcomeRang,
        AlertOutcome.stopped => l10n.alertsOutcomeStopped,
        AlertOutcome.snoozed => l10n.alertsOutcomeSnoozed,
        AlertOutcome.missed => l10n.alertsOutcomeMissed,
        AlertOutcome.delivered => l10n.alertsOutcomeDelivered,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final event = entry.event;
    final alert = entry.alert;
    final fireDay = DateTime.utc(
      entry.fireAt.year,
      entry.fireAt.month,
      entry.fireAt.day,
    );
    final missed = entry.outcome == AlertOutcome.missed;
    final digest = entry.digest;
    final digestLook = digest == null ? null : _digestLook(digest, colorScheme);
    final tint =
        digestLook?.color ??
        (event == null
            ? colorScheme.onSurfaceVariant
            : EventSummaryProvider.colorFor(
                event,
                CalendarCategories.resolve(event.categoryId),
              ));
    final describe = event == null || alert == null
        ? digestDescribe
        : alert.describe(
            l10n,
            event,
            formatMinute: (minute) =>
                EventTimeFormatter.formatMinute(minute, context),
          );
    final subtitle = describe == null
        ? labelFor(l10n, entry.outcome)
        : '${labelFor(l10n, entry.outcome)} · $describe';
    final title = digestTitle ?? event?.title ?? l10n.alertsHistoryRemoved;
    // [_AlertHubRow]'s words for a partner's event.
    final fromPartner = event != null && event.fromPartner
        ? l10n.shareMarkPartnerLabel(
            ShareCopy.partnerName(l10n, entry.partnerName),
          )
        : null;

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xxs,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              // [_AlertHubRow]'s time slot scaled and never wrapped, but a
              // fixed width: the day label under the time is clamped to it,
              // and a slot that grew with its text grew with "Yesterday".
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(_timeWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      MaterialLocalizations.of(context).formatTimeOfDay(
                        TimeOfDay.fromDateTime(entry.fireAt),
                        alwaysUse24HourFormat:
                            MediaQuery.alwaysUse24HourFormatOf(context),
                      ),
                      softWrap: false,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      AgendaListView.dayHeaderLabel(l10n, fireDay, today),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (event != null && _PartnerGlyph.draws(event, partnerLook))
                _PartnerGlyph(
                  icon: CalendarCategories.iconFor(event),
                  tint: tint,
                  dim: 1.0,
                  look: partnerLook,
                )
              else
                Icon(
                  digestLook?.icon ??
                      (event == null
                          ? Icons.event_busy_rounded
                          : CalendarCategories.iconFor(event)),
                  size: 20,
                  color: tint,
                ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      semanticsLabel: fromPartner == null
                          ? null
                          : '$fromPartner, $title',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Row(
                      children: [
                        Icon(
                          iconFor(entry.outcome),
                          size: _glyphSize,
                          color: missed
                              ? colorScheme.error
                              : colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: missed
                                  ? colorScheme.error
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A partner's event's look in a hub row's 20 dp glyph slot — the one thing
/// on the row that keeps its size at every text scale, where "From {name}"
/// in the title was cut at 1.0 and gone at 2.0. Decoration: the title's
/// semantics already say whose the event is.
class _PartnerGlyph extends StatelessWidget {
  final IconData icon;
  final Color tint;

  /// The row's switch-off alpha; a dimmed ring falls below the graphics
  /// floor, as a disabled control may.
  final double dim;
  final PartnerLook look;

  static double get _size => 2 * RowMetrics.partnerAvatarRadius;

  const _PartnerGlyph({
    required this.icon,
    required this.tint,
    required this.dim,
    required this.look,
  });

  /// Whether [event]'s row draws this glyph rather than my plain one: the
  /// Like-mine look draws a partner's event as mine.
  static bool draws(CalendarEvent event, PartnerLook look) =>
      event.fromPartner && (look.outlined || look.avatar);

  @override
  Widget build(BuildContext context) {
    if (look.avatar) {
      return ExcludeSemantics(
        child: Opacity(
          opacity: dim,
          child: UserAvatar(
            user: look.partner ?? const AppUser(uid: ''),
            radius: RowMetrics.partnerAvatarRadius,
          ),
        ),
      );
    }
    // Walked against the card the row sits on, M3's default card colour.
    final ink = MarkerContrast.atLeast(
      tint,
      Theme.of(context).colorScheme.surfaceContainerLow,
    ).withValues(alpha: dim);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: _size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: ink,
              width: FormMetrics.shareOutlineWidth,
            ),
          ),
          child: Center(
            child: Icon(icon, size: RowMetrics.shareRingIconSize, color: ink),
          ),
        ),
      ),
    );
  }
}

class _PermissionBanner extends StatelessWidget {
  final IconData icon;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  const _PermissionBanner({
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Card(
      color: colorScheme.errorContainer,
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.xs,
          AppSpacing.xs,
        ),
        child: Row(
          children: [
            Icon(icon, color: colorScheme.onErrorContainer),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onErrorContainer,
                ),
              ),
            ),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: colorScheme.onErrorContainer,
              ),
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String title;
  final String body;

  const _EmptyState({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none_rounded,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              body,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
