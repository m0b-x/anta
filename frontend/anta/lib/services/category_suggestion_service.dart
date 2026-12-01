import 'dart:isolate';

import 'package:flutter/foundation.dart';

import '../constants/calendar_categories.dart';
import '../constants/category_suggestion_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_event.dart';
import '../utils/category_suggester.dart';

/// The categories a model may suggest, and when each came to be.
typedef _Catalogue = ({
  List<SuggestibleCategory> categories,
  Map<String, DateTime> since,
});

/// What a build learns from, as plain values an isolate can be handed: the
/// catalogue, and the kept events as parallel lists in no particular order.
/// [createdAt] is in microseconds since the epoch, with
/// [CategorySuggestionService._unknownTime] for an event that carries none.
typedef _History = ({
  _Catalogue catalogue,
  List<String> titles,
  List<String> categoryIds,
  List<String> eventIds,
  List<int> createdAt,
});

/// Builds the event form's [CategorySuggester] from the person's own events
/// and the categories as they are now. Pure memory: it reads the list it is
/// handed and the [CalendarCategories] facade, never the database.
///
/// No `DatabaseLifecycle` handler: a switched database hands out a new event
/// list and another catalogue, so the memo misses by itself.
abstract final class CategorySuggestionService {
  static List<CalendarEvent>? _lastEvents;
  static _Catalogue? _lastCatalogue;
  static Future<CategorySuggester>? _last;

  /// The suggester for [events] and the categories as they are now.
  ///
  /// Answers with the same future while [events] is the identical list and
  /// the catalogue reads the same: the calendar bloc hands out a fresh list
  /// on every change and never mutates one it handed out, so a list's
  /// identity names its contents (`EventWindowIndex` is memoised the same
  /// way). The catalogue is compared by what it says, not by
  /// [CalendarCategories.revision], which moves on every republish — a sync
  /// pull that changed no category must not cost a build.
  static Future<CategorySuggester> modelFor(List<CalendarEvent> events) {
    final catalogue = _catalogue();
    final last = _last;
    final lastCatalogue = _lastCatalogue;
    if (last != null &&
        lastCatalogue != null &&
        identical(events, _lastEvents) &&
        _sameCatalogue(catalogue, lastCatalogue)) {
      return last;
    }
    _lastEvents = events;
    _lastCatalogue = catalogue;
    final building = Future.sync(() => _build(events, catalogue));
    _last = building;
    // A build that failed is no answer to keep: the next ask builds again.
    building.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_last, building)) reset();
      },
    );
    return building;
  }

  /// Forgets the kept model; the next ask builds one.
  @visibleForTesting
  static void reset() {
    _lastEvents = null;
    _lastCatalogue = null;
    _last = null;
  }

  /// A small calendar is learned where it stands; past
  /// [CategorySuggestionMetrics.inlineBuildEvents] the ordering, the replay
  /// and the model's own sorting leave for an isolate, so no build costs a
  /// frame. What stays here either way is one read of the list.
  static Future<CategorySuggester> _build(
    List<CalendarEvent> events,
    _Catalogue catalogue,
  ) {
    final history = _historyOf(events, catalogue);
    if (history.titles.length <= CategorySuggestionMetrics.inlineBuildEvents) {
      return Future.value(_learn(history));
    }
    return _learnOffThread(history);
  }

  /// Not async, so the closure the isolate receives captures [history]
  /// alone.
  static Future<CategorySuggester> _learnOffThread(_History history) =>
      Isolate.run(() => _learn(history));

  /// Replays [history] oldest first — by creation time, an event with none
  /// before every one that has it, the id settling a tie because
  /// `List.sort` is not stable — and at most
  /// [CategorySuggestionMetrics.maxTrainingEvents] of it, the newest.
  static CategorySuggester _learn(_History history) {
    final stamps = history.createdAt;
    final ids = history.eventIds;
    final order = List<int>.generate(stamps.length, (index) => index)
      ..sort((a, b) {
        final byTime = stamps[a].compareTo(stamps[b]);
        return byTime != 0 ? byTime : ids[a].compareTo(ids[b]);
      });
    const cap = CategorySuggestionMetrics.maxTrainingEvents;
    final builder = CategorySuggesterBuilder(
      history.catalogue.categories,
      since: history.catalogue.since,
    );
    final first = order.length > cap ? order.length - cap : 0;
    for (var i = first; i < order.length; i++) {
      final index = order[i];
      // The stored id: an archived or unknown one is no candidate, so it
      // teaches nothing rather than teaching Other.
      builder.learn(
        history.titles[index],
        history.categoryIds[index],
        at: stamps[index] == _unknownTime
            ? null
            : DateTime.fromMicrosecondsSinceEpoch(stamps[index], isUtc: true),
      );
    }
    return builder.build();
  }

  /// The person's own events a build may need, unordered: all of them, or
  /// past the cap the ones created on the newest days that together hold
  /// [CategorySuggestionMetrics.maxTrainingEvents].
  ///
  /// The newest are found by counting events per creation day, never by
  /// sorting the calendar: one read of the list and a sort of the days, so
  /// what is handed on — and ordered there — is bounded by the cap whatever
  /// the calendar holds. Thousands of events stamped on one day (nothing in
  /// the app writes that) would all be handed on together.
  static _History _historyOf(List<CalendarEvent> events, _Catalogue catalogue) {
    const cap = CategorySuggestionMetrics.maxTrainingEvents;
    var own = 0;
    final perDay = <int, int>{};
    for (final event in events) {
      if (event.fromPartner) continue;
      own++;
      final day = _creationDay(event);
      perDay[day] = (perDay[day] ?? 0) + 1;
    }
    var from = _beforeEveryDay;
    if (own > cap) {
      final days = perDay.keys.toList()..sort();
      var kept = 0;
      for (var i = days.length - 1; i >= 0 && kept < cap; i--) {
        from = days[i];
        kept += perDay[from]!;
      }
    }
    final titles = <String>[];
    final categoryIds = <String>[];
    final eventIds = <String>[];
    final createdAt = <int>[];
    for (final event in events) {
      if (event.fromPartner || _creationDay(event) < from) continue;
      titles.add(event.title);
      categoryIds.add(event.categoryId);
      eventIds.add(event.id);
      createdAt.add(event.createdAt?.microsecondsSinceEpoch ?? _unknownTime);
    }
    return (
      catalogue: catalogue,
      titles: titles,
      categoryIds: categoryIds,
      eventIds: eventIds,
      createdAt: createdAt,
    );
  }

  /// The day an event was created on, as a number that grows with time; an
  /// event with no creation time is before every day there is.
  static int _creationDay(CalendarEvent event) {
    final at = event.createdAt;
    if (at == null) return _beforeEveryDay;
    return at.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  }

  static const int _beforeEveryDay = -(1 << 30);
  static const int _unknownTime = -(1 << 62);

  /// The person's own unarchived categories, in their order, each with every
  /// name a title may call it by and the moment it came to be.
  ///
  /// A built-in answers to its label in every language the app speaks — a
  /// person types "Geburtstag" on an English phone — and has been there
  /// since before any event. A custom one counts from its creation, so
  /// titles filed elsewhere while it was there to choose wear its name
  /// down, and titles older than it do not. The fallback has no name:
  /// "Other" is not a topic, so a title that holds the word must not
  /// suggest it, though filings still teach it.
  static _Catalogue _catalogue() {
    final languages = [
      for (final locale in AppLocalizations.supportedLocales)
        lookupAppLocalizations(locale),
    ];
    final categories = <SuggestibleCategory>[];
    final since = <String, DateTime>{};
    for (final category in CalendarCategories.visible) {
      final created = category.isBuiltIn
          ? _beforeEveryEvent
          : category.createdAt;
      if (created != null) since[category.id] = created;
      if (category.id == kFallbackCategoryId) {
        categories.add((id: category.id, names: const []));
      } else if (category.isBuiltIn) {
        categories.add((
          id: category.id,
          names: [
            category.name,
            for (final l10n in languages)
              CalendarCategories.labelOf(category, l10n),
          ],
        ));
      } else {
        categories.add((id: category.id, names: [category.name]));
      }
    }
    return (categories: categories, since: since);
  }

  static final DateTime _beforeEveryEvent = DateTime.fromMillisecondsSinceEpoch(
    0,
    isUtc: true,
  );

  static bool _sameCatalogue(_Catalogue a, _Catalogue b) {
    if (a.categories.length != b.categories.length) return false;
    for (var i = 0; i < a.categories.length; i++) {
      final one = a.categories[i];
      final other = b.categories[i];
      if (one.id != other.id || !listEquals(one.names, other.names)) {
        return false;
      }
      if (a.since[one.id] != b.since[other.id]) return false;
    }
    return true;
  }
}
