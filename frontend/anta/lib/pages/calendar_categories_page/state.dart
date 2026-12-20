part of '../calendar_categories_page.dart';

/// What the categories page holds between builds. The page's State is this
/// class with the mixins of the sibling files applied in the order
/// [_CalendarCategoriesPageState] lists them, and each of them sees only the
/// ones before it — a member that an earlier one needs from a later one is
/// declared at the end of this class and defined where it belongs.
abstract class _CategoriesPageBase extends State<CalendarCategoriesPage> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  CategoryService? _service;
  CalendarEventService? _eventService;
  ShareService? _shareService;

  /// The app's messenger and words, read while the page stands: a share
  /// written for a new category, or an Undo, may answer after the page has
  /// gone, and its failure is still said ([sayShareFailurePastSurface]).
  ScaffoldMessengerState? _messenger;
  AppLocalizations? _l10n;

  /// The local display order. While a drag is being persisted this leads the
  /// service's own list, which is the whole point of the optimistic update —
  /// and the reason an empty query renders it **directly** rather than through
  /// [rankCategories], which sorts same-band rows on `sortOrder` and never on
  /// input order (a deliberate, tested property of that function), so the
  /// pre-drag values it still sees would snap the dragged row back.
  List<CalendarCategory> _categories = const [];

  /// The entries the list was last built from, which the reorder callback's
  /// render indices refer to.
  List<_Entry> _entries = const [];

  /// Advisory event counts, loaded once per page entry and after a delete.
  /// Never live state — one `GROUP BY` for the whole page, never a count per
  /// row.
  Map<String, int> _counts = const {};

  SettingsQuery _query = SettingsQuery.empty;
  bool _isLoading = true;

  /// The facade revision [_categories] was read at, so a catalogue change that
  /// came from this page is not refreshed a second time.
  int _categoryRevision = -1;

  /// How many times each row has been flashed: a row's highlight fires when
  /// its own count changes, so a row flashed once never flashes again when
  /// another one is.
  final Map<String, int> _flashes = {};

  /// The row a create last revealed, and the key that finds it on screen.
  /// Kept after the reveal: dropping the key would rebuild that row's subtree
  /// from scratch, and a fresh highlight never flashes.
  String? _revealId;
  GlobalKey? _revealKey;

  StreamSubscription<void>? _externalChanges;

  /// Whether this phone can share, followed while the page is open: not
  /// paired leaves every share word and control off the page (D7).
  ShareAvailability _share = const ShareNotPaired();
  StreamSubscription<ShareAvailability>? _shareChanges;

  /// The pairing service's writes, followed only while the page opened as
  /// not paired ([PairingService.pairedInMemory]) and no share service is
  /// open: the first pair written opens sharing as [_load] would have.
  StreamSubscription<PairingStatus>? _pairings;

  /// How a partner's category is drawn, and whether a shared category of
  /// mine wears the share sign (`shareMarkMine`; its caption says "Shared"
  /// either way) — both from one read of the settings.
  ShareLook _look = const ShareLook();

  /// Whether my alerts on a partner's category ring (`shareAlerts`), which
  /// decides that row's "Alerts on" — and nothing else on the page, so it
  /// is read only once a partner row is listed; null until then.
  ShareAlerts? _shareAlerts;

  /// The partner's own categories shown on this phone
  /// ([CalendarCategories.partnerShown]) as the section last listed them,
  /// and their events' counts — read only while one is listed, on the same
  /// advisory terms as [_counts].
  List<CalendarCategory> _partner = const [];
  Map<String, int> _partnerCounts = const {};

  /// What the open partner row's sheet follows, from its tap until the sheet
  /// has closed; null otherwise, which is also the opening guard. One per
  /// sheet, so a setting changed elsewhere since the last one is read
  /// afresh, and nothing is followed while no sheet is open.
  ShareBloc? _shareBloc;

  bool get _isFiltering => _query.isNotEmpty;
}

/// One entry of the per-row "category options" menu.
enum _CategoryAction { moveToTop, edit, share, archive, delete }

/// The page's one list: a section's header or a category's row. The headers
/// are entries of the same reorderable sliver as the rows, as the browser's
/// Folders and Notes are, so a drag can never leave one sliver for another.
sealed class _Entry {
  const _Entry();

  Key get key;
}

class _HeaderEntry extends _Entry {
  final bool archived;

  const _HeaderEntry({required this.archived});

  @override
  Key get key => ValueKey('section:$archived');
}

class _RowEntry extends _Entry {
  final CalendarCategory category;
  final RowGroupPosition position;

  const _RowEntry(this.category, this.position);

  @override
  Key get key => ValueKey(category.id);
}
