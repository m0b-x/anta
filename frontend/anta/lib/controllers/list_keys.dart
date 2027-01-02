import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../constants/shell_metrics.dart';
import '../services/app_commands.dart';
import '../widgets/flat_row.dart';
import 'list_picks.dart';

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
    this.onAbove,
    this.onCount,
    this.picks,
  }) {
    rings.onFocusAsked = (id) {
      cameTo(id);
      picks?.cameTo(id);
    };
    node.addListener(_onFocus);
    scroll.addListener(_markAfterFrame);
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

  /// Deletes the row, or all that is picked where it is handed none.
  final ValueChanged<String?> onDelete;

  /// Takes the keys over the first row, for a list with something above it
  /// that they came from; without it they stay on that row.
  final VoidCallback? onAbove;

  /// Counts the row [id] up by + or =, [by] being 1, or down by −, -1, and once
  /// more for each repeat of a key that is held; null for a list whose rows
  /// count nothing, which leaves those keys to whoever is above it.
  final void Function(String id, int by)? onCount;

  /// What the keys pick; null for a list whose rows are not picked.
  final ListPicks? picks;

  /// Goes around the list.
  late final FocusNode node = FocusNode(
    debugLabel: 'Notes list',
    onKeyEvent: _onKey,
  );

  /// How often a row that is not built is looked for further down before it is
  /// given up: a list knows the height of what it has built alone.
  static const int _lookings = 8;

  /// How many rows a jump goes past in one frame. The list builds every row it
  /// is taken past, and rows that leave in one frame cost the square of their
  /// number, each being looked up among the listeners of what they all follow:
  /// from one end of 6,000 to the other in one go, the window stood still for
  /// six seconds.
  static const int _stride = 100;

  /// How much of what the list shows Page Up and Page Down go by, and in what
  /// time: `ScrollAction`'s own.
  static const double _pageShare = 0.8;
  static const Duration _pageTurn = Duration(milliseconds: 100);

  List<String> _rows = const [];
  bool _hasMore = false;
  bool _isReading = false;
  Object? _readIn;

  /// The row the keys are on, or were last.
  String? _on;

  /// Whether what the person did last was to press a key, and not the pointer:
  /// the ring is there for the keys alone. The framework's own word for that
  /// takes a mouse for the keys. A page that a key opened begins with it.
  bool _isKeyed = HardwareKeyboard.instance.logicalKeysPressed.any(
    (key) => !_isModifier(key),
  );

  /// Whether the ring was there before the key that is pressed now, which may
  /// be the one that shows it.
  bool _wasRinged = false;

  /// The row that the key which is held counts, for its repeats to be meant for
  /// that one alone; null for a press that counted none.
  String? _counting;

  /// Whether that key is the one that goes from control to control, and has not
  /// brought the keys to the list yet.
  bool _isTabbed = false;

  /// What a key asked for past the last row that is read: to go on by one, or
  /// to the very last. The [_readIn] it was asked for from tells how the read
  /// ended.
  ({bool toLast, bool picks, Object? from})? _goal;

  /// The step that is taken next on the way to a row that was not built as the
  /// list set out for it; null on none. A new way takes its place, for two at
  /// once would each find the list where the other has put it.
  Object? _way;
  bool _isDisposed = false;

  ({String? marked, bool isOnTheWay}) _said = (marked: null, isOnTheWay: false);
  bool _marksAfterFrame = false;

  /// The row with the keys while a person can see that it is: by its ring, in
  /// view. Null for one that has them and shows nothing, as after a click.
  ///
  /// It is still that row while the window is closed, for the menu bar is
  /// there then and has the window back first. Kept, and not looked up as it
  /// is asked for, so that [AppCommands] hears of each change of it.
  String? get marked => _said.marked;

  /// Whether the list is going to a row out of view, or on to its very last
  /// one, and nobody could say which row is meant meanwhile. Kept like
  /// [marked].
  bool get isOnTheWay => _said.isOnTheWay;

  void _mark() {
    if (_isDisposed) return;
    final on = _on;
    final isOnTheWay = _way != null || (_isReading && (_goal?.toLast ?? false));
    final isMarked =
        on != null &&
        !isOnTheWay &&
        _isKeyed &&
        AppCommands.hasKeys(node) &&
        _isInView(on);
    final said = (marked: isMarked ? on : null, isOnTheWay: isOnTheWay);
    if (said == _said) return;
    _said = said;
    AppCommands.instance.refresh();
  }

  /// As the list is scrolled or built anew, when a row may have come into view
  /// that is built only then.
  void _markAfterFrame() {
    if (_marksAfterFrame) return;
    _marksAfterFrame = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _marksAfterFrame = false;
      _mark();
    });
  }

  /// The list was laid out with other measures, which can take a row out of
  /// view with nothing scrolled: the window or the text has another size, or a
  /// line came to stand over the list.
  void laidOut() => _mark();

  /// Has the list take the keys, for the next one to be meant for it: a click
  /// leaves them where they were.
  void take() => node.requestFocus();

  /// Has the first row take the keys, by a key pressed over the list
  /// ([onAbove]); false for a list without rows, which leaves them there.
  bool enter() {
    final first = _rows.firstOrNull;
    if (first == null) return false;
    _isKeyed = true;
    cameTo(first);
    _reveal();
    return true;
  }

  /// The list has [rows] now, in the order they stand in, and [hasMore] to be
  /// read, of which it [isReading] the next page. While it is read again it
  /// says nothing: its rows stay until then. What they were [readIn] is another
  /// one with each answer, the same still after a page that could not be read,
  /// and null where there is none.
  ///
  /// To be called as the page builds, so what follows of it waits for the end
  /// of the frame.
  void update(
    List<String> rows, {
    required bool hasMore,
    bool isReading = false,
    Object? readIn,
  }) {
    picks?.update(rows);
    // The rows are other ones to the menu bar too, or have another label, and
    // no page is built anew by a read of its list.
    AppCommands.instance.refresh();
    _markAfterFrame();
    final before = _rows;
    _rows = rows;
    _hasMore = hasMore;
    _isReading = isReading;
    _readIn = readIn;
    node.skipTraversal = rows.isEmpty;
    final on = _on;
    final isGone = on != null && !rows.contains(on);
    if (isGone) _on = _nearestTo(on, before);
    // The page that was asked for is not on its way any more where the list was
    // read again in its place, as a sync has it do: it is asked for once more.
    final isReadAgain = readIn != null && !identical(readIn, _goal?.from);
    final goesOn =
        _goal != null &&
        rows.isNotEmpty &&
        (rows.length > before.length || isReadAgain);
    // Nor does it wait for one that could not be read: the next rows to come
    // would be taken for it.
    if (!goesOn && !isReading) _goal = null;
    final begins = _on == null && before.isEmpty && rows.isNotEmpty;
    if (!isGone && !goesOn && !begins) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDisposed) return;
      if (goesOn) {
        _goOn();
      } else if (begins) {
        _begin();
      } else if (_on case final heir?) {
        picks?.follow(heir);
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

  /// The row [id] has the keys now, by something that was done to it.
  void cameTo(String id) {
    _goal = null;
    _on = id;
    node.requestFocus();
    _show();
  }

  /// [cameTo] by a key that was pressed in the row itself, as the Return that
  /// leaves a field there: the row shows the ring, for [onCount] to count it
  /// with the next press, and the list stays where it is. Which keys those are
  /// is not seen here, where they are the field's.
  void cameByKey(String id) {
    _isKeyed = true;
    cameTo(id);
  }

  /// The row [id] was clicked, which has it [open] unless the click picks.
  void click(String id, VoidCallback open) {
    final keyboard = HardwareKeyboard.instance;
    _press(
      id,
      open,
      hasCommand: keyboard.isMetaPressed,
      hasShift: keyboard.isShiftPressed,
    );
  }

  void _press(
    String id,
    VoidCallback open, {
    bool hasCommand = false,
    bool hasShift = false,
  }) {
    final meaning =
        picks?.press(id, hasCommand: hasCommand, hasShift: hasShift) ??
        RowPress.opens;
    if (meaning == RowPress.nothing) return;
    cameTo(id);
    if (meaning == RowPress.opens) open();
  }

  /// The open note whose row [followOpen] came to last, whether the keys went
  /// to it or not.
  String? _followed;

  /// Something is new about the note open beside the list. Where it is another
  /// one the keys are on its row then, for the arrows to go on from what the
  /// person looks at, unless a ring or a selection says that they are
  /// elsewhere.
  void followOpen() {
    final open = openId();
    if (open == _followed) return;
    _followed = null;
    if (open == null || !_rows.contains(open)) return;
    _followed = open;
    if (_isRinged || (picks?.isActive ?? false)) return;
    _on = open;
    picks?.cameTo(open);
    _show();
  }

  bool get _isRinged => _isKeyed && node.hasPrimaryFocus && _on != null;

  void _show() {
    rings.showKeys(node.hasPrimaryFocus ? _on : null, isRinged: _isRinged);
    _mark();
  }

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
  ///
  /// The row is brought into view as it is chosen, and for a Tab. They come
  /// back in other ways too, as a dialog closes or the app is in front again,
  /// and the list stays then where it was scrolled to.
  void _begin() {
    if (!node.hasPrimaryFocus || !_isKeyed) return;
    final isChosen = _on == null;
    if (isChosen) {
      final open = openId();
      _on = _rows.contains(open) ? open : _rows.firstOrNull;
      if (_on case final on?) picks?.cameTo(on);
    }
    if (isChosen || _isTabbed) _reveal();
    _isTabbed = false;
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
    _wasRinged = _isRinged;
    _counting = null;
    _isTabbed = event.logicalKey == LogicalKeyboardKey.tab;
    if (node.hasPrimaryFocus || _isTabbed) {
      _isKeyed = true;
      _show();
    }
    return false;
  }

  void _onAnyPointer(PointerEvent event) {
    switch (event) {
      case PointerDownEvent():
        _isKeyed = _isTabbed = false;
      // The wheel or two fingers. Beside the list they are not about it.
      case PointerSignalEvent() || PointerPanZoomStartEvent()
          when (_way != null || _goal != null) &&
              node.rect.contains(event.position):
        break;
      default:
        return;
    }
    stay();
    _show();
  }

  /// Where the list was going to it goes no further: the person scrolls it, has
  /// it in another order now, or has gone on to something else.
  void stay() {
    _goal = null;
    _way = null;
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    // What has the keys in the list itself has its own use for them.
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
          when held == none || (held == shift && picks != null):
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
      case LogicalKeyboardKey.pageUp || LogicalKeyboardKey.pageDown
          when held == none:
        stay();
        _turnPage(event.logicalKey == LogicalKeyboardKey.pageUp ? -1 : 1);
      // The framework would take the keys to another column.
      case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowRight
          when held == none:
        break;
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter
          when held == none || held == control:
        final on = _on;
        if (isRepeat || on == null) break;
        _goal = null;
        held.control ? _openMenu(on) : _press(on, () => onOpen(on));
      // Picks alone: outside the mode it is nobody's.
      case LogicalKeyboardKey.space
          when held == none && (picks?.isMode ?? false):
        final on = _on;
        if (isRepeat || on == null) break;
        _press(on, () => onOpen(on));
      // With Shift as without: where + and − lie is the keyboard's.
      case LogicalKeyboardKey.add ||
              LogicalKeyboardKey.equal ||
              LogicalKeyboardKey.numpadAdd
          when onCount != null && (held == none || held == shift):
        _count(1, isRepeat: isRepeat);
      case LogicalKeyboardKey.minus || LogicalKeyboardKey.numpadSubtract
          when onCount != null && (held == none || held == shift):
        _count(-1, isRepeat: isRepeat);
      case LogicalKeyboardKey.backspace when held == command:
        if (isRepeat) break;
        _delete(wasRinged: _wasRinged);
      case LogicalKeyboardKey.keyA when held == command && picks != null:
        if (isRepeat) break;
        _goal = null;
        unawaited(picks!.pickAll());
      default:
        return KeyEventResult.ignored;
    }
    _mark();
    return KeyEventResult.handled;
  }

  /// The row with the keys, and only once it can be seen that they are on it,
  /// as for [_delete]: it changes what is stored, without a question. Else the
  /// press shows the ring or brings the row into view, and the next one counts.
  /// Its own repeats do not: a key that is held would begin to count as the row
  /// arrives.
  void _count(int by, {required bool isRepeat}) {
    final isPassing = isOnTheWay;
    _goal = null;
    final on = _on;
    if (isRepeat) {
      if (on == null || on != _counting || !_isRinged || !_isInView(on)) return;
    } else if (on == null) {
      _begin();
      _show();
      return;
    } else if (isPassing || !(_wasRinged || on == openId()) || !_isInView(on)) {
      _reveal();
      return;
    }
    _counting = on;
    onCount!(on, by);
  }

  /// Edit ▸ Delete as it is chosen. The key it shows is [_onKey]'s, for Flutter
  /// has one before the menu bar does. With the keys in the list, or the item
  /// is off.
  void delete() => _delete(wasRinged: _isKeyed);

  /// What is picked goes, or nothing while the mode has nothing picked. Else
  /// the row with the keys does, once it can be seen that they are on it: by
  /// the ring, if it was there before the press, or by the fill of the open
  /// note. A row that nothing marked is only shown, and the next press deletes
  /// it; so is one that the list was only passing on its way.
  void _delete({required bool wasRinged}) {
    final isPassing = isOnTheWay;
    _goal = null;
    if (picks case final picks? when picks.isActive) {
      if (picks.count > 0) onDelete(null);
      return;
    }
    final open = openId();
    final on = _on ?? (_rows.contains(open) ? open : null);
    if (on == null) return;
    if (!isPassing && (on == open || (wasRinged && _isInView(on)))) {
      onDelete(on);
    } else {
      _isKeyed = true;
      _show();
      _reveal();
    }
  }

  /// Whether the middle of the row [id] is in what the list shows.
  bool _isInView(String id) {
    final box = rings.boxOf(id);
    if (box == null || !scroll.hasClients) return false;
    final position = scroll.position;
    final middle = _offsetOf(box, atEnd: false) + box.size.height / 2;
    return middle >= position.pixels &&
        middle <= position.pixels + position.viewportDimension;
  }

  /// As the framework scrolls a list that has the keys within it, where this
  /// one has them around it. The ring stays on its row.
  void _turnPage(int by) {
    if (!scroll.hasClients) return;
    final position = scroll.position;
    unawaited(
      position.moveTo(
        position.pixels + by * _pageShare * position.viewportDimension,
        duration: _pageTurn,
        curve: Curves.easeInOut,
      ),
    );
  }

  void _step(int by, {required bool picks, required bool isRepeat}) {
    if (_rows.isEmpty) return;
    var at = _on == null ? -1 : _rows.indexOf(_on!);
    if (at < 0) at = _rows.indexOf(openId() ?? '');
    final to = at < 0 ? 0 : at + by;
    // Held down, the key stops at the first row.
    if (onAbove case final leave? when to < 0 && !isRepeat) {
      leave();
      return;
    }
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
    _goal = (toLast: toLast, picks: picks, from: _readIn);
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
    picks ? this.picks?.stretchTo(id) : this.picks?.stepTo(id);
    _show();
    _reveal();
  }

  /// Where the row's text begins, for there is no pointer to open it at.
  void _openMenu(String id) => _reveal(
    then: (box) {
      // They can go elsewhere on a long way.
      if (!node.hasPrimaryFocus) return;
      onMenu(
        id,
        box.localToGlobal(
          Offset(ShellMetrics.listTextInset, box.size.height / 2),
        ),
      );
    },
  );

  /// Brings the row with the keys into view, and has [then] follow once it is
  /// built there: for something that goes on in the row itself.
  void reveal(VoidCallback then) => _reveal(then: (_) => then());

  /// Brings the row with the keys into view with the one on either side of it,
  /// and [then] calls back with its box. At once and not in a movement, which
  /// a key held down would outrun; to one that is not built it is a way of
  /// some frames, which [stay] ends.
  void _reveal({ValueChanged<RenderBox>? then, int lookings = _lookings}) {
    _way = null;
    _look(then: then, lookings: lookings);
    _mark();
  }

  /// One frame of that: the row where it is built, else a step on the way.
  void _look({required ValueChanged<RenderBox>? then, required int lookings}) {
    final id = _on;
    final at = id == null ? -1 : _rows.indexOf(id);
    if (at < 0 || !scroll.hasClients) return;
    final position = scroll.position;
    if (!position.hasContentDimensions) return;
    void lookAgain({bool isOnTheWay = false}) {
      if (lookings == 0) return;
      final way = _way = Object();
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (_isDisposed || !identical(way, _way)) return;
          if (_on == id) {
            _reveal(then: then, lookings: isOnTheWay ? lookings : lookings - 1);
          } else {
            _way = null;
            _mark();
          }
        })
        ..scheduleFrame();
    }

    final box = rings.boxOf(id!);
    if (box == null) {
      final (:offset, :isOnTheWay) = _placeOf(at);
      // A way that comes no further is given up like a row that is not found.
      lookAgain(isOnTheWay: _jumpTo(offset) && isOnTheWay);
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
  /// from the nearest one that is as the rows between them are high. Further
  /// than a [_stride] away it is the end of one on the way there.
  ({double offset, bool isOnTheWay}) _placeOf(int at) {
    final (:box, :rows) = _nearestBuilt(at);
    final isOnTheWay = rows.abs() > _stride;
    if (at == 0 && !isOnTheWay) {
      return (offset: scroll.position.minScrollExtent, isOnTheWay: false);
    }
    if (box == null) return (offset: scroll.offset, isOnTheWay: false);
    final by = rows.clamp(-_stride, _stride);
    return (
      offset: _offsetOf(box, atEnd: false) + by * box.size.height,
      isOnTheWay: isOnTheWay,
    );
  }

  /// The built row nearest to the one at [at], and how many rows down from it
  /// that is, less than none for up; null while none is built.
  ({RenderBox? box, int rows}) _nearestBuilt(int at) {
    for (var away = 1; away < _rows.length; away++) {
      for (final near in [at - away, at + away]) {
        if (near < 0) continue;
        if (_neighbour(near) case final box?) return (box: box, rows: at - near);
      }
    }
    return (box: null, rows: 0);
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
    scroll.removeListener(_markAfterFrame);
    HardwareKeyboard.instance.removeHandler(_onAnyKey);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onAnyPointer);
    rings.onFocusAsked = null;
    node.dispose();
  }
}
