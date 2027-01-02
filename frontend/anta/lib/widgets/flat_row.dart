import 'package:material_ui/material_ui.dart';

/// Which rows of a flat list wear a ring, so that the lines above and below
/// one are not painted into it, and which of them are built.
///
/// Apart from what the page says of a row ([FlatRow]): a ring comes and goes
/// with the keys, with a drag and with a menu, and repaints the rows' edges
/// without building the page.
class RingedRows extends ChangeNotifier {
  String? _keysRow;
  bool _isKeysRowRinged = false;
  String? _dropTarget;

  /// The menu that is open, told from the one before it, and its row.
  Object? _menu;
  String? _menuRow;
  bool _isDisposed = false;

  final Map<String, BuildContext> _built = {};

  /// Asked to give the keys to a row by a screen reader; null where the list
  /// has none to give.
  ValueChanged<String>? onFocusAsked;

  bool contains(String? id) =>
      id != null && (id == _dropTarget || isRinged(id));

  /// Whether the row [id] draws the ring of the keys or of its menu. A drop's
  /// is the row's own to know.
  bool isRinged(String id) =>
      id == _menuRow || (_isKeysRowRinged && id == _keysRow);

  /// Whether the row [id] has the keys, ringed or not: the list has one node
  /// of focus, and to a screen reader it is this row's.
  bool hasKeys(String id) => id == _keysRow;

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

  /// The row [id] has the keys, null for none of them, and shows it if
  /// [isRinged].
  void showKeys(String? id, {required bool isRinged}) {
    if (_isDisposed || (id == _keysRow && isRinged == _isKeysRowRinged)) return;
    _keysRow = id;
    _isKeysRowRinged = isRinged;
    notifyListeners();
  }

  /// The row a dragged selection would drop into, null for none. A drag ends
  /// where the pointer is let go, and its page can be gone by then.
  set dropTarget(String? id) {
    if (_isDisposed || id == _dropTarget) return;
    _dropTarget = id;
    notifyListeners();
  }

  /// The box of the row [id], null while it is scrolled out of what the list
  /// builds.
  RenderBox? boxOf(String id) => switch (_built[id]?.findRenderObject()) {
    final RenderBox box when box.attached && box.hasSize => box,
    _ => null,
  };

  @override
  void dispose() {
    _isDisposed = true;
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
    this.isOff = false,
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

  /// Whether rows are picked and this is one that nothing picks, the partner's:
  /// what is in it is drawn as off, and its ring as any other.
  final bool isOff;
}

/// The hover of a flat row that is filled, which shows none: the fill's own
/// colour with no alpha. A row that is clicked is filled under the pointer, and
/// ink that is there keeps its alpha as its colour changes: of plain
/// transparent, which is black, it would go on as a shade over the fill.
Color flatRowFilledHover(ColorScheme colors) =>
    colors.secondaryContainer.withValues(alpha: 0);

/// The node a flat row is to a screen reader, with the keys while the list has
/// them on it, and the place its list finds it by.
class FlatRowNode extends StatefulWidget {
  const FlatRowNode({
    super.key,
    required this.flat,
    required this.identifier,
    required this.isSelected,
    this.isButton = true,
    required this.child,
  });

  final FlatRow flat;
  final String identifier;

  /// Picked, or the open note's.
  final bool isSelected;

  /// Whether a click on the row opens something; not of one that only takes the
  /// keys.
  final bool isButton;

  final Widget child;

  @override
  State<FlatRowNode> createState() => _FlatRowNodeState();
}

class _FlatRowNodeState extends State<FlatRowNode> {
  @override
  void initState() {
    super.initState();
    _enter();
  }

  @override
  void didUpdateWidget(FlatRowNode oldWidget) {
    super.didUpdateWidget(oldWidget);
    _leave(oldWidget.flat);
    _enter();
  }

  @override
  void dispose() {
    _leave(widget.flat);
    super.dispose();
  }

  void _enter() => widget.flat.rings._built[widget.flat.id] = context;

  /// A row that is dragged by its handle is there twice for a while.
  void _leave(FlatRow flat) {
    final built = flat.rings._built;
    if (identical(built[flat.id], context)) built.remove(flat.id);
  }

  @override
  Widget build(BuildContext context) {
    final FlatRow(:id, :rings) = widget.flat;
    return ListenableBuilder(
      listenable: rings,
      // A container, not a merge: the drag handle stays a node of its own.
      builder: (context, child) => Semantics(
        container: true,
        identifier: widget.identifier,
        button: widget.isButton,
        selected: widget.isSelected,
        focusable: rings.onFocusAsked != null,
        focused: rings.hasKeys(id),
        onFocus: rings.onFocusAsked == null
            ? null
            : () => rings.onFocusAsked!(id),
        child: child,
      ),
      child: widget.child,
    );
  }
}
