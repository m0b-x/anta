import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../constants/app_bar_metrics.dart';
import '../core/mac_layout.dart';
import '../services/mac_window.dart';

/// Makes the top of [child], where a window has its title bar, move the window
/// and zoom it on a double click.
///
/// One for the whole window, above the navigator, so that a page without a
/// toolbar and one under a dialog's barrier can be dragged too. It hands the
/// window every mouse press in a toolbar's height from the top that nothing
/// else wants. The gesture arena says which those are: at once where no control
/// competes for the press, and for one that slips off a button or a barrier as
/// soon as that gives up its tap. A click is never taken from anything.
///
/// Off the Mac layout it is [child] alone.
class MacTitleBarArea extends StatelessWidget {
  const MacTitleBarArea({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MacLayout.active ? _TitleBarArea(child: child) : child;
}

class _TitleBarArea extends StatefulWidget {
  const _TitleBarArea({required this.child});

  final Widget child;

  @override
  State<_TitleBarArea> createState() => _TitleBarAreaState();
}

class _TitleBarAreaState extends State<_TitleBarArea> {
  late final _UnwantedPressRecognizer _presses = _UnwantedPressRecognizer(
    onUnwanted: MacWindow.instance.titleBarPressed,
    debugOwner: this,
  );

  @override
  void dispose() {
    _presses.dispose();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent event) {
    if (event.localPosition.dy < AppBarMetrics.toolbarHeight) {
      _presses.addPointer(event);
    }
  }

  // Translucent, so that a spot where the child draws nothing counts too.
  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: _onPointerDown,
    child: widget.child,
  );
}

/// Reports a mouse press that no other recognizer wants, while it is held.
///
/// It never claims the press, so it wins only by default: alone in the arena,
/// or left alone once every other member has given up. It leaves on the release,
/// before the arena is swept, so a click goes to whoever else is there.
class _UnwantedPressRecognizer extends OneSequenceGestureRecognizer {
  _UnwantedPressRecognizer({required this.onUnwanted, super.debugOwner})
    // The mouse alone: the window drags with the press AppKit gave it, and a
    // touch, which only the QA agent makes here, has none.
    : super(
        supportedDevices: const {PointerDeviceKind.mouse},
        allowedButtonsFilter: (buttons) => buttons == kPrimaryMouseButton,
      );

  final VoidCallback onUnwanted;

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      resolvePointer(event.pointer, GestureDisposition.rejected);
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void acceptGesture(int pointer) {
    stopTrackingPointer(pointer);
    invokeCallback<void>('onUnwanted', onUnwanted);
  }

  @override
  void rejectGesture(int pointer) => stopTrackingPointer(pointer);

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'unwanted press';
}
