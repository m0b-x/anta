import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/font_constants.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/controllers/vocabulary_suggestion_controller.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/checkbox_toggle_info.dart';
import 'package:anta/models/dev_options.dart';
import 'package:anta/models/generator_config.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/auto_save_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/utils/vocabulary_matcher.dart';
import 'package:anta/widgets/editor_chunk_overlay.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/markdown_preview_bloc_view.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';
import 'package:anta/widgets/note_editor_chrome.dart';
import 'package:anta/widgets/note_overflow_menu.dart';
import 'package:anta/widgets/note_search_bar.dart';
import 'package:anta/widgets/overlay_snackbar.dart';
import 'package:anta/widgets/scroll_progress_indicator.dart';
import 'package:anta/widgets/shell_back_button.dart';
import 'package:anta/widgets/source_mapped_markdown_view.dart';
import 'package:anta/widgets/toolbar_ends.dart';
import 'package:anta/widgets/unified_app_bars.dart';
import 'package:anta/widgets/vocabulary_suggestion_bar.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/fake_share_service.dart';
import '../support/mac_layout_variant.dart';
import 'support/generator_sheet_robot.dart';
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
    await app.begin(
      notes: {
        'a': 'alpha',
        'b': 'beta',
        'empty': '',
        'prose': _prose,
        'long': [for (var i = 0; i < 80; i++) _paragraph(i)].join('\n'),
      },
    );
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
    Widget list = const StubPage('list'),
  }) async {
    await app.pump(
      tester,
      surface: surface,
      list: isAlone ? null : list,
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

  /// [mount] with a note that is a partner's, and so only read.
  Future<Editor> mountPartners(WidgetTester tester) async {
    OptimizedNoteEditorPage.shareService = () async => FakeShareService(
      availability: const ShareReady(
        ShareAudience(id: 'pair', displayName: 'Maria', members: []),
      ),
    );
    addTearDown(
      () => OptimizedNoteEditorPage.shareService = ShareService.getInstance,
    );
    await mount(tester);
    final note = await app.shelf.getNoteMetadata('b');
    return app.openNote(
      tester,
      id: 'b',
      row: note!.copyWith(fromPartner: true),
    );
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

  /// What the note's bar keeps free at its end: the window's search field's
  /// place beside a notes list, its own room elsewhere.
  double actionsEnd(WidgetTester tester) =>
      math.max(12, ToolbarEnds.of(tester.element(bar)).trailing);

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
      var end = column.right - actionsEnd(tester);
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
        testNote('gives way by its title once Share has gone, $trailing kept '
            'at its end, at $scale', (tester) async {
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
          expect(find.byIcon(Icons.share_outlined), findsNothing);
          expect(find.byType(IconButton), findsNWidgets(2));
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

    testNote('has Share from a column of 460 on, and its title the room of it '
        'before', (tester) async {
      final widths = <double, double>{};
      for (final width in const [400.0, 459.0, 460.0]) {
        await tester.pumpWidget(
          _barAlone(tester, width: width, trailing: 160, title: _longTitle),
        );
        expect(
          find.byIcon(Icons.share_outlined),
          width < 460 ? findsNothing : findsOneWidget,
          reason: '$width',
        );
        expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
        expect(find.byIcon(Icons.more_vert), findsOneWidget);
        widths[width] = tester.getSize(find.text(_longTitle)).width;
      }
      // A button of 28 and the 4 before it.
      expect(widths[459.0]! - widths[460.0]!, 32 - 1);
      expect(widths[459.0]! - widths[400.0]!, 59);
    });

    testNote('leaves Share to the menu after it in the narrowest window, which '
        'has it', (tester) async {
      await allowPreview(tester);
      await mount(tester, surface: _narrow, isFolded: true);
      expect(barButton(Icons.visibility_outlined), findsOneWidget);
      expect(barButton(Icons.share_outlined), findsNothing);

      await click(tester, barButton(Icons.more_vert));
      await tester.pumpAndSettle();
      await click(tester, find.text(l10n.shareNote));
      await tester.pumpAndSettle();
      expect(app.shell.controller.isInFront, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(app.shell.controller.isInFront, isTrue);

      // The same window made wide again.
      tester.view.physicalSize = _wide;
      await tester.pumpAndSettle();
      expect(barButton(Icons.share_outlined), findsOneWidget);
    });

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
          label: _longTitle.substring(0, 12),
          hint: l10n.editTitle,
          isButton: true,
          isHeader: true,
          hasTapAction: true,
        ),
      );
      final title = _longTitle.substring(0, 12);
      expect(hint('$title\n${l10n.editTitle}'), findsOneWidget);

      await tester.pumpWidget(
        _barAlone(tester, width: 738, trailing: 0, isRenamable: false),
      );
      expect(titleTarget, findsNothing);
      expect(hint(title), findsOneWidget);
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

    for (final isMac in const [true, false]) {
      group('and back ${isMac ? 'on the Mac' : 'on the phone'}:', () {
        final view = find.byType(SourceMappedMarkdownView);

        Future<Editor> mountLong(WidgetTester tester) async {
          await allowPreview(tester);
          if (isMac) return mount(tester, id: 'long');
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await app.pumpPhone(tester);
          return app.openNote(tester, id: 'long');
        }

        Future<void> toggle(WidgetTester tester, Editor editor) async {
          final wasText = editor.isTextShown;
          editor.togglePreview();
          await settle(tester);
          await tester.pump(const Duration(milliseconds: 500));
          await settle(tester);
          expect(editor.isTextShown, !wasText);
        }

        Future<void> readOn(WidgetTester tester, double pixels) async {
          final pointer = TestPointer(9, PointerDeviceKind.mouse)
            ..hover(tester.getCenter(view));
          await tester.sendEventToBinding(pointer.scroll(Offset(0, pixels)));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
        }

        /// Has a page come over the note and go again, and [meanwhile] run
        /// beneath it.
        Future<void> cover(
          WidgetTester tester, {
          void Function()? meanwhile,
        }) async {
          final navigator = AppNavigator.navigatorKey.currentState!;
          const page = StubPage('over');
          if (isMac) {
            app.shell.cover(page, from: ShellColumn.detail);
          } else {
            unawaited(
              navigator.push(MaterialPageRoute<void>(builder: (_) => page)),
            );
          }
          await settle(tester);
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.text('page over'), findsOne);
          meanwhile?.call();
          isMac ? unawaited(AppNavigator.goBack()) : navigator.pop();
          await settle(tester);
          await tester.pump(const Duration(milliseconds: 500));
          await settle(tester);
        }

        testNote('has the text as it was left, whichever line the caret is '
            'on', (tester) async {
          app.shelf.put('long', '${app.shelf.bodyOf('long')}\n');
          final editor = await mountLong(tester);
          for (final (line, offset) in const [
            (40, 3),
            (45, 60),
            (13, 0),
            (79, 5),
            (0, 2),
            // The empty one behind the last line break.
            (80, 0),
          ]) {
            await editor.moveCaret(tester, offset, line: line);
            await toggle(tester, editor);
            await toggle(tester, editor);
            expect((editor.caretLine, editor.caret), (line, offset));
            expect(editor.linesShown, contains(line));
          }
        });

        testNote('the empty line behind the last line break counts as the one '
            'before it', (tester) async {
          app.shelf.put('long', '${app.shelf.bodyOf('long')}\n');
          final editor = await mountLong(tester);
          await editor.moveCaret(tester, 0, line: 80);
          await toggle(tester, editor);
          await readOn(tester, 100000);
          await toggle(tester, editor);
          expect((editor.caretLine, editor.caret), (80, 0));
          expect(editor.linesShown, contains(80));

          await toggle(tester, editor);
          await readOn(tester, -100000);
          await toggle(tester, editor);
          expect(editor.caretLine, 0);
          expect(editor.linesShown, contains(0));
        });

        testNote('has a selection longer than the view at the end it was left '
            'at', (tester) async {
          final editor = await mountLong(tester);
          final text = tester
              .widget<ModernEditorWrapper>(find.byType(ModernEditorWrapper))
              .controller;
          for (final (from, to) in const [(3, 60), (70, 12)]) {
            final selection = text.selection = CodeLineSelection(
              baseIndex: from,
              baseOffset: 0,
              extentIndex: to,
              extentOffset: 5,
            );
            text.makeCursorCenterIfInvisible();
            await settle(tester);
            final shown = editor.linesShown.toList();
            expect(shown, contains(to));
            await toggle(tester, editor);
            await toggle(tester, editor);
            expect(text.selection, selection);
            expect(editor.linesShown, shown);
          }
        });

        testNote('has all of it though a box was ticked, which an undo takes '
            'back alone', (tester) async {
          app.shelf.put(
            'long',
            [
              for (var i = 0; i < 80; i++)
                i % 5 == 0 ? '- [ ] task $i' : _paragraph(i),
            ].join('\n'),
          );
          final editor = await mountLong(tester);
          await editor.type(tester, ' typed');
          await editor.moveCaret(tester, 7, line: 42);
          // Which brings the caret's line into the view.
          await toggle(tester, editor);
          await toggle(tester, editor);
          final before = editor.text;
          final shown = editor.linesShown.toList();

          await toggle(tester, editor);
          final box = before.indexOf('[ ] task 10');
          tester.widget<SourceMappedMarkdownView>(view).onCheckboxToggle!(
            CheckboxToggleInfo(start: box, end: box + 3, replacement: '[x]'),
          );
          await settle(tester);
          await toggle(tester, editor);
          expect(
            editor.text,
            before.replaceFirst('[ ] task 10', '[x] task 10'),
          );
          expect((editor.caretLine, editor.caret), (42, 7));
          expect(editor.linesShown, shown);

          await editor.undo(tester);
          expect(editor.text, before);
          expect((editor.caretLine, editor.caret), (42, 7));
        });

        testNote('has a box ticked where it stands in a note with another '
            'system\'s line ends, once it was read again', (tester) async {
          app.shelf.put('long', 'one\r\ntwo\r\n- [ ] three');
          final editor = await mountLong(tester);
          await toggle(tester, editor);
          await cover(
            tester,
            meanwhile: () => app.shelf.put(
              'long',
              'one\r\ntwo\r\n- [ ] three\r\n- [ ] four',
            ),
          );
          final box = find.descendant(
            of: view,
            matching: find.textContaining('☐'),
          );
          await tester.tap(box.last);
          await tester.pump(const Duration(milliseconds: 500));
          await settle(tester);
          expect(editor.text, 'one\ntwo\n- [ ] three\n- [x] four');

          await SeatedEditorHarness.outlastAutoSave(tester);
          expect(
            app.shelf.bodyOf('long')!.replaceAll('\r', ''),
            'one\ntwo\n- [ ] three\n- [x] four',
          );
        });

        testNote('has no box ticked for one that was drawn from a text of '
            'before, though another stands there by now', (tester) async {
          app.shelf.put('long', '- [ ] one');
          final editor = await mountLong(tester);
          await toggle(tester, editor);
          void tick() =>
              tester.widget<SourceMappedMarkdownView>(view).onCheckboxToggle!(
                const CheckboxToggleInfo(start: 2, end: 5, replacement: '[x]'),
              );
          await editor.replaceAll(tester, '- [ ] two\n- [ ] one');
          tick();
          await settle(tester);
          expect(editor.text, '- [ ] two\n- [ ] one');

          tick();
          await settle(tester);
          expect(editor.text, '- [x] two\n- [ ] one');
        });

        testNote('has no box ticked that is still on the screen as a merge '
            'brings another text', (tester) async {
          app.shelf.put('long', 'one\n- [ ] two');
          final editor = await mountLong(tester);
          await toggle(tester, editor);
          final box = tester.getCenter(
            find.descendant(of: view, matching: find.textContaining('☐')).last,
          );
          const theirs = 'Dear all, this is a letter\n- [ ] two';
          app.shelf.merge('long', theirs);
          // No frame between: what is drawn is the text of before.
          for (var i = 0; i < 200; i++) {
            await null;
          }
          expect(editor.text, theirs);
          await tester.tapAt(box);
          await tester.pump(const Duration(milliseconds: 500));
          await settle(tester);
          expect(editor.text, theirs);
        });

        testNote('has it by a second press while a long note still slides in', (
          tester,
        ) async {
          app.shelf.put(
            'long',
            [for (var i = 0; i < 800; i++) _paragraph(i)].join('\n'),
          );
          final editor = await mountLong(tester);
          await editor.moveCaret(tester, 7, line: 400);
          for (final frames in const [0, 3, 6, 11]) {
            editor.togglePreview();
            await tester.pump();
            for (var i = 0; i < frames; i++) {
              await tester.pump(const Duration(milliseconds: 16));
            }
            expect(editor.isTextShown, isFalse);
            await toggle(tester, editor);
            expect(
              (editor.caretLine, editor.caret),
              (400, 7),
              reason: 'after $frames frames',
            );
            expect(editor.linesShown, contains(400));
          }

          // Whoever goes on once it is there reads, and whoever puts a finger
          // on it, or has it elsewhere, before it has begun.
          for (final (how, stop) in [
            ('there', null),
            ('a finger', () => tester.tap(view)),
            (
              'a match',
              () async => tester
                  .state<SourceMappedMarkdownViewState>(view)
                  .scrollToSourceOffset(0),
            ),
            (
              'elsewhere',
              () async => tester
                  .state<SourceMappedMarkdownViewState>(view)
                  .scrollToEnd(),
            ),
          ]) {
            await editor.moveCaret(tester, 7, line: 400);
            if (stop == null) {
              await toggle(tester, editor);
            } else {
              editor.togglePreview();
              await tester.pump();
              await stop();
              await settle(tester);
            }
            await readOn(tester, 6000);
            await toggle(tester, editor);
            expect(editor.caretLine, isNot(400), reason: how);
            expect(editor.linesShown, contains(editor.caretLine));
          }
        });

        testNote('so it has after a look about, and goes along with who reads '
            'on', (tester) async {
          final editor = await mountLong(tester);
          // Past the start of the caret's block the line itself is still there.
          for (final (line, look) in const [(40, 40.0), (44, 180.0)]) {
            await editor.moveCaret(tester, 3, line: line);
            await toggle(tester, editor);
            await readOn(tester, look);
            await toggle(tester, editor);
            expect((editor.caretLine, editor.caret), (line, 3));
          }

          await toggle(tester, editor);
          await readOn(tester, 3000);
          await toggle(tester, editor);
          expect(editor.caretLine, inInclusiveRange(41, 79));
          expect(editor.linesShown, contains(editor.caretLine));
        });

        testNote('has the caret of a note that opened in its preview', (
          tester,
        ) async {
          final first = await mountLong(tester);
          await first.moveCaret(tester, 7, line: 40);
          await toggle(tester, first);
          await SeatedEditorHarness.unmount(tester);

          for (var i = 0; i < 2; i++) {
            final editor = await mountLong(tester);
            await SeatedEditorHarness.settleUntil(
              tester,
              () => !editor.isTextShown,
            );
            await tester.pump(const Duration(milliseconds: 500));
            if (i == 1) await toggle(tester, editor);
            expect((editor.caretLine, editor.caret), (40, 7));
            if (i == 1) expect(editor.linesShown, contains(40));
            await SeatedEditorHarness.unmount(tester);
          }
        });

        testNote('goes along with who had read on before the note was left', (
          tester,
        ) async {
          final first = await mountLong(tester);
          await first.moveCaret(tester, 7, line: 20);
          await toggle(tester, first);
          await readOn(tester, 3000);
          await SeatedEditorHarness.unmount(tester);

          final editor = await mountLong(tester);
          await SeatedEditorHarness.settleUntil(
            tester,
            () => !editor.isTextShown,
          );
          await tester.pump(const Duration(milliseconds: 500));
          await toggle(tester, editor);
          expect(editor.caretLine, inInclusiveRange(21, 79));
          expect(editor.linesShown, contains(editor.caretLine));
        });
      });
    }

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

    for (final (who, isInList) in const [
      ('the note', false),
      ('a list', true),
    ]) {
      testNote('switched off in the settings leaves the keys with $who that '
          'had them on the way there', (tester) async {
        final keys = FocusNode();
        addTearDown(keys.dispose);
        await allowPreview(tester);
        final editor = await mount(
          tester,
          list: Focus(focusNode: keys, child: const StubPage('list')),
        );
        await beginTyping(tester, editor);
        await click(tester, off);
        if (isInList) keys.requestFocus();
        await tester.pump();

        final navigator = AppNavigator.navigatorKey.currentState!;
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(builder: (_) => const StubPage('settings')),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.runAsync(() async {
          final settings = await SettingsService.getInstance();
          await settings.setPreviewModeEnabled(false);
        });
        navigator.pop();
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);

        expect(editor.isTextShown, isTrue);
        expect(keys.hasPrimaryFocus, isInList);
        expect(editor.focusNode.hasFocus, !isInList);
        await press(tester, 'x');
        expect(editor.text, isInList ? 'alpha' : 'alxpha');
        // Where they stayed with the list, a click in the note has them.
        editor.focusNode.requestFocus();
        await tester.pump();
        expect(editor.focusNode.hasFocus, isTrue);
      });
    }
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
      expect(fade.width, 28);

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

    testNote('leaves a wheel that turns up and down to a page it lies in', (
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
      final inStrip = positionOf(tester, strip);
      await wheel(tester, strip, const Offset(0, 10));
      expect((under.offset, inStrip.pixels), (10, 0));
      await wheel(tester, strip, const Offset(30, 10));
      expect((under.offset, inStrip.pixels), (10, 30));
      // Sideways at its end as well: that way is never the page's.
      await wheel(tester, strip, const Offset(300, 10));
      await wheel(tester, strip, const Offset(300, 10));
      expect((under.offset, inStrip.pixels), (10, 100));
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

    testNote('leaves them there through a click on a button that is off, and '
        'on the cross of the suggestions', (tester) async {
      final editor = await mount(tester);
      await beginTyping(tester, editor);
      final undo = find.descendant(
        of: row,
        matching: find.widgetWithIcon(IconButton, Icons.undo),
      );
      await tester.ensureVisible(undo);
      expect(tester.widget<IconButton>(undo).onPressed, isNull);
      await click(tester, undo);
      expect(editor.focusNode.hasFocus, isTrue);

      await suggest(tester);
      final dismiss = find.descendant(
        of: find.byType(VocabularySuggestionBar),
        matching: find.byType(IconButton),
      );
      await click(tester, dismiss);
      expect(dismiss, findsNothing);
      expect(editor.focusNode.hasFocus, isTrue);
      await press(tester, 'x');
      expect(editor.text, 'alxpha');
    });

    testNote('puts the suggestions away on Esc, once the text has nothing of '
        'its own to end', (tester) async {
      final editor = await mount(tester);
      await beginTyping(tester, editor);
      await suggest(tester);
      final suggestions = find.byType(VocabularySuggestionBar);
      final text = tester.widget<ModernEditorWrapper>(
        find.byType(ModernEditorWrapper),
      );
      text.controller.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 0,
        extentIndex: 0,
        extentOffset: 2,
      );
      await suggest(tester);
      expect(suggestions, findsOne);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(text.controller.selection.isCollapsed, isTrue);
      await suggest(tester);
      // Held down it ends the one thing it was pressed for.
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(suggestions, findsOne);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await settle(tester);
      expect(suggestions, findsOne);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(suggestions, findsNothing);
      expect(editor.focusNode.hasFocus, isTrue);
      await press(tester, 'x');
      expect(editor.text, 'alxpha');
    });

    testNote('leaves Esc to an input method while it composes', (tester) async {
      final editor = await mount(tester);
      await beginTyping(tester, editor);
      final text = tester.widget<ModernEditorWrapper>(
        find.byType(ModernEditorWrapper),
      );
      text.controller.value = text.controller.value.copyWith(
        composing: const TextRange(start: 0, end: 2),
      );
      await suggest(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byType(VocabularySuggestionBar), findsOne);
    });

    testNote('hears no Esc on the phone', (tester) async {
      await app.pumpPhone(tester);
      final editor = await app.openNote(tester, id: 'a');
      editor.focusNode.requestFocus();
      await tester.pump();
      await suggest(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byType(VocabularySuggestionBar), findsOne);
    });

    /// Whether each entry of the open menu can be told from the next: what
    /// it draws ends short of its edges.
    void expectAir(WidgetTester tester) {
      final entries = find.byWidgetPredicate((each) => each is PopupMenuItem);
      expect(entries, findsAtLeast(2));
      for (final entry in entries.evaluate()) {
        final box = tester.getRect(find.byWidget(entry.widget));
        final words = find.descendant(
          of: find.byWidget(entry.widget),
          matching: find.byType(RichText),
        );
        for (var i = 0; i < words.evaluate().length; i++) {
          final drawn = tester.getRect(words.at(i));
          expect(drawn.top - box.top, greaterThanOrEqualTo(4));
          expect(box.bottom - drawn.bottom, greaterThanOrEqualTo(4));
        }
      }
    }

    testNote('has air round every entry of its ⋮ menu at a zoom of 2.0', (
      tester,
    ) async {
      await mount(tester);
      zoom.value = 2;
      await tester.pump();
      await click(tester, find.byType(NoteOverflowMenu));
      expectAir(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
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
        expectAir(tester);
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

    testNote('reorders by a drag that a mouse starts at once, from chips of '
        'one height', (tester) async {
      await mount(tester);
      tester
          .widget<IconButton>(
            find.descendant(
              of: row,
              matching: find.widgetWithIcon(IconButton, Icons.swap_horiz),
            ),
          )
          .onPressed!();
      await tester.pumpAndSettle();
      final chips = find.descendant(
        of: find.byType(MarkdownBarReorderWrap).first,
        matching: find.byType(DragTarget<int>),
      );
      Rect at(int index) => tester.getRect(chips.at(index));
      String nameOf(int index) => tester
          .widget<Text>(
            find
                .descendant(of: chips.at(index), matching: find.byType(Text))
                .last,
          )
          .data!;
      for (final scale in const [1.0, 2.0]) {
        zoom.value = scale;
        await tester.pump();
        expect(
          {for (var i = 0; i < chips.evaluate().length; i++) at(i).height},
          hasLength(1),
          reason: 'zoom $scale',
        );
      }
      zoom.value = 1;
      await tester.pump();

      MouseCursor cursor() =>
          tester.binding.mouseTracker.debugDeviceActiveCursor(1)!;
      final names = [for (var i = 0; i < 3; i++) nameOf(i)];
      final mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        pointer: 1,
      );
      await mouse.addPointer(location: at(0).center);
      await tester.pump();
      expect(cursor(), SystemMouseCursors.grab);

      await mouse.down(at(0).center);
      await tester.pump();
      final goal = at(1).centerRight - const Offset(4, 0);
      for (final step in const [0.2, 0.6, 1.0]) {
        await mouse.moveTo(Offset.lerp(at(0).center, goal, step)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(cursor(), SystemMouseCursors.grabbing);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(
        [for (var i = 0; i < 3; i++) nameOf(i)],
        [names[1], names[0], names[2]],
      );
      expect(cursor(), SystemMouseCursors.grab);
      await mouse.removePointer();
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
      final handle = tester.ensureSemantics();
      final editor = await mountPartners(tester);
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

  group('the text', () {
    /// Sets the editor up as the settings page does, for one case.
    Future<void> set(
      WidgetTester tester,
      Future<void> Function(SettingsService) apply,
      Future<void> Function(SettingsService) restore,
    ) async {
      Future<void> write(Future<void> Function(SettingsService) change) async {
        final settings = await SettingsService.getInstance();
        await change(settings);
        // The font sizes wait for a pause that a case does not make.
        await settings.flushPendingWrites();
      }

      await tester.runAsync(() => write(apply));
      addTearDown(() => write(restore));
    }

    Future<void> setFontSize(WidgetTester tester, double size) => set(
      tester,
      (settings) => settings.setEditorFontSize(size),
      (settings) => settings.setEditorFontSize(FontConstants.defaultFontSize),
    );

    Future<void> showLineNumbers(WidgetTester tester) => set(
      tester,
      (settings) => settings.setShowLineNumbers(true),
      (settings) => settings.setShowLineNumbers(false),
    );

    final field = find.byType(CodeEditor);

    /// How far the first line stands from the column's left edge, its top and
    /// its wrap width's right edge, as the frame draws them.
    (double, double, double) insets(WidgetTester tester, Editor editor) {
      final column = columnOf(editor);
      final line = _linesDrawn(tester).first.rect;
      return (
        line.left - column.left,
        line.top - tester.getRect(field).top,
        column.right - line.right,
      );
    }

    Matcher near(double value) => moreOrLessEquals(value, epsilon: 1);

    for (final (place, surface, isAlone, isFolded, width, sides) in const [
      ('1280 beside a list', _wide, false, false, 738.0, [49.0, 22.0, 22.0]),
      ('1280 alone', _wide, true, false, 1039.0, [199.5, 103.5, 22.0]),
      ('700 beside a list', _narrow, false, false, 399.0, [22.0, 22.0, 22.0]),
      ('700 alone', _narrow, true, true, 700.0, [30.0, 22.0, 22.0]),
    ]) {
      testNote('is centred under its cap at $place', (tester) async {
        final editor = await mount(
          tester,
          surface: surface,
          isAlone: isAlone,
          isFolded: isFolded,
          id: 'prose',
        );
        expect(columnOf(editor).width, near(width));
        for (final (index, scale) in const [1.0, 1.3, 2.0].indexed) {
          zoom.value = scale;
          await tester.pump();
          await settle(tester);
          final (left, top, right) = insets(tester, editor);
          expect(left, near(sides[index]), reason: 'zoom $scale');
          expect(right, near(sides[index]), reason: 'zoom $scale');
          expect(top, 24, reason: 'zoom $scale');
          expect(
            tester.getRect(find.byType(ScrollProgressIndicator)).right,
            columnOf(editor).right,
          );
        }
        zoom.value = 0.85;
        await tester.pump();
        await settle(tester);
        final (left, _, right) = insets(tester, editor);
        expect([left, right], [near(sides[0]), near(sides[0])]);
      });
    }

    testNote('grows its cap with the font of the settings', (tester) async {
      await setFontSize(tester, 20);
      final editor = await mount(tester, isAlone: true, id: 'prose');
      final (left, _, right) = insets(tester, editor);
      expect([left, right], [near(119.5), near(119.5)]);
    });

    testNote('ends 72 over the window\'s bottom edge, more than a message '
        'takes there', (tester) async {
      final editor = await mount(tester, id: 'long');
      await editor.scrollTo(tester, editor.scrollable);
      // The lines out of sight are counted at one row until they are drawn.
      await editor.scrollTo(tester, editor.scrollable);
      expect(
        columnOf(editor).bottom - _linesDrawn(tester).last.rect.bottom,
        near(72),
      );
      editor.tapWikiLink('Nowhere');
      final message = find.descendant(
        of: find.byType(OverlaySnackbarBody),
        matching: find.byType(PhysicalModel),
      );
      await SeatedEditorHarness.settleUntil(
        tester,
        () => message.evaluate().isNotEmpty,
      );
      await tester.pump();
      expect(
        tester.getRect(message).top,
        greaterThan(_linesDrawn(tester).last.rect.bottom),
      );
    });

    testNote('stands at the left beside its line numbers', (tester) async {
      await showLineNumbers(tester);
      for (final (isAlone, right) in const [(true, 367.0), (false, 66.0)]) {
        final editor = await mount(tester, isAlone: isAlone, id: 'prose');
        final column = columnOf(editor);
        final numbers = tester.getRect(find.byType(DefaultCodeLineNumber));
        expect(numbers.left - column.left, 16);
        final line = _linesDrawn(tester).first.rect;
        expect(line.left - numbers.right, 16);
        expect(column.right - line.right, near(right));
        await SeatedEditorHarness.unmount(tester);
      }
      zoom.value = 1.3;
      final editor = await mount(tester, id: 'prose');
      final (_, _, right) = insets(tester, editor);
      expect(right, near(22));
    });

    testNote('has its preview at the same left edge', (tester) async {
      await allowPreview(tester);
      await set(
        tester,
        (settings) => settings.setPreviewFontSize(20),
        (settings) =>
            settings.setPreviewFontSize(FontConstants.defaultFontSize),
      );
      final editor = await mount(tester, isAlone: true, id: 'prose');
      final (left, _, _) = insets(tester, editor);
      editor.togglePreview();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(editor.isTextShown, isFalse);
      final drawn = tester.getRect(
        find
            .descendant(
              of: find.byType(MarkdownPreviewBlocView),
              matching: find.byType(RichText),
            )
            .first,
      );
      expect(drawn.left - columnOf(editor).left, near(left));
    });

    testNote('has the blocks of the developer options under it', (
      tester,
    ) async {
      final options = DevOptions.instance
        ..developerModeUnlocked = true
        ..showChunkIndicators = true
        ..colorMarkdownBlocks = true;
      addTearDown(
        () => options
          ..colorMarkdownBlocks = false
          ..showChunkIndicators = false
          ..developerModeUnlocked = false,
      );
      final editor = await mount(tester, isAlone: true, id: 'prose');
      final overlay = tester.widget<EditorChunkOverlay>(
        find.byType(EditorChunkOverlay),
      );
      final (left, top, right) = insets(tester, editor);
      expect(overlay.editorPadding.left, near(left));
      expect(overlay.editorPadding.top, near(top));
      expect(overlay.editorPadding.right, near(right));
    });

    for (final (place, isAlone, scale, isNumbered) in const [
      ('a wide column', true, 1.0, false),
      ('a narrow column', false, 1.0, false),
      ('a narrow column, zoomed in', false, 2.0, false),
      ('a wide column, beside line numbers', true, 1.0, true),
      ('a narrow column, beside line numbers', false, 1.0, true),
    ]) {
      testNote('breaks a paste where it breaks a line in $place', (
        tester,
      ) async {
        // The reflow keeps 2 px in hand, and the letters of the test font are
        // all as wide as the font is high: at 16 a row could fill the 640, at
        // 15 the 300 beside line numbers.
        await setFontSize(tester, 14);
        if (isNumbered) await showLineNumbers(tester);
        zoom.value = scale;
        await mount(
          tester,
          surface: isAlone ? _wide : _narrow,
          isAlone: isAlone,
          id: 'prose',
        );
        final drawn = _linesDrawn(tester).single.rowsOf(_prose);
        expect(drawn.length, greaterThan(2));
        await SeatedEditorHarness.unmount(tester);

        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async => call.method == 'Clipboard.getData'
              ? <String, Object?>{'text': _prose}
              : null,
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        final editor = await mount(
          tester,
          surface: isAlone ? _wide : _narrow,
          isAlone: isAlone,
          id: 'empty',
        );
        tester.widget<MarkdownBar>(find.byType(MarkdownBar)).onPaste!();
        await settle(tester);
        expect(editor.text.split('\n').map((line) => line.trim()), drawn);
        for (final line in _linesDrawn(tester)) {
          expect(line.rowCount, 1);
        }
      });
    }

    testNote('takes a click in either margin', (tester) async {
      final editor = await mount(tester, isAlone: true, id: 'long');
      final column = columnOf(editor);
      final third = _linesDrawn(tester)[2].rect;

      await tester.tapAt(
        Offset(column.left + 60, third.top + 5),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      expect(editor.focusNode.hasFocus, isTrue);
      expect(editor.caretLine, 2);
      expect(editor.caret, 0);

      await tester.tapAt(
        Offset(column.right - 60, third.bottom - 5),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      expect(editor.caretLine, 2);
      expect(editor.caret, _paragraph(2).length);
    });

    testNote('keeps its state, its caret and the line at its top through a '
        'resize and a fold', (tester) async {
      final editor = await mount(tester, id: 'long');
      final state = tester.state(field);
      await beginTyping(tester, editor);
      await editor.scrollTo(tester, 2000);
      int topLine() {
        final edge = tester.getRect(field).top;
        return _linesDrawn(
          tester,
        ).firstWhere((line) => line.rect.bottom > edge).index;
      }

      final top = topLine();
      expect(top, greaterThan(10));
      final width = _linesDrawn(tester).first.rect.width;

      Future<void> expectKept(String reason) async {
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.state(field), same(state), reason: reason);
        expect(editor.caret, 2, reason: reason);
        expect(editor.caretLine, 0, reason: reason);
        expect(editor.focusNode.hasFocus, isTrue, reason: reason);
        expect(topLine(), top, reason: reason);
      }

      app.shell.controller.isSidebarHidden.value = true;
      await expectKept('folded');
      tester.view.physicalSize = _narrow * tester.view.devicePixelRatio;
      await expectKept('narrow');
      expect(_linesDrawn(tester).first.rect.width, lessThan(width));
      tester.view.physicalSize = _wide * tester.view.devicePixelRatio;
      await expectKept('wide again');
      app.shell.controller.isSidebarHidden.value = false;
      await expectKept('unfolded');
    });

    testNote('keeps its state, its caret and the line at its top through a '
        'zoom and a step of the font', (tester) async {
      final editor = await mount(tester, id: 'long');
      final state = tester.state(field);
      await editor.scrollTo(tester, 900);
      await tester.pump();
      // High enough up to stay in sight at every size: the page brings a
      // caret that a step of the font put out of it to the middle.
      await tester.tapAt(
        _linesDrawn(tester).elementAt(2).rect.topLeft + const Offset(40, 5),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      final caret = (editor.caretLine, editor.caret);
      final view = tester.getRect(field);
      int topLine() => _linesDrawn(
        tester,
      ).firstWhere((line) => line.rect.bottom > view.top).index;
      final top = topLine();
      expect(top, greaterThan(30));

      Future<void> expectKept(String reason) async {
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.state(field), same(state), reason: reason);
        expect((editor.caretLine, editor.caret), caret, reason: reason);
        expect(editor.focusNode.hasFocus, isTrue, reason: reason);
        expect(topLine(), top, reason: reason);
      }

      for (final scale in const [1.3, 2.0, 1.0, 0.85, 1.0]) {
        zoom.value = scale;
        await tester.pump();
        await expectKept('zoom $scale');
      }
      for (final step in const [Icons.text_increase, Icons.text_decrease]) {
        tester
            .widget<IconButton>(
              find.descendant(
                of: row,
                matching: find.widgetWithIcon(IconButton, step),
              ),
            )
            .onPressed!();
        await tester.pump();
        await expectKept('$step');
        final line = _linesDrawn(
          tester,
        ).singleWhere((line) => line.index == caret.$1).rect;
        expect(line.bottom, greaterThan(view.top), reason: '$step');
        expect(line.top, lessThan(view.bottom), reason: '$step');
      }
    });
  });

  group('the Generator', () {
    // A finder by id asks for the semantics, which are on in a case alone.
    late final panel = find.bySemanticsIdentifier(SemanticsIds.panel);

    /// The panel over the note [id], opened with the caret after the second
    /// letter of its text, whose series is two lines, "set 1" and "set 2".
    Future<(Editor, GeneratorSheetRobot)> open(
      WidgetTester tester, {
      Size surface = _wide,
      GeneratorConfig config = const GeneratorConfig(
        beforeText: 'set {n}',
        middle: GeneratorMiddle.none,
        count: 2,
      ),
    }) async {
      await tester.runAsync(() async {
        final settings = await SettingsService.getInstance();
        await settings.setGeneratorConfig(config);
      });
      final editor = await mount(tester, surface: surface);
      await beginTyping(tester, editor);
      editor.openGenerator();
      final robot = GeneratorSheetRobot(tester);
      await SeatedEditorHarness.settleUntil(tester, () => robot.isOpen);
      await tester.pumpAndSettle();
      return (editor, robot);
    }

    Future<void> commandReturn(WidgetTester tester) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
    }

    for (final (surface, height) in const [(_wide, 720.0), (_narrow, 400.0)]) {
      testNote('has its rows at the foot of its panel while a text is typed, '
          'at ${surface.width.toInt()}', (tester) async {
        final (_, robot) = await open(tester, surface: surface);
        final card = tester.getRect(panel);
        expect(card.size, Size(480, height));
        expect(robot.previewPinned, isTrue);
        expect(robot.stripShown, isFalse);
        expect(robot.barShown, isFalse);

        await robot.focus(SemanticsIds.generatorBefore);
        expect(robot.stripShown, isTrue);
        expect(robot.barShown, isTrue);
        expect(tester.getRect(robot.dock).bottom, card.bottom);
        await robot.tapShortcut('default_bold', kind: PointerDeviceKind.mouse);
        expect(robot.hasFocus(SemanticsIds.generatorBefore), isTrue);
        expect(robot.textIn(SemanticsIds.generatorBefore), contains('**'));

        await robot.done();
        expect(robot.stripShown, isFalse);
        expect(robot.barShown, isFalse);
        expect(robot.previewPinned, isTrue);
      });
    }

    testNote('lays itself out for the room of the frame it is drawn in', (
      tester,
    ) async {
      final (_, robot) = await open(tester);
      await robot.focus(SemanticsIds.generatorBefore);
      final preview = robot.carrier(SemanticsIds.generatorPreview);
      final seen = <(bool, bool, bool)>{};
      Object look() => (
        robot.previewPinned,
        robot.stripShown,
        robot.barShown,
        tester.getRect(preview),
        tester.getRect(panel),
      );

      Future<void> expectSteady(String reason) async {
        await tester.pump();
        expect(tester.takeException(), isNull, reason: reason);
        final first = look();
        seen.add((robot.previewPinned, robot.stripShown, robot.barShown));
        // Over the form where that keeps its least, and only there.
        final form = tester.getRect(
          find
              .descendant(
                of: robot.sheet,
                matching: find.byType(SingleChildScrollView),
              )
              .first,
        );
        final least = FormMetrics.generatorPinnedMinBody(
          TextScaler.linear(zoom.value),
        );
        final taken = tester.getSize(preview).height + 2 * FormMetrics.bodyTop;
        expect(
          form.height,
          robot.previewPinned
              ? greaterThanOrEqualTo(least)
              : lessThan(least + taken),
          reason: reason,
        );
        await tester.pump();
        expect(look(), first, reason: reason);
        await tester.pump();
        expect(look(), first, reason: reason);
      }

      for (final scale in const [1.0, 1.3, 2.0, 1.0]) {
        zoom.value = scale;
        for (final height in const [
          800.0,
          620.0,
          ShellMetrics.windowMinHeight,
        ]) {
          tester.view.physicalSize = Size(1280, height);
          await expectSteady('zoom $scale, $height high');
        }
        expect(seen, {(true, true, true)}, reason: 'room for all of it');
        // Lower than a window gets, where the room is what decides.
        for (var height = 470.0; height > 320; height -= 10) {
          tester.view.physicalSize = Size(1280, height);
          await expectSteady('zoom $scale, $height high');
        }
        expect(seen, contains((false, true, true)), reason: 'zoom $scale');
        seen.clear();
      }
    });

    testNote('inserts by its keys, from a field of it, at the caret of the '
        'note', (tester) async {
      final (editor, robot) = await open(tester);
      await robot.focus(SemanticsIds.generatorAfter);
      await robot.type(SemanticsIds.generatorAfter, '!');
      await commandReturn(tester);
      await SeatedEditorHarness.settleUntil(tester, () => !robot.isOpen);
      await settle(tester);

      expect(editor.text, 'al\nset 1!\nset 2!\npha');
      expect(editor.focusNode.hasFocus, isTrue);
      await press(tester, 'x');
      expect(editor.text, 'al\nset 1!\nset 2!x\npha');
    });

    for (final (place, id, text) in const [
      ('a number', SemanticsIds.generatorCount, 'al\nset 1\npha'),
      ('no field', null, 'al\nset 1\nset 2\npha'),
    ]) {
      testNote('takes its keys from $place', (tester) async {
        final (editor, robot) = await open(tester);
        if (id != null) await robot.type(id, '1');
        await commandReturn(tester);
        await SeatedEditorHarness.settleUntil(tester, () => !robot.isOpen);
        await settle(tester);
        expect(editor.text, text);
      });
    }

    testNote('inserts once for keys that are held, or pressed again while it '
        'goes, and breaks no line of the note', (tester) async {
      final (editor, robot) = await open(tester);
      const inserted = 'al\nset 1\nset 2\npha';
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 20));
      // Let go and pressed again, the panel on its way out.
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await SeatedEditorHarness.settleUntil(tester, () => !robot.isOpen);
      await settle(tester);
      expect(editor.text, inserted);

      await editor.replaceAll(tester, 'alpha');
      await beginTyping(tester, editor);
      editor.openGenerator();
      await SeatedEditorHarness.settleUntil(tester, () => robot.isOpen);
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await SeatedEditorHarness.settleUntil(tester, () => !robot.isOpen);
      await settle(tester);
      expect(editor.focusNode.hasFocus, isTrue);
      for (var repeat = 0; repeat < 3; repeat++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
        await tester.pump(const Duration(milliseconds: 80));
      }
      // The return held on without the ⌘ that made it a command.
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(editor.text, inserted);

      // The next press is the text's own again.
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await commandReturn(tester);
      await settle(tester);
      expect(editor.text, isNot(inserted));
      expect(editor.text.split('\n'), hasLength(5));
    });

    testNote('takes nothing by its keys while Insert is off', (tester) async {
      final (editor, robot) = await open(
        tester,
        // Every seventh day from today, and only those that fall on tomorrow's
        // weekday.
        config: GeneratorConfig(
          step: 7,
          weekdays: {DateTime.now().weekday % DateTime.daysPerWeek + 1},
        ),
      );
      expect(robot.canInsert, isFalse);
      await commandReturn(tester);
      await tester.pumpAndSettle();
      expect(robot.isOpen, isTrue);
      expect(editor.text, 'alpha');
    });

    for (final (name, leave) in <(String, Future<void> Function(WidgetTester))>[
      ('Escape', (tester) => tester.sendKeyEvent(LogicalKeyboardKey.escape)),
      ('its cross', (tester) => GeneratorSheetRobot(tester).close()),
    ]) {
      testNote('keeps what was configured through $name, and the note the '
          'keys', (tester) async {
        final (editor, robot) = await open(tester);
        await robot.type(SemanticsIds.generatorBefore, 'round {n}');
        await robot.done();
        await leave(tester);
        await SeatedEditorHarness.settleUntil(tester, () => !robot.isOpen);
        await settle(tester);
        expect(editor.text, 'alpha');
        expect(editor.focusNode.hasFocus, isTrue);
        expect(editor.caret, 2);

        editor.openGenerator();
        await SeatedEditorHarness.settleUntil(tester, () => robot.isOpen);
        await tester.pumpAndSettle();
        expect(robot.textIn(SemanticsIds.generatorBefore), 'round {n}');
      });
    }
  });

  group('a message', () {
    final message = find.byType(OverlaySnackbarBody);
    final box = find.descendant(
      of: message,
      matching: find.byType(PhysicalModel),
    );

    Future<Editor> say(
      WidgetTester tester, {
      Size surface = _wide,
      bool isFolded = false,
    }) async {
      final editor = await mount(tester, surface: surface, isFolded: isFolded);
      await beginTyping(tester, editor);
      editor.tapWikiLink('Nowhere');
      await SeatedEditorHarness.settleUntil(
        tester,
        () => message.evaluate().isNotEmpty,
      );
      await tester.pump();
      return editor;
    }

    void expectAtTheFoot(WidgetTester tester, Editor editor) {
      final column = columnOf(editor);
      final at = tester.getRect(box);
      expect(at.bottom, column.bottom - 16);
      expect(at.center.dx, moreOrLessEquals(column.center.dx));
      expect(at.left, greaterThanOrEqualTo(column.left + 16));
      expect(at.right, lessThanOrEqualTo(column.right - 16));
    }

    testNote('is at the foot of the note, and stays there as its column '
        'moves', (tester) async {
      final editor = await say(tester);
      expectAtTheFoot(tester, editor);
      app.shell.controller.isSidebarHidden.value = true;
      await tester.pumpAndSettle(const Duration(milliseconds: 20));
      expectAtTheFoot(tester, editor);
      tester.view.physicalSize = _narrow * tester.view.devicePixelRatio;
      await tester.pump();
      await tester.pump();
      expectAtTheFoot(tester, editor);
    });

    testNote('leaves the keys and the caret in the text when it is closed', (
      tester,
    ) async {
      final editor = await say(tester);
      await tester.tap(
        find.descendant(of: message, matching: find.byIcon(Icons.close)),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      expect(message, findsNothing);
      expect(editor.focusNode.hasFocus, isTrue);
      expect(editor.caret, 2);
    });

    testNote('of a paste that was broken stands there too, and a click '
        'beside it is the text\'s', (tester) async {
      final editor = await mount(tester, id: 'empty');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.getData'
            ? <String, Object?>{'text': _prose}
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      tester.widget<MarkdownBar>(find.byType(MarkdownBar)).onPaste!();
      await settle(tester);
      expect(message, findsOneWidget);
      expectAtTheFoot(tester, editor);

      final line = _linesDrawn(tester).first.rect;
      await tester.tapAt(
        line.topLeft + const Offset(-10, 5),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      expect((editor.caretLine, editor.caret), (0, 0));
    });

    testNote('stands over a panel that lies over the note, and closes there', (
      tester,
    ) async {
      final editor = await mount(tester);
      editor.openGenerator();
      final robot = GeneratorSheetRobot(tester);
      await SeatedEditorHarness.settleUntil(tester, () => robot.isOpen);
      await tester.pumpAndSettle();
      app.shelf.merge('a', 'theirs');
      await SeatedEditorHarness.settleUntil(
        tester,
        () => message.evaluate().isNotEmpty,
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(l10n.syncNoteUpdatedElsewhere), findsOneWidget);
      final close = find.descendant(
        of: message,
        matching: find.byIcon(Icons.close),
      );
      expect(close.hitTestable(), findsOneWidget);
      await tester.tap(close, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 500));
      expect(message, findsNothing);
      expect(robot.isOpen, isTrue);
    });

    for (final (how, isSeated) in const [
      ('for another', true),
      ('by the way back over the window', false),
    ]) {
      testNote('of a title that is taken outlives a note that is left $how', (
        tester,
      ) async {
        final Editor editor;
        if (isSeated) {
          editor = await mount(tester);
        } else {
          await app.pump(tester, surface: _wide, seated: false);
          editor = await app.openNote(tester, id: 'a');
        }
        app.shelf.takenTitles.add('Taken');
        await editor.rename(tester, 'Taken');
        if (isSeated) {
          await app.pickNote(tester, id: 'b');
        } else {
          await tester.tap(find.bySemanticsIdentifier(SemanticsIds.navBack));
        }
        await SeatedEditorHarness.settleUntil(tester, () => !editor.isMounted);
        await settle(tester);
        expect(app.shelf.titleOf('a'), 'Title of a');
        expect(find.text(l10n.noteTitleAlreadyExists('Taken')), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        expect(message, findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      });
    }

    testNote('about a note that is not mine to change is there as well', (
      tester,
    ) async {
      final editor = await mountPartners(tester);
      tester
          .widget<ModernEditorWrapper>(find.byType(ModernEditorWrapper))
          .onReadOnlyTaskTap!();
      await tester.pump();
      await tester.pump();
      expect(message, findsOneWidget);
      expectAtTheFoot(tester, editor);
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
                  column.right - actionsEnd(tester),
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

const String _prose =
    'Warm up on the rower first and do not skip it again, then five sets of '
    'squats with a long rest between them, the bar no heavier than last week, '
    'because the knee still speaks up on the way down and there is no hurry '
    'at all. After that two easy sets on the bench, a walk home through the '
    'park, and something warm to eat before it gets late, with the numbers '
    'written down while they are still fresh and nothing left to remember.';

String _paragraph(int index) => 'Line $index: ${_prose.substring(0, 200)}';

/// A line of the note as its frame draws it: where its paragraph was laid
/// out, whose width is the one it wraps at.
class _DrawnLine {
  _DrawnLine(this.index, this.paragraph, Offset at)
    : rect = at & Size(paragraph.width, paragraph.height);

  final int index;
  final ui.Paragraph paragraph;
  final Rect rect;

  int get rowCount => paragraph.computeLineMetrics().length;

  /// The rows [text], which this line holds, was wrapped into.
  List<String> rowsOf(String text) {
    final rows = <TextRange>{
      for (var at = 0; at < text.length; at++)
        paragraph.getLineBoundary(TextPosition(offset: at)),
    };
    return [for (final row in rows) row.textInside(text).trim()];
  }
}

/// The lines the editor drew in this frame, read off its own painting: the
/// render object keeps its paragraphs to itself.
List<_DrawnLine> _linesDrawn(WidgetTester tester) {
  final editor = tester.renderObject(find.byType(CodeEditor));
  final shown = CodeFieldRenderForTesting.of(editor).displayedLineIndices;
  late RenderBox field;
  void visit(RenderObject child) {
    if (child.runtimeType.toString() == '_CodeFieldRender') {
      field = child as RenderBox;
    } else {
      child.visitChildren(visit);
    }
  }

  editor.visitChildren(visit);
  final canvas = TestRecordingCanvas();
  field.paint(TestRecordingPaintingContext(canvas), Offset.zero);
  final origin = field.localToGlobal(Offset.zero);
  final drawn = canvas.invocations
      .map((recorded) => recorded.invocation)
      .where((call) => call.memberName == #drawParagraph)
      .toList();
  return [
    for (final (index, call) in drawn.indexed)
      _DrawnLine(
        shown[index],
        call.positionalArguments[0] as ui.Paragraph,
        origin + (call.positionalArguments[1] as Offset),
      ),
  ];
}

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
                    SpareBarAction(child: button(Icons.share_outlined)),
                    button(Icons.more_vert),
                  ],
            ),
          ),
        ),
      ),
    ),
  );
}
