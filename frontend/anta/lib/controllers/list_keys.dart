import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../constants/shell_metrics.dart';
import '../widgets/flat_row.dart';

/// The keys of a notes list in the Mac's list column: the row they are on, and
/// what each of them does there.
///
/// The list is one stop of Tab with one [node], and the row is a word of this
/// class and no focus of its own: a row that is scrolled away or read again is
/// built anew, and would take the keys with it. For the same reason a row is
/// known by its id, and a step builds nothing but the rings of [rings].
///
/// What the list has no use for is left to whoever is above it.
class ListKeys {
  ListKeys({
    required this.rings,
    required this.scroll,
    required this.openId,
    required this.onLoadMore,
    required this.onOpen,
    required this.onMenu,
    required this.onDelete,
    this.onCame,
    this.onStretch,
    this.onPickAll,
  }) {
    rings.onFocusAsked = (id) {
      cameTo(id);
      onCame?.call(id);
    };
    node.addListener(_onFocus);
    HardwareKeyboard.instance.addHandler(_onAnyKey);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onAnyPointer);
  }

  final RingedRows rings;
  final ScrollController scroll;

  /// The open note, whose row the keys begin at.
  final ValueGetter<String?> openId;
  final VoidCallback onLoadMore;
  final ValueChanged<String> onOpen;

  /// Opens the menu of a row at a global position.
  final void Function(String id, Offset at) onMenu;

  /// Deletes what is picked, else the row; null for one that is gone.
  final ValueChanged<String?> onDelete;

  /// The keys went to a row and pick nothing.
  final ValueChanged<String>? onCame;

  /// The keys went to a row with Shift held; null for a list whose rows are
  /// not picked.
  final ValueChanged<String>? onStretch;
  final VoidCallback? onPickAll;

  /// Goes around the list.
  late final FocusNode node = FocusNode(
    debugLabel: 'Notes list',
    onKeyEvent: _onKey,
  );

  /// How often a row that is not built is looked for further down before it is
  /// given up: a list knows the height of what it has built alone.
  static const int _lookings = 8;

  List<String> _rows = const [];
  bool _hasMore = false;

  /// The row the keys are on, or were last.
  String? _on;

  /// Whether what the person did last was to press a key, and not the pointer:
  /// the ring is there for the keys alone. The framework's own word for that
  /// takes a mouse for the keys. A page that a key opened begins with it.
  bool _isKeyed = HardwareKeyboard.instance.logicalKeysPressed.any(
    (key) => !_isModifier(key),
  );

  /// What a key asked for past the last row that is read: to go on by one, or
  /// to the very last.
  ({bool toLast, bool picks})? _goal;
  bool _isDisposed = false;

  /// Off while a search has its results where the rows were.
  set isOn(bool isOn) => node.canRequestFocus = isOn;

  /// Has the list take the keys, for the next one to be meant for it: a click
  /// leaves them where they were.
  void take() => node.requestFocus();

  /// The list has [rows] now, in the order they stand in, and [hasMore] to be
  /// read. While it is read again it says nothing: its rows stay until then.
  ///
  /// To be called as the page builds, so what follows of it waits for the end
  /// of the frame.
  void update(List<String> rows, {required bool hasMore}) {
    final before = _rows;
    _rows = rows;
    _hasMore = hasMore;
    node.skipTraversal = rows.isEmpty;
    final on = _on;
    final isGone = on != null && !rows.contains(on);
    if (isGone) _on = _nearestTo(on, before);
    final goesOn = _goal != null && rows.length > before.length;
    final begins = _on == null && before.isEmpty && rows.isNotEmpty;
    if (!isGone && !goesOn && !begins) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDisposed) return;
      if (goesOn) {
        _goOn();
      } else if (begins) {
        _begin();
      } else if (_on case final heir?) {
        onCame?.call(heir);
        if (_isRinged) _reveal();
      }
      _show();
    });
  }

  /// The row that took the place of [id] in [before], which it left: the next
  /// one that is still there, else the one above.
  String? _nearestTo(String id, List<String> before) {
    final at = before.indexOf(id);
    final left = _rows.toSet();
    for (final row in before.skip(at + 1)) {
      if (left.contains(row)) return row;
    }
    for (final row in before.take(at).toList().reversed) {
      if (left.contains(row)) return row;
    }
    return _rows.firstOrNull;
  }

  /// The row [id] was clicked, and has the keys now. What the click means
  /// beside that is its page's to know.
  void cameTo(String id) {
    _goal = null;
    _on = id;
    node.requestFocus();
    _show();
  }

  /// Another note is open beside the list. Where no ring says otherwise the
  /// keys are on its row: a delete would else take one that nothing marks.
  void followOpen() {
    final open = openId();
    if (_isRinged || open == null || !_rows.contains(open)) return;
    _on = open;
    _show();
  }

  bool get _isRinged => _isKeyed && node.hasPrimaryFocus && _on != null;

  void _show() =>
      rings.showKeys(node.hasPrimaryFocus ? _on : null, isRinged: _isRinged);

  void _onFocus() {
    if (node.hasPrimaryFocus) {
      _begin();
    } else {
      _goal = null;
    }
    _show();
  }

  /// Puts the keys on a row as they come to the list by a key; else the next
  /// one pressed does.
  void _begin() {
    if (!node.hasPrimaryFocus || !_isKeyed) return;
    if (_on == null) {
      final open = openId();
      _on = _rows.contains(open) ? open : _rows.firstOrNull;
      if (_on case final on?) onCame?.call(on);
    }
    _reveal();
  }

  static final Set<LogicalKeyboardKey> _modifiers = {
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.altRight,
    LogicalKeyboardKey.capsLock,
    LogicalKeyboardKey.fn,
  };

  static bool _isModifier(LogicalKeyboardKey key) => _modifiers.contains(key);

  /// Before whoever has the keys is told, so that a Tab into the list finds it
  /// said. Any other key pressed elsewhere is nothing to the list: Escape over
  /// a menu of it, or what is written in the note.
  bool _onAnyKey(KeyEvent event) {
    if (event is! KeyDownEvent || _isModifier(event.logicalKey)) return false;
    if (node.hasPrimaryFocus || event.logicalKey == LogicalKeyboardKey.tab) {
      _isKeyed = true;
      _show();
    }
    return false;
  }

  void _onAnyPointer(PointerEvent event) {
    if (event is! PointerDownEvent) return;
    _isKeyed = false;
    _goal = null;
    _show();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    // A field in the list, the search's, has its own use for them.
    if (!node.hasPrimaryFocus || event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final held = (
      command: keyboard.isMetaPressed,
      control: keyboard.isControlPressed,
      option: keyboard.isAltPressed,
      shift: keyboard.isShiftPressed,
    );
    final isRepeat = event is KeyRepeatEvent;
    const none = (command: false, control: false, option: false, shift: false);
    const shift = (command: false, control: false, option: false, shift: true);
    const command = (
      command: true,
      control: false,
      option: false,
      shift: false,
    );
    const control = (
      command: false,
      control: true,
      option: false,
      shift: false,
    );
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowDown
          when held == none || (held == shift && onStretch != null):
        _step(
          event.logicalKey == LogicalKeyboardKey.arrowUp ? -1 : 1,
          picks: held.shift,
          isRepeat: isRepeat,
        );
      case LogicalKeyboardKey.home when held == none:
        _goal = null;
        if (_rows.firstOrNull case final first?) _goTo(first);
      case LogicalKeyboardKey.end when held == none:
        if (_rows.lastOrNull case final last?) {
          _goTo(last);
          if (_hasMore) _askForMore(toLast: true);
        }
      // The framework would take the keys to another column.
      case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowRight
          when held == none:
        break;
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter
          when held == none || held == control:
        final on = _on;
        if (isRepeat || on == null) break;
        _goal = null;
        held.control ? _openMenu(on) : onOpen(on);
      case LogicalKeyboardKey.backspace when held == command:
        if (isRepeat) break;
        _goal = null;
        onDelete(_on);
      case LogicalKeyboardKey.keyA when held == command && onPickAll != null:
        _goal = null;
        onPickAll!();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _step(int by, {required bool picks, required bool isRepeat}) {
    if (_rows.isEmpty) return;
    var at = _on == null ? -1 : _rows.indexOf(_on!);
    if (at < 0) at = _rows.indexOf(openId() ?? '');
    final to = at < 0 ? 0 : at + by;
    if (to >= _rows.length && _hasMore) {
      // Held down it asks once: a read that failed is asked for again by the
      // next press.
      if (!isRepeat || _goal == null) {
        _askForMore(toLast: false, picks: picks);
      }
      return;
    }
    _goal = null;
    _goTo(_rows[to.clamp(0, _rows.length - 1)], picks: picks);
  }

  void _askForMore({required bool toLast, bool picks = false}) {
    _goal = (toLast: toLast, picks: picks);
    onLoadMore();
  }

  /// Does what [_goal] waited for, with further rows there.
  void _goOn() {
    final goal = _goal;
    _goal = null;
    if (goal == null || _rows.isEmpty) return;
    if (goal.toLast) {
      _goTo(_rows.last);
      if (_hasMore) _askForMore(toLast: true);
    } else {
      _step(1, picks: goal.picks, isRepeat: false);
    }
  }

  void _goTo(String id, {bool picks = false}) {
    _on = id;
    (picks ? onStretch : onCame)?.call(id);
    _show();
    _reveal();
  }

  /// Where the row's text begins, for there is no pointer to open it at.
  void _openMenu(String id) => _reveal(
    then: (box) => onMenu(
      id,
      box.localToGlobal(
        Offset(ShellMetrics.listTextInset, box.size.height / 2),
      ),
    ),
  );

  /// Brings the row with the keys into view with the one on either side of it,
  /// and [then] calls back with its box. At once and not in a movement, which
  /// a key held down would outrun.
  void _reveal({ValueChanged<RenderBox>? then, int lookings = _lookings}) {
    final id = _on;
    final at = id == null ? -1 : _rows.indexOf(id);
    if (at < 0 || !scroll.hasClients) return;
    final position = scroll.position;
    if (!position.hasContentDimensions) return;
    void lookAgain() {
      if (lookings == 0) return;
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (!_isDisposed && _on == id) {
            _reveal(then: then, lookings: lookings - 1);
          }
        })
        ..scheduleFrame();
    }

    final box = rings.boxOf(id!);
    if (box == null) {
      _jumpTo(_placeOf(at));
      lookAgain();
      return;
    }
    final least = at < _rows.length - 1 || _hasMore
        ? _offsetOf(_neighbour(at + 1) ?? box, atEnd: true)
        : position.maxScrollExtent;
    final most = at > 0
        ? _offsetOf(_neighbour(at - 1) ?? box, atEnd: false)
        : position.minScrollExtent;
    final hasMoved = _jumpTo(
      least <= most
          ? position.pixels.clamp(least, most)
          // No room for three rows.
          : _offsetOf(box, atEnd: false),
    );
    if (then == null) return;
    // The box is where it was until the list is laid out again.
    hasMoved ? lookAgain() : then(box);
  }

  RenderBox? _neighbour(int at) =>
      at < _rows.length ? rings.boxOf(_rows[at]) : null;

  /// Where the list is scrolled to with [box] at its top, or [atEnd] at its
  /// bottom.
  double _offsetOf(RenderBox box, {required bool atEnd}) =>
      RenderAbstractViewport.of(
        box,
      ).getOffsetToReveal(box, atEnd ? 1 : 0).offset;

  /// Where the row at [at], which is not built, is to be looked for: as far
  /// from the nearest one that is as the rows between them are high.
  double _placeOf(int at) {
    if (at == 0) return scroll.position.minScrollExtent;
    for (var away = 1; away < _rows.length; away++) {
      for (final near in [at - away, at + away]) {
        if (near < 0) continue;
        if (_neighbour(near) case final box?) {
          return _offsetOf(box, atEnd: false) + (at - near) * box.size.height;
        }
      }
    }
    return scroll.offset;
  }

  /// Whether that was another place than it is at.
  bool _jumpTo(double offset) {
    final position = scroll.position;
    final to = math.max(
      position.minScrollExtent,
      math.min(offset, position.maxScrollExtent),
    );
    if (to == position.pixels) return false;
    scroll.jumpTo(to);
    return true;
  }

  void dispose() {
    _isDisposed = true;
    HardwareKeyboard.instance.removeHandler(_onAnyKey);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onAnyPointer);
    rings.onFocusAsked = null;
    node.dispose();
  }
}
