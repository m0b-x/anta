import 'dart:async';

import '../models/movable_item.dart';

/// In-memory controller that holds the current multi-select state for the
/// folder content page. Exposes a broadcast stream so widgets can react
/// without rebuilding the whole page.
///
/// One instance per page (do NOT register globally) — selection state is
/// inherently view-scoped.
class SelectionController {
  final Map<MovableItemRef, MovableItemRef> _selected = {};
  final _changesController = StreamController<Set<MovableItemRef>>.broadcast();
  // Tracks whether the user is in selection mode independently of how many
  // items are currently selected. Without this, "deselect all" would exit
  // the mode entirely (because isActive would flip to false).
  bool _modeActive = false;

  Stream<Set<MovableItemRef>> get changes => _changesController.stream;

  bool get isActive => _modeActive || _selected.isNotEmpty;
  int get count => _selected.length;
  Set<MovableItemRef> get items => _selected.values.toSet();

  bool contains(MovableItemRef ref) => _selected.containsKey(ref);

  void toggle(MovableItemRef ref) {
    if (_selected.containsKey(ref)) {
      _selected.remove(ref);
    } else {
      _selected[ref] = ref;
      _modeActive = true;
    }
    _emit();
  }

  void add(MovableItemRef ref) {
    if (_selected.containsKey(ref)) {
      return;
    }
    _selected[ref] = ref;
    _modeActive = true;
    _emit();
  }

  /// Select everything in [refs] with a single notification. "Select all" ran
  /// [add] per row, so a page of forty rebuilt itself forty times for one tap.
  void addAll(Iterable<MovableItemRef> refs) {
    var added = false;
    for (final ref in refs) {
      if (_selected.containsKey(ref)) continue;
      _selected[ref] = ref;
      added = true;
    }
    if (!added && _modeActive) return;
    _modeActive = true;
    _emit();
  }

  /// Enter selection mode with nothing selected yet. Use this for the menu
  /// row that starts a selection the user has not long-pressed into.
  void activate() {
    if (_modeActive) return;
    _modeActive = true;
    _emit();
  }

  /// Deselect every item but stay in selection mode. Use this for the
  /// app-bar "deselect all" action.
  void deselectAll() {
    if (_selected.isEmpty) return;
    _selected.clear();
    _emit();
  }

  /// Whether the mode is on by itself: a plain click picks, and an empty
  /// selection goes on. Off while the Mac's modifier keys alone have picked
  /// ([replaceAll]).
  bool get isMode => _modeActive;

  /// Picks [refs] and nothing else, leaving the mode as it is: without it a
  /// selection that loses its last row is over.
  void replaceAll(Iterable<MovableItemRef> refs) {
    final picked = {for (final ref in refs) ref: ref};
    if (picked.length == _selected.length &&
        picked.keys.every(_selected.containsKey)) {
      return;
    }
    _selected
      ..clear()
      ..addAll(picked);
    _emit();
  }

  /// Lets go of what [isGone] says has left the list. The selection ends with
  /// its last row, the mode too.
  void letGoOf(bool Function(MovableItemRef ref) isGone) {
    final before = _selected.length;
    _selected.removeWhere((ref, _) => isGone(ref));
    if (_selected.length == before) return;
    if (_selected.isEmpty) _modeActive = false;
    _emit();
  }

  /// Exit selection mode entirely. Use this for the app-bar cancel/back
  /// actions.
  void clear() {
    final wasActive = _modeActive || _selected.isNotEmpty;
    _selected.clear();
    _modeActive = false;
    if (wasActive) _emit();
  }

  void _emit() {
    if (_changesController.isClosed) return;
    _changesController.add(items);
  }

  void dispose() {
    _changesController.close();
  }
}
