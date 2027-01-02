import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/pages/markdown_colors_page.dart';
import 'package:anta/pages/markdown_settings_page.dart';
import 'package:anta/pages/shortcut_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/widgets/settings_reorder.dart';
import 'package:anta/widgets/settings_search_field.dart';

import 'support/editor_settings_harness.dart';
import 'support/layout_errors.dart';

/// The Editor's page and the text colors in the Mac's Settings (§3, §5 of
/// `docs/macos-settings-spec.md`): their header, their sizes, and the one
/// handle a button or a shortcut is dragged by.
void main() {
  final l10n = AppLocalizationsEn();
  final editor = EditorSettingsHarness()..register();

  Finder id(String identifier) => find.bySemanticsIdentifier(identifier);
  Finder on(Type page, Finder matching) =>
      find.descendant(of: find.byType(page), matching: matching);

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await editor.settle(tester, rounds: 3);
  }

  ScrollPosition scrollOf(WidgetTester tester, Type page) => tester
      .stateList<ScrollableState>(on(page, find.byType(Scrollable)))
      .first
      .position;

  /// Scrolls the page until [of], which is built as it comes near, stands in
  /// its middle.
  Future<void> reach(WidgetTester tester, Type page, Finder of) async {
    final list = scrollOf(tester, page);
    for (var i = 0; i < 60 && of.evaluate().isEmpty; i++) {
      list.jumpTo((list.pixels + 150).clamp(0, list.maxScrollExtent));
      await tester.pump();
    }
    await Scrollable.ensureVisible(tester.element(of.first), alignment: 0.5);
    await editor.settle(tester, rounds: 3);
  }

  Future<void> openColors(WidgetTester tester) async {
    await editor.openEditor(tester);
    unawaited(
      AppNavigator.toMarkdownColors(
        tester.element(find.byType(MarkdownSettingsPage)),
      ),
    );
    await editor.settle(tester);
    expect(find.byType(MarkdownColorsPage), findsOneWidget);
  }

  TextStyle styleOf(WidgetTester tester, Finder text) => tester
      .widget<RichText>(
        find.descendant(of: text, matching: find.byType(RichText)).first,
      )
      .text
      .style!;

  group('the header', () {
    testWidgets('of the Editor begins with New shortcut, and nothing floats', (
      tester,
    ) async {
      await editor.pump(tester);
      await editor.openEditor(tester);
      expect(find.byType(FloatingActionButton), findsNothing);
      final add = find.byTooltip(l10n.toolbarNewShortcut);
      expect(
        tester.getSize(add),
        const Size.square(ShellMetrics.toolbarButtonSize),
      );
      expect(
        tester.getCenter(add).dx,
        lessThan(tester.getCenter(find.byTooltip(l10n.collapseAll)).dx),
      );
      expect(styleOf(tester, find.byIcon(Icons.add_rounded)).fontSize, 18);
      await tester.tap(add);
      await editor.settle(tester);
      expect(find.byType(ShortcutEditorPage), findsOneWidget);
      await leave(tester);
    });

    testWidgets('of the text colors has Add color, and nothing floats', (
      tester,
    ) async {
      await editor.pump(tester);
      await openColors(tester);
      expect(find.byType(FloatingActionButton), findsNothing);
      await tester.tap(find.byTooltip(l10n.addColor));
      await editor.settle(tester);
      expect(find.byType(TextField).hitTestable(), findsWidgets);
      await leave(tester);
    });
  });

  group('the sizes', () {
    testWidgets('of a section: 13 and w600, a glyph of 18, a line of 28 and '
        'the chevron at its end', (tester) async {
      await editor.pump(tester);
      await editor.openEditor(tester);
      final ends = <double>{};
      for (final title in [
        l10n.manageBarProfiles,
        l10n.toolbarLayout,
        l10n.markdownColorsTitle,
        l10n.moneySection,
        l10n.vocabularySection,
        l10n.utilityButtons,
        l10n.generatorTitle,
        l10n.markdownShortcuts,
      ]) {
        final text = on(MarkdownSettingsPage, find.text(title));
        await reach(tester, MarkdownSettingsPage, text);
        final style = styleOf(tester, text);
        expect(style.fontSize, 13, reason: title);
        expect(style.fontWeight, FontWeight.w600, reason: title);
        final line = find.ancestor(of: text, matching: find.byType(InkWell));
        expect(tester.getSize(line).height, 28, reason: title);
        final chevron = find.descendant(
          of: line,
          matching: find.byIcon(Icons.expand_more),
        );
        for (final glyph in tester.widgetList<Icon>(
          find.descendant(of: line, matching: find.byType(Icon)),
        )) {
          expect(glyph.size ?? 18, 18, reason: title);
        }
        expect(
          tester.getTopRight(chevron).dx,
          tester.getTopRight(line).dx,
          reason: title,
        );
        ends.add(tester.getTopRight(chevron).dx);
      }
      expect(ends, hasLength(1));
      await leave(tester);
    });

    testWidgets('of a button and a shortcut: a card of 44 with 4 between, 13 '
        'over 11.5, glyphs of 18', (tester) async {
      await editor.pump(tester);
      await editor.openEditor(tester);
      for (final (first, second, glyph) in [
        (
          SemanticsIds.markdownUtility('undo'),
          SemanticsIds.markdownUtility('redo'),
          Icons.undo,
        ),
        (
          SemanticsIds.markdownShortcutRow('default_bold'),
          SemanticsIds.markdownShortcutRow('default_italic'),
          Icons.format_bold,
        ),
      ]) {
        await reach(tester, MarkdownSettingsPage, id(second));
        Finder material(String row) =>
            find.descendant(of: id(row), matching: find.byType(Material)).first;
        final card = tester.getRect(material(first));
        expect(card.height, 44, reason: first);
        expect(tester.getRect(material(second)).top - card.bottom, 4);
        final texts = find.descendant(
          of: id(first),
          matching: find.byType(Text),
        );
        expect(styleOf(tester, texts.first).fontSize, 13);
        expect(styleOf(tester, texts.last).fontSize, 11.5);
        final icon = find.descendant(
          of: id(first),
          matching: find.byIcon(glyph),
        );
        expect(
          tester.getRect(icon).height,
          lessThanOrEqualTo(18),
          reason: first,
        );
      }
      await leave(tester);
    });

    testWidgets('of the field over the shortcuts: the pane\'s 28, on the '
        'page\'s own ground', (tester) async {
      await editor.pump(tester);
      await editor.openEditor(tester);
      final field = find.widgetWithText(
        SettingsSearchField,
        l10n.searchShortcuts,
      );
      await reach(tester, MarkdownSettingsPage, field);
      expect(tester.getSize(field).height, 28);
      final ground = find
          .ancestor(of: field, matching: find.byType(Material))
          .first;
      expect(
        tester.widget<Material>(ground).color,
        Theme.of(tester.element(field)).colorScheme.pageGround,
      );
      await leave(tester);
    });
  });

  testWidgets('a switch is set anywhere on its row, by the mouse and by the '
      'keys', (tester) async {
    await editor.pump(tester);
    await editor.openEditor(tester);
    final row = find.ancestor(
      of: find.text(l10n.pinUndoRedo),
      matching: find.byType(ListTile),
    );
    bool isOn() => tester
        .widget<Switch>(find.descendant(of: row, matching: find.byType(Switch)))
        .value;
    expect(tester.getSize(row).height, greaterThanOrEqualTo(40));
    final was = isOn();
    await tester.tapAt(tester.getTopLeft(row) + const Offset(3, 3));
    await editor.settle(tester, rounds: 3);
    expect(isOn(), !was);

    for (var i = 0; i < 40; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused?.findAncestorWidgetOfExactType<ListTile>() ==
          tester.widget(row)) {
        break;
      }
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await editor.settle(tester, rounds: 3);
    expect(isOn(), was);
    await leave(tester);
  });

  group('the order is changed by the one handle at a row\'s start:', () {
    /// Drags from [from] down past [rows] cards, with a mouse that rests
    /// nowhere.
    Future<void> drag(WidgetTester tester, Offset from, int rows) async {
      final mouse = await tester.startGesture(
        from,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(milliseconds: 20));
      for (var i = 0; i < rows * 6; i++) {
        await mouse.moveBy(const Offset(0, 9));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await mouse.up();
      await editor.settle(tester);
    }

    Finder handleIn(String row) =>
        find.descendant(of: id(row), matching: find.byIcon(Icons.drag_handle));

    testWidgets('a button\'s', (tester) async {
      await editor.pump(tester);
      await editor.openEditor(tester);
      final undo = SemanticsIds.markdownUtility('undo');
      final redo = SemanticsIds.markdownUtility('redo');
      await reach(tester, MarkdownSettingsPage, id(redo));
      expect(
        find.descendant(
          of: find.byType(ReorderableListView),
          matching: find.byType(ReorderableDragStartListener),
        ),
        findsNWidgets(
          find
              .descendant(
                of: find.byType(ReorderableListView),
                matching: find.byType(ReorderHandle),
              )
              .evaluate()
              .length,
        ),
      );
      expect(handleIn(undo), findsOneWidget);

      await drag(tester, tester.getCenter(find.text(l10n.undo)), 1);
      expect(
        tester.getTopLeft(id(undo)).dy,
        lessThan(tester.getTopLeft(id(redo)).dy),
        reason: 'the row itself is no handle',
      );

      await drag(tester, tester.getCenter(handleIn(undo)), 1);
      expect(
        tester.getTopLeft(id(redo)).dy,
        lessThan(tester.getTopLeft(id(undo)).dy),
      );
      await leave(tester);
    });

    testWidgets('a shortcut\'s', (tester) async {
      await editor.pump(tester);
      await editor.openEditor(tester);
      final bold = SemanticsIds.markdownShortcutRow('default_bold');
      final italic = SemanticsIds.markdownShortcutRow('default_italic');
      await reach(tester, MarkdownSettingsPage, id(italic));
      expect(handleIn(bold), findsOneWidget);
      await drag(tester, tester.getCenter(handleIn(bold)), 1);
      expect(
        tester.getTopLeft(id(italic)).dy,
        lessThan(tester.getTopLeft(id(bold)).dy),
      );
      await leave(tester);
    });
  });

  group('at 700 × 480 fits whole, from its first row to its last:', () {
    for (final page in const [MarkdownSettingsPage, MarkdownColorsPage]) {
      for (final language in const ['de', 'ro']) {
        for (final zoom in const [1.0, 2.0]) {
          testWidgets('$page in $language at zoom $zoom', (tester) async {
            final errors = await layoutErrorsDuring(() async {
              await editor.pump(
                tester,
                surface: const Size(700, 480),
                locale: Locale(language),
                textScale: zoom,
              );
              await (page == MarkdownColorsPage
                  ? openColors(tester)
                  : editor.openEditor(tester));
              final list = scrollOf(tester, page);
              while (list.extentAfter > 0) {
                list.jumpTo((list.pixels + 200).clamp(0, list.maxScrollExtent));
                await tester.pump();
              }
            });
            expect([for (final error in errors) '$error'], isEmpty);
            await leave(tester);
          });
        }
      }
    }
  });
}
