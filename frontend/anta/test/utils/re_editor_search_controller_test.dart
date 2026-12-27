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
