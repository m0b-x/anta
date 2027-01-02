import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/pages/markdown_colors_page.dart';
import 'package:anta/pages/markdown_settings_page.dart';
import 'package:anta/pages/shortcut_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/focus_ring.dart';
import 'package:anta/widgets/form_rows.dart' show FormSwitch;
import 'package:anta/widgets/settings_reorder.dart';
import 'package:anta/widgets/settings_search_field.dart';

import 'support/editor_settings_harness.dart';
import 'support/layout_errors.dart';
import 'support/pane_guidelines.dart';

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
    if (of.evaluate().isEmpty) {
      list.jumpTo(0);
      await tester.pump();
    }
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
        'a chevron of 16 where the kit\'s rows have theirs', (tester) async {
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
        final glyph = find
            .descendant(of: line, matching: find.byType(Icon))
            .first;
        expect(tester.getSize(glyph), const Size.square(18), reason: title);
        expect(tester.getSize(chevron), const Size.square(16), reason: title);
        // From its middle: an open section's chevron is turned by a half, and
        // its corners with it.
        final end = tester.getCenter(chevron).dx + 8;
        expect(tester.getTopRight(line).dx - end, 12, reason: title);
        ends.add(end);
      }
      expect(ends, hasLength(1));
      await leave(tester);
    });

    testWidgets('of a row\'s trailing mark: a chevron as a section\'s, and a '
        'switch where it stood', (tester) async {
      await editor.pump(tester);
      await editor.openEditor(tester);
      final end = tester.getTopRight(find.byType(MarkdownSettingsPage)).dx;
      for (final row in [
        SemanticsIds.markdownPerNoteCurrency,
        SemanticsIds.markdownAutocompleteOptions,
      ]) {
        await reach(tester, MarkdownSettingsPage, id(row));
        final chevron = find.descendant(
          of: id(row),
          matching: find.byIcon(Icons.chevron_right),
        );
        expect(tester.getSize(chevron), const Size.square(16), reason: row);
        expect(end - tester.getTopRight(chevron).dx, 28, reason: row);
      }
      final toggle = find.byType(FormSwitch).first;
      expect(end - tester.getTopRight(toggle).dx, 16);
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

  for (final (layout, open, shut) in const [
    ('points up while it is open, as the kit\'s, on the Mac', 0.5, 0.0),
    ('points down while it is open on the phone', 0.0, 0.5),
  ]) {
    testWidgets('a section\'s chevron $layout', (tester) async {
      if (open == 0.5) {
        await editor.pump(tester);
        await editor.openEditor(tester);
      } else {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(412, 915);
        addTearDown(tester.view.reset);
        await editor.pumpPhone(
          tester,
          const MarkdownSettingsPage(allShortcuts: []),
        );
      }
      final title = find.text(l10n.toolbarLayout);
      double turns() => tester
          .widget<AnimatedRotation>(
            find.descendant(
              of: find
                  .ancestor(of: title, matching: find.byType(InkWell))
                  .first,
              matching: find.byType(AnimatedRotation),
            ),
          )
          .turns;
      expect(turns(), open);
      await tester.tap(title);
      await editor.settle(tester);
      expect(turns(), shut);
      await tester.tap(title);
      await editor.settle(tester);
      await leave(tester);
    });
  }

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
    /// Drags from [from] down past [rows] cards, after resting there for
    /// [held].
    Future<void> drag(
      WidgetTester tester,
      Offset from,
      int rows, {
      Duration held = const Duration(milliseconds: 20),
      PointerDeviceKind kind = PointerDeviceKind.mouse,
    }) async {
      final mouse = await tester.startGesture(from, kind: kind);
      await tester.pump(held);
      for (var i = 0; i < rows * 6; i++) {
        await mouse.moveBy(const Offset(0, 9));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await mouse.up();
      await editor.settle(tester);
    }

    const hold = Duration(milliseconds: 700);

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
      final there = tester.getTopLeft(id(italic));
      await drag(tester, tester.getCenter(find.text(l10n.bold)), 1, held: hold);
      expect(tester.getTopLeft(id(italic)), there, reason: 'a hold lifts none');

      await drag(tester, tester.getCenter(handleIn(bold)), 1);
      expect(
        tester.getTopLeft(id(italic)).dy,
        lessThan(tester.getTopLeft(id(bold)).dy),
      );
      await leave(tester);
    });

    testWidgets('a shortcut\'s on the phone by a long hold on its card too', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 915);
      addTearDown(tester.view.reset);
      await editor.pumpPhone(
        tester,
        const MarkdownSettingsPage(allShortcuts: []),
      );
      final task = SemanticsIds.markdownShortcutRow('default_checkbox');
      final bullet = SemanticsIds.markdownShortcutRow('default_bullet_list');
      await reach(tester, MarkdownSettingsPage, id(bullet));
      final wasFirst =
          tester.getTopLeft(id(task)).dy < tester.getTopLeft(id(bullet)).dy;
      final (first, second) = wasFirst ? (task, bullet) : (bullet, task);
      await drag(
        tester,
        tester.getCenter(
          find.descendant(of: id(first), matching: find.byType(Text)).first,
        ),
        2,
        held: hold,
        kind: PointerDeviceKind.touch,
      );
      expect(
        tester.getTopLeft(id(second)).dy,
        lessThan(tester.getTopLeft(id(first)).dy),
      );
      await leave(tester);
    });
  });

  group('a right-click opens the row\'s own menu at the pointer:', () {
    Future<void> rightClick(WidgetTester tester, Finder on) async {
      await tester.tap(
        on,
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await editor.settle(tester);
    }

    Finder entry(String words) => find.descendant(
      of: find.byWidgetPredicate((widget) => widget is PopupMenuEntry),
      matching: find.text(words),
    );

    testWidgets('a shortcut\'s has what its button has, and a button\'s row '
        'has none', (tester) async {
      await editor.pump(tester);
      await editor.openEditor(tester);
      final card = id(SemanticsIds.markdownShortcutRow('default_highlight'));
      await reach(tester, MarkdownSettingsPage, card);
      final name = find.descendant(of: card, matching: find.byType(Text)).first;
      final at = tester.getCenter(name);
      await rightClick(tester, name);
      expect(entry(l10n.setCategory), findsOneWidget);
      expect(entry(l10n.edit), findsNothing);
      expect(entry(l10n.delete), findsNothing);
      expect(
        (tester.getTopLeft(entry(l10n.setCategory)) - at).distance,
        lessThan(80),
      );
      await tester.tap(entry(l10n.setCategory));
      await editor.settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await editor.settle(tester);

      final button = id(SemanticsIds.markdownUtility('redo'));
      scrollOf(tester, MarkdownSettingsPage).jumpTo(0);
      await tester.pump();
      await reach(tester, MarkdownSettingsPage, button);
      await rightClick(tester, button);
      expect(
        find.byWidgetPredicate((widget) => widget is PopupMenuEntry),
        findsNothing,
      );
      await leave(tester);
    });

    testWidgets('a color\'s has all three, and a preset\'s row none', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final stored = await SettingsService.getInstance();
        await stored.setCustomColors({'mine': const Color(0xff336699)});
      });
      await editor.pump(tester);
      await openColors(tester);
      await rightClick(tester, find.text('mine'));
      for (final words in [
        l10n.markdownColorsRecolor,
        l10n.markdownColorsRename,
        l10n.markdownColorsDelete,
      ]) {
        expect(entry(words), findsOneWidget);
      }
      await tester.tap(entry(l10n.markdownColorsDelete));
      await editor.settle(tester);
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byWidgetPredicate(
                (widget) => widget is ButtonStyleButton,
              ),
            )
            .last,
      );
      await editor.settle(tester);
      expect(find.text('mine'), findsNothing);

      await rightClick(tester, find.byType(ListTile).hitTestable().first);
      expect(
        find.byWidgetPredicate((widget) => widget is PopupMenuEntry),
        findsNothing,
      );
      await leave(tester);
    });
  });

  group('the keys', () {
    testWidgets('are shown by the focus line on a category, the ratio and Edit '
        'colors', (tester) async {
      await editor.pump(tester);
      await editor.openEditor(tester);
      for (final control in [
        on(MarkdownSettingsPage, find.byType(Slider)),
        find.ancestor(
          of: find.text(l10n.editColors),
          matching: find.byType(OutlinedButton),
        ),
        find.byType(FilterChip),
      ]) {
        await reach(tester, MarkdownSettingsPage, control);
        expect(EditorSettingsHarness.isRinged(tester, control), isFalse);
        await editor.focus(tester, control);
        expect(
          EditorSettingsHarness.isRinged(tester, control),
          isTrue,
          reason: '$control',
        );
      }
      await leave(tester);
    });

    testWidgets('are on a row by a line 8 from what the row begins with, which '
        'covers nothing and has no fill', (tester) async {
      await editor.pump(tester);
      await editor.openEditor(tester);
      final ledger = find.text(l10n.moneyLedgerEnabledLabel);
      await reach(tester, MarkdownSettingsPage, ledger);
      await tester.tap(ledger);
      await editor.settle(tester, rounds: 4);
      final fill = AppTheme.light().focusColor.toARGB32();
      for (final (row, glyph) in [
        (l10n.manageBarProfiles, Icons.dashboard_customize),
        (l10n.toolbarLayout, Icons.view_column),
        (l10n.splitToolbar, null),
        (l10n.pinUndoRedo, null),
        (l10n.moneyLedgerEnabledLabel, null),
        (l10n.moneyStartBalance, null),
        (l10n.moneyPerNoteCurrency, null),
        (l10n.vocabularyOptions, null),
        (l10n.generatorLimit, null),
      ]) {
        final named = on(MarkdownSettingsPage, find.text(row));
        await reach(tester, MarkdownSettingsPage, named);
        final text = named.first;
        final ring = find
            .ancestor(of: text, matching: find.byType(FocusRing))
            .first;
        final ink = find.descendant(of: ring, matching: find.byType(InkWell));
        await editor.focus(tester, ring);
        expect(EditorSettingsHarness.isRinged(tester, text), isTrue);
        final line = tester.getRect(ring);
        final first = tester.getRect(
          glyph == null
              ? text
              : find.descendant(of: ring, matching: find.byIcon(glyph)),
        );
        expect(first.left - line.left, 8, reason: row);
        for (final drawn in find
            .descendant(
              of: ring,
              matching: find.byWidgetPredicate(
                (widget) => widget is Icon || widget is RichText,
              ),
            )
            .evaluate()) {
          final box = drawn.renderObject! as RenderBox;
          // Through its transform: an open section's chevron is turned.
          final rect = MatrixUtils.transformRect(
            box.getTransformTo(null),
            Offset.zero & box.size,
          );
          expect(line.deflate(2).contains(rect.topLeft), isTrue, reason: row);
          expect(line.right - rect.right, greaterThanOrEqualTo(8));
        }
        expect(
          Material.of(tester.element(ink.first)),
          isNot(
            paints..something(
              (method, arguments) =>
                  method.toString().contains('draw') &&
                  arguments.whereType<Paint>().any(
                    (paint) => paint.color.toARGB32() == fill,
                  ),
            ),
          ),
          reason: row,
        );
      }
      // The suite's database is one: the ledger is off for the next test.
      await reach(tester, MarkdownSettingsPage, ledger);
      await tester.tap(ledger);
      await editor.settle(tester, rounds: 4);
      await leave(tester);
    });

    for (final isMac in const [true, false]) {
      final layout = isMac ? 'on the Mac' : 'on the phone';

      Future<void> open(WidgetTester tester) async {
        if (isMac) {
          await editor.pump(tester);
          await editor.openEditor(tester);
        } else {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(412, 915);
          addTearDown(tester.view.reset);
          await editor.pumpPhone(
            tester,
            const MarkdownSettingsPage(allShortcuts: []),
          );
        }
      }

      testWidgets('pass the money rows while the ledger is off, $layout', (
        tester,
      ) async {
        await open(tester);
        Finder rowOf(String title) => find
            .ancestor(
              of: find.text(title),
              matching: find.byType(isMac ? ListTile : Row),
            )
            .first;
        final ledger = rowOf(l10n.moneyLedgerEnabledLabel);
        final suffix = rowOf(l10n.moneyCurrencySuffixLabel);
        final dependent = [
          id(SemanticsIds.markdownMoneyStart),
          id(SemanticsIds.markdownMoneySymbol),
          suffix,
          id(SemanticsIds.markdownPerNoteCurrency),
        ];
        bool isSet(Finder row) => tester
            .widget<Switch>(
              find.descendant(of: row, matching: find.byType(Switch)),
            )
            .value;
        Future<void> space() async {
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await editor.settle(tester, rounds: 3);
        }

        await reach(tester, MarkdownSettingsPage, suffix);
        expect(isSet(ledger), isFalse);

        /// The dependent rows that have the keys on the way from the ledger's
        /// switch to the next section's line.
        Future<Set<int>> passed() async {
          await editor.focus(tester, ledger);
          final on = <int>{};
          final next = find
              .ancestor(
                of: find.text(l10n.vocabularySection),
                matching: find.byType(InkWell),
              )
              .first;
          for (var i = 0; i < 12; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pump();
            for (final (at, row) in dependent.indexed) {
              if (EditorSettingsHarness.hasKeys(row)) on.add(at);
            }
            if (EditorSettingsHarness.hasKeys(next)) return on;
          }
          fail('the next section was not reached');
        }

        expect(await passed(), isEmpty);

        await editor.focus(tester, ledger);
        await space();
        expect(isSet(ledger), isTrue);
        expect(await passed(), {0, 1, 2, 3});

        // The ledger goes off with the keys on one of its rows.
        await editor.focus(tester, suffix);
        final was = isSet(suffix);
        await tester.tap(
          find.descendant(of: ledger, matching: find.byType(Switch)),
        );
        await editor.settle(tester, rounds: 3);
        expect(isSet(ledger), isFalse);
        expect(EditorSettingsHarness.hasKeys(suffix), isFalse);
        await space();
        expect(isSet(suffix), was);
        await leave(tester);
      });

      testWidgets('pass Clear filters while it is not shown, $layout', (
        tester,
      ) async {
        await open(tester);
        final chip = find.byType(FilterChip);
        await reach(tester, MarkdownSettingsPage, chip);
        final clear = find.widgetWithText(TextButton, l10n.clearFilters);
        final spoken = find.semantics.byLabel(l10n.clearFilters);

        Future<bool> isNext() async {
          await editor.focus(tester, chip);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          return EditorSettingsHarness.hasKeys(clear);
        }

        expect(clear, findsOneWidget, reason: 'its place is kept');
        expect(await isNext(), isFalse);
        expect(spoken, findsNothing);

        await tester.tap(chip);
        await editor.settle(tester, rounds: 4);
        expect(await isNext(), isTrue);
        expect(spoken, findsOne);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await editor.settle(tester, rounds: 4);
        expect(tester.widget<FilterChip>(chip).selected, isFalse);
        expect(EditorSettingsHarness.hasKeys(clear), isFalse);
        await leave(tester);
      });
    }
  });

  group('the label and the contrast guideline are met by', () {
    for (final page in const [MarkdownSettingsPage, MarkdownColorsPage]) {
      for (final (language, zoom) in const [('en', 1.0), ('de', 2.0)]) {
        testWidgets('$page in $language at zoom $zoom', (tester) async {
          final semantics = tester.ensureSemantics();
          await editor.pump(tester, locale: Locale(language), textScale: zoom);
          await (page == MarkdownColorsPage
              ? openColors(tester)
              : editor.openEditor(tester));
          await expectPaneGuidelines(
            tester,
            on(
              page,
              find.byWidgetPredicate(
                (widget) =>
                    widget is Scrollable &&
                    widget.axisDirection == AxisDirection.down,
              ),
            ).first,
          );
          await leave(tester);
          semantics.dispose();
        });
      }
    }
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
