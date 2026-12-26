import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../utils/second_click.dart';

/// Keeps from [child] the clicks that belong to the one before them
/// ([SecondClick.follows]) and [isCaught] takes: nothing in it is pressed by
/// one, and nothing behind it.
///
/// A mouse that clicks a field's outside takes the keys from the field; a
/// caught click is no click, so the keys stay where they are.
class FollowingClickArea extends StatelessWidget {
  const FollowingClickArea({
    super.key,
    this.isCaught,
    this.onClick,
    required this.child,
  });

  /// Null takes all of them.
  final ValueGetter<bool>? isCaught;

  /// A caught click, once it is let go.
  final VoidCallback? onClick;

  final Widget child;

  static void _keepKeys(PointerDownEvent _) {
    final focused = FocusManager.instance.primaryFocus;
    if (focused == null) return;
    // Before the change this press may ask for, which the manager makes in a
    // microtask of its own, asked for later.
    scheduleMicrotask(() {
      if (focused.context != null) focused.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) => _ClickArea(
    // What [child] does not cover stays another's, as the corners of a card.
    behavior: HitTestBehavior.deferToChild,
    takes: (event) =>
        SecondClick.instance.follows(event) && (isCaught?.call() ?? true),
    onTaken: _keepKeys,
    onClick: onClick ?? _nothing,
    child: child,
  );

  static void _nothing() {}
}

/// Tells of the secondary button pressed on [child], with where, as a Mac
/// opens a context menu: on the press. Of areas one in the other the innermost
/// hears it alone.
///
/// Null [onPressed] is [child] alone.
class SecondaryClickArea extends StatelessWidget {
  const SecondaryClickArea({super.key, this.onPressed, required this.child});

  final ValueChanged<Offset>? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onPressed = this.onPressed;
    if (onPressed == null) return child;
    return _ClickArea(
      behavior: HitTestBehavior.opaque,
      takes: (event) => event.buttons == kSecondaryButton,
      onSecondaryPressed: onPressed,
      child: child,
    );
  }
}

/// [child] with a recognizer that has the clicks it [takes] at the press,
/// whatever else under the pointer would have had them.
///
/// Out of the semantics tree, where a recognizer reads as an action.
class _ClickArea extends StatelessWidget {
  const _ClickArea({
    required this.behavior,
    required this.takes,
    this.onTaken,
    this.onClick,
    this.onSecondaryPressed,
    required this.child,
  });

  final HitTestBehavior behavior;
  final bool Function(PointerDownEvent event) takes;
  final ValueChanged<PointerDownEvent>? onTaken;
  final VoidCallback? onClick;
  final ValueChanged<Offset>? onSecondaryPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: behavior,
    excludeFromSemantics: true,
    gestures: {
      _EagerTapRecognizer:
          GestureRecognizerFactoryWithHandlers<_EagerTapRecognizer>(
            _EagerTapRecognizer.new,
            (recognizer) => recognizer
              ..takes = takes
              ..onTaken = onTaken
              ..onTap = onClick
              ..onSecondaryTapDown = switch (onSecondaryPressed) {
                final onPressed? => (details) => onPressed(
                  details.globalPosition,
                ),
                null => null,
              },
          ),
    },
    child: child,
  );
}

/// A tap that claims the pointer as it goes down. The first to claim one wins
/// it, and the innermost is asked first.
class _EagerTapRecognizer extends TapGestureRecognizer {
  late bool Function(PointerDownEvent event) takes;
  ValueChanged<PointerDownEvent>? onTaken;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      takes(event) && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    onTaken?.call(event);
    resolve(GestureDisposition.accepted);
  }
}
