import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/counter.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/widgets/app_dialogs.dart';
import 'package:anta/widgets/counter_form_dialog.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';

/// The counter form refuses a number it cannot keep (review C12): a step of
/// 0 is a counter no tap moves, and a field that does not parse was saved as
/// 1, a value nobody typed. Save is held, and the field says why.
void main() {
  late List<CounterFormResult?> answers;

  Future<void> open(
    WidgetTester tester, {
    Counter? existing,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    ThemeData? theme,
  }) async {
    answers = [];
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => answers.add(
                  await AppDialogs.counterForm(context, existing: existing),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder field(String label) =>
      find.widgetWithText(TextField, label, skipOffstage: false);

  Future<void> type(WidgetTester tester, String label, String text) async {
    await tester.enterText(field(label), text);
    await tester.pumpAndSettle();
  }

  /// The reason a field shows: every reason is also laid out unseen in its
  /// caption slot, which takes no pointer.
  Finder reason(String text) => find.text(text).hitTestable();

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
  }

  bool saveEnabled(WidgetTester tester) => tester
      .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
      .enabled;

  testWidgets('a step of 0 holds Save and says so', (tester) async {
    await open(tester);
    await type(tester, 'Counter Name', 'Sets');
    await type(tester, 'Step', '0');

    expect(reason("Step can't be 0"), findsOneWidget);
    expect(saveEnabled(tester), isFalse);
    await save(tester);
    expect(answers, isEmpty, reason: 'the form is still open');
  });

  for (final text in ['', '   ']) {
    testWidgets('"$text" as the name holds Save', (tester) async {
      await open(tester);
      expect(saveEnabled(tester), isFalse, reason: 'a new form has no name');

      await type(tester, 'Counter Name', 'Sets');
      expect(saveEnabled(tester), isTrue);

      await type(tester, 'Counter Name', text);
      expect(saveEnabled(tester), isFalse);
      await save(tester);
      expect(answers, isEmpty, reason: 'the form is still open');
    });
  }

  testWidgets('a name emptied between its last frame and the Save tap keeps '
      'the form open', (tester) async {
    await open(tester);
    await type(tester, 'Counter Name', 'Sets');
    await tester.showKeyboard(field('Counter Name'));
    tester.testTextInput.updateEditingValue(TextEditingValue.empty);

    // No pump: Save is still drawn enabled from the frame before.
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(answers, isEmpty, reason: 'the form is still open');
    expect(saveEnabled(tester), isFalse);
  });

  for (final (label, text) in [
    ('Start Value', '-'),
    ('Start Value', ''),
    ('Step', '-'),
    ('Step', '99999999999999999999'),
  ]) {
    testWidgets('"$text" as the ${label.toLowerCase()} holds Save and says '
        'so, never saved as 1', (tester) async {
      await open(tester);
      await type(tester, 'Counter Name', 'Sets');
      await type(tester, label, text);

      expect(reason('Enter a whole number'), findsOneWidget);
      expect(saveEnabled(tester), isFalse);
      await save(tester);
      expect(answers, isEmpty, reason: 'the form is still open');
    });
  }

  testWidgets('a number typed again releases Save and is what is saved', (
    tester,
  ) async {
    await open(tester);
    await type(tester, 'Counter Name', 'Sets');
    await type(tester, 'Step', '0');
    await type(tester, 'Step', '-2');
    await type(tester, 'Start Value', '0');

    expect(reason("Step can't be 0"), findsNothing);
    expect(saveEnabled(tester), isTrue);
    await save(tester);

    final result = answers.single!;
    expect(result.name, 'Sets');
    expect(result.startValue, 0);
    expect(result.step, -2);
  });

  testWidgets('an edit opens on the counter and saves it as typed', (
    tester,
  ) async {
    await open(
      tester,
      existing: Counter(
        id: 'c1',
        name: 'Laps',
        startValue: 5,
        step: 2,
        scope: CounterScope.perNote,
        createdAt: DateTime(2026, 11, 27),
      ),
    );
    await type(tester, 'Step', '3');
    await save(tester);

    final result = answers.single!;
    expect(result.name, 'Laps');
    expect(result.startValue, 5);
    expect(result.step, 3);
    expect(result.scope, CounterScope.perNote);
  });

  testWidgets('a field emptied between its last frame and the Save tap '
      'keeps the form open and throws nothing', (tester) async {
    await open(tester);
    await type(tester, 'Counter Name', 'Sets');
    await type(tester, 'Step', '5');
    await tester.showKeyboard(field('Step'));
    tester.testTextInput.updateEditingValue(TextEditingValue.empty);

    // No pump: Save is still drawn enabled from the frame before.
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(answers, isEmpty, reason: 'the form is still open');
    expect(reason('Enter a whole number'), findsOneWidget);
  });

  for (final (locale, scale, start, step, invalid) in [
    ('en', 1.0, 'Start Value', 'Step', 'Enter a whole number'),
    ('de', 2.0, 'Startwert', 'Schritt', 'Ganze Zahl eingeben'),
  ]) {
    testWidgets('nothing below a field moves when its error comes and goes '
        '($locale, text scale $scale)', (tester) async {
      await open(tester, locale: Locale(locale), textScale: scale);
      // Measured from the start field: at 2.0 the form scrolls to the field
      // being typed in, which moves everything together.
      double top(Finder finder) => tester.getTopLeft(finder).dy;
      double stepAt() => top(field(step)) - top(field(start));
      double scopeAt() =>
          top(find.byType(SegmentedButton<CounterScope>)) - top(field(start));
      final stepTop = stepAt();
      final scopeTop = scopeAt();

      await type(tester, start, '');
      await tester.pumpAndSettle();
      expect(reason(invalid), findsOneWidget);
      expect(stepAt(), stepTop);
      expect(scopeAt(), scopeTop);

      await type(tester, start, '3');
      await tester.pumpAndSettle();
      expect(stepAt(), stepTop);
      expect(scopeAt(), scopeTop);

      await type(tester, step, '0');
      await tester.pumpAndSettle();
      expect(scopeAt(), scopeTop);

      await type(tester, step, '-');
      await tester.pumpAndSettle();
      expect(scopeAt(), scopeTop);
    });
  }

  /// Whether any semantics node says [text] — as its label, hint or value —
  /// which is how a screen reader learns why Save is held.
  bool announced(WidgetTester tester, String text) => find.semantics
      .byPredicate((node) {
        final data = node.getSemanticsData();
        return '${data.label} ${data.hint} ${data.value}'.contains(text);
      })
      .evaluate()
      .isNotEmpty;

  /// What the field's own node says beside its label — read out when the
  /// field takes focus, as a plain `errorText` would be.
  String hintOf(WidgetTester tester, String label) =>
      tester.getSemantics(field(label)).getSemanticsData().hint;

  testWidgets('the shown reason reaches the screen reader on its field, the '
      'unseen ones never do', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    await type(tester, 'Counter Name', 'Sets');

    expect(announced(tester, 'Enter a whole number'), isFalse);
    expect(announced(tester, "Step can't be 0"), isFalse);

    await type(tester, 'Start Value', '');
    await type(tester, 'Step', '0');
    expect(hintOf(tester, 'Start Value'), 'Enter a whole number');
    expect(hintOf(tester, 'Step'), "Step can't be 0");
    expect(announced(tester, "Step can't be 0"), isTrue);

    await type(tester, 'Start Value', '3');
    await type(tester, 'Step', '2');
    expect(hintOf(tester, 'Start Value'), isEmpty);
    expect(hintOf(tester, 'Step'), isEmpty);
    expect(announced(tester, 'Enter a whole number'), isFalse);
    expect(announced(tester, "Step can't be 0"), isFalse);
    semantics.dispose();
  });

  testWidgets('the field keeps its semantics node as its reason comes and '
      'goes, so the screen reader keeps its focus there', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);

    await type(tester, 'Step', '1');
    final id = tester.getSemantics(field('Step')).id;
    expect(hintOf(tester, 'Step'), isEmpty);

    await type(tester, 'Step', '0');
    expect(tester.getSemantics(field('Step')).id, id);
    expect(hintOf(tester, 'Step'), "Step can't be 0");

    await type(tester, 'Step', '1');
    expect(tester.getSemantics(field('Step')).id, id);
    expect(hintOf(tester, 'Step'), isEmpty);
    semantics.dispose();
  });

  testWidgets('the reason is laid out whole in German at text scale 2.0 on '
      'a 360 × 780 phone', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await open(tester, locale: const Locale('de'), textScale: 2.0);
    await type(tester, 'Schritt', '0');
    await tester.pumpAndSettle();

    // The form scrolls at this size: the shown line is its slot's last text.
    await tester.ensureVisible(find.text('Schritt darf nicht 0 sein').last);
    await tester.pumpAndSettle();
    final shown = reason('Schritt darf nicht 0 sein');
    expect(shown, findsOneWidget);
    expect(
      tester.renderObject<RenderParagraph>(shown).didExceedMaxLines,
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancel returns nothing', (tester) async {
    await open(tester);
    await type(tester, 'Counter Name', 'Sets');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(answers, [null]);
  });

  group('On the Mac', () {
    setUpAll(() async {
      await loadGoldenFonts();
      await loadMacFontStandIn();
    });

    Future<void> openMac(
      WidgetTester tester, {
      Counter? existing,
      Size surface = const Size(1280, 800),
      Locale locale = const Locale('en'),
      double textScale = 1,
      ThemeData? theme,
    }) {
      useMacLayout(tester, surface: surface);
      return open(
        tester,
        existing: existing,
        locale: locale,
        textScale: textScale,
        theme: theme ?? AppTheme.light(),
      );
    }

    final laps = Counter(
      id: 'laps',
      name: 'Laps',
      startValue: 0,
      step: 1,
      createdAt: DateTime.utc(2026),
    );

    for (final key in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
    ]) {
      testWidgets('${key.keyLabel} in a field saves', (tester) async {
        await openMac(tester);
        await type(tester, 'Counter Name', 'Sets');
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(answers.single?.name, 'Sets');
      });
    }

    for (final (name, held) in [
      ('⌃↩', LogicalKeyboardKey.controlLeft),
      ('⌥↩', LogicalKeyboardKey.altLeft),
      ('⇧↩', LogicalKeyboardKey.shiftLeft),
    ]) {
      testWidgets('$name in a field does nothing', (tester) async {
        await openMac(tester);
        await type(tester, 'Counter Name', 'Sets');
        final holder = FocusManager.instance.primaryFocus;
        for (final key in [
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.numpadEnter,
        ]) {
          await tester.sendKeyDownEvent(held);
          expect(await tester.sendKeyEvent(key), isTrue, reason: 'and no beep');
          await tester.sendKeyUpEvent(held);
          await tester.pumpAndSettle();
        }
        expect(answers, isEmpty);
        expect(find.text('Add Counter'), findsOneWidget);
        expect(FocusManager.instance.primaryFocus, holder);
      });
    }

    testWidgets('a Return while an input method composes is the method\'s, and '
        'the next one saves', (tester) async {
      await openMac(tester);
      final name = tester.widget<TextField>(field('Counter Name')).controller!;
      for (final command in [false, true]) {
        name.value = const TextEditingValue(
          text: 'せっと',
          selection: TextSelection.collapsed(offset: 3),
          composing: TextRange(start: 0, end: 3),
        );
        await tester.pump();
        if (command) await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
        if (command) await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await tester.pumpAndSettle();
        expect(answers, isEmpty);
      }

      name.value = name.value.copyWith(composing: TextRange.empty);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(answers.single?.name, 'せっと');
    });

    testWidgets('⌘↩ saves with the keys on a button, and Return there is the '
        "button's", (tester) async {
      await openMac(tester, existing: laps);
      Future<void> focusCancel() async {
        Focus.of(tester.element(find.text('Cancel'))).requestFocus();
        await tester.pump();
      }

      await focusCancel();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(answers.single?.name, 'Laps');

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await focusCancel();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(answers.last, isNull);
    });

    testWidgets('the Return that opened it, held down, does not save', (
      tester,
    ) async {
      await openMac(tester, existing: laps);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      answers.clear();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      expect(answers, isEmpty);
      expect(find.text('Edit Counter'), findsOneWidget);
    });

    testWidgets('Return without a name, or with a step of 0, keeps the form', (
      tester,
    ) async {
      await openMac(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await type(tester, 'Counter Name', 'Sets');
      await type(tester, 'Step', '0');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(answers, isEmpty);
      expect(reason("Step can't be 0"), findsOneWidget);
    });

    group('a quit', () {
      Finder question() =>
          find.bySemanticsIdentifier(SemanticsIds.unsavedDialog);

      /// With a window that answers, for it comes forward before the question.
      Future<List<bool>> quit(WidgetTester tester) async {
        const channel = MethodChannel(MacWindow.channelName);
        final messenger = tester.binding.defaultBinaryMessenger
          ..setMockMethodCallHandler(channel, (_) async => null);
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        final answers = <bool>[];
        unawaited(QuitGuard.instance.mayQuit().then(answers.add));
        await tester.pumpAndSettle();
        return answers;
      }

      testWidgets('passes a form nobody touched, unasked', (tester) async {
        await openMac(tester, existing: laps);
        expect(await quit(tester), [true]);
        expect(question(), findsNothing);
        expect(find.text('Edit Counter'), findsOneWidget);
      });

      for (final (what, change) in <(String, WidgetTesterCallback)>[
        ('a name typed', (tester) => type(tester, 'Counter Name', 'Sets')),
        ('a step typed', (tester) => type(tester, 'Step', '5')),
        ('another scope', (tester) => tester.tap(find.text('Per Note'))),
      ]) {
        testWidgets('asks over $what, and goes once it is given up', (
          tester,
        ) async {
          await openMac(tester, existing: laps);
          await change(tester);
          await tester.pump();

          final stays = await quit(tester);
          expect(question(), findsOneWidget);
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.unsavedKeepEditing),
          );
          await tester.pumpAndSettle();
          expect(stays, [false]);
          expect(find.text('Edit Counter'), findsOneWidget);
          expect(answers, isEmpty);

          final goes = await quit(tester);
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.unsavedDiscard),
          );
          await tester.pumpAndSettle();
          expect(goes, [true]);
          expect(find.text('Edit Counter'), findsNothing);
          expect(answers, [null]);
          expect(QuitGuard.instance.isEmpty, isTrue);
        });
      }
    });

    testWidgets('its fields are 36 high and its switch 28', (tester) async {
      await openMac(tester);
      for (final label in ['Counter Name', 'Start Value', 'Step']) {
        final box = find.descendant(
          of: field(label),
          matching: find.byWidgetPredicate(
            (w) => '${w.runtimeType}' == '_BorderContainer',
          ),
        );
        expect(tester.getSize(box).height, 36, reason: label);
      }
      expect(
        tester.getSize(find.byType(SegmentedButton<CounterScope>)).height,
        28,
      );
      expect(
        tester
            .getSize(
              find
                  .descendant(
                    of: find.byType(AlertDialog),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .width,
        lessThanOrEqualTo(400),
      );
    });

    for (final (locale, zoom, theme) in [
      (const Locale('en'), 2.0, AppTheme.light),
      (const Locale('de'), 1.3, AppTheme.dark),
      (const Locale('de'), 2.0, AppTheme.light),
      (const Locale('ro'), 2.0, AppTheme.dark),
    ]) {
      testWidgets('in $locale at a zoom of $zoom it fits the smallest window, '
          'its words and numbers whole', (tester) async {
        await openMac(
          tester,
          existing: laps.copyWith(startValue: -1234567, step: 12345),
          surface: const Size(700, 480),
          locale: locale,
          textScale: zoom,
          theme: theme(),
        );
        expect(tester.takeException(), isNull);
        final l10n = await AppLocalizations.delegate.load(locale);
        final form = tester.getRect(
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(Material),
              )
              .first,
        );
        const window = Rect.fromLTWH(0, 0, 700, 480);
        expect(window.expandToInclude(form), window);
        for (final (label, number) in [
          (l10n.counterName, null),
          (l10n.startValue, '-1234567'),
          (l10n.step, '12345'),
          (l10n.global, null),
          (l10n.perNote, null),
          (l10n.cancel, null),
          (l10n.save, null),
        ]) {
          final words = find.text(label);
          await tester.ensureVisible(words);
          await tester.pumpAndSettle();
          expect(
            tester
                .renderObject<RenderParagraph>(
                  find.descendant(of: words, matching: find.byType(RichText)),
                )
                .didExceedMaxLines,
            isFalse,
            reason: label,
          );
          expect(
            form.expandToInclude(tester.getRect(words)),
            form,
            reason: label,
          );
          if (number == null) continue;
          final editable = tester
              .state<EditableTextState>(
                find.descendant(
                  of: field(label),
                  matching: find.byType(EditableText),
                ),
              )
              .renderEditable;
          expect(editable.maxScrollExtent, 0, reason: '$label: $number');
          expect(editable.plainText, number);
        }
      });
    }
  });
}
