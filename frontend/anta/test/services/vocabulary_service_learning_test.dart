import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/settings_keys.dart';
import 'package:anta/constants/vocabularies.dart';
import 'package:anta/database/database.dart';
import 'package:anta/models/vocabulary.dart';
import 'package:anta/models/vocabulary_item.dart';
import 'package:anta/models/vocabulary_learning.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/vocabulary_service.dart';
import 'package:anta/utils/vocabulary_matcher.dart';

import '../database/support/db_test_support.dart';

/// What the editor learns from the terms picked, end to end over the real
/// DAO: read once when the service opens, published to the facade at every
/// pick, written at once over the database the pick was made on — and over
/// no other, whatever a database switch does in between (record §4.4, D27).
void main() {
  final day = DateTime.utc(2026, 3, 1);

  late StatementCounter counter;
  late AppDatabase db;
  late VocabularyService service;

  Future<void> addList(VocabularyService into) => into.createVocabulary(
    name: 'Exercises',
    terms: const ['Bench Press', 'Deadlift', 'Squat'],
  );

  VocabularyCandidate candidateOf(String term) =>
      Vocabularies.candidates.firstWhere((c) => c.term == term);

  Future<VocabularyLearning> stored(AppDatabase of) async =>
      VocabularyLearning.decode(await SettingsService.vocabularyLearningOf(of));

  bool writesLearning(String statement, List<Object?> args) =>
      !statement.trimLeft().toUpperCase().startsWith('SELECT') &&
      args.contains(SettingsKeys.vocabularyLearning);

  setUp(() async {
    VocabularyService.clock = () => day;
    counter = StatementCounter();
    db = await openTestDatabase(interceptor: counter);
    VocabularyService.reset();
    service = await VocabularyService.forTesting(db);
    await addList(service);
  });

  tearDown(() async {
    VocabularyService.reset();
    VocabularyService.clock = DateTime.now;
    await db.close();
  });

  group('the facade', () {
    test('holds no usage while nothing is learned', () {
      expect(Vocabularies.usage, isNull);
      expect(VocabularyService.hasLearned.value, isFalse);
    });

    test('a republish realigns the usage with the new order', () {
      final learning = VocabularyLearning()..record('', 'squat', day);
      Vocabularies.updateUsage(learning);
      expect(Vocabularies.usage!.keys, [0, 0, learning.keyOf('squat')]);

      Vocabularies.updateCache([
        const Vocabulary(
          id: 'v',
          name: 'Legs',
          isEnabled: true,
          sortOrder: 0,
          items: [
            VocabularyItem(
              id: 'a',
              vocabularyId: 'v',
              term: 'Squat',
              sortOrder: 0,
            ),
            VocabularyItem(
              id: 'b',
              vocabularyId: 'v',
              term: 'Lunge',
              sortOrder: 1,
            ),
          ],
        ),
      ]);
      expect(Vocabularies.usage!.keys, [learning.keyOf('squat'), 0]);
    });

    test('the reset clears the use numbers with everything else (§5 #10)', () {
      Vocabularies.updateUsage(VocabularyLearning()..record('', 'squat', day));
      expect(Vocabularies.usage, isNotNull);

      Vocabularies.resetCache();
      expect(Vocabularies.usage, isNull);

      // The next publish starts from nothing learned, not from what the
      // facade held before the reset.
      Vocabularies.updateCache(service.vocabularies);
      expect(Vocabularies.usage, isNull);
    });
  });

  group('the service', () {
    test('opening reads what its database holds and publishes it', () async {
      final learning = VocabularyLearning()..record('dl', 'deadlift', day);
      await SettingsService.setVocabularyLearningOf(db, learning.encode());

      VocabularyService.reset();
      expect(VocabularyService.hasLearned.value, isFalse);
      await VocabularyService.forTesting(db);

      expect(Vocabularies.usage!.pickFor('dl'), 'deadlift');
      expect(Vocabularies.usage!.keys[1], learning.keyOf('deadlift'));
      expect(VocabularyService.hasLearned.value, isTrue);
    });

    test('a value that does not read opens as nothing learned', () async {
      await SettingsService.setVocabularyLearningOf(db, '{not json');

      VocabularyService.reset();
      await VocabularyService.forTesting(db);

      expect(Vocabularies.usage, isNull);
      expect(VocabularyService.hasLearned.value, isFalse);
    });

    test(
      'a pick republishes at once and is written over its database',
      () async {
        VocabularyService.recordPick('dl', candidateOf('Deadlift'));

        // Synchronous: the next keystroke already ranks by it.
        expect(Vocabularies.usage!.pickFor('dl'), 'deadlift');
        expect(VocabularyService.hasLearned.value, isTrue);

        await service.learningWritten;
        final row = await stored(db);
        expect(row.pickFor('dl'), 'deadlift');
        expect(row.keyOf('deadlift'), VocabularyLearning.dayOf(day));
      },
    );

    test(
      'a burst of picks stores the last state, one write at a time',
      () async {
        counter.reset();
        VocabularyService.recordPick('dl', candidateOf('Deadlift'));
        VocabularyService.recordPick('sq', candidateOf('Squat'));
        VocabularyService.recordPick('', candidateOf('Squat'));

        await service.learningWritten;

        final row = await stored(db);
        expect(row.pickFor('dl'), 'deadlift');
        expect(row.pickFor('sq'), 'squat');
        expect(
          row.keyOf('squat'),
          closeTo(VocabularyLearning.dayOf(day) + 30, 1e-9),
        );
        // The first write took the state of the first pick; the two picks
        // during it are one more write of the latest state, not two.
        expect([
          for (final c in counter.captured)
            if (writesLearning(c.sql, c.args)) c,
        ], hasLength(2));
      },
    );

    test('a pick during a write is written after it', () async {
      final hold = Completer<void>();
      counter.onStatement = (statement, args) =>
          writesLearning(statement, args) && !hold.isCompleted
          ? hold.future
          : null;

      VocabularyService.recordPick('dl', candidateOf('Deadlift'));
      await pumpEventQueue();
      VocabularyService.recordPick('sq', candidateOf('Squat'));
      hold.complete();
      await service.learningWritten;

      final row = await stored(db);
      expect(row.pickFor('dl'), 'deadlift');
      expect(row.pickFor('sq'), 'squat');
    });

    test('a write that fails is dropped, and the next pick writes the whole '
        'value', () async {
      var fail = true;
      counter.onStatement = (statement, args) {
        if (!writesLearning(statement, args) || !fail) return null;
        fail = false;
        return Future<void>.error(StateError('closed'));
      };

      VocabularyService.recordPick('dl', candidateOf('Deadlift'));
      await service.learningWritten;
      expect(await SettingsService.vocabularyLearningOf(db), isNull);
      expect(Vocabularies.usage!.pickFor('dl'), 'deadlift');

      VocabularyService.recordPick('sq', candidateOf('Squat'));
      await service.learningWritten;

      final row = await stored(db);
      expect(row.pickFor('dl'), 'deadlift');
      expect(row.pickFor('sq'), 'squat');
    });

    test('forgetting empties the facade and the row', () async {
      VocabularyService.recordPick('dl', candidateOf('Deadlift'));
      await service.learningWritten;

      await service.forgetLearning();

      expect(Vocabularies.usage, isNull);
      expect(VocabularyService.hasLearned.value, isFalse);
      expect(
        await db.userSettingsDao.getValue(SettingsKeys.vocabularyLearning),
        isNull,
      );
    });

    test('a reload after a pull leaves the learning alone', () async {
      VocabularyService.recordPick('dl', candidateOf('Deadlift'));
      await service.learningWritten;
      // An older value under the one held: a reload must not read it.
      await SettingsService.setVocabularyLearningOf(
        db,
        (VocabularyLearning()..record('sq', 'squat', day)).encode(),
      );

      await service.reload();

      expect(Vocabularies.usage!.pickFor('dl'), 'deadlift');
      expect(Vocabularies.usage!.pickFor('sq'), isNull);
    });

    test('reloadLearning reads the row again', () async {
      VocabularyService.recordPick('dl', candidateOf('Deadlift'));
      await service.learningWritten;
      await SettingsService.setVocabularyLearningOf(
        db,
        (VocabularyLearning()..record('sq', 'squat', day)).encode(),
      );

      await VocabularyService.reloadOpenLearning();

      expect(Vocabularies.usage!.pickFor('sq'), 'squat');
      expect(Vocabularies.usage!.pickFor('dl'), isNull);
    });

    test('no pick is taken while no instance is open', () async {
      final deadlift = candidateOf('Deadlift');
      VocabularyService.reset();

      VocabularyService.recordPick('dl', deadlift);
      await pumpEventQueue();

      expect(Vocabularies.usage, isNull);
      expect(await SettingsService.vocabularyLearningOf(db), isNull);
    });
  });

  group('a database switch', () {
    late AppDatabase other;

    setUp(() async {
      // Two open databases on purpose: the one switched from keeps
      // receiving the write it had in flight.
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      other = await openTestDatabase();
    });

    tearDown(() async {
      await other.close();
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = false;
    });

    test('the next database shows none of the first\'s use and receives '
        'none of its writes', () async {
      VocabularyService.recordPick('dl', candidateOf('Deadlift'));
      await service.learningWritten;

      // A pick whose write is still in flight when the switch comes.
      final hold = Completer<void>();
      counter.onStatement = (statement, args) =>
          writesLearning(statement, args) && !hold.isCompleted
          ? hold.future
          : null;
      VocabularyService.recordPick('sq', candidateOf('Squat'));
      await pumpEventQueue();

      VocabularyService.reset();
      final next = await VocabularyService.forTesting(other);
      await addList(next);

      expect(Vocabularies.usage, isNull);
      expect(VocabularyService.hasLearned.value, isFalse);

      hold.complete();
      await service.learningWritten;

      // The first database got its own pick, the second nothing of it.
      expect((await stored(db)).pickFor('sq'), 'squat');
      expect(await SettingsService.vocabularyLearningOf(other), isNull);
      expect(Vocabularies.usage, isNull);

      // A pick now is the second database's alone.
      VocabularyService.recordPick('bp', candidateOf('Bench Press'));
      await next.learningWritten;
      expect((await stored(other)).pickFor('bp'), 'bench press');
      expect((await stored(other)).pickFor('dl'), isNull);
      expect((await stored(db)).pickFor('bp'), isNull);
    });
  });
}
