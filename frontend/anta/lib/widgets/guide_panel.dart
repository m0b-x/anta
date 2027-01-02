import 'package:material_ui/material_ui.dart';

import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/guide_book.dart';
import '../models/nav_destination.dart';
import '../pages/calendar_guide_page.dart';
import '../pages/guide_book_page.dart';
import '../pages/guide_hub_page.dart';
import '../pages/guide_topic_page.dart';
import '../services/shell_controller.dart';
import 'split_panel.dart';

PagePlace _inColumn(ShellColumn? from) => PagePlace.section;
PagePlace _deeper(ShellColumn? from) => PagePlace.deeper;

/// Which pages the guides' panel seats on the Mac: the four guides, and over
/// one of them a page of it or a practice lesson. The phone's hub is none: its
/// rows are the column.
const Map<Enum, PlaceRule> guidePlaces = {
  NavDestinationKind.calendarGuide: _inColumn,
  NavDestinationKind.notesGuide: _inColumn,
  NavDestinationKind.syncGuide: _inColumn,
  NavDestinationKind.appGuide: _inColumn,
  UnstampedPage.guideTopic: _deeper,
};

/// "How to use ANTA" on the Mac: the guides in a panel over the window (G2 of
/// `docs/macos-settings.md`, §6 of its spec), which `AppNavigator` opens for
/// whichever guide, or page of one, is asked for.
///
/// Its pages write nothing and hold nothing that could be lost, so none of them
/// has a guard, and a road goes through the panel unasked.
class GuidePanelRoute extends SplitPanelRoute {
  /// Opened with nothing asked for: at the guide that was left last while the
  /// app runs, at first the calendar's.
  GuidePanelRoute()
    : this._((page: _pageOf(_lastLeft), destination: _lastLeft), null);

  /// Opened at [page], a guide, or a page of one with that guide beneath it.
  GuidePanelRoute.at(Widget page, NavDestination? destination)
    : this._(_guideOf(page, destination), destination == null ? page : null);

  GuidePanelRoute._(
    ({Widget page, NavDestination destination}) guide,
    this._over,
  ) : super(road: [guide], places: guidePlaces) {
    pages.addListener(_keepSection);
    _keepSection();
  }

  static NavDestination _lastLeft = _placeOf(GuideBook.calendar);

  @visibleForTesting
  static void forgetLastLeft() => _lastLeft = _placeOf(GuideBook.calendar);

  void _keepSection() => _lastLeft = pages.section ?? _lastLeft;

  /// What [open] lays over the guide. Not of the road the controller begins
  /// with, each page of which has a [NavDestination].
  final Widget? _over;

  @override
  Future<void> open(NavigatorState navigator) {
    final closed = super.open(navigator);
    if (_over case final page?) _goDeeper(page);
    return closed;
  }

  /// Goes to [page], as [GuidePanelRoute.at] opens at it, and answers false
  /// where something over the panel has the window.
  bool goTo(Widget page, NavDestination? destination) {
    final guide = _guideOf(page, destination);
    final placed = pages.place<void>(null, guide.page, guide.destination, null);
    if (placed == null) return false;
    if (destination == null) _goDeeper(page);
    return true;
  }

  void _goDeeper(Widget page) =>
      pages.place<void>(null, page, null, UnstampedPage.guideTopic);

  /// The guide that [page] is, or that it belongs to: the calendar's pages and
  /// its lessons are of types of their own.
  static ({Widget page, NavDestination destination}) _guideOf(
    Widget page,
    NavDestination? destination,
  ) {
    if (destination != null) return (page: page, destination: destination);
    final place = _placeOf(
      page is GuideTopicPage ? page.book : GuideBook.calendar,
    );
    return (page: _pageOf(place), destination: place);
  }

  static NavDestination _placeOf(GuideBook book) =>
      NavDestination(switch (book) {
        GuideBook.calendar => NavDestinationKind.calendarGuide,
        GuideBook.notes => NavDestinationKind.notesGuide,
        GuideBook.sync => NavDestinationKind.syncGuide,
        GuideBook.app => NavDestinationKind.appGuide,
      });

  static Widget _pageOf(NavDestination place) => switch (place.kind) {
    NavDestinationKind.notesGuide => const GuideBookPage(book: GuideBook.notes),
    NavDestinationKind.syncGuide => const GuideBookPage(book: GuideBook.sync),
    NavDestinationKind.appGuide => const GuideBookPage(book: GuideBook.app),
    _ => const CalendarGuidePage(),
  };

  @override
  String get identifier => SemanticsIds.guidePanel;

  @override
  String title(AppLocalizations l10n) => l10n.howToUseAnta;

  @override
  double get height => ShellMetrics.guidePanelMaxHeight;

  /// The four are always there.
  @override
  Listenable get rowsChange => kAlwaysCompleteAnimation;

  @override
  List<SplitPanelGroup> groups(AppLocalizations l10n) => [
    (
      label: null,
      rows: [
        for (final book in GuideBook.values)
          SplitPanelRow.page(
            identifier: SemanticsIds.guideHubBook(book.slug),
            icon: book.icon,
            label: book.title(l10n),
            place: _placeOf(book),
            page: () => _pageOf(_placeOf(book)),
          ),
      ],
    ),
  ];

  @override
  SplitPanelSearch search(AppLocalizations l10n) => (
    hint: l10n.calendarGuideSearchHint,
    identifier: SemanticsIds.settingsHubSearch,
  );

  /// The pages of all four, as the phone's hub finds them (D2 of
  /// `docs/guide-hub-roadmap.md`).
  @override
  SplitPanelFound get found =>
      (query) => GuideSearchResults(query: query);

  @override
  String note(AppLocalizations l10n) => l10n.guidePhoneNote;
}
