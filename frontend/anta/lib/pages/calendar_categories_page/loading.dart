part of '../calendar_categories_page.dart';

/// Reading the catalogue, its counts and the share around it, following what
/// moves them behind the page, and the search query that narrows the list.
mixin _CategoriesLoading on _CategoriesPageBase {
  /// Re-reads the catalogue and the counts when the store moved behind the
  /// page, guarded on the facade revision (the overview's shape) so the signal
  /// this page's own delete now fires costs nothing.
  ///
  /// The partner's section is followed apart from that guard: hiding one of
  /// theirs narrows [CalendarCategories.partnerShown] without a revision,
  /// and the signal is all that says so.
  void _onExternalChange(CalendarExternalChange change) {
    if (!mounted) return;
    if (_categoryRevision != CalendarCategories.revision) {
      _refresh();
      unawaited(_refreshCounts());
    }
    unawaited(_refreshPartner(recount: change.eventsMerged));
  }

  Future<void> _load() async {
    // Independent resolves, so start both before awaiting either. Reaching
    // this page means the calendar has already been open, so the event
    // service is a warm singleton and its `getInstance()` costs nothing.
    final categoryFuture = CategoryService.getInstance();
    final eventFuture = CalendarEventService.getInstance();
    // Read before the first frame of rows, so a shared row's caption never
    // grows "Shared" under the finger — unless the pairing service already
    // knows there is no pair: someone who never paired opens nothing for
    // sharing and waits on nothing new (§9).
    final shareFuture = PairingService.pairedInMemory == false
        ? null
        : _openShare(categoryFuture);
    try {
      final service = await categoryFuture;
      final eventService = await eventFuture;
      final counts = await eventService.countByCategory();
      final share = shareFuture == null ? null : await shareFuture;
      // The partner's rows wait on their counts as mine do, and only while
      // paired with one of theirs to list.
      final partner = share == null
          ? const <CalendarCategory>[]
          : _partnerOf(share.service.availability);
      final partnerCounts = partner.isEmpty
          ? const <String, int>{}
          : await eventService.countPartnerByCategory();
      if (!mounted) return;
      setState(() {
        _service = service;
        _eventService = eventService;
        _categories = service.categories;
        _categoryRevision = CalendarCategories.revision;
        _counts = counts;
        if (share != null) {
          _shareService = share.service;
          _share = share.service.availability;
          _look = share.look;
          _shareAlerts = share.alerts;
          _partner = partner;
          _partnerCounts = partnerCounts;
        }
        _isLoading = false;
      });
      if (shareFuture == null) {
        _pairings = PairingService.writtenInMemory?.listen(_onPairingWritten);
      } else {
        _followShare();
      }
    } catch (e) {
      // Either `getInstance()` can throw — a database that failed to open
      // after a switch. Without this the spinner is the page for good and the
      // error escapes as an unhandled async error; the empty list at least
      // says the catalogue could not be read and leaves the page usable.
      debugPrint('[CalendarCategoriesPage] Load failed: $e');
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  /// Follows the open share service's availability while the page is open.
  void _followShare() {
    _shareChanges = _shareService?.changes.listen((next) {
      if (!mounted || next == _share) return;
      setState(() => _share = next);
      // A pair that ends takes the section with it at once.
      unawaited(_refreshPartner());
    });
  }

  /// A pair written while the page is open, which opened as not paired:
  /// sharing is opened as [_load] opens it, and from then on followed as
  /// that service says.
  Future<void> _onPairingWritten(PairingStatus status) async {
    if (status.pairId == null || _shareService != null) return;
    unawaited(_pairings?.cancel());
    _pairings = null;
    final share = await _openShare(CategoryService.getInstance());
    if (share == null || !mounted) return;
    setState(() {
      _shareService = share.service;
      _share = share.service.availability;
      _look = share.look;
      _shareAlerts = share.alerts;
    });
    _followShare();
    await _refreshPartner();
  }

  /// The share service, the looks and the alerts setting, or null when
  /// sharing cannot be read — a database with none set up reads as never
  /// paired. The two settings are read together, the alerts setting only
  /// when [catalogue] lists a partner row for it to caption.
  Future<({ShareService service, ShareLook look, ShareAlerts? alerts})?>
  _openShare(Future<CategoryService> catalogue) async {
    try {
      final service = await widget.shareService();
      final (look, alerts) = await (
        service.looks(),
        catalogue.then<ShareAlerts?>(
          (_) => _partnerOf(service.availability).isEmpty
              ? null
              : service.alerts(),
        ),
      ).wait;
      return (service: service, look: look, alerts: alerts);
    } catch (e) {
      debugPrint('[CalendarCategoriesPage] Sharing not read: $e');
      return null;
    }
  }

  /// The editor's second ask, once Sync & sharing returns over it: the
  /// share service's answer now, or not paired straight from memory, as
  /// [_load] reads it.
  Future<ShareAvailability> _rereadShare() async {
    if (PairingService.pairedInMemory == false) return const ShareNotPaired();
    try {
      return (_shareService ?? await widget.shareService()).availability;
    } catch (e) {
      debugPrint('[CalendarCategoriesPage] Sharing not read again: $e');
      return _share;
    }
  }

  /// Re-reads the looks and the alerts setting, which the Sharing page —
  /// one tap away through Sync & sharing from the editor — can change;
  /// together, and the alerts setting only while a partner row shows it.
  Future<void> _refreshLooks() async {
    final service = _shareService;
    if (service == null) return;
    try {
      // With no partner row the setting is let go rather than kept stale:
      // the next row to arrive reads it then.
      final (look, alerts) = await (
        service.looks(),
        _partner.isEmpty ? Future<ShareAlerts?>.value(null) : service.alerts(),
      ).wait;
      if (mounted && (look != _look || alerts != _shareAlerts)) {
        setState(() {
          _look = look;
          _shareAlerts = alerts;
        });
      }
    } catch (e) {
      debugPrint('[CalendarCategoriesPage] Share settings not read: $e');
    }
  }

  /// The partner's categories the section lists under [availability]:
  /// none unless paired.
  static List<CalendarCategory> _partnerOf(ShareAvailability availability) =>
      availability.audience == null
      ? const []
      : CalendarCategories.partnerShown;

  /// Follows the section to what is shown now. A row that leaves goes at
  /// once; a row that arrives, or [recount] (a pull merged events), waits
  /// on one count read, so a caption never shows a count it then corrects —
  /// and, the first time, on the alerts setting its "Alerts on" needs.
  /// Never paired, the page opened no share service and this reads nothing.
  Future<void> _refreshPartner({bool recount = false}) async {
    final eventService = _eventService;
    final service = _shareService;
    if (service == null || eventService == null) return;
    final partner = _partnerOf(_share);
    final held = {for (final category in _partner) category.id};
    final arrived = partner.any((category) => !held.contains(category.id));
    if (!arrived && !(recount && partner.isNotEmpty)) {
      if (!listEquals(partner, _partner)) setState(() => _partner = partner);
      return;
    }
    final (counts, alerts) = await (
      eventService.countPartnerByCategory(),
      _shareAlerts == null
          ? _readAlerts(service)
          : Future<ShareAlerts?>.value(_shareAlerts),
    ).wait;
    if (!mounted) return;
    setState(() {
      _partner = _partnerOf(_share);
      _partnerCounts = counts;
      _shareAlerts = alerts;
    });
  }

  /// The alerts setting, or null when it cannot be read: a partner row
  /// then says no "Alerts on", and the next row to arrive asks again.
  static Future<ShareAlerts?> _readAlerts(ShareService service) async {
    try {
      return await service.alerts();
    } catch (e) {
      debugPrint('[CalendarCategoriesPage] Alerts setting not read: $e');
      return null;
    }
  }

  /// Lists what the store holds. Left to the last order on its way while there
  /// is one ([_ordersUnderWay]), which comes here as it ends.
  void _refresh() {
    final service = _service;
    if (service == null || _ordersUnderWay > 0) return;
    setState(() {
      _categories = service.categories;
      _categoryRevision = CalendarCategories.revision;
    });
  }

  Future<void> _refreshCounts() async {
    final eventService = _eventService;
    if (eventService == null) return;
    final counts = await eventService.countByCategory();
    if (!mounted) return;
    setState(() => _counts = counts);
  }

  // ── Search ───────────────────────────────────────────────────────────

  void _onQueryChanged(String raw) {
    setState(() => _query = SettingsQuery.parse(raw));
  }
}
