import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/config/default_markdown_shortcuts.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/controllers/note_chart_door.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/checkbox_toggle_info.dart';
import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/models/generator_config.dart';
import 'package:anta/models/markdown_bar_profile.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/auto_save_service.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/folder_name_index.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/move_history_service.dart';
import 'package:anta/services/move_history_store.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/recent_destinations_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/sync/open_note_registry.dart';
import 'package:anta/widgets/app_menu_model.dart';
import 'package:anta/widgets/generator_sheet.dart';
import 'package:anta/widgets/label_swatch_strip.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/markdown_preview_bloc_view.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';
import 'package:anta/widgets/note_overflow_menu.dart';
import 'package:anta/widgets/note_search_bar.dart';
import 'package:anta/widgets/overlay_snackbar.dart';
import 'package:anta/widgets/unified_app_bars.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/fake_share_service.dart';
import 'support/seated_editor_harness.dart';
import 'support/shell_harness.dart';

const Set<AppCommandId> _edits = {
  AppCommandId.undo,
  AppCommandId.redo,
  AppCommandId.cut,
  AppCommandId.copy,
  AppCommandId.paste,
  AppCommandId.selectAll,
};

const Set<AppCommandId> _writes = {
  AppCommandId.save,
  AppCommandId.bold,
  AppCommandId.italic,
  AppCommandId.checkbox,
  AppCommandId.bulletedList,
  AppCommandId.numberedList,
  AppCommandId.yourShortcuts,
};

const Set<AppCommandId> _others = {
  ..._writes,
  AppCommandId.previewNote,
  AppCommandId.sendCopy,
};

/// Where the keys are while the menus are read.
enum _Keys { text, findBar, list }

/// For a folder picker nothing is looked for in.
class _NoNames extends Fake implements FolderNameIndex {}

/// Opens a dialog where the real one leads to the note's chart.
class _ChartDoor extends Fake implements NoteChartDoor {
  @override
  Future<void> open(
    BuildContext context, {
    required String noteId,
    required String title,
  }) => showDialog(context: context, builder: (_) => const SizedBox());
}

/// The menu bar on the open note: when each of its lines is on, and that the
/// line, its key and the bar's button do one thing.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SeatedEditorHarness app;
  const settle = SeatedEditorHarness.settle;
  final commands = AppCommands.instance;

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
    app = await SeatedEditorHarness.open();
  });
  tearDownAll(() => app.close());

  setUp(
    () => app.begin(
      notes: {'a': 'one two\nthree\nfour', 'b': 'beta', 'empty': ''},
    ),
  );

  void testNote(String name, WidgetTesterCallback body) =>
      testWidgets(name, (tester) async {
        try {
          await body(tester);
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });

  CustomMarkdownShortcut own(
    String id,
    String label, {
    String before = '(',
    String after = ')',
    bool isVisible = true,
  }) => CustomMarkdownShortcut(
    id: id,
    label: label,
    iconCodePoint: Icons.star.codePoint,
    iconFontFamily: 'MaterialIcons',
    beforeText: before,
    afterText: after,
    isVisible: isVisible,
  );

  Future<void> tell(WidgetTester tester, MarkdownBarEvent event) async {
    app.bars.add(event);
    await settle(tester);
  }

  /// Mounts the shell with [shortcuts] on the one bar there is: the shipped
  /// ones and one of the person's own, unless a case says otherwise.
  Future<void> mount(
    WidgetTester tester, {
    List<CustomMarkdownShortcut>? shortcuts,
  }) async {
    await app.pump(tester, surface: const Size(1402, 800));
    await tell(tester, const LoadMarkdownBar());
    await tell(
      tester,
      UpdateShortcuts(
        profileId: MarkdownBarProfile.defaultProfileId,
        shortcuts:
            shortcuts ??
            [...DefaultMarkdownShortcuts.shortcuts, own('mine', 'Mine')],
      ),
    );
  }

  Future<void> allowPreview(WidgetTester tester) async {
    await tester.runAsync(
      () async =>
          (await SettingsService.getInstance()).setPreviewModeEnabled(true),
    );
    addTearDown(
      () async =>
          (await SettingsService.getInstance()).setPreviewModeEnabled(false),
    );
  }

  Future<Editor> openPartners(WidgetTester tester) async {
    OptimizedNoteEditorPage.shareService = () async => FakeShareService(
      availability: const ShareReady(
        ShareAudience(id: 'pair', displayName: 'Partner', members: []),
      ),
    );
    addTearDown(
      () => OptimizedNoteEditorPage.shareService = ShareService.getInstance,
    );
    final note = await app.shelf.getNoteMetadata('a');
    return app.openNote(
      tester,
      id: 'a',
      row: note!.copyWith(fromPartner: true),
    );
  }

  // The text stands behind the preview as well.
  CodeLineEditingController textOf(Editor editor) =>
      (find
                  .descendant(
                    of: find.byElementPredicate(
                      (element) => identical(element, editor.page),
                    ),
                    matching: find.byType(
                      ModernEditorWrapper,
                      skipOffstage: false,
                    ),
                    skipOffstage: false,
                  )
                  .evaluate()
                  .single
                  .widget
              as ModernEditorWrapper)
          .controller;

  bool isOn(AppCommandId id) =>
      commands.bindingOf(id)?.read().isEnabled ?? false;
  Set<AppCommandId> onOf(Set<AppCommandId> ids) => ids.where(isOn).toSet();
  bool isChecked(AppCommandId id) =>
      commands.bindingOf(id)?.read().isChecked ?? false;

  /// The page's own answer, wherever the keys are.
  Future<void> run(WidgetTester tester, AppCommandId id) async {
    commands.invoke(id);
    await tester.pump();
    await settle(tester);
  }

  List<AppCommandChild> ownLines() =>
      commands.bindingOf(AppCommandId.yourShortcuts)!.read().children;

  const command = LogicalKeyboardKey.metaLeft;
  const shift = LogicalKeyboardKey.shiftLeft;

  /// Whether the app took the key, which else goes to the menu bar.
  Future<bool> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    List<LogicalKeyboardKey> held = const [command],
  }) async {
    for (final modifier in held) {
      await tester.sendKeyDownEvent(modifier, platform: 'macos');
    }
    final isTaken = await tester.sendKeyEvent(key, platform: 'macos');
    for (final modifier in held.reversed) {
      await tester.sendKeyUpEvent(modifier, platform: 'macos');
    }
    await tester.pump();
    await settle(tester);
    return isTaken;
  }

  Future<void> giveKeys(WidgetTester tester, Editor editor, _Keys to) async {
    switch (to) {
      case _Keys.text:
        editor.focusNode.requestFocus();
      case _Keys.findBar:
        await editor.openFind(tester);
      case _Keys.list:
        FocusScope.of(tester.element(find.text('page list'))).requestFocus();
    }
    await tester.pump();
    await settle(tester);
  }

  CodeLineSelection caret(int line, int offset) =>
      CodeLineSelection.collapsed(index: line, offset: offset);
  CodeLineSelection words(int line, int start, int end) => CodeLineSelection(
    baseIndex: line,
    baseOffset: start,
    extentIndex: line,
    extentOffset: end,
  );

  /// How often the menu bar is told to read the commands again.
  int Function() tellings() {
    var told = 0;
    void count() => told++;
    commands.addListener(count);
    addTearDown(() => commands.removeListener(count));
    return () {
      final since = told;
      told = 0;
      return since;
    };
  }

  /// What is copied and pasted, in a clipboard of the case's own.
  List<String> clipboard(WidgetTester tester, {String holds = ''}) {
    final copied = <String>[];
    var now = holds;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          now = (call.arguments as Map)['text'] as String;
          copied.add(now);
        }
        return switch (call.method) {
          'Clipboard.getData' => {'text': now},
          'Clipboard.hasStrings' => {'value': now.isNotEmpty},
          _ => null,
        };
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    return copied;
  }

  group('a line is on', () {
    for (final keys in _Keys.values) {
      final isInText = keys == _Keys.text;

      /// Edit's six are the field's own in the find bar. None acts on the
      /// note from anywhere but its text.
      Future<void> expectEdits(
        WidgetTester tester,
        Editor editor,
        Set<AppCommandId> inText,
      ) async {
        if (keys != _Keys.findBar) {
          expect(onOf(_edits), isInText ? inText : isEmpty);
        }
        if (isInText) return;
        final text = editor.text;
        final selection = textOf(editor).selection;
        for (final id in _edits) {
          await run(tester, id);
        }
        expect(editor.text, text);
        expect(textOf(editor).selection, selection);
      }

      testNote('on a note of one\'s own, keys in ${keys.name}', (tester) async {
        await allowPreview(tester);
        await mount(tester);
        final editor = await app.openNote(tester, id: 'a');
        await editor.type(tester, '!');
        await giveKeys(tester, editor, keys);

        expect(onOf(_others), _others);
        expect(isChecked(AppCommandId.previewNote), isFalse);
        await expectEdits(
          tester,
          editor,
          _edits.difference({AppCommandId.redo}),
        );
      });

      testNote('on a partner\'s note, keys in ${keys.name}', (tester) async {
        await allowPreview(tester);
        await mount(tester);
        final editor = await openPartners(tester);
        await giveKeys(tester, editor, keys);

        expect(onOf(_others), {AppCommandId.previewNote});
        await expectEdits(tester, editor, const {
          AppCommandId.copy,
          AppCommandId.selectAll,
        });
      });

      testNote('on a previewed note, keys in ${keys.name}', (tester) async {
        await allowPreview(tester);
        await mount(tester);
        final editor = await app.openNote(tester, id: 'a');
        await editor.type(tester, '!');
        await run(tester, AppCommandId.previewNote);
        expect(editor.isTextShown, isFalse);
        await giveKeys(tester, editor, keys);

        expect(onOf(_others), {
          AppCommandId.previewNote,
          AppCommandId.sendCopy,
          AppCommandId.save,
        });
        expect(isChecked(AppCommandId.previewNote), isTrue);
        // The preview is a text to copy from and answers for itself.
        if (keys == _Keys.text) {
          expect(
            onOf(const {
              AppCommandId.undo,
              AppCommandId.redo,
              AppCommandId.cut,
              AppCommandId.paste,
            }),
            isEmpty,
          );
        }
        if (keys == _Keys.list) {
          await expectEdits(tester, editor, const {});
        }
        expect(editor.text, 'one two\nthree\nfour!');

        await run(tester, AppCommandId.previewNote);
        expect(editor.isTextShown, isTrue);
        expect(isChecked(AppCommandId.previewNote), isFalse);
        expect(onOf(_writes), _writes);
      });
    }

    testNote('on no note, and on none that is loading or could not be loaded', (
      tester,
    ) async {
      await allowPreview(tester);
      await mount(tester);
      expect(onOf({..._others, ..._edits}), isEmpty);

      final gate = app.shelf.loadGate = Completer<void>();
      final editor = await app.openNote(tester, id: 'a', loaded: false);
      await settle(tester);
      expect(onOf({..._others, ..._edits}), isEmpty);
      final read = tellings();
      gate.complete();
      app.shelf.loadGate = null;
      await SeatedEditorHarness.settleUntil(tester, () => editor.isReady);
      await settle(tester);
      expect(onOf(_others), _others);
      expect(read(), greaterThan(0));

      app.shelf.failsReads = true;
      final unread = await app.openNote(
        tester,
        id: 'b',
        row: app.shelf.storedMetadata('b'),
        loaded: false,
      );
      await settle(tester);
      expect(unread.isReady, isFalse);
      expect(onOf({..._others, ..._edits}), isEmpty);
    });

    testNote('for Preview Note only where the setting has a preview', (
      tester,
    ) async {
      await mount(tester);
      await app.openNote(tester, id: 'a');
      expect(isOn(AppCommandId.previewNote), isFalse);
      expect(isChecked(AppCommandId.previewNote), isFalse);
    });

    testNote('for Send a Copy once a new note has a word to be stored by, and '
        'the menu bar is told', (tester) async {
      await mount(tester);
      final editor = await app.openNote(tester, id: null);
      expect(isOn(AppCommandId.sendCopy), isFalse);
      expect(isOn(AppCommandId.save), isTrue);
      final read = tellings();
      await editor.type(tester, 'w');
      await settle(tester);
      expect(isOn(AppCommandId.sendCopy), isTrue);
      expect(read(), greaterThan(0));
    });

    testNote('for Send a Copy not once that word is taken back again, whether '
        'the note could be created meanwhile or not', (tester) async {
      await mount(tester);
      for (final fails in const [true, false]) {
        final editor = await app.openNote(tester, id: null);
        final creating = app.shelf.createGate = Completer<void>();
        app.shelf.failsCreates = fails;
        await editor.type(tester, 'w');
        await settle(tester);
        final read = tellings();
        await editor.replaceAll(tester, '');
        await settle(tester);
        expect(isOn(AppCommandId.sendCopy), isFalse);
        expect(read(), greaterThan(0));

        app.shelf.createGate = null;
        creating.complete();
        await settle(tester);
        expect(isOn(AppCommandId.sendCopy), !fails, reason: 'fails: $fails');
        expect(read(), fails ? 0 : greaterThan(0));
        app.shelf.failsCreates = false;
        await app.openNote(tester, id: 'b');
      }
    });

    testNote('for neither Save nor Send a Copy while another database is open '
        'than the note\'s, and the menu bar is told', (tester) async {
      const stores = {AppCommandId.save, AppCommandId.sendCopy};
      await mount(tester);
      await app.switchTo(tester, 'mine');
      final editor = await app.openNote(tester, id: 'a');
      await editor.type(tester, '!');
      expect(onOf(stores), stores);

      final read = tellings();
      await app.switchTo(tester, 'other');
      expect(onOf(stores), isEmpty);
      expect(read(), greaterThan(0));
      expect(isOn(AppCommandId.bold), isTrue);

      await app.switchTo(tester, 'mine');
      expect(onOf(stores), stores);
      expect(read(), greaterThan(0));
      expect(app.shelf.bodyOf('a'), 'one two\nthree\nfour!');
    });

    testNote('for Undo and Redo as they have something, and the menu bar is '
        'told as that turns', (tester) async {
      await mount(tester);
      final editor = await app.openNote(tester, id: 'a');
      await giveKeys(tester, editor, _Keys.text);
      Set<AppCommandId> history() =>
          onOf(const {AppCommandId.undo, AppCommandId.redo});
      expect(history(), isEmpty);

      final read = tellings();
      await editor.type(tester, '!');
      expect(history(), {AppCommandId.undo});
      expect(read(), greaterThan(0));
      await run(tester, AppCommandId.undo);
      expect(editor.text, 'one two\nthree\nfour');
      expect(history(), {AppCommandId.redo});
      expect(read(), greaterThan(0));
      await run(tester, AppCommandId.redo);
      expect(editor.text, 'one two\nthree\nfour!');
      expect(history(), {AppCommandId.undo});
      expect(read(), greaterThan(0));
    });

    testNote('for the note that is shown, of two one after the other', (
      tester,
    ) async {
      await mount(tester);
      final first = await app.openNote(tester, id: 'a');
      final second = await app.openNote(tester, id: 'b');
      expect(onOf(_writes), _writes);
      await run(tester, AppCommandId.checkbox);
      expect(second.text, '- [ ] beta');
      expect(app.shelf.bodyOf('a'), 'one two\nthree\nfour');
      expect(first.isMounted, isFalse);
    });
  });

  group('Edit', () {
    /// Each of the six by its key and by its line, on the same text.
    for (final (id, key, held) in const [
      (AppCommandId.undo, LogicalKeyboardKey.keyZ, [command]),
      (AppCommandId.cut, LogicalKeyboardKey.keyX, [command]),
      (AppCommandId.copy, LogicalKeyboardKey.keyC, [command]),
      (AppCommandId.paste, LogicalKeyboardKey.keyV, [command]),
      (AppCommandId.selectAll, LogicalKeyboardKey.keyA, [command]),
    ]) {
      for (final selection in [caret(1, 2), words(0, 4, 7)]) {
        testNote('${id.name} does what its key does, '
            '${selection.isCollapsed ? 'at a caret' : 'on a word'}', (
          tester,
        ) async {
          final results = <(String, CodeLineSelection, List<String>)>[];
          await mount(tester);
          for (final byKey in const [true, false]) {
            final copied = clipboard(tester, holds: 'pasted');
            app.shelf.put('a', 'one two\nthree\nfour', title: 'Title of a');
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, '!');
            await giveKeys(tester, editor, _Keys.text);
            textOf(editor).selection = selection;
            await settle(tester);
            if (byKey) {
              expect(await press(tester, key, held: held), isTrue);
            } else {
              await run(tester, id);
            }
            results.add((editor.text, textOf(editor).selection, copied));
            await app.openNote(tester, id: 'b');
          }
          expect(results.last.$1, results.first.$1);
          expect(results.last.$2, results.first.$2);
          expect(results.last.$3, results.first.$3);
        });
      }
    }
  });

  group('Save', () {
    testNote('writes at once what is unsaved, by the line, and its key gets '
        'through to it from the text and the find bar', (tester) async {
      await mount(tester);
      final editor = await app.openNote(tester, id: 'a');
      for (final keys in const [_Keys.text, _Keys.findBar]) {
        await giveKeys(tester, editor, keys);
        expect(await press(tester, LogicalKeyboardKey.keyS), isFalse);
      }
      await giveKeys(tester, editor, _Keys.text);
      await run(tester, AppCommandId.save);
      expect(app.shelf.writes, isEmpty);

      await editor.type(tester, '!');
      expect(editor.saveStatus, SaveStatus.unsaved);
      await run(tester, AppCommandId.save);
      expect(app.shelf.writes, ['one two\nthree\nfour!']);
      expect(editor.saveStatus, SaveStatus.saved);
    });

    testNote('is on for a new note without a word in it, and creates none', (
      tester,
    ) async {
      await mount(tester);
      await app.openNote(tester, id: null);
      expect(isOn(AppCommandId.save), isTrue);
      await run(tester, AppCommandId.save);
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.created, isEmpty);
      expect(app.shelf.writes, isEmpty);
    });

    testNote('creates a new note that could not be created', (tester) async {
      await mount(tester);
      final editor = await app.openNote(tester, id: null);
      app.shelf.failsCreates = true;
      await editor.type(tester, 'one');
      await run(tester, AppCommandId.save);
      expect(app.shelf.created, isEmpty);

      app.shelf.failsCreates = false;
      await run(tester, AppCommandId.save);
      expect(app.shelf.createdBodies, ['one']);
      expect(app.unsavedWork.hasUnwritten, isFalse);
    });

    testNote('writes what was typed while the note was being created', (
      tester,
    ) async {
      await mount(tester);
      final editor = await app.openNote(tester, id: null);
      final creating = app.shelf.createGate = Completer<void>();
      await editor.type(tester, 'one');
      await editor.type(tester, ' two');
      await run(tester, AppCommandId.save);

      app.shelf.createGate = null;
      creating.complete();
      await settle(tester);
      expect(app.shelf.created, hasLength(1));
      expect(app.shelf.writes, ['one', 'one two']);
    });

    final failed = find.descendant(
      of: find.byType(OverlaySnackbarBody),
      matching: find.text('Save failed'),
    );

    for (final (name, id) in const [('a new note', null), ('a note', 'a')]) {
      testNote('says that $name could not be written, and nothing once it is', (
        tester,
      ) async {
        await mount(tester);
        final editor = await app.openNote(tester, id: id);
        app.shelf
          ..failsCreates = true
          ..failsUpdates = true;
        await editor.type(tester, '!');
        expect(failed, findsNothing);
        await run(tester, AppCommandId.save);
        expect(failed, findsOne);
        expect(app.shelf.writes, isEmpty);
        await tester.pump(const Duration(seconds: 5));
        await settle(tester);
        expect(failed, findsNothing);

        app.shelf
          ..failsCreates = false
          ..failsUpdates = false;
        await run(tester, AppCommandId.save);
        expect(failed, findsNothing);
        expect(app.shelf.writes, hasLength(1));
        expect(app.unsavedWork.hasUnwritten, isFalse);
      });
    }

    testNote('leaves that to the bar where another page lies over the note by '
        'then, and auto-save goes on', (tester) async {
      await mount(tester);
      final editor = await app.openNote(tester, id: 'a');
      final gate = app.shelf.updateGate = Completer<void>();
      app.shelf.failsUpdates = true;
      await editor.type(tester, '!');
      await run(tester, AppCommandId.save);
      app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
      await settle(tester);
      app.shelf.updateGate = null;
      gate.complete();
      await settle(tester);
      expect(find.text('page over'), findsOne);
      expect(find.byType(OverlaySnackbarBody), findsNothing);

      expect(await AppNavigator.goBack(), isTrue);
      await settle(tester);
      expect(editor.saveStatus, SaveStatus.error);
      app.shelf.failsUpdates = false;
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'one two\nthree\nfour!');
    });

    testNote('says nothing of a new note whose words were all taken back', (
      tester,
    ) async {
      await mount(tester);
      final editor = await app.openNote(tester, id: null);
      app.shelf.failsCreates = true;
      await editor.type(tester, 'w');
      await settle(tester);
      await editor.replaceAll(tester, '');
      await run(tester, AppCommandId.save);
      expect(failed, findsNothing);
      expect(app.shelf.created, isEmpty);
    });

    testNote('pressed again and again while the disk fails leaves the text its '
        'retries, which are all it has with auto-save off', (tester) async {
      await tester.runAsync(
        () async =>
            (await SettingsService.getInstance()).setAutoSaveEnabled(false),
      );
      addTearDown(
        () async =>
            (await SettingsService.getInstance()).setAutoSaveEnabled(true),
      );
      Future<void> pass(int seconds) async {
        for (var i = 0; i < seconds; i++) {
          await tester.pump(const Duration(seconds: 1));
          await settle(tester, rounds: 1);
        }
      }

      await mount(tester);
      final editor = await app.openNote(tester, id: 'a');
      app.shelf.failsUpdates = true;
      await editor.type(tester, '!');
      for (var i = 0; i < 4; i++) {
        await run(tester, AppCommandId.save);
      }
      expect(editor.saveStatus, SaveStatus.error);
      await pass(10);
      app.shelf.failsUpdates = false;
      expect(app.shelf.writes, isEmpty);
      await pass(6);
      expect(app.shelf.writes, ['one two\nthree\nfour!']);
      expect(editor.saveStatus, SaveStatus.saved);
    });

    testNote('writes a box ticked in the preview', (tester) async {
      await allowPreview(tester);
      await mount(tester);
      app.shelf.put('tasks', '- [ ] one', title: 'Tasks');
      final editor = await app.openNote(tester, id: 'tasks');
      await run(tester, AppCommandId.previewNote);
      tester
          .widget<MarkdownPreviewBlocView>(find.byType(MarkdownPreviewBlocView))
          .onCheckboxToggle!(
        const CheckboxToggleInfo(start: 2, end: 5, replacement: '[x]'),
      );
      await settle(tester);
      expect(editor.saveStatus, SaveStatus.unsaved);
      expect(app.shelf.writes, isEmpty);
      expect(isOn(AppCommandId.save), isTrue);
      await run(tester, AppCommandId.save);
      expect(app.shelf.writes, ['- [x] one']);
      expect(editor.saveStatus, SaveStatus.saved);
    });

    for (final isClaimed in const [true, false]) {
      testNote('again and again in the middle of a merge '
          '${isClaimed ? 'the note has claimed' : 'nobody was asked of'} keeps '
          'both texts, each once', (tester) async {
        await mount(tester);
        final editor = await app.openNote(tester, id: 'a');
        await editor.type(tester, '!');
        final merging = app.shelf.transaction = Completer<void>();
        if (isClaimed) {
          expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
        }
        for (var i = 0; i < 3; i++) {
          await run(tester, AppCommandId.save);
        }
        expect(app.shelf.writes, isEmpty);
        final merged = app.shelf.commitMerge('a', 'theirs');
        app.shelf.transaction = null;
        merging.complete();
        await run(tester, AppCommandId.save);

        app.shelf.announceMerged(merged, 'theirs');
        await settle(tester);
        expect(app.shelf.bodyOf('a'), 'one two\nthree\nfour!');
        expect(app.shelf.createdBodies, ['theirs']);

        // A note that claimed the merge writes its text once more behind it.
        await run(tester, AppCommandId.save);
        expect(app.shelf.bodyOf('a'), 'one two\nthree\nfour!');
        expect(app.shelf.createdBodies, ['theirs']);
        expect(editor.saveStatus, SaveStatus.saved);
        expect(failed, findsNothing);
      });
    }

    testNote('files another device\'s text that could not be, and then writes '
        'its own', (tester) async {
      await mount(tester);
      final editor = await app.openNote(tester, id: 'a');
      await editor.type(tester, '!');
      app.shelf.failsCreates = true;
      app.shelf.merge('a', 'theirs');
      await settle(tester);
      await run(tester, AppCommandId.save);
      expect(app.shelf.created, isEmpty);
      expect(app.shelf.bodyOf('a'), 'theirs');

      app.shelf.failsCreates = false;
      await run(tester, AppCommandId.save);
      expect(app.shelf.createdBodies, ['theirs']);
      expect(app.shelf.bodyOf('a'), 'one two\nthree\nfour!');
      expect(editor.saveStatus, SaveStatus.saved);
    });

    testNote('on a note deleted elsewhere keeps the text in a new one, and '
        'writes there from then on', (tester) async {
      await mount(tester);
      final editor = await app.openNote(tester, id: 'a');
      await editor.type(tester, '!');
      app.shelf.buryUnannounced('a');
      await run(tester, AppCommandId.save);
      expect(failed, findsNothing);
      app.shelf.announceBuried('a');
      await settle(tester);
      expect(app.shelf.createdBodies, ['one two\nthree\nfour!']);

      await editor.type(tester, '?');
      await run(tester, AppCommandId.save);
      expect(app.shelf.created, hasLength(1));
      expect(app.shelf.createdBodies, ['one two\nthree\nfour!?']);
      expect(editor.saveStatus, SaveStatus.saved);
    });
  });

  group('Format', () {
    Finder inBar(Finder glyph) =>
        find.descendant(of: find.byType(MarkdownBar), matching: glyph);

    for (final (id, key, letter, marker) in const [
      (AppCommandId.bold, LogicalKeyboardKey.keyB, 'B', '**'),
      (AppCommandId.italic, LogicalKeyboardKey.keyI, 'I', '_'),
    ]) {
      for (final (where, selection) in [
        ('on a selection', words(0, 4, 7)),
        ('in a word', caret(0, 5)),
        ('on nothing', caret(2, 5)),
      ]) {
        // Two underscores in a word are taken for the name they stand in.
        final comesOff = id == AppCommandId.bold || where != 'in a word';
        testNote('${id.name} $where is one thing by its line, its key and its '
            'button, on and off, and one undo', (tester) async {
          await mount(tester);
          final seen = <List<Object>>[];
          for (final road in const ['line', 'key', 'button']) {
            Future<void> format() async {
              switch (road) {
                case 'line':
                  await run(tester, id);
                case 'key':
                  expect(await press(tester, key), isTrue);
                case _:
                  await tester.tap(inBar(find.text(letter)));
                  await tester.pump();
                  await settle(tester);
              }
            }

            const body = 'one two\nthree\nfour ';
            app.shelf.put('a', body, title: 'Title of a');
            final editor = await app.openNote(tester, id: 'a');
            await giveKeys(tester, editor, _Keys.text);
            textOf(editor).selection = selection;
            await settle(tester);
            final steps = <Object>[];
            void note() => steps.add((editor.text, textOf(editor).selection));
            await format();
            note();
            expect(editor.text, contains(marker), reason: road);
            await run(tester, AppCommandId.undo);
            note();
            expect(editor.text, body, reason: road);

            textOf(editor).selection = selection;
            await settle(tester);
            await format();
            await format();
            if (comesOff) expect(editor.text, body, reason: road);
            note();
            expect(editor.focusNode.hasFocus, isTrue, reason: road);
            seen.add(steps);
            await app.openNote(tester, id: 'b');
          }
          expect(seen[1], seen[0], reason: 'the key');
          expect(seen[2], seen[0], reason: 'the button');
        });
      }
    }

    for (final (id, glyph, line) in [
      (AppCommandId.checkbox, Icons.check_box_outline_blank, '- [ ] one two'),
      (AppCommandId.bulletedList, Icons.format_list_bulleted, '- one two'),
      (AppCommandId.numberedList, Icons.format_list_numbered, '1. one two'),
    ]) {
      testNote('${id.name} by its line and its button, from the list too, and '
          'one undo', (tester) async {
        await mount(tester);
        final editor = await app.openNote(tester, id: 'a');
        await giveKeys(tester, editor, _Keys.text);
        textOf(editor).selection = caret(0, 3);
        await settle(tester);
        final before = editor.text;
        await tester.tap(inBar(find.byIcon(glyph)));
        await settle(tester);
        final byButton = (editor.text, textOf(editor).selection);
        expect(editor.text, startsWith('$line\n'));
        await run(tester, AppCommandId.undo);
        expect(editor.text, before);

        textOf(editor).selection = caret(0, 3);
        await giveKeys(tester, editor, _Keys.list);
        expect(editor.focusNode.hasFocus, isFalse);
        await run(tester, id);
        expect((editor.text, textOf(editor).selection), byButton);
        expect(editor.focusNode.hasFocus, isTrue);
        await run(tester, AppCommandId.undo);
        expect(editor.text, before);
      });
    }

    testNote('Bold with the keys in the find bar takes the match shown and '
        'gives the text the keys, and one undo takes it back', (tester) async {
      await mount(tester);
      final editor = await app.openNote(tester, id: 'a');
      await giveKeys(tester, editor, _Keys.findBar);
      final search = tester
          .widget<ModernEditorWrapper>(find.byType(ModernEditorWrapper))
          .searchController;
      await tester.enterText(
        find
            .descendant(
              of: find.byType(NoteSearchBar),
              matching: find.byType(TextField),
            )
            .first,
        'two',
      );
      await tester.pump(const Duration(milliseconds: 300));
      await SeatedEditorHarness.settleUntil(
        tester,
        () => search.hasMatches && !search.isSearchPending,
      );
      await run(tester, AppCommandId.bold);
      expect(editor.text, 'one **two**\nthree\nfour');
      expect(editor.focusNode.hasFocus, isTrue);
      await run(tester, AppCommandId.undo);
      expect(editor.text, 'one two\nthree\nfour');
    });

    for (final (id, first) in const [
      (AppCommandId.bold, '**one two**'),
      (AppCommandId.checkbox, '- [ ] one two'),
      (AppCommandId.bulletedList, '- one two'),
    ]) {
      testNote('${id.name} on the paragraph a third click took leaves the next '
          'line as it was', (tester) async {
        await mount(tester);
        final editor = await app.openNote(tester, id: 'a');
        final render = CodeFieldRenderForTesting.of(
          tester.renderObject(find.byType(CodeEditor)),
        );
        final word = render.rectsOf(0, 1, 2).first.center;
        for (var i = 0; i < 3; i++) {
          await tester.tapAt(word, kind: PointerDeviceKind.mouse);
          await tester.pump(const Duration(milliseconds: 50));
        }
        await settle(tester);
        expect(textOf(editor).selection.endIndex, 1);
        expect(textOf(editor).selection.endOffset, 0);
        await run(tester, id);
        expect(editor.text, '$first\nthree\nfour');
      });
    }

    testNote('runs the bar\'s own entry, hidden or not, and the shipped one '
        'where the bar has none', (tester) async {
      final shipped = DefaultMarkdownShortcuts.shortcuts;
      final bold = shipped.firstWhere((s) => s.id == 'default_bold');
      final rest = shipped.where((s) => s.id != 'default_bold').toList();
      Future<void> bar(List<CustomMarkdownShortcut> shortcuts) => tell(
        tester,
        UpdateShortcuts(
          profileId: MarkdownBarProfile.defaultProfileId,
          shortcuts: shortcuts,
        ),
      );
      // Another text under the shipped id, as a restored bar can have it.
      final theirs = bold.copyWith(beforeText: '__', afterText: '__');
      await mount(
        tester,
        shortcuts: [theirs.copyWith(isVisible: false), ...rest],
      );
      final editor = await app.openNote(tester, id: 'a');
      await giveKeys(tester, editor, _Keys.text);
      Future<void> expectBold(String word) async {
        for (final byKey in const [false, true]) {
          textOf(editor).selection = words(0, 4, 7);
          await settle(tester);
          byKey
              ? await press(tester, LogicalKeyboardKey.keyB)
              : await run(tester, AppCommandId.bold);
          expect(editor.text, 'one $word\nthree\nfour', reason: '$byKey');
          await run(tester, AppCommandId.undo);
          expect(editor.text, 'one two\nthree\nfour');
        }
      }

      expect(inBar(find.text('B')), findsNothing);
      expect(inBar(find.text('I')), findsOne);
      await expectBold('__two__');
      await bar(rest);
      await expectBold('**two**');
      await bar([...rest, theirs]);
      await expectBold('__two__');
      // A bar that could not be read has no entry of any id.
      await bar(const []);
      await expectBold('**two**');
      expect(isOn(AppCommandId.yourShortcuts), isFalse);
    });
  });

  group('Your Shortcuts', () {
    testNote('are the person\'s own that the bar shows, in its order, two of '
        'one name each their own', (tester) async {
      final shipped = DefaultMarkdownShortcuts.shortcuts;
      await mount(
        tester,
        shortcuts: [
          own('second', 'Set', before: '<', after: '>'),
          ...shipped,
          own('hidden', 'Hidden', isVisible: false),
          own('first', 'Set'),
          own('third', 'Warm-up', before: '[', after: ']'),
        ],
      );
      final editor = await app.openNote(tester, id: 'a');
      expect(ownLines().map((line) => line.label), ['Set', 'Set', 'Warm-up']);

      for (final (index, word) in const [
        (0, '<two>'),
        (1, '(two)'),
        (2, '[two]'),
      ]) {
        textOf(editor).selection = words(0, 4, 7);
        await giveKeys(tester, editor, _Keys.list);
        ownLines()[index].invoke();
        await settle(tester);
        expect(editor.text, 'one $word\nthree\nfour');
        expect(editor.focusNode.hasFocus, isTrue);
        await run(tester, AppCommandId.undo);
      }
    });

    testNote('do what their buttons do: one that counts counts once, and one '
        'of the Generator\'s opens its sheet', (tester) async {
      late String sets;
      await tester.runAsync(() async {
        sets = await (await CounterService.getInstance()).addCounter(
          name: 'Sets',
        );
        app.counters.add(const LoadCounters());
        await app.counters.stream.firstWhere((state) => state is CounterLoaded);
      });
      await mount(
        tester,
        shortcuts: [
          own(
            'set',
            'Set',
            before: 'Set {c1} ',
            after: '',
          ).copyWith(counters: [CounterBinding(counterId: sets)]),
          own(
            'series',
            'Series',
          ).copyWith(insertType: CustomMarkdownShortcut.generatorType),
        ],
      );
      final editor = await app.openNote(tester, id: 'a');
      textOf(editor).selection = words(0, 4, 7);
      // A counter starts at one.
      for (final counted in const ['Set 2 two', 'Set 3 Set 2 two']) {
        ownLines().first.invoke();
        await settle(tester);
        expect(editor.text, 'one $counted\nthree\nfour');
        textOf(editor).selection = words(0, 4, 4 + counted.length);
      }

      ownLines().last.invoke();
      await settle(tester);
      expect(find.byType(GeneratorSheet), findsOne);
      expect(editor.text, 'one Set 3 Set 2 two\nthree\nfour');
      AppNavigator.navigatorKey.currentState!.pop();
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
    });

    testNote('follow another bar chosen for the note, and what Settings '
        'changed, once it is left', (tester) async {
      await mount(tester);
      await tell(tester, const AddBarProfile(name: 'Other'));
      final other = (app.bars.state as MarkdownBarLoaded).profiles.last.id;
      Future<void> put(String label) => tell(
        tester,
        UpdateShortcuts(
          profileId: other,
          shortcuts: [...DefaultMarkdownShortcuts.shortcuts, own('o', label)],
        ),
      );
      await put('Theirs');
      await app.openNote(tester, id: 'a');
      expect(ownLines().map((line) => line.label), ['Mine']);

      final read = tellings();
      await tell(tester, SetNoteBarAssignment(noteId: 'a', profileId: other));
      expect(ownLines().map((line) => line.label), ['Theirs']);
      expect(read(), greaterThan(0));

      app.shell.cover(const StubPage('settings'), from: ShellColumn.detail);
      await tester.pumpAndSettle();
      await put('Renamed');
      unawaited(AppNavigator.goBack());
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      expect(find.text('page settings'), findsNothing);
      expect(ownLines().map((line) => line.label), ['Renamed']);

      await tell(
        tester,
        const SetNoteBarAssignment(noteId: 'a', profileId: null),
      );
      await tell(tester, DeleteBarProfile(profileId: other));
      expect(ownLines().map((line) => line.label), ['Mine']);
    });
  });

  group('the keys', () {
    const lines = [
      (LogicalKeyboardKey.keyL, [command, shift]),
      (LogicalKeyboardKey.digit7, [command, shift]),
      (LogicalKeyboardKey.digit9, [command, shift]),
      (LogicalKeyboardKey.keyP, [command, shift]),
      (LogicalKeyboardKey.keyS, [command]),
      (LogicalKeyboardKey.slash, [command]),
      (LogicalKeyboardKey.slash, [command, shift]),
    ];

    for (final keys in _Keys.values) {
      testNote('of the lines get through to them and type nothing, keys in '
          '${keys.name}', (tester) async {
        await mount(tester);
        final editor = await app.openNote(tester, id: 'a');
        await giveKeys(tester, editor, keys);
        for (final (key, held) in lines) {
          expect(
            await press(tester, key, held: held),
            isFalse,
            reason: '${key.debugName}',
          );
        }
        expect(editor.text, 'one two\nthree\nfour');
        expect(editor.canUndo, isFalse);
      });
    }

    testNote('⌘B and ⌘I are nobody\'s in a note that is only read or '
        'previewed', (tester) async {
      await allowPreview(tester);
      await mount(tester);
      final partners = await openPartners(tester);
      await giveKeys(tester, partners, _Keys.text);
      Future<void> expectNothing(Editor editor) async {
        for (final key in const [
          LogicalKeyboardKey.keyB,
          LogicalKeyboardKey.keyI,
        ]) {
          expect(await press(tester, key), isFalse);
        }
        for (final id in _writes) {
          await run(tester, id);
        }
        expect(editor.text, app.shelf.bodyOf(editor == partners ? 'a' : 'b'));
      }

      await expectNothing(partners);
      final own = await app.openNote(tester, id: 'b');
      await run(tester, AppCommandId.previewNote);
      await expectNothing(own);
    });

    testNote('the text shares with the menu bar are those the text answers, '
        'and no other', (tester) async {
      await mount(tester);
      await app.openNote(tester, id: 'a');
      final table = tester
          .widget<CodeEditor>(find.byType(CodeEditor))
          .shortcutsActivatorsBuilder!;
      final menus = {
        for (final menu in appMenus)
          for (final item in menu.groups.expand((group) => group))
            if (item case AppMenuCommand(:final id, :final shortcut?))
              shortcut: id,
      };
      bool isSame(SingleActivator a, SingleActivator b) =>
          a.trigger == b.trigger &&
          a.meta == b.meta &&
          a.shift == b.shift &&
          a.alt == b.alt &&
          a.control == b.control;
      expect(
        {
          for (final type in CodeShortcutType.values)
            for (final key in table.build(type) ?? const <ShortcutActivator>[])
              if (key is SingleActivator)
                for (final MapEntry(key: menuKey, value: id) in menus.entries)
                  if (isSame(key, menuKey)) (type, id),
        },
        {
          (CodeShortcutType.undo, AppCommandId.undo),
          (CodeShortcutType.redo, AppCommandId.redo),
          (CodeShortcutType.cut, AppCommandId.cut),
          (CodeShortcutType.copy, AppCommandId.copy),
          (CodeShortcutType.paste, AppCommandId.paste),
          (CodeShortcutType.selectAll, AppCommandId.selectAll),
          // Of the text it deletes to the start of the row. The menu's is the
          // list's, and off while the keys are anywhere else.
          (CodeShortcutType.lineDeleteBackward, AppCommandId.delete),
          (CodeShortcutType.find, AppCommandId.findInNote),
          // Of the text these are a row's ends. The menu's are the calendar's
          // and off with a note open.
          (CodeShortcutType.cursorMoveLineStart, AppCommandId.goToPrevious),
          (CodeShortcutType.cursorMoveLineEnd, AppCommandId.goToNext),
        },
      );
    });
  });

  group('one door at a time:', () {
    NoteOverflowMenu menu(WidgetTester tester) =>
        tester.widget(find.byType(NoteOverflowMenu));
    MarkdownBar bar(WidgetTester tester) =>
        tester.widget(find.byType(MarkdownBar));

    // What the folder picker and the bar's switcher ask the app for.
    setUp(() async {
      GetIt.I
        ..registerSingleton<FolderNameIndex>(_NoNames())
        ..registerSingleton(RecentDestinationsService())
        ..registerSingleton(await MarkdownBarService.getInstance());
    });

    /// The sheets and dialogs over the note, opened or opening.
    int opened() => AppNavigator.routeObserver.mountedRoutes
        .whereType<PopupRoute<dynamic>>()
        .length;

    /// Until a press has opened something, and whatever else it may open: the
    /// settings a door reads come from a file, for which a busy machine takes
    /// its time.
    Future<void> opens(WidgetTester tester) async {
      await SeatedEditorHarness.settleUntil(tester, () => opened() > 0);
      await settle(tester);
    }

    /// Until [editor] has gone, for the same reason.
    Future<void> goes(WidgetTester tester, Editor editor) async {
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await SeatedEditorHarness.settleUntil(tester, () => !editor.isMounted);
    }

    Future<void> close(WidgetTester tester) async {
      AppNavigator.navigatorKey.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      expect(opened(), 0);
    }

    /// The door that opens in the turn it is pressed in does so again, at the
    /// first press once the run before it has heard the end of what it read.
    Future<void> expectFree(WidgetTester tester, {String? reason}) async {
      await settle(tester);
      tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onTitleTap!();
      await opens(tester);
      expect(opened(), 1, reason: reason);
      await tester.pump(const Duration(milliseconds: 500));
      await close(tester);
    }

    /// Has a page come over the note, by nothing that was pressed on it.
    Future<void> cover(WidgetTester tester, {required bool isMac}) async {
      if (isMac) {
        app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
      } else {
        unawaited(
          AppNavigator.navigatorKey.currentState!.push(
            MaterialPageRoute<void>(builder: (_) => const StubPage('over')),
          ),
        );
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('page over'), findsOne);
    }

    Future<void> uncover(WidgetTester tester, {required bool isMac}) async {
      isMac
          ? unawaited(AppNavigator.goBack())
          : AppNavigator.navigatorKey.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
    }

    Future<Editor> mountOn(
      WidgetTester tester, {
      required bool isMac,
      String? id = 'a',
      bool isPartners = false,
    }) async {
      if (isMac) {
        await mount(tester);
      } else {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await app.pumpPhone(tester);
      }
      return isPartners ? openPartners(tester) : app.openNote(tester, id: id);
    }

    for (final isMac in const [true, false]) {
      final where = isMac ? 'the Mac' : 'the phone';

      /// The doors that read the note's row first.
      for (final (name, isPartners, press) in [
        ('Move', false, (WidgetTester t) => menu(t).onMove()),
        ('Label', false, (WidgetTester t) => menu(t).onLabel!()),
        ('Copy to mine', true, (WidgetTester t) => menu(t).onCopyToMine!()),
      ]) {
        testNote('$name, pressed three times while its read is out, on '
            '$where', (tester) async {
          await mountOn(tester, isMac: isMac, isPartners: isPartners);
          final gate = app.shelf.transaction = Completer<void>();
          for (var i = 0; i < 3; i++) {
            press(tester);
            await settle(tester, rounds: 2);
          }
          expect(opened(), 0);
          app.shelf.transaction = null;
          gate.complete();
          await opens(tester);
          await tester.pump(const Duration(milliseconds: 500));
          expect(opened(), 1);
          await close(tester);

          press(tester);
          await opens(tester);
          expect(opened(), 1, reason: 'the door is free again');
          await tester.pump(const Duration(milliseconds: 500));
          await close(tester);
        });
      }

      /// The doors that read a setting, which is held for nobody, or open in
      /// the turn they are pressed in.
      for (final (name, press) in [
        ('Delete', (WidgetTester t) => menu(t).onDelete()),
        ('Send a copy', (WidgetTester t) => menu(t).onShare()),
        (
          'Edit title',
          (WidgetTester t) =>
              t.widget<NoteAppBar>(find.byType(NoteAppBar)).onTitleTap!(),
        ),
        ('The counter picker', (WidgetTester t) => bar(t).onCounter!()),
        ('The bar switcher', (WidgetTester t) => bar(t).onSwitchBar!()),
        ('The Generator', (WidgetTester t) => bar(t).onGenerator!()),
        (
          'A money line',
          (WidgetTester t) => t
              .widget<ModernEditorWrapper>(find.byType(ModernEditorWrapper))
              .onMoneyTap!(0),
        ),
      ]) {
        testNote('$name, pressed three times in one turn, on $where', (
          tester,
        ) async {
          await tester.runAsync(
            () async => (await SettingsService.getInstance())
                .setMoneyLedgerEnabled(true),
          );
          addTearDown(
            () async => (await SettingsService.getInstance())
                .setMoneyLedgerEnabled(false),
          );
          app.shelf.put('money', r'$$ what is left', title: 'Money');
          await tell(tester, const LoadMarkdownBar());
          await tell(tester, const AddBarProfile(name: 'Other'));
          final other = (app.bars.state as MarkdownBarLoaded).profiles.last.id;
          await mountOn(tester, isMac: isMac, id: 'money');

          for (var i = 0; i < 3; i++) {
            press(tester);
          }
          await opens(tester);
          expect(opened(), 1);
          press(tester);
          await opens(tester);
          expect(opened(), 1);
          await tester.pump(const Duration(milliseconds: 500));
          await close(tester);

          press(tester);
          await opens(tester);
          expect(opened(), 1, reason: 'the door is free again');
          await tester.pump(const Duration(milliseconds: 500));
          await close(tester);
          await tell(tester, DeleteBarProfile(profileId: other));
        });
      }

      testNote('the list of matches, by three clicks on the count, on $where', (
        tester,
      ) async {
        await mountOn(tester, isMac: isMac);
        final search = tester
            .widget<ModernEditorWrapper>(find.byType(ModernEditorWrapper))
            .searchController;
        if (isMac) {
          await run(tester, AppCommandId.findInNote);
        } else {
          await tester.tap(find.byIcon(Icons.search));
          await tester.pump(const Duration(milliseconds: 500));
        }
        await tester.enterText(
          find
              .descendant(
                of: find.byType(NoteSearchBar),
                matching: find.byType(TextField),
              )
              .first,
          'o',
        );
        await tester.pump(const Duration(milliseconds: 300));
        await SeatedEditorHarness.settleUntil(
          tester,
          () => search.hasMatches && !search.isSearchPending,
        );
        await tester.pump(const Duration(milliseconds: 300));
        final count = find.descendant(
          of: find.byType(NoteSearchBar),
          matching: find.text('1/${search.matchCount}'),
        );
        final press = tester
            .widget<InkWell>(
              find.ancestor(of: count, matching: find.byType(InkWell)).first,
            )
            .onTap!;
        for (var i = 0; i < 3; i++) {
          press();
        }
        await opens(tester);
        expect(opened(), 1);
        await tester.pump(const Duration(milliseconds: 500));
        await close(tester);
        await tester.tap(count);
        await opens(tester);
        expect(opened(), 1, reason: 'the door is free again');
        await tester.pump(const Duration(milliseconds: 500));
        await close(tester);
      });

      testNote('of two pressed in one turn the last opens, and shuts the '
          'others until it is closed, on $where', (tester) async {
        final before = OptimizedNoteEditorPage.chartDoor;
        OptimizedNoteEditorPage.chartDoor = _ChartDoor();
        addTearDown(() => OptimizedNoteEditorPage.chartDoor = before);
        final editor = await mountOn(tester, isMac: isMac);
        final columns = isMac ? app.shell.controller : null;
        final pages = columns?.stackOf(ShellColumn.list).length;
        app.folders.known = FolderShelf.folder('elsewhere');
        for (final (name, press) in [
          ('Move', () => menu(tester).onMove()),
          ('Label', () => menu(tester).onLabel!()),
          ('Chart', () => menu(tester).onChart()),
          // The phone's is a way out.
          if (isMac) ('Open folder', () => menu(tester).onOpenFolder()),
          ('Delete', () => menu(tester).onDelete()),
          ('The counter picker', () => bar(tester).onCounter!()),
          ('The Generator', () => bar(tester).onGenerator!()),
        ]) {
          press();
          tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onTitleTap!();
          await opens(tester);
          await tester.pump(const Duration(milliseconds: 500));
          expect(opened(), 1, reason: name);
          expect(columns?.stackOf(ShellColumn.list).length, pages);
          // The first of them is over by now, which frees nothing.
          press();
          await opens(tester);
          expect(opened(), 1, reason: '$name, shut');
          await close(tester);
          expect(editor.isMounted, isTrue, reason: name);
        }
      });

      testNote('and so on a partner\'s note, on $where', (tester) async {
        await mountOn(tester, isMac: isMac, isPartners: true);
        menu(tester).onCopyToMine!();
        menu(tester).onShare();
        await opens(tester);
        await tester.pump(const Duration(milliseconds: 500));
        expect(opened(), 1);
        await close(tester);

        menu(tester).onCopyToMine!();
        await cover(tester, isMac: isMac);
        await settle(tester);
        expect(opened(), 0);
      });

      testNote(
        'one that was called off says nothing of a note that is gone, on '
        '$where',
        (tester) async {
          await mountOn(tester, isMac: isMac);
          final gone = find.text(AppLocalizationsEn().noteNotFound);
          for (final press in [
            () => menu(tester).onMove(),
            () => menu(tester).onLabel!(),
          ]) {
            final gate = app.shelf.transaction = Completer<void>();
            press();
            await settle(tester, rounds: 2);
            tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onTitleTap!();
            await opens(tester);
            expect(opened(), 1);
            app.shelf
              ..buryUnannounced('a')
              ..transaction = null;
            gate.complete();
            await settle(tester);
            await tester.pump(const Duration(milliseconds: 500));
            expect(gone, findsNothing);
            await close(tester);

            press();
            await settle(tester);
            expect(gone, findsOne);
            await tester.pump(const Duration(seconds: 5));
            await settle(tester);
            expect(gone, findsNothing);
            app.shelf.put('a', 'one two\nthree\nfour');
          }
        },
      );

      testNote('a series that is still counted has its lines in the note '
          'before another opens, on $where', (tester) async {
        late String sets;
        await tester.runAsync(() async {
          sets = await (await CounterService.getInstance()).addCounter(
            name: 'Sets',
          );
          app.counters.add(const LoadCounters());
          await app.counters.stream.firstWhere(
            (state) => state is CounterLoaded,
          );
        });
        final editor = await mountOn(tester, isMac: isMac);
        textOf(editor).selection = caret(0, 7);
        final gate = app.shelf.transaction = Completer<void>();
        menu(tester).onLabel!();
        await settle(tester, rounds: 2);
        bar(tester).onGenerator!();
        await opens(tester);
        await tester.pump(const Duration(milliseconds: 500));
        expect(opened(), 1);
        // The one that was called off is over now, which frees nothing.
        app.shelf.transaction = null;
        gate.complete();
        await opens(tester);
        expect(opened(), 1);

        void editTitle() =>
            tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onTitleTap!();
        AppNavigator.navigatorKey.currentState!.pop(
          GeneratorRequest(
            config: GeneratorConfig(
              beforeText: 'set {c1}',
              middle: GeneratorMiddle.none,
              count: 2,
              counters: [CounterBinding(counterId: sets)],
            ),
            start: DateTime(2026),
          ),
        );
        editTitle();
        await SeatedEditorHarness.settleUntil(
          tester,
          () => editor.text != 'one two\nthree\nfour',
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(opened(), 0);
        expect(editor.text, 'one two\nset 2\nset 3\nthree\nfour');
        await expectFree(tester);
      });

      testNote('one that waits holds up neither itself, pressed anew after '
          'another, nor what writes, on $where', (tester) async {
        final editor = await mountOn(tester, isMac: isMac);
        textOf(editor).selection = words(0, 4, 7);
        final gate = app.shelf.transaction = Completer<void>();
        menu(tester).onLabel!();
        await settle(tester, rounds: 2);
        tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onTitleTap!();
        await opens(tester);
        expect(opened(), 1);
        await tester.pump(const Duration(milliseconds: 500));
        await close(tester);
        for (var i = 0; i < 2; i++) {
          menu(tester).onLabel!();
          await settle(tester, rounds: 2);
        }
        expect(opened(), 0);

        bar(tester).onShortcutPressed(
          DefaultMarkdownShortcuts.shortcuts.firstWhere(
            (shortcut) => shortcut.id == 'default_bold',
          ),
        );
        await settle(tester);
        expect(editor.text, 'one **two**\nthree\nfour');
        if (isMac) {
          await run(tester, AppCommandId.checkbox);
          expect(editor.text, '- [ ] one **two**\nthree\nfour');
          expect(isOn(AppCommandId.save), isTrue);
        }
        app.shelf.transaction = null;
        gate.complete();
        await opens(tester);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(LabelSwatchStrip), findsOne);
        expect(opened(), 1, reason: 'for the last press alone');
        await close(tester);
      });

      for (final (what, id) in const [
        ('a new note is created', null),
        ('a note is written', 'a'),
      ]) {
        testNote('one that waits until $what, which never ends, shuts no other '
            'and opens nothing after it, on $where', (tester) async {
          final editor = await mountOn(tester, isMac: isMac, id: id);
          final gate = Completer<void>();
          app.shelf
            ..createGate = gate
            ..updateGate = gate;
          await editor.type(tester, '!');
          for (final (name, waits, press) in [
            ('Move', true, () => menu(tester).onMove()),
            ('Chart', true, () => menu(tester).onChart()),
            (
              'Edit title',
              false,
              () => tester
                  .widget<NoteAppBar>(find.byType(NoteAppBar))
                  .onTitleTap!(),
            ),
            ('Move', true, () => menu(tester).onMove()),
            ('Send a copy', false, () => menu(tester).onShare()),
            ('The counter picker', false, () => bar(tester).onCounter!()),
            ('The Generator', false, () => bar(tester).onGenerator!()),
            ('Move', true, () => menu(tester).onMove()),
            ('Delete', false, () => menu(tester).onDelete()),
          ]) {
            press();
            await (waits ? settle(tester) : opens(tester));
            if (waits) await tester.pump(const Duration(seconds: 20));
            expect(opened(), waits ? 0 : 1, reason: name);
            await tester.pump(const Duration(milliseconds: 500));
            if (!waits) await close(tester);
          }
          app.shelf
            ..createGate = null
            ..updateGate = null;
          gate.complete();
          await settle(tester);
          await tester.pump(const Duration(milliseconds: 500));
          expect(opened(), 0, reason: 'each was called off');
        });
      }

      testNote('Send a Copy is over with the choice of a format, whatever the '
          'copy waits for, on $where', (tester) async {
        final editor = await mountOn(tester, isMac: isMac);
        final gate = app.shelf.updateGate = Completer<void>();
        await editor.type(tester, '!');
        menu(tester).onShare();
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('JSON (.json)'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);
        expect(opened(), 0);
        menu(tester).onShare();
        await opens(tester);
        expect(opened(), 1);
        await tester.pump(const Duration(milliseconds: 500));
        await close(tester);
        app.shelf.updateGate = null;
        gate.complete();
        await settle(tester);
      });

      testNote('one that waited opens nothing over a page that came meanwhile, '
          'on $where', (tester) async {
        final before = OptimizedNoteEditorPage.chartDoor;
        OptimizedNoteEditorPage.chartDoor = _ChartDoor();
        addTearDown(() => OptimizedNoteEditorPage.chartDoor = before);
        final editor = await mountOn(tester, isMac: isMac);
        app.folders.known = FolderShelf.folder('elsewhere');
        for (final (name, press) in [
          ('Move', () => menu(tester).onMove()),
          ('Label', () => menu(tester).onLabel!()),
          ('Chart', () => menu(tester).onChart()),
          ('Delete', () => menu(tester).onDelete()),
          ('The counter picker', () => bar(tester).onCounter!()),
          ('The Generator', () => bar(tester).onGenerator!()),
          ('Open folder', () => menu(tester).onOpenFolder()),
        ]) {
          // The picker waits for the counters, the others for what is held.
          app.counters.add(const LoadCounters());
          await tester.pump();
          final gate = Completer<void>();
          app.shelf.transaction = gate;
          app.folders.nearestGate = gate;
          press();
          await cover(tester, isMac: isMac);
          app.shelf.transaction = null;
          app.folders.nearestGate = null;
          gate.complete();
          await settle(tester);
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.text('page over'), findsOne, reason: name);
          expect(opened(), 0, reason: name);

          await uncover(tester, isMac: isMac);
          expect(editor.isMounted, isTrue, reason: name);
          await expectFree(tester, reason: name);
        }
      });

      testNote('one that ends early or throws frees it, on $where', (
        tester,
      ) async {
        await mountOn(tester, isMac: isMac);
        app.shelf.failsReads = true;
        // Typed to answer nothing, and the case's to listen to: an error that
        // nobody hears is the binding's.
        final Function move = menu(tester).onMove;
        await expectLater(move() as Future<void>, throwsStateError);
        app.shelf.failsReads = false;
        await expectFree(tester);

        app.shelf.buryUnannounced('a');
        menu(tester).onLabel!();
        await settle(tester);
        expect(opened(), 0);
        await expectFree(tester);
        await tester.pump(const Duration(seconds: 5));
      });
    }

    for (final way in const ['Open folder', 'Back']) {
      testNote('$way is a way out of the note on the phone: while it saves '
          'nothing opens, pressed before it or after', (tester) async {
        final editor = await mountOn(tester, isMac: false);
        app.folders.nearest = '';
        final gate = app.shelf.updateGate = Completer<void>();
        await editor.type(tester, '!');
        menu(tester).onMove();
        await settle(tester);
        void leave() => way == 'Back'
            ? unawaited(AppNavigator.navigatorKey.currentState!.maybePop())
            : menu(tester).onOpenFolder();
        leave();
        await settle(tester);
        for (final press in [
          () =>
              tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onTitleTap!(),
          () => menu(tester).onDelete(),
          () => bar(tester).onGenerator!(),
          () => menu(tester).onOpenFolder(),
          leave,
        ]) {
          press();
          await settle(tester);
          expect(opened(), 0);
        }
        app.shelf.updateGate = null;
        gate.complete();
        await goes(tester, editor);
        expect(opened(), 0);
        expect(app.folders.nearestAsked, way == 'Back' ? 0 : 1);
        expect(app.shelf.bodyOf('a'), 'one two\nthree\nfour!');
      });
    }

    testNote('Back asks a disk that refuses the text once, and leaves it to '
        'who tries behind the page', (tester) async {
      final editor = await mountOn(tester, isMac: false);
      app.shelf.failsUpdates = true;
      await editor.type(tester, '!');
      unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
      await goes(tester, editor);
      expect(app.shelf.failedUpdates, 2);
      app.shelf.failsUpdates = false;
      await tester.pump(const Duration(seconds: 2));
      await settle(tester);
      expect(app.shelf.bodyOf('a'), 'one two\nthree\nfour!');
    });

    testNote('a page that comes over the note while Back waits stays, and so '
        'does the note', (tester) async {
      final editor = await mountOn(tester, isMac: false);
      final gate = app.shelf.updateGate = Completer<void>();
      await editor.type(tester, '!');
      unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
      await settle(tester);
      await cover(tester, isMac: false);
      app.shelf.updateGate = null;
      gate.complete();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('page over'), findsOne);
      expect(app.shelf.bodyOf('a'), 'one two\nthree\nfour!');

      await uncover(tester, isMac: false);
      expect(editor.isMounted, isTrue);
      await expectFree(tester);
      unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
      await goes(tester, editor);
    });

    testNote('a folder that nothing leads back to opens once on the phone, '
        'however often it is asked for', (tester) async {
      final editor = await mountOn(tester, isMac: false);
      // Its page finds no services here, and says so once each time it opens.
      app.folders.refusesListeners = true;
      final gate = app.shelf.updateGate = Completer<void>();
      await editor.type(tester, '!');
      for (var i = 0; i < 3; i++) {
        menu(tester).onOpenFolder();
        await settle(tester);
      }
      expect(tester.takeException(), isNull);
      app.shelf.updateGate = null;
      gate.complete();
      await goes(tester, editor);
      expect(tester.takeException(), isUnimplementedError);
      expect(app.folders.nearestAsked, 1);
    });

    testNote('a note whose folder was asked for on the phone is an open one '
        'again where a page came over it meanwhile', (tester) async {
      final editor = await mountOn(tester, isMac: false);
      app.folders.nearest = '';
      final gate = app.shelf.updateGate = Completer<void>();
      await editor.type(tester, '!');
      menu(tester).onOpenFolder();
      await settle(tester);
      await cover(tester, isMac: false);
      app.shelf.updateGate = null;
      gate.complete();
      await settle(tester);
      await uncover(tester, isMac: false);
      expect(editor.isMounted, isTrue);
      expect(app.shelf.bodyOf('a'), 'one two\nthree\nfour!');

      // Only a note on its way out writes over a text that is not filed yet.
      app.shelf.failsCreates = true;
      await editor.type(tester, '?');
      app.shelf.merge('a', 'theirs');
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'theirs');
      app.shelf.failsCreates = false;

      menu(tester).onOpenFolder();
      await goes(tester, editor);
      expect(app.shelf.createdBodies, ['theirs']);
      expect(app.shelf.bodyOf('a'), 'one two\nthree\nfour!?');
    });

    for (final isMac in const [true, false]) {
      final where = isMac ? 'over the Mac\'s window' : 'on the phone';
      for (final (what, hold) in [
        (
          'the one above it',
          (Completer<void>? gate) => app.folders.nearestGate = gate,
        ),
        (
          'its own',
          (Completer<void>? gate) => gate == null
              ? app.folders.readGates.remove(editorFolder)
              : app.folders.readGates[editorFolder] = gate,
        ),
      ]) {
        testNote('a note whose folder cannot be read, $what, is an open one '
            'again $where', (tester) async {
          final Editor editor;
          if (isMac) {
            await app.pump(
              tester,
              surface: const Size(1280, 800),
              seated: false,
            );
            editor = await app.openNote(tester, id: 'a');
          } else {
            editor = await mountOn(tester, isMac: false);
          }
          final gate = Completer<void>();
          hold(gate);
          final Function open = menu(tester).onOpenFolder;
          final opening = expectLater(open() as Future<void>, throwsStateError);
          await settle(tester);
          gate.completeError(StateError('the database is closed'));
          await settle(tester);
          await opening;
          hold(null);
          await expectFree(tester);

          unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
          await goes(tester, editor);
        });
      }
    }

    for (final (over, isClosing) in const [
      ('under a dialog', false),
      ('from under one that closes', true),
    ]) {
      /// A note over the window whose folder is let go, for a dialog opened
      /// while it was read.
      Future<Editor> letGo(
        WidgetTester tester, {
        bool isDeleted = false,
      }) async {
        await app.pump(tester, surface: const Size(1280, 800), seated: false);
        final editor = await app.openNote(tester, id: 'a');
        expect(PageSeat.of(editor.page), isA<RouteSeat>());
        final gate = Completer<void>();
        app.folders.readGates[editorFolder] = gate;
        menu(tester).onOpenFolder();
        await settle(tester);
        unawaited(
          showDialog<void>(
            context: AppNavigator.navigatorKey.currentContext!,
            builder: (_) => const AlertDialog(content: Text('dialog')),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        if (isDeleted) {
          app.shelf
            ..buryUnannounced('a')
            ..announceBuried('a');
          await settle(tester);
        }
        if (isClosing) {
          AppNavigator.navigatorKey.currentState!.pop();
          await tester.pump();
        }
        gate.complete();
        await settle(tester, rounds: 2);
        expect(opened(), 1);
        expect(editor.isMounted, isTrue);
        if (!isClosing) await close(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);
        return editor;
      }

      testNote('a note over the window whose folder does not come is an open '
          'one again, $over', (tester) async {
        final editor = await letGo(tester);
        menu(tester).onMove();
        await opens(tester);
        expect(opened(), 1);
        await tester.pump(const Duration(milliseconds: 500));
        await close(tester);

        unawaited(app.shell.navigator.maybePop());
        await goes(tester, editor);
      });

      testNote('and one deleted elsewhere meanwhile goes, $over', (
        tester,
      ) async {
        await goes(tester, await letGo(tester, isDeleted: true));
        expect(
          find.text(AppLocalizationsEn().syncNoteDeletedElsewhere),
          findsOne,
        );
        await tester.pump(const Duration(seconds: 5));
      });
    }

    testNote('Move says so at the foot of the note, and neither that nor its '
        'Undo takes the keys from the text', (tester) async {
      GetIt.I.registerSingleton(
        MoveHistoryService(store: InMemoryMoveHistoryStore()),
      );
      app.folders
        ..known = FolderShelf.folder(editorFolder)
        ..listed = [FolderShelf.folder('other')];
      Future<String> filedIn() async =>
          (await app.shelf.getNoteMetadata('a'))!.folderId;
      final editor = await mountOn(tester, isMac: true);
      editor.focusNode.requestFocus();
      await editor.moveCaret(tester, 2);
      await settle(tester);

      menu(tester).onMove();
      await opens(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.folderPickerRow('other')),
      );
      await settle(tester);
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.folderPickerConfirm),
      );
      final message = find.byType(OverlaySnackbarBody);
      await SeatedEditorHarness.settleUntil(
        tester,
        () => message.evaluate().isNotEmpty,
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(await filedIn(), 'other');
      final note = tester.getRect(find.byType(OptimizedNoteEditorPage));
      final box = tester.getRect(
        find.descendant(of: message, matching: find.byType(PhysicalModel)),
      );
      expect(box.center.dx, moreOrLessEquals(note.center.dx));

      await tester.tap(
        find.descendant(
          of: message,
          matching: find.text(AppLocalizationsEn().undo),
        ),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(await filedIn(), editorFolder);
      expect(editor.focusNode.hasFocus, isTrue);
      expect(editor.caret, 2);
      await tester.pump(const Duration(seconds: 10));
    });

    testNote('and goes then where another device deleted it in that while', (
      tester,
    ) async {
      final editor = await mountOn(tester, isMac: false);
      final gate = app.folders.nearestGate = Completer<void>();
      menu(tester).onOpenFolder();
      await settle(tester);
      await cover(tester, isMac: false);
      app.shelf
        ..buryUnannounced('a')
        ..announceBuried('a');
      await settle(tester);
      app.folders.nearestGate = null;
      gate.complete();
      await settle(tester);
      expect(find.text('page over'), findsOne);
      expect(editor.isMounted, isTrue);

      await uncover(tester, isMac: false);
      await goes(tester, editor);
      expect(
        find.text(AppLocalizationsEn().syncNoteDeletedElsewhere),
        findsOne,
      );
      expect(app.shelf.created, isEmpty);
      await tester.pump(const Duration(seconds: 5));
    });

    testNote('Open folder is over once the folder is there, the note beside '
        'it, or once the note was kept', (tester) async {
      app.folders
        ..known = FolderShelf.folder(editorFolder)
        ..above = [FolderShelf.folder('top'), FolderShelf.folder('mid')];
      await mount(tester);
      final editor = await app.openNote(tester, id: 'a');
      app.folders.refusesListeners = true;
      for (var i = 0; i < 3; i++) {
        menu(tester).onOpenFolder();
      }
      await settle(tester);
      tester.takeException();
      expect(editor.isMounted, isTrue);
      expect(app.shell.controller.stackOf(ShellColumn.list), hasLength(2));
      await expectFree(tester);

      // A section of the sidebar's instead, which would take its place.
      app.folders
        ..above = const []
        ..known = FolderShelf.folder('elsewhere')
        ..nearest = 'elsewhere';
      app.shelf.failsUpdates = true;
      await editor.type(tester, '!');
      menu(tester).onOpenFolder();
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      tester.takeException();
      expect(editor.isMounted, isTrue);
      await expectFree(tester);
      app.shelf.failsUpdates = false;
      await tester.pump(const Duration(seconds: 5));
    });
  });

  group('at rest', () {
    testNote('a hundred keystrokes have the menu bar read nothing beyond what '
        'the first turned', (tester) async {
      await mount(tester);
      for (final id in const ['a', null]) {
        final editor = await app.openNote(tester, id: id);
        await giveKeys(tester, editor, _Keys.text);
        await editor.type(tester, 'w');
        await settle(tester);
        final read = tellings();
        for (var i = 0; i < 100; i++) {
          await editor.type(tester, i % 6 == 5 ? ' ' : 'x');
        }
        expect(read(), 0, reason: '$id');
      }
    });

    testNote('a hundred steps of the caret have it read nothing', (
      tester,
    ) async {
      await mount(tester);
      final editor = await app.openNote(tester, id: 'a');
      await giveKeys(tester, editor, _Keys.text);
      textOf(editor).selection = caret(0, 0);
      await settle(tester);
      final read = tellings();
      for (var i = 0; i < 100; i++) {
        await tester.sendKeyEvent(
          i % 20 < 10
              ? LogicalKeyboardKey.arrowRight
              : LogicalKeyboardKey.arrowLeft,
          platform: 'macos',
        );
        await tester.pump();
      }
      expect(textOf(editor).selection.extentIndex, 0);
      expect(read(), 0);
    });
  });
}
