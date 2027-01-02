import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/pages/settings_page.dart';
import 'package:anta/pages/shortcut_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/widgets/markdown_bar.dart';

import 'support/editor_settings_harness.dart';
import 'support/layout_errors.dart';
import 'support/shell_harness.dart';

/// The page of one shortcut in the Mac's Settings: what leaving it asks (G3,
/// G23 of `docs/macos-settings.md`), its Save, and the formatting buttons over
/// *Before* (G26).
void main() {
  final l10n = AppLocalizationsEn();
  final editor = EditorSettingsHarness()..register();

  Finder id(String identifier) => find.bySemanticsIdentifier(identifier);
  Finder fieldNamed(String label) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  );
  final label = fieldNamed(l10n.label);
  final before = fieldNamed(l10n.markdownStart);
  final after = fieldNamed(l10n.markdownEnd);
  final bar = find.descendant(
    of: find.byType(ShortcutEditorPage),
    matching: find.byType(MarkdownBar),
  );
  Finder bold() => id(SemanticsIds.markdownBarShortcut('default_bold'));
  final save = find.descendant(
    of: find.byType(ShortcutEditorPage),
    matching: find.widgetWithText(TextButton, l10n.save),
  );

  String textOf(WidgetTester tester, Finder field) =>
      tester.widget<TextField>(field).controller!.text;
  bool hasKeys(WidgetTester tester, Finder field) =>
      tester.widget<TextField>(field).focusNode!.hasFocus;
  bool isOn(WidgetTester tester) => !tester
      .widget<IgnorePointer>(
        find.ancestor(of: bar, matching: find.byType(IgnorePointer)).first,
      )
      .ignoring;

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await editor.settle(tester, rounds: 3);
  }

  /// Scrolls [of] to the middle of the page, where a field that takes the keys
  /// has no need to scroll itself into view.
  Future<void> center(WidgetTester tester, Finder of) async {
    await Scrollable.ensureVisible(tester.element(of), alignment: 0.5);
    await editor.settle(tester, rounds: 3);
  }

  /// Puts the keys in [field] with the caret after all its text.
  Future<void> enter(WidgetTester tester, Finder field) async {
    await center(tester, field);
    await tester.tap(field);
    await editor.settle(tester, rounds: 3);
    final controller = tester.widget<TextField>(field).controller!;
    controller.selection = TextSelection.collapsed(
      offset: controller.text.length,
    );
    await tester.pump();
  }

  Future<void> commandReturn(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await editor.settle(tester);
  }

  group('leaving a shortcut that is not saved,', () {
    final answers = <bool>[];

    setUp(() {
      answers.clear();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel(MacWindow.channelName);
      messenger.setMockMethodCallHandler(channel, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    });

    /// Each way, and whether the panel closes by it.
    final ways = <String, (bool, Future<void> Function(WidgetTester))>{
      '✕': (true, (tester) => tester.tap(find.byTooltip(l10n.close))),
      'Esc': (
        true,
        (tester) async {
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        },
      ),
      'a click outside': (
        true,
        (tester) => tester.tapAt(const Offset(99, 700)),
      ),
      'another row': (
        false,
        (tester) => tester.tap(id(SemanticsIds.settingsHubRow('settings'))),
      ),
      'its own row': (
        false,
        (tester) =>
            tester.tap(id(SemanticsIds.settingsHubRow('markdownSettings'))),
      ),
      'the way back': (
        false,
        (tester) => tester.tap(id(SemanticsIds.settingsPaneBack)),
      ),
      '⌘[': (false, (tester) async => unawaited(AppNavigator.goBack())),
      '⌘Q': (
        false,
        (tester) async =>
            unawaited(QuitGuard.instance.mayQuit().then(answers.add)),
      ),
      'a road from elsewhere': (
        false,
        (tester) async => unawaited(
          editor.shell.open(
            const NavDestination(NavDestinationKind.settings),
            page: const SettingsPage(),
          ),
        ),
      ),
    };

    for (final MapEntry(key: name, value: (closes, go)) in ways.entries) {
      testWidgets('$name asks once: no keeps the panel, the page and the '
          'draft, yes lets them go', (tester) async {
        await editor.pump(tester);
        final route = await editor.openShortcut(tester);
        await tester.enterText(label, 'Reps');
        await editor.settle(tester, rounds: 3);

        await go(tester);
        await editor.settle(tester);
        expect(id(SemanticsIds.unsavedDialog), findsOneWidget);
        await tester.tap(id(SemanticsIds.unsavedKeepEditing));
        await editor.settle(tester);
        expect(id(SemanticsIds.unsavedDialog), findsNothing, reason: 'once');
        expect(editor.panel, findsOneWidget);
        expect(EditorSettingsHarness.depthOf(route), 2);
        expect(textOf(tester, label), 'Reps');
        if (name == '⌘Q') expect(answers, [false]);

        await go(tester);
        await editor.settle(tester);
        await tester.tap(id(SemanticsIds.unsavedDiscard));
        await editor.settle(tester);
        expect(id(SemanticsIds.unsavedDialog), findsNothing, reason: 'once');
        expect(find.byType(ShortcutEditorPage), findsNothing);
        expect(editor.panel, closes ? findsNothing : findsOneWidget);
        if (name == '⌘Q') expect(answers, [false, true]);
        expect(editor.saved, isEmpty);
        expect(tester.takeException(), isNull);
        await leave(tester);
      });

      testWidgets('$name asks nothing while nothing differs', (tester) async {
        await editor.pump(tester);
        await editor.openShortcut(tester);
        await tester.enterText(label, 'Reps');
        await tester.enterText(label, EditorSettingsHarness.mine.label);
        await editor.settle(tester, rounds: 3);

        await go(tester);
        await editor.settle(tester);
        expect(id(SemanticsIds.unsavedDialog), findsNothing);
        if (name == '⌘Q') {
          expect(answers, [true]);
        } else {
          expect(find.byType(ShortcutEditorPage), findsNothing);
        }
        await leave(tester);
      });
    }

    /// Each kind of field the page has, a typed one and the others.
    final edits = <String, Future<void> Function(WidgetTester)>{
      'Before': (tester) => tester.enterText(before, '> '),
      'After': (tester) => tester.enterText(after, '!'),
      'the insert type': (tester) async {
        await tester.tap(find.text(l10n.wrapSelectedText));
        await editor.settle(tester);
        await tester.tap(find.text(l10n.insertCurrentDate).last);
      },
      'a counter': (tester) async {
        await tester.tap(find.byType(Switch));
        await editor.settle(tester, rounds: 3);
        await tester.ensureVisible(find.text(l10n.addCounterBinding));
        await tester.tap(find.text(l10n.addCounterBinding));
      },
    };
    for (final MapEntry(key: name, value: edit) in edits.entries) {
      testWidgets('$name alone is enough to ask', (tester) async {
        await editor.pump(tester);
        await editor.openShortcut(tester);
        await edit(tester);
        await editor.settle(tester);
        await tester.tap(find.byTooltip(l10n.close));
        await editor.settle(tester);
        expect(id(SemanticsIds.unsavedDialog), findsOneWidget);
        await tester.tap(id(SemanticsIds.unsavedDiscard));
        await editor.settle(tester);
        expect(editor.panel, findsNothing);
        await leave(tester);
      });
    }

    testWidgets('as a page over the window, back asks as well', (tester) async {
      await editor.pump(tester);
      unawaited(
        editor.shell.navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => ShortcutEditorPage(onSave: editor.saved.add),
          ),
        ),
      );
      await editor.settle(tester);
      await tester.enterText(label, 'Reps');
      await tester.pump();
      unawaited(editor.shell.navigator.maybePop());
      await editor.settle(tester);
      expect(id(SemanticsIds.unsavedDialog), findsOneWidget);
      await tester.tap(id(SemanticsIds.unsavedDiscard));
      await editor.settle(tester);
      expect(find.byType(ShortcutEditorPage), findsNothing);
      await leave(tester);
    });

    testWidgets('on the phone it goes unasked, as it did', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        editor.provide(
          MaterialApp(
            navigatorKey: navigator,
            navigatorObservers: [AppNavigator.routeObserver],
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light(),
            home: const StubPage('below'),
          ),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => ShortcutEditorPage(onSave: editor.saved.add),
          ),
        ),
      );
      await editor.settle(tester);
      await tester.enterText(label, 'Reps');
      await editor.settle(tester, rounds: 3);
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(bar, findsNothing);
      await tester.tap(id(SemanticsIds.navBack));
      await editor.settle(tester);
      expect(id(SemanticsIds.unsavedDialog), findsNothing);
      expect(find.byType(ShortcutEditorPage), findsNothing);
      await leave(tester);
    });
  });

  group('Save', () {
    testWidgets('stands at the end of the header, 28 high, with nothing '
        'floating', (tester) async {
      await editor.pump(tester);
      await editor.openShortcut(tester);
      expect(find.byType(FloatingActionButton), findsNothing);
      final button = tester.getRect(save);
      expect(button.height, ShellMetrics.toolbarButtonSize);
      expect(
        tester.getRect(editor.panel).right - button.right,
        ShellMetrics.paneHeaderEnd,
      );
      final words = tester.widget<TextButton>(save).style!;
      expect(words.textStyle!.resolve({})!.fontSize, 13);
      expect(words.textStyle!.resolve({})!.fontWeight, FontWeight.w600);
      await leave(tester);
    });

    for (final (name, press) in <(String, Future<void> Function(WidgetTester))>[
      ('a click', (tester) => tester.tap(save)),
      ('⌘↩ with the keys in a field', commandReturn),
      (
        '⌘↩ with the keys in none',
        (tester) async {
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pump();
          await commandReturn(tester);
        },
      ),
    ]) {
      testWidgets('by $name keeps the shortcut and leaves unasked', (
        tester,
      ) async {
        await editor.pump(tester);
        final route = await editor.openShortcut(tester);
        await tester.enterText(label, 'Reps');
        await tester.pump();
        await press(tester);
        await editor.settle(tester);
        expect(id(SemanticsIds.unsavedDialog), findsNothing);
        expect(editor.saved, [
          EditorSettingsHarness.mine.copyWith(label: 'Reps'),
        ]);
        expect(EditorSettingsHarness.depthOf(route), 1);
        expect(editor.panel, findsOneWidget);
        await leave(tester);
      });
    }

    testWidgets('⌘↩ over its own question does not save', (tester) async {
      await editor.pump(tester);
      await editor.openShortcut(tester);
      await tester.enterText(label, 'Reps');
      await tester.tap(find.byTooltip(l10n.close));
      await editor.settle(tester);
      await commandReturn(tester);
      expect(editor.saved, isEmpty);
      expect(find.byType(ShortcutEditorPage), findsOneWidget);
      await leave(tester);
    });

    testWidgets('without a label stays, and says so', (tester) async {
      await editor.pump(tester);
      await editor.openShortcut(tester, shortcut: null);
      await tester.tap(save);
      await editor.settle(tester, rounds: 3);
      expect(find.text(l10n.labelCannotBeEmpty), findsOneWidget);
      expect(editor.saved, isEmpty);
      await editor.settle(tester, rounds: 90);
      await leave(tester);
    });
  });

  group('the formatting buttons', () {
    testWidgets('stand over Before and move nothing as a field takes the keys '
        'and gives them up', (tester) async {
      await editor.pump(tester);
      await editor.openShortcut(tester);
      await center(tester, before);
      expect(isOn(tester), isFalse);
      final there = tester.getRect(bar);
      final field = tester.getRect(before);
      expect(there.bottom, lessThan(field.top));
      expect(field.top - there.bottom, lessThan(12));

      await tester.tap(before);
      await editor.settle(tester, rounds: 3);
      expect(isOn(tester), isTrue);
      expect(tester.getRect(bar), there);
      await tester.tap(after);
      await editor.settle(tester, rounds: 3);
      expect(isOn(tester), isTrue);
      FocusManager.instance.primaryFocus!.unfocus();
      await editor.settle(tester, rounds: 3);
      expect(isOn(tester), isFalse);
      expect(tester.getRect(bar), there);
      expect(tester.getRect(before), field);
      await leave(tester);
    });

    testWidgets('do nothing while another field has the keys, or none', (
      tester,
    ) async {
      await editor.pump(tester);
      await editor.openShortcut(tester);
      await enter(tester, before);
      await tester.ensureVisible(label);
      await editor.settle(tester, rounds: 3);
      await tester.tap(label);
      await editor.settle(tester, rounds: 3);
      expect(isOn(tester), isFalse);
      await center(tester, bar);
      await tester.tap(bold(), warnIfMissed: false);
      await editor.settle(tester, rounds: 3);
      expect(textOf(tester, before), '- ');
      expect(textOf(tester, after), ' reps');
      await leave(tester);
    });

    for (final (name, field, text) in [
      ('Before', before, '- ****'),
      ('After', after, ' reps****'),
    ]) {
      testWidgets('act on $name while it has the keys, and leave them there', (
        tester,
      ) async {
        await editor.pump(tester);
        await editor.openShortcut(tester);
        await enter(tester, field);
        await tester.tap(bold());
        await editor.settle(tester, rounds: 3);
        expect(textOf(tester, field), text);
        expect(hasKeys(tester, field), isTrue);
        expect(isOn(tester), isTrue);
        await leave(tester);
      });
    }

    testWidgets('a heading is chosen from the button\'s menu, which they stay '
        'on for', (tester) async {
      await editor.pump(tester);
      await editor.openShortcut(tester);
      await enter(tester, before);
      await tester.tap(id(SemanticsIds.markdownBarShortcut('default_header')));
      await editor.settle(tester);
      expect(id(SemanticsIds.editorHeadingLevel(2)), findsOneWidget);
      expect(isOn(tester), isTrue);
      await tester.tap(id(SemanticsIds.editorHeadingLevel(2)));
      await editor.settle(tester);
      expect(textOf(tester, before), contains('## '));
      expect(hasKeys(tester, before), isTrue);
      await leave(tester);
    });

    testWidgets('a keyboard alone reaches them from Before, and Space gives '
        'the keys back', (tester) async {
      await editor.pump(tester);
      await editor.openShortcut(tester);
      await enter(tester, before);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await editor.settle(tester, rounds: 3);
      expect(hasKeys(tester, before), isFalse);
      expect(isOn(tester), isTrue);
      final onButton = FocusManager.instance.primaryFocus!.context!;
      expect(
        find.ancestor(
          of: find.byElementPredicate((element) => element == onButton),
          matching: bar,
        ),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await editor.settle(tester);
      expect(hasKeys(tester, before), isTrue);
      expect(textOf(tester, before), isNot('- '));
      await leave(tester);
    });

    testWidgets('are passed by Tab while they are off', (tester) async {
      await editor.pump(tester);
      await editor.openShortcut(tester);
      await enter(tester, before);
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      for (var i = 0; i < 12 && !hasKeys(tester, before); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          bar
              .evaluate()
              .single
              .findAncestorWidgetOfExactType<ExcludeFocus>()!
              .excluding,
          !hasKeys(tester, before),
        );
      }
      expect(hasKeys(tester, before), isTrue);
      await leave(tester);
    });
  });

  group('at 700 × 480 fits whole with every option open:', () {
    for (final language in const ['de', 'ro']) {
      for (final zoom in const [1.0, 2.0]) {
        testWidgets('in $language at zoom $zoom', (tester) async {
          final errors = await layoutErrorsDuring(() async {
            await editor.pump(
              tester,
              surface: const Size(700, 480),
              locale: Locale(language),
              textScale: zoom,
            );
            await editor.openShortcut(
              tester,
              shortcut: EditorSettingsHarness.full,
            );
            final page = tester
                .stateList<ScrollableState>(
                  find.descendant(
                    of: find.byType(ShortcutEditorPage),
                    matching: find.byType(Scrollable),
                  ),
                )
                .first
                .position;
            while (page.extentAfter > 0) {
              page.jumpTo((page.pixels + 200).clamp(0, page.maxScrollExtent));
              await tester.pump();
            }
          });
          expect([
            for (final error in errors) '$error',
          ], isEmpty);
          expect(FormMetrics.headerActionHeight, 28);
          await leave(tester);
        });
      }
    }
  });
}
