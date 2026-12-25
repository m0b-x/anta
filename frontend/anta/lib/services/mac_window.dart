import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/mac_layout.dart';
import 'unsaved_work_registry.dart';

/// The Mac app's native window, as Dart sees it: `MainFlutterWindow.swift` is
/// the other end of the channel.
///
/// Outside GetIt, like `LockScreenState`: there is one window for the life of
/// the process, it holds no database reference, and a toolbar has to be able
/// to read [leadingInset] wherever it is built.
class MacWindow {
  MacWindow({MethodChannel channel = const MethodChannel(channelName)})
    : _channel = channel;

  static const String channelName = 'com.alexzamfir.anta/mac_window';

  static const String showMethod = 'show';
  static const String leadingInsetMethod = 'leadingInset';
  static const String titleBarPressedMethod = 'titleBarPressed';
  static const String answeringQuitMethod = 'answeringQuit';
  static const String closeWindowMethod = 'closeWindow';
  static const String systemTitlesMethod = 'systemTitles';
  static const String checkMenuItemsMethod = 'checkMenuItems';
  static const String bringBackMethod = 'bringBack';

  /// The two calls that come from the window.
  static const String closeMethod = 'close';
  static const String leadingInsetChangedMethod = 'leadingInsetChanged';

  /// The app-wide instance.
  static final MacWindow instance = MacWindow();

  final MethodChannel _channel;
  final ValueNotifier<double> _leadingInset = ValueNotifier<double>(0);

  /// Counted, for a second quit can still slip in before the window has heard
  /// of the first, and the shorter answer must not end the longer one's hold.
  int _quitsAnswered = 0;

  /// Where the window's three buttons end, from its leading edge: what a
  /// toolbar in that corner keeps clear of, before any gap of its own. Zero in
  /// full screen, where the buttons are away, and until [attach] has asked.
  ValueListenable<double> get leadingInset => _leadingInset;

  /// Starts listening to the window. [onClose] writes what is unsaved when the
  /// close button is pressed; the window hides once it completes, or after a
  /// few seconds without it, so it can delay a hide but never refuse one.
  ///
  /// Awaited before the first frame, so that no toolbar is drawn under the
  /// buttons and then moved. Until it is called a close hides at once.
  Future<void> attach({required UnsavedWorkFlush onClose}) async {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case closeMethod:
          await onClose();
        case leadingInsetChangedMethod:
          _leadingInset.value = call.arguments as double;
        default:
          throw MissingPluginException('no ${call.method} on $channelName');
      }
    });
    final inset = await _invoke<double>(leadingInsetMethod);
    if (inset != null) _leadingInset.value = inset;
  }

  /// Brings the window back, as it was when it was hidden.
  Future<void> show() => _invoke<void>(showMethod);

  /// [show] for a window that is closed, on its way to it or in the Dock; one
  /// that is there is left as it is, and so is whatever panel has its keys.
  Future<void> bringBack() => _invoke<void>(bringBackMethod);

  /// Closes the window as its red button does: [attach]'s `onClose` writes,
  /// then the window hides. Not AppKit's `performClose:`, which beeps when the
  /// window answers that it stays open, as this one always does.
  Future<void> closeWindow() => _invoke<void>(closeWindowMethod);

  /// Names the menu items the system answers itself, by AppKit's selector.
  /// Flutter copies them out of the xib's menu, whose titles are English, each
  /// time a menu is set: so before the menu, and at every change of language.
  ///
  /// [inFullScreen] are the titles of those that read otherwise there. The
  /// window puts them in as it enters and takes them out as it leaves.
  Future<void> nameSystemItems(
    Map<String, String> titles, {
    Map<String, String> inFullScreen = const {},
  }) => _invoke<void>(systemTitlesMethod, {
    'titles': titles,
    'inFullScreen': inFullScreen,
  });

  /// Puts a check beside each of [items], a menu's title and an item's in it.
  /// Flutter's own menu has no notion of one; every menu it sets starts with
  /// none, so this follows each.
  Future<void> checkMenuItems(List<List<String>> items) =>
      _invoke<void>(checkMenuItemsMethod, items);

  /// Tells the window that nothing in the app wants the mouse press it handed
  /// over last, in the title bar's place and still held: it drags with it, or
  /// zooms on a double click.
  void titleBarPressed() => unawaited(_invoke<void>(titleBarPressedMethod));

  /// Runs [answer], which decides what becomes of a quit, with the window
  /// refusing any other meanwhile: Flutter's own delegate lets a second one
  /// end the app at once, unasked and with nothing written.
  ///
  /// The window has heard that it is over before this completes. An answer
  /// that lets the app go is carried out as one more quit, which would be
  /// refused as well.
  Future<T> whileAnsweringQuit<T>(AsyncValueGetter<T> answer) async {
    if (!MacLayout.active) return answer();
    if (_quitsAnswered++ == 0) {
      unawaited(_invoke<void>(answeringQuitMethod, true));
    }
    try {
      return await answer();
    } finally {
      if (--_quitsAnswered == 0) {
        await _invoke<void>(answeringQuitMethod, false);
      }
    }
  }

  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } catch (e) {
      debugPrint('[MacWindow] $method failed: $e');
      return null;
    }
  }
}
