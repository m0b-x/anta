part of '../calendar_page.dart';

/// Whether the grid has the keys, whether the day that has them shows it, and
/// whether the page turns meanwhile: a day at a month's end then stands on two
/// pages, and has the keys on its own.
typedef _GridFocus = ({bool hasKeys, bool showsLine, bool isTurning});

const _GridFocus _noGridFocus = (
  hasKeys: false,
  showsLine: false,
  isTurning: false,
);

/// What the calendar page holds between builds. The page's State is this
/// class with the mixins of the sibling files applied in the order
/// [_CalendarViewState] lists them, and each of them sees only the ones
/// before it — a member that an earlier one needs from a later one is
/// declared at the end of this class and defined where it belongs.
abstract class _CalendarViewBase extends State<_CalendarView> with RouteAware {
  /// Guards every gesture-driven sheet on this page against double opens.
  final SheetGuard _sheetGuard = SheetGuard();

  /// The ⋮ menu's `.ics` export, answered only when this page started it.
  final CalendarExportController _export = CalendarExportController();

  CalendarAppearance _appearance = const CalendarAppearance();

  /// How a partner's events are drawn on the grid and in the panel: the
  /// look re-read with the appearance on every settings return, the partner
  /// by [_readPartner].
  PartnerLook _partnerLook = const PartnerLook();

  /// Whether [_readPartner] asked since the last settings trip — once per
  /// trip, never per rebuild.
  bool _partnerAsked = false;

  /// Resolved markdown palette, so an event's description renders with the
  /// user's custom colours in the detail sheet.
  MarkdownColorPalette _colorPalette = MarkdownColorPalette.presets;

  /// An event's trip through its sheets, shared with the overview; it reads
  /// this page's slot, appearance, palette and Keep count as it goes.
  late final EventSheetsFlow _sheets = EventSheetsFlow(
    guard: _sheetGuard,
    appearance: () => _appearance,
    palette: () => _colorPalette,
    keepsHeard: () => _keepsHeard,
    partnerLook: () => _partnerLook,
  );

  /// Whether the bottom panel is expanded over the calendar grid. Transient
  /// on purpose: restoring a hidden calendar across app opens would read as
  /// "the calendar disappeared", so every visit starts with the grid shown.
  bool _panelExpanded = false;

  /// Whether the persisted filter set has been pushed into the bloc. See
  /// [_loadSettings] for why this is once-only.
  bool _filtersRestored = false;

  /// Whether the user changed the filters before the restore landed, and what
  /// they changed them to — the panel's `_filtersPicked` beside the set it
  /// picked (`calendar_bottom_panel.dart`).
  ///
  /// The restore and the write are independent, so a set read before the
  /// user's write would otherwise win on screen while the store kept the
  /// user's: the UI and the preference disagreeing until the next change.
  bool _filtersPicked = false;
  CalendarGridFilters _pickedFilters = CalendarGridFilters.none;

  /// The filters the store has yet to take and the database they were picked
  /// in, null once it has them ([_writeFilters]).
  ({CalendarGridFilters filters, int database})? _unwrittenFilters;

  /// Their write while it is under way.
  Future<void>? _filterWrite;

  /// Takes them back out of the [UnsavedWorkRegistry].
  VoidCallback? _releaseUnwritten;

  /// Whether the add button shows its day label. Driven by the panel's scroll
  /// through a notifier rather than `setState`, because the only widget that
  /// cares is the button: a page-level rebuild on every scroll tick would
  /// dirty the 42-cell grid and the whole bottom panel, which is exactly what
  /// their `sameGridInputs` / `samePanelInputs` gates exist to avoid.
  final ValueNotifier<bool> _fabExtended = ValueNotifier(true);

  /// The last collapse decision, for the developer-options trace above the
  /// button. Written only while that option is on; null renders nothing.
  final ValueNotifier<String?> _fabTrace = ValueNotifier(null);

  /// Raw bottom view inset, republished once per keyboard animation frame.
  final ValueNotifier<double> _keyboardInset = ValueNotifier(0);

  /// Whether the grid renders as a single week. Flips on as the keyboard
  /// starts to open and off on the first frame it starts to close, so the
  /// grid gives space back while the keyboard is still sliding away.
  final ValueNotifier<bool> _gridCollapsed = ValueNotifier(false);

  /// Progress of the keyboard's own animation, or null when it is not
  /// animating and [KeyboardCoupledSize] should run its own tween.
  final ValueNotifier<double?> _collapseProgress = ValueNotifier(null);

  final KeyboardInsetTracker _insetTracker = KeyboardInsetTracker();

  /// The grid's pages, which the Mac's arrows turn; the package owns them.
  PageController? _gridPages;

  /// The page a turn of this page's own is on its way to, null while the grid
  /// stands or moves for another reason.
  int? _turningTo;

  /// How many such turns there were: the end of one the next has taken over
  /// must not end that one.
  int _turns = 0;

  /// Whether the last of them took the selected day to its page for the keys.
  bool _turnFollowsKeys = false;

  /// The width of the grid's pages when they were last laid out.
  double? _gridWidth;

  /// The last click the Mac's grid has answered, by its run and its place in
  /// that ([SecondClick]), with the day on which the next of them adds an
  /// event, null where it does nothing.
  ({int run, int count, DateTime? addsOn})? _gridClick;

  /// The Mac's grid as the one stop of its days for the keys.
  final FocusNode _gridKeys = FocusNode(debugLabel: 'CalendarGrid');

  /// Whether a click gave the grid the keys, or used it since: the line is for
  /// a person at the keyboard.
  bool _keysByClick = false;

  /// What the grid's cells draw and say of the keys.
  final ValueNotifier<_GridFocus> _gridFocus = ValueNotifier(_noGridFocus);

  bool _routeCovered = false;

  /// Memoized day-bar resolver. Its providers are stateless and depend only
  /// on the localization, the missed-display setting and the partner look,
  /// all of which change far less often than the grid rebuilds.
  DayBarsResolver? _barsResolver;
  AppLocalizations? _barsL10n;
  CalendarMissedDisplay? _barsMissedDisplay;

  /// What a cell names where the Mac's grid has room for titles, built with
  /// [_barsResolver] and of the same inputs. The phone has none.
  DayTitlesResolver? _titlesResolver;

  bool? _barsRailActive;

  /// The two parts of the partner look the bars read: a new photo of the
  /// partner draws no bar differently, so it must not clear the grid's
  /// output caches with a new resolver.
  ({ShareEventLook look, String? name})? _barsPartner;

  /// The three layer flags the bar/tint/summary resolvers are composed from.
  /// A record so one comparison covers all three in every memo key.
  ({bool holidays, bool fasting, bool money})? _barsLayers;

  DayRailStyle get _railStyle => _appearance.dayRailStyle;

  int get _maxRailMarks => _appearance.maxDayRailMarks;

  /// Memoized rail resolver, on the same terms as [_resolverFor]: its one
  /// provider is stateless and reads only the localization and the
  /// missed-display setting. Rail *style* and *max* are paint-side widget
  /// parameters, deliberately not resolver inputs, so neither one reaches
  /// this memo key.
  ///
  /// That is not the same as saying they never clear [_railOutputCache]: both
  /// live in `CalendarAppearance.props`, so with `eventTint` on — the branch
  /// where `CellTintResolver.defaults` allocates rather than returning a
  /// canonicalized `const` — changing the rail's max rebuilds the *tint*
  /// resolver, which is part of the generation record, and all three caches
  /// clear together. One extra recompute on a settings return; not a
  /// correctness problem, and not an invariant to rely on.
  DayRailResolver? _railResolver;
  AppLocalizations? _railL10n;
  CalendarMissedDisplay? _railMissedDisplay;

  /// Memoized cell-wash resolver, rebuilt only when the appearance or the
  /// fasting layer changes — the wash has no holiday or money source, so the
  /// other two flags are not inputs here.
  ///
  /// `cellStyleLight`/`cellStyleDark` are paint-side, exactly like the rail's
  /// `railStyle`/`maxRailMarks` note above, and the resolver never sees them.
  /// They are still `CalendarAppearance` props, so picking one *does* miss
  /// this memo and drop the output caches. Harmless and deliberate: it costs
  /// one extra 42-cell recompute on a settings return, and keeping the memo
  /// key as the whole appearance is what makes it impossible to add a real
  /// resolver input and forget to invalidate.
  CellTintResolver? _tintResolver;
  CalendarAppearance? _tintAppearance;
  bool? _tintShowFasting;

  /// Per-day memo of resolver **output** — `_resolverFor`/`_cellTintResolver`
  /// above only memoize the resolver *instances*, so a rebuild that changes
  /// nothing they read (a day tap, a format toggle — both ride
  /// `sameGridInputs` for other reasons) still re-ran `.resolve()` for all 42
  /// cells. Cleared wholesale whenever [_outputGeneration] no longer matches
  /// — see [_syncResolverOutputCache].
  final Map<DateTime, List<DayBar>> _barsOutputCache = {};
  final Map<DateTime, DayCellTint> _tintOutputCache = {};
  final Map<DateTime, List<DayRailMark>> _railOutputCache = {};

  /// The same for [_titlesResolver], filled only while the cells have titles,
  /// as the bars' is only while they have bars.
  final Map<DateTime, DayTitles> _titlesOutputCache = {};

  /// The cells themselves, where they have titles. The grid is built again in
  /// the middle of every turn, for the month in focus, with the cells of both
  /// pages in it; the framework passes over one that is the very same widget.
  final _TitleCells _titleCells = {};

  /// Generation the five caches above were last built against, or
  /// `null` before the first grid build.
  ///
  /// One int folding every input a cell's bars/tint can depend on —
  /// recomputed here, once per grid build (never once per cell) — so a
  /// rebuild whose cause is not one of these inputs (day selection, a format
  /// toggle, an unrelated settings-return rebuild) reuses every cached entry,
  /// and one that is drops the whole memo and starts over. Mirrors
  /// `CalendarBloc._syncHolidayGeneration`'s shape: a generation drops a
  /// cache, it never keys one — composing a tuple key per cell instead would
  /// grow the map on every facade tick rather than clearing it.
  ///
  /// `occurrenceRevision` is deliberately absent: no grid resolver reads
  /// `OccurrenceDescriptions`, only the day/timeline panel does
  /// (`EventSummaryProvider`). `selectedDay`/`focusedDay`/`format` are also
  /// absent — none of them is read by `DayBarsResolver`/`CellTintResolver` —
  /// which is exactly what lets a day tap or a month page reuse this memo
  /// instead of invalidating it.
  /// A record, not an `Object.hash` fold: a hash is a *probabilistically*
  /// incomplete key, and the whole failure this memo must not have is a cell
  /// left stale because its inputs changed without the key noticing. Records
  /// compare field by field, and `List`/`Set`/the two resolvers all inherit
  /// identity `==`, so this matches the identity semantics `sameGridInputs`
  /// already relies on while being exact.
  ({
    Object allEvents,
    Object filters,
    int membershipRevision,
    int presenceRevision,
    int holidayRevision,
    int categoryRevision,
    int fastingRevision,
    int? ledgerRevision,
    Object barsResolver,
    Object tintResolver,
    Object railResolver,
  })?
  _outputGeneration;

  /// How many Keeps this page has heard of, whichever calendar answered
  /// them.
  ///
  /// The reload a Keep is answered with reaches everything the bloc draws,
  /// and nothing of a detail-sheet trip that was already under way: the trip
  /// holds its own copy of the event ([EventSheetsFlow]) and saves that copy
  /// whole. A trip remembers this number as it starts, and a different one
  /// later is how it knows that the flag on its copy may no longer be the
  /// event's.
  int _keepsHeard = 0;

  /// The events the bloc held when a Keep was answered while the initial
  /// target was still to be served: the one list that shows the kept event
  /// as it was. Dropped once the target has been served.
  List<CalendarEvent>? _eventsBeforeKeep;

  /// Whether the `initialDay` / `initialEventId` request has been served.
  bool _initialTargetDone = false;

  /// How many times the Mac's page was asked for a day or an event. Details
  /// that open a frame after they were asked for, and find another number, are
  /// not the newest any more.
  int _occurrencesAsked = 0;

  /// This page's side of the date its period links share
  /// (`docs/calendar-linked-views-roadmap.md` §4.3). Here, not in its
  /// mixin, because an occurrence served by [_CalendarNotices] reports its
  /// day too (D25).
  final LinkedDateFollower _linkedDate = LinkedDateFollower(
    CalendarViewPage.calendar,
  );

  /// The format the follower last saw, so a change of format is told apart
  /// from a move.
  CalendarFormat? _linkedFormat;

  /// The first day of the week the follower last saw the grid's weeks
  /// counted from: a week counted anew is placed again, never a move.
  CalendarWeekStart? _linkedWeekStart;

  /// The selected day the follower was last told of, or shown past by an
  /// adoption: a selection the bloc made on its own (a created or restored
  /// event's day) is told once, and one older than an adopted date is never
  /// told over it (D23). Null until the page first stands somewhere.
  DateTime? _linkedSelection;

  /// What an arrival answered before the bloc had loaded, served by the
  /// first loaded state.
  LinkedDateArrival? _pendingArrival;

  /// Defined by `_CalendarKeys`; a click in the grid, an earlier mixin's, asks
  /// for it where the grid has the keys already.
  void _handleGridFocus();

  /// Defined by `_CalendarLinkedDate`; the settings read, an earlier mixin,
  /// calls it once it has configured the links and taken the appearance.
  void _arriveLinked();
}
