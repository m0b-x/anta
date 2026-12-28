import 'package:anta/utils/re_editor_search_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

/// Builds a find controller holding a ready-made result, so the tests exercise
/// navigation without waiting on the background search isolate.
({CodeFindController find, CodeLineEditingController edit}) _editorWith(
  String text,
  String pattern,
) {
  final edit = CodeLineEditingController.fromText(text);
  final find = CodeFindController(edit);
  final lines = text.split('\n');
  final matches = <CodeLineSelection>[];
  for (var i = 0; i < lines.length; i++) {
    var from = 0;
    while (true) {
      final at = lines[i].indexOf(pattern, from);
      if (at == -1) break;
      matches.add(
        CodeLineSelection(
          baseIndex: i,
          baseOffset: at,
          extentIndex: i,
          extentOffset: at + pattern.length,
        ),
      );
      from = at + pattern.length;
    }
  }
  find.value = CodeFindValue(
    option: CodeFindOption(
      pattern: pattern,
      caseSensitive: false,
      regex: false,
    ),
    replaceMode: false,
    result: CodeFindResult(
      index: 0,
      matches: matches,
      option: CodeFindOption(
        pattern: pattern,
        caseSensitive: false,
        regex: false,
      ),
      codeLines: edit.codeLines,
      dirty: false,
    ),
  );
  return (find: find, edit: edit);
}

ReEditorSearchController _previewController(String content, String query) {
  final controller = ReEditorSearchController();
  controller.openSearch();
  controller.updateContent(content);
  controller.searchImmediate(query);
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('goToMatch', () {
    test('jumps straight to the target index in editor mode', () {
      final text = List.generate(60, (i) => 'line $i squat').join('\n');
      final editor = _editorWith(text, 'squat');
      final controller = ReEditorSearchController()
        ..initialize(editor.edit)
        ..setFindController(editor.find);

      expect(controller.matchCount, 60);

      var notifications = 0;
      controller.addListener(() => notifications++);
      controller.goToMatch(25);

      expect(controller.currentMatchIndex, 25);
      // The old implementation stepped nextMatch() 25 times, and each step
      // pushed a new value through the find controller.
      expect(notifications, 1);
    });

    test('clamps out-of-range indices instead of moving', () {
      final editor = _editorWith('a squat\nanother squat', 'squat');
      final controller = ReEditorSearchController()
        ..initialize(editor.edit)
        ..setFindController(editor.find);

      controller.goToMatch(99);
      expect(controller.currentMatchIndex, 1);

      controller.goToMatch(-5);
      expect(controller.currentMatchIndex, 0);
    });

    /// B10: re-targeting the match the result already points at re-centres
    /// the editor on it (a "go to match" is a navigation request even when
    /// the index does not move) but must not push a new value — no listener
    /// has anything to react to. Only the second half is observable here:
    /// the scroll runs through the render object, which needs a mounted
    /// editor this pure-Dart harness has no reason to build.
    test('re-targeting the current match does not push a new value', () {
      final editor = _editorWith('a squat\nanother squat', 'squat');
      final controller = ReEditorSearchController()
        ..initialize(editor.edit)
        ..setFindController(editor.find);

      controller.goToMatch(1);
      expect(controller.currentMatchIndex, 1);

      var notifications = 0;
      controller.addListener(() => notifications++);
      controller.goToMatch(1);

      expect(controller.currentMatchIndex, 1);
      expect(notifications, 0);
    });

    test('moves the index in preview mode', () {
      final controller = _previewController('one\ntwo hit\nthree hit', 'hit');
      expect(controller.matchCount, 2);

      controller.goToMatch(1);
      expect(controller.currentMatchIndex, 1);
    });
  });

  group('preview-mode search', () {
    test('counts each match line with a running count', () {
      final controller = _previewController('hit\n\none hit\nx\nhit', 'hit');

      expect(controller.matches.map((m) => m.lineNumber), [0, 2, 4]);
    });

    test('a hit ending on the last code unit stays within bounds', () {
      // `İ` is the character a web engine lower-cases to two units; on the
      // VM the lowered text keeps its length, so the bound keeps this hit.
      final content = '${'İ' * 10}\nab';

      final controller = _previewController(content, 'ab');

      expect(controller.matches, hasLength(1));
      expect(controller.matches.single.start, content.length - 2);
      expect(controller.matches.single.end, content.length);
      expect(controller.matches.single.lineNumber, 1);
    });
  });

  group('previewAt', () {
    test('reports the line and highlight range in editor mode', () {
      final editor = _editorWith('alpha\nbeta squat set\ngamma', 'squat');
      final controller = ReEditorSearchController()
        ..initialize(editor.edit)
        ..setFindController(editor.find);

      final preview = controller.previewAt(0)!;
      expect(preview.lineNumber, 1);
      expect(preview.snippet, 'beta squat set');
      expect(
        preview.snippet.substring(preview.highlightStart, preview.highlightEnd),
        'squat',
      );
      expect(preview.trimmedStart, isFalse);
      expect(preview.trimmedEnd, isFalse);
    });

    test('reports each match on a shared line separately', () {
      final controller = _previewController('hit and hit again', 'hit');

      final first = controller.previewAt(0)!;
      final second = controller.previewAt(1)!;
      expect(first.lineNumber, 0);
      expect(second.lineNumber, 0);
      expect(first.highlightStart, 0);
      expect(second.highlightStart, 8);
      expect(first.snippet, second.snippet);
    });

    test('windows long lines around the match', () {
      final filler = 'x' * 300;
      final controller = _previewController('$filler needle $filler', 'needle');

      final preview = controller.previewAt(0)!;
      expect(preview.snippet.length, lessThanOrEqualTo(140));
      expect(preview.trimmedStart, isTrue);
      expect(preview.trimmedEnd, isTrue);
      expect(
        preview.snippet.substring(preview.highlightStart, preview.highlightEnd),
        'needle',
      );
    });

    test('keeps the window in range for a match at the line start', () {
      final controller = _previewController('needle${'y' * 300}', 'needle');

      final preview = controller.previewAt(0)!;
      expect(preview.trimmedStart, isFalse);
      expect(preview.trimmedEnd, isTrue);
      expect(preview.highlightStart, 0);
      expect(preview.highlightEnd, 6);
    });

    test('keeps the window in range for a match at the line end', () {
      final controller = _previewController('${'y' * 300}needle', 'needle');

      final preview = controller.previewAt(0)!;
      expect(preview.trimmedStart, isTrue);
      expect(preview.trimmedEnd, isFalse);
      expect(
        preview.snippet.substring(preview.highlightStart, preview.highlightEnd),
        'needle',
      );
    });

    test('returns null outside the match range', () {
      final controller = _previewController('one hit', 'hit');
      expect(controller.previewAt(1), isNull);
      expect(controller.previewAt(-1), isNull);
    });
  });

  testWidgets('a session of the host\'s own goes on in an editor that is '
      'mounted anew, options and all', (tester) async {
    final edit = CodeLineEditingController.fromText('squat\nSquat');
    var ended = 0;
    final controller = ReEditorSearchController(onSessionEnded: () => ended++)
      ..initialize(edit)
      ..setFindController(CodeFindController(edit))
      ..open(readsSelection: false)
      ..search('Squat')
      ..toggleCaseSensitive();
    final anew = CodeFindController(edit);
    controller.setFindController(anew);
    // In the app a build hands it over, and its frame is on its way.
    tester.binding.scheduleFrame();
    await tester.pump();
    expect(ended, 0);
    expect(controller.isSearching, isTrue);
    expect(anew.value!.option.pattern, 'Squat');
    expect(anew.value!.option.caseSensitive, isTrue);
    expect(anew.value!.searching, isTrue);

    // And ends where the text ends it.
    anew.close();
    expect(ended, 1);
    expect(controller.isSearching, isFalse);
    expect(controller.canStep, isTrue);
    controller.open(readsSelection: true);
    expect(controller.query, 'Squat');
    expect(controller.caseSensitive, isTrue);
  });

  test('the last hundred replacements are taken back, and no more', () async {
    final edit = CodeLineEditingController.fromText('squat');
    final find = CodeFindController(edit);
    final controller = ReEditorSearchController(onSessionEnded: () {})
      ..initialize(edit)
      ..setFindController(find)
      ..open(readsSelection: false)
      ..search('squat')
      ..updateReplacement('squat.');
    addTearDown(() {
      controller.dispose();
      find.dispose();
      edit.dispose();
    });
    for (var i = 0; i < 101; i++) {
      while (!find.isUpToDate) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(controller.replaceAll(), isA<ReplaceSuccessState>());
    }
    expect(edit.text, 'squat${'.' * 101}');
    var taken = 0;
    while (controller.canUndoReplacement) {
      controller.undoReplacement();
      taken++;
    }
    expect(taken, 100);
    expect(edit.text, 'squat.');
  });

  group('over what the search finds', () {
    late CodeLineEditingController edit;
    late CodeFindController find;
    late ReEditorSearchController search;

    /// Lends the isolate time until it has answered over the text as it is.
    Future<void> found() async {
      find.showSearching();
      while (find.value!.searching) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
    }

    Future<void> begin(
      String text,
      String query, {
      bool isMac = true,
      bool regex = false,
    }) async {
      edit = CodeLineEditingController.fromText(text);
      find = CodeFindController(edit);
      search = ReEditorSearchController(onSessionEnded: isMac ? () {} : null)
        ..initialize(edit)
        ..setFindController(find);
      addTearDown(() {
        search.dispose();
        find.dispose();
        edit.dispose();
      });
      isMac ? search.open(readsSelection: false) : search.openSearch();
      search.search(query);
      if (regex) search.toggleRegex();
      await found();
      if (isMac) search.step(forward: true, fromSelection: true);
    }

    Future<int> replaceWith(String replacement, {bool all = false}) async {
      search.updateReplacement(replacement);
      final result = all ? search.replaceAll() : search.replaceCurrent();
      await found();
      return (result as ReplaceSuccessState).replacementCount;
    }

    /// Types at the start of the text and takes it back there.
    void typeAndTakeBack() {
      edit.replaceSelection(
        'typed ',
        const CodeLineSelection.collapsed(index: 0, offset: 0),
      );
      edit.undo();
    }

    test('a redo brings back the replacement, and never what was typed in its '
        'stead', () async {
      await begin('kg 1 kg 2', 'kg');
      await replaceWith('lb');
      search.undoReplacement();
      expect(edit.text, 'kg 1 kg 2');
      expect(search.canRedoReplacement, isTrue);

      typeAndTakeBack();
      expect(edit.text, 'kg 1 kg 2');
      expect(edit.canRedo, isTrue);
      expect(search.canRedoReplacement, isFalse);
      search.redoReplacement();
      expect(edit.text, 'kg 1 kg 2');
    });

    test('one the text itself took back leaves the ones before and after it to '
        'the bar', () async {
      await begin('kg 1 kg 2', 'kg');
      await replaceWith('lb');
      await replaceWith('lb');
      expect(edit.text, 'lb 1 lb 2');

      edit.undo();
      expect(edit.text, 'lb 1 kg 2');
      expect(search.canRedoReplacement, isTrue);
      search.undoReplacement();
      expect(edit.text, 'kg 1 kg 2');
      expect(search.canUndoReplacement, isFalse);
      search
        ..redoReplacement()
        ..redoReplacement();
      expect(edit.text, 'lb 1 lb 2');
      expect(search.canRedoReplacement, isFalse);
      typeAndTakeBack();
      expect(search.canUndoReplacement, isTrue);
    });

    for (final isMac in [true, false]) {
      final where = isMac ? 'on the Mac' : 'on the phone';

      test(
        'a match that reads as its replacement does is not counted, $where',
        () async {
          await begin('kg 1 kg 2', 'kg', isMac: isMac);
          expect(await replaceWith('lb'), 1);
          expect(edit.text, 'lb 1 kg 2');
          expect(await replaceWith('kg'), 0);
          expect(await replaceWith('kg', all: true), 0);
          expect(edit.text, 'lb 1 kg 2');
          expect(search.lastReplacementCount, 0);

          // Nor does it stand in the way of the one before.
          expect(search.canUndoReplacement, isMac);
          search.undoReplacement();
          expect(edit.text, isMac ? 'kg 1 kg 2' : 'lb 1 kg 2');
        },
      );

      for (final (text, query, by, count, after) in const [
        ('KG kg KG', 'kg', 'kg', 2, 'kg kg kg'),
        ('a\nb a\nB', r'a\nb', 'a\nb', 1, 'a\nb a\nb'),
      ]) {
        test(
          'of all of $query those alone count that change, $where',
          () async {
            await begin(text, query, isMac: isMac, regex: query != 'kg');
            expect(await replaceWith(by, all: true), count);
            expect(edit.text, after);
          },
        );
      }

      test('nothing is replaced while a search is out, $where', () async {
        await begin('kg 1 kg 2', 'kg', isMac: isMac);
        for (final replace in [search.replaceCurrent, search.replaceAll]) {
          edit.replaceSelection(
            '!',
            CodeLineSelection.collapsed(index: 0, offset: edit.text.length),
          );
          final text = edit.text;
          expect(search.isSearchPending, isFalse);
          search.updateReplacement('lb');
          expect(replace(), isA<ReplaceFailureState>());
          expect(edit.text, text);
          // The phone's bar goes on looking as it did.
          expect(search.isSearchPending, isMac);
          await found();
          expect(search.isSearchPending, isFalse);
        }
      });
    }

    test(
      'a match picked while a search is out is the one that is shown',
      () async {
        await begin('kg 1 kg 2 kg 3 kg 4', 'kg');
        edit.replaceSelection(
          '!',
          const CodeLineSelection.collapsed(index: 0, offset: 0),
        );
        var isShown = false;
        search.showMatchAt(2, onShown: () => isShown = true);
        expect(isShown, isFalse);
        await found();
        expect(isShown, isTrue);
        expect(search.currentMatchIndex, 2);
        expect(edit.selection.startOffset, '!kg 1 kg 2 '.length);
      },
    );

    test('a pattern that looks past the line of its match is still what was '
        'looked for', () async {
      const pattern = r'kg(?=[^\n]*\nkg)';
      await begin('one\nkg two\nkg three', pattern, regex: true);
      expect(search.matchCount, 1);
      expect(edit.selectedText, 'kg');
      search
        ..closeSearch()
        ..open(readsSelection: true);
      expect(search.query, pattern);
      expect(search.useRegex, isTrue);

      // Not once what follows is another.
      search.closeSearch();
      final match = edit.selection;
      edit.replaceSelection(
        'lb',
        const CodeLineSelection(
          baseIndex: 2,
          baseOffset: 0,
          extentIndex: 2,
          extentOffset: 2,
        ),
      );
      edit.selection = match;
      search.open(readsSelection: true);
      expect(search.query, 'kg');
      expect(search.useRegex, isFalse);
    });
  });

  test('matches are converted once per find result', () {
    final text = List.generate(200, (i) => 'row $i squat').join('\n');
    final editor = _editorWith(text, 'squat');
    final controller = ReEditorSearchController()
      ..initialize(editor.edit)
      ..setFindController(editor.find);

    final first = controller.matches;
    expect(identical(controller.matches, first), isTrue);

    // Offsets stay correct across the document, not just on the first line.
    expect(first.first.start, text.indexOf('squat'));
    expect(first.last.start, text.lastIndexOf('squat'));
  });
}
