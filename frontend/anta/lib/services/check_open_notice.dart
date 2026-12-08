import 'package:flutter/foundation.dart';

import '../models/alert_payload.dart';

/// Holds a check notification's tap until there is a Checks page with a list
/// to open the check from (`docs/calendar-checks-roadmap.md` §4.11).
///
/// The [AlertSkipNotice] shape, for its reason: a live Checks page cannot be
/// handed a constructor argument and a pushed one has no list yet, so the
/// request waits here, the drain opens the Checks page, and the page takes
/// the request once its list has landed. One pending request rather than a
/// queue: a second tap replaces the first.
class CheckOpenNotice extends ChangeNotifier {
  static final CheckOpenNotice instance = CheckOpenNotice();

  /// How long a request waits for a page to serve it — tap to serve, nothing
  /// else; [AlertSkipNotice.freshness]'s span.
  static const Duration freshness = Duration(minutes: 5);

  @visibleForTesting
  DateTime Function() clock = DateTime.now;

  ({String checkId, DateTime at})? _pending;

  bool get hasPending => _pending != null;

  /// Holds the check [payload] names — unless it names none, or a database
  /// other than [activeDatabase]: two databases restored from one backup
  /// share check ids, so the id alone could open another database's check
  /// here (the reason [AlertSkipNotice.publish] gives).
  void publish(AlertPayload payload, {required String activeDatabase}) {
    final checkId = payload.checkId;
    if (checkId == null || payload.database != activeDatabase) return;
    _pending = (checkId: checkId, at: clock());
    notifyListeners();
  }

  /// Hands over the pending check's id and clears it, or null when there is
  /// none — or when it is older than [freshness].
  String? take() {
    final pending = _pending;
    _pending = null;
    if (pending == null) return null;
    if (clock().difference(pending.at) > freshness) return null;
    return pending.checkId;
  }

  @visibleForTesting
  void clearForTesting() {
    _pending = null;
    clock = DateTime.now;
  }
}
