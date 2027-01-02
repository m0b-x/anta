import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import 'package:anta/utils/re_editor_search_controller.dart';

/// Whole words ([CodeFindOption.wholeWord]): what counts as one, with a
/// pattern too, and that the matches and both replacements agree on it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<String> found(
    String pattern,
    String text, {
    bool wholeWord = true,
    bool regex = false,
    bool caseSensitive = false,
  }) => [
    for (final match in CodeFindOption(
      pattern: pattern,
      caseSensitive: caseSensitive,
      regex: regex,
      wholeWord: wholeWord,
    ).regExp!.allMatches(text))
      '${match.start}:${match[0]}',
  ];

  group('a word', () {
    for (final (what, pattern, text, hits)
        in const <(String, String, String, List<String>)>[
          ('stands alone', 'squat', 'squats squat, presquat', ['7:squat']),
          (
            'at both ends of a line',
            'row',
            'row\nrows row',
            ['0:row', '9:row'],
          ),
          ('has umlauts', 'Übung', 'Übungen Übung Vorübung', ['8:Übung']),
          ('has commas below', 'șold', 'șolduri: șold, reșold', ['9:șold']),
          ('is not cut before its accent', 'or', 'oră or', ['4:or']),
          ('is not cut after its accent', 'bung', 'Übung bung', ['6:bung']),
          (
            'goes on in a mark written apart',
            'so',
            's\u0326o so\u0326 so',
            ['8:so'],
          ),
          ('goes on in a digit', 'set', 'set1 set 2set', ['5:set']),
          ('goes on in an underscore', 'set', 'set_a set', ['6:set']),
          ('ends at a hyphen', 'up', 'push-up up/down', ['5:up', '8:up']),
          (
            'may be several',
            'back squat',
            'back squats back squat',
            ['12:back squat'],
          ),
          (
            'may end in a sign',
            '3x5.',
            '3x5.a 13x5. 3x5.',
            ['0:3x5.', '12:3x5.'],
          ),
          ('may end in a space', 'back ', 'back squat aback ', ['0:back ']),
          ('may begin with a space', ' squat', ' squats a squat', ['9: squat']),
          (
            'may begin with a sign',
            '#gym',
            '#gym a#gym #gyms',
            ['0:#gym', '6:#gym'],
          ),
          ('may be a sign alone', '#', 'a#b #', ['1:#', '4:#']),
        ]) {
      test(what, () => expect(found(pattern, text), hits));
    }

    test('is matched whole by a pattern, its alternatives too', () {
      expect(found(r's.uat', 'squats squat', regex: true), ['7:squat']);
      expect(found(r'\d+', '3x8 12', regex: true), ['4:12']);
      expect(found(r'set|row', 'sets rows set row', regex: true), [
        '10:set',
        '14:row',
      ]);
      expect(found(r'(\w)\1', 'aab aa', regex: true), ['4:aa']);
    });

    test('leaves a pattern that is wrong wrong', () {
      for (final pattern in const ['a)(b', 'a(', '[']) {
        for (final wholeWord in const [false, true]) {
          expect(
            CodeFindOption(
              pattern: pattern,
              caseSensitive: false,
              regex: true,
              wholeWord: wholeWord,
            ).regExp,
            isNull,
            reason: '$pattern, $wholeWord',
          );
        }
      }
    });

    test('goes by the case where that is asked for', () {
      expect(found('squat', 'Squat squat', caseSensitive: true), ['6:squat']);
    });
  });

  test('off, a search is the one it was', () {
    const plain = CodeFindOption(
      pattern: 'a.b',
      caseSensitive: false,
      regex: false,
    );
    expect(plain.wholeWord, isFalse);
    expect(plain.regExp!.pattern, r'a\.b');
    expect(plain.copyWith(regex: true).regExp!.pattern, 'a.b');
    expect(plain, plain.copyWith(wholeWord: false));
    expect(plain, isNot(plain.copyWith(wholeWord: true)));
    expect(plain.hashCode, isNot(plain.copyWith(wholeWord: true).hashCode));
  });

  group('the search of a note', () {
    late CodeLineEditingController edit;
    late CodeFindController find;
    late ReEditorSearchController search;

    void open(String text, String query) {
      edit = CodeLineEditingController.fromText(text);
      find = CodeFindController(edit);
      search = ReEditorSearchController()
        ..initialize(edit)
        ..setFindController(find)
        ..openSearch()
        ..search(query);
      addTearDown(() {
        search.dispose();
        find.dispose();
        edit.dispose();
      });
    }

    Future<void> answered(ValueGetter<bool> isIn) async {
      for (var i = 0; i < 400 && !isIn(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(isIn(), isTrue);
    }

    bool settled() =>
        !find.value!.searching &&
        !(find.value!.result?.dirty ?? false) &&
        (find.value!.result == null ||
            edit.codeLines.equals(find.value!.result!.codeLines));

    const text = 'squat\nsquats, squat\nUnsquat squat';

    test('counts, lists and replaces the same words, the query as it was '
        'typed', () async {
      open(text, 'squat');
      await answered(settled);
      expect(search.matchCount, 5);

      search.toggleWholeWord();
      await answered(settled);
      expect(search.matchCount, 3);
      expect(search.query, 'squat');
      expect(find.findInputController.text, 'squat');
      expect(search.matches.map((match) => match.start), [0, 14, 28]);
      expect(
        [for (var i = 0; i < 3; i++) search.previewAt(i)!.highlightStart],
        [0, 8, 8],
      );

      search
        ..updateReplacement('press')
        ..replaceCurrent();
      await answered(() => settled() && search.matchCount == 2);
      expect(edit.text, 'press\nsquats, squat\nUnsquat squat');
      search.replaceAll();
      expect(edit.text, 'press\nsquats, press\nUnsquat press');

      edit.undo();
      expect(edit.text, 'press\nsquats, squat\nUnsquat squat');
    });

    test('has whole words with a pattern too', () async {
      open(text, r's.uat');
      search
        ..toggleRegex()
        ..toggleWholeWord();
      await answered(settled);
      expect(search.matchCount, 3);
      search.toggleWholeWord();
      await answered(settled);
      expect(search.matchCount, 5);
    });

    test(
      'has them again in the next search, where the switch stays on',
      () async {
        open(text, 'squat');
        search
          ..toggleWholeWord()
          ..closeSearch()
          ..openSearch()
          ..search('squat');
        expect(search.wholeWord, isTrue);
        await answered(settled);
        expect(search.matchCount, 3);
      },
    );
  });
}
