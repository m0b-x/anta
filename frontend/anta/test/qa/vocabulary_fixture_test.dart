import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/vocabularies.dart';
import 'package:anta/database/database.dart';
import 'package:anta/services/vocabulary_service.dart';

import '../database/support/db_test_support.dart';

/// `tool/qa/fixtures/vocabulary.json` is hand-written, and the vocabulary
/// flows read its lists by their ids and its terms by their text: a list the
/// restore skips, or a section that lost its `off`, imports "successfully"
/// and still leaves a flow asserting against the wrong screen.
void main() {
  late AppDatabase db;
  late VocabularyService service;
  late Map<String, dynamic> fixture;

  setUp(() async {
    fixture =
        jsonDecode(File('tool/qa/fixtures/vocabulary.json').readAsStringSync())
            as Map<String, dynamic>;
    db = await openTestDatabase();
    VocabularyService.reset();
    service = await VocabularyService.forTesting(db);
  });

  tearDown(() async {
    VocabularyService.reset();
    await db.close();
  });

  test('its three lists restore whole, in order, in their states', () async {
    final skipped = await service.importData(
      fixture['vocabularies'] as List<dynamic>,
    );

    expect(skipped, 0);
    final lists = service.vocabularies;
    expect(
      [for (final v in lists) v.id],
      ['qa-vocab-exercises', 'qa-vocab-people', 'qa-vocab-meals'],
    );
    final [exercises, people, meals] = lists;

    expect(exercises.name, 'Exercises');
    expect(exercises.isEnabled, isTrue);
    expect(exercises.items.where((i) => i.isComment), hasLength(3));
    expect(exercises.items.where((i) => i.isOff), hasLength(1));
    expect(
      exercises.items.where((i) => i.line.keywords.isNotEmpty),
      isNotEmpty,
    );
    final offered = {for (final i in exercises.suggestibleItems) i.term};
    expect(offered, contains('Squat ;; back squat, sq'));
    expect(offered, isNot(contains('Treadmill')));

    expect(
      (people.byNameOnly, people.isEnabled, people.termCount),
      (true, true, 5),
    );
    expect(meals.isEnabled, isFalse);
    // A placeholder written in the singular reaches the list.
    expect(Vocabularies.byName('exercise')?.id, 'qa-vocab-exercises');
  });

  test('its two notes are the empty one and the placeholder one', () {
    final notes = (fixture['notes'] as List).cast<Map<String, dynamic>>();
    final byTitle = {for (final n in notes) n['title']: n['content']};

    expect(byTitle['Scratch'], isEmpty);
    expect(byTitle['Workout'], contains('{{exercise}}'));
  });
}
