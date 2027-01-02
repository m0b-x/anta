import 'package:flutter/foundation.dart';

/// Whether this process draws the Mac layout: the sidebar shell, panels in
/// place of sheets, and the Mac's set of sizes.
///
/// One answer per process, because sizes and the theme are read through it
/// and nothing that differs by layout can follow a change half-way. Until
/// [resolve] runs it is false, which is the app as the phone has it: a test
/// and a background isolate, neither of which runs `main`, stay on it.
///
/// Statics are per isolate, so a worker on the Mac reads false while the UI
/// reads true. Nothing run in one (`Isolate.run`, `compute`) may read
/// [active], or a size or a theme that follows it: read the value first and
/// hand it over.
abstract final class MacLayout {
  /// The environment variable that keeps the phone's layout on the Mac build
  /// when it is `1`, so a QA pass can still drive it there.
  ///
  /// The environment, not a build define, so that a relaunch is enough; not a
  /// setting, so that nothing is stored, backed up or synced; and not an
  /// argument to `main`, so that the runner's Swift reads the same switch
  /// before the window shows and `main` keeps its signature.
  static const String phoneLayoutVariable = 'ANTA_PHONE_LAYOUT';

  static bool? _active;

  /// Whether the Mac layout is on.
  static bool get active => _active ?? false;

  /// [mac] on the Mac layout, [phone] on any other: the words of a string
  /// that names a tap or the phone and so has a form of its own for the Mac,
  /// a key with `Mac` at its end (G28 of `docs/macos-settings.md`).
  static String words({required String phone, required String mac}) =>
      active ? mac : phone;

  /// Settles [active] for the life of the process; `main` calls it once,
  /// before the first `runApp`. A second call is a mistake the assert names,
  /// and in a release build, which has no asserts, the first answer stands.
  ///
  /// By [defaultTargetPlatform], never `Platform.isMacOS`: `dart:io` answers
  /// for the host, so on a Mac every test would be the Mac layout.
  static void resolve({required bool phoneLayout}) {
    assert(_active == null, 'the layout is settled once per process');
    _active ??= defaultTargetPlatform == TargetPlatform.macOS && !phoneLayout;
  }

  /// Whether [environment] asks for the phone's layout. Only `1` does, a rule
  /// short enough for the runner to repeat without the two drifting apart.
  static bool phoneLayoutRequested(Map<String, String> environment) =>
      environment[phoneLayoutVariable] == '1';

  /// Sets [active] for a test; null is the unresolved state again.
  @visibleForTesting
  static set debugActive(bool? value) => _active = value;
}
