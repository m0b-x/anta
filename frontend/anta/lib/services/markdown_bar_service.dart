import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../config/default_markdown_shortcuts.dart';
import '../database/database.dart';
import '../database/database_lifecycle.dart';
import '../models/custom_markdown_shortcut.dart';
import '../models/markdown_bar_profile.dart';

/// Manages multiple markdown bar profiles and per-note assignments.
///
/// Profiles are stored as a JSON list under a single user-settings key.
/// Per-note overrides are stored under `note_bar_<noteId>` keys.
///
/// Usage:
/// ```dart
/// final svc = await MarkdownBarService.getInstance();
/// final profiles = svc.profiles;
/// svc.addProfile('My Bar');
/// ```
class MarkdownBarService extends ChangeNotifier {
  static MarkdownBarService? _instance;
  late AppDatabase _db;

  static const String _profilesKey = 'markdown_bar_profiles';
  static const String _activeProfileKey = 'active_markdown_bar';
  static const String _noteBarPrefix = 'note_bar_';

  /// One-time guards so a new default shortcut is appended to pre-existing
  /// profiles only once (and not resurrected after the user removes it).
  static const String _ghostSeedKey = 'ghost_shortcut_seeded';
  static const String _highlightSeedKey = 'highlight_shortcut_seeded';
  static const String _calloutSeedKey = 'callout_shortcut_seeded';
  static const String _moneySeedKey = 'money_shortcut_seeded';
  static const String _moneyOpsSeedKey = 'money_ops_shortcuts_seeded';
  static const String _moneyTargetSeedKey = 'money_target_shortcut_seeded';
  static const String _moneyDiffSeedKey = 'money_diff_shortcut_seeded';
  static const String _moneySpanSeedKey = 'money_span_shortcut_seeded';
  static const String _colorSeedKey = 'color_shortcuts_seeded';

  /// In-memory cache of all profiles.
  List<MarkdownBarProfile> _profiles = [];

  /// Currently active global profile ID.
  String _activeProfileId = MarkdownBarProfile.defaultProfileId;

  MarkdownBarService._();

  // ---------------------------------------------------------------------------
  // Singleton
  // ---------------------------------------------------------------------------

  static Future<MarkdownBarService> getInstance() =>
      _create(AppDatabase.getInstance);

  /// Binds the singleton to an arbitrary [AppDatabase] so tests run against
  /// `NativeDatabase.memory()` instead of opening a second, on-disk database.
  /// Never use it in app code.
  @visibleForTesting
  static Future<MarkdownBarService> forTesting(AppDatabase db) =>
      _create(() async => db);

  /// The open in flight, shared by every caller that arrives before it
  /// finishes — through either seam.
  static Future<MarkdownBarService>? _opening;

  /// Bumped by every [reset], the `CounterService` guard: `BackupService`
  /// resets the bar after a committed restore so it re-reads the restored
  /// profiles, and an open already loading the rows from before it must not
  /// be the one published.
  static int _generation = 0;

  /// Published only once its profiles are loaded, the `SettingsService`
  /// shape: stored before its awaits, a second caller in that window got a
  /// bar with no database or no profiles yet.
  static Future<MarkdownBarService> _create(
    Future<AppDatabase> Function() open,
  ) {
    final existing = _instance;
    if (existing != null) return Future.value(existing);
    final inFlight = _opening;
    if (inFlight != null) return inFlight;
    final opening = _open(open);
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

  /// A switch or a [reset] landing during the open starts it over, so a bar
  /// over the closing database, or one read before a restore, is never
  /// published.
  static Future<MarkdownBarService> _open(
    Future<AppDatabase> Function() open,
  ) async {
    for (var attempt = 0; attempt < _openAttempts; attempt++) {
      final generation = _generation;
      final lifecycle = DatabaseLifecycle.generation;
      bool overtaken() =>
          generation != _generation ||
          lifecycle != DatabaseLifecycle.generation;
      final db = await open();
      if (_instance case final raced?) return raced;
      if (overtaken()) continue;
      final service = MarkdownBarService._().._db = db;
      await service._load();
      if (_instance case final raced?) return raced;
      if (overtaken()) continue;
      _instance = service;
      DatabaseLifecycle.registerResetHandler(reset);
      return service;
    }
    throw StateError('the database switched while the markdown bar was opened');
  }

  /// Force re-init (e.g. after database switch), dropping an open in flight.
  static void reset() {
    _generation++;
    _instance = null;
    _opening = null;
  }

  // ---------------------------------------------------------------------------
  // Public getters
  // ---------------------------------------------------------------------------

  /// All profiles, with the default always first.
  List<MarkdownBarProfile> get profiles => List.unmodifiable(_profiles);

  /// The currently active global profile ID.
  String get activeProfileId => _activeProfileId;

  /// Convenience: the currently active profile object.
  MarkdownBarProfile get activeProfile => _profiles.firstWhere(
    (p) => p.id == _activeProfileId,
    orElse: () => _profiles.first,
  );

  // ---------------------------------------------------------------------------
  // CRUD – Profiles
  // ---------------------------------------------------------------------------

  /// Creates a new profile with default shortcuts, returns its ID.
  Future<String> addProfile(String name) async {
    final id = const Uuid().v4();
    final profile = MarkdownBarProfile(
      id: id,
      name: name.trim().isEmpty ? 'Untitled Bar' : name.trim(),
      shortcuts: DefaultMarkdownShortcuts.shortcuts,
      updatedAt: DateTime.now(),
    );
    _profiles.add(profile);
    await _persist();
    notifyListeners();
    return id;
  }

  /// Duplicates an existing profile with a new name.
  Future<String> duplicateProfile(String sourceId, String newName) async {
    final source = _profiles.firstWhere((p) => p.id == sourceId);
    final id = const Uuid().v4();
    final profile = source.copyWith(
      id: id,
      name: newName.trim().isEmpty ? '${source.name} (copy)' : newName.trim(),
      isDefault: false,
      updatedAt: DateTime.now(),
    );
    _profiles.add(profile);
    await _persist();
    notifyListeners();
    return id;
  }

  /// Renames a profile. No-op for the default profile.
  Future<void> renameProfile(String profileId, String newName) async {
    final index = _profiles.indexWhere((p) => p.id == profileId);
    if (index < 0 || _profiles[index].isDefault) return;
    _profiles[index] = _profiles[index].copyWith(
      name: newName.trim(),
      updatedAt: DateTime.now(),
    );
    await _persist();
    notifyListeners();
  }

  /// Deletes a profile. The default profile cannot be deleted.
  /// If the deleted profile was active, switches to default.
  Future<void> deleteProfile(String profileId) async {
    if (profileId == MarkdownBarProfile.defaultProfileId) return;
    _profiles.removeWhere((p) => p.id == profileId);
    if (_activeProfileId == profileId) {
      _activeProfileId = MarkdownBarProfile.defaultProfileId;
      await _db.userSettingsDao.setValue(_activeProfileKey, _activeProfileId);
    }
    await _persist();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Shortcut editing within a profile
  // ---------------------------------------------------------------------------

  /// Replaces the shortcuts list for a given profile.
  Future<void> updateShortcuts(
    String profileId,
    List<CustomMarkdownShortcut> shortcuts,
  ) async {
    final index = _profiles.indexWhere((p) => p.id == profileId);
    if (index < 0) return;
    _profiles[index] = _profiles[index].copyWith(
      shortcuts: shortcuts,
      updatedAt: DateTime.now(),
    );
    await _persist();
    notifyListeners();
  }

  /// Shows or hides the built-in money shortcuts
  /// ([DefaultMarkdownShortcuts.moneyIds]) in every profile, following the
  /// ledger switch: a `$+` button has nothing to do while `$` lines render
  /// as plain text, and the ten of them would otherwise be the longest run
  /// on a new install's strip. A profile that already matches is left alone
  /// so its `updatedAt` stays honest; user-made shortcuts are never touched.
  Future<void> setMoneyShortcutsVisible(bool visible) async {
    bool outOfStep(CustomMarkdownShortcut shortcut) =>
        DefaultMarkdownShortcuts.moneyIds.contains(shortcut.id) &&
        shortcut.isVisible != visible;

    var changed = false;
    for (var i = 0; i < _profiles.length; i++) {
      final profile = _profiles[i];
      if (!profile.shortcuts.any(outOfStep)) continue;
      _profiles[i] = profile.copyWith(
        shortcuts: [
          for (final shortcut in profile.shortcuts)
            outOfStep(shortcut)
                ? shortcut.copyWith(isVisible: visible)
                : shortcut,
        ],
        updatedAt: DateTime.now(),
      );
      changed = true;
    }
    if (!changed) return;
    await _persist();
    notifyListeners();
  }

  /// Returns the shortcuts for a specific profile.
  List<CustomMarkdownShortcut> getShortcuts(String profileId) {
    final profile = _profiles.firstWhere(
      (p) => p.id == profileId,
      orElse: () => _profiles.first,
    );
    return List.from(profile.shortcuts);
  }

  // ---------------------------------------------------------------------------
  // Active profile
  // ---------------------------------------------------------------------------

  /// Sets the globally active profile.
  Future<void> setActiveProfile(String profileId) async {
    if (!_profiles.any((p) => p.id == profileId)) return;
    _activeProfileId = profileId;
    await _db.userSettingsDao.setValue(_activeProfileKey, profileId);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Per-note assignment
  // ---------------------------------------------------------------------------

  /// Returns the profile ID assigned to a specific note, or null if the note
  /// uses the global active profile.
  Future<String?> getNoteBarId(String noteId) async {
    return _db.userSettingsDao.getValue('$_noteBarPrefix$noteId');
  }

  /// Assigns a specific profile to a note. Pass null to clear the override.
  Future<void> setNoteBarId(String noteId, String? profileId) async {
    if (profileId == null) {
      await _db.userSettingsDao.deleteValue('$_noteBarPrefix$noteId');
    } else {
      await _db.userSettingsDao.setValue('$_noteBarPrefix$noteId', profileId);
    }
    notifyListeners();
  }

  /// Returns all note IDs that have a per-note bar override.
  Future<Map<String, String>> getAllNoteBarAssignments() async {
    final all = await _db.userSettingsDao.getAllSettings();
    final result = <String, String>{};
    for (final entry in all.entries) {
      if (entry.key.startsWith(_noteBarPrefix)) {
        final noteId = entry.key.substring(_noteBarPrefix.length);
        result[noteId] = entry.value;
      }
    }
    return result;
  }

  /// Resolves which profile a note should use: per-note override → global active.
  Future<MarkdownBarProfile> resolveProfileForNote(String? noteId) async {
    if (noteId != null) {
      final override = await getNoteBarId(noteId);
      if (override != null) {
        final profile = _profiles.firstWhere(
          (p) => p.id == override,
          orElse: () => activeProfile,
        );
        return profile;
      }
    }
    return activeProfile;
  }

  // ---------------------------------------------------------------------------
  // Migration: import legacy single-list shortcuts into the default profile
  // ---------------------------------------------------------------------------

  /// Call once to migrate from the old `markdown_shortcuts` key.
  Future<void> migrateFromLegacy() async {
    final legacy = await _db.userSettingsDao.getValue('markdown_shortcuts');
    if (legacy == null) return;

    final List<dynamic> decoded = jsonDecode(legacy);
    final shortcuts = decoded
        .map((j) => CustomMarkdownShortcut.fromJson(j as Map<String, dynamic>))
        .toList();

    // Update the default profile's shortcuts with the legacy data.
    final index = _profiles.indexWhere(
      (p) => p.id == MarkdownBarProfile.defaultProfileId,
    );
    if (index >= 0) {
      _profiles[index] = _profiles[index].copyWith(
        shortcuts: shortcuts,
        updatedAt: DateTime.now(),
      );
      await _persist();
    }

    // Remove the legacy key so migration doesn't run again.
    await _db.userSettingsDao.deleteValue('markdown_shortcuts');
  }

  /// One-time reconciliation that appends a default shortcut (by id) to
  /// every profile that predates it. Guarded by [guardKey] so it runs
  /// exactly once — a user who later deletes the shortcut won't have it
  /// return on the next launch. New installs already include it via
  /// [DefaultMarkdownShortcuts], so the append is a no-op there and only
  /// the flag is written.
  Future<void> _seedDefaultShortcutIfNeeded(
    String shortcutId,
    String guardKey,
  ) async {
    final done = await _db.userSettingsDao.getValue(guardKey);
    if (done == 'true') return;

    CustomMarkdownShortcut? proto;
    for (final s in DefaultMarkdownShortcuts.shortcuts) {
      if (s.id == shortcutId) {
        proto = s;
        break;
      }
    }

    if (proto != null) {
      bool changed = false;
      for (int i = 0; i < _profiles.length; i++) {
        final profile = _profiles[i];
        if (!profile.shortcuts.any((s) => s.id == shortcutId)) {
          _profiles[i] = profile.copyWith(
            shortcuts: [...profile.shortcuts, proto],
            updatedAt: DateTime.now(),
          );
          changed = true;
        }
      }
      if (changed) await _persist();
    }

    await _db.userSettingsDao.setValue(guardKey, 'true');
  }

  // ---------------------------------------------------------------------------
  // Internal persistence
  // ---------------------------------------------------------------------------

  Future<void> _load() async {
    // Load profiles
    final raw = await _db.userSettingsDao.getValue(_profilesKey);
    if (raw != null) {
      try {
        _profiles = MarkdownBarProfile.decodeList(raw);
      } catch (e) {
        debugPrint('[MarkdownBarService] Error decoding profiles: $e');
        _profiles = [];
      }
    }

    // Ensure the default profile always exists
    if (!_profiles.any((p) => p.id == MarkdownBarProfile.defaultProfileId)) {
      _profiles.insert(
        0,
        MarkdownBarProfile(
          id: MarkdownBarProfile.defaultProfileId,
          name: 'Default',
          isDefault: true,
          shortcuts: DefaultMarkdownShortcuts.shortcuts,
          updatedAt: DateTime.now(),
        ),
      );
      await _persist();
    }

    // Load active profile ID
    final activeId = await _db.userSettingsDao.getValue(_activeProfileKey);
    if (activeId != null && _profiles.any((p) => p.id == activeId)) {
      _activeProfileId = activeId;
    } else {
      _activeProfileId = MarkdownBarProfile.defaultProfileId;
    }

    // Attempt one-time legacy migration
    await migrateFromLegacy();

    // One-time: add newer default shortcuts to profiles created before
    // they shipped (runs after legacy migration so they aren't wiped).
    await _seedDefaultShortcutIfNeeded('default_ghost', _ghostSeedKey);
    await _seedDefaultShortcutIfNeeded('default_highlight', _highlightSeedKey);
    await _seedDefaultShortcutIfNeeded('default_callout', _calloutSeedKey);
    await _seedDefaultShortcutIfNeeded('default_money', _moneySeedKey);
    // The six money-op siblings ship together under one guard so the
    // whole family appears exactly once as a unit (the single-shortcut
    // helper can't be looped with a shared guard — it stamps the guard
    // after the first id and would skip the rest).
    await _seedDefaultShortcutBatchIfNeeded(const [
      'default_money_subtract',
      'default_money_multiply',
      'default_money_divide',
      'default_money_set',
      'default_money_total',
      'default_money_delta',
    ], _moneyOpsSeedKey);
    // Target shipped after the op batch, so it carries its own guard —
    // devices that already consumed the batch guard still receive it.
    await _seedDefaultShortcutIfNeeded(
      'default_money_target',
      _moneyTargetSeedKey,
    );
    // Checkpoint diff (`$^`) shipped after target, same pattern.
    await _seedDefaultShortcutIfNeeded('default_money_diff', _moneyDiffSeedKey);
    // Checkpoint span (`$~`) shipped after diff, same pattern.
    await _seedDefaultShortcutIfNeeded('default_money_span', _moneySpanSeedKey);
    // The two colour shortcuts ship together as one family.
    await _seedDefaultShortcutBatchIfNeeded(const [
      'default_color_text',
      'default_color_highlight',
    ], _colorSeedKey);
    await _ensureShortcut('default_generator');
  }

  /// Appends the default shortcut [shortcutId], as it ships, to every profile
  /// that lacks it, and writes only when one did.
  ///
  /// Without the guard its older siblings carry: a guard remembers that this
  /// database was seeded, not that the profiles in it were, so profiles
  /// restored from a backup older than the button would leave the feature
  /// without its only door. Nor is there a removal to respect — a built-in
  /// can be hidden and moved, never deleted.
  Future<void> _ensureShortcut(String shortcutId) async {
    final proto = DefaultMarkdownShortcuts.shortcuts.firstWhere(
      (s) => s.id == shortcutId,
    );
    var changed = false;
    for (var i = 0; i < _profiles.length; i++) {
      final profile = _profiles[i];
      if (profile.shortcuts.any((s) => s.id == shortcutId)) continue;
      _profiles[i] = profile.copyWith(
        shortcuts: [...profile.shortcuts, proto],
        updatedAt: DateTime.now(),
      );
      changed = true;
    }
    if (changed) await _persist();
  }

  /// Batch counterpart of [_seedDefaultShortcutIfNeeded]: appends every
  /// listed default shortcut missing from each pre-existing profile,
  /// persists once, then stamps [guardKey] so the whole family seeds
  /// exactly once.
  Future<void> _seedDefaultShortcutBatchIfNeeded(
    List<String> shortcutIds,
    String guardKey,
  ) async {
    final done = await _db.userSettingsDao.getValue(guardKey);
    if (done == 'true') return;

    final protos = <CustomMarkdownShortcut>[
      for (final s in DefaultMarkdownShortcuts.shortcuts)
        if (shortcutIds.contains(s.id)) s,
    ];

    if (protos.isNotEmpty) {
      bool changed = false;
      for (int i = 0; i < _profiles.length; i++) {
        final profile = _profiles[i];
        final missing = [
          for (final proto in protos)
            if (!profile.shortcuts.any((s) => s.id == proto.id)) proto,
        ];
        if (missing.isNotEmpty) {
          _profiles[i] = profile.copyWith(
            shortcuts: [...profile.shortcuts, ...missing],
            updatedAt: DateTime.now(),
          );
          changed = true;
        }
      }
      if (changed) await _persist();
    }

    await _db.userSettingsDao.setValue(guardKey, 'true');
  }

  Future<void> _persist() async {
    await _db.userSettingsDao.setValue(
      _profilesKey,
      MarkdownBarProfile.encodeList(_profiles),
    );
  }
}
