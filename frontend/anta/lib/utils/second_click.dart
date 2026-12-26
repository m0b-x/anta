import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import '../core/mac_layout.dart';

/// Whether a click of the mouse is the second of a pair, the one answer of the
/// Mac app.
///
/// No recognizer of double taps: that one holds back every single click until
/// it is sure no second one comes. Here the first acts at once, and only what
/// has a use for a second asks whether this is it.
///
/// Quick clicks in one place are a run: the third belongs to the second as the
/// second does to the first. What a run's first click has opened knows it by
/// [run], and so is not pressed by the rest of it.
class SecondClick {
  SecondClick._();

  static final SecondClick instance = SecondClick._();

  /// How far a click may be from the one before it to be its second: a hand
  /// that presses twice moves the mouse by a point or two.
  static const double slop = 5;

  /// A shell mounted anew asks before the one it replaces has left.
  int _listeners = 0;

  int _run = 0;
  int _count = 0;

  /// The press under way, and where and when the last click was let go.
  PointerDownEvent? _down;
  Offset? _lastAt;
  Duration _lastTime = Duration.zero;

  /// The number of the last run.
  int get run => _run;

  /// Which click of its run the last one is, from the moment it is pressed.
  int get count => _count;

  /// Hears every click of the app from now on; the shell's, for a panel lies
  /// outside its widgets and what is asked here has to know those clicks too.
  void listen() {
    if (_listeners++ > 0) return;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_hear);
    HardwareKeyboard.instance.addHandler(_hearKey);
  }

  void stopListening() {
    if (--_listeners > 0) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_hear);
    HardwareKeyboard.instance.removeHandler(_hearKey);
    _down = null;
    _lastAt = null;
  }

  /// Whether [event] begins a click that belongs to the one before it. Asked
  /// while the press is handed to the widgets under it, before it is heard
  /// here.
  bool follows(PointerDownEvent event) {
    final lastAt = _lastAt;
    if (lastAt == null || !MacLayout.active || !_isClick(event)) return false;
    final since = _timeOf(event) - _lastTime;
    return !since.isNegative &&
        since <= kDoubleTapTimeout &&
        _isNear(lastAt, event.position);
  }

  void _hear(PointerEvent event) {
    switch (event) {
      case PointerDownEvent():
        if (follows(event)) {
          _count++;
        } else {
          _run++;
          _count = 1;
        }
        _down = _isClick(event) ? event : null;
        _lastAt = null;
      case PointerUpEvent():
        final down = _down;
        if (down == null || down.pointer != event.pointer) return;
        _down = null;
        // Let go elsewhere it was a drag.
        if (!_isNear(down.position, event.position)) return;
        _lastAt = event.position;
        _lastTime = _timeOf(event);
      case PointerCancelEvent():
        if (_down?.pointer == event.pointer) _down = null;
      default:
    }
  }

  /// A key between two clicks parts them: what it opens was opened by no
  /// click, and none is to be swallowed there.
  bool _hearKey(KeyEvent event) {
    if (event is KeyDownEvent) {
      _run++;
      _count = 0;
      _lastAt = null;
    }
    return false;
  }

  static bool _isClick(PointerDownEvent event) =>
      event.kind == PointerDeviceKind.mouse && event.buttons == kPrimaryButton;

  static bool _isNear(Offset one, Offset other) =>
      (one - other).distance <= slop;

  /// By the event's own time, which a click that waited behind a slow frame
  /// keeps. One made inside the app carries none and has the time it is heard.
  static Duration _timeOf(PointerEvent event) =>
      event.timeStamp != Duration.zero
      ? event.timeStamp
      : Duration(microseconds: DateTime.now().microsecondsSinceEpoch);
}
