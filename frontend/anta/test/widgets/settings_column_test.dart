import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/dev_options.dart';
import 'package:anta/models/settings_catalogue.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/widgets/settings_panel.dart';
import 'package:anta/widgets/settings_section_list.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/settings_panes_harness.dart';

/// The left column of the Mac's Settings (`docs/macos-settings-spec.md` §2):
/// its rows, its keys and its search field, which narrows the pane too.
void main() {
  final l10n = AppLocalizationsEn();
  final settings = SettingsPanesHarness()..register();

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  final shownIn = SettingsPanesHarness.shownIn;
  Finder id(String identifier) => find.bySemanticsIdentifier(identifier);
  Finder inColumn(Finder of) =>
      find.descendant(of: of, matching: find.byType(Text));
  Finder inPanel(String words) => find.descendant(
    of: id(SemanticsIds.settingsPanel),
    matching: find.text(words),
  );
  List<SettingsHubRow> listed() => [
    for (final row in SettingsHubRow.values)
      if (settings.rowOf(row).evaluate().isNotEmpty) row,
  ];
  bool hasKeys(WidgetTester tester, Finder field) =>
      tester.widget<EditableText>(field).focusNode.hasFocus;
  List<String> titlesIn(WidgetTester tester) => [
    for (final row in tester.widgetList<SettingsSectionCard>(
      find.byType(SettingsSectionCard),
    ))
      row.section.title,
  ];

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settings.settle(tester);
  }

  testWidgets('lists what the phone\'s hub lists and no row of the sidebar\'s, '
      'the Help menu\'s or an Android permission; Developer options once '
      'unlocked', (tester) async {
    final route = await settings.open(tester);
    const rows = [
      SettingsHubRow.calendarSettings,
      SettingsHubRow.calendarAppearance,
      SettingsHubRow.fastingSettings,
      SettingsHubRow.alertSettings,
      SettingsHubRow.markdownSettings,
      SettingsHubRow.settings,
      SettingsHubRow.language,
      SettingsHubRow.theme,
      SettingsHubRow.databaseSettings,
      SettingsHubRow.syncSettings,
    ];
    expect(listed(), rows);
    expect(shownIn(route), SettingsHubRow.settings, reason: 'opens at General');
    for (final row in rows) {
      expect(
        tester.widget<Text>(inColumn(settings.rowOf(row))).data,
        row.title(l10n),
        reason: 'the name and no caption',
      );
    }
    for (final group in [
      l10n.settingsSectionCalendar,
      l10n.settingsSectionNotes,
      l10n.settingsSectionApp,
    ]) {
      expect(inPanel(group), findsWidgets, reason: group);
    }
    expect(inPanel(l10n.settingsSectionHowTo), findsNothing);

    DevOptions.instance.developerModeUnlocked = true;
    await tester.pump();
    expect(listed(), [...rows, SettingsHubRow.developerOptions]);
    await leave(tester);
  });

  testWidgets('the field stands over the rows by the sizes of the spec, at '
      'every zoom', (tester) async {
    await settings.open(tester, textScale: 2);
    final panel = tester.getRect(id(SemanticsIds.settingsPanel));
    final box = tester.getRect(
      find
          .ancestor(
            of: settings.field,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Container && widget.foregroundDecoration != null,
            ),
          )
          .first,
    );
    expect(box.size, const Size(220 - 2 * 8, 28));
    // Under the header of 52 and its line.
    expect(box.topLeft - panel.topLeft, const Offset(8, 53 + 10));
    await leave(tester);
  });

  testWidgets('Tab goes from the field to the rows to the pane, and past the '
      'field\'s own button', (tester) async {
    final route = await settings.open(tester);
    await settings.search(tester, 'theme');
    expect(hasKeys(tester, settings.field), isTrue);

    await settings.press(tester, LogicalKeyboardKey.tab);
    expect(hasKeys(tester, settings.field), isFalse);
    await settings.press(tester, LogicalKeyboardKey.arrowDown);
    expect(shownIn(route), SettingsHubRow.theme, reason: 'the rows have them');

    await settings.press(tester, LogicalKeyboardKey.tab);
    await settings.press(tester, LogicalKeyboardKey.enter);
    expect(shownIn(route), SettingsHubRow.theme);
    await settings.press(tester, LogicalKeyboardKey.arrowUp);
    expect(shownIn(route), SettingsHubRow.theme, reason: 'the pane has them');
    await leave(tester);
  });

  group('the search', () {
    testWidgets('finds a page by its name, its caption and its keywords, and '
        'the pane stays while it is typed', (tester) async {
      final route = await settings.open(tester);
      for (final (words, rows) in [
        ('fasting', [SettingsHubRow.fastingSettings]),
        // A caption the column does not show, and a word of a page's rows.
        ('merge', [SettingsHubRow.syncSettings]),
        ('display language', [SettingsHubRow.language]),
        ('orthodox', [SettingsHubRow.fastingSettings]),
        ('pick a date', [SettingsHubRow.calendarSettings]),
      ]) {
        await settings.search(tester, words);
        expect(listed(), rows, reason: words);
        expect(shownIn(route), SettingsHubRow.settings, reason: words);
      }
      // A group's own label keeps all of it, as in the phone's hub.
      await settings.search(tester, l10n.settingsSectionNotes);
      expect(listed(), contains(SettingsHubRow.markdownSettings));
      await leave(tester);
    });

    testWidgets('does not find a page by words that the Mac does not show: '
        'the phone\'s form, a row that is not there', (tester) async {
      await settings.open(tester);
      for (final words in [
        'date wheel',
        'follow the phone',
        'vibration',
        'haptic',
        'scope',
      ]) {
        await settings.search(tester, words);
        expect(listed(), isEmpty, reason: words);
      }
      await leave(tester);
    });

    testWidgets('says "No matches" where nothing is found, and the pane keeps '
        'its page whole', (tester) async {
      final route = await settings.open(tester);
      final whole = titlesIn(tester);
      await settings.search(tester, 'qqq');
      expect(find.text(l10n.noMatchesFound), findsOneWidget);
      expect(listed(), isEmpty);
      expect(shownIn(route), SettingsHubRow.settings);
      expect(titlesIn(tester), whole);

      await settings.press(tester, LogicalKeyboardKey.enter);
      expect(hasKeys(tester, settings.field), isTrue, reason: 'nowhere to go');
      await leave(tester);
    });

    for (final key in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.arrowDown,
    ]) {
      testWidgets('${key.keyLabel} goes to the first row found and its page, '
          'and the arrows on from there', (tester) async {
        final route = await settings.open(tester);
        await settings.search(tester, 'traditions');
        await settings.press(tester, key);
        expect(shownIn(route), SettingsHubRow.fastingSettings);
        expect(hasKeys(tester, settings.field), isFalse);

        await settings.search(tester, 'display language');
        await settings.press(tester, key);
        expect(shownIn(route), SettingsHubRow.language);
        await settings.search(tester, '');
        await settings.press(tester, key);
        expect(
          shownIn(route),
          SettingsHubRow.language,
          reason: 'no words: only the keys go',
        );
        await settings.press(tester, LogicalKeyboardKey.arrowUp);
        expect(shownIn(route), SettingsHubRow.settings);
        await leave(tester);
      });
    }

    testWidgets('Esc clears the words first, and only the next one closes the '
        'panel; held down it does no more than the first', (tester) async {
      final route = await settings.open(tester);
      await settings.search(tester, 'theme');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await settings.settle(tester);
      expect(route.isActive, isTrue);
      expect(tester.widget<EditableText>(settings.field).controller.text, '');
      expect(listed(), hasLength(10));
      expect(hasKeys(tester, settings.field), isTrue);

      await settings.press(tester, LogicalKeyboardKey.escape);
      expect(route.isActive, isFalse);
      await leave(tester);
    });

    testWidgets('the keys of an input method that composes are its own', (
      tester,
    ) async {
      final route = await settings.open(tester);
      await tester.tap(settings.field);
      await tester.pump();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'the',
          selection: TextSelection.collapsed(offset: 3),
          composing: TextRange(start: 0, end: 3),
        ),
      );
      await tester.pump();
      await settings.press(tester, LogicalKeyboardKey.arrowDown);
      expect(shownIn(route), SettingsHubRow.settings);
      expect(hasKeys(tester, settings.field), isTrue);
      expect(
        tester.widget<EditableText>(settings.field).controller.text,
        'the',
      );
      await leave(tester);
    });

    testWidgets('narrows the page in the pane by the same words and marks '
        'them; a page that has none of them shows all its rows', (
      tester,
    ) async {
      final route = await settings.open(tester);
      final general = titlesIn(tester);
      await settings.search(tester, 'line numbers');
      expect(titlesIn(tester), [l10n.editorSection]);
      expect(id(SemanticsIds.appSettingsLineNumbers), findsOneWidget);
      expect(id(SemanticsIds.appSettingsWordWrap), findsNothing);
      final title = tester
          .widgetList<RichText>(
            find.descendant(
              of: id(SemanticsIds.appSettingsLineNumbers),
              matching: find.byType(RichText),
            ),
          )
          .map((text) => text.text)
          .firstWhere((text) => text.toPlainText() == l10n.showLineNumbers);
      var pieces = 0;
      title.visitChildren((_) {
        pieces++;
        return true;
      });
      expect(pieces, greaterThan(1), reason: 'marked');

      // Found by a caption, which is the column's alone.
      await settings.search(tester, 'auto-save browsing');
      expect(listed(), [SettingsHubRow.settings]);
      expect(titlesIn(tester), general);

      // The next page is narrowed by what is still in the field.
      await settings.search(tester, 'holiday');
      await settings.press(tester, LogicalKeyboardKey.enter);
      expect(shownIn(route), SettingsHubRow.calendarSettings);
      expect(titlesIn(tester), [l10n.calendarSection]);
      await leave(tester);
    });

    testWidgets('is the one field: no page of the pane draws its own, but for '
        'Developer options, whose words go first there', (tester) async {
      DevOptions.instance.developerModeUnlocked = true;
      final route = await settings.open(tester);
      for (final row in [
        SettingsHubRow.settings,
        SettingsHubRow.calendarSettings,
        SettingsHubRow.calendarAppearance,
        SettingsHubRow.fastingSettings,
      ]) {
        await settings.pick(tester, row);
        expect(shownIn(route), row);
        expect(id(SemanticsIds.settingsSearch), findsNothing, reason: row.name);
      }
      await settings.pick(tester, SettingsHubRow.developerOptions);
      final own = find.descendant(
        of: id(SemanticsIds.settingsSearch),
        matching: find.byType(EditableText),
        matchRoot: true,
      );
      expect(own, findsOneWidget);
      expect(
        tester
            .getSize(
              find
                  .ancestor(
                    of: own,
                    matching: find.byWidgetPredicate(
                      (widget) =>
                          widget is Container &&
                          widget.foregroundDecoration != null,
                    ),
                  )
                  .first,
            )
            .height,
        ShellMetrics.searchFieldHeight,
      );

      await settings.search(tester, 'repaint');
      expect(titlesIn(tester), [l10n.performanceMonitoring]);
      await tester.enterText(own, 'cursor');
      await tester.pumpAndSettle();
      expect(titlesIn(tester), [l10n.editorDebug]);
      await settings.press(tester, LogicalKeyboardKey.escape);
      expect(route.isActive, isTrue);
      expect(titlesIn(tester), [l10n.performanceMonitoring]);
      await leave(tester);
    });

    testWidgets('a click on the field\'s button clears it and leaves it the '
        'keys', (tester) async {
      await settings.open(tester);
      await settings.search(tester, 'theme');
      await tester.tap(
        id(SemanticsIds.settingsSearchClear),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(listed(), hasLength(10));
      expect(hasKeys(tester, settings.field), isTrue);
      expect(id(SemanticsIds.settingsSearchClear), findsNothing);
      await leave(tester);
    });
  });

  testWidgets('Settings open again at the page that was left, Theme as well', (
    tester,
  ) async {
    await settings.open(tester, row: SettingsHubRow.theme);
    await settings.press(tester, LogicalKeyboardKey.escape);
    expect(AppNavigator.isSettingsOpen, isFalse);
    final again = await settings.openOver(tester);
    expect(shownIn(again), SettingsHubRow.theme);
    await settings.press(tester, LogicalKeyboardKey.arrowUp);
    expect(shownIn(again), SettingsHubRow.language);
    await settings.press(tester, LogicalKeyboardKey.arrowUp);
    expect(shownIn(again), SettingsHubRow.settings);
    expect(again, isA<SettingsPanelRoute>());
    await leave(tester);
  });
}
