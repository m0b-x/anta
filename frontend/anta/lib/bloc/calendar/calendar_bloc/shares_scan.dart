part of '../calendar_bloc.dart';

/// Whether a list holds a partner's event or one shared by me — the two
/// flags every loaded state carries, from one pass per list.
mixin _CalendarBlocSharesScan on _CalendarBlocService {
  /// The service notes, as it maps its rows, whether the list may hold a
  /// partner's event or one with its own mark, and the catalogue whether a
  /// category of mine is shared: the events are walked only for a question
  /// one of those leaves open, so an account that shares nothing either way
  /// pays no pass at all.
  void _scanShares(List<CalendarEvent> events) {
    final revision = CalendarCategories.revision;
    if (identical(events, _sharesScanned) &&
        revision == _sharesScannedRevision) {
      return;
    }
    _sharesScanned = events;
    _sharesScannedRevision = revision;
    final service = _service;
    final askPartner = service?.mayHoldPartnerEvents ?? true;
    final askShared =
        CalendarCategories.anySharedByMe || (service?.mayHoldOwnMarks ?? true);
    var partner = false;
    var shared = false;
    if (askPartner || askShared) {
      for (final event in events) {
        if (event.fromPartner) {
          partner = true;
        } else if (askShared &&
            !shared &&
            CalendarCategories.shareOf(event) != null) {
          shared = true;
        }
        if ((partner || !askPartner) && (shared || !askShared)) break;
      }
    }
    _partnerHeld = partner;
    _sharedHeld = shared;
  }

  /// [CalendarPageLoaded.holdsPartnerEvents] for [events], scanned once
  /// per list.
  bool _holdsPartner(List<CalendarEvent> events) {
    _scanShares(events);
    return _partnerHeld;
  }

  /// [CalendarPageLoaded.holdsSharedByMe] for [events], from the same pass.
  bool _holdsShared(List<CalendarEvent> events) {
    _scanShares(events);
    return _sharedHeld;
  }
}
