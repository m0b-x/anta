import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/category_suggestion_metrics.dart';
import 'package:anta/utils/category_suggester.dart';

/// The rules the category suggester decides by, one case each. The numbers
/// behind them — how often a shown suggestion is right — are the
/// evaluation suite's (`category_suggester_evaluation_test.dart`); here
/// each test is a title a person would type and what the model must, or
/// must not, say about it.
void main() {
  const categories = <SuggestibleCategory>[
    (id: 'gym', names: ['Gym']),
    (id: 'rest', names: ['Rest']),
    (id: 'reminder', names: ['Reminder']),
    (id: 'birthday', names: ['Birthday', 'Zi de naștere', 'Geburtstag']),
    (id: 'work', names: ['Work']),
    (id: 'health', names: ['Health']),
    (id: 'friends', names: ['Friends']),
    (id: 'other', names: []),
  ];

  /// A model taught [events] oldest first, each `(title, categoryId)`.
  CategorySuggester taught(
    List<(String, String)> events, {
    List<SuggestibleCategory> among = categories,
  }) {
    final builder = CategorySuggesterBuilder(among);
    for (final (title, id) in events) {
      builder.learn(title, id);
    }
    return builder.build();
  }

  String? idFor(CategorySuggester model, String title) =>
      model.suggest(title)?.categoryId;

  group('a category named in the title', () {
    test('is suggested before any event exists', () {
      final model = taught(const []);
      expect(idFor(model, 'Reminder plata chirie'), 'reminder');
      expect(idFor(model, 'Maria birthday'), 'birthday');
    });

    test('is found whatever the case and the diacritics', () {
      final model = taught(const []);
      expect(idFor(model, 'REMINDER dentist'), 'reminder');
      expect(idFor(model, 'zi de nastere Ana'), 'birthday');
      expect(idFor(model, 'Zi de naștere Ana'), 'birthday');
      expect(idFor(model, 'Geburtstag Anna'), 'birthday');
    });

    test('by a name of several words needs all of them, in order', () {
      final model = taught(const []);
      expect(idFor(model, 'Zi libera'), isNull);
      expect(idFor(model, 'Nastere de zi'), isNull);
    });

    test('by a name of several words is offered while its last is typed', () {
      final model = taught(const []);
      expect(idFor(model, 'Zi de'), isNull);
      expect(idFor(model, 'Zi de nast'), isNull);
      expect(idFor(model, 'Zi de naste'), 'birthday');
      expect(idFor(model, 'Zi de nastrre'), 'birthday');
      expect(idFor(model, 'Ana zi de naste'), 'birthday');
    });

    test('keeps its suggestion beside words the model never saw', () {
      final model = taught(const []);
      expect(idFor(model, 'Reminder Xyzzy Qwertz 2026'), 'reminder');
    });

    test('is not held back by titles filed before the category was used', () {
      // A dozen reminders filed under Other while no Reminder category was
      // in use: none of them was a choice against it.
      final model = taught([
        for (var i = 0; i < 12; i++) ('Reminder factura $i', 'other'),
      ]);
      expect(idFor(model, 'Reminder dentist'), 'reminder');
    });

    test('goes silent once such titles keep being filed elsewhere', () {
      const subjects = ['buget', 'client', 'audit', 'oferta', 'raport', 'plan'];
      List<(String, String)> history(int elsewhere) => [
        // The category is in use from here on, so what follows is a choice.
        ('Plata chirie', 'reminder'),
        for (final subject in subjects.take(elsewhere))
          ('Reminder $subject', 'work'),
      ];
      expect(idFor(taught(history(1)), 'Reminder contract'), 'reminder');
      expect(idFor(taught(history(6)), 'Reminder contract'), isNot('reminder'));
    });

    test('a category without names is not suggested by its id', () {
      expect(idFor(taught(const []), 'Other things'), isNull);
    });

    group('with its creation time known', () {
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

      /// [count] "Reminder …" events filed under Work from [first] on, with
      /// the Reminder category made on [made] and never filed under.
      CategorySuggester filedElsewhere({required int from, int count = 6}) {
        final builder = CategorySuggesterBuilder(
          categories,
          since: {'reminder': made},
        );
        for (var i = 0; i < count; i++) {
          builder.learn('Reminder ${subjects[i]}', 'work', at: day(from + i));
        }
        return builder.build();
      }

      test('titles filed elsewhere while it was there wear it down, though '
          'nothing was ever filed under it', () {
        expect(
          idFor(filedElsewhere(from: 1, count: 1), 'Reminder contract'),
          'reminder',
        );
        expect(idFor(filedElsewhere(from: 1), 'Reminder contract'), isNull);
        expect(
          idFor(filedElsewhere(from: 1, count: 12), 'Reminder contract'),
          'work',
        );
      });

      test('titles older than it do not count against it', () {
        expect(
          idFor(filedElsewhere(from: -30, count: 12), 'Reminder contract'),
          'reminder',
        );
      });

      test('an event filed under it before that date counts it from there', () {
        final builder = CategorySuggesterBuilder(
          categories,
          since: {'reminder': made},
        );
        builder.learn('Plata chirie', 'reminder', at: day(-60));
        for (var i = 0; i < 12; i++) {
          builder.learn('Reminder ${subjects[i]}', 'work', at: day(-30 + i));
        }
        expect(idFor(builder.build(), 'Reminder contract'), 'work');
      });
    });

    group('shared by two categories', () {
      const sports = <SuggestibleCategory>[
        (id: 'club', names: ['Sport']),
        (id: 'school', names: ['Sport']),
        (id: 'other', names: []),
      ];

      test('is nobody\'s while neither is used', () {
        expect(idFor(taught(const [], among: sports), 'Sport nou'), isNull);
      });

      test('is not taken by the one that came later or was never used', () {
        final used = [
          for (final part in ['luni', 'joi', 'copii', 'sala', 'vara'])
            ('Sport $part', 'club'),
        ];
        // The second comes to be with an event of its own, or not at all.
        final later = taught([...used, ('Serbare', 'school')], among: sports);
        final never = taught(used, among: sports);
        expect(idFor(later, 'Sport seara'), isNot('school'));
        expect(idFor(never, 'Sport seara'), isNot('school'));
      });

      test('goes to the one the person keeps filing it under', () {
        final model = taught([
          ('Serbare', 'school'),
          for (final part in [
            'luni',
            'joi',
            'copii',
            'sala',
            'vara',
            'iarna',
            'liber',
            'nou',
            'mare',
            'mic',
            'lung',
            'scurt',
          ])
            ('Sport $part', 'club'),
        ], among: sports);
        expect(idFor(model, 'Sport seara'), 'club');
      });
    });
  });

  group('what the person filed before', () {
    test('two events teach a word', () {
      final model = taught(const [
        ('Sedinta echipa', 'work'),
        ('Sedinta buget', 'work'),
      ]);
      expect(idFor(model, 'Sedinta client'), 'work');
    });

    test('one event does not', () {
      final model = taught(const [('Call mama', 'friends')]);
      expect(idFor(model, 'Call instalator'), isNull);
    });

    test('one event is enough for the very same title', () {
      final model = taught(const [('Dentist', 'health')]);
      expect(idFor(model, 'Dentist'), 'health');
      expect(idFor(model, '  dentist '), 'health');
      expect(idFor(model, 'Dentist control'), isNull);
    });

    test('a word never filed under a category speaks against it', () {
      // "day" is Rest's word six times over; "leg" has never been there.
      final model = taught([
        for (var i = 0; i < 6; i++) ('Rest day', 'rest'),
        ('Leg day', 'gym'),
        ('Leg press', 'gym'),
        ('Leg curls', 'gym'),
      ]);
      expect(idFor(model, 'Leg day extra'), 'gym');
      expect(idFor(model, 'Lazy day'), 'rest');
    });

    test('a name filed under several categories decides nothing', () {
      final model = taught(const [
        ('Ziua lui Andrei', 'birthday'),
        ('Ziua Mariei', 'birthday'),
        ('Ziua lui Vlad', 'birthday'),
        ('Meeting Radu', 'work'),
        ('Cina cu Radu', 'friends'),
        ('Reminder Radu', 'reminder'),
      ]);
      expect(idFor(model, 'Ziua lui Radu'), 'birthday');
      expect(idFor(model, 'Radu'), isNull);
    });

    test('the longer habit wins where two words disagree', () {
      final model = taught([
        for (var i = 0; i < 3; i++) ('Dentist $i', 'health'),
        for (var i = 0; i < 8; i++) ('Reminder plata $i', 'reminder'),
      ]);
      expect(idFor(model, 'Reminder dentist'), 'reminder');
    });

    test('the latest filings count most', () {
      final atWork = [for (var i = 0; i < 12; i++) ('Sedinta echipa', 'work')];
      final withFriends = [
        for (var i = 0; i < 12; i++) ('Sedinta bloc', 'friends'),
      ];
      // Asked about a title neither half holds, so only the word answers.
      expect(idFor(taught([...atWork, ...withFriends]), 'Sedinta'), 'friends');
      expect(idFor(taught([...withFriends, ...atWork]), 'Sedinta'), 'work');
    });

    test('the same title outweighs what its words say elsewhere', () {
      final model = taught([
        for (var i = 0; i < 3; i++) ('Sedinta', 'work'),
        for (var i = 0; i < 4; i++) ('Sedinta bloc', 'friends'),
      ]);
      expect(idFor(model, 'Sedinta'), 'work');
    });

    test('a function word and a number never decide', () {
      final model = taught(const [
        ('Cafea cu Ana 10', 'friends'),
        ('Cina cu Maria 10', 'friends'),
      ]);
      expect(idFor(model, 'Sedinta cu clientul 10'), isNull);
    });

    test('an event outside the suggestible categories teaches nothing', () {
      final model = taught(const [
        ('Yoga', 'archived'),
        ('Yoga', 'archived'),
        ('Yoga', 'archived'),
      ]);
      expect(idFor(model, 'Yoga'), isNull);
    });
  });

  group('a word the model does not know', () {
    final model = taught(const [
      ('Dentist', 'health'),
      ('Dentist control', 'health'),
      ('Plan saptamana', 'work'),
      ('Plan trimestru', 'work'),
    ]);

    test('borrows from its plural or inflected form', () {
      expect(idFor(model, 'Reminders'), 'reminder');
      expect(idFor(model, 'Dentistul'), 'health');
    });

    test('borrows from the word it is becoming as it is typed', () {
      expect(idFor(model, 'Birt'), isNull);
      expect(idFor(model, 'Birthd'), 'birthday');
      expect(idFor(model, 'Birthday'), 'birthday');
    });

    test('borrows nothing from a short word that only starts alike', () {
      expect(idFor(model, 'Plane'), isNull);
      expect(idFor(model, 'Planeta'), isNull);
    });

    test('borrows from the word a slip was meant to be', () {
      // One letter replaced, swapped with its neighbour, dropped or
      // doubled — near the start, where only the ending still matches, and
      // near the end alike.
      expect(idFor(model, 'Biryhday'), 'birthday');
      expect(idFor(model, 'Brithday'), 'birthday');
      expect(idFor(model, 'Remnder'), 'reminder');
      expect(idFor(model, 'Reminnder'), 'reminder');
      expect(idFor(model, 'Remidner'), 'reminder');
    });

    test('reads a slip only as a word the person keeps using', () {
      // Two filings make a word, but not one that a neighbour a letter
      // away is likelier a typo of than a word of its own.
      expect(idFor(model, 'Dentist'), 'health');
      expect(idFor(model, 'Dentsit'), isNull);
      final regular = taught([
        for (final part in ['luni', 'control', 'copii', 'urgent', 'anual', 'x'])
          ('Dentist $part', 'health'),
      ]);
      expect(idFor(regular, 'Dentsit'), 'health');
    });

    test('lets a real word one letter from a habit borrow it — once', () {
      // The price of reading slips, stated: "Shipping" is a word of its
      // own, but beside a "Shopping" typed every week it reads as a typo
      // the first time. Filed once where it belongs, it is a known word
      // and borrows nothing again.
      final shopping = [
        for (final part in ['luni', 'piata', 'mare', 'copii', 'weekend', 'x'])
          ('Shopping $part', 'other'),
      ];
      expect(idFor(taught(shopping), 'Shipping label'), 'other');
      final corrected = taught([...shopping, ('Shipping label', 'work')]);
      expect(idFor(corrected, 'Shipping colet'), isNot('other'));
    });

    test('borrows nothing across two slips or another first letter', () {
      expect(idFor(model, 'Biryhdya'), isNull);
      expect(idFor(model, 'Xeminder'), isNull);
      final dinners = taught(const [
        ('Dinner Ana', 'friends'),
        ('Dinner Vlad', 'friends'),
      ]);
      expect(idFor(dinners, 'Dinner'), 'friends');
      expect(idFor(dinners, 'Winner'), isNull);
    });

    test('borrows nothing between short words a letter apart', () {
      final breaks = taught(const [
        ('Pauza scurta', 'rest'),
        ('Pauza lunga', 'rest'),
      ]);
      expect(idFor(breaks, 'Pauza'), 'rest');
      expect(idFor(breaks, 'Pauze'), isNull);
    });

    test('is weighed below the word itself', () {
      final typed = model.suggest('Birthd')!;
      final whole = model.suggest('Birthday')!;
      expect(typed.confidence, lessThan(whole.confidence));
    });
  });

  group('the answer', () {
    test('is nothing for a title without words', () {
      final model = taught(const [('Dentist', 'health')]);
      expect(model.suggest(''), isNull);
      expect(model.suggest('  !!  '), isNull);
      expect(model.suggest('7'), isNull);
    });

    test('is nothing from a model without categories', () {
      expect(CategorySuggester.empty.suggest('Reminder'), isNull);
    });

    test('carries a confidence at or above the threshold', () {
      final model = taught([
        for (var i = 0; i < 10; i++) ('Sedinta $i', 'work'),
      ]);
      final suggestion = model.suggest('Sedinta')!;
      expect(
        suggestion.confidence,
        inInclusiveRange(CategorySuggestionMetrics.minConfidence, 1.0),
      );
    });

    test('is nothing between two categories that answer to one name', () {
      final model = taught(
        const [],
        among: const [
          (id: 'first', names: ['Proiect']),
          (id: 'second', names: ['Proiect']),
        ],
      );
      expect(idFor(model, 'Proiect nou'), isNull);
    });

    test('a spent builder refuses to be taught or built again', () {
      // In a release build too: the model reads the builder's own tables.
      final builder = CategorySuggesterBuilder(categories)..build();
      expect(() => builder.learn('Dentist', 'health'), throwsStateError);
      expect(builder.build, throwsStateError);
    });

    test('still answers on twenty thousand events over two hundred '
        'categories', () {
      // What a read costs there is the benchmark's to say
      // (`category_suggester_benchmark_test.dart`); this pins that a model
      // of that size is built and answers by name and by habit.
      final many = <SuggestibleCategory>[
        for (var i = 0; i < 200; i++) (id: 'c$i', names: ['Categoria$i']),
      ];
      final builder = CategorySuggesterBuilder(many);
      for (var i = 0; i < 20000; i++) {
        builder.learn('Cuvant${i % 900} tema${i % 200}', 'c${i % 200}');
      }
      final model = builder.build();
      expect(idFor(model, 'tema17 ceva'), 'c17');
      expect(idFor(model, 'Categoria42'), 'c42');
    });
  });
}
