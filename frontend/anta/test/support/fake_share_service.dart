import 'dart:async';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/models/share_notice.dart';
import 'package:anta/models/share_overview.dart';
import 'package:anta/models/share_settings.dart';
import 'package:anta/services/share_service.dart';

/// A [ShareService] stand-in for the surfaces and blocs that read one: an
/// availability the test sets, a record of every share write, and the
/// receiver's settings in memory.
///
/// [changes] replays the current value to every new listener, as the real
/// service does — a fake that stayed silent until the next change would let
/// a start-path bug through.
class FakeShareService implements ShareService {
  FakeShareService({ShareAvailability availability = const ShareNotPaired()})
    : _availability = availability;

  ShareAvailability _availability;
  final StreamController<ShareAvailability> _controller =
      StreamController<ShareAvailability>.broadcast();

  /// Every share write as `(id, on)`, in order.
  final List<(String, bool)> eventShares = [];
  final List<(String, bool)> folderShares = [];

  /// `table/id` of every row the partner shares.
  final Set<String> partnerRows = {};

  ShareEventLook look = ShareEventLook.outlined;
  ShareNoteLook notes = ShareNoteLook.avatar;
  bool mine = true;
  ShareAlerts shareAlerts = ShareAlerts.own;
  Set<String> hidden = const {};

  final StreamController<void> _runs = StreamController<void>.broadcast();

  /// Sets [availability] and tells every listener.
  void emit(ShareAvailability next) {
    _availability = next;
    _controller.add(next);
  }

  /// A sync run of the open database ended.
  void endRun() => _runs.add(null);

  /// Whether anything still listens to [changes] or [runsEnded].
  bool get heard => _controller.hasListener || _runs.hasListener;

  /// When set, the next share write waits on it before it answers — what
  /// it answers is the [nextChange] of when it started.
  Completer<void>? hold;

  /// When set, every [refreshShared] lasts until it completes, as the
  /// engine's read does.
  Completer<void>? sharedRead;

  Future<void> _held() async {
    final parked = hold;
    hold = null;
    if (parked != null) await parked.future;
  }

  @override
  ShareAvailability get availability => _availability;

  @override
  Stream<ShareAvailability> get changes {
    late final StreamController<ShareAvailability> replay;
    StreamSubscription<ShareAvailability>? live;
    replay = StreamController<ShareAvailability>(
      onListen: () {
        replay.add(_availability);
        live = _controller.stream.listen(replay.add);
      },
      onCancel: () => live?.cancel(),
    );
    return replay.stream;
  }

  /// What [overview] answers; the test sets it.
  ShareOverview shareOverview = ShareOverview.empty;

  /// What every share write answers; the test sets it.
  ShareChange nextChange = ShareChange.none;

  /// Every category write: a set from [setCategoriesShared], or the one
  /// category of [setCategoryShared] as `{id}` / `{}`.
  final List<Set<String>> categorySets = [];
  final List<ShareChange> undone = [];
  int overviews = 0;
  int stops = 0;
  int sharedReads = 0;

  /// Every share write in the order it was recorded: `id:on` for an
  /// event's or a folder's, `categories` for a category write, `undo`,
  /// `stop`.
  final List<String> writes = [];

  /// When set, the share writes keep the real service's order — each one
  /// written once every write asked before it has ended, none written whose
  /// turn comes after a database switch ([ShareDatabaseSwitched]) — and,
  /// as the service does, each is refused or not as its turn starts and
  /// recorded when it writes, after [hold], not when it is asked.
  /// A fake that records at the call has every write in the order of the
  /// calls already, and cannot show one write landing before another that
  /// was asked first.
  bool inTurn = false;

  Future<void> _turns = Future.value();
  int _turnsPending = 0;

  void _ready() {
    if (_availability is! ShareReady) throw ShareRefused(_availability);
  }

  /// One share write, recorded as [what] by [record] and answered with
  /// [answer] — [nextChange] as it stood at the call: at once, or in its
  /// turn while [inTurn].
  Future<T> _write<T>(
    String what,
    void Function() record, {
    required T answer,
    bool refusable = true,
  }) async {
    Future<T> write() async {
      if (refusable) _ready();
      if (inTurn) await _held();
      record();
      writes.add(what);
      if (!inTurn) await _held();
      return answer;
    }

    if (!inTurn) return write();
    final asked = ShareService.databaseGeneration;
    final Future<T> turn;
    if (_turnsPending == 0) {
      turn = write();
    } else {
      turn = _turns.then((_) {
        if (ShareService.databaseGeneration != asked) {
          throw const ShareDatabaseSwitched();
        }
        return write();
      });
    }
    _turnsPending++;
    _turns = turn
        .then<void>((_) {}, onError: (Object _) {})
        .whenComplete(() => _turnsPending--);
    return turn;
  }

  @override
  Future<ShareChange> setEventShared(String id, bool on) => _write(
    '$id:$on',
    () => eventShares.add((id, on)),
    answer: nextChange,
  );

  @override
  Future<ShareChange> setCategoryShared(String id, bool on) => _write(
    'categories',
    () => categorySets.add({if (on) id}),
    answer: nextChange,
  );

  @override
  Future<ShareChange> setCategoriesShared(Set<String> ids) => _write(
    'categories',
    () => categorySets.add(ids),
    answer: nextChange,
  );

  /// Every [changeCategoriesShared], in order.
  final List<({Set<String> shared, Set<String> unshared})> categoryChanges = [];

  @override
  Future<ShareChange> changeCategoriesShared({
    Set<String> shared = const {},
    Set<String> unshared = const {},
  }) => _write(
    'categories',
    () => categoryChanges.add((shared: shared, unshared: unshared)),
    answer: nextChange,
  );

  @override
  Future<ShareChange> undo(ShareChange change) =>
      _write('undo', () => undone.add(change), answer: nextChange);

  @override
  Future<ShareChange> setFolderShared(String id, bool on) => _write(
    '$id:$on',
    () => folderShares.add((id, on)),
    answer: nextChange,
  );

  @override
  Future<int> stopAll() =>
      _write('stop', () => stops++, answer: 1, refusable: false);

  /// Every [overview]'s `withCounts`, in order.
  final List<bool> countReads = [];

  /// While set, every [overview] read throws, as a read that failed does.
  bool overviewFails = false;

  @override
  Future<ShareOverview> overview({bool withCounts = false}) async {
    overviews++;
    countReads.add(withCounts);
    if (overviewFails) throw StateError('the overview was not read');
    return _availability is ShareNotPaired
        ? ShareOverview.empty
        : shareOverview;
  }

  @override
  Future<void> refreshShared() async {
    if (_availability is! ShareReady) return;
    sharedReads++;
    await sharedRead?.future;
  }

  @override
  Stream<void> get runsEnded => _runs.stream;

  @override
  Future<bool> isFromPartner(String table, String id) async =>
      partnerRows.contains('$table/$id');

  /// The built-ins of mine the partner shares: none unless a test says so,
  /// as a database with no shared built-in answers. A default of "all of
  /// them" let an arrival of a built-in nobody shares be said, which the
  /// real service drops.
  Set<String> sharedBuiltIns = {};

  /// The real rule over the published catalogue: one of their own it holds,
  /// or a built-in of mine in [sharedBuiltIns].
  @override
  Future<Set<String>> partnerSharesCategories(Set<String> ids) async => {
    for (final id in ids)
      if (CalendarCategories.byId(id) case final category?)
        if (category.fromPartner || sharedBuiltIns.contains(id)) id,
  };

  /// Every [setCategoryShown] as `(id, shown)`, in order.
  final List<(String, bool)> shownSets = [];

  /// When set, every settings write throws it.
  Object? settingsFailure;

  /// When set, the next settings write waits on it before it stores, as a
  /// real one waits on the calendar's reload.
  Completer<void>? settingsHold;

  /// When set, the next setting that an alert pass follows waits on it after it
  /// has stored, as a real one waits on that pass.
  Completer<void>? alertPassHold;

  Future<void> _alertPass() async {
    final parked = alertPassHold;
    alertPassHold = null;
    if (parked != null) await parked.future;
  }

  Future<void> _settingsHeld() async {
    final parked = settingsHold;
    settingsHold = null;
    if (parked != null) await parked.future;
  }

  @override
  Future<int> setCategoryShown(
    String id,
    bool shown, {
    void Function()? onStored,
  }) async {
    await _settingsHeld();
    final failure = settingsFailure;
    if (failure != null) throw failure;
    shownSets.add((id, shown));
    final wasHidden = hidden.contains(id);
    hidden = shown ? (Set.of(hidden)..remove(id)) : {...hidden, id};
    // As the service does once the choice is stored, and before it says
    // anything: the catalogue is what a notice's listener asks whether the
    // category still stands hidden.
    CalendarCategories.updatePartnerHidden(hidden);
    onStored?.call();
    await _alertPass();
    final armed = shown || wasHidden ? 0 : armedByCategory[id] ?? 0;
    // The service's own contract: a hide that took alerts off is said once
    // it is written.
    if (armed > 0) {
      ShareService.notify(
        ShareHiddenWithAlerts(
          categoryId: id,
          name: CalendarCategories.byId(id)?.name ?? id,
        ),
      );
    }
    return armed;
  }

  /// The partner's events holding an armed alert of mine, by the category
  /// they draw under: what [armedOnPartner] counts and a hide reports.
  Map<String, int> armedByCategory = {};

  /// Calls of [armedOnPartner], by the category asked for (null: all).
  final List<String?> armedReads = [];

  /// When set, [armedOnPartner] waits on it before it answers.
  Completer<void>? armedHold;

  @override
  Future<int> armedOnPartner({String? categoryId}) async {
    armedReads.add(categoryId);
    final parked = armedHold;
    if (parked != null) await parked.future;
    if (categoryId != null) return armedByCategory[categoryId] ?? 0;
    return armedByCategory.values.fold<int>(0, (sum, n) => sum + n);
  }

  /// Reads of [looks] and [alerts].
  int settingsReads = 0;

  @override
  Future<ShareLook> looks() async {
    settingsReads++;
    return ShareLook(eventLook: look, noteLook: notes, markMine: mine);
  }

  @override
  Future<ShareEventLook> eventLook() async => look;

  @override
  Future<void> setEventLook(ShareEventLook value) async {
    await _settingsHeld();
    final failure = settingsFailure;
    if (failure != null) throw failure;
    look = value;
  }

  @override
  Future<ShareNoteLook> noteLook() async => notes;

  @override
  Future<void> setNoteLook(ShareNoteLook value) async {
    await _settingsHeld();
    final failure = settingsFailure;
    if (failure != null) throw failure;
    notes = value;
  }

  @override
  Future<bool> markMine() async => mine;

  @override
  Future<void> setMarkMine(bool value) async => mine = value;

  @override
  Future<ShareAlerts> alerts() async {
    settingsReads++;
    return shareAlerts;
  }

  @override
  Future<void> setAlerts(ShareAlerts value, {void Function()? onStored}) async {
    shareAlerts = value;
    onStored?.call();
    await _alertPass();
  }

  @override
  Future<Set<String>> hiddenCategories() async => hidden;

  @override
  Future<void> setHiddenCategories(Set<String> ids) async => hidden = ids;
}
