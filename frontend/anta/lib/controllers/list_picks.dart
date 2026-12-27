import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/movable_item.dart';
import 'row_picker.dart';
import 'selection_controller.dart';

/// What a click on a row of the Mac's list means, or Return on it.
enum RowPress { nothing, picks, opens }

/// What the pointer and the keys pick in a list of the Mac's list column, into
/// its page's [SelectionController]: which of them pick, which end what is
/// picked, and what happens to it as rows leave. What a stretch of rows is,
/// [RowPicker] knows.
///
/// A selection is one of two. Command and Shift make one that any plain click
/// or arrow is the end of. *Select* in a menu begins the phone's mode, in which
/// a plain click picks, and which goes on with nothing picked.
class ListPicks {
  ListPicks({
    required SelectionController selection,
    required this.rows,
    required this.openId,
    required this.readAll,
    required this.onReadFailed,
    required this.isShown,
  }) : _selection = selection,
       _picker = RowPicker(selection) {
    _changes = selection.changes.listen((_) => _onChange());
  }

  final SelectionController _selection;
  final RowPicker _picker;

  /// The rows of the list in the order they stand in.
  final ValueGetter<List<PickableRow>> rows;

  /// The open note, whose row wears the fill of a picked one.
  final ValueGetter<String?> openId;

  /// Every row that can be picked, those the list has not read yet as well.
  final AsyncValueGetter<List<MovableItemRef>> readAll;
  final VoidCallback onReadFailed;

  /// Whether the list is seen, and nothing lies over it in its column.
  final ValueGetter<bool> isShown;

  late final StreamSubscription<void> _changes;

  /// Told from the one before it by whatever calls a read for [pickAll] off.
  int _generation = 0;
  bool _isReading = false;

  /// The rows that left in this turn. A write of many announces each alone.
  final Set<String> _leaving = {};
  Timer? _leavingTimer;

  bool get isActive => _selection.isActive;

  /// See [SelectionController.isMode].
  bool get isMode => _selection.isMode;
  int get count => _selection.count;

  MovableItemRef? _openRow(List<PickableRow> among) {
    final open = openId();
    if (open == null) return null;
    return among.where((row) => row.id == open).firstOrNull?.ref;
  }

  /// The row [id] was clicked, with Command or with Shift held or with neither,
  /// or Return was pressed on it. Answers what that meant: where it opens the
  /// row, the selection is over. The partner's row says nothing to a pick.
  RowPress press(String id, {bool hasCommand = false, bool hasShift = false}) {
    final all = rows();
    final row = all.where((row) => row.id == id).firstOrNull;
    if (row == null) return RowPress.nothing;
    if (!hasCommand && !hasShift && !isMode) {
      end();
      _picker.cameTo(id);
      return RowPress.opens;
    }
    if (row.ref == null) return RowPress.nothing;
    final open = _openRow(all);
    if (hasShift) {
      _picker.stretchTo(id, rows: all, open: open);
    } else {
      _picker.toggle(row, open: open?.id == id ? null : open);
    }
    return RowPress.picks;
  }

  /// *Select* in the menu of a row. Onto what Command or Shift picked it only
  /// adds: a plain click goes on ending that selection.
  void add(MovableItemRef ref) {
    _picker.cameTo(ref.id);
    if (isActive) {
      _selection.replaceAll({..._selection.items, ref});
    } else {
      _selection.add(ref);
    }
  }

  /// The keys are on the row [id] by none of their own, so that nothing is
  /// picked and nothing ends by it.
  void cameTo(String id) => _picker.cameTo(id);

  /// The keys went to [id], their own row having left the list.
  void follow(String id) => _picker.follow(id, rows: rows());

  /// An arrow, Home or End took the keys to the row [id]. Like a plain click it
  /// ends a selection, but for the mode, where it only goes on.
  void stepTo(String id) {
    if (!isMode) end();
    _picker.cameTo(id);
  }

  /// An arrow with Shift took the keys to the row [id].
  void stretchTo(String id) {
    final all = rows();
    _picker.stretchTo(id, rows: all, open: _openRow(all));
  }

  /// Picks every row. Those that are not read yet are read for it, once it was
  /// asked for: what is picked by then in another way stands, and so does what
  /// was picked before where the read fails.
  Future<void> pickAll() async {
    final generation = ++_generation;
    _isReading = true;
    List<MovableItemRef>? all;
    try {
      all = await readAll();
    } catch (e, stackTrace) {
      debugPrint('[ListPicks] rows to pick not read: $e\n$stackTrace');
    }
    if (generation != _generation) return;
    _isReading = false;
    if (!isShown()) return;
    all == null ? onReadFailed() : _picker.pickAll(all);
  }

  /// Drops what a read for [pickAll] is still to bring.
  void callOff() {
    _generation++;
    _isReading = false;
  }

  /// Ends the selection, or a read that was to make one, and answers whether
  /// there was either.
  bool end() {
    final hasEnded = isActive || _isReading;
    callOff();
    _selection.clear();
    return hasEnded;
  }

  /// The row [id] left the list.
  void left(String id) {
    _leaving.add(id);
    _leavingTimer ??= Timer(Duration.zero, () {
      _leavingTimer = null;
      _picker.left({..._leaving});
      _leaving.clear();
    });
  }

  void _onChange() {
    callOff();
    if (!isActive) _picker.ended();
  }

  void dispose() {
    callOff();
    _leavingTimer?.cancel();
    unawaited(_changes.cancel());
  }
}
