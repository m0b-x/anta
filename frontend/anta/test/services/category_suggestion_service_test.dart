import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/category_suggestion_metrics.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/services/category_suggestion_service.dart';

/// An event whose title cannot be read, to fail a build.
class _Unreadable extends CalendarEvent {
  _Unreadable()
    : super(
        id: 'unreadable',
        title: '',
        categoryId: 'gym',
        startDate: DateTime.utc(2026, 1, 1),
      );

  @override
  String get title => throw StateError('unreadable');
}

/// The suggester's inputs as the service gathers them: the person's own
/// unarchived categories under every name and with their age, their own
/// events oldest first, and one model per list and catalogue.
void main() {
  CalendarCategory builtIn(String id, int order, {bool hidden = false}) =>
      CalendarCategory(
        id: id,
        name: '${id[0].toUpperCase()}${id.substring(1)}',
        colorValue: 0xFF112233,
        iconKey: 'event',
        sortOrder: order,
        isBuiltIn: true,
        isHidden: hidden,
      );

  CalendarCategory custom(
    String id,
    String name,
    int order, {
    bool hidden = false,
    bool partner = false,
    DateTime? createdAt,
  }) => CalendarCategory(
    id: id,
    name: name,
    colorValue: 0xFF112233,
    iconKey: 'event',
    sortOrder: order,
    isBuiltIn: false,
    isHidden: hidden,
    fromPartner: partner,
    createdAt: createdAt,
  );

  var serial = 0;
  CalendarEvent event(
    String title,
    String categoryId, {
    DateTime? createdAt,
    bool partner = false,
  }) => CalendarEvent(
    id: 'e${(serial++).toString().padLeft(5, '0')}',
    title: title,
    categoryId: categoryId,
    startDate: DateTime.utc(2026, 1, 1),
    createdAt: createdAt,
    fromPartner: partner,
  );

  DateTime at(int minute) =>
      DateTime.utc(2026, 1, 1).add(Duration(minutes: minute));

  Future<String?> suggest(List<CalendarEvent> events, String title) async =>
      (await CategorySuggestionService.modelFor(
        events,
      )).suggest(title)?.categoryId;

  setUp(() {
    CategorySuggestionService.reset();
    CalendarCategories.updateCache([
      builtIn('gym', 0),
      builtIn('cardio', 1),
      builtIn('birthday', 2),
      builtIn('other', 3),
      custom('dentist', 'Dentist', 4, hidden: true),
      custom('climbing', 'Climbing', 5, partner: true),
      custom('reading', 'Reading', 6),
    ]);
  });

  tearDown(() {
    CategorySuggestionService.reset();
    CalendarCategories.updateCache(const []);
  });

  group('candidates', () {
    test('a custom category answers to its name from the first day', () async {
      expect(await suggest(const [], 'Reading club'), 'reading');
    });

    test('an archived category and a partner\'s are never suggested', () async {
      final events = [
        for (var i = 0; i < 4; i++) event('Dentist checkup', 'dentist'),
        for (var i = 0; i < 4; i++) event('Climbing wall', 'climbing'),
      ];
      expect(await suggest(events, 'Dentist checkup'), isNull);
      expect(await suggest(events, 'Climbing wall'), isNull);
    });

    test('a partner\'s event teaches nothing', () async {
      final theirs = [
        for (var i = 0; i < 4; i++) event('Swim laps', 'cardio', partner: true),
      ];
      expect(await suggest(theirs, 'Swim laps'), isNull);
      CategorySuggestionService.reset();
      final mine = [for (var i = 0; i < 4; i++) event('Swim laps', 'cardio')];
      expect(await suggest(mine, 'Swim laps'), 'cardio');
    });

    test('the fallback has no name, yet filings still teach it', () async {
      expect(await suggest(const [], 'Other things'), isNull);
      final events = [for (var i = 0; i < 4; i++) event('Taxes', 'other')];
      expect(await suggest(events, 'Taxes'), 'other');
      expect(await suggest(events, 'Other things'), isNull);
    });

    test('a built-in answers to its label in every language', () async {
      expect(await suggest(const [], 'Birthday Ana'), 'birthday');
      expect(await suggest(const [], 'Geburtstag Ana'), 'birthday');
      expect(await suggest(const [], 'Zi de naștere Ana'), 'birthday');
    });
  });

  group('history', () {
    /// Five "Swim" filed under one category, then five under the other: the
    /// newer five win, whichever list position they hold.
    List<CalendarEvent> swims({required bool cardioNewer}) => [
      for (var i = 0; i < 5; i++)
        event('Swim', 'gym', createdAt: at(cardioNewer ? i : 10 + i)),
      for (var i = 0; i < 5; i++)
        event('Swim', 'cardio', createdAt: at(cardioNewer ? 10 + i : i)),
    ];

    test('order is creation time, not list order', () async {
      final events = swims(cardioNewer: true);
      expect(await suggest(events, 'Swim'), 'cardio');
      CategorySuggestionService.reset();
      expect(await suggest(events.reversed.toList(), 'Swim'), 'cardio');
      CategorySuggestionService.reset();
      expect(await suggest(swims(cardioNewer: false), 'Swim'), 'gym');
    });

    test('an event with no creation time is the oldest', () async {
      final events = [
        for (var i = 0; i < 5; i++) event('Swim', 'cardio', createdAt: at(i)),
        for (var i = 0; i < 5; i++) event('Swim', 'gym'),
      ];
      expect(await suggest(events, 'Swim'), 'cardio');
    });

    test('only the newest maxTrainingEvents are learned', () async {
      List<CalendarEvent> history(int newer) => [
        for (var i = 0; i < 4; i++)
          event('Painting class', 'reading', createdAt: at(i)),
        for (var i = 0; i < newer; i++)
          event('Run', 'cardio', createdAt: at(100 + i)),
      ];
      const cap = CategorySuggestionMetrics.maxTrainingEvents;
      expect(await suggest(history(cap - 4), 'Painting class'), 'reading');
      expect(await suggest(history(cap), 'Painting class'), isNull);
    });

    test('past the cap the newest are kept, wherever the list holds '
        'them', () async {
      const cap = CategorySuggestionMetrics.maxTrainingEvents;
      // Created last and listed first, as a list ordered by start day
      // holds an event made today for a day long past.
      final events = [
        for (var i = 0; i < 4; i++)
          event('Painting class', 'reading', createdAt: at(200000 + i)),
        for (var i = 0; i < cap + 50; i++)
          event('Run', 'cardio', createdAt: at(i)),
      ];
      expect(await suggest(events, 'Painting class'), 'reading');
    });

    test(
      'past the cap on one creation day the newest are still kept',
      () async {
        const cap = CategorySuggestionMetrics.maxTrainingEvents;
        final day = DateTime.utc(2026, 3, 1);
        DateTime second(int n) => day.add(Duration(seconds: n));
        final events = [
          for (var i = 0; i < 4; i++)
            event('Old habit', 'reading', createdAt: second(i)),
          for (var i = 0; i < cap; i++)
            event('Run', 'cardio', createdAt: second(10 + i)),
          for (var i = 0; i < 4; i++)
            event('Painting class', 'reading', createdAt: second(80000 + i)),
        ];
        expect(await suggest(events, 'Painting class'), 'reading');
        expect(await suggest(events, 'Old habit'), isNull);
      },
    );
  });

  group('memo', () {
    test('the identical list answers with the identical future', () {
      final events = [event('Swim', 'cardio')];
      final first = CategorySuggestionService.modelFor(events);
      expect(
        identical(CategorySuggestionService.modelFor(events), first),
        isTrue,
      );
    });

    test('a new list builds anew, even with the same events', () {
      final events = [event('Swim', 'cardio')];
      final first = CategorySuggestionService.modelFor(events);
      final again = CategorySuggestionService.modelFor([...events]);
      expect(identical(again, first), isFalse);
    });

    test('a catalogue republished as it was costs no build', () {
      // Every load and every pull republishes it and moves its revision.
      final events = [event('Swim', 'cardio')];
      final first = CategorySuggestionService.modelFor(events);
      final revision = CalendarCategories.revision;
      CalendarCategories.updateCache(CalendarCategories.all);
      expect(CalendarCategories.revision, isNot(revision));
      expect(
        identical(CategorySuggestionService.modelFor(events), first),
        isTrue,
      );
    });

    test('a category renamed, made, archived or reordered builds anew', () {
      final events = [event('Swim', 'cardio')];
      var last = CategorySuggestionService.modelFor(events);
      void expectNewAfter(List<CalendarCategory> catalogue) {
        CalendarCategories.updateCache(catalogue);
        final next = CategorySuggestionService.modelFor(events);
        expect(identical(next, last), isFalse);
        last = next;
      }

      final all = CalendarCategories.all;
      expectNewAfter([
        for (final category in all)
          category.id == 'reading'
              ? category.copyWith(name: 'Books')
              : category,
      ]);
      expectNewAfter([...CalendarCategories.all, custom('yoga', 'Yoga', 9)]);
      expectNewAfter([
        for (final category in CalendarCategories.all)
          category.id == 'yoga' ? category.copyWith(isHidden: true) : category,
      ]);
      expectNewAfter([
        for (final category in CalendarCategories.all)
          category.id == 'gym' ? category.copyWith(sortOrder: 8) : category,
      ]);
    });

    test('a build that failed is not kept', () async {
      final events = <CalendarEvent>[_Unreadable()];
      final first = CategorySuggestionService.modelFor(events);
      await expectLater(first, throwsStateError);
      final again = CategorySuggestionService.modelFor(events);
      expect(identical(again, first), isFalse);
      await expectLater(again, throwsStateError);
    });
  });

  group('a category\'s age', () {
    final made = DateTime.utc(2026, 6, 1);
    DateTime day(int n) => made.add(Duration(days: n));
    const subjects = [
      'buget',
      'client',
      'audit',
      'oferta',
      'raport',
      'plan',
      'sedinta',
      'factura',
      'termen',
      'livrare',
      'echipa',
      'bilant',
    ];

    /// A dozen "Climbing …" events filed under Cardio from [first] on,
    /// with a Climbing category of the person's own made on [made] and
    /// never filed under.
    List<CalendarEvent> filedElsewhere({required int from}) {
      CalendarCategories.updateCache([
        builtIn('gym', 0),
        builtIn('cardio', 1),
        builtIn('other', 3),
        custom('wall', 'Climbing', 4, createdAt: made),
      ]);
      return [
        for (var i = 0; i < subjects.length; i++)
          event('Climbing ${subjects[i]}', 'cardio', createdAt: day(from + i)),
      ];
    }

    test('titles filed elsewhere while it was there to choose wear its name '
        'down', () async {
      expect(await suggest(filedElsewhere(from: 1), 'Climbing nou'), 'cardio');
    });

    test('titles older than it do not count against it', () async {
      expect(await suggest(filedElsewhere(from: -30), 'Climbing nou'), 'wall');
    });

    test('a built-in has been there since before every event', () async {
      CalendarCategories.updateCache([
        builtIn('gym', 0),
        builtIn('birthday', 2),
        builtIn('other', 3),
      ]);
      final events = [
        for (var i = 0; i < subjects.length; i++)
          event('Birthday ${subjects[i]}', 'gym', createdAt: day(i)),
      ];
      expect(await suggest(events, 'Birthday nou'), 'gym');
    });
  });

  group('a large calendar', () {
    test('past the inline size is built away from the UI isolate and answers '
        'as a small one does', () async {
      const size = CategorySuggestionMetrics.inlineBuildEvents;
      List<CalendarEvent> history(int count) => [
        for (var i = 0; i < count; i++)
          event(
            i.isEven ? 'Swim laps' : 'Painting class',
            i.isEven ? 'cardio' : 'reading',
            createdAt: at(i),
          ),
      ];
      for (final count in [size, size + 2]) {
        CategorySuggestionService.reset();
        final events = history(count);
        expect(await suggest(events, 'Swim'), 'cardio', reason: '$count');
        expect(await suggest(events, 'Painting'), 'reading', reason: '$count');
        expect(await suggest(events, 'Reading club'), 'reading');
      }
    });
  });
}
