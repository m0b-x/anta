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
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/utils/re_editor_search_controller.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/focus_ring.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';
import 'package:anta/widgets/note_match_list_sheet.dart';
import 'package:anta/widgets/note_search_bar.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/fake_share_service.dart';
import 'support/layout_errors.dart';
import 'support/seated_editor_harness.dart';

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
      notes: {'squats': _squats, 'rows': 'row 3x10\nrow 4x8', 'long': _long},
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
                RegExp(r'^[ \d]+(/\d+\+?)?$').hasMatch(widget.data!),
      ),
      matching: find.byType(Material),
    ),
  ).first;

  ReEditorSearchController searchOf(WidgetTester tester) => tester
      .widget<ModernEditorWrapper>(find.byType(ModernEditorWrapper))
      .searchController;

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

  /// The words of the bar's first field, whatever its hint says by then.
  Finder fieldAt(int index) => inBar(find.byType(TextField)).at(index);

  Future<void> look(WidgetTester tester, String words) async {
    await tester.enterText(fieldAt(0), words);
    await found(tester);
  }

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
        moreOrLessEquals(fieldRect.center.dy, epsilon: 1),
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
      final editor = await mount(tester, surface: _narrow);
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

      searchOf(tester).openSearch();
      editor.page.markNeedsBuild();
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
      final replaceAll = inBar(find.widgetWithText(FilledButton, 'All'));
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
        expect(tester.getSize(row.first).height, 28, reason: label);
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
      final one = inBar(find.widgetWithText(OutlinedButton, 'Replace'));
      final all = inBar(find.widgetWithText(FilledButton, 'All'));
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
              for (final scale in const [0.85, 1.0, 1.3, 2.0]) {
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

final String _long = [
  for (var i = 0; i < 200; i++) i % 50 == 40 ? 'line $i squat' : 'line $i',
].join('\n');
