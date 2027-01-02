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
  /// Keyed by an identity of their own: two owners may hand in functions
  /// that compare equal, and one leaving must not take the other's out.
  final Map<Object, UnsavedWorkFlush> _flushes = {};

  final Map<Object, ValueGetter<bool>> _written = {};

  /// Adds [flush] to what [flushAll] waits for, until the returned function
  /// is called — from the owner's `dispose`, and safe to call twice.
  VoidCallback register(UnsavedWorkFlush flush) {
    final key = Object();
    _flushes[key] = flush;
    return () => _flushes.remove(key);
  }

  /// [register] for an owner that can say whether all it holds is stored:
  /// [isWritten] is what [hasUnwritten] asks it.
  VoidCallback registerHolder(
    UnsavedWorkFlush flush, {
    required ValueGetter<bool> isWritten,
  }) {
    final leave = register(flush);
    final key = Object();
    _written[key] = isWritten;
    return () {
      leave();
      _written.remove(key);
    };
  }

  /// Whether ending the app now would lose something: asked after [flushAll],
  /// which does not say what failed. An owner that cannot answer is taken to
  /// hold something.
  bool get hasUnwritten => _written.values.any((isWritten) {
    try {
      return !isWritten();
    } catch (e, st) {
      debugPrint('[UnsavedWorkRegistry] an owner did not answer: $e\n$st');
      return true;
    }
  });

  /// Runs every registered flush, started in the order they registered, and
  /// completes when each has finished, failed or run out of
  /// [AppConstants.unsavedWorkFlushLimit].
  ///
  /// Who registers while they run is waited for as well: a page disposed in
  /// the middle of its flush hands what is left to another owner.
  ///
  /// Never throws, and does not say what failed: an owner whose write failed
  /// still holds the work and reports it on its own surface.
  Future<void> flushAll() async {
    final asked = <Object>{};
    while (true) {
      final due = [
        for (final MapEntry(:key, value: flush) in _flushes.entries)
          if (asked.add(key)) flush,
      ];
      if (due.isEmpty) return;
      await flushEach(due);
    }
  }
}

/// Runs [flushes] side by side, each given
/// [AppConstants.unsavedWorkFlushLimit], and completes when all are done with.
/// One that throws or stalls is logged and left behind, so it costs neither
/// the others nor the caller.
Future<void> flushEach(Iterable<UnsavedWorkFlush> flushes) => Future.wait([
  // Copied: a flush may complete the work that unregisters its owner.
  for (final flush in List.of(flushes)) _flushWithinLimit(flush),
]);

Future<void> _flushWithinLimit(UnsavedWorkFlush flush) async {
  try {
    await flush().timeout(AppConstants.unsavedWorkFlushLimit);
  } catch (e, st) {
    debugPrint('[UnsavedWorkRegistry] flush not finished: $e\n$st');
  }
}
