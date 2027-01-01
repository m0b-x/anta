import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/mac_layout.dart';
import 'mac_window.dart';

typedef _Form = ({
  ValueGetter<bool> isGone,
  ValueGetter<bool> isClean,
  ValueGetter<bool> isFrontmost,
  VoidCallback close,
  AsyncValueGetter<bool> ask,
});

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

  /// By number, the older the lower.
  final Map<int, _Form> _forms = {};

  /// What [registerDraft] was given, by numbers out of the forms' row: a form
  /// can lie over a small window as well as under it.
  final Map<int, AsyncValueGetter<bool>> _drafts = {};
  int _last = 0;
  bool _asking = false;
  final Completer<bool> _forced = Completer<bool>();

  @visibleForTesting
  bool get isEmpty => _forms.isEmpty && _drafts.isEmpty;

  List<int> get _newestFirst =>
      [..._forms.keys, ..._drafts.keys]..sort((a, b) => b.compareTo(a));

  /// Has a quit wait for the form until the returned function is called —
  /// from its `dispose`, and safe to call twice.
  ///
  /// A form that [isGone], though it may still play its exit, or that
  /// [isClean] lets the quit pass. Else [ask] puts the form's own question,
  /// and answers yes only when the form left by it: one that something else
  /// closed under its question was never given up. Nothing is asked unless
  /// the form [isFrontmost]; a clean form in its way is told to [close].
  ///
  /// Nothing is registered off the Mac's layout: closing a window is an exit
  /// request on Windows too, and there the answer stays what it was.
  VoidCallback register({
    required ValueGetter<bool> isGone,
    required ValueGetter<bool> isClean,
    required ValueGetter<bool> isFrontmost,
    required VoidCallback close,
    required AsyncValueGetter<bool> ask,
  }) {
    if (!MacLayout.active) return () {};
    final key = ++_last;
    _forms[key] = (
      isGone: isGone,
      isClean: isClean,
      isFrontmost: isFrontmost,
      close: close,
      ask: ask,
    );
    return () => _forms.remove(key);
  }

  /// Has a quit [settle] a small window before the forms under it are asked,
  /// until the returned function is called, as with [register]. What such a
  /// window holds belongs to the form under it, which then asks; a no holds the
  /// quit. A form over it is asked first, and a clean one in its way closes.
  VoidCallback registerDraft(AsyncValueGetter<bool> settle) {
    if (!MacLayout.active) return () {};
    final key = ++_last;
    _drafts[key] = settle;
    return () => _drafts.remove(key);
  }

  /// Lets every quit from here on pass unasked, one whose question is up
  /// included: for an exit the app itself demands, over a database that is
  /// closed already, where there is nothing left to stay for.
  void force() {
    if (!_forced.isCompleted) _forced.complete(true);
  }

  /// Asks the forms and settles the small windows, the newest first since it
  /// lies over the others, and stops at the first that stays.
  ///
  /// Without a limit, for a question waits for its user. A second quit
  /// meanwhile is refused and shows the question again.
  Future<bool> mayQuit() => _askAlone(_askForms);

  /// Puts [question], which is no form's, to the user under the rules of
  /// [mayQuit]: a second quit does not raise it again, and [force] passes it.
  /// One that cannot be put, and so throws, lets the quit through: it would
  /// fail the next time too, and leave only Force Quit.
  Future<bool> ask(AsyncValueGetter<bool> question) => _askAlone(() async {
    try {
      await _window.show();
      return await question();
    } catch (e, st) {
      _report(e, st, 'while asking whether to quit with work unwritten');
      return true;
    }
  });

  Future<bool> _askAlone(AsyncValueGetter<bool> question) async {
    if (_forced.isCompleted) return true;
    if (_asking) {
      await _window.show();
      return _refuse();
    }
    _asking = true;
    try {
      return await Future.any([question(), _forced.future]);
    } finally {
      _asking = false;
    }
  }

  /// A form that throws stays, and the quit with it: what it holds is still
  /// there. The next quit passes it by, since a form that cannot be asked
  /// would leave only Force Quit, which asks nobody.
  Future<bool> _askForms() async {
    late int asked;
    // Whether any form was in the way of [key] and closed, for it was clean.
    Future<bool> clearOver(int key) async {
      var hasClosed = false;
      for (final above in _newestFirst.takeWhile((above) => above != key)) {
        asked = above;
        await _drafts[above]?.call();
        final cover = _forms[above];
        if (cover != null && cover.isFrontmost() && cover.isClean()) {
          cover.close();
          hasClosed = true;
        }
      }
      asked = key;
      return hasClosed;
    }

    try {
      for (final key in _newestFirst) {
        asked = key;
        if (_drafts[key] case final settle?) {
          if (await settle()) continue;
          await _window.show();
          if (await clearOver(key) && await settle()) continue;
          return _refuse();
        }
        final form = _forms[key];
        if (form == null || form.isGone() || form.isClean()) continue;
        // Closing the window only hides it, and a question nobody sees would
        // hold the quit for ever.
        await _window.show();
        await clearOver(key);
        if (form.isGone()) continue;
        if (!form.isFrontmost()) return _refuse();
        if (!await form.ask()) return false;
      }
      return true;
    } catch (e, st) {
      _forms.remove(asked);
      _drafts.remove(asked);
      _report(e, st, 'while asking a form whether to quit');
      return false;
    }
  }

  static void _report(Object error, StackTrace stack, String context) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'anta quit',
          context: ErrorDescription(context),
        ),
      );

  /// Says no where the quit put no question that would say why: the window has
  /// come forward with what is in the way, and the system's alert sounds.
  bool _refuse() {
    unawaited(SystemSound.play(SystemSoundType.alert));
    return false;
  }
}
