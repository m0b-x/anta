import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/utils/re_editor_search_controller.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/focus_ring.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';
import 'package:anta/widgets/note_match_list_sheet.dart';
import 'package:anta/widgets/note_search_bar.dart';
import 'package:anta/widgets/overlay_snackbar.dart';
import 'package:anta/widgets/source_mapped_markdown_view.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/fake_share_service.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';
import 'support/seated_editor_harness.dart';
import 'support/shell_harness.dart';

/// Windows whose detail column, beside a list, is 860 and 399 wide.
const Size _wide = Size(1402, 800);
const Size _narrow = Size(700, 480);

/// Find and replace in a note of the Mac's columns: the bar measured from the
/// render tree in the real font (`docs/macos-editor-spec.md` §4), and every
/// road into it, through it and out of it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SeatedEditorHarness app;
  final l10n = AppLocalizationsEn();
  const settle = SeatedEditorHarness.settle;
  final zoom = ValueNotifier<double>(1);

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
    app = await SeatedEditorHarness.open();
  });
  tearDownAll(() => app.close());

  setUp(() async {
    zoom.value = 1;
    await app.begin(
      notes: {
        'squats': _squats,
        'rows': 'row 3x10\nrow 4x8',
        'long': _long,
        'near': _near,
        'tall': _tall,
        'many': List.filled(1001, 'x').join(' '),
        'forms': _forms,
        'one': _one,
        'last': '# Title\n\n$_one',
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

  Future<Editor> mount(
    WidgetTester tester, {
    String id = 'squats',
    Size surface = _wide,
    bool isDark = false,
    String locale = 'en',
  }) async {
    await app.pump(
      tester,
      surface: surface,
      theme: isDark ? AppTheme.dark : AppTheme.light,
      locale: Locale(locale),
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
    await mount(tester, id: 'rows');
    final note = await app.shelf.getNoteMetadata('squats');
    return app.openNote(
      tester,
      id: 'squats',
      row: note!.copyWith(fromPartner: true),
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

  final bar = find.byType(NoteSearchBar);
  final text = find.byType(CodeEditor);
  Finder inBar(Finder matching) => find.descendant(of: bar, matching: matching);
  Finder button(IconData glyph) => inBar(
    find.ancestor(of: find.byIcon(glyph), matching: find.byType(IconButton)),
  );
  Finder pill(IconData glyph) => inBar(
    find
        .ancestor(of: find.byIcon(glyph), matching: find.byType(DecoratedBox))
        .first,
  );
  final previous = button(Icons.keyboard_arrow_up_rounded);
  final next = button(Icons.keyboard_arrow_down_rounded);
  final options = button(Icons.tune_rounded);
  final close = button(Icons.close_rounded);
  final chip = inBar(
    find.ancestor(
      of: find.byWidgetPredicate(
        (widget) =>
            widget is CircularProgressIndicator ||
            widget is Text &&
                RegExp(r'^[ \d]+(/\d+\+?)?$').hasMatch(widget.data ?? ''),
      ),
      matching: find.byType(Material),
    ),
  ).first;

  // The text stands behind the preview as well.
  final editorOfNote = find.byType(ModernEditorWrapper, skipOffstage: false);
  ReEditorSearchController searchOf(WidgetTester tester) =>
      tester.widget<ModernEditorWrapper>(editorOfNote).searchController;

  /// Lends the search its isolate, then draws what it found.
  Future<void> found(WidgetTester tester) async {
    await tester.pump();
    await SeatedEditorHarness.settleUntil(
      tester,
      () => !searchOf(tester).isSearchPending,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
  }

  /// Lends the search after a change of the text its isolate.
  Future<void> searched(WidgetTester tester) async {
    await SeatedEditorHarness.settleUntil(
      tester,
      () => searchOf(tester).findController!.isUpToDate,
    );
    await settle(tester);
  }

  /// The words of the bar's first field, whatever its hint says by then.
  Finder fieldAt(int index) => inBar(find.byType(TextField)).at(index);

  /// What the note says over its text, that something was replaced say.
  final message = find.byType(OverlaySnackbarBody);

  Future<void> look(WidgetTester tester, String words) async {
    await tester.enterText(fieldAt(0), words);
    await found(tester);
  }

  /// Whether a screen reader was told since it was last asked for.
  bool saysItWentRound(WidgetTester tester) => tester.takeAnnouncements().any(
    (said) => said.message == l10n.wrappedToFirstMatch,
  );

  Future<void> click(WidgetTester tester, Finder target) async {
    await tester.tap(target, kind: PointerDeviceKind.mouse);
    await tester.pump();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> choose(WidgetTester tester, String option) async {
    await click(tester, options);
    await click(tester, find.text(option));
    await found(tester);
  }

  Rect columnOf(Editor editor) {
    final box = editor.scaffold.context.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  double scaledSizeOf(WidgetTester tester, Finder words) {
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: words, matching: find.byType(RichText)),
    );
    return paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
  }

  group('the bar', () {
    testNote('has the numbers of the spec', (tester) async {
      final editor = await mount(tester);
      final column = columnOf(editor);
      expect(column.width, 860);
      final colors = AppTheme.light().colorScheme;
      await editor.openFind(tester);
      await look(tester, 'squat');

      expect(
        tester.getRect(bar),
        Rect.fromLTWH(column.left, column.top + 52, column.width, 37),
      );
      final ground =
          tester
                  .widget<Container>(inBar(find.byType(Container)).first)
                  .decoration!
              as BoxDecoration;
      expect(ground.color, colors.surface);
      expect(
        ground.border,
        Border(bottom: BorderSide(color: colors.rowDivider)),
      );

      final field = pill(Icons.search_rounded);
      final fieldRect = tester.getRect(field);
      expect(
        fieldRect,
        Rect.fromLTWH(column.left + 16, column.top + 56, 320, 28),
      );
      final fill =
          tester.widget<DecoratedBox>(field).decoration as BoxDecoration;
      expect(fill.color, colors.surfaceContainerHigh);
      expect(fill.borderRadius, BorderRadius.circular(14));

      final glyph = tester.getRect(inBar(find.byIcon(Icons.search_rounded)));
      expect(glyph.width, 14);
      expect(glyph.left, fieldRect.left + 10);
      final words = tester.getRect(inBar(find.byType(EditableText)));
      expect(words.left, glyph.right + 6);
      expect(
        words.center.dy,
        moreOrLessEquals(fieldRect.center.dy, epsilon: 0.5),
      );
      final typed = tester.widget<EditableText>(
        inBar(find.byType(EditableText)),
      );
      expect(typed.style.fontSize, 13);
      expect(typed.style.color, colors.onSurface);

      final count = tester.getRect(chip);
      expect(count.height, 20);
      expect(count.right, fieldRect.right - 4);
      expect(count.center.dy, fieldRect.center.dy);

      var left = fieldRect.right + 4;
      for (final control in [previous, next, options]) {
        final rect = tester.getRect(control);
        expect(rect, Rect.fromLTWH(left, column.top + 56, 28, 28));
        left = rect.right + 2;
      }
      expect(
        tester.getRect(close),
        Rect.fromLTWH(column.right - 16 - 28, column.top + 56, 28, 28),
      );
      for (final glyph in const [
        Icons.keyboard_arrow_up_rounded,
        Icons.keyboard_arrow_down_rounded,
        Icons.tune_rounded,
        Icons.close_rounded,
      ]) {
        final icon = inBar(find.byIcon(glyph));
        expect(tester.getSize(icon), const Size.square(18), reason: '$glyph');
        expect(
          tester.widget<Icon>(icon).color ??
              IconTheme.of(tester.element(icon)).color,
          colors.onSurfaceVariant,
          reason: '$glyph',
        );
        // And what the pointer raises behind it is of that colour too.
        final button = find.ancestor(
          of: icon,
          matching: find.byType(IconButton),
        );
        expect(
          tester.widget<IconButton>(button).color,
          colors.onSurfaceVariant,
          reason: '$glyph',
        );
      }
      expect(
        find.bySemanticsIdentifier(SemanticsIds.editorFindField),
        findsOne,
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.editorFindCount),
        findsOne,
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.editorFindClose),
        findsOne,
      );
    });

    testNote('gives way by its field alone in a narrow column', (tester) async {
      final editor = await mount(tester, surface: _narrow);
      final column = columnOf(editor);
      expect(column.width, 399);
      await editor.openFind(tester);
      final field = tester.getRect(pill(Icons.search_rounded));
      expect(field.left, column.left + 16);
      expect(field.width, 243);
      expect(tester.getRect(close).right, column.right - 16);
      expect(tester.getRect(options).right, tester.getRect(close).left - 4);
    });

    testNote('counts in a chip of four states that keeps its width while it '
        'looks', (tester) async {
      final editor = await mount(tester);
      final colors = AppTheme.light().colorScheme;
      await editor.openFind(tester);
      final field = tester.getRect(pill(Icons.search_rounded));
      expect(
        find.bySemanticsIdentifier(SemanticsIds.editorFindCount),
        findsNothing,
      );
      expect(tester.widget<IconButton>(next).onPressed, isNull);

      await look(tester, 'squat');
      expect(inBar(find.text('1/3')), findsOne);
      expect(scaledSizeOf(tester, find.text('1/3')), 11);
      final label = tester.widget<Text>(find.text('1/3')).style!;
      expect(label.color, colors.onSurfaceVariant);
      expect(label.fontFeatures, const [FontFeature.tabularFigures()]);
      expect(tester.widget<Material>(chip).color, colors.surface);
      expect(
        tester.widget<Material>(chip).borderRadius,
        BorderRadius.circular(10),
      );
      expect(tester.widget<IconButton>(next).onPressed, isNotNull);
      final counted = tester.getRect(chip);

      await tester.enterText(fieldAt(0), 'squats');
      await tester.pump();
      expect(searchOf(tester).isSearchPending, isTrue);
      expect(tester.widget<Material>(chip).color, Colors.transparent);
      expect(
        tester.getSize(inBar(find.byType(CircularProgressIndicator))),
        const Size.square(12),
      );
      expect(tester.getRect(chip), counted);
      expect(tester.widget<IconButton>(next).onPressed, isNotNull);

      await found(tester);
      expect(
        tester.widget<Text>(inBar(find.text('0'))).style!.color,
        colors.onErrorContainer,
      );
      expect(tester.widget<Material>(chip).color, colors.errorContainer);
      expect(tester.getSize(chip).height, 20);
      for (final arrow in [previous, next]) {
        expect(tester.widget<IconButton>(arrow).onPressed, isNull);
      }
      expect(tester.getRect(pill(Icons.search_rounded)), field);
    });

    testNote('counts past nine and past a thousand in one room, both numbers '
        'whole', (tester) async {
      final editor = await mount(tester, id: 'many');
      await editor.openFind(tester);
      await look(tester, 'x');
      expect(inBar(find.text('1/1001')), findsOne);
      final room = tester.getRect(chip);
      for (var i = 0; i < 9; i++) {
        await tester.tap(next);
        await tester.pump();
      }
      expect(inBar(find.text('10/1001')), findsOne);
      expect(tester.getRect(chip), room);
      for (var i = 0; i < 10; i++) {
        await tester.tap(previous);
        await tester.pump();
      }
      expect(inBar(find.text('1001/1001')), findsOne);
      expect(tester.getRect(chip), room);
    });

    for (final (how, act) in <(String, Future<void> Function(WidgetTester))>[
      ('a click', (tester) => tester.tap(chip, kind: PointerDeviceKind.mouse)),
      ('a long press', (tester) => tester.longPress(chip)),
    ]) {
      testNote('opens the list of matches by $how on the count, its number '
          'field ready', (tester) async {
        final editor = await mount(tester);
        await editor.openFind(tester);
        await look(tester, 'squat');

        await act(tester);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        final list = find.byType(NoteMatchListSheet);
        expect(list, findsOne);
        final number = find.descendant(
          of: list,
          matching: find.byType(EditableText),
        );
        expect(
          tester.widget<EditableText>(number.first).focusNode.hasFocus,
          isTrue,
        );
        await tester.enterText(number.first, '3');
        await tester.testTextInput.receiveAction(TextInputAction.go);
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));
        expect(list, findsNothing);
        expect(inBar(find.text('3/3')), findsOne);
        expect(
          tester.widget<TextField>(fieldAt(0)).focusNode!.hasFocus,
          isTrue,
        );
      });
    }

    testNote('takes the place of the markdown bar in one frame and gives it '
        'back in one, its strips where they were', (tester) async {
      await mount(tester, surface: _narrow);
      final strip = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(MarkdownBar),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      strip.position.jumpTo(60);
      await tester.pump();
      final place = tester.getRect(find.byType(MarkdownBar));
      final under = tester.getRect(text);

      AppCommands.instance.invoke(AppCommandId.findInNote);
      await tester.pump();
      expect(tester.getRect(bar), place);
      expect(tester.getRect(text), under);
      expect(find.byType(MarkdownBar), findsNothing);

      await tester.pump();
      await tester.tap(close);
      await tester.pump();
      expect(bar, findsNothing);
      expect(tester.getRect(find.byType(MarkdownBar)), place);
      expect(tester.getRect(text), under);
      expect(strip.mounted, isTrue);
      expect(strip.position.pixels, 60);
    });

    testNote('moves the text of a note that is only read by its own row, and '
        'has no replacement there', (tester) async {
      final editor = await mountPartners(tester);
      final under = tester.getRect(text).top;
      final line = tester.getRect(find.byType(SharedReadOnlyLine));
      await editor.openFind(tester);
      expect(tester.getRect(bar).height, 37);
      expect(
        tester.getRect(bar).top,
        moreOrLessEquals(line.bottom, epsilon: 1),
      );
      expect(tester.getRect(text).top, under + 37);
      await click(tester, options);
      expect(find.text(l10n.matchCase), findsOne);
      expect(find.text(l10n.findAndReplace), findsNothing);
    });

    testNote('closes by its ✕ with a query in it', (tester) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await tester.tap(find.byTooltip(l10n.closeSearch));
      await tester.pump();
      expect(bar, findsNothing);
      expect(searchOf(tester).isSearching, isFalse);
      expect(editor.text, _squats);
    });

    testNote('shows the line of the focus around each of its controls', (
      tester,
    ) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await choose(tester, l10n.findAndReplace);
      final primary = AppTheme.light().colorScheme.primary;
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );

      // A button draws the line as its own outline, the rest have it over
      // them from the ring that is nearest around them.
      bool isLined(Finder control) {
        if (tester.widget(control) is ButtonStyleButton ||
            tester.widget(control) is IconButton) {
          final shape = tester
              .widget<Material>(
                find
                    .descendant(of: control, matching: find.byType(Material))
                    .first,
              )
              .shape;
          return shape is OutlinedBorder &&
              shape.side.color == primary &&
              shape.side.width == 2;
        }
        final ring = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find
                    .ancestor(of: control, matching: find.byType(FocusRing))
                    .first,
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        final line = (ring.decoration as BoxDecoration).border;
        return line is Border &&
            line.top.color == primary &&
            line.top.width == 2;
      }

      final replaceOne = inBar(find.widgetWithText(OutlinedButton, 'Replace'));
      final replaceAll = inBar(find.widgetWithText(OutlinedButton, 'All'));
      final stops = <String, Finder>{
        'query': inBar(find.byIcon(Icons.search_rounded)),
        'replacement': inBar(find.byIcon(Icons.find_replace_rounded)),
        'count': inBar(find.text('1/3')),
        'previous': previous,
        'next': next,
        'options': options,
        'close': close,
        'replace': replaceOne,
        'all': replaceAll,
      };
      for (final MapEntry(key: name, value: control) in stops.entries) {
        // In the order ⇥ goes through them.
        expect(isLined(control), isTrue, reason: name);
        for (final other in stops.entries) {
          if (other.key == name) continue;
          expect(isLined(other.value), isFalse, reason: '${other.key}, $name');
        }
        await _tab(tester);
      }
    });

    testNote('has its options in a menu as the Mac\'s others, and a dot while '
        'one is on', (tester) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      final dot = find.descendant(
        of: options,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
        ),
      );
      expect(dot, findsNothing);

      await click(tester, options);
      final labels = [
        l10n.findAndReplace,
        l10n.matchCase,
        l10n.wholeWord,
        l10n.useRegex,
      ];
      var top = double.negativeInfinity;
      for (final label in labels) {
        final row = find.ancestor(
          of: find.text(label),
          matching: find.byType(InkWell),
        );
        // As wide as the longest words ask for, up to the Mac's widest menu:
        // in this suite's boxes for letters they ask for more.
        expect(tester.getSize(row.first), const Size(280, 28), reason: label);
        expect(tester.getRect(row.first).top, greaterThan(top));
        top = tester.getRect(row.first).top;
        expect(scaledSizeOf(tester, find.text(label)), 13);
        expect(
          tester.getSemantics(find.text(label)).getSemanticsData(),
          isSemantics(hasCheckedState: true, isChecked: false),
        );
      }
      expect(find.byIcon(Icons.check_rounded), findsNothing);

      // By keys: down to Match case, and taken.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 500));
      await found(tester);
      expect(searchOf(tester).caseSensitive, isTrue);
      expect(dot, findsOne);

      await click(tester, options);
      expect(find.byIcon(Icons.check_rounded), findsOne);
      expect(
        tester.getSemantics(find.text(l10n.matchCase)).getSemanticsData(),
        isSemantics(hasCheckedState: true, isChecked: true),
      );
      expect(tester.getSize(dot), const Size.square(6));

      // The second row says for itself that it is there.
      await click(tester, find.text(l10n.matchCase));
      await found(tester);
      await choose(tester, l10n.findAndReplace);
      expect(tester.getRect(bar).height, 74);
      expect(dot, findsNothing);
    });
  });

  group('the replacement', () {
    testNote('is a second row that moves the text once, with the numbers of '
        'the spec', (tester) async {
      final editor = await mount(tester);
      final column = columnOf(editor);
      final under = tester.getRect(text).top;
      await editor.openFind(tester);
      await look(tester, 'squat');
      expect(tester.getRect(text).top, under);

      await choose(tester, l10n.findAndReplace);
      expect(tester.getRect(bar).height, 74);
      expect(tester.getRect(text).top, under + 37);
      final field = tester.getRect(pill(Icons.find_replace_rounded));
      expect(
        field,
        Rect.fromLTWH(column.left + 16, column.top + 52 + 37 + 4, 320, 28),
      );
      expect(
        tester.getSemantics(fieldAt(1)).rect.size,
        tester.getSize(fieldAt(1)),
      );
      final one = inBar(find.widgetWithText(OutlinedButton, 'Replace'));
      final all = inBar(find.widgetWithText(OutlinedButton, 'All'));
      expect(tester.getRect(one).left, field.right + 8);
      expect(tester.getRect(one).height, 28);
      expect(tester.getRect(all).left, tester.getRect(one).right + 4);
      expect(tester.getRect(all).height, 28);
      for (final button in [one, all]) {
        final label = find.descendant(of: button, matching: find.byType(Text));
        expect(
          tester.getRect(label).left,
          moreOrLessEquals(tester.getRect(button).left + 12, epsilon: 1),
        );
        expect(scaledSizeOf(tester, label), 13);
        expect(
          tester
              .renderObject<RenderParagraph>(
                find.descendant(of: label, matching: find.byType(RichText)),
              )
              .text
              .style!
              .fontWeight,
          FontWeight.w500,
        );
      }

      await tester.enterText(fieldAt(1), 'press');
      await click(tester, all);
      await found(tester);
      expect(editor.text, _squats.replaceAll('squat', 'press'));
      expect(tester.getRect(bar).height, 74);
      expect(tester.getRect(text).top, under + 37);
      final said = find.text(l10n.replacedCount(3));
      expect(said, findsOne);
      expect(tester.getRect(said).left, greaterThan(column.left));
      expect(tester.getRect(said).bottom, greaterThan(column.bottom - 120));

      await tester.tap(close);
      await tester.pump();
      expect(tester.getRect(text).top, under);
      await tester.pump(const Duration(seconds: 5));
    });

    testNote('and the query say their names with words in them as well, and '
        'All what it replaces', (tester) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await choose(tester, l10n.findAndReplace);
      for (final (index, name, words) in [
        (0, l10n.findInNote, 'squat'),
        (1, l10n.replaceWith, 'press'),
      ]) {
        SemanticsData spoken() =>
            tester.getSemantics(fieldAt(index)).getSemanticsData();
        expect(spoken(), isSemantics(isTextField: true, label: name));
        await tester.enterText(fieldAt(index), words);
        await found(tester);
        expect(
          spoken(),
          isSemantics(isTextField: true, label: name, value: words),
        );
      }
      for (final (label, spoken) in [
        (l10n.replaceOne, 'Replace'),
        (l10n.replaceAll, 'Replace all'),
      ]) {
        final button = inBar(find.widgetWithText(OutlinedButton, label));
        expect(tester.getSemantics(button).label, spoken);
      }
    });

    testNote('is not there over a preview, whose keys the query takes', (
      tester,
    ) async {
      await allowPreview(tester);
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await choose(tester, l10n.findAndReplace);
      await tester.tap(fieldAt(1));
      await tester.pump();
      expect(tester.widget<TextField>(fieldAt(1)).focusNode!.hasFocus, isTrue);

      editor.togglePreview();
      await tester.pump();
      await settle(tester);
      expect(editor.isTextShown, isFalse);
      expect(inBar(find.byType(TextField)), findsOne);
      expect(tester.getRect(bar).height, 37);
      expect(tester.widget<TextField>(fieldAt(0)).focusNode!.hasFocus, isTrue);
    });
  });

  CodeLineEditingController textOf(WidgetTester tester) =>
      tester.widget<ModernEditorWrapper>(editorOfNote).controller;

  bool isOn(AppCommandId id) =>
      AppCommands.instance.bindingOf(id)?.read().isEnabled ?? false;

  Future<void> run(WidgetTester tester, AppCommandId id) async {
    AppCommands.instance.invoke(id);
    await found(tester);
  }

  /// Whether the app took the key, which else goes to the menu bar.
  Future<bool> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    List<LogicalKeyboardKey> held = const [],
  }) async {
    for (final modifier in held) {
      await tester.sendKeyDownEvent(modifier);
    }
    final isTaken = await tester.sendKeyEvent(key);
    for (final modifier in held.reversed) {
      await tester.sendKeyUpEvent(modifier);
    }
    await tester.pump();
    if (searchOf(tester).isSearching) await found(tester);
    return isTaken;
  }

  const command = LogicalKeyboardKey.metaLeft;
  const shift = LogicalKeyboardKey.shiftLeft;
  const option = LogicalKeyboardKey.altLeft;

  TextField field(WidgetTester tester, int index) =>
      tester.widget<TextField>(fieldAt(index));

  /// Whether the field [index] has the keys, with all that stands there
  /// selected.
  bool isSelectedField(WidgetTester tester, int index) {
    final widget = field(tester, index);
    final words = widget.controller!;
    return widget.focusNode!.hasFocus &&
        words.selection.start == 0 &&
        words.selection.end == words.text.length;
  }

  Future<void> putCaret(
    WidgetTester tester,
    Editor editor,
    int line,
    int offset,
  ) async {
    editor.focusNode.requestFocus();
    textOf(tester).selection = CodeLineSelection.collapsed(
      index: line,
      offset: offset,
    );
    await settle(tester);
  }

  CodeLineSelection words(int line, int start, int end) => CodeLineSelection(
    baseIndex: line,
    baseOffset: start,
    extentIndex: line,
    extentOffset: end,
  );

  /// The three matches of "squat" in [_squats].
  final squats = [words(0, 7, 12), words(2, 5, 10), words(4, 6, 11)];

  group('the commands', () {
    testNote('are on where they lead somewhere', (tester) async {
      final editor = await mount(tester);
      expect(isOn(AppCommandId.findInNote), isTrue);
      expect(isOn(AppCommandId.findAndReplace), isTrue);
      expect(isOn(AppCommandId.findNext), isFalse);
      expect(isOn(AppCommandId.findPrevious), isFalse);

      var told = 0;
      void count() => told++;
      AppCommands.instance.addListener(count);
      addTearDown(() => AppCommands.instance.removeListener(count));
      await editor.openFind(tester);
      expect(isOn(AppCommandId.findNext), isFalse);
      told = 0;
      await look(tester, 'squat');
      expect(isOn(AppCommandId.findNext), isTrue);
      expect(isOn(AppCommandId.findPrevious), isTrue);
      expect(told, greaterThan(0));

      await look(tester, 'zzz');
      expect(isOn(AppCommandId.findNext), isFalse);
      await look(tester, 'squat');
      await tester.tap(close);
      await tester.pump();
      expect(isOn(AppCommandId.findNext), isTrue);
    });

    testNote('are set anew by what was found, and by no letter on its way '
        'there', (tester) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'z');
      expect(isOn(AppCommandId.findNext), isFalse);
      var told = 0;
      void count() => told++;
      AppCommands.instance.addListener(count);
      addTearDown(() => AppCommands.instance.removeListener(count));
      await look(tester, 'zz');
      await look(tester, 'zzz');
      expect(told, 0);
      await look(tester, 'squat');
      expect(told, 1);
      expect(isOn(AppCommandId.findNext), isTrue);
    });

    testNote('are the note\'s in front where one lies over another', (
      tester,
    ) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      editor.tapWikiLink('Title of rows');
      await SeatedEditorHarness.settleUntil(
        tester,
        () => app.editors.length == 2 && app.editors.last.isReady,
      );
      await settle(tester);
      expect(bar, findsNothing);
      AppCommands.instance.invoke(AppCommandId.findInNote);
      await settle(tester);
      expect(bar, findsOne);
      expect(field(tester, 0).controller!.text, isEmpty);

      expect(await AppNavigator.goBack(), isTrue);
      await settle(tester);
      expect(bar, findsOne);
      expect(field(tester, 0).controller!.text, 'squat');
      await run(tester, AppCommandId.findNext);
      expect(inBar(find.text('2/3')), findsOne);
    });

    testNote('are off under the panel of the matches', (tester) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await click(tester, chip);
      expect(find.byType(NoteMatchListSheet), findsOne);
      for (final id in const [
        AppCommandId.findInNote,
        AppCommandId.findAndReplace,
        AppCommandId.findNext,
        AppCommandId.findPrevious,
      ]) {
        expect(isOn(id), isFalse, reason: '$id');
      }
    });

    testNote('have no replacement on a note that is only read, or over a '
        'preview', (tester) async {
      await allowPreview(tester);
      await mountPartners(tester);
      expect(isOn(AppCommandId.findInNote), isTrue);
      expect(isOn(AppCommandId.findAndReplace), isFalse);
      final own = await app.openNote(tester, id: 'rows');
      expect(isOn(AppCommandId.findAndReplace), isTrue);
      own.togglePreview();
      await settle(tester);
      expect(isOn(AppCommandId.findInNote), isTrue);
      expect(isOn(AppCommandId.findAndReplace), isFalse);
    });

    testNote('are the note\'s while the list beside it has the keys', (
      tester,
    ) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await press(tester, LogicalKeyboardKey.escape);
      final list = FocusScope.of(tester.element(find.text('page list')));
      list.requestFocus();
      await tester.pump();
      expect(editor.focusNode.hasFocus, isFalse);

      await run(tester, AppCommandId.findNext);
      expect(inBar(find.text('2/3')), findsOne);
      expect(textOf(tester).selection, squats[1]);
      expect(list.hasFocus, isTrue);

      await run(tester, AppCommandId.findInNote);
      expect(isSelectedField(tester, 0), isTrue);
    });
  });

  group('⌘F', () {
    testNote('opens the bar from the text, and goes back to its field', (
      tester,
    ) async {
      final editor = await mount(tester);
      await putCaret(tester, editor, 1, 2);
      expect(
        await press(tester, LogicalKeyboardKey.keyF, held: const [command]),
        isTrue,
      );
      expect(bar, findsOne);
      expect(field(tester, 0).controller!.text, isEmpty);
      expect(field(tester, 0).focusNode!.hasFocus, isTrue);

      await look(tester, 'squat');
      await putCaret(tester, editor, 1, 2);
      expect(field(tester, 0).focusNode!.hasFocus, isFalse);
      final scrolled = editor.scrolled;
      await press(tester, LogicalKeyboardKey.keyF, held: const [command]);
      expect(isSelectedField(tester, 0), isTrue);
      expect(field(tester, 0).controller!.text, 'squat');
      expect(
        textOf(tester).selection,
        const CodeLineSelection.collapsed(index: 1, offset: 2),
      );
      expect(editor.scrolled, scrolled);
    });

    testNote('looks for the words selected on one line', (tester) async {
      final editor = await mount(tester);
      await putCaret(tester, editor, 0, 0);
      textOf(tester).selection = words(4, 0, 11);
      await press(tester, LogicalKeyboardKey.keyF, held: const [command]);
      expect(field(tester, 0).controller!.text, 'front squat');
      expect(isSelectedField(tester, 0), isTrue);
      expect(inBar(find.text('1/1')), findsOne);
      expect(textOf(tester).selection, words(4, 0, 11));

      // With the bar open too, from the text.
      editor.focusNode.requestFocus();
      textOf(tester).selection = words(1, 0, 5);
      await settle(tester);
      await run(tester, AppCommandId.findInNote);
      expect(field(tester, 0).controller!.text, 'bench');
      expect(isSelectedField(tester, 0), isTrue);
      expect(inBar(find.text('1/1')), findsOne);

      // Three clicks take the break of their line along.
      editor.focusNode.requestFocus();
      textOf(tester).selection = const CodeLineSelection(
        baseIndex: 3,
        baseOffset: 0,
        extentIndex: 4,
        extentOffset: 0,
      );
      await settle(tester);
      await run(tester, AppCommandId.findInNote);
      expect(field(tester, 0).controller!.text, 'row 3x10');
    });

    testNote('looks for other words that stand where the match stood', (
      tester,
    ) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await press(tester, LogicalKeyboardKey.escape);
      expect(textOf(tester).selection, squats[0]);
      textOf(tester).replaceSelection('press');
      textOf(tester).selection = squats[0];
      await settle(tester);
      await press(tester, LogicalKeyboardKey.keyF, held: const [command]);
      expect(field(tester, 0).controller!.text, 'press');
    });

    testNote('comes back with what was looked for last and its options, and '
        'not with what find has selected', (tester) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, r's.uat');
      await choose(tester, l10n.useRegex);
      await choose(tester, l10n.matchCase);
      expect(inBar(find.text('1/3')), findsOne);
      await press(tester, LogicalKeyboardKey.escape);
      expect(textOf(tester).selection, squats[0]);

      await press(tester, LogicalKeyboardKey.keyF, held: const [command]);
      expect(field(tester, 0).controller!.text, r's.uat');
      expect(isSelectedField(tester, 0), isTrue);
      expect(inBar(find.text('1/3')), findsOne);
      expect(searchOf(tester).useRegex, isTrue);
      expect(searchOf(tester).caseSensitive, isTrue);
      expect(searchOf(tester).wholeWord, isFalse);

      // Two lines are no words to look for.
      await press(tester, LogicalKeyboardKey.escape);
      textOf(tester).selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 0,
        extentIndex: 1,
        extentOffset: 3,
      );
      await press(tester, LogicalKeyboardKey.keyF, held: const [command]);
      expect(field(tester, 0).controller!.text, r's.uat');
    });

    testNote('comes back with whole words where those were looked for', (
      tester,
    ) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squa');
      expect(inBar(find.text('1/3')), findsOne);
      await choose(tester, l10n.wholeWord);
      expect(inBar(find.text('0')), findsOne);
      expect(field(tester, 0).controller!.text, 'squa');
      await look(tester, 'squat');
      expect(inBar(find.text('1/3')), findsOne);
      await press(tester, LogicalKeyboardKey.escape);
      await run(tester, AppCommandId.findNext);
      expect(inBar(find.text('2/3')), findsOne);
      expect(searchOf(tester).wholeWord, isTrue);
      expect(searchOf(tester).findController!.value!.option.wholeWord, isTrue);
    });

    testNote('shows the replacement as well where that is asked for', (
      tester,
    ) async {
      await mount(tester);
      await run(tester, AppCommandId.findAndReplace);
      expect(tester.getRect(bar).height, 74);
      expect(field(tester, 0).focusNode!.hasFocus, isTrue);

      await look(tester, 'squat');
      await tester.enterText(fieldAt(1), 'press');
      await run(tester, AppCommandId.findInNote);
      expect(isSelectedField(tester, 0), isTrue);
      expect(tester.getRect(bar).height, 74);
      await run(tester, AppCommandId.findAndReplace);
      expect(isSelectedField(tester, 1), isTrue);

      await press(tester, LogicalKeyboardKey.escape);
      await run(tester, AppCommandId.findInNote);
      expect(tester.getRect(bar).height, 37);
      await run(tester, AppCommandId.findAndReplace);
      expect(field(tester, 1).focusNode!.hasFocus, isTrue);
    });

    testNote('has the last query in the preview, and shows its match there', (
      tester,
    ) async {
      await allowPreview(tester);
      final editor = await mount(tester);
      await putCaret(tester, editor, 1, 2);
      editor.togglePreview();
      await settle(tester);
      expect(editor.isTextShown, isFalse);
      textOf(tester).selection = words(1, 0, 5);

      await run(tester, AppCommandId.findInNote);
      expect(field(tester, 0).controller!.text, isEmpty);
      await look(tester, 'squat');
      await press(tester, LogicalKeyboardKey.escape);
      expect(bar, findsNothing);
      expect(editor.focusNode.hasFocus, isFalse);
      expect(primaryFocus!.context!.widget, isA<Focus>());
      // The keys are the preview's: Escape there has find again to close.
      await run(tester, AppCommandId.findNext);
      expect(bar, findsOne);
      expect(field(tester, 0).controller!.text, 'squat');
      expect(field(tester, 0).focusNode!.hasFocus, isFalse);
      expect(await press(tester, LogicalKeyboardKey.escape), isTrue);
      expect(bar, findsNothing);

      editor.togglePreview();
      await settle(tester);
      expect(editor.focusNode.hasFocus, isTrue);
    });

    testNote('takes no keys from the bar as the preview gives them back', (
      tester,
    ) async {
      await allowPreview(tester);
      final editor = await mount(tester);
      await putCaret(tester, editor, 1, 2);
      editor.togglePreview();
      await settle(tester);
      await run(tester, AppCommandId.findInNote);
      expect(field(tester, 0).focusNode!.hasFocus, isTrue);
      editor.togglePreview();
      await settle(tester);
      expect(editor.isTextShown, isTrue);
      expect(field(tester, 0).focusNode!.hasFocus, isTrue);
    });

    testNote('leaves ⌥⌘F to the window, and starts no search without a bar', (
      tester,
    ) async {
      final editor = await mount(tester);
      await putCaret(tester, editor, 0, 0);
      for (final (key, isTaken) in const [
        (LogicalKeyboardKey.keyF, false),
        (LogicalKeyboardKey.keyC, true),
        (LogicalKeyboardKey.keyR, true),
      ]) {
        expect(
          await press(tester, key, held: const [option, command]),
          isTaken,
          reason: '$key',
        );
        expect(searchOf(tester).findController!.value, isNull);
        expect(bar, findsNothing);
        expect(editor.focusNode.hasFocus, isTrue);
      }

      // With the bar they are its options.
      await run(tester, AppCommandId.findInNote);
      await look(tester, 'Squat');
      await putCaret(tester, editor, 0, 0);
      await press(
        tester,
        LogicalKeyboardKey.keyC,
        held: const [option, command],
      );
      expect(searchOf(tester).caseSensitive, isTrue);
      expect(inBar(find.text('0')), findsOne);
      expect(editor.focusNode.hasFocus, isTrue);
    });

    testWidgets('is let go by a text without a find bar', (tester) async {
      useMacLayout(tester);
      final controller = CodeLineEditingController.fromText('a squat');
      final focusNode = FocusNode();
      final search = ReEditorSearchController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ModernEditorWrapper(
              controller: controller,
              focusNode: focusNode,
              scrollController: CodeScrollController(),
              searchController: search,
              editorFontSize: 16,
              onTextChanged: () {},
            ),
          ),
        ),
      );
      focusNode.requestFocus();
      await tester.pump(const Duration(milliseconds: 600));
      expect(focusNode.hasFocus, isTrue);
      for (final held in const [
        [command],
        [option, command],
      ]) {
        expect(
          await press(tester, LogicalKeyboardKey.keyF, held: held),
          isFalse,
        );
      }
      expect(search.findController!.value, isNull);
      await SeatedEditorHarness.unmount(tester);
      focusNode.dispose();
      search.dispose();
      controller.dispose();
    });

    testNote('keeps the queries of two notes apart', (tester) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await press(tester, LogicalKeyboardKey.escape);
      await app.openNote(tester, id: 'rows');
      expect(isOn(AppCommandId.findNext), isFalse);
      await run(tester, AppCommandId.findInNote);
      expect(field(tester, 0).controller!.text, isEmpty);
    });
  });

  group('⌘G', () {
    testNote('goes on from the caret while the text has the keys, and leaves '
        'them there', (tester) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await putCaret(tester, editor, 1, 2);
      expect(
        await press(tester, LogicalKeyboardKey.keyG, held: const [command]),
        isFalse,
      );

      await run(tester, AppCommandId.findNext);
      expect(textOf(tester).selection, squats[1]);
      expect(inBar(find.text('2/3')), findsOne);
      expect(editor.focusNode.hasFocus, isTrue);
      await run(tester, AppCommandId.findNext);
      expect(textOf(tester).selection, squats[2]);
      tester.takeAnnouncements();
      await run(tester, AppCommandId.findNext);
      expect(textOf(tester).selection, squats[0]);
      expect(tester.takeAnnouncements().map((said) => said.message), [
        l10n.wrappedToFirstMatch,
      ]);
      await run(tester, AppCommandId.findPrevious);
      expect(textOf(tester).selection, squats[2]);
      expect(tester.takeAnnouncements().map((said) => said.message), [
        l10n.wrappedToLastMatch,
      ]);
      expect(editor.focusNode.hasFocus, isTrue);
    });

    testNote('opens the bar with the last query and goes on from the caret', (
      tester,
    ) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await press(tester, LogicalKeyboardKey.escape);
      await putCaret(tester, editor, 3, 1);

      await run(tester, AppCommandId.findPrevious);
      expect(bar, findsOne);
      expect(field(tester, 0).controller!.text, 'squat');
      expect(inBar(find.text('2/3')), findsOne);
      expect(textOf(tester).selection, squats[1]);
      expect(editor.focusNode.hasFocus, isTrue);
    });

    testNote('leaves the keys in the bar, and looks for the last query again '
        'where the field is empty', (tester) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await run(tester, AppCommandId.findNext);
      expect(inBar(find.text('2/3')), findsOne);
      expect(textOf(tester).selection, squats[1]);
      expect(field(tester, 0).focusNode!.hasFocus, isTrue);

      await look(tester, '');
      expect(isOn(AppCommandId.findNext), isTrue);
      await run(tester, AppCommandId.findNext);
      expect(field(tester, 0).controller!.text, 'squat');
      expect(searchOf(tester).matchCount, 3);
      expect(field(tester, 0).focusNode!.hasFocus, isTrue);
    });

    for (final inText in const [false, true]) {
      testNote('brings a match far down into view with the keys in the '
          '${inText ? 'text' : 'bar'}', (tester) async {
        final editor = await mount(tester, id: 'long');
        await editor.openFind(tester);
        await look(tester, 'squat');
        await run(tester, AppCommandId.findNext);
        await tester.pump(const Duration(milliseconds: 500));
        if (inText) await putCaret(tester, editor, 95, 0);
        await editor.scrollTo(tester, 0);
        expect(editor.linesShown, isNot(contains(140)));

        await run(tester, AppCommandId.findNext);
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);
        expect(textOf(tester).selection.startIndex, 140);
        expect(editor.linesShown, contains(140));
        expect(editor.focusNode.hasFocus, inText);
      });
    }
  });

  group('the preview', () {
    final view = find.byType(SourceMappedMarkdownView);

    ScrollPosition scrollOf(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.descendant(of: view, matching: find.byType(Scrollable)).first,
        )
        .position;

    /// Where [words] are drawn.
    Rect drawn(WidgetTester tester, String words) {
      for (final paragraph in tester.renderObjectList<RenderParagraph>(
        find.descendant(
          of: view,
          matching: find.byType(RichText, skipOffstage: false),
        ),
      )) {
        final at = paragraph.text.toPlainText().indexOf(words);
        if (at < 0) continue;
        final box = paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: at, extentOffset: at + words.length),
            )
            .first
            .toRect();
        return box.shift(paragraph.localToGlobal(Offset.zero));
      }
      fail('"$words" is not drawn');
    }

    /// What follows the current match in its line, to the next space.
    List<String> turnedAround(WidgetTester tester, ColorScheme colors) => [
      for (final paragraph in tester.renderObjectList<RenderParagraph>(
        find.descendant(of: view, matching: find.byType(RichText)),
      ))
        ..._behindRunsOf(
          TextStyle(backgroundColor: colors.tertiary, color: colors.onTertiary),
          paragraph.text,
        ),
    ];

    Future<Editor> mountPreview(
      WidgetTester tester, {
      required String id,
      bool isDark = false,
    }) async {
      await allowPreview(tester);
      final editor = await mount(tester, id: id, isDark: isDark);
      editor.togglePreview();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      return editor;
    }

    testNote('stands still while the match is in view, and as find closes', (
      tester,
    ) async {
      await mountPreview(tester, id: 'squats');
      final before = drawn(tester, 'warmup');
      await run(tester, AppCommandId.findInNote);
      await look(tester, 'squat');
      for (final id in const [
        AppCommandId.findNext,
        AppCommandId.findNext,
        AppCommandId.findNext,
        AppCommandId.findPrevious,
      ]) {
        await run(tester, id);
        await tester.pump(const Duration(milliseconds: 500));
        expect(drawn(tester, 'warmup'), before, reason: '$id');
      }
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pump(const Duration(milliseconds: 500));
      expect(drawn(tester, 'warmup'), before);
    });

    testNote('has a match out of view in its middle, and nothing past the '
        'note\'s ends', (tester) async {
      await mountPreview(tester, id: 'long');
      await run(tester, AppCommandId.findInNote);
      await look(tester, 'squat');
      for (final (place, line) in const [
        (1, 40),
        (2, 90),
        (3, 140),
        (4, 190),
        (1, 40),
      ]) {
        expect(inBar(find.text('$place/4')), findsOne);
        final match = drawn(tester, 'line $line squat');
        final seen = tester.getRect(view);
        final position = scrollOf(tester);
        if (line == 190) {
          expect(position.pixels, position.maxScrollExtent);
          expect(match.bottom, lessThan(seen.bottom));
        } else {
          expect(
            match.center.dy,
            moreOrLessEquals(seen.center.dy, epsilon: 1),
            reason: '$line',
          );
        }
        await run(tester, AppCommandId.findNext);
      }
    });

    testNote('stands still far down for a match in view, drawn or not, and '
        'goes to the lines around one that is neither', (tester) async {
      await mountPreview(tester, id: 'near');
      await run(tester, AppCommandId.findInNote);
      await look(tester, 'squat');
      final seen = tester.getRect(view);
      final before = drawn(tester, 'line 90 squat');
      expect(before.center.dy, moreOrLessEquals(seen.center.dy, epsilon: 1));
      for (final place in const [2, 3]) {
        await run(tester, AppCommandId.findNext);
        expect(inBar(find.text('$place/4')), findsOne);
        expect(drawn(tester, 'line 90 squat'), before, reason: '$place');
      }
      await run(tester, AppCommandId.findNext);
      expect(inBar(find.text('4/4')), findsOne);
      expect(
        drawn(tester, 'line 160').center.dy,
        moreOrLessEquals(seen.center.dy, epsilon: 1),
      );
    });

    testNote('has the row in its middle that is nearest to a match it does not '
        'draw, screens away in the same few lines', (tester) async {
      await mountPreview(tester, id: 'tall');
      await run(tester, AppCommandId.findInNote);
      await look(tester, 'squat');
      final seen = tester.getRect(view);
      expect(drawn(tester, 'squat first').top, greaterThanOrEqualTo(seen.top));
      final row = drawn(tester, 'line 1').top - drawn(tester, 'line 0').top;
      expect(
        drawn(tester, 'behind the comment').top - drawn(tester, 'one').top,
        greaterThan(4 * seen.height),
      );

      Future<void> goes(
        AppCommandId id,
        String count,
        String words, {
        double by = 0,
        double within = 1,
      }) async {
        await run(tester, id);
        expect(inBar(find.text(count)), findsOne);
        expect(
          drawn(tester, words).center.dy,
          moreOrLessEquals(seen.center.dy + by, epsilon: within),
          reason: words,
        );
      }

      const next = AppCommandId.findNext;
      await goes(next, '2/4', 'the link');
      // The share of the line's words before it says which row, not the font.
      await goes(next, '3/4', 'far side', within: 2 * row);
      // The comment is an empty row above.
      await goes(next, '4/4', 'behind the comment', by: row);
      await goes(AppCommandId.findPrevious, '3/4', 'far side', within: 2 * row);
    });

    for (final (id, what) in const [
      ('one', 'the one line of a note'),
      ('last', 'the last line of a note'),
    ]) {
      testNote('does so in $what, which no line break ends', (tester) async {
        await mountPreview(tester, id: id);
        final before = drawn(tester, 'the link');
        final row = drawn(tester, 'word');
        await run(tester, AppCommandId.findInNote);
        await look(tester, 'squat');
        expect(inBar(find.text('1/2')), findsOne);
        final seen = tester.getRect(view);
        expect(drawn(tester, 'the link'), before);

        await run(tester, AppCommandId.findNext);
        expect(inBar(find.text('2/2')), findsOne);
        final far = drawn(tester, 'far side');
        expect(far.top - drawn(tester, 'the link').top, greaterThan(1000));
        expect(
          far.center.dy,
          moreOrLessEquals(seen.center.dy, epsilon: 3 * row.height),
        );
      });
    }

    testNote('goes to the match picked in the list once a search that is out '
        'has it', (tester) async {
      await mountPreview(tester, id: 'long');
      await run(tester, AppCommandId.findInNote);
      await look(tester, 'squat');
      await click(tester, chip);
      final number = find.descendant(
        of: find.byType(NoteMatchListSheet),
        matching: find.byType(EditableText),
      );
      await tester.enterText(number.first, '3');
      // Another device's words, as the panel closes.
      textOf(tester).replaceSelection(
        'new ',
        const CodeLineSelection.collapsed(index: 0, offset: 0),
      );
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await tester.pump(const Duration(milliseconds: 500));
      await searched(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(inBar(find.text('3/4')), findsOne);
      expect(
        drawn(tester, 'line 140 squat').center.dy,
        moreOrLessEquals(tester.getRect(view).center.dy, epsilon: 1),
      );
    });

    for (final isDark in const [false, true]) {
      testNote('turns the current match around, in every form a line has, '
          '${isDark ? 'dark' : 'light'}', (tester) async {
        await mountPreview(tester, id: 'forms', isDark: isDark);
        final colors = (isDark ? AppTheme.dark : AppTheme.light)().colorScheme;
        final before = drawn(tester, 'title');
        await run(tester, AppCommandId.findInNote);
        await look(tester, 'squat');
        final places = ['title', 'task', 'quote', 'strong', 'link', 'cell'];
        expect(inBar(find.text('1/${places.length + 1}')), findsOne);
        for (final place in places) {
          expect(turnedAround(tester, colors), [place]);
          expect(drawn(tester, 'title'), before, reason: place);
          await run(tester, AppCommandId.findNext);
        }
        // The last one is in a link's address, which is not drawn.
        expect(inBar(find.text('7/7')), findsOne);
        expect(turnedAround(tester, colors), isEmpty);
        expect(drawn(tester, 'title'), before);
      });
    }

    testNote('leaves its bar and its query to the text once it is switched '
        'off', (tester) async {
      final editor = await mountPreview(tester, id: 'squats');
      await run(tester, AppCommandId.findInNote);
      await look(tester, 'squat');
      app.shell.cover(const StubPage('over'), from: ShellColumn.detail);
      await settle(tester);
      expect(bar, findsNothing);
      await tester.runAsync(
        () async =>
            (await SettingsService.getInstance()).setPreviewModeEnabled(false),
      );
      expect(await AppNavigator.goBack(), isTrue);
      await SeatedEditorHarness.settleUntil(tester, () => editor.isTextShown);
      await found(tester);
      expect(inBar(find.text('1/3')), findsOne);
      expect(field(tester, 0).controller!.text, 'squat');
      await run(tester, AppCommandId.findNext);
      expect(textOf(tester).selection, squats[1]);
    });
  });

  testNote('a match far down comes into view in the preview too, by ⌘F with '
      'the last query and by ⌘G', (tester) async {
    await allowPreview(tester);
    final editor = await mount(tester, id: 'long');
    await editor.openFind(tester);
    await look(tester, 'squat');
    await run(tester, AppCommandId.findNext);
    await press(tester, LogicalKeyboardKey.escape);
    expect(textOf(tester).selection.startIndex, 90);
    await putCaret(tester, editor, 0, 0);
    editor.togglePreview();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    Finder line(int number) =>
        find.textContaining('line $number squat', findRichText: true);
    expect(line(40).hitTestable(), findsNothing);

    await run(tester, AppCommandId.findInNote);
    await tester.pump(const Duration(milliseconds: 500));
    expect(inBar(find.text('1/4')), findsOne);
    expect(line(40).hitTestable(), findsOne);
    await run(tester, AppCommandId.findPrevious);
    await tester.pump(const Duration(milliseconds: 500));
    expect(inBar(find.text('4/4')), findsOne);
    expect(line(190).hitTestable(), findsOne);
  });

  group('Escape', () {
    for (final from in const [
      'the query',
      'the replacement',
      'a button',
      'the text',
      'the ✕',
    ]) {
      testNote('from $from closes the bar, gives the text the keys and leaves '
          'the match selected', (tester) async {
        final editor = await mount(tester);
        await editor.openFind(tester);
        await look(tester, 'squat');
        await choose(tester, l10n.findAndReplace);
        await click(tester, next);
        expect(inBar(find.text('2/3')), findsOne);
        expect(field(tester, 0).focusNode!.hasFocus, isTrue);
        final scrolled = editor.scrolled;
        switch (from) {
          case 'the replacement':
            await tester.tap(fieldAt(1));
          case 'a button':
            await _tab(tester);
            await _tab(tester);
            await _tab(tester);
          case 'the text':
            editor.focusNode.requestFocus();
        }
        await tester.pump();
        if (from == 'the ✕') {
          await click(tester, close);
        } else {
          expect(await press(tester, LogicalKeyboardKey.escape), isTrue);
        }
        await settle(tester);

        expect(bar, findsNothing);
        expect(searchOf(tester).isSearching, isFalse);
        expect(searchOf(tester).findController!.value, isNull);
        expect(editor.focusNode.hasFocus, isTrue);
        expect(textOf(tester).selection, squats[1]);
        expect(editor.scrolled, scrolled);
        expect(editor.text, _squats);
      });
    }

    testNote('lets go of what is selected only after find', (tester) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      editor.focusNode.requestFocus();
      await settle(tester);
      await press(tester, LogicalKeyboardKey.escape);
      expect(textOf(tester).selection, squats[0]);
      await press(tester, LogicalKeyboardKey.escape);
      expect(textOf(tester).selection.isCollapsed, isTrue);
    });
  });

  group('the keys', () {
    testNote('stay in the query through the buttons, whose Return goes on', (
      tester,
    ) async {
      await allowPreview(tester);
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await click(tester, next);
      expect(field(tester, 0).focusNode!.hasFocus, isTrue);
      await press(tester, LogicalKeyboardKey.enter);
      expect(inBar(find.text('3/3')), findsOne);
      await press(tester, LogicalKeyboardKey.enter, held: const [shift]);
      expect(inBar(find.text('2/3')), findsOne);
      await click(tester, previous);
      expect(inBar(find.text('1/3')), findsOne);
      expect(textOf(tester).selection, squats[0]);
      expect(field(tester, 0).focusNode!.hasFocus, isTrue);

      await choose(tester, l10n.matchCase);
      expect(field(tester, 0).focusNode!.hasFocus, isTrue);
      await click(tester, find.byTooltip(l10n.previewMarkdown));
      expect(editor.isTextShown, isFalse);
      expect(field(tester, 0).focusNode!.hasFocus, isTrue);
      await click(tester, find.byTooltip(l10n.previewMarkdown));
      expect(editor.isTextShown, isTrue);
      expect(field(tester, 0).focusNode!.hasFocus, isTrue);
    });

    testNote('open the list by Return on the count, and go to no match', (
      tester,
    ) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await _tab(tester);
      expect(
        Focus.of(tester.element(inBar(find.text('1/3')))).hasPrimaryFocus,
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(NoteMatchListSheet), findsOne);
      expect(searchOf(tester).currentMatchIndex, 0);
    });

    testNote('stay in the text through the buttons of the bar', (tester) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await putCaret(tester, editor, 1, 0);
      await click(tester, next);
      expect(textOf(tester).selection, squats[1]);
      expect(editor.focusNode.hasFocus, isTrue);
      await click(tester, chip);
      final number = find.descendant(
        of: find.byType(NoteMatchListSheet),
        matching: find.byType(EditableText),
      );
      await tester.enterText(number.first, '1');
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      expect(textOf(tester).selection, squats[0]);
      expect(editor.focusNode.hasFocus, isTrue);
    });

    testNote('go from the text to the bar by ⌃⇧⇥', (tester) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await look(tester, 'squat');
      await putCaret(tester, editor, 1, 0);
      await press(
        tester,
        LogicalKeyboardKey.tab,
        held: const [LogicalKeyboardKey.controlLeft, shift],
      );
      expect(Focus.of(tester.element(close)).hasFocus, isTrue);
    });

    testNote('step where the search is still out', (tester) async {
      final editor = await mount(tester);
      await editor.openFind(tester);
      await tester.enterText(fieldAt(0), 'squat');
      expect(searchOf(tester).isSearchPending, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await found(tester);
      expect(inBar(find.text('2/3')), findsOne);
      expect(textOf(tester).selection, squats[1]);
    });

    testNote('replace this one and go on by Return in the replacement', (
      tester,
    ) async {
      final editor = await mount(tester);
      await run(tester, AppCommandId.findAndReplace);
      await look(tester, 'squat');
      await _tab(tester);
      expect(isSelectedField(tester, 1), isTrue);
      await tester.enterText(fieldAt(1), 'press');
      await press(tester, LogicalKeyboardKey.enter);
      await SeatedEditorHarness.settleUntil(
        tester,
        () => searchOf(tester).matchCount == 2,
      );
      await settle(tester);
      expect(editor.text, _squats.replaceFirst('squat', 'press'));
      expect(textOf(tester).selection, squats[1]);
      expect(field(tester, 1).focusNode!.hasFocus, isTrue);
      expect(saysItWentRound(tester), isFalse);
      await _tab(tester, back: true);
      expect(isSelectedField(tester, 0), isTrue);
      await tester.pump(const Duration(seconds: 5));
    });

    testNote('replace the last match and go on with the first, and say that '
        'they went round', (tester) async {
      final editor = await mount(tester);
      await run(tester, AppCommandId.findAndReplace);
      await look(tester, 'squat');
      await tester.enterText(fieldAt(1), 'press');
      await click(tester, previous);
      expect(textOf(tester).selection, squats[2]);
      tester.takeAnnouncements();
      await press(tester, LogicalKeyboardKey.enter);
      await SeatedEditorHarness.settleUntil(
        tester,
        () => searchOf(tester).matchCount == 2,
      );
      await settle(tester);
      expect(editor.text, _squats.replaceFirst('front squat', 'front press'));
      expect(inBar(find.text('1/2')), findsOne);
      expect(textOf(tester).selection, squats[0]);
      expect(saysItWentRound(tester), isTrue);

      // One that is left alone is where it was.
      await click(tester, next);
      await press(tester, LogicalKeyboardKey.enter);
      await SeatedEditorHarness.settleUntil(
        tester,
        () => searchOf(tester).matchCount == 1,
      );
      await settle(tester);
      expect(textOf(tester).selection, squats[0]);
      expect(saysItWentRound(tester), isFalse);
      await tester.pump(const Duration(seconds: 5));
    });

    testNote('replace every match once, with the query in what replaces it '
        'too', (tester) async {
      final editor = await mount(tester);
      await run(tester, AppCommandId.findAndReplace);
      await look(tester, 'squat');
      await _tab(tester);
      await tester.enterText(fieldAt(1), 'split squat');
      final lines = _squats.split('\n');
      for (final match in squats) {
        expect(textOf(tester).selection, match);
        await press(tester, LogicalKeyboardKey.enter);
        await searched(tester);
        final line = match.startIndex;
        lines[line] = lines[line].replaceFirst('squat', 'split squat');
        expect(editor.text, lines.join('\n'));
      }
      await tester.pump(const Duration(seconds: 5));
    });

    testNote('replace nothing while the search after a change is out', (
      tester,
    ) async {
      final editor = await mount(tester);
      await run(tester, AppCommandId.findAndReplace);
      await look(tester, 'squat');
      await tester.enterText(fieldAt(1), 'press');
      await tester.pump();
      // Another device's words before the match, which stays selected.
      final match = textOf(tester).selection;
      textOf(tester)
        ..selection = const CodeLineSelection.collapsed(index: 0, offset: 0)
        ..replaceSelection('two squats, a ')
        ..selection = match;
      final changed = editor.text;
      await tester.pump();
      final looking = inBar(find.byType(CircularProgressIndicator));
      expect(looking, findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(message, findsNothing);
      // The count says why.
      expect(looking, findsOne);
      await tester.tap(inBar(find.widgetWithText(OutlinedButton, 'All')));
      await tester.pump();
      expect(message, findsNothing);
      expect(editor.text, changed);

      await searched(tester);
      expect(looking, findsNothing);
      expect(inBar(find.text('1/4')), findsOne);
      await click(tester, inBar(find.widgetWithText(OutlinedButton, 'All')));
      expect(editor.text, changed.replaceAll('squat', 'press'));
      expect(find.text(l10n.replacedCount(4)), findsOne);
      await tester.pump(const Duration(seconds: 5));
    });

    testNote('replace the match after a caret put elsewhere, once it is '
        'shown', (tester) async {
      final editor = await mount(tester);
      await run(tester, AppCommandId.findAndReplace);
      await look(tester, 'squat');
      await tester.enterText(fieldAt(1), 'press');
      await putCaret(tester, editor, 1, 2);
      final one = inBar(find.widgetWithText(OutlinedButton, 'Replace'));
      await click(tester, one);
      expect(editor.text, _squats);
      expect(textOf(tester).selection, squats[1]);
      expect(inBar(find.text('2/3')), findsOne);
      expect(message, findsNothing);
      expect(saysItWentRound(tester), isFalse);

      await click(tester, one);
      await searched(tester);
      expect(editor.text, _squats.replaceFirst('back squat', 'back press'));
      expect(textOf(tester).selection, squats[2]);
      expect(editor.focusNode.hasFocus, isTrue);

      final last = textOf(tester).codeLines.length - 1;
      await putCaret(tester, editor, last, 'front squat 5x3'.length);
      await click(tester, one);
      expect(textOf(tester).selection, squats[0]);
      expect(saysItWentRound(tester), isTrue);
      await tester.pump(const Duration(seconds: 5));
    });

    testNote('are the input method\'s while it composes', (tester) async {
      final editor = await mount(tester);
      await run(tester, AppCommandId.findAndReplace);
      await look(tester, 'squat');
      for (final index in const [0, 1]) {
        await tester.tap(fieldAt(index));
        await tester.pump();
        final before = field(tester, index).controller!.text;
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: '${before}n',
            selection: TextSelection.collapsed(offset: before.length + 1),
            composing: TextRange(start: before.length, end: before.length + 1),
          ),
        );
        await found(tester);
        for (final key in const [
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.escape,
        ]) {
          expect(
            await press(tester, key),
            isFalse,
            reason: '$index, ${key.debugName}',
          );
        }
        expect(bar, findsOne);
        expect(editor.text, _squats);
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: before,
            selection: TextSelection.collapsed(offset: before.length),
          ),
        );
        await found(tester);
      }
    });
  });

  group('⌘Z in the bar', () {
    Future<void> undo(WidgetTester tester, {bool again = false}) => press(
      tester,
      LogicalKeyboardKey.keyZ,
      held: again ? const [shift, command] : const [command],
    );

    testNote('takes a replacement of all back in one step, and ⇧⌘Z brings it '
        'again', (tester) async {
      final editor = await mount(tester);
      await run(tester, AppCommandId.findAndReplace);
      await look(tester, 'squat');
      await tester.enterText(fieldAt(1), 'press');
      await click(tester, inBar(find.widgetWithText(OutlinedButton, 'All')));
      final replaced = _squats.replaceAll('squat', 'press');
      expect(editor.text, replaced);
      expect(field(tester, 1).focusNode!.hasFocus, isTrue);

      await undo(tester);
      expect(editor.text, _squats);
      expect(field(tester, 1).controller!.text, 'press');
      expect(field(tester, 1).focusNode!.hasFocus, isTrue);
      await undo(tester, again: true);
      expect(editor.text, replaced);
      await undo(tester);
      expect(editor.text, _squats);
      await tester.pump(const Duration(seconds: 5));
    });

    testNote('is the field\'s own once something was typed there, and never '
        'takes back what was typed in the text', (tester) async {
      final editor = await mount(tester);
      await run(tester, AppCommandId.findAndReplace);
      await look(tester, 'squat');
      await tester.enterText(fieldAt(1), 'press');
      await tester.pump(const Duration(seconds: 1));
      await click(tester, inBar(find.widgetWithText(OutlinedButton, 'All')));
      final replaced = _squats.replaceAll('squat', 'press');
      await tester.enterText(fieldAt(1), 'press up');
      await tester.pump(const Duration(seconds: 1));

      await undo(tester);
      expect(editor.text, replaced);
      expect(field(tester, 1).controller!.text, 'press');

      await editor.type(tester, ' x');
      await undo(tester);
      await undo(tester);
      await undo(tester);
      expect(editor.text, '$replaced x');
      await tester.pump(const Duration(seconds: 5));
    });

    testNote('takes back no letter typed in the text and out of it again', (
      tester,
    ) async {
      final editor = await mount(tester);
      await run(tester, AppCommandId.findAndReplace);
      await look(tester, 'squat');
      await tester.enterText(fieldAt(1), 'press');
      await tester.pump(const Duration(seconds: 1));
      await click(tester, inBar(find.widgetWithText(OutlinedButton, 'All')));
      final replaced = editor.text;
      await editor.type(tester, 'x');
      textOf(tester).deleteBackward();
      await settle(tester);
      expect(editor.text, replaced);
      await undo(tester);
      expect(editor.text, replaced);
      await tester.pump(const Duration(seconds: 5));
    });

    testNote('brings again no letter typed and taken back in the text since', (
      tester,
    ) async {
      final editor = await mount(tester);
      await run(tester, AppCommandId.findAndReplace);
      await look(tester, 'squat');
      await tester.enterText(fieldAt(1), 'press');
      await tester.pump(const Duration(seconds: 1));
      await click(tester, inBar(find.widgetWithText(OutlinedButton, 'All')));
      await undo(tester);
      expect(editor.text, _squats);

      await editor.type(tester, 'x');
      textOf(tester).undo();
      await settle(tester);
      expect(editor.text, _squats);
      expect(textOf(tester).canRedo, isTrue);
      await undo(tester, again: true);
      expect(editor.text, _squats);
      await tester.pump(const Duration(seconds: 5));
    });
  });

  group('the text under the bar', () {
    testNote('moves neither its caret nor its scroll as it is typed in', (
      tester,
    ) async {
      final editor = await mount(tester, id: 'long');
      await editor.openFind(tester);
      await look(tester, 'squat');
      await run(tester, AppCommandId.findNext);
      await tester.pump(const Duration(milliseconds: 500));
      await putCaret(tester, editor, 92, 0);
      final scrolled = editor.scrolled;
      textOf(tester).replaceSelection('squat ');
      await SeatedEditorHarness.settleUntil(
        tester,
        () => searchOf(tester).matchCount == 5,
      );
      await settle(tester);
      expect(
        textOf(tester).selection,
        const CodeLineSelection.collapsed(index: 92, offset: 6),
      );
      expect(editor.scrolled, scrolled);
      expect(inBar(find.text('3/5')), findsOne);
    });

    testNote('keeps the bar and its query as another device\'s text lands', (
      tester,
    ) async {
      await mount(tester);
      await run(tester, AppCommandId.findInNote);
      await look(tester, 'squat');
      app.shelf.merge('squats', '$_squats\nsquat 1x1');
      await SeatedEditorHarness.settleUntil(
        tester,
        () => searchOf(tester).matchCount == 4,
      );
      await settle(tester);
      expect(field(tester, 0).controller!.text, 'squat');
      expect(field(tester, 0).focusNode!.hasFocus, isTrue);
      expect(inBar(find.text('1/4')), findsOne);
      await tester.pump(const Duration(seconds: 5));
    });
  });

  testNote('the text\'s caret stays as another device\'s text lands while '
      'another app is in front', (tester) async {
    final editor = await mount(tester);
    await run(tester, AppCommandId.findInNote);
    await look(tester, 'squat');
    await putCaret(tester, editor, 1, 2);
    // A test's focus is made for the phone, which keeps it through this.
    FocusManager.instance.listenToApplicationLifecycleChangesIfSupported();
    app.windowLosesKeys(tester);
    await tester.pump();
    expect(editor.focusNode.hasFocus, isFalse);
    app.shelf.merge('squats', '$_squats\nsquat 1x1');
    await SeatedEditorHarness.settleUntil(
      tester,
      () => searchOf(tester).matchCount == 4,
    );
    await settle(tester);
    app.windowComesBack(tester);
    await settle(tester);
    expect(editor.focusNode.hasFocus, isTrue);
    expect(
      textOf(tester).selection,
      const CodeLineSelection.collapsed(index: 1, offset: 2),
    );
    await tester.pump(const Duration(seconds: 5));
  });

  for (final surface in const [_wide, _narrow]) {
    for (final locale in const ['en', 'de', 'ro']) {
      for (final isDark in const [false, true]) {
        final where =
            '${surface.width.toInt()}, $locale, ${isDark ? 'dark' : 'light'}';
        testNote('both rows hold at every zoom, $where', (tester) async {
          final words = lookupAppLocalizations(Locale(locale));
          final editor = await mount(
            tester,
            surface: surface,
            isDark: isDark,
            locale: locale,
          );
          await editor.openFind(tester);
          await look(tester, 'squat');
          final errors = await layoutErrorsDuring(() async {
            for (final rows in const [1, 2]) {
              if (rows == 2) await choose(tester, words.findAndReplace);
              for (final scale in const [0.85, 1.0, 1.15, 1.3, 1.5, 2.0]) {
                zoom.value = scale;
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 300));
                final reason = '$scale, $rows';
                final held = scale > 1.5 ? 1.5 : scale;
                expect(tester.getSize(bar).height, 37.0 * rows, reason: reason);
                expect(tester.getSize(chip).height, 20, reason: reason);
                expect(
                  scaledSizeOf(tester, find.text('1/3')),
                  moreOrLessEquals(11 * held),
                );
                final typed = tester.renderObject<RenderEditable>(
                  find
                      .byElementPredicate(
                        (element) =>
                            element.renderObject is RenderEditable &&
                            element.widget is! EditableText,
                      )
                      .hitTestable()
                      .first,
                );
                expect(typed.textScaler.scale(13), moreOrLessEquals(13 * held));
                expect(typed.size.width, greaterThan(40), reason: reason);
                for (final (index, glyph) in const [
                  (0, Icons.search_rounded),
                  (1, Icons.find_replace_rounded),
                ].take(rows)) {
                  final line = tester.getRect(
                    find.descendant(
                      of: fieldAt(index),
                      matching: find.byType(EditableText),
                    ),
                  );
                  final room = tester.getRect(pill(glyph));
                  // A click above or below the line is one into the field.
                  expect(
                    tester.getSize(fieldAt(index)).height,
                    moreOrLessEquals(28, epsilon: 1),
                    reason: reason,
                  );
                  expect(line.height, lessThanOrEqualTo(28), reason: reason);
                  expect(
                    line.center.dy,
                    moreOrLessEquals(room.center.dy, epsilon: 0.5),
                    reason: '$glyph, $reason',
                  );
                }
                if (rows == 1) continue;
                for (final label in [words.replaceOne, words.replaceAll]) {
                  final drawn = inBar(find.text(label));
                  expect(
                    scaledSizeOf(tester, drawn),
                    moreOrLessEquals(13 * (scale > 1.3 ? 1.3 : scale)),
                  );
                  expect(
                    tester
                        .renderObject<RenderParagraph>(
                          find.descendant(
                            of: drawn,
                            matching: find.byType(RichText),
                          ),
                        )
                        .didExceedMaxLines,
                    isFalse,
                    reason: '$label, $reason',
                  );
                }
                expect(
                  tester.getSize(pill(Icons.find_replace_rounded)).width,
                  greaterThan(120),
                  reason: reason,
                );
              }
            }
          });
          expect(errors, isEmpty);
        });
      }
    }
  }
}

/// The word behind each run of [style] in [text].
Iterable<String> _behindRunsOf(TextStyle style, InlineSpan text) {
  final words = text.toPlainText();
  final behind = <String>[];
  var offset = 0;
  text.visitChildren((span) {
    offset += span is TextSpan ? span.text!.length : 1;
    if (span.style == style) {
      behind.add(words.substring(offset).trimLeft().split(RegExp(r'\s')).first);
    }
    return true;
  });
  return behind;
}

/// ⇥, which a field lets the text input have first and a button does not.
Future<void> _tab(WidgetTester tester, {bool back = false}) async {
  if (tester.testTextInput.hasAnyClients) {
    return _hand(tester, back ? 'insertBacktab:' : 'insertTab:');
  }
  if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await SeatedEditorHarness.settle(tester);
}

/// A key as the system's text input hands it back once nothing took it.
Future<void> _hand(WidgetTester tester, String selector) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.textInput.name,
    SystemChannels.textInput.codec.encodeMethodCall(
      MethodCall('TextInputClient.performSelectors', [
        -1,
        [selector],
      ]),
    ),
    null,
  );
  await SeatedEditorHarness.settle(tester);
}

const String _squats =
    'warmup squat 2x5\n'
    'bench 3x5\n'
    'back squat 3x8\n'
    'row 3x10\n'
    'front squat 5x3';

/// "squat" once in every form of a line, and last in what the preview does
/// not draw.
const String _forms =
    '# squat title\n'
    '- [ ] squat task\n'
    '> squat quote\n'
    'a **squat strong** one\n'
    '[squat link](https://example.org)\n'
    '\n'
    '| a | b |\n'
    '|---|---|\n'
    '| squat cell | c |\n'
    '\n'
    '[an address](https://squat.org)';

final String _long = [
  for (var i = 0; i < 200; i++) i % 50 == 40 ? 'line $i squat' : 'line $i',
].join('\n');

/// Two matches in addresses, which the preview does not draw, some views apart
/// in one line, the first of them at its beginning.
final String _one =
    'intro [the link](https://squat.org) ${'word ' * 700}'
    '[far side](https://squat.org) ${'word ' * 200}end';

/// A match in view, then three the preview does not draw, each a view and more
/// from the one before and all in its first few lines: an address behind long
/// paragraphs, one in the middle of a line longer than the view, a comment.
final String _tall = [
  'squat first',
  for (final name in const ['one', 'two', 'three']) '$name ${'word ' * 300}',
  '[the link](https://squat.org)',
  '${'word ' * 600}[far side](https://squat.org)${' word' * 600}',
  '%% squat %%',
  'behind the comment',
  for (var i = 0; i < 40; i++) 'line $i',
].join('\n');

/// Two matches one view apart from the note's ends and close to each other,
/// then two in addresses, which the preview does not draw: one beside them,
/// one far off.
final String _near = [
  for (var i = 0; i < 200; i++)
    switch (i) {
      90 || 95 => 'line $i squat',
      98 || 160 => '[line $i](https://squat.org)',
      _ => 'line $i',
    },
].join('\n');
