import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/mac_layout.dart';
import 'mac_window.dart';

typedef _Form = ({ValueGetter<bool> isClean, AsyncValueGetter<bool> ask});

/// The open forms that a quit of the Mac app has to ask first.
///
/// Beside `UnsavedWorkRegistry` and not part of it: that one writes what it
/// is told of and never asks, so a window can always hide. A form left half
/// made cannot be written, only finished or given up, and that is its user's
/// to say.
///
/// Outside GetIt, like [MacWindow]: it holds no database reference, and a
/// sheet has to find it wherever it is opened.
class QuitGuard {
  QuitGuard({MacWindow? window}) : _window = window ?? MacWindow.instance;

  /// The app-wide instance.
  static final QuitGuard instance = QuitGuard();

  final MacWindow _window;

  /// Oldest first, each under an identity of its own.
  final Map<Object, _Form> _forms = {};
  bool _asking = false;

  @visibleForTesting
  bool get isEmpty => _forms.isEmpty;

  /// Has a quit wait for the form until the returned function is called —
  /// from its `dispose`, and safe to call twice. A form that [isClean] lets
  /// it pass; else [ask] puts the form's own question and answers whether the
  /// app may quit over it.
  ///
  /// Nothing is registered off the Mac's layout: closing a window is an exit
  /// request on Windows too, and there the answer stays what it was.
  VoidCallback register({
    required ValueGetter<bool> isClean,
    required AsyncValueGetter<bool> ask,
  }) {
    if (!MacLayout.active) return () {};
    final key = Object();
    _forms[key] = (isClean: isClean, ask: ask);
    return () => _forms.remove(key);
  }

  /// Asks the forms, the newest first since it lies over the others, and
  /// stops at the first that stays.
  ///
  /// Without a limit, for a question waits for its user. A second quit
  /// meanwhile is refused and shows the question again. A form that throws
  /// stays, and the quit with it: what it holds is still there.
  Future<bool> mayQuit() async {
    if (_asking) {
      await _window.show();
      return false;
    }
    _asking = true;
    try {
      for (final key in _forms.keys.toList().reversed) {
        final form = _forms[key];
        if (form == null || form.isClean()) continue;
        // Closing the window only hides it, and a question nobody sees would
        // hold the quit for ever.
        await _window.show();
        if (!await form.ask()) return false;
      }
      return true;
    } catch (e, st) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: e,
          stack: st,
          library: 'anta quit',
          context: ErrorDescription('while asking a form whether to quit'),
        ),
      );
      return false;
    } finally {
      _asking = false;
    }
  }
}
