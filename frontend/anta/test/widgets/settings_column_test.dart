import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/app_settings/app_settings_bloc.dart';
import 'package:anta/bloc/pairing/pairing_bloc.dart';
import 'package:anta/bloc/share/share_bloc.dart';
import 'package:anta/bloc/sync/sync_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/dev_options.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/settings_catalogue.dart';
import 'package:anta/pages/language_theme_settings_pages.dart';
import 'package:anta/pages/settings_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/settings_panel.dart';
import 'package:anta/widgets/settings_section_list.dart';

import '../goldens/support/golden_fonts.dart';
import '../services/pairing_support.dart';
import '../support/fake_share_service.dart';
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

  /// The row that the line says the keys are on.
  SettingsHubRow? ringed(WidgetTester tester) => listed().where((row) {
    final line = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: settings.rowOf(row),
            matching: find.byType(DecoratedBox),
            matchRoot: true,
          )
          .first,
    );
    return (line.decoration as BoxDecoration).border != null;
  }).singleOrNull;

  /// Makes the page in the pane refuse to go, and tell [onAsk].
  VoidCallback guardPane(WidgetTester tester, VoidCallback onAsk) =>
      PageSeat.of(tester.element(find.byType(SettingsPage)))!.guard(
        isClean: () => false,
        ask: (_) async {
          onAsk();
          return false;
        },
      );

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
        // A page's name and the title of another's row.
        (
          'fasting',
          [SettingsHubRow.calendarAppearance, SettingsHubRow.fastingSettings],
        ),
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
      for (final (words, held) in [
        ('date wheel', l10n.calendarWheelSetsDate),
        ('follow the phone', l10n.themeSettingsDesc),
        ('scope', l10n.counterScope),
        ('essential', l10n.permissionsEssentialSection),
        // Two rows that General has on the phone alone.
        ('haptic', l10n.hapticFeedback),
        ('swipe', l10n.folderSwipeGesture),
      ]) {
        expect(held.toLowerCase(), contains(words), reason: 'on the phone');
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

    testWidgets('Esc clears the words first, then leaves the field for the '
        'rows, and only from there closes the panel; held down it does no '
        'more than the first', (tester) async {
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
      expect(route.isActive, isTrue);
      expect(hasKeys(tester, settings.field), isFalse);
      expect(ringed(tester), SettingsHubRow.settings);
      await settings.press(tester, LogicalKeyboardKey.arrowDown);
      expect(shownIn(route), SettingsHubRow.language, reason: 'the rows do');

      await settings.press(tester, LogicalKeyboardKey.escape);
      expect(route.isActive, isFalse);
      await leave(tester);
    });

    testWidgets('Esc on the rows asks the pane\'s page', (tester) async {
      final route = await settings.open(tester);
      var asked = 0;
      final release = guardPane(tester, () => asked++);
      await settings.search(tester, '');
      await settings.press(tester, LogicalKeyboardKey.escape);
      expect(asked, 0);
      await settings.press(tester, LogicalKeyboardKey.escape);
      expect(asked, 1);
      expect(route.isActive, isTrue);
      release();
      await leave(tester);
    });

    testWidgets('the keys of an input method that composes are its own, not '
        'the column\'s, a shortcut\'s or the panel\'s', (tester) async {
      const keys = [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.escape,
      ];
      final taken = <LogicalKeyboardKey>[];
      await settings.shell.pump(
        tester,
        builder: (context, child) => CallbackShortcuts(
          bindings: {
            for (final key in keys) SingleActivator(key): () => taken.add(key),
          },
          child: settings.builder()(context, child),
        ),
      );
      final route = await settings.openOver(tester);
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
      for (final key in keys) {
        await settings.press(tester, key);
        expect(taken, isEmpty, reason: key.keyLabel);
        expect(route.isActive, isTrue, reason: key.keyLabel);
        expect(shownIn(route), SettingsHubRow.settings);
        expect(hasKeys(tester, settings.field), isTrue);
        expect(
          tester.widget<EditableText>(settings.field).controller.text,
          'the',
        );
      }
      await leave(tester);
    });

    for (final (held, key) in [
      (LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.arrowDown),
      (LogicalKeyboardKey.shiftLeft, LogicalKeyboardKey.arrowDown),
      (LogicalKeyboardKey.altLeft, LogicalKeyboardKey.arrowDown),
      (LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.arrowDown),
      (LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.enter),
    ]) {
      testWidgets('${held.keyLabel} and ${key.keyLabel} stay in the field and '
          'open nothing', (tester) async {
        final route = await settings.open(tester);
        await settings.search(tester, 'theme');
        await tester.sendKeyDownEvent(held);
        await settings.press(tester, key);
        await tester.sendKeyUpEvent(held);
        await settings.settle(tester);
        expect(shownIn(route), SettingsHubRow.settings);
        expect(hasKeys(tester, settings.field), isTrue);
        await leave(tester);
      });
    }

    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      testWidgets('Tab from the field goes to the first row found, which '
          'shows it, and ${key.debugName} opens it', (tester) async {
        final route = await settings.open(tester);
        await settings.search(tester, 'theme');
        expect(ringed(tester), isNull);
        await settings.press(tester, LogicalKeyboardKey.tab);
        const first = SettingsHubRow.theme;
        expect(listed(), [first]);
        expect(ringed(tester), first);
        expect(shownIn(route), SettingsHubRow.settings);
        await settings.press(tester, key);
        expect(shownIn(route), first);
        expect(ringed(tester), first);
        await leave(tester);
      });
    }

    testWidgets('a page that will not go leaves the keys on the first row '
        'found, and Return asks again', (tester) async {
      final route = await settings.open(tester);
      var asked = 0;
      final release = guardPane(tester, () => asked++);
      await settings.search(tester, 'theme');
      const first = SettingsHubRow.theme;
      await settings.press(tester, LogicalKeyboardKey.enter);
      expect(asked, 1);
      expect(shownIn(route), SettingsHubRow.settings);
      expect(ringed(tester), first);
      await settings.press(tester, LogicalKeyboardKey.enter);
      expect(asked, 2);

      release();
      await settings.press(tester, LogicalKeyboardKey.enter);
      expect(shownIn(route), first);
      await leave(tester);
    });

    testWidgets('keeps the open page\'s row while the pane shows a match that '
        'the column has no word for', (tester) async {
      final route = await settings.open(tester);
      // A row's caption, which is no word of the column's.
      const words = 'editor width';
      await settings.search(tester, words);
      expect(titlesIn(tester), [l10n.editorSection]);
      expect(listed(), [SettingsHubRow.settings]);
      expect(find.text(l10n.noMatchesFound), findsNothing);
      await settings.search(tester, 'qqq');
      expect(listed(), isEmpty);

      await settings.search(tester, '');
      await settings.pick(tester, SettingsHubRow.language);
      await settings.search(tester, words);
      expect(listed(), isEmpty);
      // By a road from elsewhere: its rows come after the column is built.
      route.goTo(const SettingsPage(), SettingsHubRow.settings.pane!);
      await settings.settle(tester);
      expect(shownIn(route), SettingsHubRow.settings);
      expect(listed(), [SettingsHubRow.settings]);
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
      expect(hasKeys(tester, own), isTrue);
      await settings.press(tester, LogicalKeyboardKey.escape);
      expect(hasKeys(tester, own), isFalse);
      expect(route.isActive, isTrue);
      await settings.press(tester, LogicalKeyboardKey.escape);
      expect(route.isActive, isFalse);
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

  group('every row of a pane is found from another:', () {
    setUp(() {
      final auth = FakeAuthService(available: true);
      final gateway = FakePairingGateway();
      addTearDown(gateway.dispose);
      addTearDown(GetIt.I.reset);
      GetIt.I
        ..registerFactory<ShareBloc>(
          () => ShareBloc(
            service: () async =>
                FakeShareService(availability: const ShareNotPaired()),
            calendarChanges: const Stream.empty(),
          ),
        )
        ..registerFactory<SyncBloc>(() => SyncBloc(authService: auth))
        ..registerFactory<PairingBloc>(
          () => PairingBloc(authService: auth, gateway: gateway),
        );
    });

    for (final language in const ['en', 'de', 'ro']) {
      testWidgets('by its title in $language', (tester) async {
        DevOptions.instance.developerModeUnlocked = true;
        // Two rows of Appearance's are there for these alone.
        await tester.runAsync(() async {
          final stored = await SettingsService.getInstance();
          await stored.setCalendarDayRailStyle(DayRailStyle.line);
          await stored.setCalendarEventTint(true);
          await stored.setCalendarTintConflict(CalendarTintConflict.both);
        });
        await settings.open(
          tester,
          row: SettingsHubRow.language,
          locale: Locale(language),
        );
        final titles = <(SettingsHubRow, String)>[];
        for (final row in listed()) {
          // Off the kit, and read from databases of their own.
          if (row == SettingsHubRow.markdownSettings ||
              row == SettingsHubRow.databaseSettings) {
            continue;
          }
          await settings.pick(tester, row);
          final list = find.byType(SettingsSectionList);
          if (row == SettingsHubRow.language || row == SettingsHubRow.theme) {
            titles.addAll([
              for (final choice in tester.widgetList<FormRadioRow>(
                find.byType(FormRadioRow),
              ))
                (row, choice.label),
            ]);
          } else {
            titles.addAll([
              for (final section
                  in tester.widget<SettingsSectionList>(list).sections)
                for (final entry in section.entries) (row, entry.title),
            ]);
          }
        }
        expect(titles.length, greaterThan(70));
        // A page whose pane narrows nothing keeps no row by itself.
        await settings.pick(tester, SettingsHubRow.syncSettings);
        final lost = <(SettingsHubRow, String)>[];
        for (final (row, title) in titles) {
          if (row == SettingsHubRow.syncSettings) continue;
          await settings.search(tester, title);
          if (settings.rowOf(row).evaluate().isEmpty) lost.add((row, title));
        }
        await settings.search(tester, '');
        await settings.pick(tester, SettingsHubRow.language);
        for (final (row, title) in titles) {
          if (row != SettingsHubRow.syncSettings) continue;
          await settings.search(tester, title);
          if (settings.rowOf(row).evaluate().isEmpty) lost.add((row, title));
        }
        expect(lost, isEmpty);
        await leave(tester);
      });
    }
  });

  group('another', () {
    Text labelOf(WidgetTester tester, SettingsHubRow row) =>
        tester.widget<Text>(inColumn(settings.rowOf(row)));

    testWidgets('language of the app empties the search, relabels the column '
        'and leaves the page and its row', (tester) async {
      final de = AppLocalizationsDe();
      final route = await settings.open(tester, row: SettingsHubRow.language);
      await settings.search(tester, 'language');
      final page = tester.element(find.byType(LanguageSettingsPage));
      await tester.tap(id(SemanticsIds.settingsLanguage('de')));
      await settings.settle(tester);
      await settings.followSettings(tester);

      expect(route.isCurrent, isTrue);
      expect(shownIn(route), SettingsHubRow.language);
      expect(tester.element(find.byType(LanguageSettingsPage)), same(page));
      expect(tester.widget<EditableText>(settings.field).controller.text, '');
      expect(listed(), hasLength(10));
      for (final row in listed()) {
        final label = labelOf(tester, row);
        expect(label.data, row.title(de));
        expect(
          label.style!.fontWeight == ShellMetrics.sidebarSelectedLabelWeight,
          row == SettingsHubRow.language,
          reason: row.name,
        );
      }
      await leave(tester);
    });

    testWidgets('language or theme leaves a page where it was scrolled to, and '
        'a theme the words in the field as well', (tester) async {
      final route = await settings.open(tester);
      ScrollPosition rows() => tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(SettingsSectionList),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      rows().jumpTo(120);
      settings.appSettings.add(const ChangeLocale('ro'));
      await settings.settle(tester);
      await settings.followSettings(tester);
      expect(rows().pixels, 120);

      await settings.search(tester, 'general');
      settings.appSettings.add(const ChangeThemeMode(ThemeMode.dark));
      await settings.settle(tester);
      await settings.followSettings(tester);
      expect(
        Theme.of(tester.element(settings.field)).brightness,
        Brightness.dark,
      );
      expect(rows().pixels, 120);
      expect(
        tester.widget<EditableText>(settings.field).controller.text,
        'general',
      );
      expect(listed(), contains(SettingsHubRow.settings));
      expect(shownIn(route), SettingsHubRow.settings);
      expect(route.isCurrent, isTrue);
      await leave(tester);
    });
  });

  testWidgets('a pane that is none of them is General, with its row selected', (
    tester,
  ) async {
    await settings.shell.pump(tester, builder: settings.builder());
    final nowhere = NavDestination.settingsPane('nowhere');
    final route = SettingsPanelRoute.at(const Text('nowhere'), nowhere);
    unawaited(route.open(settings.shell.navigator));
    await settings.settle(tester);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(shownIn(route), SettingsHubRow.settings);

    await settings.pick(tester, SettingsHubRow.theme);
    expect(route.goTo(const Text('nowhere'), nowhere), isTrue);
    await settings.settle(tester);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('nowhere'), findsNothing);
    expect(shownIn(route), SettingsHubRow.settings);
    await leave(tester);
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
