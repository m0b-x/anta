import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/services/auto_save_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/shell_back_button.dart';
import 'package:anta/widgets/toolbar_ends.dart';
import 'package:anta/widgets/unified_app_bars.dart';

import '../goldens/support/golden_fonts.dart';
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
    return paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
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
