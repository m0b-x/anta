import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart' show CodeEditor;

/// Keeps the Mac's focus lines for who uses the keyboard: a press of the
/// pointer takes them off every control, though one keeps the keys, and the
/// first key that moves the focus or presses a control brings them back.
///
/// Flutter's own rule calls a mouse a keyboard's companion and shows the line
/// after a click too, where the row a date was just picked for is then the
/// loudest thing on the form. The mode it has for a finger is the one that
/// draws none, and whatever draws a line asks for the mode already, so it is
/// said here once and by no control.
abstract final class KeyFocusLines {
  static final Set<LogicalKeyboardKey> _keys = {
    LogicalKeyboardKey.tab,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.pageUp,
    LogicalKeyboardKey.pageDown,
    LogicalKeyboardKey.home,
    LogicalKeyboardKey.end,
  };

  /// Hears every press of the app from now on, for as long as it runs.
  static void install() {
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  /// Gives the choice back to Flutter. For a test: the mode is the process's.
  @visibleForTesting
  static void uninstall() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    HardwareKeyboard.instance.removeHandler(_onKey);
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  }

  static void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent) _set(FocusHighlightStrategy.alwaysTouch);
  }

  /// The line comes once the key has been answered, in the same turn: a day
  /// whose line does not show is not one that ↩ picks (F41 of
  /// `docs/macos-calendar-forms.md`), and the grid asks while it has the key.
  static bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent &&
        _keys.contains(event.logicalKey) &&
        !HardwareKeyboard.instance.isMetaPressed &&
        !(event.logicalKey == LogicalKeyboardKey.space && _isInText)) {
      scheduleMicrotask(() => _set(FocusHighlightStrategy.alwaysTraditional));
    }
    return false;
  }

  /// Whether what is typed goes into a text. The editor is no `EditableText`.
  static bool get _isInText {
    final focused = FocusManager.instance.primaryFocus?.context;
    return focused != null &&
        (focused.findAncestorWidgetOfExactType<EditableText>() != null ||
            focused.findAncestorWidgetOfExactType<CodeEditor>() != null);
  }

  static void _set(FocusHighlightStrategy strategy) {
    final manager = FocusManager.instance;
    final before = manager.highlightMode;
    manager.highlightStrategy = strategy;
    if (manager.highlightMode != before && !_isInText) _redraw();
  }

  /// Builds what is round the control with the keys again: Material's buttons
  /// and the pickers' grids read the mode as they are built and hear of no
  /// change, so a line would stay after a click that changes nothing else. No
  /// further than the sheet or the page's body, which draw none themselves.
  static void _redraw() {
    final focused = FocusManager.instance.primaryFocus;
    if (focused == null || focused is FocusScopeNode) return;
    final end = focused.enclosingScope?.context;
    focused.context?.visitAncestorElements((element) {
      if (identical(element, end) || element.widget is Scaffold) return false;
      if (element is StatefulElement) element.markNeedsBuild();
      return true;
    });
  }
}
