import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/utils/category_suggester.dart';

/// The suggester judged the way it is used: a person's events replayed in
/// order, the model asked about each title *before* it learns it, on the
/// events before it alone.
///
/// The corpus is synthetic and seeded — nobody's calendar is in the tree —
/// but shaped like one: a default category that takes a third of the
/// events, type words that decide ("reminder", "dentist"), words that are
/// in several categories (a friend's name, "day"), three languages, a share
/// of events left on the default out of haste, and pairs of real words one
/// letter apart filed under different categories ("shopping" and
/// "shipping", "planning" and "planting") — the price of reading a slip as
/// the word it was meant to be. What it pins is the trade the constants in
/// `CategorySuggestionMetrics` make: how often a chip is the right one
/// against how many events get one.
///
/// Three figures per replay:
/// - **answers right** — of every suggestion the model gives, the form's
///   own category included (the form draws that one too, as a filled chip),
///   the share that names the category the person meant;
/// - **offers right** — the same over the suggestions that name *another*
///   category than the one a new event opens on: the chips that ask for a
///   tap;
/// - **reached** — of the events that belong off that category, the share
///   that got the right offer.
void main() {
  // Each floor sits a little under what the replay measured on 2026-12-01,
  // so a constant that moves the trade fails here with the new numbers in
  // the message rather than passing unnoticed.

  test('a suggestion is right, and most events get one', () {
    // Measured: answers right 0.983 (509 of 518), offers right 0.987 (315
    // of 319), reached 0.799 (315 of 394).
    final result = _replay(_Person(seed: 7), events: 600);
    expect(result.answersRight, greaterThanOrEqualTo(0.97), reason: '$result');
    expect(result.offersRight, greaterThanOrEqualTo(0.97), reason: '$result');
    expect(result.reached, greaterThanOrEqualTo(0.77), reason: '$result');
  });

  test('haste on the default costs offers, never their accuracy', () {
    // Measured: answers right 0.946 (471 of 498), offers right 0.987 (304
    // of 308), reached 0.719 (304 of 423). The answers lost are filled
    // chips: one event in five left on the default teaches the model that
    // such a title stays there, and it says so.
    final result = _replay(_Person(seed: 11, haste: 0.2), events: 600);
    expect(result.answersRight, greaterThanOrEqualTo(0.93), reason: '$result');
    expect(result.offersRight, greaterThanOrEqualTo(0.97), reason: '$result');
    expect(result.reached, greaterThanOrEqualTo(0.69), reason: '$result');
  });

  test('other seeds hold the same floors', () {
    // Measured: answers right 0.975 to 0.994, offers right 0.981 to 0.995,
    // reached 0.696 to 0.790.
    for (final seed in [1, 2, 3, 5, 8, 13]) {
      final result = _replay(_Person(seed: seed), events: 400);
      final reason = 'seed $seed: $result';
      expect(result.answersRight, greaterThanOrEqualTo(0.96), reason: reason);
      expect(result.offersRight, greaterThanOrEqualTo(0.97), reason: reason);
      expect(result.reached, greaterThanOrEqualTo(0.67), reason: reason);
    }
  });

  test('a slip in one title in five costs little, and reading it as the '
      'word it was meant to be wins some of it back', () {
    // Measured: answers right 0.980 (492 of 502), offers right 0.984 (314
    // of 319), reached 0.766 (314 of 410). With slips not read at all
    // (`minSlipWeight` out of reach) the same replay reaches 0.746 with
    // offers right 0.987 (306 of 310): eight right offers gained for one
    // wrong one, which is the trade that constant makes.
    final result = _replay(_Person(seed: 7, slips: 0.2), events: 600);
    expect(result.answersRight, greaterThanOrEqualTo(0.97), reason: '$result');
    expect(result.offersRight, greaterThanOrEqualTo(0.97), reason: '$result');
    expect(result.reached, greaterThanOrEqualTo(0.75), reason: '$result');
  });

  test('a habit that changes is followed within a handful of events', () {
    // Forty "sedinta" events under Work, then the person files them under
    // a category made for it. Its name is not in the title, so only the
    // filings can say so.
    const categories = <SuggestibleCategory>[
      (id: 'gym', names: ['Gym']),
      (id: 'work', names: ['Work']),
      (id: 'board', names: ['Consiliu']),
    ];
    final history = [
      for (var i = 0; i < 40; i++) (title: 'Sedinta echipa $i', id: 'work'),
    ];
    var followedAfter = -1;
    for (var moved = 1; moved <= 12; moved++) {
      history.add((title: 'Sedinta trimestru $moved', id: 'board'));
      final builder = CategorySuggesterBuilder(categories);
      for (final event in history) {
        builder.learn(event.title, event.id);
      }
      if (builder.build().suggest('Sedinta')?.categoryId == 'board') {
        followedAfter = moved;
        break;
      }
    }
    expect(followedAfter, inInclusiveRange(1, 8));
  });
}

typedef _Event = ({String title, String intended, String filed});

class _Result {
  int answers = 0;
  int answersHit = 0;
  int offers = 0;
  int offersHit = 0;
  int helpable = 0;

  double get answersRight => answers == 0 ? 1 : answersHit / answers;
  double get offersRight => offers == 0 ? 1 : offersHit / offers;
  double get reached => helpable == 0 ? 1 : offersHit / helpable;

  @override
  String toString() =>
      'answers right ${answersRight.toStringAsFixed(3)} '
      '($answersHit/$answers), '
      'offers right ${offersRight.toStringAsFixed(3)} ($offersHit/$offers), '
      'reached ${reached.toStringAsFixed(3)} ($offersHit/$helpable)';
}

/// Asks about each event on the events before it.
_Result _replay(_Person person, {required int events}) {
  final history = <_Event>[];
  final result = _Result();
  for (var i = 0; i < events; i++) {
    final event = person.next();
    final builder = CategorySuggesterBuilder(_Person.categories);
    for (final past in history) {
      builder.learn(past.title, past.filed);
    }
    final suggestion = builder.build().suggest(event.title);
    if (event.intended != _Person.defaultId) result.helpable++;
    if (suggestion != null) {
      final hit = suggestion.categoryId == event.intended;
      result.answers++;
      if (hit) result.answersHit++;
      if (suggestion.categoryId != _Person.defaultId) {
        result.offers++;
        if (hit) result.offersHit++;
      }
    }
    history.add(event);
  }
  return result;
}

/// A person with nine categories and a way of titling each.
class _Person {
  final int seed;

  /// The share of events left on the default although they belong
  /// elsewhere.
  final double haste;

  /// The share of titles typed with a slip in one of their longer words.
  final double slips;
  final Random _random;

  _Person({required this.seed, this.haste = 0.05, this.slips = 0})
    : _random = Random(seed);

  static const defaultId = 'gym';

  static const categories = <SuggestibleCategory>[
    (id: 'gym', names: ['Gym', 'Sala', 'Fitnessstudio']),
    (id: 'cardio', names: ['Cardio']),
    (id: 'reminder', names: ['Reminder']),
    (id: 'birthday', names: ['Birthday', 'Zi de naștere', 'Geburtstag']),
    (id: 'work', names: ['Work']),
    (id: 'health', names: ['Health']),
    (id: 'friends', names: ['Friends']),
    (id: 'travel', names: ['Travel']),
    (id: 'other', names: []),
  ];

  static const _people = [
    'Ana',
    'Mihai',
    'Andrei',
    'Maria',
    'Ioana',
    'Vlad',
    'Elena',
    'Radu',
    'Cristina',
    'Bogdan',
    'Irina',
    'Tudor',
  ];
  static const _cities = ['Cluj', 'Brasov', 'Berlin', 'Viena', 'Iasi', 'Roma'];
  static const _errands = [
    'plata chirie',
    'dentist',
    'factura curent',
    'ITP masina',
    'medicamente',
    'cadou',
    'call banca',
    'rata',
    'abonament',
    'asigurare',
  ];

  /// "Shopping" and "Planting" each stand one letter from a word Work uses
  /// ("Shipping", "planning").
  static const _chores = [
    'Curatenie',
    'Cumparaturi',
    'Spalat masina',
    'Reparat bicicleta',
    'Sortat acte',
    'Gradina',
    'Piata',
    'Mutat mobila',
    'Shopping',
    'Planting rosii',
  ];

  String _pick(List<String> from) => from[_random.nextInt(from.length)];

  _Event next() {
    final roll = _random.nextDouble();
    final (String id, String title) = switch (roll) {
      < 0.30 => ('gym', _gym()),
      < 0.40 => ('cardio', _cardio()),
      < 0.55 => ('reminder', _reminder()),
      < 0.60 => ('birthday', _birthday()),
      < 0.75 => ('work', _work()),
      < 0.80 => ('health', _health()),
      < 0.90 => ('friends', _friends()),
      < 0.95 => ('travel', _travel()),
      _ => ('other', _pick(_chores)),
    };
    // A word that is in every kind of title and in no stop list: the model
    // has to learn from the filings that it decides nothing.
    final dated = _random.nextDouble() < 0.3
        ? '$title ${_pick(_whens)}'
        : title;
    final hasty = id != defaultId && _random.nextDouble() < haste;
    // Drawn only when asked for, so the other replays keep their events.
    final typed = slips > 0 && _random.nextDouble() < slips
        ? _slip(dated)
        : dated;
    return (title: typed, intended: id, filed: hasty ? defaultId : id);
  }

  /// [title] with one letter of one longer word replaced, swapped with its
  /// neighbour, dropped or doubled — never the first, as people mistype.
  String _slip(String title) {
    final words = title.split(' ');
    final long = [
      for (var i = 0; i < words.length; i++)
        if (words[i].length >= 6) i,
    ];
    if (long.isEmpty) return title;
    final at = long[_random.nextInt(long.length)];
    final word = words[at];
    final i = 1 + _random.nextInt(word.length - 2);
    words[at] = switch (_random.nextInt(4)) {
      0 => word.replaceRange(i, i + 1, 'x'),
      1 => word.replaceRange(i, i + 2, '${word[i + 1]}${word[i]}'),
      2 => word.replaceRange(i, i + 1, ''),
      _ => word.replaceRange(i, i + 1, '${word[i]}${word[i]}'),
    };
    return words.join(' ');
  }

  static const _whens = [
    'luni',
    'marti',
    'joi',
    'vineri',
    'dimineata',
    'seara',
    'urgent',
    'nou',
    'weekend',
    'maine',
  ];

  String _gym() => _pick([
    'Push',
    'Pull',
    'Legs',
    'Leg day',
    'Upper body',
    'Lower body',
    'Chest and back',
    'Squat day',
    'Deadlift',
    'Antrenament',
    'Antrenament picioare',
    'Push day',
    'Pull day',
  ]);

  String _cardio() => _pick([
    'Run 5k',
    'Run 10k',
    'Alergare',
    'Alergare parc',
    'Cycling',
    'Bike ride',
    'Swim',
    'Jogging',
    'Rest day run',
  ]);

  String _reminder() => _random.nextBool()
      ? 'Reminder ${_pick(_errands)}'
      : 'Reminder: ${_pick(_errands)} ${_pick(_people)}';

  String _birthday() => _pick([
    'Ziua lui ${_pick(_people)}',
    '${_pick(_people)} birthday',
    'Birthday ${_pick(_people)}',
    'Ziua ${_pick(_people)}',
  ]);

  String _work() => _pick([
    'Meeting ${_pick(_people)}',
    'Standup',
    'Sprint planning',
    'Deploy',
    'Code review',
    '1:1 ${_pick(_people)}',
    'Demo client',
    'Sedinta echipa',
    'Meeting client',
    'Retro',
    'Shipping label',
  ]);

  String _health() => _pick([
    'Dentist',
    'Doctor',
    'Analize',
    'Control dentist',
    'Fizioterapie',
    'Doctor ${_pick(_people)}',
  ]);

  String _friends() => _pick([
    'Cina cu ${_pick(_people)}',
    'Bere cu ${_pick(_people)}',
    'Cafea cu ${_pick(_people)}',
    'Film',
    'Party ${_pick(_people)}',
    'Board games',
  ]);

  String _travel() => _pick([
    'Zbor ${_pick(_cities)}',
    'Tren ${_pick(_cities)}',
    'Hotel ${_pick(_cities)}',
    'Check-in',
    'Zbor retur',
  ]);
}
