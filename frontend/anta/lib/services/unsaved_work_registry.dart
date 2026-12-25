import 'dart:async';

import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';

/// Writes what its owner still holds only in memory, and completes once the
/// database has it. With nothing unsaved it completes at once.
typedef UnsavedWorkFlush = Future<void> Function();

/// Who holds work that is not in the database yet, so that whoever is about
/// to end or hide the surface it lives on can wait for all of it.
///
/// A desktop quit needs it: no lifecycle state comes before one, so the
/// flushes that hang on `paused` and `detached` never run, and nothing else
/// can find the open editors, let alone await them. A registry rather than a
/// lookup through the tree, because the one who asks sits above every page.
///
/// Holds no database reference, so a database switch leaves it alone.
class UnsavedWorkRegistry {
  UnsavedWorkRegistry({this.flushLimit = AppConstants.unsavedWorkFlushLimit});

  /// How long [flushAll] waits for any one flush.
  final Duration flushLimit;

  /// Keyed by an identity of their own: two owners may hand in functions
  /// that compare equal, and one leaving must not take the other's out.
  final Map<Object, UnsavedWorkFlush> _flushes = {};

  /// Adds [flush] to what [flushAll] waits for, until the returned function
  /// is called — from the owner's `dispose`, and safe to call twice.
  VoidCallback register(UnsavedWorkFlush flush) {
    final key = Object();
    _flushes[key] = flush;
    return () => _flushes.remove(key);
  }

  /// Runs every registered flush, started in the order they registered, and
  /// completes when each has finished, failed or run out of [flushLimit].
  ///
  /// Never throws, and does not say what failed: an owner whose write failed
  /// still holds the work and reports it on its own surface.
  Future<void> flushAll() => flushEach(_flushes.values, limit: flushLimit);
}

/// Runs [flushes] side by side, each given [limit], and completes when all
/// are done with. One that throws or stalls is logged and left behind, so it
/// costs neither the others nor the caller.
Future<void> flushEach(
  Iterable<UnsavedWorkFlush> flushes, {
  required Duration limit,
}) => Future.wait([
  // Copied: a flush may complete the work that unregisters its owner.
  for (final flush in List.of(flushes)) _flushWithin(limit, flush),
]);

Future<void> _flushWithin(Duration limit, UnsavedWorkFlush flush) async {
  try {
    await flush().timeout(limit);
  } catch (e, st) {
    debugPrint('[UnsavedWorkRegistry] flush not finished: $e\n$st');
  }
}
