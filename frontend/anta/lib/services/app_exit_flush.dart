import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';
import 'unsaved_work_registry.dart';

/// The answer to the platform's exit request (⌘Q, the last window closed):
/// writes what is still unsaved, then lets the app go.
///
/// Always [AppExitResponse.exit], and within [limit] whatever the writes do:
/// a quit the user asked for must not turn into an app that stays.
///
/// [afterwards] runs once [unsavedWork] is done with — the counters and the
/// remembered location, which saving a new note can still add to.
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
