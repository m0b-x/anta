import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/controllers/vocabulary_suggestion_controller.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/auto_save_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/utils/vocabulary_matcher.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/markdown_preview_bloc_view.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';
import 'package:anta/widgets/note_editor_chrome.dart';
import 'package:anta/widgets/note_search_bar.dart';
import 'package:anta/widgets/shell_back_button.dart';
import 'package:anta/widgets/toolbar_ends.dart';
import 'package:anta/widgets/unified_app_bars.dart';
import 'package:anta/widgets/vocabulary_suggestion_bar.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/fake_share_service.dart';
import '../support/mac_layout_variant.dart';
import 'support/seated_editor_harness.dart';
import 'support/shell_harness.dart';

const Size _wide = Size(1280, 800);
const Size _narrow = Size(700, 480);

/// Where the window's own three buttons end, as the runner measures it.
const double _windowButtonsEnd = 79;

/// The chrome of a note in the Mac's columns, measured from the render tree in
/// the real font: `docs/macos-editor-spec.md` has every number.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SeatedEditorHarness app;

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
    app = await SeatedEditorHarness.open();
  });
  tearDownAll(() => app.close());

  final l10n = AppLocalizationsEn();
  const settle = SeatedEditorHarness.settle;
  final zoom = ValueNotifier<double>(1);

  setUp(() async {
    zoom.value = 1;
    await app.begin(notes: {'a': 'alpha', 'b': 'beta'});
  });

  void testNote(String name, WidgetTesterCallback body) =>
      testWidgets(name, (tester) async {
        try {
          await body(tester);
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });

  /// The Mac's window with the note [id] in its detail column, beside a list
  /// or [isAlone], the sidebar in place or [isFolded].
  Future<Editor> mount(
    WidgetTester tester, {
    Size surface = _wide,
    bool isDark = false,
    String locale = 'en',
    bool isAlone = false,
    bool isFolded = false,
    String? id = 'a',
  }) async {
    await app.pump(
      tester,
      surface: surface,
      list: isAlone ? null : const StubPage('list'),
      theme: isDark ? AppTheme.dark : AppTheme.light,
      locale: Locale(locale),
      leadingInset: const AlwaysStoppedAnimation(_windowButtonsEnd),
      builder: (context, child) => ValueListenableBuilder(
        valueListenable: zoom,
        builder: (context, scale, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        child: child,
      ),
    );
    app.shell.controller.isSidebarHidden.value = isFolded;
    await tester.pump();
    return app.openNote(tester, id: id);
  }

  /// Where the note's column stands, whose edges the numbers count from.
  Rect columnOf(Editor editor) {
    final box = editor.scaffold.context.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  final bar = find.byType(NoteAppBar);
  Finder inBar(Finder matching) => find.descendant(of: bar, matching: matching);
  Finder barButton(IconData glyph) =>
      inBar(find.widgetWithIcon(IconButton, glyph));
  final titleTarget = find.ancestor(
    of: find.descendant(of: bar, matching: find.byType(Text)),
    matching: find.descendant(of: bar, matching: find.byType(InkWell)),
  );
  final statusSlot = inBar(
    find.byKey(const ValueKey('note-app-bar-save-status')),
  );

  Finder hint(String words) => find.byWidgetPredicate(
    (widget) => widget is Tooltip && widget.message == words,
  );

  double scaledSizeOf(WidgetTester tester, Finder text) {
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: text, matching: find.byType(RichText)),
    );
    final first = paragraph.text.getSpanForPosition(
      const TextPosition(offset: 0),
    );
    return paragraph.textScaler.scale(
      first?.style?.fontSize ?? paragraph.text.style!.fontSize!,
    );
  }

  /// Turns the preview on in the settings, where it is off by default.
  Future<void> allowPreview(
    WidgetTester tester, {
    bool whenKeyboardHidden = false,
  }) async {
    await tester.runAsync(() async {
      final settings = await SettingsService.getInstance();
      await settings.setPreviewModeEnabled(true);
      await settings.setPreviewWhenKeyboardHidden(whenKeyboardHidden);
    });
    addTearDown(() async {
      final settings = await SettingsService.getInstance();
      await settings.setPreviewModeEnabled(false);
      await settings.setPreviewWhenKeyboardHidden(false);
    });
  }

  /// What the input method hands over for a pressed letter: nothing at all
  /// where no text has a connection to it.
  Future<void> press(WidgetTester tester, String letter) async {
    if (!tester.testTextInput.hasAnyClients) return;
    final state =
        tester.testTextInput.log
                .lastWhere((call) => call.method == 'TextInput.setEditingState')
                .arguments
            as Map;
    final client =
        (tester.testTextInput.log
                    .lastWhere((call) => call.method == 'TextInput.setClient')
                    .arguments
                as List)
            .first;
    final caret = state['selectionExtent'] as int;
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.textInput.name,
      SystemChannels.textInput.codec.encodeMethodCall(
        MethodCall('TextInputClient.updateEditingStateWithDeltas', [
          client,
          {
            'deltas': [
              {
                'oldText': state['text'],
                'deltaText': letter,
                'deltaStart': caret,
                'deltaEnd': caret,
                'selectionBase': caret + letter.length,
                'selectionExtent': caret + letter.length,
                'selectionAffinity': 'TextAffinity.downstream',
                'selectionIsDirectional': false,
                'composingBase': -1,
                'composingExtent': -1,
              },
            ],
          },
        ]),
      ),
      (_) {},
    );
    await tester.pump();
  }

  /// Clicks as a mouse does, which hovers first.
  Future<void> click(WidgetTester tester, Finder target) async {
    await tester.tap(target, kind: PointerDeviceKind.mouse);
    await tester.pump();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// The text with the keys and the caret after its second letter.
  Future<void> beginTyping(WidgetTester tester, Editor editor) async {
    editor.focusNode.requestFocus();
    await editor.moveCaret(tester, 2);
    await settle(tester);
    expect(editor.focusNode.hasFocus, isTrue);
  }

  group('the toolbar', () {
    testNote('has the numbers of the spec', (tester) async {
      await allowPreview(tester);
      final editor = await mount(tester);
      final column = columnOf(editor);

      final ground = tester.widget<Material>(
        inBar(find.byType(Material)).first,
      );
      expect(ground.color, AppTheme.light().colorScheme.surface);
      expect(ground.elevation, 0);
      expect(tester.getSize(bar), Size(column.width, 52));

      final title = find.text('Title of a');
      expect(tester.getTopLeft(title).dx, column.left + 22);
      expect(scaledSizeOf(tester, title), 15);
      expect(tester.widget<Text>(title).style!.fontWeight, FontWeight.w600);
      final target = tester.getRect(titleTarget);
      expect(target.height, 28);
      expect(target.left, column.left + 18);
      expect(target.right, tester.getRect(title).right + 4);
      expect(target.center.dy, column.top + 26);
      expect(
        tester.widget<InkWell>(titleTarget).borderRadius,
        BorderRadius.circular(6),
      );

      final slot = tester.getRect(
        find.descendant(of: statusSlot, matching: find.byType(SizedBox)).first,
      );
      expect(slot.size, const Size.square(14));
      expect(slot.left, tester.getRect(title).right + 8);

      final buttons = [
        Icons.visibility_outlined,
        Icons.share_outlined,
        Icons.more_vert,
      ].map(barButton).toList();
      var end = column.right - 12;
      for (final button in buttons.reversed) {
        final rect = tester.getRect(button);
        expect(rect.size, const Size.square(28));
        expect(rect.right, end);
        expect(rect.center.dy, column.top + 26);
        final glyph = find.descendant(of: button, matching: find.byType(Icon));
        expect(tester.getSize(glyph), const Size.square(18));
        end = rect.left - 4;
      }
      expect(inBar(find.byType(IconButton)), findsNWidgets(3));
    });

    testNote('hugs the title with the sign of a shared note, and its status '
        'follows the sign', (tester) async {
      await tester.pumpWidget(
        _barAlone(
          tester,
          width: 738,
          trailing: 0,
          shared: true,
          actions: const [],
        ),
      );
      final title = tester.getRect(find.text(_longTitle.substring(0, 12)));
      final sign = tester.getRect(find.byIcon(Icons.group_rounded));
      expect(sign.width, 10);
      expect(sign.left, title.right + 8);
      final status = tester.getRect(find.byIcon(Icons.cloud_done_outlined));
      expect(status.left, sign.right + 8);
      expect(status.width, 14);
    });

    // Its own room at the end, and the two it has once the window's search
    // field stands over the line: with the sidebar in place, and folded.
    for (final trailing in const [0.0, 220.0, 160.0]) {
      for (final scale in const [0.85, 1.0, 1.3, 2.0]) {
        testNote('gives way by its title alone, $trailing kept at its end, at '
            '$scale', (tester) async {
          await tester.pumpWidget(
            _barAlone(
              tester,
              width: 400,
              trailing: trailing,
              scale: scale,
              title: _longTitle,
              shared: true,
            ),
          );
          expect(tester.takeException(), isNull);
          final title = find.text(_longTitle);
          expect(tester.getRect(title).left, 22);
          expect(
            tester
                .renderObject<RenderParagraph>(
                  find.descendant(of: title, matching: find.byType(RichText)),
                )
                .didExceedMaxLines,
            isTrue,
          );
          expect(scaledSizeOf(tester, title), 15 * scale.clamp(0, 1.34));
          final sign = tester.getRect(find.byIcon(Icons.group_rounded));
          final status = tester.getRect(find.byIcon(Icons.cloud_done_outlined));
          expect(sign.left, tester.getRect(title).right + 8);
          expect(status.left, sign.right + 8);
          expect(status.width, 14);
          var end = 400 - (trailing == 0 ? 12.0 : trailing);
          for (final button
              in find.byType(IconButton).evaluate().toList().reversed) {
            final rect = tester.getRect(find.byWidget(button.widget));
            expect(rect.size, const Size.square(28));
            expect(rect.right, end);
            end = rect.left - 4;
          }
          expect(status.right, lessThanOrEqualTo(end));
          expect(tester.getRect(title).width, greaterThan(20));
        });
      }
    }

    testNote('says each status in words, on hover too, and by a glyph of '
        'full strength', (tester) async {
      final status = ValueNotifier(SaveStatus.saved);
      addTearDown(status.dispose);
      await tester.pumpWidget(
        _barAlone(tester, width: 738, trailing: 0, status: status),
      );
      final colors = AppTheme.light().colorScheme;
      for (final (value, words, color) in [
        (SaveStatus.saved, l10n.saveStateSaved, colors.onSurfaceVariant),
        (SaveStatus.saving, l10n.saveStateSaving, colors.tertiary),
        (SaveStatus.error, l10n.saveStateError, colors.error),
        (SaveStatus.unsaved, l10n.saveStateUnsaved, colors.primary),
      ]) {
        status.value = value;
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        final tip = hint(words);
        expect(tip, findsOneWidget);
        if (value == SaveStatus.unsaved) {
          final dot = find.descendant(
            of: tip,
            matching: find.byType(Container),
          );
          expect(tester.getSize(dot.first), const Size.square(8));
          final drawn = tester.widget<Container>(dot.first).decoration;
          expect((drawn! as BoxDecoration).color, color);
        } else {
          final glyph = tester.widget<Icon>(
            find.descendant(of: tip, matching: find.byType(Icon)),
          );
          expect(glyph.color, color);
          expect(glyph.size, 14);
        }
      }
    });

    testNote('has its title for a button that renames, and for plain text '
        'where nothing can be renamed', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_barAlone(tester, width: 738, trailing: 0));
      expect(
        tester.getSemantics(
          find.bySemanticsIdentifier(SemanticsIds.editorTitle),
        ),
        isSemantics(
          identifier: SemanticsIds.editorTitle,
          label: l10n.editTitle,
          value: _longTitle.substring(0, 12),
          isButton: true,
          isHeader: true,
          hasTapAction: true,
        ),
      );
      expect(hint(l10n.editTitle), findsOneWidget);

      await tester.pumpWidget(
        _barAlone(tester, width: 738, trailing: 0, isRenamable: false),
      );
      expect(titleTarget, findsNothing);
      expect(
        tester.getSemantics(
          find.bySemanticsIdentifier(SemanticsIds.editorTitle),
        ),
        isSemantics(
          label: _longTitle.substring(0, 12),
          isHeader: true,
          isButton: false,
          hasTapAction: false,
        ),
      );
      handle.dispose();
    });

    testNote('names a new note and an untitled one as the phone does', (
      tester,
    ) async {
      await mount(tester, id: null);
      expect(inBar(find.text(l10n.newNote)), findsOneWidget);
      app.shelf.put('untitled', 'text');
      await app.openNote(tester, id: 'untitled');
      expect(inBar(find.text(l10n.untitledNote)), findsOneWidget);
    });

    testNote('stands after the way back one level deeper', (tester) async {
      final editor = await mount(tester, isAlone: true);
      final column = columnOf(editor);
      final back = tester.getRect(
        find.descendant(
          of: find.byType(ShellBackButton),
          matching: find.byType(InkWell),
        ),
      );
      expect(column.width, 1039);
      expect(back.left, column.left + 8);
      expect(tester.getRect(titleTarget).left, back.right + 4);
    });

    testNote('starts after what the window keeps, the sidebar folded', (
      tester,
    ) async {
      final editor = await mount(tester, isFolded: true);
      // The list has the window's corner, so the note keeps its own 22.
      expect(
        tester.getTopLeft(inBar(find.text('Title of a'))).dx,
        columnOf(editor).left + 22,
      );
      await SeatedEditorHarness.unmount(tester);

      await ShellHarness(
        root: const Scaffold(
          appBar: NoteAppBar(title: 'Alone', onTitleTap: _nothing),
        ),
      ).pump(
        tester,
        surface: _narrow,
        leadingInset: const AlwaysStoppedAnimation(_windowButtonsEnd),
      );
      expect(
        tester.getTopLeft(inBar(find.text('Alone'))).dx,
        _windowButtonsEnd + ShellMetrics.sidebarShowExtent,
      );
    });

    testNote('shows a rename of the list, its dialog closed and open', (
      tester,
    ) async {
      await mount(tester);
      app.shelf.renameInList('a', 'Renamed there');
      await settle(tester);
      expect(inBar(find.text('Renamed there')), findsOneWidget);

      await click(tester, titleTarget);
      expect(find.byType(Dialog), findsOneWidget);
      app.shelf.renameInList('a', 'And once more');
      await settle(tester);
      expect(inBar(find.text('And once more')), findsOneWidget);
      expect(find.byType(Dialog), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(inBar(find.text('And once more')), findsOneWidget);
      expect(app.shelf.titleOf('a'), 'And once more');
    });

    testNote('leaves the keys, the caret and the selection in the text', (
      tester,
    ) async {
      await allowPreview(tester);
      final editor = await mount(tester);
      await beginTyping(tester, editor);

      // Beside the buttons: the bar itself.
      final edge = tester.getTopRight(titleTarget) + const Offset(80, 14);
      await tester.tapAt(edge, kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(editor.focusNode.hasFocus, isTrue);

      for (final button in [
        titleTarget,
        barButton(Icons.share_outlined),
        barButton(Icons.more_vert),
      ]) {
        await click(tester, button);
        expect(app.shell.controller.isInFront, isFalse);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);
        expect(app.shell.controller.isInFront, isTrue);
        expect(editor.focusNode.hasFocus, isTrue, reason: '$button');
        expect(editor.caret, 2);
      }
      await press(tester, 'x');
      expect(editor.text, 'alxpha');
    });
  });

  group('the preview', () {
    final off = barButton(Icons.visibility_outlined);
    final on = barButton(Icons.visibility);

    testNote('is a toggle that says its state, once the setting allows it', (
      tester,
    ) async {
      await mount(tester);
      expect(off, findsNothing);
      await SeatedEditorHarness.unmount(tester);

      await allowPreview(tester);
      await mount(tester);
      final handle = tester.ensureSemantics();
      final button = find.bySemanticsIdentifier(SemanticsIds.editorPreview);
      expect(off, findsOneWidget);
      expect(find.byTooltip(l10n.previewMarkdown), findsOneWidget);
      expect(tester.getSemantics(button), isSemantics(isSelected: false));
      final at = tester.getRect(off);

      await click(tester, off);
      expect(tester.getSemantics(button), isSemantics(isSelected: true));
      expect(find.byTooltip(l10n.previewMarkdown), findsOneWidget);
      expect(tester.getRect(on), at);
      final colors = AppTheme.light().colorScheme;
      final ground = tester.widget<Material>(
        find.descendant(of: on, matching: find.byType(Material)),
      );
      expect(ground.color, colors.secondaryContainer);
      expect(
        IconTheme.of(
          tester.element(inBar(find.byIcon(Icons.visibility))),
        ).color,
        colors.onSecondaryContainer,
      );
      handle.dispose();
    });

    testNote('is never shown for want of a keyboard', (tester) async {
      await allowPreview(tester, whenKeyboardHidden: true);
      final editor = await mount(tester);
      expect(off, findsOneWidget);
      expect(editor.isTextShown, isTrue);
      await beginTyping(tester, editor);
      await press(tester, 'x');
      expect(editor.isTextShown, isTrue);
      expect(editor.text, 'alxpha');
    });

    testNote('hides a text that no key and no paste changes, and gives it '
        'back its keys and its caret', (tester) async {
      await allowPreview(tester);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => switch (call.method) {
          'Clipboard.getData' => {'text': 'pasted'},
          'Clipboard.hasStrings' => {'value': true},
          _ => null,
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      Future<void> pressAll() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
        await press(tester, 'x');
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await press(tester, ' ');
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await settle(tester);
      }

      final editor = await mount(tester);
      await beginTyping(tester, editor);
      await click(tester, off);
      expect(editor.isTextShown, isFalse);
      await pressAll();
      expect(editor.text, 'alpha');

      // Whoever asks for them, and however.
      editor.focusNode.requestFocus();
      await tester.pump();
      await settle(tester);
      await pressAll();
      expect(editor.text, 'alpha');

      await click(tester, on);
      expect(editor.isTextShown, isTrue);
      expect(editor.focusNode.hasFocus, isTrue);
      expect(editor.caret, 2);
      await press(tester, 'x');
      expect(editor.text, 'alxpha');
    });

    testNote('leaves the keys where they were, the text having none', (
      tester,
    ) async {
      await allowPreview(tester);
      final editor = await mount(tester);
      editor.focusNode.unfocus();
      await settle(tester);
      await click(tester, off);
      await click(tester, on);
      expect(editor.focusNode.hasFocus, isFalse);
    });

    testNote('keeps the keys from the text when a find over it closes', (
      tester,
    ) async {
      await allowPreview(tester);
      final editor = await mount(tester);
      await beginTyping(tester, editor);
      await click(tester, off);
      await editor.openFind(tester);
      await settle(tester);
      await click(tester, find.byTooltip(l10n.closeSearch));
      expect(find.byTooltip(l10n.closeSearch), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await press(tester, 'x');
      expect(editor.text, 'alpha');
      expect(editor.focusNode.hasFocus, isFalse);

      await click(tester, on);
      await press(tester, 'x');
      expect(editor.text, 'alxpha');
    });
  });

  final row = find.byType(MarkdownBar);
  final text = find.byType(ModernEditorWrapper);
  final strips = find.descendant(
    of: row,
    matching: find.byType(MarkdownBarEdgeFade),
  );
  MarkdownBarEdgeFadeState stripAt(WidgetTester tester, int index) =>
      tester.state(strips.at(index));
  ScrollPosition positionOf(WidgetTester tester, Finder within) => tester
      .state<ScrollableState>(
        find.descendant(of: within, matching: find.byType(Scrollable)).first,
      )
      .position;
  Finder rowButtons({int? strip}) => find.descendant(
    of: strip == null ? row : strips.at(strip),
    matching: find.byType(IconButton),
  );

  /// Turns a wheel by [delta] with the pointer over the middle of [target].
  Future<void> wheel(WidgetTester tester, Finder target, Offset delta) async {
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(tester.getCenter(target)));
    await tester.sendEventToBinding(mouse.scroll(delta));
    await tester.pump();
    await tester.pump();
  }

  VocabularyCandidate candidate(String term, String list) =>
      VocabularyCandidate.of(
        term: term,
        vocabularyId: list,
        vocabularyName: list,
        vocabularySortOrder: 0,
        itemSortOrder: 0,
      );

  /// Opens a session of two lists' terms in the note's row.
  Future<void> suggest(WidgetTester tester) async {
    final suggestions = tester.widget<MarkdownBar>(row).suggestions!;
    suggestions.value = VocabularySuggestionSession(
      lineIndex: 0,
      start: 0,
      end: 2,
      suggestions: [
        candidate('Bench press', 'Exercises'),
        for (var i = 0; i < 8; i++) candidate('Bent-over row $i', 'Back day'),
      ],
      scopeNames: const ['Exercises', 'Back day'],
    );
    await tester.pump();
    await tester.pump();
  }

  /// The settings of the bar the user left, back to their defaults after.
  Future<void> setBar(
    WidgetTester tester, {
    double ratio = SettingsKeys.defaultToolbarShortcutRatio,
    bool isSplit = SettingsKeys.defaultToolbarSplitEnabled,
    bool showsStats = false,
  }) async {
    Future<void> store(double ratio, bool isSplit, bool showsStats) async {
      final settings = await SettingsService.getInstance();
      await settings.setToolbarShortcutRatio(ratio);
      await settings.setToolbarSplitEnabled(isSplit);
      await settings.setShowStatsBar(showsStats);
    }

    await tester.runAsync(() => store(ratio, isSplit, showsStats));
    addTearDown(
      () => store(
        SettingsKeys.defaultToolbarShortcutRatio,
        SettingsKeys.defaultToolbarSplitEnabled,
        false,
      ),
    );
  }

  group('the markdown bar', () {
    testNote('stands over the text, with the numbers of the spec', (
      tester,
    ) async {
      final editor = await mount(tester);
      final column = columnOf(editor);
      final colors = AppTheme.light().colorScheme;
      expect(
        tester.getRect(row),
        Rect.fromLTWH(column.left, column.top + 52, column.width, 37),
      );
      expect(tester.getRect(text).top, column.top + 89);
      expect(tester.getRect(text).bottom, column.bottom);
      expect(find.bySemanticsIdentifier(SemanticsIds.editorToolbar), findsOne);

      final ground =
          tester
                  .widget<Container>(
                    find
                        .descendant(of: row, matching: find.byType(Container))
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expect(ground.color, colors.surface);
      expect(
        ground.border,
        Border(bottom: BorderSide(color: colors.rowDivider)),
      );

      var left = column.left + 16;
      for (final button in rowButtons(strip: 0).evaluate()) {
        final rect = tester.getRect(find.byWidget(button.widget));
        expect(rect.size, const Size.square(28));
        expect(rect.left, left);
        expect(rect.top, column.top + 56);
        left = rect.right + 2;
      }
      expect(rowButtons(strip: 0).evaluate().length, greaterThan(10));
      final glyphs = find.descendant(
        of: strips.at(0),
        matching: find.byType(Icon),
      );
      expect(tester.getSize(glyphs.first), const Size.square(18));
      expect(tester.widget<Icon>(glyphs.first).color, colors.onSurfaceVariant);
      for (final letter in const ['B', 'I', 'H']) {
        final drawn = find.descendant(of: row, matching: find.text(letter));
        expect(scaledSizeOf(tester, drawn), 15);
        expect(
          tester.widget<Text>(drawn).style!.color,
          colors.onSurfaceVariant,
        );
      }

      final divider = tester.getRect(find.byType(MarkdownBarDivider));
      expect(divider.size, const Size(1, 16));
      expect(divider.left, tester.getRect(strips.at(0)).right + 6);
      expect(
        tester.getRect(rowButtons(strip: 1).first).left,
        divider.right + 6,
      );
      final undo = tester.widget<Icon>(
        find.descendant(of: strips.at(1), matching: find.byType(Icon)).first,
      );
      expect(undo.color, colors.onSurface.withValues(alpha: 0.38));
    });

    test('keeps its line over a bar that is docked under its text', () {
      final colors = AppTheme.light().colorScheme;
      expect(
        AppTheme.editorBarDecoration(colors).border,
        Border(top: BorderSide(color: colors.outlineVariant)),
      );
    });

    testWidgets('keeps that line on the Mac too, in the colour of the '
        'columns\'', (tester) async {
      final colors = AppTheme.light().colorScheme;
      expect(
        AppTheme.editorBarDecoration(colors).border,
        Border(top: BorderSide(color: colors.rowDivider)),
      );
    }, variant: const MacLayoutVariant());

    testNote('is a row of 36 and a line at every zoom, whatever stands in '
        'it', (tester) async {
      await allowPreview(tester);
      final editor = await mount(tester);
      final top = columnOf(editor).top + 89;
      for (final scale in const [0.85, 1.0, 1.3, 2.0]) {
        zoom.value = scale;
        await tester.pump();
        expect(tester.getSize(row).height, 37);
        expect(tester.getRect(text).top, top);

        await suggest(tester);
        expect(find.text('Bench press'), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(tester.getSize(row).height, 37);
        expect(tester.getRect(text).top, top);
        tester.widget<MarkdownBar>(row).suggestions!.dismiss();
        await tester.pump();

        await click(tester, barButton(Icons.visibility_outlined));
        expect(tester.getSize(row).height, 37);
        expect(tester.getRect(find.byType(MarkdownPreviewBlocView)).top, top);
        expect(
          find.descendant(of: row, matching: find.text('B')),
          findsNothing,
        );
        expect(strips, findsOneWidget);
        await click(tester, barButton(Icons.visibility));
      }
    });

    testNote('leaves its row to find, and the stats their place under it', (
      tester,
    ) async {
      await setBar(tester, showsStats: true);
      final editor = await mount(tester);
      final stats = tester.getRect(find.byType(NoteEditorStatsBar));
      expect(stats.top, columnOf(editor).top + 89);
      expect(tester.getRect(text).top, stats.bottom);

      await editor.openFind(tester);
      expect(row, findsNothing);
      expect(
        tester.getRect(find.byType(NoteSearchBar)).top,
        columnOf(editor).top + 52,
      );
    });

    testNote('gives each part the width it needs, or shares what there is', (
      tester,
    ) async {
      // Buttons of 28, 2 between them, and 16 at the row's edge.
      double needOf(int strip) =>
          rowButtons(strip: strip).evaluate().length * 30 - 2 + 16;
      Future<({double shortcuts, double tools, double needs, double column})>
      measure({
        Size surface = _wide,
        bool isAlone = false,
        double ratio = SettingsKeys.defaultToolbarShortcutRatio,
      }) async {
        await setBar(tester, ratio: ratio);
        final editor = await mount(
          tester,
          surface: surface,
          isAlone: isAlone,
          isFolded: isAlone,
        );
        expect(tester.takeException(), isNull);
        final sizes = (
          shortcuts: tester.getSize(strips.at(0)).width,
          tools: tester.getSize(strips.at(1)).width,
          needs: needOf(0),
          column: columnOf(editor).width,
        );
        expect(sizes.tools, lessThanOrEqualTo(needOf(1)));
        expect(sizes.shortcuts, lessThanOrEqualTo(sizes.needs));
        await SeatedEditorHarness.unmount(tester);
        return sizes;
      }

      final alone = await measure(isAlone: true);
      expect(alone.shortcuts, alone.needs);
      expect(alone.shortcuts + alone.tools + 13, lessThan(alone.column));

      final beside = await measure(surface: _narrow, ratio: 0.7);
      expect(beside.shortcuts, moreOrLessEquals((beside.column - 13) * 0.7));
      expect(
        beside.shortcuts + beside.tools + 13,
        moreOrLessEquals(beside.column),
      );

      // Less by the ratio than the tools leave free.
      final leftover = await measure(ratio: 0.3);
      expect(leftover.shortcuts, greaterThan((leftover.column - 13) * 0.3));
      expect(
        leftover.shortcuts + leftover.tools + 13,
        moreOrLessEquals(leftover.column),
      );
    });

    testNote('stands in one row as the user set it', (tester) async {
      await setBar(tester, isSplit: false);
      await mount(tester);
      expect(strips, findsOneWidget);
      final divider = tester.getRect(find.byType(MarkdownBarDivider));
      final before = tester.getRect(
        find.byWidget(
          rowButtons()
              .evaluate()
              .lastWhere(
                (button) =>
                    tester.getRect(find.byWidget(button.widget)).right <
                    divider.left,
              )
              .widget,
        ),
      );
      expect(divider.left - before.right, 6);
    });

    testNote('scrolls under a wheel, the part under the pointer alone', (
      tester,
    ) async {
      app.shelf.put('long', List.filled(80, 'line').join('\n'));
      final editor = await mount(tester, surface: _narrow, id: 'long');
      final shortcuts = positionOf(tester, strips.at(0));
      final tools = positionOf(tester, strips.at(1));
      expect(stripAt(tester, 0).fadesStart, isFalse);
      expect(stripAt(tester, 0).fadesEnd, isTrue);

      await wheel(tester, strips.at(0), const Offset(0, 40));
      expect(shortcuts.pixels, 40);
      expect(tools.pixels, 0);
      expect(stripAt(tester, 0).fadesStart, isTrue);
      final fade = tester.getSize(
        find
            .descendant(
              of: strips.at(0),
              matching: find.byWidgetPredicate(
                (box) =>
                    box is DecoratedBox &&
                    box.decoration is BoxDecoration &&
                    (box.decoration as BoxDecoration).gradient != null,
              ),
            )
            .first,
      );
      expect(fade.width, 16);

      await wheel(tester, strips.at(0), const Offset(25, 0));
      expect(shortcuts.pixels, 65);
      await wheel(tester, strips.at(1), const Offset(0, 30));
      expect(tools.pixels, 30);
      expect(shortcuts.pixels, 65);

      // At its end it still has the wheel, and the text none of it.
      await wheel(tester, strips.at(0), const Offset(0, 5000));
      expect(shortcuts.pixels, shortcuts.maxScrollExtent);
      expect(stripAt(tester, 0).fadesEnd, isFalse);
      await wheel(tester, strips.at(0), const Offset(0, 500));
      expect(shortcuts.pixels, shortcuts.maxScrollExtent);
      expect(editor.scrolled, 0);
    });

    testNote('keeps a wheel from what it lies on, at its end too', (
      tester,
    ) async {
      useMacLayout(tester, surface: const Size(400, 400));
      final under = ScrollController();
      addTearDown(under.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: ListView(
            controller: under,
            children: [
              const MarkdownBarEdgeFade(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: 500, height: 28),
                ),
              ),
              for (var i = 0; i < 40; i++) const SizedBox(height: 50),
            ],
          ),
        ),
      );
      await tester.pump();
      final strip = find.byType(MarkdownBarEdgeFade);
      for (final delta in const [
        Offset(0, 300),
        Offset(0, 300),
        Offset(9, 0),
      ]) {
        await wheel(tester, strip, delta);
        expect(under.offset, 0);
      }
      expect(positionOf(tester, strip).pixels, 100);
    });

    testNote('scrolls under two fingers on a trackpad', (tester) async {
      await mount(tester, surface: _narrow);
      final fingers = await tester.createGesture(
        kind: PointerDeviceKind.trackpad,
      );
      final at = tester.getCenter(strips.at(0));
      await fingers.panZoomStart(at);
      for (var x = -20.0; x >= -100; x -= 20) {
        await fingers.panZoomUpdate(at, pan: Offset(x, 0));
        await tester.pump();
      }
      await fingers.panZoomEnd();
      await tester.pumpAndSettle();
      expect(positionOf(tester, strips.at(0)).pixels, greaterThan(50));
      expect(positionOf(tester, strips.at(1)).pixels, 0);
    });

    testNote('leaves the caret and the keys in the text, its menu too', (
      tester,
    ) async {
      final editor = await mount(tester);
      await beginTyping(tester, editor);
      final heading = find.ancestor(
        of: find.descendant(of: row, matching: find.text('H')),
        matching: find.byType(IconButton),
      );
      Future<void> pressed(String expected) async {
        expect(editor.focusNode.hasFocus, isTrue);
        await press(tester, 'x');
        expect(editor.text, expected);
      }

      await click(tester, heading);
      final first = find.text(l10n.header1);
      expect(
        tester.getRect(find.text(l10n.headingBodyText)).top,
        greaterThan(tester.getRect(heading).bottom),
      );
      // Beside the menu.
      await tester.tapAt(const Offset(640, 700), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(first, findsNothing);
      await pressed('alxpha');

      await click(tester, heading);
      await click(tester, first);
      await tester.pumpAndSettle();
      await pressed('# alxxpha');

      await click(tester, barButton(Icons.more_vert));
      await tester.tapAt(const Offset(640, 700), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await pressed('# alxxxpha');
    });

    testNote('opens its heading menu under the button at every size', (
      tester,
    ) async {
      await mount(tester, surface: _narrow);
      for (final scale in const [1.0, 2.0]) {
        zoom.value = scale;
        await tester.pump();
        final heading = find.ancestor(
          of: find.descendant(of: row, matching: find.text('H')),
          matching: find.byType(IconButton),
        );
        await click(tester, heading);
        final surface = tester.getRect(
          find
              .ancestor(
                of: find.text(l10n.headingBodyText),
                matching: find.byType(Material),
              )
              .last,
        );
        expect(tester.takeException(), isNull);
        expect(
          surface.top,
          greaterThanOrEqualTo(tester.getRect(heading).bottom),
        );
        expect(surface.bottom, lessThanOrEqualTo(_narrow.height));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
    });

    testNote('opens the reordering in its row, growing down, and gives the '
        'keys back after', (tester) async {
      final editor = await mount(tester);
      await beginTyping(tester, editor);
      final column = columnOf(editor);
      tester
          .widget<IconButton>(
            find.descendant(
              of: row,
              matching: find.widgetWithIcon(IconButton, Icons.swap_horiz),
            ),
          )
          .onPressed!();
      await tester.pumpAndSettle();
      final panel = tester.getRect(row);
      expect(panel.top, column.top + 52);
      expect(panel.height, greaterThan(37));
      expect(tester.getRect(text).top, panel.bottom);
      final ground =
          tester
                  .widget<Container>(
                    find
                        .descendant(of: row, matching: find.byType(Container))
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expect((ground.border! as Border).bottom.width, 1);
      expect((ground.border! as Border).top, BorderSide.none);
      await press(tester, 'x');
      expect(editor.text, 'alpha');

      await click(tester, find.text(l10n.doneReordering));
      expect(tester.getSize(row).height, 37);
      expect(editor.focusNode.hasFocus, isTrue);
      expect(editor.caret, 2);
    });

    testNote('shows suggestions on one line each, in the same row', (
      tester,
    ) async {
      final editor = await mount(tester);
      final column = columnOf(editor);
      for (final (zoomed, scale) in const [(1.0, 1.0), (2.0, 1.5)]) {
        zoom.value = zoomed;
        await suggest(tester);
        final pills = find.descendant(
          of: find.byType(VocabularySuggestionBar),
          matching: find.byWidgetPredicate(
            (pill) => pill is Material && pill.shape is StadiumBorder,
          ),
        );
        final first = tester.getRect(pills.first);
        expect(first.height, 28);
        expect(first.left, column.left + 16);
        expect(first.top, column.top + 56);
        expect(tester.getRect(pills.at(1)).left, first.right + 8);

        final term = find.text('Bench press');
        final name = find.text('Exercises');
        expect(tester.getRect(term).left, first.left + 12);
        expect(tester.getRect(name).right, first.right - 12);
        expect(tester.getRect(name).left, tester.getRect(term).right + 6);
        expect(scaledSizeOf(tester, term), 13 * scale);
        expect(scaledSizeOf(tester, name), 11 * scale);

        final dismiss = tester.getRect(
          find.descendant(
            of: find.byType(VocabularySuggestionBar),
            matching: find.byType(IconButton),
          ),
        );
        expect(dismiss.size, const Size.square(28));
        expect(dismiss.right, column.right - 6);
      }
      final strip = find.descendant(
        of: find.byType(VocabularySuggestionBar),
        matching: find.byType(MarkdownBarEdgeFade),
      );
      await wheel(tester, strip, const Offset(0, 40));
      expect(positionOf(tester, strip).pixels, 40);
    });

    testNote('is not there on a note that is only read, whose line starts '
        'where its title does', (tester) async {
      OptimizedNoteEditorPage.shareService = () async => FakeShareService(
        availability: const ShareReady(
          ShareAudience(id: 'pair', displayName: 'Maria', members: []),
        ),
      );
      addTearDown(
        () => OptimizedNoteEditorPage.shareService = ShareService.getInstance,
      );
      final handle = tester.ensureSemantics();
      await mount(tester);
      final note = await app.shelf.getNoteMetadata('b');
      final editor = await app.openNote(
        tester,
        id: 'b',
        row: note!.copyWith(fromPartner: true),
      );
      final column = columnOf(editor);
      final read = find.bySemanticsIdentifier(SemanticsIds.sharedNoteLine);
      expect(row, findsNothing);
      expect(titleTarget, findsNothing);
      expect(statusSlot, findsNothing);
      expect(
        tester.widget<IconButton>(barButton(Icons.share_outlined)).onPressed,
        isNull,
      );
      expect(tester.getRect(text).top, column.top + 80);
      expect(
        tester
            .getRect(
              find.descendant(of: read, matching: find.byType(Row)).first,
            )
            .left,
        column.left + 22,
      );
      zoom.value = 2;
      await tester.pump();
      expect(tester.getRect(text).top, moreOrLessEquals(column.top + 97));
      handle.dispose();
    });
  });

  group('no overflow', () {
    for (final surface in const [_wide, _narrow]) {
      for (final (place, isAlone, isFolded) in const [
        ('beside a list', false, false),
        ('alone', true, false),
        ('with the sidebar folded', false, true),
      ]) {
        testNote('at ${surface.width.toInt()}, $place', (tester) async {
          await allowPreview(tester);
          for (final locale in const ['en', 'de', 'ro']) {
            for (final isDark in const [false, true]) {
              final editor = await mount(
                tester,
                surface: surface,
                isDark: isDark,
                locale: locale,
                isAlone: isAlone,
                isFolded: isFolded,
              );
              for (final scale in const [0.85, 1.0, 1.3, 2.0]) {
                zoom.value = scale;
                await tester.pump();
                await settle(tester);
                expect(
                  tester.takeException(),
                  isNull,
                  reason: '$locale, dark $isDark, zoom $scale',
                );
                final column = columnOf(editor);
                expect(tester.getSize(bar), Size(column.width, 52));
                expect(
                  tester.getRect(barButton(Icons.more_vert)).right,
                  column.right - 12,
                );
              }
              await SeatedEditorHarness.unmount(tester);
            }
          }
        });
      }
    }
  });
}

void _nothing() {}

const String _longTitle = 'Legs and back, the long version with every set';

/// The note's bar alone in the detail column of a window [width] wide there,
/// with [trailing] of its line kept for what stands over it.
Widget _barAlone(
  WidgetTester tester, {
  required double width,
  required double trailing,
  double scale = 1,
  String? title,
  bool shared = false,
  bool isRenamable = true,
  ValueListenable<SaveStatus>? status,
  List<Widget>? actions,
}) {
  useMacLayout(tester, surface: Size(width, 480));
  final shell = ShellController(root: const SizedBox.shrink());
  addTearDown(shell.dispose);
  final entry = shell.stackOf(ShellColumn.list).single;
  Widget button(IconData glyph) =>
      IconButton(icon: Icon(glyph), onPressed: _nothing);
  return MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: ShellSeat(
      seat: ColumnSeat(shell, ShellColumn.detail, entry),
      child: ToolbarEnds(
        trailing: trailing,
        child: Scaffold(
          appBar: PreferredSize(
            preferredSize: Size.fromHeight(AppBarMetrics.toolbarHeight),
            child: NoteAppBar(
              title: title ?? _longTitle.substring(0, 12),
              shared: shared,
              sharedLabel: 'Shared with Maria',
              saveStatusNotifier: status ?? ValueNotifier(SaveStatus.saved),
              onTitleTap: isRenamable ? _nothing : null,
              actions:
                  actions ??
                  [
                    button(Icons.visibility_outlined),
                    button(Icons.share_outlined),
                    button(Icons.more_vert),
                  ],
            ),
          ),
        ),
      ),
    ),
  );
}
