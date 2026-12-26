import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../constants/app_constants.dart';
import '../core/mac_layout.dart';
import 'mac_window.dart';
import 'quit_guard.dart';
import 'unsaved_work_registry.dart';

/// The answer to the platform's exit request (⌘Q, the last window closed):
/// [flush]'s, once [mayQuit] has passed, else the app stays and nothing is
/// written.
///
/// Two steps, because only the second has a limit: a question waits for its
/// user as long as it takes. The Mac's window hears of both, so that a second
/// quit cannot end the app under them.
Future<AppExitResponse> answerExitRequest({
  required AsyncValueGetter<bool> mayQuit,
  required AsyncValueGetter<AppExitResponse> flush,
  MacWindow? window,
}) => (window ?? MacWindow.instance).whileAnsweringQuit(
  () async => await mayQuit() ? flush() : AppExitResponse.cancel,
);

/// Ends the app where it cannot go on — its database closed, switched or
/// deleted — and has told the user so.
///
/// On the Mac that is a quit like any other, which a dirty form under the
/// page would refuse, and leave a button that does nothing; so the guard is
/// told first.
Future<void> forceAppExit({QuitGuard? guard}) {
  if (MacLayout.active) (guard ?? QuitGuard.instance).force();
  return SystemNavigator.pop();
}

/// Writes what is still unsaved, then lets the app go.
///
/// Always [AppExitResponse.exit], and within [limit] whatever the writes do:
/// a quit the user asked for must not turn into an app that stays.
///
/// [afterwards] runs once [unsavedWork] is done with, for the counters: a new
/// note's create releases the presses made before the note had an id, and
/// only then are they there to flush. The remembered location depends on
/// neither and simply goes with them.
Future<AppExitResponse> flushBeforeAppExit({
  required UnsavedWorkRegistry unsavedWork,
  required List<UnsavedWorkFlush> afterwards,
  Duration limit = AppConstants.appExitFlushLimit,
}) async {
  Future<void> flush() async {
    await unsavedWork.flushAll();
    await flushEach(afterwards);
  }

  await flush().timeout(
    limit,
    onTimeout: () => debugPrint('[AppExit] left with a flush still running'),
  );
  return AppExitResponse.exit;
}
