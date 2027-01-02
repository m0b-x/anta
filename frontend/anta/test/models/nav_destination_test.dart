import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/restore_location_mode.dart';

/// The remembered stack is replayed on cold launch, which is the one moment
/// nothing can be re-asked of the user. So what matters here is that decoding
/// is *total*: every malformed, truncated or newer-than-this-build value has a
/// defined, non-throwing answer, and the answer is always a chain replay can
/// rebuild entry by entry — a newer build's kind is skipped, a damaged entry
/// truncates.
void main() {
  group('round trip', () {
    test('a full chain survives encode/decode', () {
      final stack = [
        NavDestination.folder(folderId: 'f1', title: 'Training'),
        NavDestination.note(noteId: 'n1', folderId: 'f1'),
        const NavDestination(NavDestinationKind.syncSettings),
      ];

      expect(
        NavDestination.decodeStack(NavDestination.encodeStack(stack)),
        stack,
      );
    });

    test('an empty stack round-trips as empty, not as absent', () {
      final encoded = NavDestination.encodeStack(const []);

      expect(encoded, isNot(isEmpty));
      expect(NavDestination.decodeStack(encoded), isEmpty);
    });

    test('a note opened from a smart row round-trips above it', () {
      final stack = [
        const NavDestination(NavDestinationKind.allNotes),
        NavDestination.note(noteId: 'n1', folderId: 'f1'),
      ];

      expect(
        NavDestination.decodeStack(NavDestination.encodeStack(stack)),
        stack,
      );
    });

    test('the two note lists carry no params and need none', () {
      for (final kind in [
        NavDestinationKind.allNotes,
        NavDestinationKind.recentNotes,
      ]) {
        expect(NavDestination(kind).params, isEmpty);
        expect(
          NavDestination.decodeStack(
            NavDestination.encodeStack([NavDestination(kind)]),
          ),
          [NavDestination(kind)],
        );
      }
    });

    test(
      'counter management keeps an optional note id, and omits an empty one',
      () {
        expect(NavDestination.counterManagement(noteId: 'n1').noteId, 'n1');
        expect(NavDestination.counterManagement().noteId, isNull);
        expect(NavDestination.counterManagement(noteId: '').params, isEmpty);
      },
    );

    test('a counter\'s per-note page round-trips with its counter id', () {
      final stack = [
        NavDestination.counterManagement(),
        NavDestination.counterPerNote(counterId: 'c1'),
      ];

      final decoded = NavDestination.decodeStack(
        NavDestination.encodeStack(stack),
      );

      expect(decoded, stack);
      expect(decoded.last.counterId, 'c1');
    });

    test('the settings kinds added for D3 carry no params and need none', () {
      for (final kind in [
        NavDestinationKind.markdownSettings,
        NavDestinationKind.markdownColors,
        NavDestinationKind.noteBarAssignment,
        NavDestinationKind.noteMoneyCurrency,
        NavDestinationKind.developerOptions,
      ]) {
        expect(
          NavDestination.decodeStack(
            NavDestination.encodeStack([NavDestination(kind)]),
          ),
          [NavDestination(kind)],
        );
      }
    });

    test('the guide books round-trip, the sync guide appended beside the '
        'others (D51)', () {
      final stack = [
        const NavDestination(NavDestinationKind.guideHub),
        const NavDestination(NavDestinationKind.syncGuide),
      ];
      expect(
        NavDestination.decodeStack(NavDestination.encodeStack(stack)),
        stack,
      );
      for (final kind in [
        NavDestinationKind.notesGuide,
        NavDestinationKind.appGuide,
      ]) {
        expect(
          NavDestination.decodeStack(
            NavDestination.encodeStack([NavDestination(kind)]),
          ),
          [NavDestination(kind)],
        );
      }
    });

    test('Checks round-trips above the calendar, by its name', () {
      final stack = [
        const NavDestination(NavDestinationKind.calendar),
        const NavDestination(NavDestinationKind.calendarChecks),
      ];
      final raw = NavDestination.encodeStack(stack);
      expect(raw, contains('"k":"calendarChecks"'));
      expect(NavDestination.decodeStack(raw), stack);
    });

    test('Charts round-trips with a chart above it, by its name', () {
      final stack = [
        const NavDestination(NavDestinationKind.charts),
        NavDestination.chart(chartId: 'ch1'),
      ];
      final raw = NavDestination.encodeStack(stack);
      expect(raw, contains('"k":"charts"'));

      expect(NavDestination.decodeStack(raw), stack);
    });

    test('a chart\'s page round-trips with its chart id, by its name', () {
      final stack = [
        const NavDestination(NavDestinationKind.allNotes),
        NavDestination.chart(chartId: 'ch1'),
      ];
      final raw = NavDestination.encodeStack(stack);
      expect(raw, contains('"k":"chart"'));

      final decoded = NavDestination.decodeStack(raw);

      expect(decoded, stack);
      expect(decoded.last.chartId, 'ch1');
    });

    test('a stack stored before Checks decodes as it did', () {
      final raw = jsonEncode({
        'v': NavDestination.stackVersion,
        'stack': [
          {'k': 'calendar'},
          {'k': 'calendarOverview'},
          {'k': 'calendarReport'},
          {'k': 'autocompleteSettings'},
        ],
      });
      expect(NavDestination.decodeStack(raw), const [
        NavDestination(NavDestinationKind.calendar),
        NavDestination(NavDestinationKind.calendarOverview),
        NavDestination(NavDestinationKind.calendarReport),
        NavDestination(NavDestinationKind.autocompleteSettings),
      ]);
    });
  });

  group('degradation', () {
    test('a kind written by a newer build is dropped and the rest kept', () {
      final raw = jsonEncode({
        'v': NavDestination.stackVersion,
        'stack': [
          {
            'k': 'folder',
            'p': {'folderId': 'f1', 'title': 'Training'},
          },
          {
            'k': 'timeMachine',
            'p': {'era': 'future'},
          },
          {
            'k': 'note',
            'p': {'noteId': 'n1', 'folderId': 'f1'},
          },
          {'k': 'calendar'},
        ],
      });

      expect(NavDestination.decodeStack(raw), [
        NavDestination.folder(folderId: 'f1', title: 'Training'),
        NavDestination.note(noteId: 'n1', folderId: 'f1'),
        const NavDestination(NavDestinationKind.calendar),
      ]);
    });

    test('an entry with no kind name at all still truncates', () {
      final raw = jsonEncode({
        'v': NavDestination.stackVersion,
        'stack': [
          {'k': 'calendar'},
          {
            'p': {'folderId': 'f1'},
          },
          'not an entry',
          {'k': 'alerts'},
        ],
      });

      expect(NavDestination.decodeStack(raw), [
        const NavDestination(NavDestinationKind.calendar),
      ]);
    });

    test('a per-note counter page without its counter id truncates', () {
      final raw = jsonEncode({
        'v': NavDestination.stackVersion,
        'stack': [
          {'k': 'counterManagement'},
          {'k': 'counterPerNote'},
        ],
      });

      expect(NavDestination.decodeStack(raw), [
        NavDestination.counterManagement(),
      ]);
    });

    test('a chart\'s page without its chart id truncates', () {
      final raw = jsonEncode({
        'v': NavDestination.stackVersion,
        'stack': [
          {'k': 'allNotes'},
          {'k': 'chart'},
          {
            'k': 'chart',
            'p': {'chartId': ''},
          },
        ],
      });

      expect(NavDestination.decodeStack(raw), const [
        NavDestination(NavDestinationKind.allNotes),
      ]);
    });

    test('an unrecognised envelope version restores nothing', () {
      final raw = jsonEncode({
        'v': NavDestination.stackVersion + 1,
        'stack': [
          {'k': 'calendar'},
        ],
      });

      expect(NavDestination.decodeStack(raw), isEmpty);
    });

    test(
      'an entry missing its required params truncates rather than throws',
      () {
        final raw = jsonEncode({
          'v': NavDestination.stackVersion,
          'stack': [
            {'k': 'calendar'},
            {
              'k': 'note',
              'p': {'noteId': 'n1'},
            },
          ],
        });

        expect(NavDestination.decodeStack(raw), [
          const NavDestination(NavDestinationKind.calendar),
        ]);
      },
    );

    test('garbage never throws', () {
      expect(NavDestination.decodeStack(null), isEmpty);
      expect(NavDestination.decodeStack(''), isEmpty);
      expect(NavDestination.decodeStack('not json'), isEmpty);
      expect(NavDestination.decodeStack('{'), isEmpty);
      expect(NavDestination.decodeStack('[]'), isEmpty);
    });
  });

  group('kind properties', () {
    test('the note lists are substrate', () {
      for (final kind in [
        NavDestinationKind.allNotes,
        NavDestinationKind.recentNotes,
      ]) {
        expect(kind.isNoteSubstrate, isTrue);
      }
    });

    test(
      'the persisted names of the kinds that already shipped are unchanged',
      () {
        // Renaming any of these drops that entry from every existing install's
        // stored stack. *Position* is not persisted — the codec writes
        // `kind.name` and reads it back through `fromName` — so inserting a new
        // member beside its neighbours (`calendarAppearance`, 2026-09-07) is
        // safe and the list simply grows to match.
        expect(NavDestinationKind.values.take(12).map((kind) => kind.name), [
          'folder',
          'note',
          'calendar',
          'calendarSettings',
          'calendarCategories',
          'calendarAppearance',
          'eventTemplates',
          'vocabularies',
          'databaseSettings',
          'settings',
          'syncSettings',
          'counterManagement',
        ]);
        expect(NavDestinationKind.values.skip(12).map((kind) => kind.name), [
          'allNotes',
          'recentNotes',
          'alerts',
          'permissions',
          'calendarOverview',
          'calendarGuide',
          'calendarReport',
          'settingsHub',
          'markdownSettings',
          'markdownColors',
          'noteBarAssignment',
          'noteMoneyCurrency',
          'counterPerNote',
          'developerOptions',
          'alertSettings',
          'fastingSettings',
          'reportSettings',
          'guideHub',
          'notesGuide',
          'appGuide',
          'syncGuide',
          'autocompleteSettings',
          'calendarChecks',
          'chart',
          'charts',
          'linkedViews',
        ]);
      },
    );

    test('a new kind needs no envelope bump — unknown kinds are already '
        'skipped', () {
      expect(NavDestination.stackVersion, 1);
    });
  });

  group('the same place', () {
    test('is a renamed folder and a moved note, which are not equal', () {
      for (final (now, before) in [
        (
          NavDestination.folder(folderId: 'f1', title: 'New'),
          NavDestination.folder(folderId: 'f1', title: 'Old'),
        ),
        (
          NavDestination.note(noteId: 'n1', folderId: 'f2'),
          NavDestination.note(noteId: 'n1', folderId: 'f1'),
        ),
      ]) {
        expect(now, isNot(before));
        expect(now.isSamePlaceAs(before), isTrue);
      }
    });

    test('is not another kind, another target, or none', () {
      final places = [
        NavDestination.folder(folderId: 'a', title: 'Title'),
        NavDestination.folder(folderId: 'b', title: 'Title'),
        NavDestination.note(noteId: 'a', folderId: 'f1'),
        NavDestination.note(noteId: 'b', folderId: 'f1'),
        NavDestination.counterManagement(),
        NavDestination.counterManagement(noteId: 'a'),
        NavDestination.counterPerNote(counterId: 'a'),
        NavDestination.counterPerNote(counterId: 'b'),
        NavDestination.chart(chartId: 'a'),
        NavDestination.chart(chartId: 'b'),
        const NavDestination(NavDestinationKind.calendar),
        const NavDestination(NavDestinationKind.charts),
        const NavDestination(NavDestinationKind.settingsHub),
        NavDestination.settingsPane('language'),
        NavDestination.settingsPane('theme'),
      ];
      for (final place in places) {
        expect(place.isSamePlaceAs(null), isFalse);
        expect(places.where(place.isSamePlaceAs), [place]);
      }
    });
  });

  group('restore modes', () {
    final stack = [
      NavDestination.folder(folderId: 'f1', title: 'Training'),
      NavDestination.note(noteId: 'n1', folderId: 'f1'),
      const NavDestination(NavDestinationKind.calendar),
      const NavDestination(NavDestinationKind.calendarSettings),
    ];

    test('everything replays the whole chain', () {
      expect(RestoreLocationMode.everything.apply(stack), stack);
    });

    test('off replays nothing', () {
      expect(RestoreLocationMode.off.apply(stack), isEmpty);
    });

    test(
      'notes takes a prefix, so the Back path it leaves is one that existed',
      () {
        expect(RestoreLocationMode.notes.apply(stack), stack.take(2));
      },
    );

    test('notes keeps a note reached through All notes', () {
      final chain = [
        const NavDestination(NavDestinationKind.allNotes),
        NavDestination.note(noteId: 'n1', folderId: 'f1'),
      ];

      expect(RestoreLocationMode.notes.apply(chain), chain);
    });

    test('notes drops a chain that starts above the substrate', () {
      expect(
        RestoreLocationMode.notes.apply([
          const NavDestination(NavDestinationKind.calendar),
          NavDestination.folder(folderId: 'f1', title: 'Training'),
        ]),
        isEmpty,
      );
    });

    test('an unknown stored mode reads as everything', () {
      expect(
        RestoreLocationMode.fromName('turbo'),
        RestoreLocationMode.everything,
      );
      expect(
        RestoreLocationMode.fromName(null),
        RestoreLocationMode.everything,
      );
    });
  });
}
