import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../core/mac_layout.dart';
import '../services/mac_window.dart';

/// Makes [child], a toolbar in the title bar's place, move the window by its
/// empty area and zoom it on a double click there.
///
/// Empty is wherever nothing under the pointer listens to it: the gaps, the
/// ground and the title are, while a button, a disabled one too, or a field
/// keeps its press to itself. Decided by the hit test and not by a gesture
/// above the controls: a pan up here would win a press that slips on a button,
/// and a double tap would hold every button's tap back until it had timed out.
///
/// Off the Mac layout it is [child] alone.
class MacTitleBarArea extends StatelessWidget {
  const MacTitleBarArea({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MacLayout.active
      ? _TitleBarArea(
          onPressed: MacWindow.instance.titleBarPressed,
          child: child,
        )
      : child;
}

class _TitleBarArea extends SingleChildRenderObjectWidget {
  const _TitleBarArea({required this.onPressed, required super.child});

  final VoidCallback onPressed;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTitleBarArea(onPressed);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTitleBarArea renderObject,
  ) => renderObject.onPressed = onPressed;
}

class _RenderTitleBarArea extends RenderProxyBox {
  _RenderTitleBarArea(this.onPressed);

  VoidCallback onPressed;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    final above = result.path.length;
    hitTestChildren(result, position: position);
    final taken = result.path
        .skip(above)
        .any((entry) => entry.target is RenderPointerListener);
    if (!taken) result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    // The mouse alone: the window drags with the press AppKit gave it, and a
    // touch, which only the QA agent makes here, has none.
    if (event is PointerDownEvent &&
        event.kind == PointerDeviceKind.mouse &&
        event.buttons == kPrimaryMouseButton) {
      onPressed();
    }
  }
}
