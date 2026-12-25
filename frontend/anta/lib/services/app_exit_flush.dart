import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';
import 'unsaved_work_registry.dart';

/// The answer to the platform's exit request (⌘Q, the last window closed):
/// [flush]'s, once [mayQuit] has passed, else the app stays and nothing is
/// written.
///
/// Two steps, because only the second has a limit: a question waits for its
/// user as long as it takes.
Future<AppExitResponse> answerExitRequest({
  required AsyncValueGetter<bool> mayQuit,
  required AsyncValueGetter<AppExitResponse> flush,
}) async => await mayQuit() ? flush() : AppExitResponse.cancel;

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
    await flushEach(afterwards, limit: unsavedWork.flushLimit);
  }

  await flush().timeout(
    limit,
    onTimeout: () => debugPrint('[AppExit] left with a flush still running'),
  );
  return AppExitResponse.exit;
}
