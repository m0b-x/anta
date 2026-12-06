import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/vocabulary_line.dart';
import 'package:anta/utils/vocabulary_matcher.dart';

/// The notes guide's autocomplete page promises what a few letters offer:
/// each language's trigger row names its queries and the term they reach,
/// its keyword row a line whose keywords find that term. Read out of the
/// localized strings and run through the real matcher under the default
/// options, so an example reworded into one that no longer matches fails.
void main() {
  /// The queries are named here, the `@…` runs of the string checked
  /// against them: a run cannot tell where a two-word query ends.
  const examples = [
    (
      locale: Locale('en'),
      term: 'Bench press',
      queries: ['ben', 'bp', 'pr ben', 'bnech'],
      list: [
        'Squat',
        'Deadlift',
        'Bench press',
        'Overhead Press',
        'Barbell Row',
        'Pull-up',
        'Lunge',
        'Leg Press',
      ],
    ),
    (
      locale: Locale('de'),
      term: 'Bankdrücken',
      queries: ['ban', 'drück', 'bnak'],
      list: [
        'Kniebeuge',
        'Kreuzheben',
        'Bankdrücken',
        'Schulterdrücken',
        'Rudern',
        'Klimmzug',
        'Ausfallschritt',
        'Beinpresse',
      ],
    ),
    (
      locale: Locale('ro'),
      term: 'Genuflexiuni',
      queries: ['gen', 'flex', 'gneu'],
      list: [
        'Genuflexiuni',
        'Îndreptări',
        'Împins la piept',
        'Ramat',
        'Tracțiuni',
        'Fandări',
        'Presă pentru picioare',
        'Flotări',
      ],
    ),
  ];

  /// The lines as one list's terms, each read through the line grammar.
  List<VocabularyCandidate> candidatesOf(List<String> lines) => [
    for (final (index, line) in lines.map(VocabularyLine.parse).indexed)
      VocabularyCandidate.of(
        term: line.text,
        vocabularyId: 'v1',
        vocabularyName: 'Exercises',
        vocabularySortOrder: 0,
        itemSortOrder: index,
        keywords: line.keywords,
      ),
  ];

  List<String> offered(List<VocabularyCandidate> candidates, String query) => [
    for (final candidate in VocabularyMatcher.match(
      candidates,
      query,
      options: const VocabularyMatchOptions(),
    ))
      candidate.term,
  ];

  for (final example in examples) {
    final l10n = lookupAppLocalizations(example.locale);
    final language = example.locale.languageCode;

    test('$language: every query the trigger row names offers '
        '${example.term}', () {
      final body = l10n.notesGuideAutoTriggerBody(l10n.vocabularyTriggerLabel);
      expect(body, contains(example.term));
      expect(
        [
          for (final run in RegExp(r'@\p{L}+', unicode: true).allMatches(body))
            run[0]!.substring(1),
        ],
        [for (final query in example.queries) query.split(' ').first],
        reason: 'the row names other queries than this test runs',
      );
      for (final query in example.queries) {
        expect(body, contains('@$query'));
        expect(
          offered(candidatesOf(example.list), query),
          contains(example.term),
          reason: '@$query',
        );
      }
    });

    test('$language: the keyword row\'s line gives ${example.term} keywords '
        'that each offer it', () {
      final body = l10n.notesGuideAutoKeywordsBody;
      final written = RegExp(r': ([^:;]+;;[^.]+)\.').firstMatch(body)?[1];
      expect(written, isNotNull, reason: body);
      final line = VocabularyLine.parse(written!);
      expect(line.text, example.term);
      expect(line.keywords, isNotEmpty);

      final candidates = candidatesOf([
        for (final raw in example.list) raw == example.term ? written : raw,
      ]);
      for (final keyword in line.keywords) {
        expect(
          offered(candidates, keyword),
          contains(example.term),
          reason: keyword,
        );
      }
    });
  }
}
