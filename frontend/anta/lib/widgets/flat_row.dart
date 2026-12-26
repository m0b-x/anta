import 'package:flutter/widgets.dart';

/// Which rows of a flat list wear a ring, so that the lines above and below
/// one are not painted into it.
///
/// Apart from what the page says of a row ([FlatRow]): a ring comes and goes
/// with the keys, with a drag and with a menu, and repaints the rows' edges
/// without building the page.
class RingedRows extends ChangeNotifier {
  RingedRows() {
    FocusManager.instance
      ..addListener(_lookAtFocus)
      ..addHighlightModeListener(_onMode);
  }

  String? _focused;
  String? _dropTarget;

  /// The row that took the keys last, and the node it has them by.
  ({String id, FocusNode? node})? _keys;

  /// The menu that is open, told from the one before it, and its row.
  Object? _menu;
  String? _menuRow;
  bool _isDisposed = false;

  bool contains(String? id) =>
      id != null && (id == _focused || id == _dropTarget || id == _menuRow);

  /// Whether a menu that speaks for the row [id] is open. The row draws this
  /// ring itself, for it has neither the keys nor a drop.
  bool hasMenu(String id) => id == _menuRow;

  /// Rings the row [id] until [menu] is done. A menu may open the next one,
  /// for the same row or another, and the ring is then that one's.
  Future<void> whileMenu(String id, Future<void> Function() menu) async {
    final opened = _menu = Object();
    _ringMenu(id);
    try {
      await menu();
    } finally {
      if (identical(_menu, opened)) _ringMenu(null);
    }
  }

  void _ringMenu(String? id) {
    if (_isDisposed || id == _menuRow) return;
    _menuRow = id;
    notifyListeners();
  }

  /// The row [id] took the keys; to be called as it hears of it. That it lost
  /// them is looked for here: a row that leaves the list tells nobody.
  void tookKeys(String id) {
    _keys = (id: id, node: FocusManager.instance.primaryFocus);
    _lookAtFocus();
  }

  void _onMode(FocusHighlightMode _) => _lookAtFocus();

  /// By the rule of `FocusRing`, which draws the ring itself.
  void _lookAtFocus() {
    final focus = FocusManager.instance;
    final keys = _keys;
    final isShown =
        keys?.node != null &&
        identical(focus.primaryFocus, keys?.node) &&
        focus.highlightMode == FocusHighlightMode.traditional;
    final focused = isShown ? keys?.id : null;
    if (focused == _focused) return;
    _focused = focused;
    notifyListeners();
  }

  /// The row a dragged selection would drop into, null for none. A drag ends
  /// where the pointer is let go, and its page can be gone by then.
  set dropTarget(String? id) {
    if (_isDisposed || id == _dropTarget) return;
    _dropTarget = id;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    FocusManager.instance
      ..removeListener(_lookAtFocus)
      ..removeHighlightModeListener(_onMode);
    super.dispose();
  }
}

/// What a page of the Mac's list column says of one of its rows, for the row
/// to be drawn flat; null on a page that draws it as a card.
@immutable
class FlatRow {
  const FlatRow({
    required this.id,
    required this.rings,
    this.nextId,
    this.isNextFilled = false,
    this.isCurrent = false,
  });

  final String id;
  final RingedRows rings;

  /// The row under this one in its group, null for the last.
  final String? nextId;

  /// Whether that one is drawn filled, being selected or the open note's.
  final bool isNextFilled;

  /// Whether the note this row stands for is the one open beside the list,
  /// and no selection has the fill instead.
  final bool isCurrent;
}
