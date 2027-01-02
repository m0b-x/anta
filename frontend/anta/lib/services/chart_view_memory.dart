import 'dart:convert';

import '../constants/settings_keys.dart';
import '../database/daos/user_settings_dao.dart';
import '../database/database.dart';
import '../database/database_lifecycle.dart';
import '../models/saved_chart.dart';

/// A timeframe shown on a chart: a preset, or [ChartRange.custom] and its
/// window.
typedef ChartView = ({ChartRange range, ChartSpan? span});

/// The view each chart was last shown on, on this phone (DI): a preset
/// chip — which keeps ending today — or a window picked in the Timeframe
/// sheet or reached by an arrow, as its two days.
///
/// A settings row per chart, never a field of the chart (DJ): `charts` rows
/// sync last-writer-wins, and a view tapped here must never stamp one that
/// could win a merge over a real edit from the other phone. `user_settings`
/// is this database's own, nothing syncs it, and the backup's allow-list
/// leaves the key out.
class ChartViewMemory {
  /// The memory over [db]'s settings: what [getInstance] holds, and what a
  /// service already bound to a database forgets through
  /// ([ChartService.delete]), so both reach the same rows.
  ChartViewMemory.over(AppDatabase db) : _settings = db.userSettingsDao;

  final UserSettingsDao _settings;

  static ChartViewMemory? _instance;

  /// The open in flight, shared by every caller that arrives before it
  /// finishes.
  static Future<ChartViewMemory>? _opening;

  /// Published only once whole, the `NotePositionService` shape.
  static Future<ChartViewMemory> getInstance() {
    final existing = _instance;
    if (existing != null) return Future.value(existing);
    final inFlight = _opening;
    if (inFlight != null) return inFlight;
    final opening = _open();
    _opening = opening;
    // Only this open's own entry is cleared: a reset during it may already
    // have let a newer open take the slot.
    void settle() {
      if (identical(_opening, opening)) _opening = null;
    }

    opening.then<void>((_) => settle(), onError: (Object _) => settle());
    return opening;
  }

  /// How many times [_open] starts over before it gives up on a database
  /// that keeps switching under it.
  static const int _openAttempts = 3;

  /// A switch landing during the open starts it over, so a memory over the
  /// closing database is never published.
  static Future<ChartViewMemory> _open() async {
    for (var attempt = 0; attempt < _openAttempts; attempt++) {
      final generation = DatabaseLifecycle.generation;
      final db = await AppDatabase.getInstance();
      final raced = _instance;
      if (raced != null) return raced;
      if (DatabaseLifecycle.generation != generation) continue;
      final memory = ChartViewMemory.over(db);
      _instance = memory;
      DatabaseLifecycle.registerResetHandler(reset);
      return memory;
    }
    throw StateError('the database switched while chart views were opened');
  }

  /// Drops the cached singleton so the next [getInstance] reads the
  /// database switched to. Invoked by [DatabaseLifecycle].
  static void reset() {
    _instance = null;
    _opening = null;
    _lastShown = null;
  }

  static String? _lastShown;

  /// The chart last shown in a column of the Mac's shell, which Charts opens on
  /// again (K2 of `docs/macos-counters-charts.md`). Kept while the app runs and
  /// nowhere else, and it may name a chart that is gone: whoever reads it looks
  /// for it in the list.
  static String? get lastShown => _lastShown;

  /// Has Charts open on the chart under [chartId], until the database is
  /// switched.
  static void showed(String chartId) {
    _lastShown = chartId;
    // Here too: the memory itself may not have been opened yet.
    DatabaseLifecycle.registerResetHandler(reset);
  }

  /// The Opens on a view was picked over, beside the view's own entries.
  static const String _over = 'over';

  static String _keyOf(String chartId) =>
      '${SettingsKeys.chartViewPrefix}$chartId';

  /// The view [chart] was last shown on here, or null for its own Opens on.
  ///
  /// A view holds only while the chart opens where it did when the view was
  /// picked (DK): one picked over another Opens on — edited here while the
  /// page was closed, pulled from the other phone, restored — is dropped,
  /// and so is a row this build cannot read strictly (DL).
  Future<ChartView?> recall(SavedChart chart) async {
    final key = _keyOf(chart.id);
    final stored = await _settings.getValue(key);
    if (stored == null) return null;
    final row = _decode(stored);
    if (row == null ||
        row.over.range != chart.range ||
        row.over.span != chart.span) {
      await _settings.deleteValue(key);
      return null;
    }
    if (row.shown.range == chart.range && row.shown.span == chart.span) {
      return null;
    }
    return row.shown;
  }

  /// Keeps [range] (and its [span] when custom) as the view [chart] reopens
  /// on. The chart's own Opens on is kept as no row (DL), so picking back to
  /// it forgets.
  Future<void> remember(
    SavedChart chart,
    ChartRange range,
    ChartSpan? span,
  ) async {
    final window = range == ChartRange.custom ? span : null;
    if (range == ChartRange.custom && window == null) return;
    final key = _keyOf(chart.id);
    if (range == chart.range && window == chart.span) {
      await _settings.deleteValue(key);
      return;
    }
    await _settings.setValue(
      key,
      jsonEncode({
        ...SavedChart.encodeRange(range, window),
        _over: SavedChart.encodeRange(chart.range, chart.span),
      }),
    );
  }

  /// Drops what is kept for the chart under [chartId]: it now opens on its
  /// Opens on.
  Future<void> forget(String chartId) => _settings.deleteValue(_keyOf(chartId));

  /// Drops what is kept for every chart whose id is not in [liveIds] — the
  /// store's whole list, unreadable charts included — so a chart deleted on
  /// the other phone, or by a pick whose write landed after its delete, takes
  /// its row with it (§16 DV).
  Future<void> sweep(Set<String> liveIds) async {
    const prefix = SettingsKeys.chartViewPrefix;
    final keys = await _settings.getKeysWithPrefix(prefix);
    for (final key in keys) {
      if (!liveIds.contains(key.substring(prefix.length))) {
        await _settings.deleteValue(key);
      }
    }
  }

  static ({ChartView shown, ChartView over})? _decode(String stored) {
    final Object? json;
    try {
      json = jsonDecode(stored);
    } on FormatException {
      return null;
    }
    if (json is! Map) return null;
    final over = json[_over];
    if (over is! Map) return null;
    final shown = SavedChart.decodeRange(json);
    final picked = SavedChart.decodeRange(over);
    if (shown == null || picked == null) return null;
    return (shown: shown, over: picked);
  }
}
