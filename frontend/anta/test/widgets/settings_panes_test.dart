import 'dart:async';
import 'dart:ui' show PointerDeviceKind, SemanticsAction;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/dev_options.dart';
import 'package:anta/models/fasting_appearance.dart';
import 'package:anta/models/settings_catalogue.dart';
import 'package:anta/pages/developer_options_page.dart';
import 'package:anta/pages/markdown_settings_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/developer_unlock.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/about_anta.dart';
import 'package:anta/widgets/calendar_appearance_preview.dart';
import 'package:anta/widgets/fasting_schedule_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/settings_search_field.dart';
import 'package:anta/widgets/settings_section_list.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/guide_guidelines.dart';
import 'support/layout_errors.dart';
import 'support/pane_guidelines.dart';
import 'support/settings_panes_harness.dart';

/// The pages of the Mac's Settings in their pane (`docs/macos-settings-spec.md`
/// §5, §7): what each leaves out there, what it does, and that it fits.
void main() {
  final l10n = AppLocalizationsEn();
  final settings = SettingsPanesHarness()..register();

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  final shownIn = SettingsPanesHarness.shownIn;
  Finder id(String identifier) => find.bySemanticsIdentifier(identifier);
  final rows = find.descendant(
    of: find.byType(SettingsSectionList),
    matching: find.byType(Scrollable),
  );

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settings.settle(tester);
  }

  /// Every title of the page, which builds its sections as they scroll in.
  Future<Set<String>> titles(WidgetTester tester) async {
    final found = <String>{};
    final list = tester.state<ScrollableState>(rows.first).position;
    for (var i = 0; i < 40; i++) {
      found.addAll([
        for (final card in tester.widgetList<SettingsSectionCard>(
          find.byType(SettingsSectionCard),
        ))
          for (final entry in card.section.entries) entry.title,
      ]);
      if (list.extentAfter == 0) break;
      list.jumpTo((list.pixels + 300).clamp(0, list.maxScrollExtent));
      await tester.pump();
    }
    list.jumpTo(0);
    await tester.pump();
    return found;
  }

  group('at 700 × 480 fits whole, from its first row to its last:', () {
    for (final row in const [
      SettingsHubRow.settings,
      SettingsHubRow.language,
      SettingsHubRow.theme,
      SettingsHubRow.calendarSettings,
      SettingsHubRow.calendarAppearance,
      SettingsHubRow.fastingSettings,
      SettingsHubRow.developerOptions,
    ]) {
      for (final language in const ['de', 'ro']) {
        for (final zoom in const [1.0, 2.0]) {
          testWidgets('${row.name} in $language at zoom $zoom', (tester) async {
            DevOptions.instance.developerModeUnlocked = true;
            final errors = await layoutErrorsDuring(() async {
              final route = await settings.open(
                tester,
                row: row,
                surface: const Size(700, 480),
                locale: Locale(language),
                textScale: zoom,
              );
              expect(shownIn(route), row);
              final list = find
                  .descendant(
                    of: id(SemanticsIds.settingsPanel),
                    matching: find.byType(Scrollable),
                  )
                  .evaluate()
                  .map((element) => (element as StatefulElement).state)
                  .cast<ScrollableState>()
                  .where(
                    (state) =>
                        state.axisDirection == AxisDirection.down &&
                        state.context.size!.width > 300,
                  )
                  .first
                  .position;
              // The end of a lazy list is known once it is reached.
              for (var i = 0; i < 80 && list.extentAfter > 0; i++) {
                list.jumpTo((list.pixels + 200).clamp(0, list.maxScrollExtent));
                await tester.pump();
              }
              expect(list.extentAfter, 0);
              for (final other in SettingsHubRow.values) {
                final label = find.descendant(
                  of: settings.rowOf(other),
                  matching: find.byType(Text),
                );
                if (label.evaluate().isEmpty) continue;
                final words = tester.renderObject<RenderParagraph>(
                  find.descendant(of: label, matching: find.byType(RichText)),
                );
                expect(words.didExceedMaxLines, isFalse, reason: other.name);
                expect(words.maxLines, isNull, reason: other.name);
                // Each word stands in one piece, a part before a hyphen too.
                final text = words.text.toPlainText();
                for (final word in RegExp(r'[^\s-]+').allMatches(text)) {
                  final boxes = words.getBoxesForSelection(
                    TextSelection(
                      baseOffset: word.start,
                      extentOffset: word.end,
                    ),
                  );
                  expect(
                    {for (final box in boxes) box.top},
                    hasLength(1),
                    reason: '${other.name}: "${word[0]}" is broken',
                  );
                }
              }
            });
            expect([
              for (final error in errors) error.exceptionAsString(),
            ], isEmpty);
            await leave(tester);
          });
        }
      }
    }
  });

  testWidgets('General leaves out the five rows of a motor, a swipe and a '
      'keyboard on the screen, and no other', (tester) async {
    await settings.open(tester, row: SettingsHubRow.settings);
    final shown = await titles(tester);
    for (final absent in [
      l10n.folderSwipeGesture,
      l10n.noteSwipeGesture,
      l10n.scrollCursorOnKeyboard,
      l10n.hapticFeedback,
      l10n.previewWhenKeyboardHidden,
    ]) {
      expect(shown, isNot(contains(absent)));
    }
    expect(
      shown,
      containsAll([
        l10n.restoreLocation,
        l10n.confirmDelete,
        l10n.showPreviewScrollbar,
        l10n.showLineNumbers,
      ]),
    );
    await leave(tester);
  });

  testWidgets('Calendar settings leave out the four rows that the column or '
      'the sidebar has, and keep the way to the other two', (tester) async {
    final route = await settings.open(
      tester,
      row: SettingsHubRow.calendarSettings,
    );
    final shown = await titles(tester);
    for (final absent in [
      l10n.calendarAppearanceSection,
      l10n.calendarCategories,
      l10n.fastingSettingsTitle,
      l10n.alertSettingsTitle,
    ]) {
      expect(shown, isNot(contains(absent)));
    }
    expect(shown, contains(l10n.calendarSettingsReportTitle));
    await tester.scrollUntilVisible(
      find.text(l10n.calendarSettingsReportTitle),
      200,
      scrollable: rows.first,
    );
    await tester.tap(find.text(l10n.calendarSettingsReportTitle));
    await settings.settle(tester);
    expect(SettingsPanesHarness.depthOf(route), 2);
    expect(shownIn(route), SettingsHubRow.calendarSettings);
    await leave(tester);
  });

  testWidgets('a language and a theme are had at the click, with the panel '
      'open and no question', (tester) async {
    final route = await settings.open(tester, row: SettingsHubRow.language);
    bool isChosen(String identifier) => tester
        .widget<FormRadioRow>(
          find.descendant(
            of: id(identifier),
            matching: find.byType(FormRadioRow),
          ),
        )
        .selected;
    expect(
      [
        for (final row in tester.widgetList<FormRadioRow>(
          find.byType(FormRadioRow),
        ))
          row.label,
      ],
      [l10n.systemDefault, 'English', 'Deutsch', 'Română'],
      reason: 'each in itself, whatever the app speaks',
    );
    expect(isChosen(SemanticsIds.settingsLanguage(null)), isTrue);
    await tester.tap(id(SemanticsIds.settingsLanguage('de')));
    await settings.settle(tester);
    expect(settings.appSettings.state.localeCode, 'de');
    expect(isChosen(SemanticsIds.settingsLanguage('de')), isTrue);
    expect(isChosen(SemanticsIds.settingsLanguage(null)), isFalse);

    await settings.pick(tester, SettingsHubRow.theme);
    expect(find.byType(FormRadioRow), findsNWidgets(3));
    await tester.tap(id(SemanticsIds.settingsTheme('dark')));
    await settings.settle(tester);
    expect(settings.appSettings.state.themeMode, ThemeMode.dark);
    expect(isChosen(SemanticsIds.settingsTheme('dark')), isTrue);
    expect(find.byType(Dialog), findsNothing);
    expect(shownIn(route), SettingsHubRow.theme);
    await leave(tester);
  });

  testWidgets('Appearance scrolls its preview away with the rows, and the '
      'preview\'s text stops growing where a bar\'s does', (tester) async {
    await settings.open(
      tester,
      row: SettingsHubRow.calendarAppearance,
      surface: const Size(700, 480),
      textScale: 2,
    );
    final preview = find.byType(CalendarAppearancePreview);
    final top = tester.getTopLeft(preview).dy;
    expect(
      MediaQuery.textScalerOf(tester.element(preview)).scale(10),
      10 * ShellMetrics.toolbarMaxTextScale,
    );
    await tester.drag(preview, const Offset(0, -120));
    await tester.pump();
    expect(tester.getTopLeft(preview).dy, lessThan(top - 60));

    await settings.search(tester, 'qqq');
    expect(preview, findsOneWidget, reason: 'no row has it: all are there');
    await leave(tester);
  });

  testWidgets('Appearance leaves its preview out while a search narrows it, '
      'and the row found is in sight at 700 × 480', (tester) async {
    await settings.open(
      tester,
      row: SettingsHubRow.calendarAppearance,
      surface: const Size(700, 480),
    );
    final preview = find.byType(CalendarAppearancePreview);
    for (final title in [
      l10n.calendarAccentColor,
      l10n.calendarShowRecurrenceLabels,
    ]) {
      await settings.search(tester, title);
      expect(preview, findsNothing);
      expect(
        find.text(title, findRichText: true).hitTestable(),
        findsWidgets,
        reason: title,
      );
    }
    await settings.search(tester, '');
    expect(preview, findsOneWidget);
    await leave(tester);
  });

  testWidgets('a sheet of a row stands in the app\'s window at 700 × 480, and '
      'Esc closes it and not the panel', (tester) async {
    const window = Size(700, 480);
    await tester.runAsync(
      () async => (await SettingsService.getInstance()).setFastingTraditions({
        FastingTradition.orthodox,
      }),
    );
    final route = await settings.open(
      tester,
      row: SettingsHubRow.fastingSettings,
      surface: window,
    );
    final practice = id(SemanticsIds.calendarFastingScheduleOpen);
    await tester.scrollUntilVisible(practice, 150, scrollable: rows.first);
    await tester.ensureVisible(practice);
    await settings.settle(tester);
    await tester.tap(practice);
    await settings.settle(tester);
    final sheet = find.byType(FastingScheduleSheet);
    expect(sheet, findsOneWidget);
    expect(
      (Offset.zero & window).expandToInclude(tester.getRect(sheet)),
      Offset.zero & window,
    );
    await settings.press(tester, LogicalKeyboardKey.escape);
    expect(sheet, findsNothing);
    expect(route.isActive, isTrue);
    expect(shownIn(route), SettingsHubRow.fastingSettings);
    await leave(tester);
  });

  group('the developer options', () {
    Finder reset() => id(SemanticsIds.developerOptionsReset);
    Finder lock() => id(SemanticsIds.developerOptionsLock);

    Future<void> open(
      WidgetTester tester, {
      Size surface = const Size(1280, 800),
      Locale locale = const Locale('en'),
      double textScale = 1,
    }) async {
      DevOptions.instance.developerModeUnlocked = true;
      await settings.open(
        tester,
        row: SettingsHubRow.developerOptions,
        surface: surface,
        locale: locale,
        textScale: textScale,
      );
    }

    Future<void> toEnd(WidgetTester tester) async {
      final list = tester.state<ScrollableState>(rows.first).position;
      for (var i = 0; i < 80 && list.extentAfter > 0; i++) {
        list.jumpTo((list.pixels + 300).clamp(0, list.maxScrollExtent));
        await tester.pump();
      }
    }

    testWidgets('end in two text buttons in the color of errors, one beside '
        'the other', (tester) async {
      await open(tester);
      await toEnd(tester);
      final button = find.byWidgetPredicate((widget) => widget is TextButton);
      for (final of in [reset(), lock()]) {
        final drawn = find.descendant(of: of, matching: button);
        expect(drawn, findsOneWidget);
        final context = tester.element(drawn);
        final style = tester.widget<TextButton>(drawn).style!;
        expect(
          style.foregroundColor!.resolve({}),
          Theme.of(context).colorScheme.error,
        );
        expect(style.backgroundColor?.resolve({}), isNull);
      }
      final (first, second) = (tester.getRect(reset()), tester.getRect(lock()));
      expect(first.center.dy, second.center.dy);
      expect(first.right, lessThan(second.left));
      await leave(tester);
    });

    for (final language in const ['de', 'ro']) {
      testWidgets('keep both buttons off every edge at 2.0 in the smallest '
          'window, $language', (tester) async {
        await open(
          tester,
          surface: const Size(700, 480),
          locale: Locale(language),
          textScale: 2,
        );
        await toEnd(tester);
        final pane = tester.getRect(rows.first);
        for (final of in [reset(), lock()]) {
          final text = find.descendant(of: of, matching: find.byType(RichText));
          final button = tester.getRect(
            find.descendant(
              of: of,
              matching: find.byWidgetPredicate(
                (widget) => widget is ButtonStyleButton,
              ),
            ),
          );
          expect(button.left, greaterThanOrEqualTo(pane.left + 16));
          expect(button.right, lessThanOrEqualTo(pane.right - 16));
          for (var i = 0; i < text.evaluate().length; i++) {
            final words = tester.getRect(text.at(i));
            expect(words.left - button.left, greaterThanOrEqualTo(4));
            expect(button.right - words.right, greaterThanOrEqualTo(4));
          }
        }
        await leave(tester);
      });
    }

    testWidgets('begin with the warning 12 under the search field', (
      tester,
    ) async {
      await open(tester);
      final banner = find
          .ancestor(
            of: find.text(l10n.developerOptionsWarning),
            matching: find.byType(Container),
          )
          .first;
      final field = find.descendant(
        of: find.byType(DeveloperOptionsPage),
        matching: find.byType(SettingsSearchField),
      );
      expect(tester.getRect(banner).top - tester.getRect(field).bottom, 12);
      await leave(tester);
    });
  });

  group('the label and the contrast guideline are met by', () {
    for (final (language, zoom) in const [('en', 1.0), ('de', 2.0)]) {
      for (final row in const [
        SettingsHubRow.settings,
        SettingsHubRow.language,
        SettingsHubRow.theme,
        SettingsHubRow.calendarSettings,
        SettingsHubRow.calendarAppearance,
        SettingsHubRow.fastingSettings,
        SettingsHubRow.alertSettings,
        SettingsHubRow.developerOptions,
      ]) {
        testWidgets('${row.name} in $language at zoom $zoom', (tester) async {
          final semantics = tester.ensureSemantics();
          DevOptions.instance.developerModeUnlocked = true;
          final route = await settings.open(
            tester,
            row: row,
            locale: Locale(language),
            textScale: zoom,
          );
          expect(shownIn(route), row);
          final pane = find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          );
          await expectPaneGuidelines(
            tester,
            find.byElementPredicate(
              (element) =>
                  pane.evaluate().contains(element) &&
                  element.size!.width > 300,
            ).first,
          );
          await leave(tester);
          semantics.dispose();
        });
      }
    }
  });

  group('About', () {
    final icon = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(Image),
    );

    Future<void> openAbout(WidgetTester tester) async {
      unawaited(showAboutAnta(AppNavigator.navigatorKey.currentContext!));
      await settings.settle(tester);
      expect(find.byType(Dialog), findsOneWidget);
    }

    Future<void> click(WidgetTester tester, int times) async {
      for (var i = 0; i < times; i++) {
        await tester.tap(icon, kind: PointerDeviceKind.mouse);
        await settings.settle(tester);
      }
    }

    testWidgets('five clicks on the icon unlock the developer options: the '
        'dialog closes, the message is said and the row is there', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await settings.open(tester);
      await settings.press(tester, LogicalKeyboardKey.escape);
      await openAbout(tester);
      final node = tester.getSemantics(icon).getSemanticsData();
      expect(node.label, l10n.appTitle);
      expect(node.flagsCollection.isImage, isTrue);
      expect(node.hasAction(SemanticsAction.tap), isFalse, reason: 'unsaid');

      await click(tester, DeveloperUnlock.presses - 1);
      expect(DevOptions.instance.developerModeUnlocked, isFalse);
      expect(find.byType(Dialog), findsOneWidget);
      await click(tester, 1);
      expect(DevOptions.instance.developerModeUnlocked, isTrue);
      expect(find.byType(Dialog), findsNothing);
      expect(find.text(l10n.developerModeUnlocked), findsOneWidget);

      await settings.openOver(tester);
      expect(settings.rowOf(SettingsHubRow.developerOptions), findsOneWidget);
      await leave(tester);
      semantics.dispose();
    });

    for (final (language, zoom) in const [
      ('en', 1.0),
      ('de', 2.0),
      ('ro', 2.0),
    ]) {
      testWidgets('is whole in the smallest window, with its air round it, '
          'labels and contrast, $language at zoom $zoom', (tester) async {
        final semantics = tester.ensureSemantics();
        final errors = await layoutErrorsDuring(() async {
          await settings.open(
            tester,
            surface: const Size(700, 480),
            locale: Locale(language),
            textScale: zoom,
          );
          await settings.press(tester, LogicalKeyboardKey.escape);
          await openAbout(tester);
        });
        expect([for (final error in errors) '$error'], isEmpty);
        final box = tester.getRect(
          find
              .descendant(
                of: find.byType(Dialog),
                matching: find.byType(Material),
              )
              .first,
        );
        final text = find.text(
          lookupAppLocalizations(Locale(language)).aboutDescription,
        );
        final words = tester.getRect(text);
        final air = zoom == 1 ? 24 : 20;
        expect(tester.getRect(icon).top - box.top, air);
        expect(words.left - box.left, greaterThanOrEqualTo(air));
        expect(box.right - words.right, greaterThanOrEqualTo(air));
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: text, matching: find.byType(RichText)),
        );
        expect(
          paragraph.size.height,
          paragraph.getMaxIntrinsicHeight(paragraph.size.width),
          reason: 'every line of it has its room',
        );
        for (final guideline in [
          labeledTapTargetGuideline,
          const GuideTextContrastGuideline(),
        ]) {
          await expectLater(tester, meetsGuideline(guideline));
        }
        await leave(tester);
        semantics.dispose();
      });
    }

    testWidgets('clicks with a pause between them count from one, and five '
        'more change nothing once it is unlocked', (tester) async {
      await settings.open(tester);
      await settings.press(tester, LogicalKeyboardKey.escape);
      await openAbout(tester);
      await click(tester, DeveloperUnlock.presses - 1);
      await tester.runAsync(
        () => Future<void>.delayed(
          DeveloperUnlock.pause + const Duration(milliseconds: 100),
        ),
      );
      await click(tester, 1);
      expect(DevOptions.instance.developerModeUnlocked, isFalse);

      DevOptions.instance.developerModeUnlocked = true;
      await click(tester, DeveloperUnlock.presses);
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text(l10n.developerModeUnlocked), findsNothing);
      expect(AppNavigator.isSettingsOpen, isFalse);
      await leave(tester);
    });
  });

  group('every row of the Editor is found from another page:', () {
    late MarkdownBarBloc bars;

    setUp(() async {
      MarkdownBarService.reset();
      bars = MarkdownBarBloc(barService: await MarkdownBarService.getInstance())
        ..add(const LoadMarkdownBar());
      await bars.stream.firstWhere((state) => state is MarkdownBarLoaded);
    });
    tearDown(() => bars.close());

    for (final language in const ['en', 'de', 'ro']) {
      testWidgets('by its title in $language', (tester) async {
        final provide = settings.builder();
        await settings.shell.pump(
          tester,
          locale: Locale(language),
          builder: (context, child) =>
              BlocProvider.value(value: bars, child: provide(context, child)),
        );
        await settings.openOver(tester, row: SettingsHubRow.markdownSettings);
        // Off the kit: a section is a line that folds, and a row a tile that is
        // none of the user's own cards.
        final page = find.byType(MarkdownSettingsPage);
        Iterable<Element> rowsOfPage() => [
          ...find
              .ancestor(
                of: find.descendant(
                  of: page,
                  matching: find.byIcon(Icons.expand_more),
                ),
                matching: find.byType(InkWell),
              )
              .evaluate(),
          for (final tile
              in find
                  .descendant(of: page, matching: find.byType(ListTile))
                  .evaluate())
            if (tile.findAncestorWidgetOfExactType<Card>() == null) tile,
        ];
        final found = <String>{};
        final list = tester
            .state<ScrollableState>(
              find
                  .descendant(of: page, matching: find.byType(Scrollable))
                  .first,
            )
            .position;
        while (true) {
          for (final row in rowsOfPage()) {
            final title = find
                .descendant(
                  of: find.byElementPredicate((element) => element == row),
                  matching: find.byType(Text),
                )
                .first;
            final text = tester.widget<Text>(title);
            found.add(text.data ?? text.textSpan!.toPlainText());
          }
          if (list.extentAfter == 0) break;
          list.jumpTo((list.pixels + 200).clamp(0, list.maxScrollExtent));
          await tester.pump();
        }
        // Eight sections, and the ten rows of five of them.
        expect(found, hasLength(18), reason: '$found');

        await settings.pick(tester, SettingsHubRow.language);
        final lost = <String>[];
        for (final title in found) {
          await settings.search(tester, title);
          if (settings
              .rowOf(SettingsHubRow.markdownSettings)
              .evaluate()
              .isEmpty) {
            lost.add(title);
          }
        }
        expect(lost, isEmpty);
        await leave(tester);
      });
    }
  });
}
